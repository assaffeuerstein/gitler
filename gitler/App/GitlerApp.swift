//
//  GitlerApp.swift
//  gitler
//
//  Main application controller
//

import Foundation

/// Main application class
final class GitlerApp {
    private let state: AppState
    private let terminal: Terminal
    private let screen: Screen
    
    init() {
        self.terminal = Terminal.shared
        self.state = AppState(terminal: terminal)
        self.screen = state.screen
    }
    
    // MARK: - Application Lifecycle
    
    func run() {
        // Setup terminal
        terminal.setup()
        
        defer {
            terminal.restore()
        }
        
        // Main application loop
        while state.isRunning {
            // Check for terminal resize
            screen.checkResize()
            
            // Refresh git status periodically
            state.refreshStatus()
            
            // Draw current screen
            drawCurrentScreen()
            
            // Render to terminal
            screen.render()
            
            // Handle input for current screen
            handleCurrentScreen()
        }
    }
    
    // MARK: - Screen Drawing
    
    private func drawCurrentScreen() {
        screen.fillBackground()
        
        switch state.currentScreen {
        case .mainMenu:
            drawMainMenu()
        case .status:
            drawStatusView()
        case .stageFiles:
            // Handled in runStageFiles
            break
        case .commit:
            // Handled in runCommit
            break
        case .branchMenu:
            drawBranchMenu()
        case .stashMenu:
            drawStashMenu()
        case .logViewer:
            drawLogViewer()
        case .initRepo:
            // Handled inline
            break
        default:
            drawMainMenu()
        }
        
        // Always draw status bar
        state.statusBar.draw()
    }
    
    // MARK: - Main Menu
    
    private func drawMainMenu() {
        // Header
        drawHeader()
        
        // Note: Menu drawing is handled by the Menu component in handleMainMenu
    }
    
    private func drawHeader() {
        let size = screen.size
        let title = "GITLER v1.0"
        let subtitle = "Git Helper for Humans"
        
        // Draw centered title
        screen.writeCentered(row: 2, text: title, style: Theme.title)
        screen.writeCentered(row: 3, text: subtitle, style: Theme.subtitle)
        
        // Separator
        let sepWidth = min(60, size.width - 4)
        let sepCol = (size.width - sepWidth) / 2 + 1
        screen.drawHLine(row: 4, col: sepCol, length: sepWidth, style: Theme.border)
    }
    
    private func handleMainMenu() {
        let items = buildMainMenuItems()
        
        let menu = Menu(
            title: nil,
            items: items,
            screen: screen,
            terminal: terminal
        )
        
        // Position menu
        let size = screen.size
        menu.row = 5
        menu.col = (size.width - 50) / 2
        menu.width = 50
        menu.showBorder = true
        
        drawHeader()
        
        let result = menu.run()
        
        switch result {
        case .selected(let id):
            handleMainMenuSelection(id)
        case .submenu(let id):
            handleMainMenuSelection(id)
        case .cancelled:
            if state.confirm(title: "Exit", message: "Are you sure you want to exit Gitler?") {
                state.isRunning = false
            }
        }
    }
    
    private func buildMainMenuItems() -> [MenuItem] {
        var items: [MenuItem] = []
        
        if state.gitStatus.isRepo {
            items.append(MenuItem(id: "status", label: "View Status", shortcut: "s"))
            items.append(MenuItem(id: "stage", label: "Stage Files", shortcut: "a"))
            items.append(MenuItem(id: "commit", label: "Commit Changes", shortcut: "c"))
            items.append(MenuItem(id: "push", label: "Push to Remote", shortcut: "p"))
            items.append(MenuItem(id: "pull", label: "Pull from Remote", shortcut: "l"))
            items.append(.separator())
            items.append(MenuItem(id: "branches", label: "Branch Management", shortcut: "b", hasSubmenu: true))
            items.append(MenuItem(id: "stash", label: "Stash Changes", shortcut: "t", hasSubmenu: true))
            items.append(MenuItem(id: "log", label: "View Commit Log", shortcut: "g"))
            items.append(.separator())
            items.append(MenuItem(id: "discard", label: "Discard All Changes", shortcut: "d"))
        } else {
            items.append(MenuItem(id: "init", label: "Initialize Git Repository", shortcut: "i"))
        }
        
        items.append(.separator())
        items.append(MenuItem(id: "exit", label: "Exit", shortcut: "q"))
        
        return items
    }
    
