import Foundation

enum Safety: String, Codable {
    case safe
    case aggressive

    var label: String {
        switch self {
        case .safe: return "safe"
        case .aggressive: return "aggr"
        }
    }
}
