import SwiftUI

struct CircleButton: View {
    let icon: String
    let action: () -> Void
    /// 44 pt at the default size (a standard tap target), growing with the glyph's Dynamic Type so large text stays inside.
    @ScaledMetric(relativeTo: .title2) private var side = AppTheme.height44

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(AppTheme.adaptiveEmphasis())
                // A square, so a short glyph (•••) still gets a full circle rather than a squat one.
                .frame(width: side, height: side)
                .appCard(in: Circle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityAddTraits(.isButton)
    }
}

#Preview {
    ZStack {
        Color.blue
        HStack {
            CircleButton(icon: "plus.circle.fill") {}
            CircleButton(icon: "ellipsis.circle.fill") {}
        }
    }
}
