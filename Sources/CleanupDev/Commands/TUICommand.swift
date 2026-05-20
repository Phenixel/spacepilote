import Foundation
import ArgumentParser
#if canImport(Darwin)
import Darwin
#endif

struct TUICommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "tui",
        abstract: "Interface interactive plein écran (par défaut)"
    )

    func run() throws {
        guard isatty(fileno(stdout)) != 0 else {
            // Avoid ScanCommand() which would leave @Flag properties uninitialized.
            // Call the scan + print logic directly.
            let config = AppConfig.loadOrCreate()
            let scanners = ScannerRegistry.all(config: config)
            Logger.shared.section("Scan (fallback: stdout n'est pas un terminal)")
            let report = runScan(scanners: scanners, config: config, showProgress: false)
            printTextReport(report)
            Logger.shared.summary(scannedBytes: report.totalScanned, freedBytes: 0)
            let url = Logger.shared.flush()
            print()
            print(ANSI.paint("Rapport écrit : \(url.path)", .dim))
            return
        }

        let config = AppConfig.loadOrCreate()
        let app = TUIApp(config: config)
        app.run()
    }
}

final class TUIApp {
    private let config: AppConfig
    private var scanners: [Scanner]
    private var scannerMap: [String: Scanner] = [:]
    private var report: ScanReport = ScanReport(categories: [], generatedAt: Date())
    /// Per-category item selection. Empty set / missing key = nothing selected.
    private var itemSelection: [String: Set<Int>] = [:]
    private var cursor: Int = 0
    private var scroll: Int = 0
    private var confirmScroll: Int = 0
    private var screen: Screen
    private var mode: ViewMode = .list
    private var statusMessage: String?
    private var statusUntil: Date = .distantPast
    private var deletionMode: DeletionMode = .trash
    private var totalFreed: Int64 = 0
    private var lastScanStartedAt: Date = Date()

    enum ViewMode {
        case scanning(progress: (current: Int, total: Int, label: String))
        case list
        case pie
        case detail(categoryId: String, cursor: Int)
        case confirm
        case cleaning(progress: (label: String, freedSoFar: Int64))
        case summary
    }

    init(config: AppConfig) {
        self.config = config
        self.scanners = ScannerRegistry.all(config: config)
        self.scannerMap = Dictionary(uniqueKeysWithValues: scanners.map { ($0.id, $0) })
        self.screen = Screen()
    }

    func run() {
        SignalHandler.installCleanup()
        RawMode.enter()
        defer { RawMode.exit() }

        performScan()
        preselectSafeCategories()
        renderLoop()
        renderSummaryToStdout()
    }

    // MARK: — Scan

    private func performScan() {
        mode = .scanning(progress: (0, scanners.count, "init"))
        render()
        var categories: [CleanCategory] = []
        let total = scanners.count
        for (i, scanner) in scanners.enumerated() {
            mode = .scanning(progress: (i, total, scanner.displayName))
            render()
            if let cat = scanner.scan(config: config) {
                categories.append(cat)
                Logger.shared.log(.info, "Scanned \(cat.name): \(DiskUtils.formatBytes(cat.totalBytes))")
            }
        }
        report = ScanReport(categories: categories.sorted { $0.totalBytes > $1.totalBytes }, generatedAt: Date())
        mode = .list
        render()
    }

    private func preselectSafeCategories() {
        for cat in report.categories where cat.safety == .safe && !cat.requiresExplicitConfirmation {
            itemSelection[cat.id] = Set(0..<cat.items.count)
        }
    }

    // MARK: — Selection helpers

    private func selectedIndices(_ catId: String) -> Set<Int> {
        itemSelection[catId] ?? []
    }

    private func categorySelectionState(_ cat: CleanCategory) -> SelectionState {
        let count = selectedIndices(cat.id).count
        if count == 0 { return .none }
        if count == cat.items.count { return .full }
        return .partial
    }

    private func toggleCategory(_ cat: CleanCategory) {
        switch categorySelectionState(cat) {
        case .none, .partial:
            itemSelection[cat.id] = Set(0..<cat.items.count)
        case .full:
            itemSelection[cat.id] = []
        }
    }

    private func toggleItem(catId: String, index: Int) {
        var current = itemSelection[catId] ?? []
        if current.contains(index) {
            current.remove(index)
        } else {
            current.insert(index)
        }
        itemSelection[catId] = current
    }

