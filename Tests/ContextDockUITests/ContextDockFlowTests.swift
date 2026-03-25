import SwiftData
import XCTest
@testable import ContextDock

@MainActor
final class ContextDockFlowTests: XCTestCase {
    func testCreateAddResourceAndLaunchFlow() async throws {
        let setup = try makeStore()
        defer {
            setup.userDefaults.removePersistentDomain(forName: setup.defaultsSuite)
        }
        let store = setup.store

        store.load()
        store.createWorkspace(named: "iOS 客户端")
        guard let workspace = store.selectedWorkspace else {
            XCTFail("Expected workspace")
            return
        }

        store.addResource(type: .url, value: "https://developer.apple.com", to: workspace)
        guard let refreshed = store.selectedWorkspace else {
            XCTFail("Expected selected workspace after add")
            return
        }

        await store.launchWorkspaceNow(refreshed)

        XCTAssertEqual(setup.launchService.executedPlans.count, 1)
        XCTAssertEqual(
            setup.launchService.executedPlans.last?.orderedItems.map(\.value),
            ["https://developer.apple.com"]
        )
    }

    func testSwitchFlowSavesCapsuleAndContinues() throws {
        let setup = try makeStore()
        defer {
            setup.userDefaults.removePersistentDomain(forName: setup.defaultsSuite)
        }
        let store = setup.store

        store.load()
        store.createWorkspace(named: "项目 A")
        guard let workspaceA = store.selectedWorkspace else {
            XCTFail("Expected workspace A")
            return
        }
        store.createWorkspace(named: "项目 B")
        guard let workspaceB = store.selectedWorkspace else {
            XCTFail("Expected workspace B")
            return
        }

        store.initiateSwitch(to: workspaceA)
        if let firstContext = store.capsuleSheetContext {
            store.skipCapsuleInput(for: firstContext)
        }
        XCTAssertEqual(store.selectedWorkspaceID, workspaceA.id)

        store.initiateSwitch(to: workspaceB)
        guard let context = store.capsuleSheetContext else {
            XCTFail("Expected capsule context before switch")
            return
        }
        store.saveCapsule(for: context, summary: "", nextAction: "继续修复崩溃", blocker: "等待代码评审")

        XCTAssertEqual(store.selectedWorkspaceID, workspaceB.id)
        XCTAssertEqual(store.latestCapsule(for: workspaceA)?.nextAction, "继续修复崩溃")
    }

    private func makeStore() throws -> (
        store: ContextDockStore,
        launchService: FakeLaunchService,
        userDefaults: UserDefaults,
        defaultsSuite: String
    ) {
        let schema = Schema([
            Workspace.self,
            WorkspaceResource.self,
            ContextCapsule.self,
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let modelContext = ModelContext(container)

        let repository = SwiftDataWorkspaceRepository(modelContext: modelContext)
        let capsuleService = SwiftDataCapsuleService(modelContext: modelContext)
        let launchService = FakeLaunchService()
        let defaultsSuite = "ContextDockFlowTests-\(UUID().uuidString)"
        let userDefaults = UserDefaults(suiteName: defaultsSuite) ?? .standard

        let store = ContextDockStore(
            workspaceRepository: repository,
            snapshotService: FakeSnapshotService(),
            launchService: launchService,
            capsuleService: capsuleService,
            permissionService: FakePermissionService(),
            launchAtLoginService: FakeLaunchAtLoginService(),
            dataExportService: JSONDataExportService(),
            userDefaults: userDefaults
        )
        return (store, launchService, userDefaults, defaultsSuite)
    }
}

@MainActor
private final class FakeSnapshotService: SnapshotService {
    func captureRunningApps() -> [WorkspaceResourceDraft] {
        [
            WorkspaceResourceDraft(
                type: .app,
                value: "com.demo.editor",
                order: 0,
                displayName: "Editor"
            ),
        ]
    }

    func captureFrontmostApp() -> WorkspaceResourceDraft? {
        WorkspaceResourceDraft(
            type: .app,
            value: "com.demo.editor",
            order: 0,
            displayName: "Editor"
        )
    }

    func captureFrontmostContext() -> [WorkspaceResourceDraft] {
        [
            WorkspaceResourceDraft(
                type: .app,
                value: "com.demo.editor",
                order: 0,
                displayName: "Editor"
            ),
            WorkspaceResourceDraft(
                type: .url,
                value: "https://docs.demo.com/task-123",
                order: 1,
                displayName: "Task 123"
            ),
        ]
    }
}

@MainActor
private final class FakeLaunchService: LaunchService {
    private(set) var executedPlans: [LaunchPlan] = []

    func buildLaunchPlan(for workspace: Workspace, throttleMs: Int) -> LaunchPlan {
        let items = workspace.sortedResources.map { resource in
            LaunchPlan.Item(id: resource.id, type: resource.type, value: resource.value, order: resource.order)
        }
        return LaunchPlan(workspaceID: workspace.id, items: items, throttleMs: throttleMs)
    }

    func execute(plan: LaunchPlan) async throws {
        executedPlans.append(plan)
    }
}

@MainActor
private final class FakePermissionService: PermissionService {
    var accessibilityState: AccessibilityAuthorizationState = .notDetermined

    func refreshAccessibilityState() -> AccessibilityAuthorizationState {
        accessibilityState
    }

    func requestAccessibilityPermission() -> AccessibilityAuthorizationState {
        accessibilityState = .denied
        return accessibilityState
    }
}

@MainActor
private final class FakeLaunchAtLoginService: LaunchAtLoginService {
    func setEnabled(_ enabled: Bool) throws {
        _ = enabled
    }
}