    private func handleMainMenuSelection(_ id: String) {
        switch id {
        case "status":
            runStatusView()
            
        case "stage":
            runStageFiles()
            
        case "commit":
            runCommit()
            
        case "push":
            runPush()
            
        case "pull":
            runPull()
            
        case "branches":
            state.navigateTo(.branchMenu)
            
        case "stash":
            state.navigateTo(.stashMenu)
            
        case "log":
            runLogViewer()
            
        case "discard":
            runDiscardChanges()
            
        case "init":
            runInitRepo()
            
        case "exit":
            if state.confirm(title: "Exit", message: "Are you sure you want to exit Gitler?") {
                state.isRunning = false
            }
            
        default:
            break
        }
    }
    
    // MARK: - Status View
    
    private func drawStatusView() {
        drawHeader()
        
        let status = state.gitStatus
        let size = screen.size
        
        let boxWidth = min(70, size.width - 4)
        let boxCol = (size.width - boxWidth) / 2
        var currentRow = 6
        
        // Branch info
        screen.write(row: currentRow, col: boxCol, text: "Branch: ", style: Theme.subtitle)
        screen.write(row: currentRow, col: boxCol + 8, text: status.branch ?? "N/A", style: Theme.normal)
        currentRow += 2
        
        // Staged files
        screen.write(row: currentRow, col: boxCol, text: "Staged Changes (\(status.staged.count)):", style: Theme.staged)
        currentRow += 1
        
        if status.staged.isEmpty {
            screen.write(row: currentRow, col: boxCol + 2, text: "(none)", style: Theme.subtitle)
            currentRow += 1
        } else {
            for file in status.staged.prefix(5) {
                screen.write(row: currentRow, col: boxCol + 2, text: "  \(file.path)", style: Theme.staged)
                currentRow += 1
            }
            if status.staged.count > 5 {
                screen.write(row: currentRow, col: boxCol + 2, text: "  ... and \(status.staged.count - 5) more", style: Theme.subtitle)
                currentRow += 1
            }
        }
        
        currentRow += 1
        
        // Unstaged files
        screen.write(row: currentRow, col: boxCol, text: "Unstaged Changes (\(status.unstaged.count)):", style: Theme.modified)
        currentRow += 1
        
        if status.unstaged.isEmpty {
            screen.write(row: currentRow, col: boxCol + 2, text: "(none)", style: Theme.subtitle)
            currentRow += 1
        } else {
            for file in status.unstaged.prefix(5) {
                screen.write(row: currentRow, col: boxCol + 2, text: "  \(file.path)", style: Theme.modified)
                currentRow += 1
            }
            if status.unstaged.count > 5 {
                screen.write(row: currentRow, col: boxCol + 2, text: "  ... and \(status.unstaged.count - 5) more", style: Theme.subtitle)
                currentRow += 1
            }
        }
        
        currentRow += 1
        
        // Untracked files
        screen.write(row: currentRow, col: boxCol, text: "Untracked Files (\(status.untracked.count)):", style: Theme.untracked)
        currentRow += 1
        
        if status.untracked.isEmpty {
            screen.write(row: currentRow, col: boxCol + 2, text: "(none)", style: Theme.subtitle)
        } else {
            for file in status.untracked.prefix(5) {
                screen.write(row: currentRow, col: boxCol + 2, text: "  \(file.path)", style: Theme.untracked)
                currentRow += 1
            }
            if status.untracked.count > 5 {
                screen.write(row: currentRow, col: boxCol + 2, text: "  ... and \(status.untracked.count - 5) more", style: Theme.subtitle)
            }
        }
        
        // Instructions
        let hint = "Press any key to go back"
        screen.writeCentered(row: size.height - 2, text: hint, style: Theme.subtitle)
    }
    
    private func runStatusView() {
        screen.fillBackground()
        drawStatusView()
        state.statusBar.draw()
        screen.render()
        
        _ = terminal.waitForKey()
    }
    
    // MARK: - Stage Files
    
