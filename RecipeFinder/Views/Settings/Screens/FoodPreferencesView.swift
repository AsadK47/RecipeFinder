import SwiftUI

/// Edit screen for food preferences: three short questions, each saying how it helps. Choices apply as they're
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
                why: "Discover suggests recipes that fit your diet."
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
                why: "Recipes that list these are left out of Discover. Always check labels."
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

            question(
                "How many do you cook for?",
                why: "Kept with your preferences, ready for recipes sized to your table."
            ) {
                Picker("How many do you cook for?", selection: householdSize) {
                    Text("Not set").tag(Int?.none)
                    ForEach(Array(FoodPreferences.householdSizes), id: \.self) { size in
                        Text(size == 1 ? "1 person" : "\(size) people").tag(Int?.some(size))
                    }
                }
                .pickerStyle(.menu)
                .tint(AppTheme.accentColor)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("foodPreferences.household")
            }

            Label("Stays on your iPhone and tailors your suggestions", systemImage: "lock.fill")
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
            HStack(spacing: AppTheme.spacing8) {
                TextField("Foods you'd rather skip", text: $newDislike)
                    .textFieldStyle(.plain)
                    .appInputField()
                    .submitLabel(.done)
                    .onSubmit(addDislike)
                    .accessibilityIdentifier("foodPreferences.dislikeField")
                PrimaryButton("Add", size: .regular, variant: .secondary, action: addDislike)
                    .disabled(newDislike.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            if !preferences.cleanDislikes.isEmpty {
                FlowLayout(spacing: AppTheme.spacing8) {
                    ForEach(preferences.cleanDislikes, id: \.self) { dislike in
                        FilterChip(label: dislike, icon: "hand.thumbsdown") {
                            update { $0.dislikes.removeAll { $0.caseInsensitiveCompare(dislike) == .orderedSame } }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(dislike), skipped")
                        .accessibilityAction(named: "Remove") {
                            update { $0.dislikes.removeAll { $0.caseInsensitiveCompare(dislike) == .orderedSame } }
                        }
                    }
                }
            }
        }
    }

    private var householdSize: Binding<Int?> {
        Binding(
            get: { preferences.householdSize },
            set: { size in update { $0.householdSize = size } }
        )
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
