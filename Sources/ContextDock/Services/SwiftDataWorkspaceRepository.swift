import Foundation
import SwiftData

@MainActor
final class SwiftDataWorkspaceRepository: WorkspaceRepository {
    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func fetchWorkspaces() throws -> [Workspace] {
        let descriptor = FetchDescriptor<Workspace>(
            sortBy: [SortDescriptor(\Workspace.updatedAt, order: .reverse)]
        )
        return try modelContext.fetch(descriptor)
    }

    func workspace(id: UUID) throws -> Workspace? {
        let descriptor = FetchDescriptor<Workspace>(
            predicate: #Predicate<Workspace> { workspace in
                workspace.id == id
            }
        )
        return try modelContext.fetch(descriptor).first
    }

    func createWorkspace(name: String, colorHex: String, icon: String, now: Date) throws -> Workspace {
        let workspace = Workspace(
            name: name,
            colorHex: colorHex,
            icon: icon,
            createdAt: now,
            updatedAt: now
        )
        modelContext.insert(workspace)
        try modelContext.save()
        return workspace
    }

    func deleteWorkspace(id: UUID) throws {
        guard let workspace = try workspace(id: id) else {
            throw ContextDockError.workspaceNotFound
        }
        modelContext.delete(workspace)
        try modelContext.save()
    }

    @discardableResult
    func addResource(_ draft: WorkspaceResourceDraft, to workspaceID: UUID, now: Date) throws -> WorkspaceResource {
        guard let workspace = try workspace(id: workspaceID) else {
            throw ContextDockError.workspaceNotFound
        }

        let normalizedValue = draft.value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedValue.isEmpty else {
            throw ContextDockError.invalidResourceValue
        }

        let duplicate = workspace.resources.contains {
            $0.type == draft.type && $0.value.caseInsensitiveCompare(normalizedValue) == .orderedSame
        }
        if duplicate, let existing = workspace.resources.first(where: { $0.type == draft.type && $0.value.caseInsensitiveCompare(normalizedValue) == .orderedSame }) {
            return existing
        }

        let maxOrder = workspace.resources.map(\.order).max() ?? -1
        let order = max(maxOrder + 1, draft.order)
        let resource = WorkspaceResource(
            type: draft.type,
            value: normalizedValue,
            order: order,
            createdAt: now,
            workspace: workspace
        )
        modelContext.insert(resource)
        workspace.resources.append(resource)
        workspace.updatedAt = now
        try modelContext.save()
        return resource
    }

    func mergeResources(_ drafts: [WorkspaceResourceDraft], to workspaceID: UUID, now: Date) throws {
        guard let workspace = try workspace(id: workspaceID) else {
            throw ContextDockError.workspaceNotFound
        }

        var knownKeys = Set(workspace.resources.map { "\($0.type.rawValue)|\($0.value.lowercased())" })
        var nextOrder = (workspace.resources.map(\.order).max() ?? -1) + 1

        for draft in drafts {
            let value = draft.value.trimmingCharacters(in: .whitespacesAndNewlines)
            if value.isEmpty {
                continue
            }
            let key = "\(draft.type.rawValue)|\(value.lowercased())"
            if knownKeys.contains(key) {
                continue
            }

            let resource = WorkspaceResource(
                type: draft.type,
                value: value,
                order: nextOrder,
                createdAt: now,
                workspace: workspace
            )
            nextOrder += 1
            knownKeys.insert(key)
            modelContext.insert(resource)
            workspace.resources.append(resource)
        }

        workspace.updatedAt = now
        try modelContext.save()
    }

    func deleteResource(resourceID: UUID, from workspaceID: UUID, now: Date) throws {
        guard let workspace = try workspace(id: workspaceID) else {
            throw ContextDockError.workspaceNotFound
        }
        guard let index = workspace.resources.firstIndex(where: { $0.id == resourceID }) else {
            return
        }
        let resource = workspace.resources[index]
        workspace.resources.remove(at: index)
        modelContext.delete(resource)
        workspace.updatedAt = now
        try modelContext.save()
    }

    func touchWorkspace(id: UUID, now: Date) throws {
        guard let workspace = try workspace(id: id) else {
            throw ContextDockError.workspaceNotFound
        }
        workspace.updatedAt = now
        try modelContext.save()
    }
}
