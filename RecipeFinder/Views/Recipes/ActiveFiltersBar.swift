import SwiftUI

// Clear All, then removable chips summarising active filters.
struct ActiveFiltersBar: View {
    @Binding var showFavoritesOnly: Bool
    @Binding var fitsYouOnly: Bool
    /// `RecipeFilterCriteria.fitsYouApplies`: on, and the cook has food preferences.
    let showsFitsYou: Bool
    @Binding var availableIngredientsOnly: Bool
    @Binding var ingredientSearchText: String
    @Binding var selectedCategories: Set<String>
    @Binding var selectedDifficulties: Set<String>
    @Binding var selectedCookTimes: Set<Int>
    @Binding var selectedDietaryFilters: Set<String>
    @Binding var selectedTags: Set<String>
    @Binding var selectedCuisines: Set<String>
    @Binding var selectedCollectionID: UUID?
    let availableCollections: [RecipeCollection]
    let onClearAll: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppTheme.spacing8) {
                // First, so it's on screen however many chips follow: with filters on, it's the empty state's only
                // way out (no second "Clear All Filters" there). Neutral fill — it isn't a status (Screen rule 7).
                Button(action: onClearAll, label: {
                    Text("Clear all")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .adaptiveForegroundColor()
                        .chipStyle(AppTheme.subtleFill)
                        .frame(minHeight: AppTheme.height44)
                        .contentShape(Rectangle())
                })

                if showFavoritesOnly {
                    FilterChip(label: "Favourites", icon: "heart.fill") {
                        HapticManager.shared.light()
                        showFavoritesOnly = false
                    }
                }
                
                if showsFitsYou {
                    FilterChip(label: "Fits you", icon: "leaf.circle.fill") {
                        HapticManager.shared.light()
                        fitsYouOnly = false
                    }
                    .accessibilityIdentifier("recipes.fitsYou.chip")
                }

                if availableIngredientsOnly {
                    FilterChip(label: "Can Make Now", icon: "checkmark.circle.fill") {
                        HapticManager.shared.light()
                        availableIngredientsOnly = false
                    }
                }
                
                if !ingredientSearchText.isEmpty {
                    FilterChip(label: "Has: \(ingredientSearchText)", icon: "leaf.fill") {
                        HapticManager.shared.light()
                        ingredientSearchText = ""
                    }
                }
                
                ForEach(RecipeLibraryFacets.ordered(selectedCategories), id: \.self) { category in
                    FilterChip(label: category, icon: "fork.knife") {
                        HapticManager.shared.light()
                        selectedCategories.remove(category)
                    }
                }
                
                ForEach(RecipeLibraryFacets.orderedDifficulties(selectedDifficulties), id: \.self) { difficulty in
                    FilterChip(label: difficulty, icon: "chart.bar.fill") {
                        HapticManager.shared.light()
                        selectedDifficulties.remove(difficulty)
                    }
                }
                
                ForEach(selectedCookTimes.sorted(), id: \.self) { time in
                    FilterChip(label: RecipeFilterCriteria.timeLabel(time), icon: "clock.fill") {
                        HapticManager.shared.light()
                        selectedCookTimes.remove(time)
                    }
                }
                
                ForEach(RecipeLibraryFacets.ordered(selectedDietaryFilters, by: RecipeFilterCriteria.dietaryFilterOptions), id: \.self) { diet in
                    FilterChip(label: diet, icon: "leaf.circle.fill") {
                        HapticManager.shared.light()
                        selectedDietaryFilters.remove(diet)
                    }
                }
                
                ForEach(RecipeLibraryFacets.ordered(selectedTags), id: \.self) { tag in
                    FilterChip(label: tag, icon: "tag.fill") {
                        HapticManager.shared.light()
                        selectedTags.remove(tag)
                    }
                }

                ForEach(RecipeLibraryFacets.ordered(selectedCuisines), id: \.self) { cuisine in
                    FilterChip(label: cuisine, icon: "globe") {
                        HapticManager.shared.light()
                        selectedCuisines.remove(cuisine)
                    }
                }

                if let id = selectedCollectionID,
                   let collection = availableCollections.first(where: { $0.id == id }) {
                    FilterChip(label: collection.name, icon: "folder.fill") {
                        HapticManager.shared.light()
                        selectedCollectionID = nil
                    }
                }
            }
            .padding(.horizontal, AppTheme.spacing20)
        }
        // A 26 pt pill in a 44 pt target leaves 9 pt of slack above it: 8 come out of the header's 12 pt bottom padding, so
        // the gap looks the same and the target stays clear of the search field. At the accessibility sizes the pill nearly
        // fills the target or outgrows it, so there's little slack to take back.
        .padding(.top, dynamicTypeSize.isAccessibilitySize ? 0 : -AppTheme.spacing8)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}
