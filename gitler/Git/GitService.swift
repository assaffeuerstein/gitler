//
//  GitService.swift
//  gitler
//
//  Git operations wrapper
//

import Foundation

/// Represents a git branch
struct GitBranch: Equatable {
    let name: String
    let isCurrent: Bool
    let isRemote: Bool
    let tracking: String?
    
    var displayName: String {
        if isRemote {
            return name.replacingOccurrences(of: "origin/", with: "")
        }
        return name
    }
}

/// Represents the status of a file in git
struct GitFileStatus: Equatable {
    enum Status: String {
        case untracked = "?"
        case modified = "M"
        case added = "A"
        case deleted = "D"
        case renamed = "R"
        case copied = "C"
        case unmerged = "U"
        case ignored = "!"
        
        var description: String {
            switch self {
            case .untracked: return "Untracked"
            case .modified: return "Modified"
            case .added: return "Added"
            case .deleted: return "Deleted"
            case .renamed: return "Renamed"
            case .copied: return "Copied"
            case .unmerged: return "Unmerged"
            case .ignored: return "Ignored"
            }
        }
    }
    
    let path: String
    let indexStatus: Status?      // Status in staging area
    let workTreeStatus: Status?   // Status in working tree
    
    var isStaged: Bool {
        indexStatus != nil && indexStatus != .untracked
    }
    
    var isModified: Bool {
        workTreeStatus == .modified
    }
    
    var isUntracked: Bool {
        indexStatus == .untracked && workTreeStatus == .untracked
    }
}

/// Represents a git commit
struct GitCommit {
    let hash: String
    let shortHash: String
    let message: String
    let author: String
    let date: String
}

/// Represents the overall repository status
struct GitRepoStatus {
    let isRepo: Bool
    let branch: String?
    let remote: String?
    let ahead: Int
    let behind: Int
    let staged: [GitFileStatus]
    let unstaged: [GitFileStatus]
    let untracked: [GitFileStatus]
    let hasChanges: Bool
    let isClean: Bool
    
    static let notARepo = GitRepoStatus(
        isRepo: false,
        branch: nil,
        remote: nil,
        ahead: 0,
        behind: 0,
        staged: [],
        unstaged: [],
        untracked: [],
        hasChanges: false,
        isClean: true
    )
}

/// Represents a stash entry
struct GitStash {
    let index: Int
    let message: String
    let branch: String?
}

/// Git operations service
final class GitService {
    private let runner: ProcessRunner
    private let workingDirectory: String
    
    /// Initialize with optional working directory (defaults to current)
    init(workingDirectory: String? = nil) {
        self.runner = ProcessRunner.shared
        self.workingDirectory = workingDirectory ?? FileManager.default.currentDirectoryPath
    }
    
    // MARK: - Repository Status
    
    /// Check if current directory is a git repository
    func isGitRepository() -> Bool {
        let result = git("rev-parse", "--is-inside-work-tree")
        return result.success && result.stdout == "true"
    }
    
    /// Get the root directory of the git repository
    func getRepoRoot() -> String? {
        let result = git("rev-parse", "--show-toplevel")
        return result.success ? result.stdout : nil
    }
    
    /// Get current branch name
    func getCurrentBranch() -> String? {
        let result = git("branch", "--show-current")
        if result.success && !result.stdout.isEmpty {
            return result.stdout
        }
        // Fallback for detached HEAD
        let headResult = git("rev-parse", "--short", "HEAD")
        return headResult.success ? "(HEAD detached at \(headResult.stdout))" : nil
    }
    
    /// Get remote name (usually "origin")
    func getRemote() -> String? {
        let result = git("remote")
        guard result.success else { return nil }
        let remotes = result.stdout.split(separator: "\n").map(String.init)
        return remotes.first
    }
    
    /// Get remote URL
    func getRemoteURL(_ remote: String = "origin") -> String? {
        let result = git("remote", "get-url", remote)
        return result.success ? result.stdout : nil
    }
    
