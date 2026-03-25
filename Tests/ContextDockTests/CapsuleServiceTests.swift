import SwiftData
import XCTest
@testable import ContextDock

@MainActor
final class CapsuleServiceTests: XCTestCase {
    func testCapsuleReadWriteIsIsolatedByWorkspace() throws {
        let container = try makeInMemoryContainer()
        let context = ModelContext(container)
        let repo = SwiftDataWorkspaceRepository(modelContext: context)
        let service = SwiftDataCapsuleService(modelContext: context)

        let w1 = try repo.createWorkspace(name: "A", colorHex: "#0A84FF", icon: "swift", now: .now)
        let w2 = try repo.createWorkspace(name: "B", colorHex: "#30D158", icon: "hammer.fill", now: .now)

        _ = try service.saveCapsule(
            for: w1.id,
            summary: "old",
            nextAction: "n1",
            blocker: "",
            timestamp: Date(timeIntervalSince1970: 1000)
        )
        _ = try service.saveCapsule(
            for: w2.id,
            summary: "other",
            nextAction: "n2",
            blocker: "",
            timestamp: Date(timeIntervalSince1970: 2000)
        )
        _ = try service.saveCapsule(
            for: w1.id,
            summary: "latest",
            nextAction: "n3",
            blocker: "waiting",
            timestamp: Date(timeIntervalSince1970: 3000)
        )

        let latestW1 = try service.latestCapsule(for: w1.id)
        let latestW2 = try service.latestCapsule(for: w2.id)

        XCTAssertEqual(latestW1?.summary, "latest")
        XCTAssertEqual(latestW2?.summary, "other")
    }

    private func makeInMemoryContainer() throws -> ModelContainer {
        let schema = Schema([
            Workspace.self,
            WorkspaceResource.self,
            ContextCapsule.self,
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