    private func runStageFiles() {
        state.refreshStatus()
        
        // Combine unstaged and untracked files
        var files: [GitFileStatus] = []
        files.append(contentsOf: state.gitStatus.unstaged)
        files.append(contentsOf: state.gitStatus.untracked)
        
        if files.isEmpty {
            state.showMessage("No files to stage", type: .info)
            return
        }
        
        screen.fillBackground()
        drawHeader()
        
        let selector = FileSelector(
            title: "Select Files to Stage",
            files: files,
            screen: screen,
            terminal: terminal
        )
        
        let result = selector.run()
        
        switch result {
        case .selected(let paths):
            if paths.isEmpty {
                return
            }
            
            let stageResult = state.gitService.stageFiles(paths)
            if stageResult.success {
                state.showSuccess("Staged \(paths.count) file(s)")
                state.refreshStatus()
            } else {
                state.showError("Failed to stage files: \(stageResult.stderr)")
            }
            
        case .cancelled:
            break
        }
    }
    
    // MARK: - Commit
    
    private func runCommit() {
        state.refreshStatus()
        
        if state.gitStatus.staged.isEmpty {
            // Ask if they want to stage all first
            let stageAll = state.confirm(
                title: "No Staged Files",
                message: "No files are staged. Would you like to stage all changes first?"
            )
            
            if stageAll {
                let result = state.gitService.stageAll()
                if !result.success {
                    state.showError("Failed to stage files: \(result.stderr)")
                    return
                }
                state.refreshStatus()
                
                if state.gitStatus.staged.isEmpty {
                    state.showMessage("No changes to commit", type: .info)
                    return
                }
            } else {
                return
            }
        }
        
        // Get commit message
        guard let message = state.getInput(prompt: "Commit Message", placeholder: "Enter your commit message") else {
            return
        }
        
        // Commit
        let result = state.gitService.commit(message: message)
        
        if result.success {
            state.showSuccess("Changes committed successfully!")
            state.refreshStatus()
        } else {
            state.showError("Commit failed: \(result.stderr)")
        }
    }
    
    // MARK: - Push
    
    private func runPush() {
        guard state.gitStatus.remote != nil else {
            // No remote configured
            let addRemote = state.confirm(
                title: "No Remote",
                message: "No remote repository configured. Would you like to add one?"
            )
            
            if addRemote {
                runAddRemote()
            }
            return
        }
        
        // Show loading and push
        screen.fillBackground()
        drawHeader()
        
        let loader = LoadingIndicator(message: "Pushing to remote...", screen: screen, terminal: terminal)
        loader.start()
        screen.render()
        
        let result = state.gitService.pushCurrentBranch()
        
        loader.stop()
        
        if result.success {
            state.showSuccess("Pushed successfully!")
        } else {
            state.showError("Push failed: \(result.stderr)")
        }
        
        state.refreshStatus()
    }
    
    // MARK: - Pull
    
    private func runPull() {
        guard state.gitStatus.remote != nil else {
            state.showError("No remote repository configured")
            return
        }
        
        screen.fillBackground()
        drawHeader()
        
        let loader = LoadingIndicator(message: "Pulling from remote...", screen: screen, terminal: terminal)
        loader.start()
        screen.render()
        
        let result = state.gitService.pull()
        
        loader.stop()
        
        if result.success {
            state.showSuccess("Pulled successfully!\n\(result.stdout)")
        } else {
            state.showError("Pull failed: \(result.stderr)")
        }
        
        state.refreshStatus()
    }
    
    // MARK: - Branch Menu
    
    private func drawBranchMenu() {
        drawHeader()
    }
    
    private func handleBranchMenu() {
        let items = [
            MenuItem(id: "create", label: "Create New Branch", shortcut: "c"),
            MenuItem(id: "switch", label: "Switch Branch", shortcut: "s"),
            MenuItem(id: "rename", label: "Rename Current Branch", shortcut: "r"),
            MenuItem(id: "delete", label: "Delete Branch", shortcut: "d"),
            .separator(),
            MenuItem(id: "back", label: "Back to Main Menu", shortcut: "b")
        ]
        
        let menu = Menu(
            title: "Branch Management",
            items: items,
            screen: screen,
            terminal: terminal
        )
        
        let size = screen.size
        menu.row = 6
        menu.col = (size.width - 45) / 2
        menu.width = 45
        
        drawHeader()
        
        let result = menu.run()
        
        switch result {
        case .selected(let id):
            handleBranchMenuSelection(id)
        case .submenu(_), .cancelled:
            state.resetToMainMenu()
        }
    }
    
