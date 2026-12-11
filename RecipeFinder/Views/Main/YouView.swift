import SwiftUI

/// Settings › Profile (owner 2026-12-10: the profile lives under Settings, not behind an avatar; redesign mock-up
/// 2FPMfiXgDWo9DbvTkiDbLo): a centred header (photo, name, "Cooking since"), one stats row, My Cookbook as a photo
/// row, the four latest badges as medals, Your taste, Milestones, then the Food preferences row — on opaque grouped
/// surfaces, British dates. Bar's Edit opens photo + name together.
struct YouView: View {
    /// "View all badges": Profile opens already on Badges (the trophy shelf). Set at creation, not pushed on appear —
    /// a push made while this screen is still sliding in can be dropped.
    init(startsOnBadges: Bool = false) {
        _showBadges = State(initialValue: startsOnBadges)
    }

    @Environment(\.recipeStore) private var recipeStore
    @Environment(\.profile) private var profileManager
    @Environment(\.badges) private var badgeManager
    @Environment(\.cookingStreak) private var cookingStreak
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.foodPreferences) private var foodPreferences

    @State private var showBadges = false
    @State private var showFoodPreferences = false
    @State private var showCookbook = false
    @State private var showMilestones = false
    /// From a medal: Badges scrolls to the shelf and opens that badge; Badges clears it once handled.
    @State private var trophyShelfRequest: TrophyShelfRequest?
    /// My Cookbook's pages, rebuilt when recipes change rather than in `body`.
    @State private var cookbookPages: [CookbookPage] = []
    @State private var profileImage: UIImage?
    /// The Edit sheet's starting point; nil when it's closed.
    @State private var editDraft: ProfileDraft?
    /// Dinners cooked · weeks in a row · recipes saved, refreshed with the cookbook rather than in `body`.
    @State private var stats: [ProfileStat] = []
    @State private var cookingSince: String?
    @State private var earnedBadges = 0
    /// The four newest earned badges, shown as medals.
    @State private var medals: [Badge] = []
    /// What the cook makes (spicy, comforting…), refreshed with the cookbook rather than in `body`.
    @State private var taste = TasteFingerprint.empty
    /// First cook, meal and streak milestones, newest first — refreshed with the cookbook rather than in `body`.
    @State private var milestones: [StoryMoment] = []

    var body: some View {
        ZStack {
            AppTheme.groupedBackground.ignoresSafeArea()
            content
        }
        // Grouped screen, grouped bar: grey that appears as content scrolls under it (not the gradient's clear bar).
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AppTheme.groupedBackground, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit", action: edit)
                    .tint(AppTheme.accentColor)
                    .accessibilityIdentifier("profile.edit")
            }
        }
        .sheet(item: $editDraft) { draft in
            ProfileEditSheet(draft: draft) { name, photo in save(name: name, photo: photo) }
        }
        .navigationDestination(isPresented: $showBadges) { ProfileView(shelfRequest: $trophyShelfRequest) }
        .navigationDestination(isPresented: $showFoodPreferences) { FoodPreferencesView() }
        .navigationDestination(isPresented: $showCookbook) { MyCookbookView(pages: cookbookPages) }
        .navigationDestination(isPresented: $showMilestones) { MilestonesView(moments: milestones) }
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
        }
        // Coming back from Badges: the chef type (avatar colour) or the badge count may have changed.
        .onChange(of: showBadges) { _, showing in
            guard !showing else { return }
            refreshCookbook()
        }
        .onChange(of: recipeStore.recipes) { _, _ in refreshCookbook() }
        // A cook merged from iCloud moves the streak without touching this device's recipes.
        .onChange(of: cookingStreak.streak) { _, _ in refreshCookbook() }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            // The streak and the pages' "today" move on overnight.
            cookingStreak.reload()
            refreshCookbook()
        }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: AppTheme.spacing24) {
                ProfileHeader(
                    image: profileImage,
                    initials: hasName ? profileManager.initials : "",
                    name: hasName ? profileManager.fullName : nil,
                    chefType: profileManager.chefType,
                    cookingSince: cookingSince,
                    onEdit: edit
                )
                // Zeros hidden (Screen rule 6): a new cook sees no row until there's something to count.
                if !stats.isEmpty {
                    ProfileStatsRow(stats: stats)
                }

                MyCookbookSection(pages: cookbookPages) { showCookbook = true }
                ProfileMedalsSection(medals: medals, earnedCount: earnedBadges) { badgeID in
                    openBadges(at: badgeID)
                }
                // No trait cooked yet → no card; the cookbook's empty page carries the first-cook invitation.
                if !taste.isEmpty {
                    TasteFingerprintCard(fingerprint: taste)
                }
                // Empty until the first cook, like the taste card.
                if !milestones.isEmpty {
                    MilestonesSection(moments: milestones) { showMilestones = true }
                }
                // Food preferences: optional, so last; its choices as the value ("Vegetarian · no nuts").
                YouLinkRow(icon: "leaf.fill", title: "Food preferences", value: foodPreferences.preferences.summary,
                           identifier: "you.foodPreferences") {
                    showFoodPreferences = true
                }
            }
            .padding(.top, AppTheme.spacing8)
            .padding(.horizontal, AppTheme.cardHorizontalPadding)
            .padding(.bottom, AppTheme.spacing40)
        }
    }

    private func refreshCookbook() {
        cookbookPages = MyCookbook.pages(from: recipeStore.recipes)
        let badges = badgeManager.getAllBadges(recipeCount: recipeStore.recipes.count)
        stats = ProfileStats.stats(recipes: recipeStore.recipes, streakWeeks: cookingStreak.streak.currentWeeks)
        cookingSince = ProfileStats.cookingSince(cookDates: cookingStreak.recordedCookDates)
        earnedBadges = BadgeShelf.earned(badges).count
        medals = BadgeShelf.profileMedals(badges)
        taste = TasteFingerprint.from(recipes: recipeStore.recipes)
        milestones = CookingStory.moments(cookDates: cookingStreak.recordedCookDates)
    }

    /// Badges (the trophy shelf), opening one badge's card when `badgeID` is set.
    private func openBadges(at badgeID: String?) {
        trophyShelfRequest = badgeID.map { TrophyShelfRequest(badgeID: $0) }
        showBadges = true
    }

    private var hasName: Bool { !(profileManager.firstName.isEmpty && profileManager.lastName.isEmpty) }

    private func edit() {
        editDraft = ProfileDraft(
            name: ProfileNameFormatter.editableName(firstName: profileManager.firstName,
                                                    lastName: profileManager.lastName),
            image: profileImage, initials: hasName ? profileManager.initials : "", chefType: profileManager.chefType
        )
    }

    /// Edit's Save: a new photo if one was picked; the name split first word → first name, the rest → last name
    /// (an unchanged name writes nothing; a cleared one removes it); chef type unchanged.
    private func save(name text: String, photo: UIImage?) {
        if let photo {
            profileManager.saveProfileImage(photo)
            profileImage = photo
        }
        if let name = ProfileNameFormatter.rename(
            firstName: profileManager.firstName, lastName: profileManager.lastName, to: text
        ) {
            profileManager.updateProfile(firstName: name.first, lastName: name.last, chefType: profileManager.chefType)
        }
        HapticManager.shared.success()
    }
}

