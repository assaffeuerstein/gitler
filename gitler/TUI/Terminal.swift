//
//  Terminal.swift
//  gitler
//
//  Core terminal handling: raw mode, ANSI escape codes, and input
//

import Foundation

// MARK: - Key Codes

/// Represents keyboard input events
enum KeyCode: Equatable {
    case char(Character)
    case enter
    case escape
    case backspace
    case delete
    case tab
    case up
    case down
    case left
    case right
    case home
    case end
    case pageUp
    case pageDown
    case space
    case ctrlC
    case ctrlD
    case ctrlZ
    case unknown
}

// MARK: - ANSI Escape Codes

/// ANSI escape code utilities for terminal control
struct ANSI {
    static let escape = "\u{001B}"
    static let csi = "\u{001B}["
    
    // Screen control
    static let clearScreen = "\(csi)2J"
    static let clearLine = "\(csi)2K"
    static let clearToEndOfLine = "\(csi)0K"
    static let clearToEndOfScreen = "\(csi)0J"
    
    // Cursor control
    static let hideCursor = "\(csi)?25l"
    static let showCursor = "\(csi)?25h"
    static let saveCursor = "\(csi)s"
    static let restoreCursor = "\(csi)u"
    static let homeCursor = "\(csi)H"
    
    // Move cursor to position (1-indexed)
    static func moveTo(row: Int, col: Int) -> String {
        return "\(csi)\(row);\(col)H"
    }
    
    static func moveUp(_ n: Int = 1) -> String { "\(csi)\(n)A" }
    static func moveDown(_ n: Int = 1) -> String { "\(csi)\(n)B" }
    static func moveRight(_ n: Int = 1) -> String { "\(csi)\(n)C" }
    static func moveLeft(_ n: Int = 1) -> String { "\(csi)\(n)D" }
    
    // Alternative screen buffer (preserves main screen)
    static let enterAltScreen = "\(csi)?1049h"
    static let exitAltScreen = "\(csi)?1049l"
    
    // Enable/disable mouse tracking (optional)
    static let enableMouse = "\(csi)?1000h"
    static let disableMouse = "\(csi)?1000l"
}

// MARK: - Colors

/// Foreground colors (text)
enum FGColor: Int {
    case black = 30
    case red = 31
    case green = 32
    case yellow = 33
    case blue = 34
    case magenta = 35
    case cyan = 36
    case white = 37
    case `default` = 39
    
    // Bright variants
    case brightBlack = 90
    case brightRed = 91
    case brightGreen = 92
    case brightYellow = 93
    case brightBlue = 94
    case brightMagenta = 95
    case brightCyan = 96
    case brightWhite = 97
    
    var code: String { "\(ANSI.csi)\(rawValue)m" }
}

/// Background colors
enum BGColor: Int {
    case black = 40
    case red = 41
    case green = 42
    case yellow = 43
    case blue = 44
    case magenta = 45
    case cyan = 46
    case white = 47
    case `default` = 49
    
    // Bright variants
    case brightBlack = 100
    case brightRed = 101
    case brightGreen = 102
    case brightYellow = 103
    case brightBlue = 104
    case brightMagenta = 105
    case brightCyan = 106
    case brightWhite = 107
    
    var code: String { "\(ANSI.csi)\(rawValue)m" }
}

/// Text attributes
enum TextAttr: Int {
    case reset = 0
    case bold = 1
    case dim = 2
    case italic = 3
    case underline = 4
    case blink = 5
    case inverse = 7
    case hidden = 8
    case strikethrough = 9
    
    var code: String { "\(ANSI.csi)\(rawValue)m" }
}

// MARK: - Style

/// Combines foreground, background, and attributes into a style
struct Style {
    var fg: FGColor?
    var bg: BGColor?
    var attrs: [TextAttr]
    
    init(fg: FGColor? = nil, bg: BGColor? = nil, attrs: TextAttr...) {
        self.fg = fg
        self.bg = bg
        self.attrs = attrs
    }
    
    var code: String {
        var codes: [String] = []
        for attr in attrs {
            codes.append(attr.code)
        }
        if let fg = fg {
            codes.append(fg.code)
        }
        if let bg = bg {
            codes.append(bg.code)
        }
        return codes.joined()
    }
    
