import SwiftUI

/// Edit screen for food preferences: two short questions, each saying how it helps. Choices apply as they're
/// tapped (like the other settings screens), so there's nothing to save or lose.
struct FoodPreferencesView: View {
    @Environment(\.foodPreferences) private var foodPreferences
    @State private var newDislike = ""

    /// Built up front, not a `LazyVGrid`: the lazy grid kept its first rows out of VoiceOver (`ColumnsLayout`).
    private let chipGrid = ColumnsLayout(minimum: 120, maximum: 200, spacing: AppTheme.spacing8)

    private var preferences: FoodPreferences { foodPreferences.preferences }

    var body: some View {
        SettingsScreen("Food preferences") {
            question(
                "How do you eat?",
                why: FoodPreferencesCopy.dietWhy
            ) {
                chipGrid {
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
                why: FoodPreferencesCopy.avoidWhy
            ) {
                VStack(alignment: .leading, spacing: AppTheme.spacing16) {
                    chipGrid {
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

            Label(FoodPreferencesCopy.footer, systemImage: "lock.fill")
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
            chipGrid {
                ForEach(CommonDislike.allCases) { common in
                    let isSelected = preferences.dislikes(common)
                    RecipeFilterButton(label: common.title, isSelected: isSelected) {
                        update { $0.toggleDislike(common) }
                    }
                    .accessibilityIdentifier("foodPreferences.dislike.\(common.rawValue)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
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

/// The words on Food preferences and Discover's "Tailor your suggestions" card, kept in step with Privacy 4.2:
/// preferences choose suggestions, leave recipes out of Recipes while Fits you is on, and mark each recipe.
enum FoodPreferencesCopy {
    static let dietWhy = "Discover, Plan my week and the Fits you filter in Recipes look for recipes that fit how "
        + "you eat. " + RecipeFilterCriteria.dietaryFootnote
    static let avoidWhy = "Recipes that list these are left out of suggestions and the Fits you filter, and flagged "
        + "on the recipe. Always check labels."
    static let footer = "Stays on your device and tailors what you see"
    static let cardBody = "Choose how you eat and what to skip, and Discover, Plan and Recipes follow. "
        + "Stays on your device."
}
