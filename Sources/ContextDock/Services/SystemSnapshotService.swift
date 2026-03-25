import AppKit
import Foundation

enum AppActivationPolicy: Equatable {
    case regular
    case accessory
    case prohibited
}

struct RunningApplicationInfo: Equatable {
    var bundleIdentifier: String?
    var localizedName: String?
    var activationPolicy: AppActivationPolicy
}

protocol RunningApplicationProviding {
    func runningApplications() -> [RunningApplicationInfo]
    func frontmostApplication() -> RunningApplicationInfo?
}

@MainActor
protocol FrontmostAppTracking: AnyObject {
    var recentApplications: [RunningApplicationInfo] { get }
}

struct SystemRunningApplicationProvider: RunningApplicationProviding {
    func runningApplications() -> [RunningApplicationInfo] {
        NSWorkspace.shared.runningApplications.map { app in
            RunningApplicationInfo(
                bundleIdentifier: app.bundleIdentifier,
                localizedName: app.localizedName,
                activationPolicy: map(policy: app.activationPolicy)
            )
        }
    }

    func frontmostApplication() -> RunningApplicationInfo? {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            return nil
        }
        return RunningApplicationInfo(
            bundleIdentifier: app.bundleIdentifier,
            localizedName: app.localizedName,
            activationPolicy: map(policy: app.activationPolicy)
        )
    }

    private func map(policy: NSApplication.ActivationPolicy) -> AppActivationPolicy {
        switch policy {
        case .regular:
            return .regular
        case .accessory:
            return .accessory
        case .prohibited:
            return .prohibited
        @unknown default:
            return .prohibited
        }
    }
}

@MainActor
final class WorkspaceFrontmostAppTracker: NSObject, FrontmostAppTracking {
    static let shared = WorkspaceFrontmostAppTracker()

    private(set) var recentApplications: [RunningApplicationInfo] = []

    override init() {
        super.init()

        if let app = NSWorkspace.shared.frontmostApplication {
            insertRecent(Self.makeInfo(from: app))
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleActivation(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
    }

    @objc
    private func handleActivation(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
            return
        }
        insertRecent(Self.makeInfo(from: app))
    }

    private func insertRecent(_ app: RunningApplicationInfo) {
        guard let bundleID = app.bundleIdentifier?.lowercased(), !bundleID.isEmpty else {
            return
        }
        recentApplications.removeAll { $0.bundleIdentifier?.lowercased() == bundleID }
        recentApplications.insert(app, at: 0)
        if recentApplications.count > 12 {
            recentApplications = Array(recentApplications.prefix(12))
        }
    }

    private static func makeInfo(from app: NSRunningApplication) -> RunningApplicationInfo {
        RunningApplicationInfo(
            bundleIdentifier: app.bundleIdentifier,
            localizedName: app.localizedName,
            activationPolicy: map(policy: app.activationPolicy)
        )
    }

    private static func map(policy: NSApplication.ActivationPolicy) -> AppActivationPolicy {
        switch policy {
        case .regular:
            return .regular
        case .accessory:
            return .accessory
        case .prohibited:
            return .prohibited
        @unknown default:
            return .prohibited
        }
    }
}

@MainActor
final class SystemSnapshotService: SnapshotService {
    private let provider: RunningApplicationProviding
    private let includeAppleApps: Bool
    private let excludedBundleIdentifiers: Set<String>
    private let frontmostTracker: FrontmostAppTracking
    private let browserTabProvider: BrowserTabSnapshotProviding

    init(
        provider: RunningApplicationProviding = SystemRunningApplicationProvider(),
        includeAppleApps: Bool = true,
        excludedBundleIdentifiers: Set<String> = [],
        frontmostTracker: FrontmostAppTracking = WorkspaceFrontmostAppTracker.shared,
        browserTabProvider: BrowserTabSnapshotProviding = AppleScriptBrowserTabSnapshotProvider()
    ) {
        self.provider = provider
        self.includeAppleApps = includeAppleApps
        self.frontmostTracker = frontmostTracker
        self.browserTabProvider = browserTabProvider

        var normalizedExcluded = Set(excludedBundleIdentifiers.map { $0.lowercased() })
        if let bundleID = Bundle.main.bundleIdentifier?.lowercased() {
            normalizedExcluded.insert(bundleID)
        }
        normalizedExcluded.insert("com.apple.dock")
        normalizedExcluded.insert("com.apple.loginwindow")
        self.excludedBundleIdentifiers = normalizedExcluded
    }

    func captureRunningApps() -> [WorkspaceResourceDraft] {
        var seen = Set<String>()
        return provider.runningApplications()
            .filter { shouldInclude($0, includeApple: includeAppleApps) }
            .compactMap { app in
                guard let bundleID = app.bundleIdentifier else {
                    return nil
                }
                if seen.contains(bundleID.lowercased()) {
                    return nil
                }
                seen.insert(bundleID.lowercased())
                return WorkspaceResourceDraft(
                    type: .app,
                    value: bundleID,
                    order: seen.count - 1,
                    displayName: app.localizedName ?? bundleID
                )
            }
            .sorted { $0.displayName.localizedCompare($1.displayName) == .orderedAscending }
    }

    func captureFrontmostApp() -> WorkspaceResourceDraft? {
        if let app = provider.frontmostApplication(), shouldInclude(app, includeApple: true), let bundleID = app.bundleIdentifier {
            return WorkspaceResourceDraft(
                type: .app,
                value: bundleID,
                order: 0,
                displayName: app.localizedName ?? bundleID
            )
        }

        for candidate in frontmostTracker.recentApplications {
            guard shouldInclude(candidate, includeApple: true), let bundleID = candidate.bundleIdentifier else {
                continue
            }
            return WorkspaceResourceDraft(
                type: .app,
                value: bundleID,
                order: 0,
                displayName: candidate.localizedName ?? bundleID
            )
        }
        return nil
    }

    func captureFrontmostContext() -> [WorkspaceResourceDraft] {
        guard let appDraft = captureFrontmostApp() else {
            return []
        }

        var drafts = [appDraft]
        if let tabContext = browserTabProvider.snapshot(for: appDraft.value) {
            drafts.append(
                WorkspaceResourceDraft(
                    type: .url,
                    value: tabContext.url,
                    order: 1,
                    displayName: tabContext.title.isEmpty ? tabContext.url : tabContext.title
                )
            )
        }
        return drafts
    }

    private func shouldInclude(_ app: RunningApplicationInfo, includeApple: Bool) -> Bool {
        guard app.activationPolicy == .regular else {
            return false
        }
        guard let bundleID = app.bundleIdentifier, !bundleID.isEmpty else {
            return false
        }
        let normalizedBundleID = bundleID.lowercased()
        if excludedBundleIdentifiers.contains(normalizedBundleID) {
            return false
        }
        if !includeApple && normalizedBundleID.hasPrefix("com.apple.") {
            return false
        }
        return true
    }
}
