import XCTest
@testable import ContextDock

final class LaunchPlanTests: XCTestCase {
    func testOrderedItemsSortByOrderThenValue() {
        let items: [LaunchPlan.Item] = [
            .init(id: UUID(), type: .url, value: "https://b.com", order: 2),
            .init(id: UUID(), type: .app, value: "com.demo.app", order: 1),
            .init(id: UUID(), type: .url, value: "https://a.com", order: 2),
        ]
        let plan = LaunchPlan(workspaceID: UUID(), items: items, throttleMs: 500)

        XCTAssertEqual(
            plan.orderedItems.map(\.value),
            ["com.demo.app", "https://a.com", "https://b.com"]
        )
    }

    func testThrottleHasSafetyLowerBound() {
        let plan = LaunchPlan(workspaceID: UUID(), items: [], throttleMs: 10)
        XCTAssertEqual(plan.throttleMs, 100)
    }
}
