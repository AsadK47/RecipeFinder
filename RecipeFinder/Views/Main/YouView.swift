import SwiftUI

/// You — the sheet behind the avatar top right on every tab (replaces the Me tab; vision reset 2026-11-29): your photo
/// and name (edited in place), My Cookbook, your taste and story, then badges as one small row and Settings.
struct YouView: View {
    /// "View all badges": You opens already on Badges (the trophy shelf). Set at creation, not pushed on appear — a
    /// push made while the sheet is still sliding in can be dropped.
    init(startsOnBadges: Bool = false) {
        _showBadges = State(initialValue: startsOnBadges)
    }

    @Environment(\.recipeStore) private var recipeStore
    @Environment(\.profile) private var profileManager
    @Environment(\.badges) private var badgeManager
    @Environment(\.cookingStreak) private var cookingStreak
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.foodPreferences) private var foodPreferences

    @State private var showSettings = false
    @State private var showBadges = false
    @State private var showFoodPreferences = false
    /// From a story moment: Badges scrolls to the shelf and opens that badge; Badges clears it once handled.
    @State private var trophyShelfRequest: TrophyShelfRequest?
    /// My Cookbook's pages, rebuilt when recipes change rather than in `body`.
    @State private var cookbookPages: [CookbookPage] = []
    @State private var profileImage: UIImage?
    /// Set only by the photo picker, so loading the saved photo never writes it back.
    @State private var pickedPhoto: UIImage?
    @State private var choosingPhoto = false
    /// "15 meals · 4-week streak", refreshed with the cookbook rather than in `body`.
    @State private var summary = MeStats.summary(meals: 0, streakWeeks: 0)
    @State private var earnedBadges = 0
    /// What the cook makes (spicy, comforting…), refreshed with the cookbook rather than in `body`.
    @State private var taste = TasteFingerprint.empty
    /// First cook, milestones and badges, newest first — refreshed with the cookbook rather than in `body`.
    @State private var story: [StoryMoment] = []

    var body: some View {
        ScrollView {
            VStack(spacing: AppTheme.spacing24) {
                MeHeroCard(
                    image: profileImage,
                    // No name yet → a person symbol, not "RC" from the "Recipe Chef" stand-in.
                    initials: profileManager.firstName.isEmpty && profileManager.lastName.isEmpty
                        ? "" : profileManager.initials,
                    name: profileManager.fullName,
                    editableName: ProfileNameFormatter.editableName(
                        firstName: profileManager.firstName, lastName: profileManager.lastName
                    ),
                    chefType: profileManager.chefType,
                    summary: summary,
                    onRename: { rename(to: $0) },
                    onChangePhoto: { choosingPhoto = true }
                )

                // Food preferences: optional, under the header; its summary ("Vegetarian · no nuts") once chosen.
                YouLinkRow(icon: "leaf.fill", title: "Food preferences", value: foodPreferences.preferences.summary,
                           identifier: "you.foodPreferences") {
                    showFoodPreferences = true
                }

                MyCookbookSection(pages: cookbookPages)
                // No trait cooked yet → no card; the cookbook's empty page carries the first-cook invitation.
                if !taste.isEmpty {
                    TasteFingerprintCard(fingerprint: taste)
                }
                // Empty until the first cook, like the taste card.
                if !story.isEmpty {
                    CookingStoryCard(moments: story) { badgeID in
                        trophyShelfRequest = TrophyShelfRequest(badgeID: badgeID)
                        showBadges = true
                    }
                }

                VStack(spacing: AppTheme.spacing12) {
                    YouLinkRow(icon: "rosette", title: "Badges",
                               value: earnedBadges > 0 ? "\(earnedBadges) earned" : nil, identifier: "me.profile") {
                        showBadges = true
                    }
                    YouLinkRow(icon: "gearshape.fill", title: "Settings", value: nil, identifier: "me.settings") {
                        showSettings = true
                    }
                }
            }
            .padding(.top, AppTheme.spacing8)
            .padding(.horizontal, AppTheme.cardHorizontalPadding)
            .padding(.bottom, AppTheme.spacing40)
        }
        .navigationDestination(isPresented: $showSettings) { SettingsTabView() }
        .navigationDestination(isPresented: $showBadges) { ProfileView(shelfRequest: $trophyShelfRequest) }
        .navigationDestination(isPresented: $showFoodPreferences) { FoodPreferencesView() }
        // A cookbook page opens its recipe, to cook it again.
        .navigationDestination(for: UUID.self) { id in
            if let recipe = recipeStore.recipes.first(where: { $0.id == id }) {
                RecipeDetailView(recipe: recipe)
            }
        }
        // A taste row opens the cooked recipes behind that trait.
        .navigationDestination(for: TasteTrait.self) { trait in
            TasteTraitRecipesView(trait: trait, recipes: taste.recipes(behind: trait, in: recipeStore.recipes))
        }
        // No data travels into the picker, so isPresented (not item) can't render stale.
        .sheet(isPresented: $choosingPhoto) {
            ImagePicker(image: $pickedPhoto)
        }
        .onChange(of: pickedPhoto) { _, photo in
            guard let photo else { return }
            profileManager.saveProfileImage(photo)
            profileImage = photo
            pickedPhoto = nil
        }
        .onAppear {
            cookingStreak.reload()
            refreshCookbook()
            profileImage = profileManager.loadProfileImage()
        }
        // Coming back from Badges: the chef type (avatar colour) or the badge count may have changed.
        .onChange(of: showBadges) { _, showing in
            guard !showing else { return }
            refreshCookbook()
        }
        .onChange(of: recipeStore.recipes) { _, _ in refreshCookbook() }
        // A cook merged from iCloud moves the streak without touching this device's recipes.
        .onChange(of: cookingStreak.streak) { _, _ in refreshCookbook() }
        .onChange(of: cookingStreak.recordedCookDates) { _, _ in refreshCookbook() }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            // The streak and the pages' "today" move on overnight.
            cookingStreak.reload()
            refreshCookbook()
        }
        // Settings one tap from opening You; its row near the bottom stays (PRODUCT.md keeps it there).
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    HapticManager.shared.light()
                    showSettings = true
                } label: {
                    Label("Settings", systemImage: "gearshape")
                        .labelStyle(.iconOnly)
                }
                .accessibilityIdentifier("you.settings.bar")
            }
        }
        .sheetCloseButton()
        .sheetScaffold("You")
    }

    private func refreshCookbook() {
        cookbookPages = MyCookbook.pages(from: recipeStore.recipes)
        let badges = badgeManager.getAllBadges(recipeCount: recipeStore.recipes.count)
        summary = MeStats.summary(recipes: recipeStore.recipes, streakWeeks: cookingStreak.streak.currentWeeks)
        earnedBadges = BadgeShelf.earned(badges).count
        taste = TasteFingerprint.from(recipes: recipeStore.recipes)
        story = CookingStory.moments(cookDates: cookingStreak.recordedCookDates, badges: badges)
    }

    /// The header's inline name field: first word → first name, the rest → last name; chef type unchanged.
    private func rename(to text: String) {
        guard let name = ProfileNameFormatter.rename(
            firstName: profileManager.firstName, lastName: profileManager.lastName, to: text
        ) else { return }
        profileManager.updateProfile(firstName: name.first, lastName: name.last, chefType: profileManager.chefType)
        HapticManager.shared.success()
    }
}

/// One of You's quiet rows near the bottom (Badges, Settings): one card style, a chevron, the value small.
private struct YouLinkRow: View {
    let icon: String
    let title: String
    let value: String?
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button {
            HapticManager.shared.light()
            action()
        } label: {
            SettingsRow(icon: icon, title: title, value: value)
                .frame(minHeight: AppTheme.height44)
                .padding(.horizontal, AppTheme.spacing16)
                .padding(.vertical, AppTheme.spacing8)
                .appCard()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

#Preview {
    YouView()
}
