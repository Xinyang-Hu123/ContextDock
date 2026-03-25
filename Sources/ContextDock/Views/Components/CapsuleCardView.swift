import SwiftUI

struct CapsuleCardView: View {
    let capsule: ContextCapsule

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(capsule.summary)
                .font(.callout.weight(.medium))
            if !capsule.nextAction.isEmpty {
                Text("下一步：\(capsule.nextAction)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if !capsule.blocker.isEmpty {
                Text("阻塞点：\(capsule.blocker)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
