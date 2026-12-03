import SwiftUI

struct CircleButton: View {
    let icon: String
    let action: () -> Void


    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(AppTheme.adaptiveEmphasis())
                // A fixed square, so a short glyph (•••) still gets a full circle the size of the You avatar.
                .frame(width: AppTheme.height44, height: AppTheme.height44)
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