/// Profile's badges (mock-up 2FPMfiXgDWo9DbvTkiDbLo): the four latest as medals in one card, "See all N" to the shelf.
/// Badges are shown here once — the separate Badges row is gone. Tap a medal → its card on the shelf.
private struct ProfileMedalsSection: View {
    let medals: [Badge]
    let earnedCount: Int
    /// nil = the shelf itself (See all).
    let onOpen: (String?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing8) {
            ProfileSectionHeader(title: "Badges", action: BadgeShelf.seeAllText(earnedCount: earnedCount),
                                 actionIdentifier: "me.profile",
                                 actionLabel: earnedCount > 0 ? "See all badges, \(earnedCount) earned" : "See all badges") {
                onOpen(nil)
            }
            if !medals.isEmpty {
                // 4 × 76 pt overflows a 320 pt screen (Display Zoom on a mini/SE): fall back to narrower medals.
                ViewThatFits(in: .horizontal) {
                    medalRow(discSize: 54, width: 76)
                    medalRow(discSize: 44, width: 60)
                }
                .padding(.vertical, AppTheme.spacing12)
                .padding(.horizontal, AppTheme.spacing8)
                .groupedCard()
            }
        }
    }

    private func medalRow(discSize: CGFloat, width: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(medals) { badge in
                Button {
                    HapticManager.shared.light()
                    onOpen(badge.id)
                } label: {
                    BadgeCard(badge: badge, discSize: discSize, width: width)
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(badge.title)
                .accessibilityValue("Earned")
                .accessibilityHint("Opens the badge")
                .accessibilityIdentifier("profile.medal.\(badge.id)")
            }
            // Fewer than four: medals keep their place on the left instead of spreading out.
            ForEach(0..<max(0, 4 - medals.count), id: \.self) { _ in
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
        }
    }
}

/// One of Profile's quiet rows (Food preferences): one card style, a chevron, the value small.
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
                .groupedCard()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

#Preview {
    NavigationStack { YouView() }
}
