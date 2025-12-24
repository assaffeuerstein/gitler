//
//  Dialog.swift
//  gitler
//
//  Modal dialog box component
//

import Foundation

/// Button in a dialog
struct DialogButton {
    let label: String
    let id: String
    let isDefault: Bool
    let isCancel: Bool
    
    init(label: String, id: String, isDefault: Bool = false, isCancel: Bool = false) {
        self.label = label
        self.id = id
        self.isDefault = isDefault
        self.isCancel = isCancel
    }
    
    static let ok = DialogButton(label: "[ OK ]", id: "ok", isDefault: true)
    static let cancel = DialogButton(label: "[ Cancel ]", id: "cancel", isCancel: true)
    static let yes = DialogButton(label: "[ Yes ]", id: "yes", isDefault: true)
    static let no = DialogButton(label: "[ No ]", id: "no", isCancel: true)
}

/// Result of a dialog
enum DialogResult {
    case button(String)
    case cancelled
}

/// Modal dialog box component
final class Dialog {
    let title: String
    let message: String
    let buttons: [DialogButton]
    
    private let screen: Screen
    private let terminal: Terminal
    
    private var selectedButton: Int = 0
    
    // Calculated dimensions
    private var dialogWidth: Int = 0
    private var dialogHeight: Int = 0
    private var dialogRow: Int = 0
    private var dialogCol: Int = 0
    
    init(
        title: String,
        message: String,
        buttons: [DialogButton] = [.ok],
        screen: Screen,
        terminal: Terminal = .shared
    ) {
        self.title = title
        self.message = message
        self.buttons = buttons
        self.screen = screen
        self.terminal = terminal
        
        // Select default button
        for (index, button) in buttons.enumerated() {
            if button.isDefault {
                selectedButton = index
                break
            }
        }
        
        calculateDimensions()
    }
    
    private func calculateDimensions() {
        let size = screen.size
        
        // Calculate message lines
        let maxLineWidth = min(size.width - 10, 60)
        let lines = wrapText(message, width: maxLineWidth)
        
        // Dialog dimensions
        let titleWidth = title.count + 4
        let messageWidth = lines.map { $0.count }.max() ?? 0
        let buttonsWidth = buttons.reduce(0) { $0 + $1.label.count + 2 }
        
        dialogWidth = max(titleWidth, messageWidth, buttonsWidth) + 6
        dialogHeight = lines.count + 6  // border + title + padding + message + padding + buttons
        
        // Center on screen
        dialogRow = (size.height - dialogHeight) / 2
        dialogCol = (size.width - dialogWidth) / 2
    }
    
    private func wrapText(_ text: String, width: Int) -> [String] {
        var lines: [String] = []
        var currentLine = ""
        
        for word in text.split(separator: " ") {
            if currentLine.isEmpty {
                currentLine = String(word)
            } else if currentLine.count + 1 + word.count <= width {
                currentLine += " " + word
            } else {
                lines.append(currentLine)
                currentLine = String(word)
            }
        }
        
        if !currentLine.isEmpty {
            lines.append(currentLine)
        }
        
        // Handle explicit newlines
        var result: [String] = []
        for line in lines {
            result.append(contentsOf: line.split(separator: "\n", omittingEmptySubsequences: false).map(String.init))
        }
        
        return result.isEmpty ? [""] : result
    }
    
    func draw() {
        let lines = wrapText(message, width: dialogWidth - 6)
        
        // Draw dialog box
        screen.drawFilledBox(
            row: dialogRow,
            col: dialogCol,
            width: dialogWidth,
            height: dialogHeight,
            style: Theme.border,
            fillStyle: Theme.dialog,
            title: title
        )
        
        // Draw message lines
        let messageStartRow = dialogRow + 2
        for (index, line) in lines.enumerated() {
            let centeredCol = dialogCol + (dialogWidth - line.count) / 2
            screen.write(row: messageStartRow + index, col: centeredCol, text: line, style: Theme.dialog)
        }
        
        // Draw buttons
        let buttonRow = dialogRow + dialogHeight - 2
        let totalButtonWidth = buttons.reduce(0) { $0 + $1.label.count + 2 }
        var buttonCol = dialogCol + (dialogWidth - totalButtonWidth) / 2
        
        for (index, button) in buttons.enumerated() {
            let style = index == selectedButton ? Theme.buttonFocused : Theme.button
            screen.write(row: buttonRow, col: buttonCol, text: button.label, style: style)
            buttonCol += button.label.count + 2
        }
    }
    
    func run() -> DialogResult {
        while true {
            draw()
            screen.render()
            
            guard let key = terminal.readKey() else { continue }
            
            switch key {
            case .left, .up:
                selectedButton = (selectedButton - 1 + buttons.count) % buttons.count
                
            case .right, .down, .tab:
                selectedButton = (selectedButton + 1) % buttons.count
                
            case .enter, .space:
                return .button(buttons[selectedButton].id)
                
            case .escape:
                // Find cancel button or just cancel
                for button in buttons {
                    if button.isCancel {
                        return .button(button.id)
                    }
                }
                return .cancelled
                
            case .char(let c):
                // Quick select by first letter
                let lower = c.lowercased()
                for (index, button) in buttons.enumerated() {
                    if button.label.lowercased().contains(lower) {
                        selectedButton = index
                        return .button(button.id)
                    }
                }
                
            default:
                break
            }
        }
    }
}

// MARK: - Convenience Dialogs

extension Dialog {
    /// Show a simple message dialog
    static func showMessage(
        title: String,
        message: String,
        screen: Screen,
        terminal: Terminal = .shared
    ) {
        let dialog = Dialog(
            title: title,
            message: message,
            buttons: [.ok],
            screen: screen,
            terminal: terminal
        )
        _ = dialog.run()
    }
    
    /// Show a confirmation dialog
    static func confirm(
        title: String,
        message: String,
        screen: Screen,
        terminal: Terminal = .shared
    ) -> Bool {
        let dialog = Dialog(
            title: title,
            message: message,
            buttons: [.yes, .no],
            screen: screen,
            terminal: terminal
        )
        let result = dialog.run()
        
        if case .button(let id) = result {
            return id == "yes"
        }
        return false
    }
    
    /// Show an error dialog
    static func showError(
        message: String,
        screen: Screen,
        terminal: Terminal = .shared
    ) {
        let dialog = Dialog(
            title: "Error",
            message: message,
            buttons: [.ok],
            screen: screen,
            terminal: terminal
        )
        _ = dialog.run()
    }
    
    /// Show a success dialog
    static func showSuccess(
        message: String,
        screen: Screen,
        terminal: Terminal = .shared
    ) {
        let dialog = Dialog(
            title: "Success",
            message: message,
            buttons: [.ok],
            screen: screen,
            terminal: terminal
        )
        _ = dialog.run()
    }
}

