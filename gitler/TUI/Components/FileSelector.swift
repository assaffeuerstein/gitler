//
//  FileSelector.swift
//  gitler
//
//  Multi-select file list component for staging files
//

import Foundation

/// A file item that can be selected
struct FileItem {
    let path: String
    let status: GitFileStatus
    var isSelected: Bool
    
    var displayName: String {
        return path
    }
    
    var statusIndicator: String {
        if let index = status.indexStatus, index != .untracked {
            return index.rawValue
        }
        if let work = status.workTreeStatus {
            return work.rawValue
        }
        return "?"
    }
    
    var statusStyle: Style {
        if status.isStaged {
            return Theme.staged
        }
        if status.isModified {
            return Theme.modified
        }
        if status.isUntracked {
            return Theme.untracked
        }
        return Theme.normal
    }
}

/// Result of file selection
enum FileSelectorResult {
    case selected([String])  // Selected file paths
    case cancelled
}

/// Multi-select file list component
final class FileSelector {
    let title: String
    private(set) var items: [FileItem]
    private var selectedIndex: Int = 0
    private var scrollOffset: Int = 0
    
    private let screen: Screen
    private let terminal: Terminal
    
    // Layout
    var row: Int = 1
    var col: Int = 1
    var width: Int = 60
    var height: Int = 15
    
    init(
        title: String,
        files: [GitFileStatus],
        preselected: Bool = false,
        screen: Screen,
        terminal: Terminal = .shared
    ) {
        self.title = title
        self.items = files.map { FileItem(path: $0.path, status: $0, isSelected: preselected) }
        self.screen = screen
        self.terminal = terminal
    }
    
    // MARK: - Selection
    
    var selectedPaths: [String] {
        return items.filter { $0.isSelected }.map { $0.path }
    }
    
    var selectedCount: Int {
        return items.filter { $0.isSelected }.count
    }
    
    func toggleCurrent() {
        guard selectedIndex >= 0 && selectedIndex < items.count else { return }
        items[selectedIndex].isSelected.toggle()
    }
    
    func selectAll() {
        for i in 0..<items.count {
            items[i].isSelected = true
        }
    }
    
    func deselectAll() {
        for i in 0..<items.count {
            items[i].isSelected = false
        }
    }
    
    // MARK: - Navigation
    
    func moveUp() {
        if selectedIndex > 0 {
            selectedIndex -= 1
            ensureVisible()
        }
    }
    
    func moveDown() {
        if selectedIndex < items.count - 1 {
            selectedIndex += 1
            ensureVisible()
        }
    }
    
    func pageUp() {
        let visibleHeight = height - 4
        selectedIndex = max(0, selectedIndex - visibleHeight)
        ensureVisible()
    }
    
    func pageDown() {
        let visibleHeight = height - 4
        selectedIndex = min(items.count - 1, selectedIndex + visibleHeight)
        ensureVisible()
    }
    
    private func ensureVisible() {
        let visibleHeight = height - 4
        
        if selectedIndex < scrollOffset {
            scrollOffset = selectedIndex
        } else if selectedIndex >= scrollOffset + visibleHeight {
            scrollOffset = selectedIndex - visibleHeight + 1
        }
    }
    
    // MARK: - Drawing
    
    func draw() {
        let size = screen.size
        let dialogWidth = min(width, size.width - 4)
        let dialogHeight = min(height, size.height - 4)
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
        
        // Draw file list
        let listRow = dialogRow + 1
        let listCol = dialogCol + 2
        let listWidth = dialogWidth - 4
        let listHeight = dialogHeight - 4
        
        for i in 0..<listHeight {
            let itemIndex = scrollOffset + i
            let currentRow = listRow + i
            
            if itemIndex < items.count {
                let item = items[itemIndex]
                let isHighlighted = itemIndex == selectedIndex
                
                // Build display string
                var display = ""
                
                // Checkbox
                display += item.isSelected ? "[" + Theme.Symbols.checkmark + "]" : "[ ]"
                display += " "
                
                // Status indicator
                display += item.statusIndicator + " "
                
                // File path (truncated if needed)
                let maxPathLen = listWidth - display.count - 1
                var path = item.path
                if path.count > maxPathLen {
                    path = "..." + String(path.suffix(maxPathLen - 3))
                }
                display += path
                
                // Pad to width
                let padding = max(0, listWidth - display.count)
                display += String(repeating: " ", count: padding)
                
                // Determine style
                let baseStyle = item.statusStyle
                let style: Style
                if isHighlighted {
                    style = Theme.selected
                } else {
                    style = baseStyle
                }
                
                screen.write(row: currentRow, col: listCol, text: display, style: style)
            } else {
                // Empty line
                let emptyLine = String(repeating: " ", count: listWidth)
                screen.write(row: currentRow, col: listCol, text: emptyLine, style: Theme.normal)
            }
        }
        
        // Draw scroll indicators if needed
        if scrollOffset > 0 {
            screen.write(row: listRow, col: dialogCol + dialogWidth - 2, text: Theme.Symbols.arrowUp, style: Theme.subtitle)
        }
        if scrollOffset + listHeight < items.count {
            screen.write(row: listRow + listHeight - 1, col: dialogCol + dialogWidth - 2, text: Theme.Symbols.arrowDown, style: Theme.subtitle)
        }
        
        // Draw footer with hints and count
        let footerRow = dialogRow + dialogHeight - 2
        let selectedText = "Selected: \(selectedCount)/\(items.count)"
        screen.write(row: footerRow, col: listCol, text: selectedText, style: Theme.subtitle)
        
        let hints = "Space: Toggle | A: All | N: None | Enter: Confirm | Esc: Cancel"
        let hintsCol = dialogCol + dialogWidth - hints.count - 2
        screen.write(row: footerRow, col: max(listCol + selectedText.count + 2, hintsCol), text: hints, style: Theme.subtitle)
        
        self.row = dialogRow
        self.col = dialogCol
    }
    
    func run() -> FileSelectorResult {
        guard !items.isEmpty else {
            return .selected([])
        }
        
        while true {
            draw()
            screen.render()
            
            guard let key = terminal.readKey() else { continue }
            
            switch key {
            case .up:
                moveUp()
                
            case .down:
                moveDown()
                
            case .pageUp:
                pageUp()
                
            case .pageDown:
                pageDown()
                
            case .space:
                toggleCurrent()
                moveDown()
                
            case .enter:
                return .selected(selectedPaths)
                
            case .escape:
                return .cancelled
                
            case .char(let c):
                switch c.lowercased() {
                case "a":
                    selectAll()
                case "n":
                    deselectAll()
                default:
                    break
                }
                
            case .home:
                selectedIndex = 0
                scrollOffset = 0
                
            case .end:
                selectedIndex = items.count - 1
                ensureVisible()
                
            default:
                break
            }
        }
    }
}

