//
//  MessageBox.swift
//  gitler
//
//  Info/error message display component
//

import Foundation

/// Type of message to display
enum MessageType {
    case info
    case success
    case warning
    case error
    
    var style: Style {
        switch self {
        case .info:
            return Theme.dialog
        case .success:
            return Theme.successStyle
        case .warning:
            return Theme.warningStyle
        case .error:
            return Theme.errorStyle
        }
    }
    
    var icon: String {
        switch self {
        case .info:
            return "ℹ"
        case .success:
            return Theme.Symbols.checkmark
        case .warning:
            return "⚠"
        case .error:
            return Theme.Symbols.cross
        }
    }
    
    var title: String {
        switch self {
        case .info:
            return "Information"
        case .success:
            return "Success"
        case .warning:
            return "Warning"
        case .error:
            return "Error"
        }
    }
}

/// Simple message box for displaying information
final class MessageBox {
    let message: String
    let type: MessageType
    let title: String?
    let autoClose: Bool
    let duration: TimeInterval
    
    private let screen: Screen
    private let terminal: Terminal
    
    init(
        message: String,
        type: MessageType = .info,
        title: String? = nil,
        autoClose: Bool = false,
        duration: TimeInterval = 2.0,
        screen: Screen,
        terminal: Terminal = .shared
    ) {
        self.message = message
        self.type = type
        self.title = title ?? type.title
        self.autoClose = autoClose
        self.duration = duration
        self.screen = screen
        self.terminal = terminal
    }
    
    func draw() {
        let size = screen.size
        
        // Calculate dimensions
        let lines = wrapMessage()
        let maxLineWidth = lines.map { $0.count }.max() ?? 0
        let dialogWidth = min(max(maxLineWidth + 6, (title?.count ?? 0) + 6), size.width - 4)
        let dialogHeight = lines.count + 4
        
        let dialogRow = (size.height - dialogHeight) / 2
        let dialogCol = (size.width - dialogWidth) / 2
        
        // Draw box
        screen.drawFilledBox(
            row: dialogRow,
            col: dialogCol,
            width: dialogWidth,
            height: dialogHeight,
            style: Theme.border,
            fillStyle: Theme.normal,
            title: title
        )
        
        // Draw icon and message
        let messageRow = dialogRow + 2
        let messageCol = dialogCol + 3
        
        // Icon
        screen.write(row: messageRow, col: dialogCol + 2, text: type.icon, style: type.style)
        
        // Message lines
        for (index, line) in lines.enumerated() {
            screen.write(row: messageRow + index, col: messageCol + 1, text: line, style: type.style)
        }
    }
    
    private func wrapMessage() -> [String] {
        let maxWidth = min(60, terminal.getSize().width - 10)
        var lines: [String] = []
        var currentLine = ""
        
        for word in message.split(separator: " ") {
            if currentLine.isEmpty {
                currentLine = String(word)
            } else if currentLine.count + 1 + word.count <= maxWidth {
                currentLine += " " + word
            } else {
                lines.append(currentLine)
                currentLine = String(word)
            }
        }
        
        if !currentLine.isEmpty {
            lines.append(currentLine)
        }
        
        return lines.isEmpty ? [""] : lines
    }
    
    func show() {
        draw()
        screen.render()
        
        if autoClose {
            // Wait for duration
            Thread.sleep(forTimeInterval: duration)
        } else {
            // Wait for any key
            _ = terminal.waitForKey()
        }
    }
}

// MARK: - Loading Indicator

/// Simple loading/progress indicator
final class LoadingIndicator {
    let message: String
    private var isRunning = false
    private var animationFrame = 0
    private let frames = ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"]
    
    private let screen: Screen
    private let terminal: Terminal
    
    private var row: Int = 0
    private var col: Int = 0
    
    init(
        message: String,
        screen: Screen,
        terminal: Terminal = .shared
    ) {
        self.message = message
        self.screen = screen
        self.terminal = terminal
    }
    
    func start() {
        isRunning = true
        draw()
    }
    
    func stop() {
        isRunning = false
    }
    
    func update() {
        guard isRunning else { return }
        animationFrame = (animationFrame + 1) % frames.count
        draw()
    }
    
    private func draw() {
        let size = screen.size
        
        let text = frames[animationFrame] + " " + message
        let dialogWidth = text.count + 4
        let dialogHeight = 3
        
        row = (size.height - dialogHeight) / 2
        col = (size.width - dialogWidth) / 2
        
        screen.drawFilledBox(
            row: row,
            col: col,
            width: dialogWidth,
            height: dialogHeight,
            style: Theme.border,
            fillStyle: Theme.normal
        )
        
        screen.write(row: row + 1, col: col + 2, text: text, style: Theme.dialog)
        screen.render()
    }
}

// MARK: - Status Bar

/// Status bar at the bottom of the screen
final class StatusBar {
    var leftText: String = ""
    var centerText: String = ""
    var rightText: String = ""
    var style: Style = Theme.statusBar
    
    private let screen: Screen
    
    init(screen: Screen) {
        self.screen = screen
    }
    
    func draw() {
        let size = screen.size
        let row = size.height
        
        // Fill entire line with background
        let fullLine = String(repeating: " ", count: size.width)
        screen.write(row: row, col: 1, text: fullLine, style: style)
        
        // Left text
        if !leftText.isEmpty {
            screen.write(row: row, col: 2, text: leftText, style: style)
        }
        
        // Center text
        if !centerText.isEmpty {
            let centerCol = (size.width - centerText.count) / 2
            screen.write(row: row, col: centerCol, text: centerText, style: style)
        }
        
        // Right text
        if !rightText.isEmpty {
            let rightCol = size.width - rightText.count - 1
            screen.write(row: row, col: rightCol, text: rightText, style: style)
        }
    }
    
    /// Update with git status info
    func updateWithGitStatus(_ status: GitRepoStatus) {
        if status.isRepo {
            var left = ""
            
            // Branch
            if let branch = status.branch {
                left += Theme.Symbols.branch + " " + branch
            }
            
            // Ahead/behind
            if status.ahead > 0 {
                left += " ↑\(status.ahead)"
            }
            if status.behind > 0 {
                left += " ↓\(status.behind)"
            }
            
            leftText = left
            
            // Status summary
            var center = ""
            if status.isClean {
                center = Theme.Symbols.checkmark + " Clean"
            } else {
                var parts: [String] = []
                if !status.staged.isEmpty {
                    parts.append("+\(status.staged.count)")
                }
                if !status.unstaged.isEmpty {
                    parts.append("~\(status.unstaged.count)")
                }
                if !status.untracked.isEmpty {
                    parts.append("?\(status.untracked.count)")
                }
                center = parts.joined(separator: " ")
            }
            centerText = center
            
            // Remote
            if let remote = status.remote {
                rightText = "Remote: " + remote
            } else {
                rightText = "No remote"
            }
        } else {
            leftText = "Not a git repository"
            centerText = ""
            rightText = "Press 'i' to initialize"
        }
    }
}