    /// Get full repository status
    func getStatus() -> GitRepoStatus {
        guard isGitRepository() else {
            return .notARepo
        }
        
        let branch = getCurrentBranch()
        let remote = getRemote()
        
        // Get ahead/behind counts
        var ahead = 0
        var behind = 0
        if let branch = branch, let remote = remote {
            let countResult = git("rev-list", "--left-right", "--count", "\(branch)...\(remote)/\(branch)")
            if countResult.success {
                let parts = countResult.stdout.split(separator: "\t")
                if parts.count >= 2 {
                    ahead = Int(parts[0]) ?? 0
                    behind = Int(parts[1]) ?? 0
                }
            }
        }
        
        // Parse status
        let statusResult = git("status", "--porcelain=v1")
        var staged: [GitFileStatus] = []
        var unstaged: [GitFileStatus] = []
        var untracked: [GitFileStatus] = []
        
        if statusResult.success {
            for line in statusResult.stdout.split(separator: "\n") {
                let status = parseStatusLine(String(line))
                if status.isUntracked {
                    untracked.append(status)
                } else if status.isStaged {
                    staged.append(status)
                    if status.workTreeStatus != nil && status.workTreeStatus != .untracked {
                        unstaged.append(status)
                    }
                } else if status.workTreeStatus != nil {
                    unstaged.append(status)
                }
            }
        }
        
        let hasChanges = !staged.isEmpty || !unstaged.isEmpty || !untracked.isEmpty
        
        return GitRepoStatus(
            isRepo: true,
            branch: branch,
            remote: remote,
            ahead: ahead,
            behind: behind,
            staged: staged,
            unstaged: unstaged,
            untracked: untracked,
            hasChanges: hasChanges,
            isClean: !hasChanges
        )
    }
    
    private func parseStatusLine(_ line: String) -> GitFileStatus {
        guard line.count >= 3 else {
            return GitFileStatus(path: line, indexStatus: nil, workTreeStatus: nil)
        }
        
        let index = line.index(line.startIndex, offsetBy: 0)
        let workTree = line.index(line.startIndex, offsetBy: 1)
        let pathStart = line.index(line.startIndex, offsetBy: 3)
        
        let indexChar = String(line[index])
        let workTreeChar = String(line[workTree])
        let path = String(line[pathStart...])
        
        return GitFileStatus(
            path: path,
            indexStatus: GitFileStatus.Status(rawValue: indexChar),
            workTreeStatus: GitFileStatus.Status(rawValue: workTreeChar)
        )
    }
    
    // MARK: - Repository Initialization
    
    /// Initialize a new git repository
    func initRepository() -> ProcessResult {
        return git("init")
    }
    
    /// Initialize with an initial commit
    func initWithCommit(message: String = "Initial commit") -> ProcessResult {
        let initResult = initRepository()
        guard initResult.success else { return initResult }
        
        // Create .gitignore
        let gitignorePath = (workingDirectory as NSString).appendingPathComponent(".gitignore")
        if !FileManager.default.fileExists(atPath: gitignorePath) {
            try? "# Add files to ignore here\n.DS_Store\n".write(toFile: gitignorePath, atomically: true, encoding: .utf8)
        }
        
        // Stage and commit
        let addResult = git("add", ".")
        guard addResult.success else { return addResult }
        
        return git("commit", "-m", message)
    }
    
    // MARK: - Staging
    
    /// Stage a file
    func stageFile(_ path: String) -> ProcessResult {
        return git("add", path)
    }
    
    /// Stage multiple files
    func stageFiles(_ paths: [String]) -> ProcessResult {
        return git(args: ["add"] + paths)
    }
    
    /// Stage all changes
    func stageAll() -> ProcessResult {
        return git("add", "-A")
    }
    
    /// Unstage a file
    func unstageFile(_ path: String) -> ProcessResult {
        return git("reset", "HEAD", path)
    }
    
