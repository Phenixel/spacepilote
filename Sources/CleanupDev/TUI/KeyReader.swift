import Foundation
#if canImport(Darwin)
import Darwin
#endif

enum Key: Equatable {
    case up, down, left, right
    case enter, space, escape, tab, backspace
    case char(Character)
}

enum KeyReader {
    static func read() -> Key? {
        var byte: UInt8 = 0
        let n = Darwin.read(STDIN_FILENO, &byte, 1)
        guard n == 1 else { return nil }

        switch byte {
        case 0x1B:  // ESC, may start a sequence
            // Peek for following bytes with a short timeout via fcntl O_NONBLOCK
            var b2: UInt8 = 0
            let flags = fcntl(STDIN_FILENO, F_GETFL, 0)
            _ = fcntl(STDIN_FILENO, F_SETFL, flags | O_NONBLOCK)
            defer { _ = fcntl(STDIN_FILENO, F_SETFL, flags) }
            let n2 = Darwin.read(STDIN_FILENO, &b2, 1)
            guard n2 == 1, b2 == 0x5B /* '[' */ else { return .escape }
            var b3: UInt8 = 0
            let n3 = Darwin.read(STDIN_FILENO, &b3, 1)
            guard n3 == 1 else { return .escape }
            switch b3 {
            case 0x41: return .up
            case 0x42: return .down
            case 0x43: return .right
            case 0x44: return .left
            default: return .escape
            }
        case 0x0A, 0x0D: return .enter
        case 0x20: return .space
        case 0x09: return .tab
        case 0x7F: return .backspace
        default:
            let scalar = Unicode.Scalar(byte)
            return .char(Character(scalar))
        }
    }
}
