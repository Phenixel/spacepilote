import Foundation
#if canImport(Darwin)
import Darwin
#endif

enum RawMode {
    private static var saved: termios?
    private static var entered = false

    static func enter() {
        guard !entered else { return }
        var current = termios()
        if tcgetattr(STDIN_FILENO, &current) != 0 { return }
        saved = current
        var raw = current
        // Disable canonical mode (line buffering) and echo.
        raw.c_lflag &= ~UInt(ICANON | ECHO | ISIG)
        // Minimum bytes per read: 1.
        // Note: c_cc is a tuple of 20 UInt8 — access via the proper offset.
        withUnsafeMutableBytes(of: &raw.c_cc) { ptr in
            ptr[Int(VMIN)] = 1
            ptr[Int(VTIME)] = 0
        }
        if tcsetattr(STDIN_FILENO, TCSANOW, &raw) == 0 {
            entered = true
            // Hide cursor, enter alt screen
            print(ANSI.altScreenOn + ANSI.hideCursor, terminator: "")
            fflush(stdout)
        }
    }

    static func exit() {
        guard entered else { return }
        if var s = saved {
            tcsetattr(STDIN_FILENO, TCSANOW, &s)
        }
        print(ANSI.showCursor + ANSI.altScreenOff, terminator: "")
        fflush(stdout)
        entered = false
    }

    static var isActive: Bool { entered }
}

enum SignalHandler {
    private static var installed = false

    static func installCleanup() {
        guard !installed else { return }
        installed = true

        let handler: @convention(c) (Int32) -> Void = { _ in
            RawMode.exit()
            Darwin.exit(130)
        }
        signal(SIGINT, handler)
        signal(SIGTERM, handler)
    }
}
