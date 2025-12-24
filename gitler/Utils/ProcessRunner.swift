//
//  ProcessRunner.swift
//  gitler
//
//  Execute shell commands and capture output
//

import Foundation

/// Result of running a process
struct ProcessResult {
    let exitCode: Int32
    let stdout: String
    let stderr: String
    
    var success: Bool { exitCode == 0 }
    
    /// Combined output (stdout + stderr)
    var output: String {
        var result = stdout
        if !stderr.isEmpty {
            if !result.isEmpty { result += "\n" }
            result += stderr
        }
        return result
    }
}

/// Error types for process execution
enum ProcessError: Error, LocalizedError {
    case commandNotFound(String)
    case executionFailed(String)
    case timeout
    
    var errorDescription: String? {
        switch self {
        case .commandNotFound(let cmd):
            return "Command not found: \(cmd)"
        case .executionFailed(let message):
            return "Execution failed: \(message)"
        case .timeout:
            return "Command timed out"
        }
    }
}

/// Utility class for running shell commands
final class ProcessRunner {
    
    /// Shared instance
    static let shared = ProcessRunner()
    
    private init() {}
    
    // MARK: - Run Commands
    
    /// Run a command and return the result
    /// - Parameters:
    ///   - command: The command to run (e.g., "git")
    ///   - arguments: Command arguments
    ///   - workingDirectory: Optional working directory (defaults to current)
    ///   - environment: Optional environment variables to add
    /// - Returns: ProcessResult with exit code and output
    func run(
        _ command: String,
        arguments: [String] = [],
        workingDirectory: String? = nil,
        environment: [String: String]? = nil
    ) -> ProcessResult {
        let process = Process()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [command] + arguments
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe
        
        // Set working directory
        if let workingDirectory = workingDirectory {
            process.currentDirectoryURL = URL(fileURLWithPath: workingDirectory)
        }
        
        // Merge environment
        if let environment = environment {
            var env = ProcessInfo.processInfo.environment
            for (key, value) in environment {
                env[key] = value
            }
            process.environment = env
        }
        
        do {
            try process.run()
            process.waitUntilExit()
            
            let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
            let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
            
            let stdout = String(data: stdoutData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let stderr = String(data: stderrData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            
            return ProcessResult(
                exitCode: process.terminationStatus,
                stdout: stdout,
                stderr: stderr
            )
        } catch {
            return ProcessResult(
                exitCode: -1,
                stdout: "",
                stderr: error.localizedDescription
            )
        }
    }
    
    /// Run a command with a shell (supports pipes, redirects, etc.)
    /// - Parameters:
    ///   - shellCommand: Full shell command string
    ///   - workingDirectory: Optional working directory
    /// - Returns: ProcessResult
    func runShell(
        _ shellCommand: String,
        workingDirectory: String? = nil
    ) -> ProcessResult {
        return run(
            "/bin/bash",
            arguments: ["-c", shellCommand],
            workingDirectory: workingDirectory
        )
    }
    
    /// Run a command and return just the stdout (convenience)
    func getOutput(
        _ command: String,
        arguments: [String] = [],
        workingDirectory: String? = nil
    ) -> String? {
        let result = run(command, arguments: arguments, workingDirectory: workingDirectory)
        return result.success ? result.stdout : nil
    }
    
    /// Check if a command exists
    func commandExists(_ command: String) -> Bool {
        let result = run("which", arguments: [command])
        return result.success
    }
    
    // MARK: - Async Variants (for future use)
    
    /// Run command asynchronously
    func runAsync(
        _ command: String,
        arguments: [String] = [],
        workingDirectory: String? = nil,
        completion: @escaping (ProcessResult) -> Void
    ) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            let result = self.run(command, arguments: arguments, workingDirectory: workingDirectory)
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }
}

// MARK: - Convenience Extensions

extension ProcessRunner {
    /// Run git command
    func git(_ arguments: String..., workingDirectory: String? = nil) -> ProcessResult {
        return run("git", arguments: Array(arguments), workingDirectory: workingDirectory)
    }
    
    /// Run git command with array of arguments
    func git(args: [String], workingDirectory: String? = nil) -> ProcessResult {
        return run("git", arguments: args, workingDirectory: workingDirectory)
    }
}

