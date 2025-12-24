//
//  Input.swift
//  gitler
//
//  Input handling utilities and helpers
//

import Foundation

/// Input validation result
enum ValidationResult {
    case valid
    case invalid(String)  // Error message
}

/// Input validators
struct InputValidators {
    
    /// Validate branch name
    static func branchName(_ name: String) -> ValidationResult {
        // Check if empty
        if name.isEmpty {
            return .invalid("Branch name cannot be empty")
        }
        
        // Check for invalid characters
        let validChars = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_./"))
        if name.unicodeScalars.contains(where: { !validChars.contains($0) }) {
            return .invalid("Branch name contains invalid characters")
        }
        
        // Check for invalid patterns
        if name.hasPrefix("-") || name.hasPrefix(".") {
            return .invalid("Branch name cannot start with '-' or '.'")
        }
        
        if name.hasSuffix(".lock") {
            return .invalid("Branch name cannot end with '.lock'")
        }
        
        if name.contains("..") {
            return .invalid("Branch name cannot contain '..'")
        }
        
        if name.contains("~") || name.contains("^") || name.contains(":") || name.contains("\\") {
            return .invalid("Branch name cannot contain ~, ^, :, or \\")
        }
        
        if name.contains(" ") {
            return .invalid("Branch name cannot contain spaces")
        }
        
        return .valid
    }
    
    /// Validate commit message
    static func commitMessage(_ message: String) -> ValidationResult {
        if message.isEmpty {
            return .invalid("Commit message cannot be empty")
        }
        
        if message.count > 72 {
            // Warning for long first lines
            return .valid  // Just a warning, still valid
        }
        
        return .valid
    }
    
    /// Validate remote URL
    static func remoteURL(_ url: String) -> ValidationResult {
        if url.isEmpty {
            return .invalid("Remote URL cannot be empty")
        }
        
        // Basic URL validation
        if url.hasPrefix("https://") || url.hasPrefix("git@") || url.hasPrefix("ssh://") || url.hasPrefix("git://") {
            return .valid
        }
        
        return .invalid("Invalid remote URL format. Use https://, git@, ssh://, or git://")
    }
    
    /// Validate non-empty input
    static func nonEmpty(_ input: String, fieldName: String = "Input") -> ValidationResult {
        if input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .invalid("\(fieldName) cannot be empty")
        }
        return .valid
    }
}

/// Keyboard shortcut definition
struct KeyboardShortcut {
    let key: KeyCode
    let description: String
    let action: () -> Void
    
    init(_ key: KeyCode, description: String, action: @escaping () -> Void) {
        self.key = key
        self.description = description
        self.action = action
    }
}

/// Help text generator for shortcuts
struct HelpText {
    
    static func formatShortcuts(_ shortcuts: [(String, String)]) -> String {
        return shortcuts.map { "\($0.0): \($0.1)" }.joined(separator: " | ")
    }
    
    static let mainMenuHelp = formatShortcuts([
        ("↑↓", "Navigate"),
        ("Enter", "Select"),
        ("Esc", "Exit")
    ])
    
    static let fileListHelp = formatShortcuts([
        ("↑↓", "Navigate"),
        ("Space", "Toggle"),
        ("A", "All"),
        ("N", "None"),
        ("Enter", "Confirm")
    ])
    
    static let dialogHelp = formatShortcuts([
        ("←→", "Switch"),
        ("Enter", "Select"),
        ("Esc", "Cancel")
    ])
    
    static let textInputHelp = formatShortcuts([
        ("Enter", "Submit"),
        ("Esc", "Cancel")
    ])
}

/// Debouncer for input (prevents accidental double-presses)
final class InputDebouncer {
    private var lastInputTime: Date?
    private let minimumInterval: TimeInterval
    
    init(minimumInterval: TimeInterval = 0.05) {
        self.minimumInterval = minimumInterval
    }
    
    func shouldAcceptInput() -> Bool {
        let now = Date()
        
        if let lastTime = lastInputTime {
            if now.timeIntervalSince(lastTime) < minimumInterval {
                return false
            }
        }
        
        lastInputTime = now
        return true
    }
    
    func reset() {
        lastInputTime = nil
    }
}