    static let reset = Style(attrs: .reset)
}

// MARK: - Terminal Size

struct TerminalSize {
    let width: Int
    let height: Int
}

// MARK: - Terminal Controller

/// Main terminal controller for raw mode and I/O
final class Terminal {
    private var originalTermios: termios?
    private var isRawMode = false
    private var isAltScreen = false
    
    // File handles
    private let inputHandle = FileHandle.standardInput
    private let outputHandle = FileHandle.standardOutput
    
    // Singleton for convenience
    static let shared = Terminal()
    
    private init() {
        setupSignalHandlers()
    }
    
    deinit {
        restore()
    }
    
    // MARK: - Raw Mode
    
    /// Enable raw terminal mode (no echo, immediate input)
    func enableRawMode() {
        guard !isRawMode else { return }
        
        var raw = termios()
        tcgetattr(inputHandle.fileDescriptor, &raw)
        originalTermios = raw
        
        // Input flags: disable break signal, CR to NL, parity check, strip 8th bit, XON/XOFF
        raw.c_iflag &= ~(UInt(BRKINT) | UInt(ICRNL) | UInt(INPCK) | UInt(ISTRIP) | UInt(IXON))
        
        // Output flags: disable post-processing
        raw.c_oflag &= ~(UInt(OPOST))
        
        // Control flags: set 8-bit chars
        raw.c_cflag |= UInt(CS8)
        
        // Local flags: disable echo, canonical mode, signals, extended input
        raw.c_lflag &= ~(UInt(ECHO) | UInt(ICANON) | UInt(IEXTEN) | UInt(ISIG))
        
        // Control chars: minimum bytes = 0, timeout = 1 (100ms)
        raw.c_cc.16 = 0  // VMIN
        raw.c_cc.17 = 1  // VTIME
        
        tcsetattr(inputHandle.fileDescriptor, TCSAFLUSH, &raw)
        isRawMode = true
    }
    
    /// Disable raw mode and restore original terminal settings
    func disableRawMode() {
        guard isRawMode, var original = originalTermios else { return }
        tcsetattr(inputHandle.fileDescriptor, TCSAFLUSH, &original)
        isRawMode = false
    }
    
    // MARK: - Alternative Screen
    
    /// Enter alternative screen buffer (preserves main terminal content)
    func enterAltScreen() {
        guard !isAltScreen else { return }
        write(ANSI.enterAltScreen)
        isAltScreen = true
    }
    
    /// Exit alternative screen buffer
    func exitAltScreen() {
        guard isAltScreen else { return }
        write(ANSI.exitAltScreen)
        isAltScreen = false
    }
    
    // MARK: - Setup and Teardown
    
    /// Full terminal setup for TUI mode
    func setup() {
        enableRawMode()
        enterAltScreen()
        write(ANSI.hideCursor)
        clearScreen()
    }
    
    /// Restore terminal to original state
    func restore() {
        write(ANSI.showCursor)
        exitAltScreen()
        disableRawMode()
    }
    
    // MARK: - Signal Handlers
    
    private func setupSignalHandlers() {
        // Handle SIGINT (Ctrl+C), SIGTERM, SIGWINCH (resize)
        signal(SIGINT) { _ in
            Terminal.shared.restore()
            exit(0)
        }
        
        signal(SIGTERM) { _ in
            Terminal.shared.restore()
            exit(0)
        }
    }
    
    // MARK: - Output
    
    /// Write string to terminal
    func write(_ str: String) {
        outputHandle.write(Data(str.utf8))
    }
    
    /// Write styled string to terminal
    func write(_ str: String, style: Style) {
        write(style.code)
        write(str)
        write(Style.reset.code)
    }
    
    /// Clear the entire screen
    func clearScreen() {
        write(ANSI.clearScreen)
        write(ANSI.homeCursor)
    }
    
    /// Move cursor to position (1-indexed)
    func moveTo(row: Int, col: Int) {
        write(ANSI.moveTo(row: row, col: col))
    }
    
    /// Print at specific position
    func printAt(row: Int, col: Int, _ str: String, style: Style = Style()) {
        moveTo(row: row, col: col)
        if style.fg != nil || style.bg != nil || !style.attrs.isEmpty {
            write(str, style: style)
        } else {
            write(str)
        }
    }
    
