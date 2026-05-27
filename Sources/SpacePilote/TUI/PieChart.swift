import Foundation

struct PieSlice {
    let label: String
    let value: Int64
    let color: ANSI.Color
}

enum PieChart {
    private static let palette: [ANSI.Color] = [
        .cyan, .green, .yellow, .magenta, .red, .blue, .gray
    ]

    /// Build the slices list from a sorted-by-size collection.
    /// Top N kept individually, rest collapsed into "Autre".
    static func slices(from items: [(label: String, value: Int64)], topN: Int = 6) -> [PieSlice] {
        let sorted = items.sorted { $0.value > $1.value }
        let top = sorted.prefix(topN)
        let rest = sorted.dropFirst(topN)
        var slices: [PieSlice] = []
        for (i, item) in top.enumerated() where item.value > 0 {
            slices.append(PieSlice(label: item.label, value: item.value, color: palette[i % palette.count]))
        }
        let restTotal = rest.reduce(Int64(0)) { $0 + $1.value }
        if restTotal > 0 {
            slices.append(PieSlice(label: "Autre", value: restTotal, color: palette[(top.count) % palette.count]))
        }
        return slices
    }

    /// Render the donut as an array of lines (rows).
    /// Returns (donutLines, legendLines). Caller composes side-by-side.
    static func render(slices: [PieSlice], rows: Int = 13, cols: Int = 30, innerRatio: Double = 0.45) -> (donut: [String], legend: [String]) {
        let total = slices.reduce(Int64(0)) { $0 + $1.value }
        guard total > 0, !slices.isEmpty else {
            return (Array(repeating: String(repeating: " ", count: cols), count: rows), [])
        }

        // Pre-compute cumulative angle boundaries [0, 2π).
        var cumulative: [Double] = []
        var running: Double = 0
        for slice in slices {
            running += Double(slice.value) / Double(total)
            cumulative.append(running)
        }
        // Floating drift safety:
        if let last = cumulative.last, last < 1 { cumulative[cumulative.count - 1] = 1.0 }

        let centerR = Double(rows - 1) / 2.0
        let centerC = Double(cols - 1) / 2.0
        // Compensate terminal cell aspect ratio (cells are ~2× taller than wide).
        let aspect: Double = 0.5
        let outerR = min(Double(rows) / 2.0 - 0.5, Double(cols) * aspect / 2.0 - 0.5)
        let innerR = outerR * innerRatio

        var donut: [String] = []
        for r in 0..<rows {
            var line = ""
            for c in 0..<cols {
                let dr = Double(r) - centerR
                let dc = (Double(c) - centerC) * aspect
                let dist = (dr * dr + dc * dc).squareRoot()
                if dist >= innerR && dist <= outerR {
                    // angle in [0, 2π): 0 at top, increasing clockwise
                    var theta = atan2(dc, -dr)
                    if theta < 0 { theta += 2 * .pi }
                    let frac = theta / (2 * .pi)
                    var sliceIndex = 0
                    for (i, boundary) in cumulative.enumerated() {
                        if frac <= boundary { sliceIndex = i; break }
                    }
                    let color = slices[sliceIndex].color
                    line += ANSI.paint("█", color)
                } else {
                    line += " "
                }
            }
            donut.append(line)
        }

        // Legend
        var legend: [String] = []
        for slice in slices {
            let pct = Int(round(Double(slice.value) / Double(total) * 100))
            let chip = ANSI.paint("■", slice.color)
            let sizeStr = DiskUtils.formatBytes(slice.value).padding(toLength: 10, withPad: " ", startingAt: 0)
            let labelStr = slice.label.padding(toLength: 22, withPad: " ", startingAt: 0)
            legend.append("\(chip) \(labelStr) \(sizeStr) \(String(format: "%3d%%", pct))")
        }

        return (donut, legend)
    }
}
