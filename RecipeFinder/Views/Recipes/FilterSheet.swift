import SwiftUI

struct FilterSheet: View {
    
    let categories: [String]
    let difficulties: [String]
    let availableTags: [String]
    let availableCuisines: [String]
    let availableIngredients: Set<String>
    let availableCollections: [RecipeCollection]
    @Binding var selectedCategories: Set<String>
    @Binding var selectedDifficulties: Set<String>
    @Binding var selectedCookTimes: Set<Int>
    @Binding var selectedDietaryFilters: Set<String>
    @Binding var selectedTags: Set<String>
    @Binding var selectedCuisines: Set<String>
    @Binding var sortOrder: SortOrder
    @Binding var ingredientSearchText: String
    @Binding var availableIngredientsOnly: Bool
    @Binding var showFavoritesOnly: Bool
    @Binding var selectedCollectionID: UUID?
    /// `FoodPreferences.summary`; nil hides the Fits you row (the cook has no food preferences).
    let fitsYouSummary: String?
    @Binding var fitsYouOnly: Bool
    
    private let columns = [
        GridItem(.adaptive(minimum: 100, maximum: 120), spacing: AppTheme.spacing8, alignment: .center)
    ]
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.spacing32) {
                HStack {
                    Text("Sort")
                        .font(.headline)
                        .adaptiveForegroundColor()
                    Spacer()
                    Picker("Sort", selection: $sortOrder) {
                        ForEach(SortOrder.allCases, id: \.self) { order in
                            Text(order.rawValue).tag(order)
                        }
                    }
                    .pickerStyle(.menu)
                    .adaptiveForegroundColor()
                }

                Divider()
                    .background(AppTheme.subtleStroke)

                VStack(alignment: .leading, spacing: AppTheme.spacing12) {
                    Toggle(isOn: $showFavoritesOnly) {
                        Text("Favourites")
                            .font(.headline)
                            .adaptiveForegroundColor()
                    }
                    .tint(AppTheme.accentColor)
                }

                if let fitsYouSummary {
                    Divider()
                        .background(AppTheme.subtleStroke)

                    Toggle(isOn: $fitsYouOnly) {
                        VStack(alignment: .leading, spacing: AppTheme.spacing4) {
                            Text("Fits you")
                                .font(.headline)
                                .adaptiveForegroundColor()
                            Text("\(fitsYouSummary). Always check labels.")
                                .font(.caption)
                                .adaptiveSecondaryForeground()
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .tint(AppTheme.accentColor)
                    .accessibilityIdentifier("filters.fitsYou")
                }

                Divider()
                    .background(AppTheme.subtleStroke)

                VStack(alignment: .leading, spacing: AppTheme.spacing12) {
                    HStack {
                        Text("Collection")
                            .font(.headline)
                            .adaptiveForegroundColor()
                        Spacer()
                        // Collections moved here from the title row's ⋯ (owner 2026-12-03); pushed, so the cook comes
                        // back to their filters.
                        NavigationLink {
                            ZStack {
                                AppBackground()
                                CollectionsInlineView()
                            }
                            .appNavigationTitle("Collections")
                        } label: {
                            Text("All collections \(Image(systemName: "chevron.right"))")
                                .font(.subheadline.weight(.semibold))
                                .adaptiveForegroundColor()
                                .frame(minHeight: AppTheme.height44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("filters.collections")
                    }

                    if !availableCollections.isEmpty {
                        LazyVGrid(columns: columns, spacing: AppTheme.spacing8) {
                            ForEach(availableCollections) { collection in
                                RecipeFilterButton(
                                    label: collection.name,
                                    isSelected: selectedCollectionID == collection.id
                                ) {
                                    selectedCollectionID = selectedCollectionID == collection.id ? nil : collection.id
                                }
                            }
                        }
                    }
                }

                Divider()
                    .background(AppTheme.subtleStroke)

                VStack(alignment: .leading, spacing: AppTheme.spacing12) {
                    HStack {
                        VStack(alignment: .leading, spacing: AppTheme.spacing4) {
                            Text("What can I make?")
                                .font(.headline)

                            Text("Recipes using ingredients you have")
                                .font(.caption)
                                .adaptiveForegroundColor(opacity: AppTheme.subduedEmphasisOpacity)
                        }

                        Spacer()

                        Toggle("", isOn: $availableIngredientsOnly)
                            .tint(AppTheme.accentColor)
                            .disabled(availableIngredients.isEmpty)
                    }

                    if availableIngredients.isEmpty {
                        Text("Add what you have at home first (Groceries → At home)")
                            .font(.caption)
                            .adaptiveSecondaryForeground()
                    }
                }

                Divider()
                    .background(AppTheme.subtleStroke)

                VStack(alignment: .leading, spacing: AppTheme.spacing12) {
                    Text("Search by ingredient")
                        .font(.headline)
                        .adaptiveForegroundColor()

                    TextField("e.g. chicken, tomato…", text: $ingredientSearchText)
                        .textFieldStyle(.plain)
                        .padding(AppTheme.spacing12)
                        .background(
                            RoundedRectangle(cornerRadius: AppTheme.cornerRadius10)
                                .fill(Color.white.opacity(AppTheme.cardDarkOpacity))
                        )
                        .adaptiveForegroundColor()
                }

                Divider()
                    .background(AppTheme.subtleStroke)

                VStack(alignment: .leading, spacing: AppTheme.spacing12) {
                    Text("Dietary preferences")
                        .font(.headline)
                        .adaptiveForegroundColor()

                    LazyVGrid(columns: columns, spacing: AppTheme.spacing8) {
                        ForEach(RecipeFilterCriteria.dietaryFilterOptions, id: \.self) { diet in
                            RecipeFilterButton(
                                label: diet,
                                isSelected: selectedDietaryFilters.contains(diet)
                            ) {
                                toggleSelection(diet, in: $selectedDietaryFilters)
                            }
                        }
                    }
                }

                Divider()
                    .background(AppTheme.subtleStroke)

                if !availableTags.isEmpty {
                    VStack(alignment: .leading, spacing: AppTheme.spacing12) {
                        Text("Tags")
                            .font(.headline)
                            .adaptiveForegroundColor()

                        LazyVGrid(columns: columns, spacing: AppTheme.spacing8) {
                            ForEach(availableTags, id: \.self) { tag in
                                RecipeFilterButton(
                                    label: tag,
                                    isSelected: RecipeFilterCriteria.containsName(tag, in: selectedTags)
                                ) {
                                    selectedTags = RecipeFilterCriteria.togglingName(tag, in: selectedTags)
                                }
                            }
                        }
                    }

                    Divider()
                        .background(AppTheme.subtleStroke)
                }

                if !availableCuisines.isEmpty {
                    VStack(alignment: .leading, spacing: AppTheme.spacing12) {
                        Text("Cuisine")
                            .font(.headline)
                            .adaptiveForegroundColor()

                        LazyVGrid(columns: columns, spacing: AppTheme.spacing8) {
                            ForEach(availableCuisines, id: \.self) { cuisine in
                                RecipeFilterButton(
                                    label: cuisine,
                                    isSelected: RecipeFilterCriteria.containsName(cuisine, in: selectedCuisines)
                                ) {
                                    selectedCuisines = RecipeFilterCriteria.togglingName(cuisine, in: selectedCuisines)
                                }
                            }
                        }
                    }

                    Divider()
                        .background(AppTheme.subtleStroke)
                }

                VStack(alignment: .leading, spacing: AppTheme.spacing12) {
                    Text("Course / Category")
                        .font(.headline)
                        .adaptiveForegroundColor()

                    LazyVGrid(columns: columns, spacing: AppTheme.spacing8) {
                        ForEach(categories, id: \.self) { category in
                            RecipeFilterButton(
                                label: category,
                                isSelected: selectedCategories.contains(category)
                            ) {
                                toggleSelection(category, in: $selectedCategories)
                            }
                        }
                    }
                }

                Divider()
                    .background(AppTheme.subtleStroke)

                VStack(alignment: .leading, spacing: AppTheme.spacing12) {
                    Text("Difficulty")
                        .font(.headline)
                        .adaptiveForegroundColor()

                    LazyVGrid(columns: columns, spacing: AppTheme.spacing8) {
                        ForEach(difficulties, id: \.self) { difficulty in
                            RecipeFilterButton(
                                label: difficulty,
                                isSelected: selectedDifficulties.contains(difficulty)
                            ) {
                                toggleSelection(difficulty, in: $selectedDifficulties)
                            }
                        }
                    }
                }

                Divider()
                    .background(AppTheme.subtleStroke)

                VStack(alignment: .leading, spacing: AppTheme.spacing12) {
                    Text("Total time")
                        .font(.headline)
                        .adaptiveForegroundColor()

                    LazyVGrid(columns: columns, spacing: AppTheme.spacing8) {
                        ForEach(RecipeFilterCriteria.timeOptions, id: \.self) { time in
                            RecipeFilterButton(
                                label: RecipeFilterCriteria.timeLabel(time),
                                isSelected: selectedCookTimes.contains(time)
                            ) {
                                toggleSelection(time, in: $selectedCookTimes)
                            }
                        }
                    }
                }
            }
            .padding(AppTheme.spacing24)
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("Clear all") {
                    selectedCategories.removeAll()
                    selectedDifficulties.removeAll()
                    selectedCookTimes.removeAll()
                    selectedDietaryFilters.removeAll()
                    selectedTags.removeAll()
                    selectedCuisines.removeAll()
                    ingredientSearchText = ""
                    availableIngredientsOnly = false
                    showFavoritesOnly = false
                    sortOrder = .nameAZ
                    selectedCollectionID = nil
                }
                .adaptiveForegroundColor()
            }
        }
        .sheetCloseButton()
        .sheetScaffold("Filters")
    }
    
    private func toggleSelection<T: Hashable>(_ item: T, in set: Binding<Set<T>>) {
        if set.wrappedValue.contains(item) {
            set.wrappedValue.remove(item)
        } else {
            set.wrappedValue.insert(item)
        }
    }
}
