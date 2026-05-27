import Foundation

final class Logger {
    static let shared = Logger()

    enum Level: String {
        case info = "INFO"
        case warn = "WARN"
        case error = "ERROR"
        case action = "ACTION"
    }

    private let reportURL: URL
    private let formatter: DateFormatter
    private let queue = DispatchQueue(label: "spacepilote.logger")
    private var buffer: String = ""

    private init() {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        df.locale = Locale(identifier: "en_US_POSIX")
        let stamp = df.string(from: Date())
        let desktop = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop")
        self.reportURL = desktop.appendingPathComponent("spacepilote_rapport_\(stamp).txt")

        let line = DateFormatter()
        line.dateFormat = "yyyy-MM-dd HH:mm:ss"
        line.locale = Locale(identifier: "en_US_POSIX")
        self.formatter = line

        buffer.append("=== spacepilote report — \(stamp) ===\n\n")
    }

    func log(_ level: Level, _ message: String) {
        queue.sync {
            let line = "[\(formatter.string(from: Date()))] \(level.rawValue.padding(toLength: 6, withPad: " ", startingAt: 0)) \(message)\n"
            buffer.append(line)
        }
    }

    func section(_ title: String) {
        queue.sync {
            buffer.append("\n--- \(title) ---\n")
        }
    }

    func summary(scannedBytes: Int64, freedBytes: Int64) {
        queue.sync {
            buffer.append("\n=== Résumé ===\n")
            buffer.append("Analysé : \(DiskUtils.formatBytes(scannedBytes))\n")
            buffer.append("Libéré  : \(DiskUtils.formatBytes(freedBytes))\n")
        }
    }

    @discardableResult
    func flush() -> URL {
        queue.sync {
            try? buffer.write(to: reportURL, atomically: true, encoding: .utf8)
        }
        return reportURL
    }

    var path: String { reportURL.path }
}