    private func setAllInDetail(catId: String, all: Bool) {
        guard let cat = report.categories.first(where: { $0.id == catId }) else { return }
        itemSelection[catId] = all ? Set(0..<cat.items.count) : []
    }

    private func selectedSize(catId: String) -> Int64 {
        guard let indices = itemSelection[catId],
              let cat = report.categories.first(where: { $0.id == catId }) else { return 0 }
        return indices.reduce(Int64(0)) { acc, idx in
            idx < cat.items.count ? acc + cat.items[idx].sizeBytes : acc
        }
    }

    private func totalSelectedSize() -> Int64 {
        report.categories.reduce(Int64(0)) { $0 + selectedSize(catId: $1.id) }
    }

    private func selectedCategories() -> [(CleanCategory, Set<Int>)] {
        report.categories.compactMap { cat in
            let indices = selectedIndices(cat.id)
            return indices.isEmpty ? nil : (cat, indices)
        }
    }

    enum SelectionState {
        case none, partial, full
    }

    // MARK: — Main loop

    private func renderLoop() {
        while true {
            screen.refreshSize()
            render()
            guard let key = KeyReader.read() else { continue }
            switch mode {
            case .list:
                if handleListKey(key) == .quit { return }
            case .pie:
                if handlePieKey(key) == .quit { return }
            case .detail:
                if handleDetailKey(key) == .quit { return }
            case .confirm:
                if handleConfirmKey(key) == .quit { return }
            case .summary:
                if case .char(let c) = key, c == "q" { return }
                if key == .enter || key == .escape { return }
            case .scanning, .cleaning:
                continue
            }
        }
    }

    enum LoopAction { case `continue`, quit }

    private func handleListKey(_ key: Key) -> LoopAction {
        switch key {
        case .up: moveCursor(by: -1)
        case .down: moveCursor(by: 1)
        case .space:
            if let cat = currentCategory() { toggleCategory(cat) }
        case .enter:
            if let cat = currentCategory() {
                mode = .detail(categoryId: cat.id, cursor: 0)
            }
        case .char("c"):
            if !selectedCategories().isEmpty {
                confirmScroll = 0
                mode = .confirm
            } else {
                setStatus("Aucun élément sélectionné", duration: 2)
            }
        case .char("a"):
            let allCount = report.categories.reduce(0) { $0 + $1.items.count }
            let selCount = itemSelection.values.reduce(0) { $0 + $1.count }
            if selCount == allCount {
                itemSelection.removeAll()
            } else {
                for cat in report.categories { itemSelection[cat.id] = Set(0..<cat.items.count) }
            }
        case .char("s"):
            itemSelection.removeAll()
            performScan()
            preselectSafeCategories()
        case .char("d"):
            deletionMode = (deletionMode == .dryRun) ? .trash : .dryRun
            setStatus("Mode: \(deletionLabel())", duration: 2)
        case .char("h"):
            deletionMode = (deletionMode == .hard) ? .trash : .hard
            setStatus("Mode: \(deletionLabel())", duration: 2)
        case .char("p"):
            mode = .pie
        case .char("?"):
            setStatus("↑↓ nav · espace toggle · enter détail · c clean · p répartition · a all · s rescan · d dry-run · h hard · q quit", duration: 5)
        case .char("q"), .escape:
            return .quit
        default:
            break
        }
        return .continue
    }

    private func handlePieKey(_ key: Key) -> LoopAction {
        switch key {
        case .char("p"), .escape, .char("q"), .backspace, .enter:
            mode = .list
        case .char("Q"):
            return .quit
        default:
            break
        }
        return .continue
    }

    private func handleDetailKey(_ key: Key) -> LoopAction {
        guard case .detail(let id, var localCursor) = mode,
              let cat = report.categories.first(where: { $0.id == id }) else {
            mode = .list
            return .continue
        }
        switch key {
        case .up:
            localCursor = max(0, localCursor - 1)
            mode = .detail(categoryId: id, cursor: localCursor)
        case .down:
            localCursor = min(cat.items.count - 1, localCursor + 1)
            mode = .detail(categoryId: id, cursor: localCursor)
        case .space:
            toggleItem(catId: id, index: localCursor)
        case .char("a"):
            let allSelected = selectedIndices(id).count == cat.items.count
            setAllInDetail(catId: id, all: !allSelected)
        case .char("i"):
            // Invert selection
            let current = selectedIndices(id)
            let all = Set(0..<cat.items.count)
            itemSelection[id] = all.subtracting(current)
        case .escape, .char("q"), .backspace:
            mode = .list
        case .char("Q"):
            return .quit
        default:
            break
        }
        return .continue
    }