    /// Unstage all files
    func unstageAll() -> ProcessResult {
        return git("reset", "HEAD")
    }
    
    // MARK: - Committing
    
    /// Commit staged changes
    func commit(message: String) -> ProcessResult {
        return git("commit", "-m", message)
    }
    
    /// Commit with extended description
    func commit(message: String, description: String) -> ProcessResult {
        return git("commit", "-m", message, "-m", description)
    }
    
    /// Amend last commit
    func amendCommit(message: String? = nil) -> ProcessResult {
        if let message = message {
            return git("commit", "--amend", "-m", message)
        }
        return git("commit", "--amend", "--no-edit")
    }
    
    // MARK: - Pushing and Pulling
    
    /// Push to remote
    func push(remote: String = "origin", branch: String? = nil, setUpstream: Bool = false) -> ProcessResult {
        var args = ["push"]
        if setUpstream {
            args.append("-u")
        }
        args.append(remote)
        if let branch = branch {
            args.append(branch)
        }
        return git(args: args)
    }
    
    /// Push current branch, setting upstream if needed
    func pushCurrentBranch() -> ProcessResult {
        guard let branch = getCurrentBranch() else {
            return ProcessResult(exitCode: 1, stdout: "", stderr: "No current branch")
        }
        
        // Check if upstream is set
        let checkResult = git("rev-parse", "--abbrev-ref", "\(branch)@{upstream}")
        if !checkResult.success {
            // Set upstream
            return push(setUpstream: true)
        }
        return push()
    }
    
    /// Pull from remote
    func pull(remote: String = "origin", branch: String? = nil) -> ProcessResult {
        var args = ["pull", remote]
        if let branch = branch {
            args.append(branch)
        }
        return git(args: args)
    }
    
    /// Fetch from remote
    func fetch(remote: String = "origin", prune: Bool = true) -> ProcessResult {
        var args = ["fetch", remote]
        if prune {
            args.append("--prune")
        }
        return git(args: args)
    }
    
    // MARK: - Branch Management
    
    /// List all branches
    func listBranches(includeRemote: Bool = false) -> [GitBranch] {
        var args = ["branch", "-v"]
        if includeRemote {
            args.append("-a")
        }
        
        let result = git(args: args)
        guard result.success else { return [] }
        
        var branches: [GitBranch] = []
        for line in result.stdout.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let isCurrent = trimmed.hasPrefix("*")
            let name = trimmed
                .replacingOccurrences(of: "* ", with: "")
                .split(separator: " ").first.map(String.init) ?? ""
            
            let isRemote = name.hasPrefix("remotes/")
            let cleanName = name.replacingOccurrences(of: "remotes/", with: "")
            
            if !cleanName.isEmpty && !cleanName.contains("HEAD") {
                branches.append(GitBranch(
                    name: cleanName,
                    isCurrent: isCurrent,
                    isRemote: isRemote,
                    tracking: nil
                ))
            }
        }
        
