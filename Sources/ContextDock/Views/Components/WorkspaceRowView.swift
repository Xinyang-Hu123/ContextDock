import SwiftUI

struct WorkspaceRowView: View {
    let workspace: Workspace
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill((Color(hex: workspace.colorHex) ?? .accentColor).gradient)
                    .frame(width: 28, height: 28)
                Image(systemName: workspace.icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(workspace.name)
                    .font(.callout.weight(.medium))
                Text(RelativeDateFormatter.text(for: workspace.updatedAt))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(
            isSelected
                ? AnyShapeStyle(.blue.opacity(0.16))
                : AnyShapeStyle(.clear),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
    }
}
