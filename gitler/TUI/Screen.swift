//
//  Screen.swift
//  gitler
//
//  Screen buffer for efficient rendering
//

import Foundation

/// A cell in the screen buffer
struct Cell: Equatable {
    var char: Character
    var style: Style
    
    init(char: Character = " ", style: Style = Theme.normal) {
        self.char = char
        self.style = style
    }
    
    static func == (lhs: Cell, rhs: Cell) -> Bool {
        return lhs.char == rhs.char &&
               lhs.style.fg == rhs.style.fg &&
               lhs.style.bg == rhs.style.bg
    }
}

/// Screen buffer for double-buffered rendering
final class Screen {
    private var width: Int
    private var height: Int
    private var buffer: [[Cell]]
    private var previousBuffer: [[Cell]]
    private let terminal: Terminal
    
    /// Current cursor position (1-indexed)
    var cursorRow: Int = 1
    var cursorCol: Int = 1
    
    init(terminal: Terminal = .shared) {
        self.terminal = terminal
        let size = terminal.getSize()
        self.width = size.width
        self.height = size.height
        self.buffer = Screen.createBuffer(width: width, height: height)
        self.previousBuffer = Screen.createBuffer(width: width, height: height)
    }
    
    private static func createBuffer(width: Int, height: Int) -> [[Cell]] {
        let row = [Cell](repeating: Cell(), count: width)
        return [[Cell]](repeating: row, count: height)
    }
    
    // MARK: - Buffer Operations
    
    /// Clear the buffer with default style
    func clear(style: Style = Theme.normal) {
        let cell = Cell(char: " ", style: style)
        for row in 0..<height {
            for col in 0..<width {
                buffer[row][col] = cell
            }
        }
    }
    
    /// Fill buffer with background color
    func fillBackground() {
        clear(style: Theme.normal)
    }
    
    /// Resize buffer if terminal size changed
    func checkResize() {
        let size = terminal.getSize()
        if size.width != width || size.height != height {
            width = size.width
            height = size.height
            buffer = Screen.createBuffer(width: width, height: height)
            previousBuffer = Screen.createBuffer(width: width, height: height)
        }
    }
    
    /// Get current screen dimensions
    var size: (width: Int, height: Int) {
        return (width, height)
    }
    
    // MARK: - Drawing
    
    /// Set a single character at position (1-indexed)
    func set(row: Int, col: Int, char: Character, style: Style = Theme.normal) {
        guard row >= 1 && row <= height && col >= 1 && col <= width else { return }
        buffer[row - 1][col - 1] = Cell(char: char, style: style)
    }
    
    /// Write a string at position (1-indexed), respecting boundaries
    func write(row: Int, col: Int, text: String, style: Style = Theme.normal) {
        guard row >= 1 && row <= height else { return }
        
        var currentCol = col
        for char in text {
            if currentCol > width { break }
            if currentCol >= 1 {
                buffer[row - 1][currentCol - 1] = Cell(char: char, style: style)
            }
            currentCol += 1
        }
    }
    
    /// Write centered text at row
    func writeCentered(row: Int, text: String, style: Style = Theme.normal) {
        let col = max(1, (width - text.count) / 2 + 1)
        write(row: row, col: col, text: text, style: style)
    }
    
    /// Write right-aligned text at row
    func writeRight(row: Int, text: String, style: Style = Theme.normal, padding: Int = 1) {
        let col = max(1, width - text.count - padding + 1)
        write(row: row, col: col, text: text, style: style)
    }
    
    /// Fill a rectangular region
    func fillRect(row: Int, col: Int, width rectWidth: Int, height rectHeight: Int, char: Character = " ", style: Style = Theme.normal) {
        guard rectWidth > 0 && rectHeight > 0 else { return }
        for r in row..<(row + rectHeight) {
            for c in col..<(col + rectWidth) {
                set(row: r, col: c, char: char, style: style)
            }
        }
    }
    
    /// Draw a horizontal line
    func drawHLine(row: Int, col: Int, length: Int, char: Character = Character(Theme.Box.horizontal), style: Style = Theme.border) {
        guard length > 0 else { return }
        for c in col..<(col + length) {
            set(row: row, col: c, char: char, style: style)
        }
    }
    
