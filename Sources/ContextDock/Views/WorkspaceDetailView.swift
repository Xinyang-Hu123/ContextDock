import SwiftUI

struct WorkspaceDetailView: View {
    @EnvironmentObject private var store: ContextDockStore
    let workspace: Workspace

    @State private var resourceType: WorkspaceResourceType = .app
    @State private var resourceValue = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                headerCard
                resourcesCard
                capsuleCard
            }
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill((Color(hex: workspace.colorHex) ?? .accentColor).gradient)
                        .frame(width: 44, height: 44)
                    Image(systemName: workspace.icon)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(workspace.name)
                        .font(.title2.bold())
                    Text("上次更新：\(RelativeDateFormatter.text(for: workspace.updatedAt))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    Task {
                        await store.launchWorkspaceNow(workspace)
                    }
                } label: {
                    Label("启动工作区", systemImage: "play.circle.fill")
                }
                .buttonStyle(.borderedProminent)
            }

            if let capsule = store.latestCapsule(for: workspace) {
                CapsuleCardView(capsule: capsule)
            } else {
                Text("还没有胶囊记录。建议切换前用 10 秒记录下一步。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var resourcesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("资源", systemImage: "link.badge.plus")
                    .font(.headline)
                Spacer()
                Button("抓取前台上下文") {
                    store.captureFrontmostContext(to: workspace)
                }
                Button("抓取运行中 App") {
                    store.captureRunningApps(to: workspace)
                }
            }

            VStack(spacing: 8) {
                ForEach(workspace.sortedResources) { resource in
                    HStack(spacing: 10) {
                        Image(systemName: resource.type.symbolName)
                            .foregroundStyle(.secondary)
                            .frame(width: 18)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(resource.type.title)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(resource.value)
                                .font(.callout)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button(role: .destructive) {
                            store.deleteResource(resource, from: workspace)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Picker("类型", selection: $resourceType) {
                    ForEach(WorkspaceResourceType.allCases) { type in
                        Text(type.title).tag(type)
                    }
                }
                .pickerStyle(.segmented)

                HStack {
                    TextField(placeholder(for: resourceType), text: $resourceValue)
                        .textFieldStyle(.roundedBorder)
                    Button("添加") {
                        store.addResource(type: resourceType, value: resourceValue, to: workspace)
                        resourceValue = ""
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(resourceValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var capsuleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Context Capsule", systemImage: "capsule.portrait.fill")
                    .font(.headline)
                Spacer()
                Button("记录胶囊") {
                    store.presentManualCapsule(for: workspace)
                }
                .buttonStyle(.bordered)
            }

            if let capsule = store.latestCapsule(for: workspace) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(capsule.summary)
                        .font(.body)
                    if !capsule.nextAction.isEmpty {
                        Text("下一步：\(capsule.nextAction)")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    if !capsule.blocker.isEmpty {
                        Text("阻塞点：\(capsule.blocker)")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Text("记录时间：\(RelativeDateFormatter.text(for: capsule.timestamp))")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            } else {
                Text("暂无记录。每次切换前快速写下下一步，恢复效率会明显提升。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func placeholder(for type: WorkspaceResourceType) -> String {
        switch type {
        case .app:
            return "例如：com.apple.dt.Xcode"
        case .file:
            return "例如：~/Desktop/项目文档.md"
        case .url:
            return "例如：https://github.com"
        case .terminalCmd:
            return "例如：cd ~/project && npm run dev"
        }
    }
}
