import XCTest
@testable import ContextDock

@MainActor
final class SnapshotServiceTests: XCTestCase {
    func testCaptureRunningAppsFiltersSystemAndDuplicates() {
        let provider = FakeRunningApplicationProvider(
            running: [
                .init(bundleIdentifier: "com.apple.finder", localizedName: "Finder", activationPolicy: .regular),
                .init(bundleIdentifier: "com.demo.editor", localizedName: "Editor", activationPolicy: .regular),
                .init(bundleIdentifier: "com.demo.editor", localizedName: "Editor2", activationPolicy: .regular),
                .init(bundleIdentifier: "com.demo.helper", localizedName: "Helper", activationPolicy: .accessory),
                .init(bundleIdentifier: "com.demo.browser", localizedName: "Browser", activationPolicy: .regular),
            ],
            frontmost: nil
        )
        let service = SystemSnapshotService(
            provider: provider,
            includeAppleApps: false,
            frontmostTracker: FakeFrontmostTracker(recentApplications: [])
        )

        let apps = service.captureRunningApps()

        XCTAssertEqual(apps.count, 2)
        XCTAssertEqual(Set(apps.map(\.value)), Set(["com.demo.editor", "com.demo.browser"]))
    }

    func testCaptureFrontmostAppIncludesAppleAppWhenRequestedFromFrontmost() {
        let provider = FakeRunningApplicationProvider(
            running: [],
            frontmost: .init(bundleIdentifier: "com.apple.Safari", localizedName: "Safari", activationPolicy: .regular)
        )
        let service = SystemSnapshotService(
            provider: provider,
            includeAppleApps: false,
            frontmostTracker: FakeFrontmostTracker(recentApplications: [])
        )

        let captured = service.captureFrontmostApp()
        XCTAssertEqual(captured?.value, "com.apple.Safari")
    }

    func testCaptureFrontmostFallsBackToRecentNonSelfApp() {
        let provider = FakeRunningApplicationProvider(
            running: [],
            frontmost: .init(bundleIdentifier: "com.contextdock.app", localizedName: "ContextDock", activationPolicy: .regular)
        )
        let tracker = FakeFrontmostTracker(
            recentApplications: [
                .init(bundleIdentifier: "com.contextdock.app", localizedName: "ContextDock", activationPolicy: .regular),
                .init(bundleIdentifier: "com.apple.dt.Xcode", localizedName: "Xcode", activationPolicy: .regular),
            ]
        )
        let service = SystemSnapshotService(
            provider: provider,
            includeAppleApps: false,
            excludedBundleIdentifiers: ["com.contextdock.app"],
            frontmostTracker: tracker
        )

        let captured = service.captureFrontmostApp()
        XCTAssertEqual(captured?.value, "com.apple.dt.Xcode")
    }

    func testCaptureFrontmostContextIncludesBrowserURL() {
        let provider = FakeRunningApplicationProvider(
            running: [],
            frontmost: .init(bundleIdentifier: "com.apple.Safari", localizedName: "Safari", activationPolicy: .regular)
        )
        let tabProvider = FakeBrowserTabSnapshotProvider(
            context: BrowserTabContext(
                url: "https://developer.apple.com/documentation",
                title: "Apple Developer Documentation"
            )
        )
        let service = SystemSnapshotService(
            provider: provider,
            includeAppleApps: false,
            frontmostTracker: FakeFrontmostTracker(recentApplications: []),
            browserTabProvider: tabProvider
        )

        let drafts = service.captureFrontmostContext()

        XCTAssertEqual(drafts.count, 2)
        XCTAssertEqual(drafts.first?.type, .app)
        XCTAssertEqual(drafts.first?.value, "com.apple.Safari")
        XCTAssertEqual(drafts.last?.type, .url)
        XCTAssertEqual(drafts.last?.value, "https://developer.apple.com/documentation")
    }
}

private struct FakeRunningApplicationProvider: RunningApplicationProviding {
    var running: [RunningApplicationInfo]
    var frontmost: RunningApplicationInfo?

    func runningApplications() -> [RunningApplicationInfo] {
        running
    }

    func frontmostApplication() -> RunningApplicationInfo? {
        frontmost
    }
}

@MainActor
private final class FakeFrontmostTracker: FrontmostAppTracking {
    let recentApplications: [RunningApplicationInfo]

    init(recentApplications: [RunningApplicationInfo]) {
        self.recentApplications = recentApplications
    }
}

private final class FakeBrowserTabSnapshotProvider: BrowserTabSnapshotProviding {
    private let context: BrowserTabContext?

    init(context: BrowserTabContext?) {
        self.context = context
    }

    func snapshot(for bundleIdentifier: String) -> BrowserTabContext? {
        _ = bundleIdentifier
        return context
    }
}