    private func handleConfirmKey(_ key: Key) -> LoopAction {
        switch key {
        case .char("y"), .enter:
            executeCleaning()
            mode = .summary
        case .char("n"), .escape, .char("q"):
            mode = .list
        case .char("d"):
            deletionMode = (deletionMode == .dryRun) ? .trash : .dryRun
        case .char("h"):
            deletionMode = (deletionMode == .hard) ? .trash : .hard
        case .up:
            confirmScroll = max(0, confirmScroll - 1)
        case .down:
            confirmScroll += 1  // bounded in render
        default:
            break
        }
        return .continue
    }

    // MARK: — Actions

    private func moveCursor(by delta: Int) {
        guard !report.categories.isEmpty else { return }
        cursor = max(0, min(report.categories.count - 1, cursor + delta))
        let visible = visibleListRows()
        if cursor < scroll { scroll = cursor }
        if cursor >= scroll + visible { scroll = cursor - visible + 1 }
    }

    private func currentCategory() -> CleanCategory? {
        guard !report.categories.isEmpty, cursor < report.categories.count else { return nil }
        return report.categories[cursor]
    }

    private func executeCleaning() {
        for (cat, indices) in selectedCategories() {
            guard let scanner = scannerMap[cat.scannerToken] else { continue }
            let filtered = cat.filtered(by: indices)
            guard !filtered.items.isEmpty else { continue }
            mode = .cleaning(progress: (cat.name, totalFreed))
            render()
            let freed = scanner.clean(category: filtered, mode: deletionMode) { _ in }
            totalFreed += freed
            mode = .cleaning(progress: (cat.name + " — terminé", totalFreed))
            render()
        }
        Logger.shared.summary(scannedBytes: report.totalScanned, freedBytes: totalFreed)
        Logger.shared.flush()
    }

    // MARK: — Rendering

    private func render() {
        screen.clear()
        switch mode {
        case .scanning(let p): renderScanning(progress: p)
        case .list: renderList()
        case .pie: renderPie()
        case .detail(let id, let c): renderDetail(categoryId: id, localCursor: c)
        case .confirm: renderConfirm()
        case .cleaning(let p): renderCleaning(progress: p)
        case .summary: renderSummary()
        }
        screen.flush()
    }

    private func headerLine() -> String {
        let total = DiskUtils.formatBytes(report.totalScanned)
        let title = ANSI.paint(" cleanup-dev ", .bold, .inverse)
        let modeBadge: String
        switch deletionMode {
        case .trash: modeBadge = ANSI.paint(" trash ", .green, .inverse)
        case .hard: modeBadge = ANSI.paint(" hard ", .red, .inverse)
        case .dryRun: modeBadge = ANSI.paint(" dry-run ", .yellow, .inverse)
        }
        let right = "Total: \(total)  \(modeBadge)"
        let leftLen = title.visibleLength
        let rightLen = right.visibleLength
        let padding = max(1, screen.cols - leftLen - rightLen - 2)
        return title + String(repeating: " ", count: padding) + right
    }

    private func renderScanning(progress: (current: Int, total: Int, label: String)) {
        screen.put(row: 0, headerLine())
        let barWidth = min(screen.cols - 30, 60)
        let bar = ProgressBar.line(current: progress.current, total: progress.total, label: progress.label, width: barWidth)
        let row = screen.rows / 2
        screen.put(row: row - 1, "  " + ANSI.paint("Analyse des caches...", .bold))
        screen.put(row: row, "  " + bar)
        screen.put(row: screen.rows - 2, ANSI.paint("  Patience — `du -sk` sur de gros dossiers peut prendre du temps.", .dim))
    }

    private func visibleListRows() -> Int {
        max(3, screen.rows - 5)  // header + separator + footer + status
    }