    /// Flush output
    func flush() {
        // FileHandle writes are already synchronized
    }
    
    // MARK: - Input
    
    /// Read a single key from input (blocking with timeout)
    func readKey() -> KeyCode? {
        var buffer = [UInt8](repeating: 0, count: 8)
        let bytesRead = read(inputHandle.fileDescriptor, &buffer, buffer.count)
        
        guard bytesRead > 0 else { return nil }
        
        return parseKeyCode(buffer: buffer, length: bytesRead)
    }
    
    /// Read a key, blocking until one is available
    func waitForKey() -> KeyCode {
        while true {
            if let key = readKey() {
                return key
            }
        }
    }
    
    /// Parse raw bytes into KeyCode
    private func parseKeyCode(buffer: [UInt8], length: Int) -> KeyCode {
        let first = buffer[0]
        
        // Control characters
        switch first {
        case 3: return .ctrlC      // Ctrl+C
        case 4: return .ctrlD      // Ctrl+D (EOF)
        case 9: return .tab        // Tab
        case 10, 13: return .enter // Enter (LF or CR)
        case 26: return .ctrlZ     // Ctrl+Z
        case 27:                   // Escape or escape sequence
            if length == 1 {
                return .escape
            }
            return parseEscapeSequence(buffer: buffer, length: length)
        case 32: return .space     // Space
        case 127: return .backspace // Backspace (DEL)
        default:
            if first >= 32 && first < 127 {
                return .char(Character(UnicodeScalar(first)))
            }
            return .unknown
        }
    }
    
    /// Parse ANSI escape sequences (arrow keys, etc.)
    private func parseEscapeSequence(buffer: [UInt8], length: Int) -> KeyCode {
        guard length >= 3 else { return .escape }
        
        // CSI sequences (ESC [)
        if buffer[1] == 91 { // '['
            switch buffer[2] {
            case 65: return .up      // ESC [ A
            case 66: return .down    // ESC [ B
            case 67: return .right   // ESC [ C
            case 68: return .left    // ESC [ D
            case 72: return .home    // ESC [ H
            case 70: return .end     // ESC [ F
            case 51:                 // ESC [ 3 ~
                if length >= 4 && buffer[3] == 126 {
                    return .delete
                }
            case 53:                 // ESC [ 5 ~
                if length >= 4 && buffer[3] == 126 {
                    return .pageUp
                }
            case 54:                 // ESC [ 6 ~
                if length >= 4 && buffer[3] == 126 {
                    return .pageDown
                }
            default:
                break
            }
        }
        
        // SS3 sequences (ESC O) - some terminals use these for arrows
        if buffer[1] == 79 { // 'O'
            switch buffer[2] {
            case 65: return .up
            case 66: return .down
            case 67: return .right
            case 68: return .left
            case 72: return .home
            case 70: return .end
            default:
                break
            }
        }
        
        return .unknown
    }
    
    // MARK: - Terminal Size
    
    /// Get current terminal dimensions
    func getSize() -> TerminalSize {
        var size = winsize()
        if ioctl(outputHandle.fileDescriptor, TIOCGWINSZ, &size) == 0 {
            return TerminalSize(width: Int(size.ws_col), height: Int(size.ws_row))
        }
        // Fallback defaults
        return TerminalSize(width: 80, height: 24)
    }
}

// MARK: - Convenience Extensions

extension String {
    /// Apply style to string for terminal output
    func styled(_ style: Style) -> String {
        return style.code + self + Style.reset.code
    }
    
    /// Apply foreground color
    func fg(_ color: FGColor) -> String {
        return color.code + self + FGColor.default.code
    }
    
    /// Apply background color
    func bg(_ color: BGColor) -> String {
        return color.code + self + BGColor.default.code
    }
    
    /// Make text bold
    var bold: String {
        return TextAttr.bold.code + self + TextAttr.reset.code
    }
    
    /// Make text dim
    var dim: String {
        return TextAttr.dim.code + self + TextAttr.reset.code
    }
    
    /// Invert colors
    var inverse: String {
        return TextAttr.inverse.code + self + TextAttr.reset.code
    }
}

