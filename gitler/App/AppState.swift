//
//  AppState.swift
//  gitler
//
//  Application state management
//

import Foundation

/// Current screen/view in the application
enum AppScreen {
    case mainMenu
    case status
    case stageFiles
    case commit
    case push
    case pull
    case branchMenu
    case createBranch
    case switchBranch
    case renameBranch
    case deleteBranch
    case stashMenu
    case stashList
    case logViewer
    case settings
    case initRepo
    case addRemote
}

/// Navigation stack for going back
struct NavigationStack {
    private var screens: [AppScreen] = []
    
    mutating func push(_ screen: AppScreen) {
        screens.append(screen)
    }
    
    mutating func pop() -> AppScreen? {
        return screens.popLast()
    }
    
    func peek() -> AppScreen? {
        return screens.last
    }
    
    var isEmpty: Bool {
        return screens.isEmpty
    }
    
    mutating func clear() {
        screens.removeAll()
    }
}

/// Application state container
final class AppState {
    // MARK: - Services
    
    let gitService: GitService
    let terminal: Terminal
    let screen: Screen
    
    // MARK: - State
    
    var currentScreen: AppScreen = .mainMenu
    var navigationStack = NavigationStack()
    var gitStatus: GitRepoStatus = .notARepo
    var isRunning: Bool = true
    
    // MARK: - UI Components (reusable)
    
    lazy var statusBar: StatusBar = {
        StatusBar(screen: screen)
    }()
    
    // MARK: - Cached Data
    
    var branches: [GitBranch] = []
    var commits: [GitCommit] = []
    var stashes: [GitStash] = []
    
    // MARK: - Init
    
    init(terminal: Terminal = .shared) {
        self.terminal = terminal
        self.screen = Screen(terminal: terminal)
        self.gitService = GitService()
        
        // Initial status refresh
        refreshStatus()
    }
    
    // MARK: - Navigation
    
    func navigateTo(_ screen: AppScreen) {
        navigationStack.push(currentScreen)
        currentScreen = screen
    }
    
    func goBack() -> Bool {
        if let previous = navigationStack.pop() {
            currentScreen = previous
            return true
        }
        return false
    }
    
    func resetToMainMenu() {
        navigationStack.clear()
        currentScreen = .mainMenu
    }
    
    // MARK: - Data Refresh
    
    func refreshStatus() {
        gitStatus = gitService.getStatus()
        statusBar.updateWithGitStatus(gitStatus)
    }
    
    func refreshBranches() {
        branches = gitService.listBranches(includeRemote: true)
    }
    
    func refreshCommits() {
        commits = gitService.log(limit: 20)
    }
    
    func refreshStashes() {
        stashes = gitService.listStashes()
    }
    
    // MARK: - UI Helpers
    
    /// Show a loading indicator while performing an action
    func withLoading<T>(message: String, action: () -> T) -> T {
        let loader = LoadingIndicator(message: message, screen: screen, terminal: terminal)
        loader.start()
        let result = action()
        loader.stop()
        return result
    }
    
    /// Show a message and wait for acknowledgment
    func showMessage(_ message: String, type: MessageType = .info) {
        let box = MessageBox(message: message, type: type, screen: screen, terminal: terminal)
        box.show()
    }
    
    /// Show an error message
    func showError(_ message: String) {
        showMessage(message, type: .error)
    }
    
    /// Show a success message
    func showSuccess(_ message: String) {
        showMessage(message, type: .success)
    }
    
    /// Ask for confirmation
    func confirm(title: String, message: String) -> Bool {
        return Dialog.confirm(title: title, message: message, screen: screen, terminal: terminal)
    }
    
    /// Get text input from user
    func getInput(prompt: String, placeholder: String = "") -> String? {
        let input = TextInput(
            prompt: prompt,
            placeholder: placeholder,
            screen: screen,
            terminal: terminal
        )
        input.width = 50
        
        let result = input.run()
        
        switch result {
        case .submitted(let text):
            return text.isEmpty ? nil : text
        case .cancelled:
            return nil
        }
    }
    
    /// Get multi-line text input
    func getMultilineInput(title: String, placeholder: String = "") -> String? {
        let input = MultiLineTextInput(
            title: title,
            placeholder: placeholder,
            screen: screen,
            terminal: terminal
        )
        
        let result = input.run()
        
        switch result {
        case .submitted(let text):
            return text.isEmpty ? nil : text
        case .cancelled:
            return nil
        }
    }
}

