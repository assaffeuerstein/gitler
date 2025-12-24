// swift-tools-version:5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "gitler",
    platforms: [
        .macOS(.v12)
    ],
    products: [
        .executable(
            name: "gitler",
            targets: ["gitler"]
        )
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "gitler",
            dependencies: [],
            path: "gitler",
            sources: [
                "main.swift",
                "App/AppState.swift",
                "App/GitlerApp.swift",
                "TUI/Terminal.swift",
                "TUI/Screen.swift",
                "TUI/Theme.swift",
                "TUI/Input.swift",
                "TUI/Components/Menu.swift",
                "TUI/Components/Dialog.swift",
                "TUI/Components/TextInput.swift",
                "TUI/Components/FileSelector.swift",
                "TUI/Components/MessageBox.swift",
                "Git/GitService.swift",
                "Utils/ProcessRunner.swift"
            ]
        )
    ]
)

