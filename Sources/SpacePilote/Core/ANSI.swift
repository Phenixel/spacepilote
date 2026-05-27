import Foundation
#if canImport(Darwin)
import Darwin
#endif

enum ANSI {
    static let esc = "\u{001B}"
    static let reset = "\(esc)[0m"
    static let clearScreen = "\(esc)[2J\(esc)[H"
    static let clearLine = "\(esc)[2K"
    static let hideCursor = "\(esc)[?25l"
    static let showCursor = "\(esc)[?25h"
    static let altScreenOn = "\(esc)[?1049h"
    static let altScreenOff = "\(esc)[?1049l"

    static func moveCursor(row: Int, col: Int) -> String {
        "\(esc)[\(row);\(col)H"
    }

    enum Color: String {
        case red = "\u{001B}[31m"
        case green = "\u{001B}[32m"
        case yellow = "\u{001B}[33m"
        case blue = "\u{001B}[34m"
        case magenta = "\u{001B}[35m"
        case cyan = "\u{001B}[36m"
        case gray = "\u{001B}[90m"
        case bold = "\u{001B}[1m"
        case dim = "\u{001B}[2m"
        case inverse = "\u{001B}[7m"
    }

    static var colorsEnabled: Bool = {
        isatty(fileno(stdout)) != 0
    }()

    static func paint(_ text: String, _ colors: Color...) -> String {
        guard colorsEnabled else { return text }
        let prefix = colors.map { $0.rawValue }.joined()
        return "\(prefix)\(text)\(reset)"
    }

    static func terminalSize() -> (rows: Int, cols: Int) {
        var w = winsize()
        if ioctl(fileno(stdout), TIOCGWINSZ, &w) == 0 {
            return (Int(w.ws_row), Int(w.ws_col))
        }
        return (24, 80)
    }
}
