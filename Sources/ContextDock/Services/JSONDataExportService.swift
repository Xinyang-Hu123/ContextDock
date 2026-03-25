import Foundation

private struct ExportPayload: Codable {
    struct WorkspacePayload: Codable {
        let id: UUID
        let name: String
        let colorHex: String
        let icon: String
        let createdAt: Date
        let updatedAt: Date
        let resources: [ResourcePayload]
        let capsules: [CapsulePayload]
    }

    struct ResourcePayload: Codable {
        let id: UUID
        let type: WorkspaceResourceType
        let value: String
        let order: Int
        let createdAt: Date
    }

    struct CapsulePayload: Codable {
        let id: UUID
        let summary: String
        let nextAction: String
        let blocker: String
        let timestamp: Date
    }

    let generatedAt: Date
    let workspaces: [WorkspacePayload]
}

final class JSONDataExportService: DataExportService {
    func export(workspaces: [Workspace], capsules: [ContextCapsule], generatedAt: Date) throws -> Data {
        let capsulesByWorkspace = Dictionary(grouping: capsules) { capsule in
            capsule.workspace?.id
        }

        let payload = ExportPayload(
            generatedAt: generatedAt,
            workspaces: workspaces.map { workspace in
                let matchedCapsules = capsulesByWorkspace[workspace.id] ?? []
                return ExportPayload.WorkspacePayload(
                    id: workspace.id,
                    name: workspace.name,
                    colorHex: workspace.colorHex,
                    icon: workspace.icon,
                    createdAt: workspace.createdAt,
                    updatedAt: workspace.updatedAt,
                    resources: workspace.sortedResources.map { resource in
                        ExportPayload.ResourcePayload(
                            id: resource.id,
                            type: resource.type,
                            value: resource.value,
                            order: resource.order,
                            createdAt: resource.createdAt
                        )
                    },
                    capsules: matchedCapsules
                        .sorted { $0.timestamp > $1.timestamp }
                        .map { capsule in
                            ExportPayload.CapsulePayload(
                                id: capsule.id,
                                summary: capsule.summary,
                                nextAction: capsule.nextAction,
                                blocker: capsule.blocker,
                                timestamp: capsule.timestamp
                            )
                        }
                )
            }
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(payload)
    }
}
