import SwiftUI

/// Opens the You sheet (photo, name, cooking history, badges, Settings). Set by ContentView on each tab root, so
/// `ScreenTitleHeader` shows the avatar there. The value flows down to that tab's pushed screens and sheets too, so
/// keep `ScreenTitleHeader` to tab roots (sheets from the app root, like Add a Recipe, get no avatar).
struct YouSheetAction {
    let open: @MainActor () -> Void
    /// Bumped when the You sheet closes, so the avatar reloads a photo or name changed inside it.
    let profileVersion: Int
}

private struct YouSheetActionKey: EnvironmentKey {
    // Computed, not stored: the action holds a closure, so it isn't Sendable.
    static var defaultValue: YouSheetAction? { nil }
}

extension EnvironmentValues {
    var openYou: YouSheetAction? {
        get { self[YouSheetActionKey.self] }
        set { self[YouSheetActionKey.self] = newValue }
    }
}

/// Top-right on every tab: your photo, or initials / a person symbol before there is one (as on You's header).
struct YouAvatarButton: View {
    let action: YouSheetAction

    @Environment(\.profile) private var profileManager
    @State private var image: UIImage?

    var body: some View {
        Button {
            HapticManager.shared.light()
            action.open()
        } label: {
            ChefAvatar(
                image: image,
                initials: profileManager.firstName.isEmpty && profileManager.lastName.isEmpty
                    ? "" : profileManager.initials,
                chefType: profileManager.chefType,
                size: AppTheme.height44
            )
            .frame(width: AppTheme.height44, height: AppTheme.height44)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("You")
        .accessibilityHint("Your cooking, badges and settings")
        .accessibilityIdentifier("you.open")
        .task(id: action.profileVersion) { image = profileManager.loadProfileImage() }
    }
}
