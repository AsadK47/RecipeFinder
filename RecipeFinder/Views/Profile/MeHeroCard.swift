import SwiftUI

/// Top of Me, kept compact so My Cookbook is the hero: your photo (tap to change), your name (tap to edit in place) and
/// one line — "15 meals · 4-week streak · 6 badges ›" — that opens Badges. Three sibling controls, never one inside
/// another: nested buttons in one label are unreliable and VoiceOver can't reach them (DECISIONS: Me with character 1b).
/// Name and photo are edited here and nowhere else.
struct MeHeroCard: View {
    let image: UIImage?
    /// Empty when there's no name yet: the avatar shows a person symbol, not "RC" from the "Recipe Chef" stand-in.
    let initials: String
    let name: String
    /// What the name field starts with — empty when there's no name, so the stand-in isn't typed over.
    let editableName: String
    let chefType: ChefType
    let summary: MeSummary
    let onRename: (String) -> Void
    let onChangePhoto: () -> Void
    let onOpenBadges: () -> Void

    @ScaledMetric(relativeTo: .title) private var avatarSize: CGFloat = 56
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var editing = false
    @State private var draft = ""
    @FocusState private var fieldFocused: Bool

    var body: some View {
        // At accessibility sizes the name goes under the photo so it isn't squeezed into a sliver.
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: AppTheme.spacing12) {
                photoButton
                details
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: AppTheme.spacing12) {
                photoButton
                details
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            nameRow
            summaryButton
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Photo

    private var photoButton: some View {
        Button {
            HapticManager.shared.light()
            onChangePhoto()
        } label: {
            ChefAvatar(image: image, initials: initials, chefType: chefType, size: avatarSize)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AppTheme.onAccent)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(AppTheme.accentColor))
                        .accessibilityHidden(true)
                }
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(image == nil ? "Add a photo" : "Change photo")
        .accessibilityIdentifier("me.photo")
    }

    // MARK: - Name (tap to edit)

    @ViewBuilder private var nameRow: some View {
        if editing {
            HStack(spacing: AppTheme.spacing8) {
                TextField("Your name", text: $draft)
                    .font(.title3.weight(.bold))
                    .textFieldStyle(.plain)
                    .appInputField()
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($fieldFocused)
                    // Focus once the field exists; setting it alongside `editing` would target nothing yet.
                    .onAppear { fieldFocused = true }
                    .onSubmit(commit)
                    .accessibilityIdentifier("me.name.field")
                Button("Done", action: commit)
                    .font(.body.weight(.semibold))
                    .adaptiveForegroundColor()
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("me.name.done")
            }
            // Tapping away commits too, so a half-typed name isn't silently thrown away.
            .onChange(of: fieldFocused) { _, focused in
                if !focused { commit() }
            }
            // Leaving the tab or Me with the field open keeps what was typed.
            .onDisappear(perform: commit)
        } else {
            Button {
                draft = editableName
                editing = true
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: AppTheme.spacing6) {
                    Text(name)
                        .font(.title3.weight(.bold))
                        .adaptiveForegroundColor()
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                    Image(systemName: "pencil")
                        .font(.footnote.weight(.semibold))
                        .adaptiveSecondaryForeground()
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(name)
            .accessibilityHint("Edits your name")
            .accessibilityIdentifier("me.name")
        }
    }

    private func commit() {
        guard editing else { return }
        editing = false
        fieldFocused = false
        onRename(draft)
    }

    // MARK: - Summary → Badges

    private var summaryButton: some View {
        Button {
            HapticManager.shared.light()
            onOpenBadges()
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: AppTheme.spacing4) {
                Text(summary.text)
                    .font(.subheadline.weight(.medium))
                    .monospacedDigit()
                    .adaptiveSecondaryForeground()
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .adaptiveSecondaryForeground()
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        // "Your cooking", not "Badges": the value can be meals and a streak with no badge yet.
        .accessibilityLabel("Your cooking")
        .accessibilityValue(summary.spoken)
        .accessibilityHint("Opens your badges and chef type")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("me.profile")
    }
}

/// The cook's photo, or initials (a person symbol before there's a name) on their chef type's colour.
struct ChefAvatar: View {
    let image: UIImage?
    let initials: String
    let chefType: ChefType
    let size: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else if initials.isEmpty {
                IconBadge(systemName: "person.fill", tint: chefType.heroColor, diameter: size, style: .solid)
            } else {
                Text(initials)
                    .font(.title3.weight(.bold))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .padding(AppTheme.spacing6)
                    // Fixed white: every hero colour is deep enough for white text in both modes.
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(Circle().fill(chefType.heroColor))
            }
        }
        .accessibilityHidden(true)
    }
}

extension ChefType {
    /// The avatar's backdrop (`AppTheme` palette — deep enough for white initials).
    var heroColor: Color {
        switch self {
        case .homeCook:         AppTheme.chefHomeCook
        case .foodie:           AppTheme.chefFoodie
        case .baker:            AppTheme.chefBaker
        case .grillMaster:      AppTheme.chefGrillMaster
        case .healthNut:        AppTheme.chefHealthNut
        case .adventurousEater: AppTheme.chefAdventurousEater
        }
    }
}

#Preview("Seasoned cook") {
    MeHeroCard(image: nil, initials: "AK", name: "Asad Khan", editableName: "Asad Khan", chefType: .grillMaster,
               summary: MeStats.summary(meals: 42, streakWeeks: 6, badges: 9),
               onRename: { _ in }, onChangePhoto: {}, onOpenBadges: {})
        .padding()
        .background(AppBackground())
}

#Preview("New cook") {
    MeHeroCard(image: nil, initials: "", name: "Recipe Chef", editableName: "", chefType: .homeCook,
               summary: MeStats.summary(meals: 0, streakWeeks: 0, badges: 1),
               onRename: { _ in }, onChangePhoto: {}, onOpenBadges: {})
        .padding()
        .background(AppBackground())
}
