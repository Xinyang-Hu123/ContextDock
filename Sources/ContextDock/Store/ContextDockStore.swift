import Foundation
import SwiftUI

struct CapsuleSheetContext: Identifiable {
    enum Mode {
        case manual
        case beforeSwitch(targetWorkspaceID: UUID)
    }

    let id = UUID()
    let workspaceID: UUID
    let mode: Mode
}

@MainActor
final class ContextDockStore: ObservableObject {
    @Published private(set) var workspaces: [Workspace] = []
    @Published var selectedWorkspaceID: UUID?
    @Published var capsuleSheetContext: CapsuleSheetContext?
    @Published private(set) var latestCapsules: [UUID: ContextCapsule] = [:]
    @Published var accessibilityState: AccessibilityAuthorizationState
    @Published var launchThrottleMs: Int
    @Published var openAtLoginEnabled: Bool
    @Published var lastErrorMessage: String?

    private let workspaceRepository: WorkspaceRepository
    private let snapshotService: SnapshotService
    private let launchService: LaunchService
    private let capsuleService: CapsuleService
    private let permissionService: PermissionService
    private let launchAtLoginService: LaunchAtLoginService
    private let windowLayoutService: WindowLayoutService?
    private let dataExportService: DataExportService
    private let userDefaults: UserDefaults
    private let now: () -> Date

    private enum Keys {
        static let launchThrottleMs = "settings.launchThrottleMs"
        static let openAtLoginEnabled = "settings.openAtLoginEnabled"
    }

    init(
        workspaceRepository: WorkspaceRepository,
        snapshotService: SnapshotService,
        launchService: LaunchService,
        capsuleService: CapsuleService,
        permissionService: PermissionService,
        launchAtLoginService: LaunchAtLoginService,
        windowLayoutService: WindowLayoutService? = nil,
        dataExportService: DataExportService,
        userDefaults: UserDefaults = .standard,
        now: @escaping () -> Date = Date.init
    ) {
        self.workspaceRepository = workspaceRepository
        self.snapshotService = snapshotService
        self.launchService = launchService
        self.capsuleService = capsuleService
        self.permissionService = permissionService
        self.launchAtLoginService = launchAtLoginService
        self.windowLayoutService = windowLayoutService
        self.dataExportService = dataExportService
        self.userDefaults = userDefaults
        self.now = now

        let storedThrottle = userDefaults.integer(forKey: Keys.launchThrottleMs)
        self.launchThrottleMs = storedThrottle == 0 ? 600 : max(100, storedThrottle)
        self.openAtLoginEnabled = userDefaults.bool(forKey: Keys.openAtLoginEnabled)
        self.accessibilityState = permissionService.accessibilityState
    }

    var selectedWorkspace: Workspace? {
        guard let selectedWorkspaceID else {
            return nil
        }
        return workspaces.first(where: { $0.id == selectedWorkspaceID })
    }

    var recentWorkspaces: [Workspace] {
        Array(workspaces.prefix(5))
    }

    func load() {
        do {
            try refreshData()
            accessibilityState = permissionService.refreshAccessibilityState()
        } catch {
            present(error: error)
        }
    }

    func createWorkspace(named name: String) {
        let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            return
        }