        return branches
    }
    
    /// Create a new branch
    func createBranch(_ name: String, checkout: Bool = false) -> ProcessResult {
        if checkout {
            return git("checkout", "-b", name)
        }
        return git("branch", name)
    }
    
    /// Switch to a branch
    func switchBranch(_ name: String) -> ProcessResult {
        return git("checkout", name)
    }
    
    /// Rename current branch
    func renameBranch(to newName: String) -> ProcessResult {
        return git("branch", "-m", newName)
    }
    
    /// Rename a specific branch
    func renameBranch(from oldName: String, to newName: String) -> ProcessResult {
        return git("branch", "-m", oldName, newName)
    }
    
    /// Delete a branch
    func deleteBranch(_ name: String, force: Bool = false) -> ProcessResult {
        let flag = force ? "-D" : "-d"
        return git("branch", flag, name)
    }
    
    /// Merge a branch into current
    func merge(_ branch: String) -> ProcessResult {
        return git("merge", branch)
    }
    
    // MARK: - Stash
    
    /// List stashes
    func listStashes() -> [GitStash] {
        let result = git("stash", "list")
        guard result.success else { return [] }
        
        var stashes: [GitStash] = []
        for (index, line) in result.stdout.split(separator: "\n").enumerated() {
            // Format: stash@{0}: On main: message
            let parts = line.split(separator: ":", maxSplits: 2)
            let message = parts.count > 2 ? String(parts[2]).trimmingCharacters(in: .whitespaces) : ""
            let branch = parts.count > 1 ? String(parts[1]).trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "On ", with: "") : nil
            
            stashes.append(GitStash(index: index, message: message, branch: branch))
        }
        
        return stashes
    }
    
    /// Stash changes
    func stash(message: String? = nil, includeUntracked: Bool = true) -> ProcessResult {
        var args = ["stash", "push"]
        if includeUntracked {
            args.append("-u")
        }
        if let message = message {
            args.append("-m")
            args.append(message)
        }
        return git(args: args)
    }
    
    /// Pop the latest stash
    func stashPop(index: Int = 0) -> ProcessResult {
        return git("stash", "pop", "stash@{\(index)}")
    }
    
    /// Apply a stash without removing it
    func stashApply(index: Int = 0) -> ProcessResult {
        return git("stash", "apply", "stash@{\(index)}")
    }
    
    /// Drop a stash
    func stashDrop(index: Int = 0) -> ProcessResult {
        return git("stash", "drop", "stash@{\(index)}")
    }
    
    /// Clear all stashes
    func stashClear() -> ProcessResult {
        return git("stash", "clear")
    }
    
    // MARK: - Log
    
    /// Get commit log
    func log(limit: Int = 10) -> [GitCommit] {
        let format = "%H%n%h%n%s%n%an%n%ad"
        let result = git("log", "--pretty=format:\(format)", "-n", "\(limit)", "--date=relative")
        guard result.success else { return [] }
        
        let lines = result.stdout.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        var commits: [GitCommit] = []
        
        var i = 0
        while i + 4 < lines.count {
            let commit = GitCommit(
                hash: lines[i],
                shortHash: lines[i + 1],
                message: lines[i + 2],
                author: lines[i + 3],
                date: lines[i + 4]
            )
            commits.append(commit)
            i += 5
        }
        
        return commits
    }
    
    // MARK: - Discarding Changes
    
    /// Discard changes in a file
    func discardChanges(in path: String) -> ProcessResult {
        return git("checkout", "--", path)
    }
    
    /// Discard all changes
    func discardAllChanges() -> ProcessResult {
        return git("checkout", "--", ".")
    }
    
    /// Hard reset to HEAD
    func resetHard() -> ProcessResult {
        return git("reset", "--hard", "HEAD")
    }
    
    /// Clean untracked files
    func cleanUntracked(force: Bool = true, directories: Bool = true) -> ProcessResult {
        var args = ["clean"]
        if force { args.append("-f") }
        if directories { args.append("-d") }
        return git(args: args)
    }
    
    // MARK: - Remote
    
    /// Add a remote
    func addRemote(name: String, url: String) -> ProcessResult {
        return git("remote", "add", name, url)
    }
    
    /// Remove a remote
    func removeRemote(name: String) -> ProcessResult {
        return git("remote", "remove", name)
    }
    
    /// Set remote URL
    func setRemoteURL(name: String, url: String) -> ProcessResult {
        return git("remote", "set-url", name, url)
    }
    
    // MARK: - Helper
    
    private func git(_ arguments: String...) -> ProcessResult {
        return runner.git(args: Array(arguments), workingDirectory: workingDirectory)
    }
    
    private func git(args: [String]) -> ProcessResult {
        return runner.git(args: args, workingDirectory: workingDirectory)
    }
}