    /// Draw a vertical line
    func drawVLine(row: Int, col: Int, length: Int, char: Character = Character(Theme.Box.vertical), style: Style = Theme.border) {
        guard length > 0 else { return }
        for r in row..<(row + length) {
            set(row: r, col: col, char: char, style: style)
        }
    }
    
    /// Draw a box/frame
    func drawBox(row: Int, col: Int, width boxWidth: Int, height boxHeight: Int, style: Style = Theme.border) {
        guard boxWidth >= 2 && boxHeight >= 2 else { return }
        
        // Corners
        set(row: row, col: col, char: Character(Theme.Box.topLeft), style: style)
        set(row: row, col: col + boxWidth - 1, char: Character(Theme.Box.topRight), style: style)
        set(row: row + boxHeight - 1, col: col, char: Character(Theme.Box.bottomLeft), style: style)
        set(row: row + boxHeight - 1, col: col + boxWidth - 1, char: Character(Theme.Box.bottomRight), style: style)
        
        // Horizontal lines
        for c in (col + 1)..<(col + boxWidth - 1) {
            set(row: row, col: c, char: Character(Theme.Box.horizontal), style: style)
            set(row: row + boxHeight - 1, col: c, char: Character(Theme.Box.horizontal), style: style)
        }
        
        // Vertical lines
        for r in (row + 1)..<(row + boxHeight - 1) {
            set(row: r, col: col, char: Character(Theme.Box.vertical), style: style)
            set(row: r, col: col + boxWidth - 1, char: Character(Theme.Box.vertical), style: style)
        }
    }
    
    /// Draw a filled box
    func drawFilledBox(row: Int, col: Int, width boxWidth: Int, height boxHeight: Int, style: Style = Theme.border, fillStyle: Style = Theme.normal, title: String? = nil) {
        // Fill interior
        fillRect(row: row + 1, col: col + 1, width: boxWidth - 2, height: boxHeight - 2, style: fillStyle)
        
        // Draw border
        drawBox(row: row, col: col, width: boxWidth, height: boxHeight, style: style)
        
        // Draw title if provided
        if let title = title {
            let titleCol = col + (boxWidth - title.count - 2) / 2
            write(row: row, col: titleCol, text: " \(title) ", style: Theme.title)
        }
    }
    
    // MARK: - Rendering
    
    /// Render buffer to terminal (full refresh)
    func render() {
        terminal.write(ANSI.hideCursor)
        
        var output = ""
        var lastStyle: Style? = nil
        
        for row in 0..<height {
            output += ANSI.moveTo(row: row + 1, col: 1)
            
            for col in 0..<width {
                let cell = buffer[row][col]
                
                // Only emit style codes if style changed
                if lastStyle?.fg != cell.style.fg || lastStyle?.bg != cell.style.bg {
                    output += cell.style.code
                    lastStyle = cell.style
                }
                
                output += String(cell.char)
            }
        }
        
        output += Style.reset.code
        terminal.write(output)
        
        // Copy buffer to previous
        previousBuffer = buffer.map { $0 }
    }
    
    /// Render only changed cells (more efficient for small updates)
    func renderDiff() {
        terminal.write(ANSI.hideCursor)
        
        for row in 0..<height {
            for col in 0..<width {
                let cell = buffer[row][col]
                let prevCell = previousBuffer[row][col]
                
                if cell != prevCell {
                    terminal.moveTo(row: row + 1, col: col + 1)
                    terminal.write(String(cell.char), style: cell.style)
                    previousBuffer[row][col] = cell
                }
            }
        }
        
        terminal.write(Style.reset.code)
    }
    
    /// Force full redraw on next render
    func invalidate() {
        for row in 0..<height {
            for col in 0..<width {
                previousBuffer[row][col] = Cell(char: "\0", style: Style())
            }
        }
    }
}

// MARK: - Convenience Extensions

extension Screen {
    /// Draw a menu separator line
    func drawSeparator(row: Int, col: Int, width: Int, style: Style = Theme.separator) {
        guard width > 0 else { return }
        let line = String(repeating: Theme.Box.horizontal, count: width)
        write(row: row, col: col, text: line, style: style)
    }
    
    /// Draw text with a label
    func drawLabeledText(row: Int, col: Int, label: String, text: String, labelStyle: Style = Theme.subtitle, textStyle: Style = Theme.normal) {
        write(row: row, col: col, text: label, style: labelStyle)
        write(row: row, col: col + label.count, text: text, style: textStyle)
    }
}