        let palette = WorkspacePalette.presets[workspaces.count % WorkspacePalette.presets.count]
        do {
            let workspace = try workspaceRepository.createWorkspace(
                name: value,
                colorHex: palette.colorHex,
                icon: palette.icon,
                now: now()
            )
            try refreshData()
            selectedWorkspaceID = workspace.id
        } catch {
            present(error: error)
        }
    }

    func deleteWorkspace(_ workspace: Workspace) {
        do {
            try workspaceRepository.deleteWorkspace(id: workspace.id)
            try refreshData()
        } catch {
            present(error: error)
        }
    }

    func addResource(type: WorkspaceResourceType, value: String, to workspace: Workspace) {
        let draft = WorkspaceResourceDraft(
            type: type,
            value: value,
            order: workspace.resources.count,
            displayName: value
        )
        do {
            _ = try workspaceRepository.addResource(draft, to: workspace.id, now: now())
            try refreshData()
        } catch {
            present(error: error)
        }
    }

    func deleteResource(_ resource: WorkspaceResource, from workspace: Workspace) {
        do {
            try workspaceRepository.deleteResource(resourceID: resource.id, from: workspace.id, now: now())
            try refreshData()
        } catch {
            present(error: error)
        }
    }

    func captureRunningApps(to workspace: Workspace) {
        let drafts = snapshotService.captureRunningApps()
        guard !drafts.isEmpty else {
            lastErrorMessage = "没有可抓取的运行中 App。"
            return
        }

        do {
            try workspaceRepository.mergeResources(drafts, to: workspace.id, now: now())
            try refreshData()
        } catch {
            present(error: error)
        }
    }

    func captureFrontmostContext(to workspace: Workspace) {
        let drafts = snapshotService.captureFrontmostContext()
        guard !drafts.isEmpty else {
            lastErrorMessage = "当前前台上下文不可抓取。"
            return
        }
        do {
            try workspaceRepository.mergeResources(drafts, to: workspace.id, now: now())
            try refreshData()
        } catch {
            present(error: error)
        }
    }

    func captureFrontmostApp(to workspace: Workspace) {
        captureFrontmostContext(to: workspace)
    }

    func initiateSwitch(to workspace: Workspace) {
        guard let selectedWorkspaceID, selectedWorkspaceID != workspace.id else {
            performSwitch(to: workspace.id)
            return
        }
        if let current = selectedWorkspace {
            windowLayoutService?.captureLayout(for: current)
        }
        capsuleSheetContext = CapsuleSheetContext(
            workspaceID: selectedWorkspaceID,
            mode: .beforeSwitch(targetWorkspaceID: workspace.id)
        )
    }

    func presentManualCapsule(for workspace: Workspace) {
        capsuleSheetContext = CapsuleSheetContext(
            workspaceID: workspace.id,
            mode: .manual
        )
    }

    func skipCapsuleInput(for context: CapsuleSheetContext) {
        capsuleSheetContext = nil
        if case let .beforeSwitch(targetWorkspaceID) = context.mode {
            performSwitch(to: targetWorkspaceID)
        }
    }

    func saveCapsule(
        for context: CapsuleSheetContext,
        summary: String,
        nextAction: String,
        blocker: String
    ) {
        let cleanSummary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanAction = nextAction.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanBlocker = blocker.trimmingCharacters(in: .whitespacesAndNewlines)

        let finalSummary: String
        if cleanSummary.isEmpty {
            finalSummary = cleanAction.isEmpty ? "无摘要" : "下一步：\(cleanAction)"
        } else {
            finalSummary = cleanSummary
        }

        do {
            _ = try capsuleService.saveCapsule(
                for: context.workspaceID,
                summary: finalSummary,
                nextAction: cleanAction,
                blocker: cleanBlocker,
                timestamp: now()
            )
            capsuleSheetContext = nil
            try refreshData()
            if case let .beforeSwitch(targetWorkspaceID) = context.mode {
                performSwitch(to: targetWorkspaceID)
            }
        } catch {
            present(error: error)
        }
    }

    func launchSelectedWorkspace() {
        guard let selectedWorkspace else {
            return
        }
        Task {
            await launchWorkspaceNow(selectedWorkspace)
        }
    }

    func launchWorkspaceNow(_ workspace: Workspace) async {
        let plan = launchService.buildLaunchPlan(for: workspace, throttleMs: launchThrottleMs)
        do {
            try await launchService.execute(plan: plan)
        } catch {
            present(error: error)
        }
    }

    func latestCapsule(for workspace: Workspace) -> ContextCapsule? {
        latestCapsules[workspace.id]
    }

    func requestAccessibilityPermission() {
        accessibilityState = permissionService.requestAccessibilityPermission()
    }

    func updateLaunchThrottle(_ value: Int) {
        launchThrottleMs = max(100, min(value, 3000))
        userDefaults.set(launchThrottleMs, forKey: Keys.launchThrottleMs)
    }

    func updateOpenAtLogin(_ enabled: Bool) {
        do {
            try launchAtLoginService.setEnabled(enabled)
            openAtLoginEnabled = enabled
            userDefaults.set(enabled, forKey: Keys.openAtLoginEnabled)
        } catch {
            openAtLoginEnabled = false
            present(error: error)
        }
    }

    func exportData(to url: URL) {
        do {
            let workspaces = try workspaceRepository.fetchWorkspaces()
            let capsules = try capsuleService.fetchAllCapsules()
            let data = try dataExportService.export(workspaces: workspaces, capsules: capsules, generatedAt: now())
            try data.write(to: url, options: .atomic)
        } catch {
            present(error: error)
        }
    }

    func clearError() {
        lastErrorMessage = nil
    }

    private func performSwitch(to workspaceID: UUID) {
        do {
            try workspaceRepository.touchWorkspace(id: workspaceID, now: now())
            try refreshData()
            selectedWorkspaceID = workspaceID
            if let workspace = workspaces.first(where: { $0.id == workspaceID }) {
                Task { @MainActor in
                    await launchWorkspaceNow(workspace)
                    try? await Task.sleep(nanoseconds: 300_000_000)
                    windowLayoutService?.restoreLayout(for: workspace)
                }
            }
        } catch {
            present(error: error)
        }
    }

    private func refreshData() throws {
        workspaces = try workspaceRepository.fetchWorkspaces()

        let allCapsules = try capsuleService.fetchAllCapsules()
        var latest: [UUID: ContextCapsule] = [:]
        for capsule in allCapsules {
            guard let workspaceID = capsule.workspace?.id else {
                continue
            }
            if latest[workspaceID] == nil {
                latest[workspaceID] = capsule
            }
        }
        latestCapsules = latest

        if let selectedWorkspaceID, !workspaces.contains(where: { $0.id == selectedWorkspaceID }) {
            self.selectedWorkspaceID = workspaces.first?.id
        } else if self.selectedWorkspaceID == nil {
            self.selectedWorkspaceID = workspaces.first?.id
        }
    }

    private func present(error: Error) {
        lastErrorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }
}

private enum WorkspacePalette {
    struct Preset {
        let colorHex: String
        let icon: String
    }

    static let presets: [Preset] = [
        .init(colorHex: "#0A84FF", icon: "swift"),
        .init(colorHex: "#30D158", icon: "hammer.fill"),
        .init(colorHex: "#FF9F0A", icon: "terminal.fill"),
        .init(colorHex: "#64D2FF", icon: "bolt.fill"),
        .init(colorHex: "#FF453A", icon: "ladybug.fill"),
    ]
}
