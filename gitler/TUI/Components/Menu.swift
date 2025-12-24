//
//  Menu.swift
//  gitler
//
//  Selectable menu component
//

import Foundation

/// A single menu item
struct MenuItem {
    let id: String
    let label: String
    let shortcut: Character?
    let hasSubmenu: Bool
    let isSeparator: Bool
    let isEnabled: Bool
    let action: (() -> Void)?
    
    init(
        id: String,
        label: String,
        shortcut: Character? = nil,
        hasSubmenu: Bool = false,
        isSeparator: Bool = false,
        isEnabled: Bool = true,
        action: (() -> Void)? = nil
    ) {
        self.id = id
        self.label = label
        self.shortcut = shortcut
        self.hasSubmenu = hasSubmenu
        self.isSeparator = isSeparator
        self.isEnabled = isEnabled
        self.action = action
    }
    
    /// Create a separator
    static func separator() -> MenuItem {
        return MenuItem(
            id: "separator-\(UUID().uuidString)",
            label: "",
            shortcut: nil,
            hasSubmenu: false,
            isSeparator: true,
            isEnabled: false,
            action: nil
        )
    }
}

/// Result of menu interaction
enum MenuResult {
    case selected(String)     // Item was selected
    case cancelled            // User pressed ESC
    case submenu(String)      // User wants to enter submenu
}

/// Vertical menu component with keyboard navigation
final class Menu {
    let title: String?
    private(set) var items: [MenuItem]
    private(set) var selectedIndex: Int = 0
    
    private let screen: Screen
    private let terminal: Terminal
    
    // Layout
    var row: Int = 1
    var col: Int = 1
    var width: Int = 40
    var showBorder: Bool = true
    
    init(
        title: String? = nil,
        items: [MenuItem] = [],
        screen: Screen,
        terminal: Terminal = .shared
    ) {
        self.title = title
        self.items = items
        self.screen = screen
        self.terminal = terminal
        
        // Select first enabled item
        selectFirstEnabled()
    }
    
    // MARK: - Item Management
    
    func setItems(_ newItems: [MenuItem]) {
        self.items = newItems
        self.selectedIndex = 0
        selectFirstEnabled()
    }
    
    private func selectFirstEnabled() {
        for (index, item) in items.enumerated() {
            if item.isEnabled && !item.isSeparator {
                selectedIndex = index
                break
            }
        }
    }
    
    var selectedItem: MenuItem? {
        guard selectedIndex >= 0 && selectedIndex < items.count else { return nil }
        return items[selectedIndex]
    }
    
    // MARK: - Navigation
    
    func moveUp() {
        var newIndex = selectedIndex - 1
        while newIndex >= 0 {
            if items[newIndex].isEnabled && !items[newIndex].isSeparator {
                selectedIndex = newIndex
                return
            }
            newIndex -= 1
        }
        // Wrap to bottom
        newIndex = items.count - 1
        while newIndex > selectedIndex {
            if items[newIndex].isEnabled && !items[newIndex].isSeparator {
                selectedIndex = newIndex
                return
            }
            newIndex -= 1
        }
    }
    
    func moveDown() {
        var newIndex = selectedIndex + 1
        while newIndex < items.count {
            if items[newIndex].isEnabled && !items[newIndex].isSeparator {
                selectedIndex = newIndex
                return
            }
            newIndex += 1
        }
        // Wrap to top
        newIndex = 0
        while newIndex < selectedIndex {
            if items[newIndex].isEnabled && !items[newIndex].isSeparator {
                selectedIndex = newIndex
                return
            }
            newIndex += 1
        }
    }
    
    func selectByShortcut(_ char: Character) -> Bool {
        let lowerChar = char.lowercased().first ?? char
        for (index, item) in items.enumerated() {
            if let shortcut = item.shortcut,
               shortcut.lowercased().first == lowerChar,
               item.isEnabled && !item.isSeparator {
                selectedIndex = index
                return true
            }
        }
        return false
    }
    
    // MARK: - Drawing
    
    func draw() {
        let contentWidth = width - (showBorder ? 4 : 2)
        let menuHeight = items.count + (showBorder ? 2 : 0) + (title != nil ? 2 : 0)
        
        // Draw box if needed
        if showBorder {
            screen.drawFilledBox(
                row: row,
                col: col,
                width: width,
                height: menuHeight,
                style: Theme.border,
                fillStyle: Theme.normal,
                title: title
            )
        }
        
        // Draw items
        let startRow = row + (showBorder ? 1 : 0) + (title != nil && !showBorder ? 1 : 0)
        let startCol = col + (showBorder ? 2 : 1)
        
        for (index, item) in items.enumerated() {
            let itemRow = startRow + index
            
            if item.isSeparator {
                // Draw separator
                let sepLine = String(repeating: Theme.Box.horizontal, count: contentWidth)
                screen.write(row: itemRow, col: startCol, text: sepLine, style: Theme.separator)
            } else {
                // Draw menu item
                let isSelected = index == selectedIndex
                let style: Style
                
                if !item.isEnabled {
                    style = Style(fg: Theme.disabled, bg: Theme.background)
                } else if isSelected {
                    style = Theme.selected
                } else {
                    style = Theme.menuItem
                }
                
                // Build item text
                var text = ""
                
                // Selection indicator
                if isSelected {
                    text += Theme.Symbols.arrow + " "
                } else {
                    text += "  "
                }
                
                // Label with optional shortcut underline
                text += item.label
                
                // Pad to width
                let padding = contentWidth - text.count - (item.hasSubmenu ? 2 : 0)
                if padding > 0 {
                    text += String(repeating: " ", count: padding)
                }
                
                // Submenu indicator
                if item.hasSubmenu {
                    text += " " + Theme.Symbols.arrowRight
                }
                
                // Draw the item
                screen.write(row: itemRow, col: startCol, text: text, style: style)
            }
        }
    }
    
    // MARK: - Interactive
    
    /// Run the menu interactively and return the result
    func run() -> MenuResult {
        while true {
            draw()
            screen.render()
            
            guard let key = terminal.readKey() else { continue }
            
            switch key {
            case .up:
                moveUp()
                
            case .down:
                moveDown()
                
            case .enter, .space:
                if let item = selectedItem {
                    if item.hasSubmenu {
                        return .submenu(item.id)
                    }
                    item.action?()
                    return .selected(item.id)
                }
                
            case .escape:
                return .cancelled
                
            case .char(let c):
                if selectByShortcut(c) {
                    if let item = selectedItem {
                        if item.hasSubmenu {
                            return .submenu(item.id)
                        }
                        item.action?()
                        return .selected(item.id)
                    }
                }
                
            case .right:
                // Enter submenu
                if let item = selectedItem, item.hasSubmenu {
                    return .submenu(item.id)
                }
                
            case .left:
                // Exit to parent
                return .cancelled
                
            default:
                break
            }
        }
    }
}

