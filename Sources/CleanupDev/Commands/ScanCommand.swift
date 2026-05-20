import Foundation
import ArgumentParser

struct ScanCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "scan",
        abstract: "Analyser l'espace disque sans rien supprimer"
    )

    @Flag(name: .long, help: "Sortie JSON pour pipelines")
    var json: Bool = false

    @Flag(name: .long, help: "Afficher un camembert ASCII de la répartition")
    var chart: Bool = false

    func run() throws {
        let config = AppConfig.loadOrCreate()
        let scanners = ScannerRegistry.all(config: config)

        Logger.shared.section("Scan")
        let report = runScan(scanners: scanners, config: config, showProgress: !json)

        if json {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let data = try? encoder.encode(report), let str = String(data: data, encoding: .utf8) {
                print(str)
            }
        } else {
            printTextReport(report)
            if chart {
                printPieChart(report)
            }
        }

        Logger.shared.summary(scannedBytes: report.totalScanned, freedBytes: 0)
        let url = Logger.shared.flush()
        if !json {
            print()
            print(ANSI.paint("Rapport écrit : \(url.path)", .dim))
        }
    }
}

func runScan(scanners: [Scanner], config: AppConfig, showProgress: Bool) -> ScanReport {
    var categories: [CleanCategory] = []
    let total = scanners.count
    for (i, scanner) in scanners.enumerated() {
        if showProgress {
            let bar = ProgressBar.line(current: i, total: total, label: scanner.displayName, width: 30)
            FileHandle.standardError.write(Data("\r\(bar)".utf8))
        }
        if let cat = scanner.scan(config: config) {
            categories.append(cat)
            Logger.shared.log(.info, "Scanned \(cat.name): \(DiskUtils.formatBytes(cat.totalBytes))")
        }
    }
    if showProgress {
        FileHandle.standardError.write(Data("\r\u{001B}[2K".utf8))
    }
    return ScanReport(categories: categories, generatedAt: Date())
}

func printTextReport(_ report: ScanReport) {
    print()
    print(ANSI.paint("cleanup-dev — rapport de scan", .bold))
    print(String(repeating: "─", count: 60))

    let categories = report.sortedBySize
    let maxBytes = max(categories.first?.totalBytes ?? 1, 1)
    let maxNameWidth = categories.map { $0.name.count }.max() ?? 20

    for cat in categories {
        let bar = BarRenderer.bar(value: cat.totalBytes, max: maxBytes, width: 20)
        let name = cat.name.padding(toLength: maxNameWidth, withPad: " ", startingAt: 0)
        let sizeStr = DiskUtils.formatBytes(cat.totalBytes).padding(toLength: 10, withPad: " ", startingAt: 0)
        let safetyColored = cat.safety == .safe
            ? ANSI.paint(cat.safety.label, .green)
            : ANSI.paint(cat.safety.label, .yellow)
        print("  \(name)  \(bar)  \(sizeStr)  \(safetyColored)")
    }

    print(String(repeating: "─", count: 60))
    print("  Total analysé        : \(ANSI.paint(DiskUtils.formatBytes(report.totalScanned), .bold))")
    print("  Libérable (safe)     : \(ANSI.paint(DiskUtils.formatBytes(report.totalFreeableSafe), .green))")
    print("  Libérable (agressif) : \(ANSI.paint(DiskUtils.formatBytes(report.totalFreeableAggressive), .yellow))")
}

func printPieChart(_ report: ScanReport) {
    let items = report.categories.map { ($0.name, $0.totalBytes) }
    let slices = PieChart.slices(from: items, topN: 6)
    let (donut, legend) = PieChart.render(slices: slices, rows: 13, cols: 34, innerRatio: 0.45)
    print()
    print(ANSI.paint("Répartition", .bold))
    let height = max(donut.count, legend.count)
    let pad = max(0, (donut.count - legend.count) / 2)
    for i in 0..<height {
        let d = i < donut.count ? donut[i] : String(repeating: " ", count: 34)
        let lIndex = i - pad
        let l = (lIndex >= 0 && lIndex < legend.count) ? legend[lIndex] : ""
        print("  \(d)    \(l)")
    }
}
