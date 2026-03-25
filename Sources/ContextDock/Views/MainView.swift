import SwiftUI

struct MainView: View {
    @EnvironmentObject private var store: ContextDockStore
    @State private var showingCreateWorkspaceSheet = false
    @State private var workspaceName = ""

    var body: some View {
        ZStack {
            NavigationSplitView {
                sidebar
            } detail: {
                Group {
                    if let workspace = store.selectedWorkspace {
                        WorkspaceDetailView(workspace: workspace)
                            .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    } else {
                        ContentUnavailableView(
                            "还没有工作区",
                            systemImage: "square.stack.3d.up.slash",
                            description: Text("新建一个工作区，开始你的上下文切换。")
                        )
                    }
                }
                .padding(16)
            }
            .blur(radius: showingCreateWorkspaceSheet ? 1.5 : 0)
            .allowsHitTesting(!showingCreateWorkspaceSheet)

            if showingCreateWorkspaceSheet {
                Color.black.opacity(0.18)
                    .ignoresSafeArea()

                CreateWorkspaceSheet(
                    workspaceName: $workspaceName,
                    onCancel: {
                        showingCreateWorkspaceSheet = false
                    },
                    onCreate: {
                        store.createWorkspace(named: workspaceName)
                        workspaceName = ""
                        showingCreateWorkspaceSheet = false
                    }
                )
                .frame(width: 460)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: .black.opacity(0.22), radius: 20, y: 10)
            }
        }
        .animation(.smooth(duration: 0.2), value: store.selectedWorkspaceID)
        .animation(.smooth(duration: 0.2), value: showingCreateWorkspaceSheet)
        .sheet(item: $store.capsuleSheetContext) { context in
            CapsuleInputSheet(
                title: title(for: context),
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
        .alert(
            "ContextDock 提示",
            isPresented: Binding(
                get: { store.lastErrorMessage != nil },
                set: { isPresented in
                    if !isPresented {
                        store.clearError()
                    }
                }
            )
        ) {
            Button("知道了", role: .cancel) {
                store.clearError()
            }
        } message: {
            Text(store.lastErrorMessage ?? "")
        }
        .toolbar {
            ToolbarItemGroup {
                Button {
                    AppActivation.ensureActive()
                    workspaceName = ""
                    showingCreateWorkspaceSheet = true
                } label: {
                    Label("新建工作区", systemImage: "plus")
                }

                Button {
                    store.launchSelectedWorkspace()
                } label: {
                    Label("启动当前", systemImage: "play.fill")
                }
                .disabled(store.selectedWorkspace == nil)
            }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("ContextDock")
                        .font(.title3.bold())
                    Text("快速回到可执行状态")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    AppActivation.ensureActive()
                    workspaceName = ""
                    showingCreateWorkspaceSheet = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)

            List {
                ForEach(store.workspaces) { workspace in
                    WorkspaceRowView(
                        workspace: workspace,
                        isSelected: workspace.id == store.selectedWorkspaceID
                    )
                    .contentShape(Rectangle())
                    .onTapGesture {
                        store.initiateSwitch(to: workspace)
                    }
                    .contextMenu {
                        Button(role: .destructive) {
                            store.deleteWorkspace(workspace)
                        } label: {
                            Label("删除工作区", systemImage: "trash")
                        }
                    }
                }
            }
            .listStyle(.sidebar)
        }
        .padding(.bottom, 10)
    }

    private func title(for context: CapsuleSheetContext) -> String {
        let name = store.workspaces.first(where: { $0.id == context.workspaceID })?.name ?? "当前工作区"
        switch context.mode {
        case .manual:
            return "记录胶囊 · \(name)"
        case .beforeSwitch:
            return "切换前记录 · \(name)"
        }
    }
}
