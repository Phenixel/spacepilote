import Foundation
import ArgumentParser

struct WatchCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "watch",
        abstract: "Surveiller les caches et alerter quand un seuil est dépassé"
    )

    @Option(name: .long, help: "Seuil en Go (défaut: config)")
    var thresholdGB: Double?

    @Option(name: .long, help: "Intervalle en minutes (défaut: config)")
    var interval: Int?

    func run() throws {
        let config = AppConfig.loadOrCreate()
        let threshold = thresholdGB ?? config.watch.thresholdGB
        let intervalMin = interval ?? config.watch.intervalMinutes
        let thresholdBytes = Int64(threshold * 1024 * 1024 * 1024)
        let scanners = ScannerRegistry.all(config: config)

        print(ANSI.paint("cleanup-dev watch", .bold))
        print("Seuil: \(threshold) Go · intervalle: \(intervalMin) min")
        print("Ctrl+C pour arrêter.")
        print()

        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"

        while true {
            let stamp = df.string(from: Date())
            var anyAlert = false
            for scanner in scanners {
                if let cat = scanner.scan(config: config), cat.totalBytes >= thresholdBytes {
                    let line = "[\(stamp)] " + ANSI.paint("⚠ ", .red) + "\(cat.name): \(DiskUtils.formatBytes(cat.totalBytes)) ≥ seuil"
                    print(line)
                    Logger.shared.log(.warn, "Watch alert: \(cat.name) = \(DiskUtils.formatBytes(cat.totalBytes))")
                    anyAlert = true
                }
            }
            if !anyAlert {
                print("[\(stamp)] " + ANSI.paint("✓ rien à signaler", .green))
            }
            Logger.shared.flush()
            Thread.sleep(forTimeInterval: TimeInterval(intervalMin * 60))
        }
    }
}
