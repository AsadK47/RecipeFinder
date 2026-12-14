import SwiftUI

/// Edit screen for food preferences: two short questions, each saying how it helps. Choices apply as they're
/// tapped (like the other settings screens), so there's nothing to save or lose.
struct FoodPreferencesView: View {
    @Environment(\.foodPreferences) private var foodPreferences
    @State private var newDislike = ""

    private let columns = [
        GridItem(.adaptive(minimum: 120, maximum: 200), spacing: AppTheme.spacing8, alignment: .center)
    ]

    private var preferences: FoodPreferences { foodPreferences.preferences }

    var body: some View {
        SettingsScreen("Food preferences") {
            question(
                "How do you eat?",
                why: "Discover and Plan my week suggest recipes that look like a fit for how you eat. "
                    + RecipeFilterCriteria.dietaryFootnote
            ) {
                LazyVGrid(columns: columns, spacing: AppTheme.spacing8) {
                    ForEach(FoodPreferences.Diet.allCases) { diet in
                        RecipeFilterButton(label: diet.title, isSelected: preferences.diets.contains(diet)) {
                            update { $0.diets.formSymmetricDifference([diet]) }
                        }
                        .accessibilityIdentifier("foodPreferences.diet.\(diet.rawValue)")
                        .accessibilityAddTraits(preferences.diets.contains(diet) ? .isSelected : [])
                    }
                }
            }

            question(
                "Anything to avoid?",
                why: "Recipes that list these are left out of suggestions. Always check labels."
            ) {
                VStack(alignment: .leading, spacing: AppTheme.spacing16) {
                    LazyVGrid(columns: columns, spacing: AppTheme.spacing8) {
                        ForEach(FoodPreferences.Allergen.allCases) { allergen in
                            RecipeFilterButton(label: allergen.title, isSelected: preferences.avoid.contains(allergen)) {
                                update { $0.avoid.formSymmetricDifference([allergen]) }
                            }
                            .accessibilityIdentifier("foodPreferences.avoid.\(allergen.rawValue)")
                            .accessibilityAddTraits(preferences.avoid.contains(allergen) ? .isSelected : [])
                        }
                    }
                    dislikesEditor
                }
            }

            Label("Stays on your device and tailors your suggestions", systemImage: "lock.fill")
                .font(.footnote)
                .adaptiveSecondaryForeground()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, AppTheme.spacing4)
        }
    }

    private func question<Content: View>(
        _ title: String, why: String, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(spacing: AppTheme.spacing8) {
            SettingsSectionHeader(title: title)
            SettingsCard {
                VStack(alignment: .leading, spacing: AppTheme.spacing12) {
                    Text(why)
                        .font(.subheadline)
                        .adaptiveSecondaryForeground()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    content()
                }
                .padding(AppTheme.spacing16)
            }
        }
    }

    private var dislikesEditor: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing8) {
            // Taste, not safety: a heading keeps these apart from the allergens above, on screen and in VoiceOver.
            Text("Foods you'd rather skip")
                .font(.subheadline)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            // A plain Grid, not LazyVGrid: under this heading the lazy grid's first row (Mushrooms, Coriander) was
            // drawn but missing from the accessibility tree — VoiceOver and UI tests couldn't reach it
            // (UI run 49291697822). Two columns, as the adaptive grid gave on a phone.
            Grid(horizontalSpacing: AppTheme.spacing8, verticalSpacing: AppTheme.spacing8) {
                ForEach(Array(stride(from: 0, to: CommonDislike.allCases.count, by: 2)), id: \.self) { start in
                    GridRow {
                        ForEach(Array(CommonDislike.allCases[start..<min(start + 2, CommonDislike.allCases.count)])) {
                            dislikeChip($0)
                        }
                    }
                }
            }
            HStack(spacing: AppTheme.spacing8) {
                TextField("Something else you'd skip", text: $newDislike)
                    .textFieldStyle(.plain)
                    .appInputField()
                    .submitLabel(.done)
                    .onSubmit(addDislike)
                    .accessibilityIdentifier("foodPreferences.dislikeField")
                PrimaryButton("Add", size: .regular, variant: .secondary, action: addDislike)
                    .disabled(newDislike.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            if !preferences.otherDislikes.isEmpty {
                FlowLayout(spacing: AppTheme.spacing8) {
                    ForEach(preferences.otherDislikes, id: \.self) { dislike in
                        Button {
                            update { $0.dislikes.removeAll { $0.caseInsensitiveCompare(dislike) == .orderedSame } }
                        } label: {
                            HStack(spacing: AppTheme.spacing6) {
                                Text(dislike)
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                Image(systemName: "xmark")
                                    .font(.caption.weight(.bold))
                            }
                            .foregroundStyle(AppTheme.adaptiveEmphasis())
                            .chipStyle(AppTheme.adaptiveFilterChip)
                            .frame(minHeight: AppTheme.height44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(dislike), skipped")
                        .accessibilityHint("Removes it")
                    }
                }
            }
        }
    }

    private func dislikeChip(_ common: CommonDislike) -> some View {
        let isSelected = preferences.dislikes(common)
        return RecipeFilterButton(label: common.title, isSelected: isSelected) {
            update { $0.toggleDislike(common) }
        }
        .accessibilityIdentifier("foodPreferences.dislike.\(common.rawValue)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func addDislike() {
        var changed = preferences
        if changed.addDislike(newDislike) {
            foodPreferences.save(changed)
        }
        newDislike = ""
    }

    private func update(_ change: (inout FoodPreferences) -> Void) {
        HapticManager.shared.selection()
        var changed = preferences
        change(&changed)
        foodPreferences.save(changed)
    }
}

#Preview {
    NavigationStack {
        FoodPreferencesView()
    }
}
