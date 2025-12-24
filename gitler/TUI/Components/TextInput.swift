//
//  TextInput.swift
//  gitler
//
//  Text input field component
//

import Foundation

/// Result of text input
enum TextInputResult {
    case submitted(String)
    case cancelled
}

/// Single-line text input component
final class TextInput {
    let prompt: String
    let placeholder: String
    let isMultiline: Bool
    let maxLength: Int
    
    private(set) var text: String
    private var cursorPosition: Int
    
    private let screen: Screen
    private let terminal: Terminal
    
    // Layout
    var row: Int = 1
    var col: Int = 1
    var width: Int = 40
    var inputRow: Int = 1
    
    init(
        prompt: String,
        placeholder: String = "",
        initialText: String = "",
        isMultiline: Bool = false,
        maxLength: Int = 256,
        screen: Screen,
        terminal: Terminal = .shared
    ) {
        self.prompt = prompt
        self.placeholder = placeholder
        self.text = initialText
        self.cursorPosition = initialText.count
        self.isMultiline = isMultiline
        self.maxLength = maxLength
        self.screen = screen
        self.terminal = terminal
    }
    
    // MARK: - Text Manipulation
    
    private func insertCharacter(_ char: Character) {
        guard text.count < maxLength else { return }
        
        let index = text.index(text.startIndex, offsetBy: cursorPosition)
        text.insert(char, at: index)
        cursorPosition += 1
    }
    
    private func deleteBackward() {
        guard cursorPosition > 0 else { return }
        
        let index = text.index(text.startIndex, offsetBy: cursorPosition - 1)
        text.remove(at: index)
        cursorPosition -= 1
    }
    
    private func deleteForward() {
        guard cursorPosition < text.count else { return }
        
        let index = text.index(text.startIndex, offsetBy: cursorPosition)
        text.remove(at: index)
    }
    
    private func moveCursorLeft() {
        if cursorPosition > 0 {
            cursorPosition -= 1
        }
    }
    
    private func moveCursorRight() {
        if cursorPosition < text.count {
            cursorPosition += 1
        }
    }
    
    private func moveCursorToStart() {
        cursorPosition = 0
    }
    
    private func moveCursorToEnd() {
        cursorPosition = text.count
    }
    
    // MARK: - Drawing
    
    func draw() {
        let size = screen.size
        let dialogWidth = min(width, size.width - 4)
        let dialogHeight = 6
        let dialogRow = (size.height - dialogHeight) / 2
        let dialogCol = (size.width - dialogWidth) / 2
        
        // Draw dialog box
        screen.drawFilledBox(
            row: dialogRow,
            col: dialogCol,
            width: dialogWidth,
            height: dialogHeight,
            style: Theme.border,
            fillStyle: Theme.normal,
            title: prompt
        )
        
        // Draw input field background
        inputRow = dialogRow + 2
        let inputCol = dialogCol + 2
        let inputWidth = dialogWidth - 4
        
        // Background for input
        let inputBg = String(repeating: " ", count: inputWidth)
        screen.write(row: inputRow, col: inputCol, text: inputBg, style: Theme.input)
        
        // Draw text or placeholder
        if text.isEmpty && !placeholder.isEmpty {
            screen.write(row: inputRow, col: inputCol, text: placeholder, style: Style(fg: .brightBlack, bg: .white))
        } else {
            // Calculate visible portion of text
            let visibleWidth = inputWidth - 1
            var displayText = text
            var displayCursor = cursorPosition
            
            // Scroll if cursor is beyond visible area
            if cursorPosition > visibleWidth {
                let offset = cursorPosition - visibleWidth
                displayText = String(text.dropFirst(offset))
                displayCursor = visibleWidth
            }
            
            // Truncate if too long
            if displayText.count > visibleWidth {
                displayText = String(displayText.prefix(visibleWidth))
            }
            
            screen.write(row: inputRow, col: inputCol, text: displayText, style: Theme.input)
            
            // Draw cursor (inverse character or underscore)
            let cursorCol = inputCol + displayCursor
            if displayCursor < displayText.count {
                let idx = displayText.index(displayText.startIndex, offsetBy: displayCursor)
                let cursorChar = String(displayText[idx])
                screen.write(row: inputRow, col: cursorCol, text: cursorChar, style: Style(fg: .white, bg: .black, attrs: .bold))
            } else {
                screen.write(row: inputRow, col: cursorCol, text: "_", style: Style(fg: .black, bg: .white, attrs: .bold))
            }
        }
        
        // Draw hint
        let hint = "Enter: Submit | Esc: Cancel"
        let hintCol = dialogCol + (dialogWidth - hint.count) / 2
        screen.write(row: dialogRow + 4, col: hintCol, text: hint, style: Theme.subtitle)
        
        self.row = dialogRow
        self.col = dialogCol
    }
    
    func run() -> TextInputResult {
        // Show cursor
        terminal.write(ANSI.showCursor)
        
        defer {
            terminal.write(ANSI.hideCursor)
        }
        
        while true {
            draw()
            screen.render()
            
            guard let key = terminal.readKey() else { continue }
            
            switch key {
            case .enter:
                return .submitted(text)
                
            case .escape:
                return .cancelled
                
            case .backspace:
                deleteBackward()
                
            case .delete:
                deleteForward()
                
            case .left:
                moveCursorLeft()
                
            case .right:
                moveCursorRight()
                
            case .home:
                moveCursorToStart()
                
            case .end:
                moveCursorToEnd()
                
            case .char(let c):
                insertCharacter(c)
                
            case .space:
                insertCharacter(" ")
                
            default:
                break
            }
        }
    }
}

