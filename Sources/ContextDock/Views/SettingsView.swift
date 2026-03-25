import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var store: ContextDockStore

    var body: some View {
        Form {
            Section("权限") {
                HStack {
                    Text("辅助功能权限")
                    Spacer()
                    Label(store.accessibilityState.title, systemImage: stateSymbol(for: store.accessibilityState))
                        .foregroundStyle(stateColor(for: store.accessibilityState))
                }

                Button("请求权限（可选）") {
                    store.requestAccessibilityPermission()
                }
            }

            Section("启动行为") {
                Toggle(
                    "开机启动",
                    isOn: Binding(
                        get: { store.openAtLoginEnabled },
                        set: { store.updateOpenAtLogin($0) }
                    )
                )

                Stepper(
                    value: Binding(
                        get: { store.launchThrottleMs },
                        set: { store.updateLaunchThrottle($0) }
                    ),
                    in: 100 ... 3000,
                    step: 100
                ) {
                    Text("切换节流：\(store.launchThrottleMs) ms")
                }
            }

            Section("数据") {
                Button("导出 JSON") {
                    exportData()
                }
            }
        }
        .formStyle(.grouped)
        .padding(16)
    }

    private func stateSymbol(for state: AccessibilityAuthorizationState) -> String {
        switch state {
        case .notDetermined:
            return "questionmark.circle"
        case .denied:
            return "xmark.circle.fill"
        case .granted:
            return "checkmark.circle.fill"
        }
    }

    private func stateColor(for state: AccessibilityAuthorizationState) -> Color {
        switch state {
        case .notDetermined:
            return .secondary
        case .denied:
            return .red
        case .granted:
            return .green
        }
    }

    private func exportData() {
        let panel = NSSavePanel()
        panel.canCreateDirectories = true
        panel.allowedContentTypes = [UTType.json]
        panel.nameFieldStringValue = "contextdock-export-\(Int(Date().timeIntervalSince1970)).json"
        panel.title = "导出 ContextDock 数据"

        if panel.runModal() == .OK, let url = panel.url {
            store.exportData(to: url)
        }
    }
}