    private func handleBranchMenuSelection(_ id: String) {
        switch id {
        case "create":
            runCreateBranch()
        case "switch":
            runSwitchBranch()
        case "rename":
            runRenameBranch()
        case "delete":
            runDeleteBranch()
        case "back":
            state.resetToMainMenu()
        default:
            break
        }
    }
    
    private func runCreateBranch() {
        guard let name = state.getInput(prompt: "New Branch Name", placeholder: "feature/my-feature") else {
            return
        }
        
        // Validate branch name (basic check)
        let invalidChars = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_/")).inverted
        if name.rangeOfCharacter(from: invalidChars) != nil {
            state.showError("Invalid branch name. Use only letters, numbers, dashes, underscores, and slashes.")
            return
        }
        
        let checkout = state.confirm(
            title: "Switch Branch",
            message: "Switch to the new branch '\(name)' after creating it?"
        )
        
        let result = state.gitService.createBranch(name, checkout: checkout)
        
        if result.success {
            state.showSuccess("Branch '\(name)' created" + (checkout ? " and checked out" : ""))
            state.refreshStatus()
        } else {
            state.showError("Failed to create branch: \(result.stderr)")
        }
    }
    
    private func runSwitchBranch() {
        state.refreshBranches()
        
        let localBranches = state.branches.filter { !$0.isRemote }
        
        if localBranches.isEmpty {
            state.showMessage("No branches available", type: .info)
            return
        }
        
        let items = localBranches.map { branch in
            let label = branch.isCurrent ? "\(Theme.Symbols.checkmark) \(branch.name)" : "  \(branch.name)"
            return MenuItem(
                id: branch.name,
                label: label,
                isEnabled: !branch.isCurrent
            )
        }
        
        let menu = Menu(
            title: "Switch Branch",
            items: items,
            screen: screen,
            terminal: terminal
        )
        
        let size = screen.size
        menu.row = 6
        menu.col = (size.width - 45) / 2
        menu.width = 45
        
        screen.fillBackground()
        drawHeader()
        
        let result = menu.run()
        
        switch result {
        case .selected(let branchName):
            let switchResult = state.gitService.switchBranch(branchName)
            if switchResult.success {
                state.showSuccess("Switched to branch '\(branchName)'")
                state.refreshStatus()
            } else {
                state.showError("Failed to switch branch: \(switchResult.stderr)")
            }
        case .submenu(_), .cancelled:
            break
        }
    }
    
    private func runRenameBranch() {
        guard let currentBranch = state.gitStatus.branch else {
            state.showError("Cannot determine current branch")
            return
        }
        
        guard let newName = state.getInput(
            prompt: "New Name for '\(currentBranch)'",
            placeholder: "new-branch-name"
        ) else {
            return
        }
        
        let result = state.gitService.renameBranch(to: newName)
        
        if result.success {
            state.showSuccess("Branch renamed to '\(newName)'")
            state.refreshStatus()
        } else {
            state.showError("Failed to rename branch: \(result.stderr)")
        }
    }
    
    private func runDeleteBranch() {
        state.refreshBranches()
        
        let deletableBranches = state.branches.filter { !$0.isRemote && !$0.isCurrent }
        
        if deletableBranches.isEmpty {
            state.showMessage("No branches available to delete", type: .info)
            return
        }
        
        let items = deletableBranches.map { branch in
            MenuItem(id: branch.name, label: branch.name)
        }
        
        let menu = Menu(
            title: "Delete Branch",
            items: items,
            screen: screen,
            terminal: terminal
        )
        
        let size = screen.size
        menu.row = 6
        menu.col = (size.width - 45) / 2
        menu.width = 45
        
        screen.fillBackground()
        drawHeader()
        
        let result = menu.run()
        
        switch result {
        case .selected(let branchName):
            let confirmed = state.confirm(
                title: "Delete Branch",
                message: "Are you sure you want to delete branch '\(branchName)'?"
            )
            
            if confirmed {
                let deleteResult = state.gitService.deleteBranch(branchName)
                if deleteResult.success {
                    state.showSuccess("Branch '\(branchName)' deleted")
                    state.refreshBranches()
                } else {
                    // Try force delete
                    let forceDelete = state.confirm(
                        title: "Branch Not Merged",
                        message: "Branch has unmerged changes. Force delete?"
                    )
                    
                    if forceDelete {
                        let forceResult = state.gitService.deleteBranch(branchName, force: true)
                        if forceResult.success {
                            state.showSuccess("Branch '\(branchName)' force deleted")
                            state.refreshBranches()
                        } else {
                            state.showError("Failed to delete branch: \(forceResult.stderr)")
                        }
                    }
                }
            }
            
        case .submenu(_), .cancelled:
            break
        }
    }
    
