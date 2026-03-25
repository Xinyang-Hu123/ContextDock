import SwiftData
import SwiftUI

@main
@MainActor
struct ContextDockApp: App {
    @NSApplicationDelegateAdaptor(ContextDockAppDelegate.self) private var appDelegate
    private let modelContainer: ModelContainer
    @StateObject private var store: ContextDockStore

    init() {
        do {
            modelContainer = try ModelContainer(
                for: Workspace.self,
                WorkspaceResource.self,
                ContextCapsule.self
            )
        } catch {
            fatalError("无法初始化数据容器：\(error.localizedDescription)")
        }

        let modelContext = ModelContext(modelContainer)
        let workspaceRepository = SwiftDataWorkspaceRepository(modelContext: modelContext)
        let capsuleService = SwiftDataCapsuleService(modelContext: modelContext)
        let snapshotService = SystemSnapshotService()
        let launchService = WorkspaceLaunchService()
        let permissionService = AccessibilityPermissionService()
        let launchAtLoginService = SystemLaunchAtLoginService()
        let windowLayoutService = AccessibilityWindowLayoutService(permissionService: permissionService)
        let exportService = JSONDataExportService()

        _store = StateObject(
            wrappedValue: ContextDockStore(
                workspaceRepository: workspaceRepository,
                snapshotService: snapshotService,
                launchService: launchService,
                capsuleService: capsuleService,
                permissionService: permissionService,
                launchAtLoginService: launchAtLoginService,
                windowLayoutService: windowLayoutService,
                dataExportService: exportService
            )
        )
    }

    var body: some Scene {
        WindowGroup("ContextDock", id: "main") {
            MainView()
                .environmentObject(store)
                .task {
                    AppActivation.ensureActive()
                    store.load()
                }
                .frame(minWidth: 980, minHeight: 640)
        }
        .modelContainer(modelContainer)

        Settings {
            SettingsView()
                .environmentObject(store)
                .frame(width: 520, height: 320)
        }

        MenuBarExtra("ContextDock", systemImage: "square.stack.3d.up.fill") {
            MenuBarPanelView()
                .environmentObject(store)
                .frame(width: 320)
        }
        .menuBarExtraStyle(.window)
    }
}
