import SwiftUI

struct MenuBarPanelView: View {
    @EnvironmentObject private var store: ContextDockStore
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("ContextDock", systemImage: "square.stack.3d.up.fill")
                    .font(.headline)
                Spacer()
                Button {
                    AppActivation.ensureActive()
                    openWindow(id: "main")
                } label: {
                    Image(systemName: "rectangle.on.rectangle")
                }
                .buttonStyle(.plain)
            }

            if store.recentWorkspaces.isEmpty {
                Text("暂无工作区")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("最近工作区")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ForEach(store.recentWorkspaces) { workspace in
                        Button {
                            store.initiateSwitch(to: workspace)
                            AppActivation.ensureActive()
                            openWindow(id: "main")
                        } label: {
                            HStack {
                                Image(systemName: workspace.icon)
                                    .frame(width: 18)
                                Text(workspace.name)
                                    .lineLimit(1)
                                Spacer()
                            }
                            .padding(.vertical, 2)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Divider()

            if let selected = store.selectedWorkspace {
                Button {
                    store.presentManualCapsule(for: selected)
                    AppActivation.ensureActive()
                    openWindow(id: "main")
                } label: {
                    Label("快速记录胶囊", systemImage: "capsule.portrait.fill")
                }
                .buttonStyle(.plain)
            }

            Button {
                AppActivation.ensureActive()
                openWindow(id: "main")
            } label: {
                Label("打开主窗口", systemImage: "macwindow")
            }
            .buttonStyle(.plain)

            Button {
                openSettings()
            } label: {
                Label("设置", systemImage: "gearshape.fill")
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .sheet(item: $store.capsuleSheetContext) { context in
            CapsuleInputSheet(
                title: "快速记录胶囊",
                onSave: { summary, nextAction, blocker in
                    store.saveCapsule(
                        for: context,
                        summary: summary,
                        nextAction: nextAction,
                        blocker: blocker
                    )
                },
                onSkip: {
                    store.skipCapsuleInput(for: context)
                }
            )
            .frame(width: 520)
        }
    }
}
