import SwiftUI

/// Today's title: the greeting, with the streak chip once there is a streak (design pass, owner 2026-11-28 — no
/// separate "Today" title; Screen rule 6, no "Start a streak" at zero). The chip opens the Cooking sheet — its one way
/// in now that "Your cooking" and the Recipes header chip have gone.
struct TodayGreetingHeader: View {
    let greeting: String
    let streak: CookingStreak
    let onShowStreak: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: AppTheme.spacing12) {
            Text(greeting)
                .font(.largeTitle.weight(.bold))
                .adaptiveForegroundColor()
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("today.greeting")
            Spacer(minLength: 0)
            if streak.currentWeeks > 0 {
                Button(action: onShowStreak) {
                    StreakChip(streak: streak)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows what your cooking streak means and your badge progress")
            }
        }
    }
}

/// New users' first card: bring in a recipe so Today has something of theirs to suggest.
struct TodayFirstRecipeCard: View {
    let onAddRecipe: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing12) {
            Text("Bring in your first recipe")
                .font(.headline)
                .adaptiveForegroundColor()
            Text("Add one from a link, a photo, pasted text or your own notes, and Today starts suggesting what to cook.")
                .font(.subheadline)
                .adaptiveSecondaryForeground()
                .fixedSize(horizontal: false, vertical: true)
            PrimaryButton("Add a recipe", systemImage: "plus.circle.fill") {
                HapticManager.shared.light()
                onAddRecipe()
            }
            .accessibilityIdentifier("today.addFirstRecipe")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppTheme.spacing20)
        .appCard()
    }
}

/// A card that switches to another tab (e.g. "Plan tonight" when nothing is lined up).
struct TodayShortcutCard: View {
    let tab: AppTab
    let title: String
    let subtitle: String
    let color: Color
    let onOpen: (AppTab) -> Void

    var body: some View {
        Button {
            HapticManager.shared.light()
            onOpen(tab)
        } label: {
            HStack(spacing: AppTheme.spacing16) {
                IconBadge(systemName: tab.icon, tint: color, diameter: 44, iconSize: AppTheme.fontSize18, style: .tinted)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                    Text(title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .padding(AppTheme.spacing20)
            .appCard()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("today.open.\(tab.rawValue)")
    }
}

/// One quiet line under tonight's pick: "↻ Something else · Browse →" (design pass, owner 2026-11-28). Something else
/// steps to the next pick; Browse opens Recipes on Discover to keep looking (option D — Today stays one pick, the
/// endless feed lives on Recipes). Plain text, so "Cook this" stays the one filled button (Screen rule 1).
struct TodayQuietActions: View {
    /// Nil when there's nothing else to step to (a planned meal, or a single pick).
    let onShuffle: (() -> Void)?
    let onBrowse: () -> Void

    var body: some View {
        // Side by side when they fit; stacked at large text sizes.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AppTheme.spacing8) { content(separated: true) }
            VStack(spacing: 0) { content(separated: false) }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func content(separated: Bool) -> some View {
        if let onShuffle {
            Button(action: onShuffle) {
                quiet(Text("\(Image(systemName: "arrow.clockwise")) Something else"))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Something else")
            .accessibilityHint("Shows another idea")
            .accessibilityIdentifier("today.hero.shuffle")
            if separated {
                Text("·")
                    .font(.subheadline.weight(.semibold))
                    .adaptiveSecondaryForeground()
                    .accessibilityHidden(true)
            }
        }
        Button(action: onBrowse) {
            quiet(Text("Browse \(Image(systemName: "arrow.right"))"))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Browse")
        .accessibilityHint("Opens Discover in Recipes")
        .accessibilityIdentifier("today.keepBrowsing")
    }

    private func quiet(_ text: Text) -> some View {
        text
            .font(.subheadline.weight(.semibold))
            .adaptiveForegroundColor()
            .padding(.horizontal, AppTheme.spacing8)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
    }
}