    private func renderList() {
        screen.put(row: 0, headerLine())
        screen.put(row: 1, String(repeating: "─", count: screen.cols))

        let maxBytes = report.categories.first?.totalBytes ?? 1
        let visible = visibleListRows()
        let listStart = 2
        let totalRows = report.categories.count

        let labelWidth = min(28, max(20, (report.categories.map { $0.name.count }.max() ?? 20) + 2))
        let barWidth = max(10, screen.cols - labelWidth - 26)

        for offset in 0..<visible {
            let idx = scroll + offset
            guard idx < totalRows else { break }
            let cat = report.categories[idx]
            let isCursor = (idx == cursor)
            let state = categorySelectionState(cat)

            let checkbox: String
            switch state {
            case .none: checkbox = "[ ]"
            case .partial: checkbox = "[\(ANSI.paint("~", .yellow))]"
            case .full: checkbox = "[\(ANSI.paint("x", .green))]"
            }
            let cursorMark = isCursor ? ANSI.paint("›", .cyan, .bold) : " "
            let name = cat.name.padding(toLength: labelWidth, withPad: " ", startingAt: 0)
            let bar = BarRenderer.bar(value: cat.totalBytes, max: maxBytes, width: barWidth)
            let coloredBar: String = cat.safety == .safe
                ? ANSI.paint(bar, .green)
                : ANSI.paint(bar, .yellow)
            let size = DiskUtils.formatBytes(cat.totalBytes).padding(toLength: 10, withPad: " ", startingAt: 0)
            let badge = cat.safety == .safe
                ? ANSI.paint(" safe ", .green, .inverse)
                : ANSI.paint(" aggr ", .yellow, .inverse)

            // Partial indicator: show "(x/y)" if not full or empty
            let partialMark: String = {
                let sel = selectedIndices(cat.id).count
                if sel > 0 && sel < cat.items.count {
                    return ANSI.paint(" (\(sel)/\(cat.items.count))", .yellow)
                }
                return ""
            }()

            var line = "\(cursorMark) \(checkbox) \(name) \(coloredBar) \(size) \(badge)\(partialMark)"
            if isCursor {
                line = ANSI.paint(line.truncateVisible(screen.cols), .bold)
            }
            screen.put(row: listStart + offset, line.truncateVisible(screen.cols))
        }

        // Scroll indicator
        if scroll > 0 {
            screen.put(row: listStart, ANSI.paint("  ↑ plus haut", .dim))
        }
        if scroll + visible < totalRows {
            screen.put(row: listStart + visible - 1, ANSI.paint("  ↓ plus bas", .dim))
        }

        renderFooter()
    }

    private func renderFooter() {
        let footerRow = screen.rows - 2
        screen.put(row: footerRow, String(repeating: "─", count: screen.cols))

        let selectedBytes = totalSelectedSize()
        let activeCats = selectedCategories().count
        let selectionStr = "Sélectionné: \(ANSI.paint(DiskUtils.formatBytes(selectedBytes), .bold, .green))  (\(activeCats)/\(report.categories.count) cat.)"
        let help = ANSI.paint("↑↓ nav · space toggle · ↵ détail · c clean · a all · s rescan · d/h mode · ? aide · q quit", .dim)
        screen.put(row: footerRow + 1, selectionStr)

        if let msg = statusMessage, Date() < statusUntil {
            screen.put(row: footerRow + 1, ANSI.paint("  " + msg, .yellow))
        }

        screen.put(row: screen.rows - 1, help)
    }

    private func renderPie() {
        screen.put(row: 0, headerLine())
        screen.put(row: 1, ANSI.paint("Répartition par catégorie — Total \(DiskUtils.formatBytes(report.totalScanned))", .bold))
        screen.put(row: 2, String(repeating: "─", count: screen.cols))

        let items = report.categories.map { ($0.name, $0.totalBytes) }
        let slices = PieChart.slices(from: items, topN: 6)
        let donutRows = max(11, min(17, screen.rows - 6))
        let donutCols = min(34, screen.cols / 2 - 2)
        let (donut, legend) = PieChart.render(slices: slices, rows: donutRows, cols: donutCols, innerRatio: 0.45)

        let startRow = 4
        for (i, line) in donut.enumerated() {
            screen.put(row: startRow + i, "  " + line)
        }

        let legendCol = donutCols + 6
        let legendStartRow = startRow + max(0, (donut.count - legend.count) / 2)
        for (i, line) in legend.enumerated() {
            let padded = String(repeating: " ", count: legendCol) + line
            screen.put(row: legendStartRow + i, padded.truncateVisible(screen.cols))
        }

        screen.put(row: screen.rows - 1, ANSI.paint("p/esc retour à la liste · Q quitter", .dim))
    }