    // MARK: - Stash Menu
    
    private func drawStashMenu() {
        drawHeader()
    }
    
    private func handleStashMenu() {
        state.refreshStashes()
        
        let items = [
            MenuItem(id: "stash", label: "Stash Current Changes", shortcut: "s"),
            MenuItem(id: "pop", label: "Pop Latest Stash", shortcut: "p", isEnabled: !state.stashes.isEmpty),
            MenuItem(id: "list", label: "View Stash List", shortcut: "l", isEnabled: !state.stashes.isEmpty),
            MenuItem(id: "clear", label: "Clear All Stashes", shortcut: "c", isEnabled: !state.stashes.isEmpty),
            .separator(),
            MenuItem(id: "back", label: "Back to Main Menu", shortcut: "b")
        ]
        
        let menu = Menu(
            title: "Stash Management",
            items: items,
            screen: screen,
            terminal: terminal
        )
        
        let size = screen.size
        menu.row = 6
        menu.col = (size.width - 45) / 2
        menu.width = 45
        
        drawHeader()
        
        let result = menu.run()
        
        switch result {
        case .selected(let id):
            handleStashMenuSelection(id)
        case .submenu(_), .cancelled:
            state.resetToMainMenu()
        }
    }
    
    private func handleStashMenuSelection(_ id: String) {
        switch id {
        case "stash":
            runStashChanges()
        case "pop":
            runStashPop()
        case "list":
            runStashList()
        case "clear":
            runStashClear()
        case "back":
            state.resetToMainMenu()
        default:
            break
        }
    }
    
    private func runStashChanges() {
        let message = state.getInput(prompt: "Stash Message (optional)", placeholder: "WIP: description")
        
        let result = state.gitService.stash(message: message)
        
        if result.success {
            state.showSuccess("Changes stashed successfully")
            state.refreshStatus()
            state.refreshStashes()
        } else {
            state.showError("Failed to stash: \(result.stderr)")
        }
    }
    
    private func runStashPop() {
        let result = state.gitService.stashPop()
        
        if result.success {
            state.showSuccess("Stash applied and removed")
            state.refreshStatus()
            state.refreshStashes()
        } else {
            state.showError("Failed to pop stash: \(result.stderr)")
        }
    }
    
    private func runStashList() {
        state.refreshStashes()
        
        if state.stashes.isEmpty {
            state.showMessage("No stashes found", type: .info)
            return
        }
        
        let items = state.stashes.map { stash in
            let label = "stash@{\(stash.index)}: \(stash.message)"
            return MenuItem(id: "stash-\(stash.index)", label: String(label.prefix(45)))
        }
        
        let menu = Menu(
            title: "Stash List",
            items: items,
            screen: screen,
            terminal: terminal
        )
        
        let size = screen.size
        menu.row = 6
        menu.col = (size.width - 50) / 2
        menu.width = 50
        
        screen.fillBackground()
        drawHeader()
        
        let result = menu.run()
        
        switch result {
        case .selected(let id):
            if let indexStr = id.split(separator: "-").last,
               let index = Int(indexStr) {
                let apply = state.confirm(
                    title: "Apply Stash",
                    message: "Apply stash@{\(index)}? (The stash will be removed after applying)"
                )
                
                if apply {
                    let popResult = state.gitService.stashPop(index: index)
                    if popResult.success {
                        state.showSuccess("Stash applied")
                        state.refreshStatus()
                    } else {
                        state.showError("Failed to apply stash: \(popResult.stderr)")
                    }
                }
            }
        case .submenu(_), .cancelled:
            break
        }
    }
    
