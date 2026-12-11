import SwiftUI

/// Top of Settings › Profile (owner 2026-12-10 redesign, mock-up 2FPMfiXgDWo9DbvTkiDbLo): a centred 92 pt photo, the
/// name — or "Add your name", never a stand-in — and "Cooking since <Month YYYY>". Photo and name are edited together
/// in one sheet from the bar's Edit (like Contacts), so the header itself has no pencil or camera badge.
struct ProfileHeader: View {
    let image: UIImage?
    /// Empty when there's no name yet: the avatar shows a person symbol.
    let initials: String
    /// nil when there's no name: the header invites one instead.
    let name: String?
    let chefType: ChefType
    let cookingSince: String?
    let onEdit: () -> Void

    @ScaledMetric(relativeTo: .largeTitle) private var avatarSize: CGFloat = 92

    var body: some View {
        VStack(spacing: AppTheme.spacing8) {
            ChefAvatar(image: image, initials: initials, chefType: chefType, size: avatarSize)
                .padding(3)
                .overlay(Circle().stroke(AppTheme.accentColor, lineWidth: 2))
                .padding(.bottom, AppTheme.spacing4)
            if let name {
                Text(name)
                    .font(.title2.weight(.bold))
                    .adaptiveForegroundColor()
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("me.name")
            } else {
                // The empty header's one job: a name. Opens the same sheet as Edit.
                Button {
                    HapticManager.shared.light()
                    onEdit()
                } label: {
                    Text("Add your name")
                        .font(.title3.weight(.semibold))
                        .frame(minHeight: AppTheme.height44)
                        .contentShape(Rectangle())
                }
                .tint(AppTheme.accentColor)
                .accessibilityIdentifier("me.addName")
            }
            if let cookingSince {
                Text(cookingSince)
                    .font(.subheadline)
                    .adaptiveSecondaryForeground()
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("me.cookingSince")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, AppTheme.spacing8)
    }
}

/// Profile's stats row: one card, up to three equal columns — the number big, the label small (Screen rule 8).
/// Zero stats never reach here (Screen rule 6); VoiceOver reads the row as one phrase.
struct ProfileStatsRow: View {
    let stats: [ProfileStat]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(stats.enumerated()), id: \.element.id) { index, stat in
                if index > 0 {
                    Rectangle()
                        .fill(AppTheme.subtleStroke)
                        .frame(width: 1)
                        .padding(.vertical, AppTheme.spacing4)
                }
                VStack(spacing: AppTheme.spacing2) {
                    Text("\(stat.value)")
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                        .adaptiveForegroundColor()
                    Text(stat.label)
                        .font(.caption)
                        .adaptiveSecondaryForeground()
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, AppTheme.spacing4)
            }
        }
        .padding(.vertical, AppTheme.spacing12)
        .groupedCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ProfileStats.spoken(stats))
        .accessibilityIdentifier("profile.stats")
    }
}

/// What the Edit sheet starts from; a fresh id each time so `.sheet(item:)` never shows an earlier draft.
struct ProfileDraft: Identifiable {
    let id = UUID()
    let name: String
    let image: UIImage?
    let initials: String
    let chefType: ChefType
}

/// Edit profile: photo and name together, Cancel / Save (Screen rule 9). Nothing is written until Save.
struct ProfileEditSheet: View {
    let draft: ProfileDraft
    let onSave: (_ name: String, _ newPhoto: UIImage?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var pickedPhoto: UIImage?
    @State private var choosingPhoto = false
    @ScaledMetric(relativeTo: .largeTitle) private var avatarSize: CGFloat = 92

    var body: some View {
        ScrollView {
            VStack(spacing: AppTheme.spacing16) {
                ChefAvatar(image: pickedPhoto ?? draft.image, initials: draft.initials, chefType: draft.chefType,
                           size: avatarSize)
                Button((pickedPhoto ?? draft.image) == nil ? "Add a photo" : "Change photo") {
                    HapticManager.shared.light()
                    choosingPhoto = true
                }
                .font(.body.weight(.semibold))
                .tint(AppTheme.accentColor)
                .frame(minHeight: AppTheme.height44)
                .accessibilityIdentifier("me.photo")

                TextField("Your name", text: $name)
                    .font(.body)
                    .textFieldStyle(.plain)
                    .appInputField()
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(save)
                    .accessibilityIdentifier("me.name.field")
            }
            .padding(.horizontal, AppTheme.cardHorizontalPadding)
            .padding(.vertical, AppTheme.spacing16)
        }
        .onAppear { name = draft.name }
        // No data travels into the picker, so isPresented (not item) can't render stale.
        .sheet(isPresented: $choosingPhoto) {
            ImagePicker(image: $pickedPhoto)
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save)
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("me.name.done")
            }
        }
        .sheetCancelButton()
        .sheetScaffold("Edit profile")
        // A typed name or picked photo isn't thrown away by a stray swipe: Cancel or Save says which.
        .interactiveDismissDisabled(name != draft.name || pickedPhoto != nil)
        .presentationDetents([.large])
    }

    private func save() {
        onSave(name, pickedPhoto)
        dismiss()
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
                    // The Profile header's large photo gets large initials; the Settings row's small one stays title3.
                    .font(size > 60 ? .largeTitle.weight(.bold) : .title3.weight(.bold))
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
    VStack(spacing: 22) {
        ProfileHeader(image: nil, initials: "AK", name: "Asad Khan", chefType: .grillMaster,
                      cookingSince: "Cooking since October 2026", onEdit: {})
        ProfileStatsRow(stats: ProfileStats.stats(dinners: 10, streakWeeks: 4, saved: 38))
    }
    .padding()
    .background(AppTheme.groupedBackground)
}

#Preview("New cook") {
    ProfileHeader(image: nil, initials: "", name: nil, chefType: .homeCook, cookingSince: nil, onEdit: {})
        .padding()
        .background(AppTheme.groupedBackground)
}
