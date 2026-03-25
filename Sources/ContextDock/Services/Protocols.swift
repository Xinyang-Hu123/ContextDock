import Foundation

@MainActor
protocol WorkspaceRepository: AnyObject {
    func fetchWorkspaces() throws -> [Workspace]
    func workspace(id: UUID) throws -> Workspace?
    func createWorkspace(name: String, colorHex: String, icon: String, now: Date) throws -> Workspace
    func deleteWorkspace(id: UUID) throws
    @discardableResult
    func addResource(_ draft: WorkspaceResourceDraft, to workspaceID: UUID, now: Date) throws -> WorkspaceResource
    func mergeResources(_ drafts: [WorkspaceResourceDraft], to workspaceID: UUID, now: Date) throws
    func deleteResource(resourceID: UUID, from workspaceID: UUID, now: Date) throws
    func touchWorkspace(id: UUID, now: Date) throws
}

@MainActor
protocol SnapshotService: AnyObject {
    func captureRunningApps() -> [WorkspaceResourceDraft]
    func captureFrontmostApp() -> WorkspaceResourceDraft?
    func captureFrontmostContext() -> [WorkspaceResourceDraft]
}

extension SnapshotService {
    func captureFrontmostContext() -> [WorkspaceResourceDraft] {
        guard let app = captureFrontmostApp() else {
            return []
        }
        return [app]
    }
}

@MainActor
protocol LaunchService: AnyObject {
    func buildLaunchPlan(for workspace: Workspace, throttleMs: Int) -> LaunchPlan
    func execute(plan: LaunchPlan) async throws
}

@MainActor
protocol CapsuleService: AnyObject {
    func latestCapsule(for workspaceID: UUID) throws -> ContextCapsule?
    @discardableResult
    func saveCapsule(
        for workspaceID: UUID,
        summary: String,
        nextAction: String,
        blocker: String,
        timestamp: Date
    ) throws -> ContextCapsule
    func fetchAllCapsules() throws -> [ContextCapsule]
}

@MainActor
protocol PermissionService: AnyObject {
    var accessibilityState: AccessibilityAuthorizationState { get }
    func refreshAccessibilityState() -> AccessibilityAuthorizationState
    func requestAccessibilityPermission() -> AccessibilityAuthorizationState
}

@MainActor
protocol LaunchAtLoginService: AnyObject {
    func setEnabled(_ enabled: Bool) throws
}

@MainActor
protocol WindowLayoutService: AnyObject {
    func captureLayout(for workspace: Workspace)
    func restoreLayout(for workspace: Workspace)
}

protocol DataExportService: AnyObject {
    func export(workspaces: [Workspace], capsules: [ContextCapsule], generatedAt: Date) throws -> Data
}