    private func runStashClear() {
        let confirmed = state.confirm(
            title: "Clear All Stashes",
            message: "This will permanently delete all stashed changes. Are you sure?"
        )
        
        if confirmed {
            let result = state.gitService.stashClear()
            if result.success {
                state.showSuccess("All stashes cleared")
                state.refreshStashes()
            } else {
                state.showError("Failed to clear stashes: \(result.stderr)")
            }
        }
    }
    
    // MARK: - Log Viewer
    
    private func drawLogViewer() {
        drawHeader()
        
        let size = screen.size
        var currentRow = 6
        
        screen.writeCentered(row: currentRow, text: "Recent Commits", style: Theme.title)
        currentRow += 2
        
        state.refreshCommits()
        
        if state.commits.isEmpty {
            screen.writeCentered(row: currentRow, text: "No commits yet", style: Theme.subtitle)
        } else {
            let boxWidth = min(70, size.width - 4)
            let boxCol = (size.width - boxWidth) / 2
            
            for commit in state.commits.prefix(10) {
                let hashStyle = Style(fg: .brightYellow, bg: Theme.background)
                let messageStyle = Theme.normal
                let dateStyle = Theme.subtitle
                
                screen.write(row: currentRow, col: boxCol, text: commit.shortHash, style: hashStyle)
                screen.write(row: currentRow, col: boxCol + 9, text: String(commit.message.prefix(40)), style: messageStyle)
                currentRow += 1
                
                screen.write(row: currentRow, col: boxCol + 2, text: "\(commit.author) - \(commit.date)", style: dateStyle)
                currentRow += 2
            }
        }
        
        screen.writeCentered(row: size.height - 2, text: "Press any key to go back", style: Theme.subtitle)
    }
    
    private func runLogViewer() {
        screen.fillBackground()
        drawLogViewer()
        state.statusBar.draw()
        screen.render()
        
        _ = terminal.waitForKey()
    }
    
    // MARK: - Discard Changes
    
    private func runDiscardChanges() {
        let hasChanges = !state.gitStatus.unstaged.isEmpty || !state.gitStatus.untracked.isEmpty
        
        if !hasChanges {
            state.showMessage("No changes to discard", type: .info)
            return
        }
        
        let confirmed = state.confirm(
            title: "Discard All Changes",
            message: "This will permanently discard all uncommitted changes. This cannot be undone. Are you sure?"
        )
        
        if confirmed {
            // Reset tracked files
            var result = state.gitService.resetHard()
            
            if result.success {
                // Clean untracked files
                result = state.gitService.cleanUntracked()
            }
            
            if result.success {
                state.showSuccess("All changes discarded")
                state.refreshStatus()
            } else {
                state.showError("Failed to discard changes: \(result.stderr)")
            }
        }
    }
    
    // MARK: - Init Repo
    
    private func runInitRepo() {
        let withCommit = state.confirm(
            title: "Initialize Repository",
            message: "Create initial commit with .gitignore?"
        )
        
        let result: ProcessResult
        if withCommit {
            result = state.gitService.initWithCommit()
        } else {
            result = state.gitService.initRepository()
        }
        
        if result.success {
            state.showSuccess("Git repository initialized!")
            state.refreshStatus()
        } else {
            state.showError("Failed to initialize: \(result.stderr)")
        }
    }
    
    // MARK: - Add Remote
    
    private func runAddRemote() {
        guard let url = state.getInput(
            prompt: "Remote URL",
            placeholder: "https://github.com/user/repo.git"
        ) else {
            return
        }
        
        let result = state.gitService.addRemote(name: "origin", url: url)
        
        if result.success {
            state.showSuccess("Remote 'origin' added")
            state.refreshStatus()
        } else {
            state.showError("Failed to add remote: \(result.stderr)")
        }
    }
    
    // MARK: - Screen Handler Router
    
    private func handleCurrentScreen() {
        switch state.currentScreen {
        case .mainMenu:
            handleMainMenu()
        case .branchMenu:
            handleBranchMenu()
        case .stashMenu:
            handleStashMenu()
        default:
            handleMainMenu()
        }
    }
}

