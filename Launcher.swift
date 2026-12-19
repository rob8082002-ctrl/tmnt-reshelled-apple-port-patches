import AppKit
import SwiftUI

@main
struct TMNTReShelledLauncher: App {
    var body: some Scene {
        Window("TMNT Re-Shelled Launcher", id: "launcher") {
            LauncherView()
        }
        .windowResizability(.contentMinSize)
    }
}

struct LauncherView: View {
    @AppStorage("extractedGameFolder") private var gameFolder = ""
    @AppStorage("builtWorkspace") private var workspace = ""
    @State private var inputValid = false
    @State private var busy = false
    @State private var status = "Choose your extracted Xbox 360 game folder."
    @State private var logURL: URL?

    private var versionLabel: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let game = info["SupportedGameVersion"] as? String ?? "Unknown"
        let version = info["CFBundleShortVersionString"] as? String ?? "Unknown"
        let build = info["CFBundleVersion"] as? String ?? "Unknown"
        return "Game \(game) · Launcher \(version) · Build \(build)"
    }

    private var canPlay: Bool {
        inputValid && !workspace.isEmpty &&
            FileManager.default.fileExists(atPath: workspace + "/build-complete") &&
            FileManager.default.isExecutableFile(atPath: workspace + "/macos/tmnt_turtles_in_time_reshelled")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text("TMNT Re-Shelled").font(.largeTitle.bold())
                Text(versionLabel).foregroundStyle(.secondary)
            }
            GroupBox("Import") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("The extracted game folder should contain default.xex, TMNT_r.xex, and the rest of the game files.")
                    if !gameFolder.isEmpty {
                        Text(gameFolder).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                    Button("Choose Game Folder…", action: chooseGame).disabled(busy)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Button("Build…", action: chooseWorkspace)
                    .disabled(busy || !inputValid)
                Button("Play") { run("play", workspace: workspace) }
                    .disabled(busy || !canPlay)
                Spacer()
                if let logURL {
                    Button("Open Log") { NSWorkspace.shared.open(logURL) }
                }
            }
            if busy {
                ProgressView().controlSize(.small)
            }
            Text(status).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(24)
        .frame(minWidth: 580, minHeight: 340)
        .onAppear {
            if !gameFolder.isEmpty && !busy { run("validate") }
        }
    }

    private func folder(prompt: String, message: String, create: Bool = false) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = create
        panel.prompt = prompt
        panel.message = message
        return panel.runModal() == .OK ? panel.url : nil
    }

    private func chooseGame() {
        guard let selected = folder(prompt: "Import", message: "Select your extracted Xbox 360 game folder.") else { return }
        if selected.path != gameFolder { workspace = "" }
        gameFolder = selected.path
        inputValid = false
        run("validate")
    }

    private func chooseWorkspace() {
        guard let parent = folder(prompt: "Build Here", message: "Choose a parent folder with room for the SDK and game build.", create: true) else { return }
        let suffix = UUID().uuidString.prefix(8)
        let path = parent.appendingPathComponent("TMNT Re-Shelled Build \(suffix)", isDirectory: true).path
        run("build", workspace: path)
    }

    private func run(_ mode: String, workspace destination: String? = nil) {
        guard let script = Bundle.main.url(forResource: "build-macos", withExtension: "sh") else {
            status = "The build script is missing. Rebuild the launcher from source."
            return
        }
        let log: URL
        do {
            let directory = try FileManager.default.url(
                for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
            ).appendingPathComponent("TMNT Re-Shelled Launcher", isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            log = directory.appendingPathComponent("\(mode).log")
            try Data().write(to: log, options: .atomic)
        } catch {
            status = "Could not create the log: \(error.localizedDescription)"
            return
        }
        let arguments = [script.path, mode, gameFolder] + (destination.map { [$0] } ?? [])
        logURL = log
        busy = true
        switch mode {
        case "build": status = "Building ReXGlue, MoltenVK, and the game. Open Log for progress."
        case "play": status = "Starting the game…"
        default: status = "Checking the Xbox 360 executables…"
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let result: String
            let succeeded: Bool
            do {
                let handle = try FileHandle(forWritingTo: log)
                defer { try? handle.close() }
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/bin/bash")
                process.arguments = arguments
                var environment = ProcessInfo.processInfo.environment
                environment["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
                process.environment = environment
                process.standardOutput = handle
                process.standardError = handle
                try process.run()
                process.waitUntilExit()
                succeeded = process.terminationStatus == 0
                if succeeded {
                    switch mode {
                    case "build": result = "Build complete. Click Play.\n\(destination ?? "")"
                    case "play": result = "Game closed."
                    default: result = "Both Xbox 360 executables match the supported revision."
                    }
                } else {
                    let reader = try FileHandle(forReadingFrom: log)
                    defer { try? reader.close() }
                    let end = try reader.seekToEnd()
                    try reader.seek(toOffset: end > 8192 ? end - 8192 : 0)
                    let bytes = try reader.readToEnd() ?? Data()
                    let tail = String(decoding: bytes, as: UTF8.self)
                        .split(whereSeparator: \.isNewline).suffix(3).joined(separator: "\n")
                    result = "Operation failed (exit \(process.terminationStatus)). Open Log for details.\n\(tail)"
                }
            } catch {
                DispatchQueue.main.async {
                    status = error.localizedDescription
                    busy = false
                }
                return
            }
            DispatchQueue.main.async {
                if mode == "validate" { inputValid = succeeded }
                if mode == "build", succeeded, let destination { workspace = destination }
                status = result
                busy = false
            }
        }
    }
}
