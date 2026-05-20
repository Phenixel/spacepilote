import Foundation

struct ScanReport: Codable {
    var categories: [CleanCategory]
    var generatedAt: Date

    var totalScanned: Int64 { categories.reduce(0) { $0 + $1.totalBytes } }
    var totalFreeableSafe: Int64 {
        categories.filter { $0.safety == .safe }.reduce(0) { $0 + $1.totalBytes }
    }
    var totalFreeableAggressive: Int64 { totalScanned }

    var sortedBySize: [CleanCategory] {
        categories.sorted { $0.totalBytes > $1.totalBytes }
    }
}
