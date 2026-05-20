import Foundation

enum BarRenderer {
    static func bar(value: Int64, max maxValue: Int64, width: Int) -> String {
        guard maxValue > 0, width > 0 else {
            return String(repeating: "░", count: width)
        }
        let ratio = Double(value) / Double(maxValue)
        let filled = Int((ratio * Double(width)).rounded())
        let clamped = min(max(filled, 0), width)
        let filledPart = String(repeating: "█", count: clamped)
        let emptyPart = String(repeating: "░", count: width - clamped)
        return "\(filledPart)\(emptyPart)"
    }
}

enum ProgressBar {
    static func line(current: Int, total: Int, label: String, width: Int) -> String {
        let safeTotal = max(total, 1)
        let filled = Int(Double(current) / Double(safeTotal) * Double(width))
        let bar = String(repeating: "█", count: filled) + String(repeating: "░", count: width - filled)
        let pct = Int(Double(current) / Double(safeTotal) * 100)
        let truncatedLabel = label.count > 30 ? String(label.prefix(27)) + "..." : label
        return "[\(bar)] \(current)/\(total) \(pct)% \(truncatedLabel)"
    }
}
