import AppKit
import Foundation

protocol ResourceOpening {
    func openApp(bundleIdentifier: String) throws
    func openFile(path: String) throws
    func openURL(urlString: String) throws
    func runTerminal(command: String) throws
}

struct SystemResourceOpener: ResourceOpening {
    func openApp(bundleIdentifier: String) throws {
        try runOpen(arguments: ["-b", bundleIdentifier])
    }

    func openFile(path: String) throws {
        let expandedPath = (path as NSString).expandingTildeInPath
        let fileURL = URL(fileURLWithPath: expandedPath)
        if !NSWorkspace.shared.open(fileURL) {
            throw ContextDockError.launchFailed("无法打开文件：\(expandedPath)")
        }
    }

    func openURL(urlString: String) throws {
        guard let url = URL(string: urlString) else {
            throw ContextDockError.invalidResourceValue
        }
        if !NSWorkspace.shared.open(url) {
            throw ContextDockError.launchFailed("无法打开链接：\(urlString)")
        }
    }

    func runTerminal(command: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", command]
        try process.run()
    }

    private func runOpen(arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = arguments
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            throw ContextDockError.launchFailed("open 命令失败：\(arguments.joined(separator: " "))")
        }
    }
}

@MainActor
final class WorkspaceLaunchService: LaunchService {
    private let opener: ResourceOpening

    init(opener: ResourceOpening = SystemResourceOpener()) {
        self.opener = opener
    }

    func buildLaunchPlan(for workspace: Workspace, throttleMs: Int) -> LaunchPlan {
        let items = workspace.sortedResources.map { resource in
            LaunchPlan.Item(
                id: resource.id,
                type: resource.type,
                value: resource.value,
                order: resource.order
            )
        }
        return LaunchPlan(workspaceID: workspace.id, items: items, throttleMs: throttleMs)
    }

    func execute(plan: LaunchPlan) async throws {
        var failures: [String] = []
        let orderedItems = plan.orderedItems

        for (index, item) in orderedItems.enumerated() {
            do {
                switch item.type {
                case .app:
                    try opener.openApp(bundleIdentifier: item.value)
                case .file:
                    try opener.openFile(path: item.value)
                case .url:
                    try opener.openURL(urlString: item.value)
                case .terminalCmd:
                    try opener.runTerminal(command: item.value)
                }
            } catch {
                failures.append(item.value)
            }

            if index < orderedItems.count - 1 {
                try await Task.sleep(nanoseconds: UInt64(plan.throttleMs) * 1_000_000)
            }
        }

        if !failures.isEmpty {
            throw ContextDockError.launchFailed(failures.joined(separator: "、"))
        }
    }
}
