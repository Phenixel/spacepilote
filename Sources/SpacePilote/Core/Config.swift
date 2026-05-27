import Foundation

struct WatchConfig: Codable {
    var thresholdGB: Double
    var intervalMinutes: Int
}

struct AppConfig: Codable {
    var projectSearchPaths: [String]
    var projectSearchMaxDepth: Int
    var watch: WatchConfig
    var exclude: [String]
    var neverDelete: [String]

    static let `default` = AppConfig(
        projectSearchPaths: ["~/Documents", "~/Dev"],
        projectSearchMaxDepth: 6,
        watch: WatchConfig(thresholdGB: 5.0, intervalMinutes: 60),
        exclude: [],
        neverDelete: []
    )

    static var configURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".spacepilote.json")
    }

    static func loadOrCreate() -> AppConfig {
        let url = configURL
        if FileManager.default.fileExists(atPath: url.path),
           let data = try? Data(contentsOf: url),
           let config = try? JSONDecoder().decode(AppConfig.self, from: data) {
            return config
        }
        let config = AppConfig.default
        config.save()
        return config
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(self) {
            try? data.write(to: Self.configURL)
        }
    }
}
