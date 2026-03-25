import Foundation

struct BrowserTabContext: Equatable {
    let url: String
    let title: String
}

protocol BrowserTabSnapshotProviding: AnyObject {
    func snapshot(for bundleIdentifier: String) -> BrowserTabContext?
}

protocol AppleScriptRunning {
    func run(script: String) -> String?
}

struct SystemAppleScriptRunner: AppleScriptRunning {
    func run(script: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]

        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = errorPipe

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return nil
        }

        guard process.terminationStatus == 0 else {
            return nil
        }

        let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
        guard let output = String(data: outputData, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
            !output.isEmpty
        else {
            return nil
        }
        return output
    }
}

final class AppleScriptBrowserTabSnapshotProvider: BrowserTabSnapshotProviding {
    private let runner: AppleScriptRunning

    init(runner: AppleScriptRunning = SystemAppleScriptRunner()) {
        self.runner = runner
    }

    func snapshot(for bundleIdentifier: String) -> BrowserTabContext? {
        guard let descriptor = BrowserScriptDescriptor(bundleIdentifier: bundleIdentifier.lowercased()) else {
            return nil
        }
        guard let output = runner.run(script: descriptor.script) else {
            return nil
        }
        let lines = output
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }

        guard let rawURL = lines.first, isProbablyWebURL(rawURL) else {
            return nil
        }
        let title = lines.dropFirst().first ?? ""
        return BrowserTabContext(url: rawURL, title: title)
    }

    private func isProbablyWebURL(_ value: String) -> Bool {
        let lower = value.lowercased()
        return lower.hasPrefix("http://") || lower.hasPrefix("https://")
    }
}

private struct BrowserScriptDescriptor {
    let script: String

    init?(bundleIdentifier: String) {
        switch bundleIdentifier {
        case "com.apple.safari":
            script = Self.safariScript(appName: "Safari")
        case "com.apple.safaritechnologypreview":
            script = Self.safariScript(appName: "Safari Technology Preview")
        case "com.google.chrome":
            script = Self.chromiumScript(appName: "Google Chrome")
        case "com.google.chrome.canary":
            script = Self.chromiumScript(appName: "Google Chrome Canary")
        case "com.microsoft.edgemac":
            script = Self.chromiumScript(appName: "Microsoft Edge")
        case "com.brave.browser":
            script = Self.chromiumScript(appName: "Brave Browser")
        case "company.thebrowser.browser":
            script = Self.chromiumScript(appName: "Arc")
        default:
            return nil
        }
    }

    private static func safariScript(appName: String) -> String {
        """
        tell application "\(appName)"
            if it is running then
                if (count of windows) > 0 then
                    set currentTab to current tab of front window
                    set tabURL to URL of currentTab
                    set tabTitle to name of currentTab
                    return tabURL & linefeed & tabTitle
                end if
            end if
        end tell
        """
    }

    private static func chromiumScript(appName: String) -> String {
        """
        tell application "\(appName)"
            if it is running then
                if (count of windows) > 0 then
                    set currentTab to active tab of front window
                    set tabURL to URL of currentTab
                    set tabTitle to title of currentTab
                    return tabURL & linefeed & tabTitle
                end if
            end if
        end tell
        """
    }
}
