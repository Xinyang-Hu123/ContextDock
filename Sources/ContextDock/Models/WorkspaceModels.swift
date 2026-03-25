import Foundation
import SwiftData

@Model
final class Workspace {
    @Attribute(.unique) var id: UUID
    var name: String
    var colorHex: String
    var icon: String
    var createdAt: Date
    var updatedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \WorkspaceResource.workspace)
    var resources: [WorkspaceResource]

    @Relationship(deleteRule: .cascade, inverse: \ContextCapsule.workspace)
    var capsules: [ContextCapsule]

    init(
        id: UUID = UUID(),
        name: String,
        colorHex: String,
        icon: String,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        resources: [WorkspaceResource] = [],
        capsules: [ContextCapsule] = []
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.icon = icon
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.resources = resources
        self.capsules = capsules
    }

    var sortedResources: [WorkspaceResource] {
        resources.sorted {
            if $0.order == $1.order {
                return $0.value.localizedCompare($1.value) == .orderedAscending
            }
            return $0.order < $1.order
        }
    }
}

@Model
final class WorkspaceResource {
    @Attribute(.unique) var id: UUID
    var typeRaw: String
    var value: String
    var order: Int
    var createdAt: Date
    var workspace: Workspace?

    init(
        id: UUID = UUID(),
        type: WorkspaceResourceType,
        value: String,
        order: Int,
        createdAt: Date = .now,
        workspace: Workspace? = nil
    ) {
        self.id = id
        self.typeRaw = type.rawValue
        self.value = value
        self.order = order
        self.createdAt = createdAt
        self.workspace = workspace
    }

    var type: WorkspaceResourceType {
        get { WorkspaceResourceType(rawValue: typeRaw) ?? .app }
        set { typeRaw = newValue.rawValue }
    }
}

@Model
final class ContextCapsule {
    @Attribute(.unique) var id: UUID
    var summary: String
    var nextAction: String
    var blocker: String
    var timestamp: Date
    var workspace: Workspace?

    init(
        id: UUID = UUID(),
        summary: String,
        nextAction: String,
        blocker: String,
        timestamp: Date = .now,
        workspace: Workspace? = nil
    ) {
        self.id = id
        self.summary = summary
        self.nextAction = nextAction
        self.blocker = blocker
        self.timestamp = timestamp
        self.workspace = workspace
    }
}

enum WorkspaceResourceType: String, Codable, CaseIterable, Identifiable {
    case app
    case file
    case url
    case terminalCmd

    var id: String { rawValue }

    var title: String {
        switch self {
        case .app:
            return "App"
        case .file:
            return "文件"
        case .url:
            return "链接"
        case .terminalCmd:
            return "终端命令"
        }
    }

    var symbolName: String {
        switch self {
        case .app:
            return "app.connected.to.app.below.fill"
        case .file:
            return "doc.text.fill"
        case .url:
            return "link"
        case .terminalCmd:
            return "terminal.fill"
        }
    }
}

struct WorkspaceResourceDraft: Equatable {
    var type: WorkspaceResourceType
    var value: String
    var order: Int
    var displayName: String
}

struct LaunchPlan: Equatable {
    struct Item: Identifiable, Equatable {
        let id: UUID
        let type: WorkspaceResourceType
        let value: String
        let order: Int
    }

    let workspaceID: UUID
    let items: [Item]
    let throttleMs: Int

    init(workspaceID: UUID, items: [Item], throttleMs: Int) {
        self.workspaceID = workspaceID
        self.items = items
        self.throttleMs = max(100, throttleMs)
    }

    var orderedItems: [Item] {
        items.sorted {
            if $0.order == $1.order {
                return $0.value.localizedCompare($1.value) == .orderedAscending
            }
            return $0.order < $1.order
        }
    }
}

enum AccessibilityAuthorizationState: String, Codable, Equatable {
    case notDetermined
    case denied
    case granted

    var title: String {
        switch self {
        case .notDetermined:
            return "未决定"
        case .denied:
            return "未授权"
        case .granted:
            return "已授权"
        }
    }
}

enum PermissionState: Equatable {
    case accessibility(AccessibilityAuthorizationState)
}

enum ContextDockError: LocalizedError {
    case workspaceNotFound
    case invalidResourceValue
    case launchFailed(String)
    case exportFailed

    var errorDescription: String? {
        switch self {
        case .workspaceNotFound:
            return "未找到对应的工作区。"
        case .invalidResourceValue:
            return "资源内容格式不正确。"
        case let .launchFailed(reason):
            return "启动资源失败：\(reason)"
        case .exportFailed:
            return "导出失败。"
        }
    }
}
