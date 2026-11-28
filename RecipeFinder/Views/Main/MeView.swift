import SwiftUI

/// Me tab: a compact header (photo and name, edited in place, and one line of counts that opens Badges), then My
/// Cookbook as the hero, your taste and your story. Badges and chef type are one tap deeper; Settings is behind the gear.
struct MeView: View {
    /// Set by "View all badges": Me opens Badges (the trophy shelf) and clears it.
    var openProfile: Binding<Bool> = .constant(false)
    /// Set by Today's next-badge row alongside `openProfile`; Profile scrolls to the shelf, opens the badge, clears it.
    var trophyShelfRequest: Binding<TrophyShelfRequest?> = .constant(nil)

    @Environment(\.recipeStore) private var recipeStore
    @Environment(\.profile) private var profileManager
    @Environment(\.badges) private var badgeManager
    @Environment(\.cookingStreak) private var cookingStreak
    @Environment(\.scenePhase) private var scenePhase

    @State private var showSettings = false
    @State private var showProfile = false
    /// My Cookbook's pages, rebuilt when recipes change rather than in `body`.
    @State private var cookbookPages: [CookbookPage] = []
    @State private var profileImage: UIImage?
    /// Set only by the photo picker, so loading the saved photo never writes it back.
    @State private var pickedPhoto: UIImage?
    @State private var choosingPhoto = false
    /// "15 meals · 4-week streak · 6 badges", refreshed with the cookbook rather than in `body`.
    @State private var summary = MeStats.summary(meals: 0, streakWeeks: 0, badges: 0)
    /// What the cook makes (spicy, comforting…), refreshed with the cookbook rather than in `body`.
    @State private var taste = TasteFingerprint.empty
    /// First cook, milestones and badges, newest first — refreshed with the cookbook rather than in `body`.
    @State private var story: [StoryMoment] = []

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                VStack(spacing: 0) {
                    ScreenTitleHeader("Me") {
                        // A plain button + navigationDestination: a NavigationLink wrapping CircleButton's own
                        // Button never pushed in UI tests.
                        CircleButton(icon: "gearshape.fill") { showSettings = true }
                            .accessibilityLabel("Settings")
                            .accessibilityIdentifier("me.settings")
                    }

                    ScrollView {
                        VStack(spacing: AppTheme.spacing24) {
                            MeHeroCard(
                                image: profileImage,
                                // No name yet → a person symbol, as on Profile, not "RC" from the "Recipe Chef" stand-in.
                                initials: profileManager.firstName.isEmpty && profileManager.lastName.isEmpty
                                    ? "" : profileManager.initials,
                                name: profileManager.fullName,
                                editableName: ProfileNameFormatter.editableName(
                                    firstName: profileManager.firstName, lastName: profileManager.lastName
                                ),
                                chefType: profileManager.chefType,
                                summary: summary,
                                onRename: { rename(to: $0) },
                                onChangePhoto: { choosingPhoto = true },
                                onOpenBadges: { showProfile = true }
                            )
                            MyCookbookSection(pages: cookbookPages)
                            // No trait cooked yet → no card; the cookbook's empty page carries the first-cook invitation.
                            if !taste.isEmpty {
                                TasteFingerprintCard(fingerprint: taste)
                            }
                            // Empty until the first cook, like the taste card.
                            if !story.isEmpty {
                                CookingStoryCard(moments: story) { badgeID in
                                    trophyShelfRequest.wrappedValue = TrophyShelfRequest(badgeID: badgeID)
                                    showProfile = true
                                }
                            }
                        }
                        .padding(.top, AppTheme.spacing16)
                        .padding(.horizontal, AppTheme.cardHorizontalPadding)
                        .padding(.bottom, AppTheme.spacing100)
                    }
                }
            }
            .appNavigationTitle("")
            // Me draws its own title header; an empty bar above it would only waste space.
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showSettings) { SettingsTabView() }
            .navigationDestination(isPresented: $showProfile) { ProfileView(shelfRequest: trophyShelfRequest) }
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
            .onAppear {
                cookingStreak.reload()
                refreshCookbook()
                profileImage = profileManager.loadProfileImage()
                openProfileIfAsked()
            }
            .onChange(of: openProfile.wrappedValue) { _, _ in openProfileIfAsked() }
            // Coming back from Badges: the chef type (avatar colour) or the badge count may have changed.
            .onChange(of: showProfile) { _, showing in
                guard !showing else { return }
                refreshCookbook()
            }
            .onChange(of: recipeStore.recipes) { _, _ in refreshCookbook() }
            // A cook merged from iCloud moves the streak without touching this device's recipes.
            .onChange(of: cookingStreak.streak) { _, _ in refreshCookbook() }
            // "today" / "yesterday" on the pages move on overnight.
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                // The streak and the pages' "today" move on overnight.
                cookingStreak.reload()
                refreshCookbook()
            }
        }
    }

    private func refreshCookbook() {
        cookbookPages = MyCookbook.pages(from: recipeStore.recipes)
        let badges = badgeManager.getAllBadges(recipeCount: recipeStore.recipes.count)
        summary = MeStats.summary(recipes: recipeStore.recipes, streakWeeks: cookingStreak.streak.currentWeeks,
                                  badges: BadgeShelf.earned(badges).count)
        taste = TasteFingerprint.from(recipes: recipeStore.recipes)
        story = CookingStory.moments(cookDates: cookingStreak.recordedCookDates, badges: badges)
    }

    /// The hero's inline name field: first word → first name, the rest → last name; chef type unchanged.
    private func rename(to text: String) {
        guard let name = ProfileNameFormatter.rename(
            firstName: profileManager.firstName, lastName: profileManager.lastName, to: text
        ) else { return }
        profileManager.updateProfile(firstName: name.first, lastName: name.last, chefType: profileManager.chefType)
        HapticManager.shared.success()
    }

    private func openProfileIfAsked() {
        guard openProfile.wrappedValue else { return }
        openProfile.wrappedValue = false
        showSettings = false
        showProfile = true
    }
}

#Preview {
    MeView()
}