// MARK: - Multi-line Text Input

/// Multi-line text input for commit messages etc.
final class MultiLineTextInput {
    let title: String
    let placeholder: String
    let maxLines: Int
    
    private(set) var lines: [String]
    private var currentLine: Int = 0
    private var cursorPosition: Int = 0
    
    private let screen: Screen
    private let terminal: Terminal
    
    init(
        title: String,
        placeholder: String = "",
        initialText: String = "",
        maxLines: Int = 10,
        screen: Screen,
        terminal: Terminal = .shared
    ) {
        self.title = title
        self.placeholder = placeholder
        self.maxLines = maxLines
        self.screen = screen
        self.terminal = terminal
        
        if initialText.isEmpty {
            self.lines = [""]
        } else {
            self.lines = initialText.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        }
    }
    
    var text: String {
        return lines.joined(separator: "\n")
    }
    
    private func insertCharacter(_ char: Character) {
        let line = lines[currentLine]
        let index = line.index(line.startIndex, offsetBy: cursorPosition)
        var newLine = line
        newLine.insert(char, at: index)
        lines[currentLine] = newLine
        cursorPosition += 1
    }
    
    private func insertNewline() {
        guard lines.count < maxLines else { return }
        
        let line = lines[currentLine]
        let splitIndex = line.index(line.startIndex, offsetBy: cursorPosition)
        let beforeCursor = String(line[..<splitIndex])
        let afterCursor = String(line[splitIndex...])
        
        lines[currentLine] = beforeCursor
        lines.insert(afterCursor, at: currentLine + 1)
        currentLine += 1
        cursorPosition = 0
    }
    
    private func deleteBackward() {
        if cursorPosition > 0 {
            let line = lines[currentLine]
            let index = line.index(line.startIndex, offsetBy: cursorPosition - 1)
            var newLine = line
            newLine.remove(at: index)
            lines[currentLine] = newLine
            cursorPosition -= 1
        } else if currentLine > 0 {
            // Merge with previous line
            let currentContent = lines[currentLine]
            lines.remove(at: currentLine)
            currentLine -= 1
            cursorPosition = lines[currentLine].count
            lines[currentLine] += currentContent
        }
    }
    
    func draw() {
        let size = screen.size
        let dialogWidth = min(60, size.width - 4)
        let dialogHeight = maxLines + 6
        let dialogRow = (size.height - dialogHeight) / 2
        let dialogCol = (size.width - dialogWidth) / 2
        
        // Draw dialog box
        screen.drawFilledBox(
            row: dialogRow,
            col: dialogCol,
            width: dialogWidth,
            height: dialogHeight,
            style: Theme.border,
            fillStyle: Theme.normal,
            title: title
        )
        
        // Draw text area
        let textRow = dialogRow + 2
        let textCol = dialogCol + 2
        let textWidth = dialogWidth - 4
        
        for i in 0..<maxLines {
            let row = textRow + i
            let lineText = i < lines.count ? lines[i] : ""
            let displayText = String(lineText.prefix(textWidth))
            let padding = String(repeating: " ", count: max(0, textWidth - displayText.count))
            
            screen.write(row: row, col: textCol, text: displayText + padding, style: Theme.input)
            
            // Draw cursor
            if i == currentLine {
                let cursorCol = textCol + min(cursorPosition, textWidth - 1)
                if cursorPosition < displayText.count {
                    let idx = displayText.index(displayText.startIndex, offsetBy: cursorPosition)
                    let cursorChar = String(displayText[idx])
                    screen.write(row: row, col: cursorCol, text: cursorChar, style: Style(fg: .white, bg: .black, attrs: .bold))
                } else {
                    screen.write(row: row, col: cursorCol, text: "_", style: Style(fg: .black, bg: .white, attrs: .bold))
                }
            }
        }
        
        // Draw hint
        let hint = "Ctrl+D: Submit | Esc: Cancel"
        let hintCol = dialogCol + (dialogWidth - hint.count) / 2
        screen.write(row: dialogRow + dialogHeight - 2, col: hintCol, text: hint, style: Theme.subtitle)
    }
    
    func run() -> TextInputResult {
        terminal.write(ANSI.showCursor)
        
        defer {
            terminal.write(ANSI.hideCursor)
        }
        
        while true {
            draw()
            screen.render()
            
            guard let key = terminal.readKey() else { continue }
            
            switch key {
            case .ctrlD:
                return .submitted(text)
                
            case .escape:
                return .cancelled
                
            case .enter:
                insertNewline()
                
            case .backspace:
                deleteBackward()
                
            case .up:
                if currentLine > 0 {
                    currentLine -= 1
                    cursorPosition = min(cursorPosition, lines[currentLine].count)
                }
                
            case .down:
                if currentLine < lines.count - 1 {
                    currentLine += 1
                    cursorPosition = min(cursorPosition, lines[currentLine].count)
                }
                
            case .left:
                if cursorPosition > 0 {
                    cursorPosition -= 1
                }
                
            case .right:
                if cursorPosition < lines[currentLine].count {
                    cursorPosition += 1
                }
                
            case .home:
                cursorPosition = 0
                
            case .end:
                cursorPosition = lines[currentLine].count
                
            case .char(let c):
                insertCharacter(c)
                
            case .space:
                insertCharacter(" ")
                
            default:
                break
            }
        }
    }
}

