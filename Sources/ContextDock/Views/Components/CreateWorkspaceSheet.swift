import SwiftUI

struct CreateWorkspaceSheet: View {
    @Binding var workspaceName: String
    let onCancel: () -> Void
    let onCreate: () -> Void

    @FocusState private var isNameFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("新建工作区")
                .font(.title3.bold())
            Text("建议按项目或任务命名，例如「iOS 客户端发布」")
                .font(.callout)
                .foregroundStyle(.secondary)
            TextField("工作区名称", text: $workspaceName)
                .textFieldStyle(.roundedBorder)
                .focused($isNameFocused)
            HStack {
                Button("取消") {
                    onCancel()
                }
                Spacer()
                Button("快速创建") {
                    if workspaceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        workspaceName = "工作区 \(Int(Date().timeIntervalSince1970) % 100000)"
                    }
                    onCreate()
                }
                Button("创建") {
                    onCreate()
                }
                .buttonStyle(.borderedProminent)
                .disabled(workspaceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .background(.regularMaterial)
        .onAppear {
            AppActivation.ensureActive()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                isNameFocused = true
            }
        }
    }
}
