import Foundation

struct Screen {
    private(set) var rows: Int
    private(set) var cols: Int
    private var buffer: [String]

    init() {
        let size = ANSI.terminalSize()
        self.rows = max(size.rows, 10)
        self.cols = max(size.cols, 40)
        self.buffer = Array(repeating: "", count: self.rows)
    }

    mutating func refreshSize() {
        let size = ANSI.terminalSize()
        if size.rows != rows || size.cols != cols {
            rows = max(size.rows, 10)
            cols = max(size.cols, 40)
            buffer = Array(repeating: "", count: rows)
        }
    }

    mutating func clear() {
        buffer = Array(repeating: "", count: rows)
    }

    mutating func put(row: Int, _ text: String) {
        guard row >= 0, row < rows else { return }
        buffer[row] = text
    }

    func flush() {
        var output = ANSI.clearScreen
        for (i, line) in buffer.enumerated() {
            output += ANSI.moveCursor(row: i + 1, col: 1) + line
        }
        FileHandle.standardOutput.write(Data(output.utf8))
    }
}

extension String {
    /// Visible length, skipping ANSI escape sequences.
    var visibleLength: Int {
        var count = 0
        var inEscape = false
        for ch in self {
            if ch == "\u{001B}" { inEscape = true; continue }
            if inEscape {
                if ch == "m" || ch == "H" || ch == "J" || ch == "K" { inEscape = false }
                continue
            }
            count += 1
        }
        return count
    }

    func padToVisible(_ width: Int) -> String {
        let v = visibleLength
        if v >= width { return self }
        return self + String(repeating: " ", count: width - v)
    }

    func truncateVisible(_ width: Int) -> String {
        var count = 0
        var inEscape = false
        var result = ""
        for ch in self {
            if ch == "\u{001B}" { inEscape = true; result.append(ch); continue }
            if inEscape {
                result.append(ch)
                if ch == "m" || ch == "H" || ch == "J" || ch == "K" { inEscape = false }
                continue
            }
            if count >= width { break }
            result.append(ch)
            count += 1
        }
        return result
    }
}
