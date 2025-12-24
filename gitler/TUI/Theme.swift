//
//  Theme.swift
//  gitler
//
//  DOS-style blue theme colors and styling
//

import Foundation

/// Theme configuration for the DOS-style blue interface
struct Theme {
    // MARK: - Main Colors
    
    /// Primary background color (classic DOS blue)
    static let background = BGColor.blue
    
    /// Primary foreground color (white text)
    static let foreground = FGColor.white
    
    /// Highlighted/selected item background
    static let highlightBg = BGColor.cyan
    
    /// Highlighted/selected item foreground
    static let highlightFg = FGColor.black
    
    /// Secondary text color (for less important info)
    static let secondary = FGColor.brightCyan
    
    /// Accent color for important elements
    static let accent = FGColor.brightYellow
    
    /// Success color
    static let success = FGColor.brightGreen
    
    /// Warning color
    static let warning = FGColor.brightYellow
    
    /// Error color
    static let error = FGColor.brightRed
    
    /// Disabled/inactive color
    static let disabled = FGColor.brightBlack
    
    // MARK: - Predefined Styles
    
    /// Normal text style
    static let normal = Style(fg: foreground, bg: background)
    
    /// Title/header style
    static let title = Style(fg: .brightWhite, bg: background, attrs: .bold)
    
    /// Subtitle style
    static let subtitle = Style(fg: secondary, bg: background)
    
    /// Selected/highlighted item
    static let selected = Style(fg: highlightFg, bg: highlightBg, attrs: .bold)
    
    /// Menu item (not selected)
    static let menuItem = Style(fg: foreground, bg: background)
    
    /// Separator line
    static let separator = Style(fg: secondary, bg: background, attrs: .dim)
    
    /// Status bar style
    static let statusBar = Style(fg: .black, bg: .white)
    
    /// Success message
    static let successStyle = Style(fg: success, bg: background)
    
    /// Warning message
    static let warningStyle = Style(fg: warning, bg: background)
    
    /// Error message
    static let errorStyle = Style(fg: error, bg: background, attrs: .bold)
    
    /// Input field style
    static let input = Style(fg: .black, bg: .white)
    
    /// Border style
    static let border = Style(fg: .brightCyan, bg: background)
    
    /// Dialog box background
    static let dialogBg = BGColor.brightBlue
    
    /// Dialog box style
    static let dialog = Style(fg: .brightWhite, bg: dialogBg)
    
    /// Button style (not focused)
    static let button = Style(fg: .black, bg: .white)
    
    /// Button style (focused)
    static let buttonFocused = Style(fg: .white, bg: .cyan, attrs: .bold)
    
    // MARK: - Git Status Colors
    
    /// Staged file color (green)
    static let staged = Style(fg: .brightGreen, bg: background)
    
    /// Modified file color (yellow)
    static let modified = Style(fg: .brightYellow, bg: background)
    
    /// Untracked file color (red)
    static let untracked = Style(fg: .brightRed, bg: background)
    
    /// Deleted file color
    static let deleted = Style(fg: .red, bg: background)
    
    /// Renamed file color
    static let renamed = Style(fg: .brightCyan, bg: background)
    
    // MARK: - Box Drawing Characters
    
    struct Box {
        // Single line box
        static let topLeft = "┌"
        static let topRight = "┐"
        static let bottomLeft = "└"
        static let bottomRight = "┘"
        static let horizontal = "─"
        static let vertical = "│"
        static let leftT = "├"
        static let rightT = "┤"
        static let topT = "┬"
        static let bottomT = "┴"
        static let cross = "┼"
        
        // Double line box
        static let doubleTopLeft = "╔"
        static let doubleTopRight = "╗"
        static let doubleBottomLeft = "╚"
        static let doubleBottomRight = "╝"
        static let doubleHorizontal = "═"
        static let doubleVertical = "║"
        
        // Mixed (double horizontal, single vertical)
        static let mixedTopLeft = "╒"
        static let mixedTopRight = "╕"
        static let mixedBottomLeft = "╘"
        static let mixedBottomRight = "╛"
    }
    
    // MARK: - UI Symbols
    
    struct Symbols {
        static let arrow = "▶"
        static let arrowRight = "→"
        static let arrowLeft = "←"
        static let arrowUp = "↑"
        static let arrowDown = "↓"
        static let bullet = "•"
        static let checkmark = "✓"
        static let cross = "✗"
        static let star = "★"
        static let diamond = "◆"
        static let square = "■"
        static let squareEmpty = "□"
        static let circle = "●"
        static let circleEmpty = "○"
        static let triangleRight = "▸"
        static let triangleDown = "▾"
        static let ellipsis = "…"
        static let branch = "⎇"
    }
}

// MARK: - Helper Functions

extension Theme {
    /// Fill entire screen with background color
    static func fillBackground(_ terminal: Terminal) {
        let size = terminal.getSize()
        let emptyLine = String(repeating: " ", count: size.width)
        terminal.write(background.code)
        for row in 1...size.height {
            terminal.printAt(row: row, col: 1, emptyLine)
        }
    }
    
    /// Draw a horizontal line
    static func drawHorizontalLine(_ terminal: Terminal, row: Int, col: Int, width: Int, style: Style = border) {
        let line = String(repeating: Box.horizontal, count: width)
        terminal.printAt(row: row, col: col, line, style: style)
    }
    
    /// Draw a box/frame
    static func drawBox(_ terminal: Terminal, row: Int, col: Int, width: Int, height: Int, style: Style = border, title: String? = nil) {
        // Top border
        let top = Box.topLeft + String(repeating: Box.horizontal, count: width - 2) + Box.topRight
        terminal.printAt(row: row, col: col, top, style: style)
        
        // Title (centered)
        if let title = title {
            let titleStart = col + (width - title.count) / 2
            terminal.printAt(row: row, col: titleStart, " \(title) ", style: Theme.title)
        }
        
        // Sides
        for r in (row + 1)..<(row + height - 1) {
            terminal.printAt(row: r, col: col, Box.vertical, style: style)
            terminal.printAt(row: r, col: col + width - 1, Box.vertical, style: style)
        }
        
        // Bottom border
        let bottom = Box.bottomLeft + String(repeating: Box.horizontal, count: width - 2) + Box.bottomRight
        terminal.printAt(row: row + height - 1, col: col, bottom, style: style)
    }
    
    /// Draw a box with interior filled
    static func drawFilledBox(_ terminal: Terminal, row: Int, col: Int, width: Int, height: Int, style: Style = border, fillStyle: Style = normal, title: String? = nil) {
        // Fill interior
        let interior = String(repeating: " ", count: width - 2)
        for r in (row + 1)..<(row + height - 1) {
            terminal.printAt(row: r, col: col + 1, interior, style: fillStyle)
        }
        
        // Draw border on top
        drawBox(terminal, row: row, col: col, width: width, height: height, style: style, title: title)
    }
}