    private func renderDetail(categoryId: String, localCursor: Int) {
        guard let cat = report.categories.first(where: { $0.id == categoryId }) else { return }
        screen.put(row: 0, headerLine())
        let selCount = selectedIndices(categoryId).count
        let selSize = DiskUtils.formatBytes(selectedSize(catId: categoryId))
        let title = "Détail: \(cat.name) — \(DiskUtils.formatBytes(cat.totalBytes))  " +
                    ANSI.paint("[\(selCount)/\(cat.items.count) sélectionnés, \(selSize)]", .green)
        screen.put(row: 1, ANSI.paint(title, .bold))
        screen.put(row: 2, ANSI.paint(cat.description, .dim))
        screen.put(row: 3, String(repeating: "─", count: screen.cols))

        let maxItemBytes = cat.items.map { $0.sizeBytes }.max() ?? 1
        let barWidth = max(10, screen.cols - 64)
        let firstRow = 4
        let availableRows = max(3, screen.rows - firstRow - 2)
        let total = cat.items.count
        let scrollStart = max(0, min(localCursor - availableRows / 2, total - availableRows))
        let start = max(0, scrollStart)
        let selectedSet = selectedIndices(categoryId)

        for offset in 0..<availableRows {
            let idx = start + offset
            guard idx < total else { break }
            let item = cat.items[idx]
            let isSelected = selectedSet.contains(idx)
            let cursorMark = idx == localCursor ? ANSI.paint("›", .cyan, .bold) : " "
            let checkbox = isSelected ? "[\(ANSI.paint("x", .green))]" : "[ ]"
            let labelText = item.label ?? (item.path as NSString).lastPathComponent
            let label = labelText.padding(toLength: 40, withPad: " ", startingAt: 0)
            let bar = BarRenderer.bar(value: item.sizeBytes, max: maxItemBytes, width: barWidth)
            let coloredBar = isSelected
                ? (cat.safety == .safe ? ANSI.paint(bar, .green) : ANSI.paint(bar, .yellow))
                : ANSI.paint(bar, .gray)
            let size = DiskUtils.formatBytes(item.sizeBytes)
            var line = "\(cursorMark) \(checkbox) \(label) \(coloredBar) \(size)"
            if !isSelected {
                line = ANSI.paint(line, .dim)
            }
            if idx == localCursor {
                line = ANSI.paint(line.truncateVisible(screen.cols), .bold)
            }
            screen.put(row: firstRow + offset, line.truncateVisible(screen.cols))
        }

        screen.put(row: screen.rows - 1, ANSI.paint("↑↓ nav · space toggle · a all · i inverse · esc retour", .dim))
    }

    private func renderConfirm() {
        screen.put(row: 0, headerLine())

        let selectedPairs = selectedCategories()
        let totalSelected = totalSelectedSize()

        screen.put(row: 1, ANSI.paint("Confirmation du nettoyage", .bold))
        screen.put(row: 2, "Mode : \(deletionLabel())  ·  À libérer : \(ANSI.paint(DiskUtils.formatBytes(totalSelected), .bold, .green))")
        screen.put(row: 3, String(repeating: "─", count: screen.cols))

        // Build the scrollable content as a list of strings, then window it.
        var lines: [String] = []
        let textWidth = max(40, screen.cols - 4)

        for (cat, indices) in selectedPairs {
            let filtered = cat.filtered(by: indices)
            let badge = cat.safety == .safe
                ? ANSI.paint(" safe ", .green, .inverse)
                : ANSI.paint(" aggr ", .yellow, .inverse)
            let partial = indices.count < cat.items.count
                ? ANSI.paint(" (\(indices.count)/\(cat.items.count))", .yellow)
                : ""
            let header = ANSI.paint("▸ \(cat.name)", .bold) + " — \(DiskUtils.formatBytes(filtered.totalBytes))\(partial) \(badge)"
            lines.append(header)

            let reasonColor: ANSI.Color = cat.safety == .safe ? .gray : .yellow
            for chunk in wrap(cat.safetyReason, width: textWidth - 4) {
                lines.append("    " + ANSI.paint(chunk, reasonColor))
            }

            let scanner = scannerMap[cat.scannerToken]
            let commands = scanner?.previewCommands(category: filtered, mode: deletionMode) ?? []
            if !commands.isEmpty {
                lines.append("    " + ANSI.paint("Commandes :", .dim, .bold))
                let toShow = commands.prefix(6)
                for cmd in toShow {
                    let truncated = cmd.count > textWidth - 8 ? String(cmd.prefix(textWidth - 11)) + "..." : cmd
                    lines.append("      " + ANSI.paint("→ \(truncated)", .cyan))
                }
                if commands.count > toShow.count {
                    lines.append("      " + ANSI.paint("… (\(commands.count - toShow.count) commandes de plus)", .dim))
                }
            }
            lines.append("")
        }

        // Render window with scroll
        let contentTop = 4
        let contentBottom = screen.rows - 3
        let visible = contentBottom - contentTop
        let maxScroll = max(0, lines.count - visible)
        confirmScroll = min(confirmScroll, maxScroll)

        for offset in 0..<visible {
            let idx = confirmScroll + offset
            guard idx < lines.count else { break }
            screen.put(row: contentTop + offset, "  " + lines[idx].truncateVisible(screen.cols - 2))
        }

        if confirmScroll > 0 {
            screen.put(row: contentTop, ANSI.paint("  ↑ plus haut", .dim))
        }
        if confirmScroll < maxScroll {
            screen.put(row: contentBottom - 1, ANSI.paint("  ↓ plus bas", .dim))
        }

        screen.put(row: screen.rows - 2, ANSI.paint(deletionWarning(), .yellow))
        screen.put(row: screen.rows - 1, ANSI.paint("y/↵ confirmer · n/esc annuler · ↑↓ scroll · d dry-run · h hard", .dim))
    }

