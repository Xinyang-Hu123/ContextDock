import SwiftUI

struct CapsuleInputSheet: View {
    let title: String
    let onSave: (_ summary: String, _ nextAction: String, _ blocker: String) -> Void
    let onSkip: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var summary = ""
    @State private var nextAction = ""
    @State private var blocker = ""
    @FocusState private var nextActionFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.title3.bold())
            Text("建议 10 秒内写下下一步与阻塞点，恢复时可直接继续。")
                .font(.callout)
                .foregroundStyle(.secondary)

            TextField("一句话摘要（可选）", text: $summary)
                .textFieldStyle(.roundedBorder)

            TextField("下一步（建议必填）", text: $nextAction)
                .textFieldStyle(.roundedBorder)
                .focused($nextActionFocused)

            TextField("阻塞点（可选）", text: $blocker)
                .textFieldStyle(.roundedBorder)

            HStack {
                Button("跳过") {
                    onSkip()
                    dismiss()
                }
                Spacer()
                Button("保存并继续") {
                    onSave(summary, nextAction, blocker)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .background(.regularMaterial)
        .onAppear {
            AppActivation.ensureActive()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                nextActionFocused = true
            }
        }
    }
}
