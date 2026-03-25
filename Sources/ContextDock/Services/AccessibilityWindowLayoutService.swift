import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

private struct WindowLayoutFrame: Codable {
    let x: Double
    let y: Double
    let width: Double
    let height: Double

    init(rect: CGRect) {
        x = rect.origin.x
        y = rect.origin.y
        width = rect.size.width
        height = rect.size.height
    }

    var cgRect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}

@MainActor
final class AccessibilityWindowLayoutService: WindowLayoutService {
    private let permissionService: PermissionService
    private let userDefaults: UserDefaults
    private let keyPrefix = "window.layout."

    init(permissionService: PermissionService, userDefaults: UserDefaults = .standard) {
        self.permissionService = permissionService
        self.userDefaults = userDefaults
    }

    func captureLayout(for workspace: Workspace) {
        guard permissionService.accessibilityState == .granted else {
            return
        }
        let appBundleIDs = Set(workspace.resources.filter { $0.type == .app }.map(\.value))
        guard !appBundleIDs.isEmpty else {
            return
        }

        let options: CGWindowListOption = [.excludeDesktopElements, .optionOnScreenOnly]
        guard let rawWindows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return
        }

        var capturedFrames: [String: WindowLayoutFrame] = [:]
        for info in rawWindows {
            guard
                let ownerPID = info[kCGWindowOwnerPID as String] as? Int,
                let bounds = info[kCGWindowBounds as String] as? [String: Any],
                let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary)
            else {
                continue
            }

            let processID = pid_t(ownerPID)
            guard let app = NSRunningApplication(processIdentifier: processID), let bundleID = app.bundleIdentifier else {
                continue
            }
            guard appBundleIDs.contains(bundleID), capturedFrames[bundleID] == nil else {
                continue
            }
            capturedFrames[bundleID] = WindowLayoutFrame(rect: rect)
        }

        guard !capturedFrames.isEmpty else {
            return
        }

        if let data = try? JSONEncoder().encode(capturedFrames) {
            userDefaults.set(data, forKey: key(for: workspace.id))
        }
    }

    func restoreLayout(for workspace: Workspace) {
        guard permissionService.accessibilityState == .granted else {
            return
        }
        guard
            let data = userDefaults.data(forKey: key(for: workspace.id)),
            let savedFrames = try? JSONDecoder().decode([String: WindowLayoutFrame].self, from: data)
        else {
            return
        }

        let appBundleIDs = workspace.sortedResources
            .filter { $0.type == .app }
            .map(\.value)

        for bundleID in appBundleIDs {
            guard let frame = savedFrames[bundleID] else {
                continue
            }
            applyFrame(frame.cgRect, toBundleIdentifier: bundleID)
        }
    }

    private func key(for workspaceID: UUID) -> String {
        keyPrefix + workspaceID.uuidString
    }

    private func applyFrame(_ frame: CGRect, toBundleIdentifier bundleIdentifier: String) {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first else {
            return
        }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        var windowsRef: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(appElement, "AXWindows" as CFString, &windowsRef)
        guard status == .success, let windows = windowsRef as? [AXUIElement], let window = windows.first else {
            return
        }

        var point = CGPoint(x: frame.origin.x, y: frame.origin.y)
        var size = CGSize(width: frame.width, height: frame.height)

        if let positionValue = AXValueCreate(.cgPoint, &point) {
            _ = AXUIElementSetAttributeValue(window, "AXPosition" as CFString, positionValue)
        }
        if let sizeValue = AXValueCreate(.cgSize, &size) {
            _ = AXUIElementSetAttributeValue(window, "AXSize" as CFString, sizeValue)
        }
    }
}