    private func wrap(_ text: String, width: Int) -> [String] {
        guard width > 10 else { return [text] }
        var lines: [String] = []
        var current = ""
        for word in text.split(separator: " ") {
            if current.isEmpty {
                current = String(word)
            } else if current.count + 1 + word.count <= width {
                current += " " + word
            } else {
                lines.append(current)
                current = String(word)
            }
        }
        if !current.isEmpty { lines.append(current) }
        return lines
    }

    private func renderCleaning(progress: (label: String, freedSoFar: Int64)) {
        screen.put(row: 0, headerLine())
        let row = screen.rows / 2
        screen.put(row: row - 1, ANSI.paint("  Nettoyage en cours...", .bold))
        screen.put(row: row, "  → \(progress.label)")
        screen.put(row: row + 2, "  Libéré jusqu'ici : \(ANSI.paint(DiskUtils.formatBytes(progress.freedSoFar), .green, .bold))")
    }

    private func renderSummary() {
        screen.put(row: 0, headerLine())
        let row = screen.rows / 2 - 2
        screen.put(row: row, ANSI.paint("  Nettoyage terminé", .bold, .green))
        screen.put(row: row + 1, "  Total libéré : \(ANSI.paint(DiskUtils.formatBytes(totalFreed), .bold, .green))")
        screen.put(row: row + 2, "  Mode utilisé : \(deletionLabel())")
        screen.put(row: row + 3, ANSI.paint("  Rapport : \(Logger.shared.path)", .dim))
        screen.put(row: screen.rows - 1, ANSI.paint("  ↵ / q  quitter", .dim))
    }

    private func renderSummaryToStdout() {
        // Once we leave alt screen, print a recap.
        print()
        print(ANSI.paint("cleanup-dev — fin de session", .bold))
        print("  Analysé    : \(DiskUtils.formatBytes(report.totalScanned))")
        print("  Libéré     : \(ANSI.paint(DiskUtils.formatBytes(totalFreed), .green, .bold))")
        print("  Rapport    : \(Logger.shared.path)")
    }

    private func setStatus(_ msg: String, duration: TimeInterval) {
        statusMessage = msg
        statusUntil = Date().addingTimeInterval(duration)
    }

    private func deletionLabel() -> String {
        switch deletionMode {
        case .trash: return ANSI.paint("trash (récupérable)", .green)
        case .hard: return ANSI.paint("hard (rm -rf, irréversible)", .red)
        case .dryRun: return ANSI.paint("dry-run (simulation)", .yellow)
        }
    }

    private func deletionWarning() -> String {
        switch deletionMode {
        case .trash: return "Les fichiers iront dans la Corbeille — récupérables jusqu'au vidage."
        case .hard: return "⚠ Mode HARD : suppression définitive immédiate, aucune récupération possible."
        case .dryRun: return "Mode DRY-RUN : rien ne sera supprimé, log seulement."
        }
    }
}
