import Foundation
import SwiftData

@MainActor
final class SwiftDataCapsuleService: CapsuleService {
    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func latestCapsule(for workspaceID: UUID) throws -> ContextCapsule? {
        let allCapsules = try fetchAllCapsules()
        return allCapsules.first { $0.workspace?.id == workspaceID }
    }

    @discardableResult
    func saveCapsule(
        for workspaceID: UUID,
        summary: String,
        nextAction: String,
        blocker: String,
        timestamp: Date
    ) throws -> ContextCapsule {
        let descriptor = FetchDescriptor<Workspace>(
            predicate: #Predicate<Workspace> { workspace in
                workspace.id == workspaceID
            }
        )
        guard let workspace = try modelContext.fetch(descriptor).first else {
            throw ContextDockError.workspaceNotFound
        }

        let capsule = ContextCapsule(
            summary: summary.trimmingCharacters(in: .whitespacesAndNewlines),
            nextAction: nextAction.trimmingCharacters(in: .whitespacesAndNewlines),
            blocker: blocker.trimmingCharacters(in: .whitespacesAndNewlines),
            timestamp: timestamp,
            workspace: workspace
        )
        modelContext.insert(capsule)
        workspace.capsules.append(capsule)
        workspace.updatedAt = timestamp
        try modelContext.save()
        return capsule
    }

    func fetchAllCapsules() throws -> [ContextCapsule] {
        let descriptor = FetchDescriptor<ContextCapsule>(
            sortBy: [SortDescriptor(\ContextCapsule.timestamp, order: .reverse)]
        )
        return try modelContext.fetch(descriptor)
    }
}
