import SwiftUI

private let resetLogger = AppLogger.logger(category: "Reset")

/// Settings › iCloud & data › Reset: back to a fresh install, on a screen of its own so it never sits beside Backup.
struct ResetSettingsView: View {
    @Environment(\.recipeStore) private var recipeStore
    @State private var showingResetAlert = false
    @State private var dataCleared = false

    var body: some View {
        SettingsScreen("Reset") {
            VStack(spacing: AppTheme.spacing8) {
                SettingsCard {
                    VStack(alignment: .leading, spacing: AppTheme.spacing16) {
                        HStack(spacing: AppTheme.spacing12) {
                            SettingsIconTile(systemName: "arrow.counterclockwise")

                            VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                                Text("Reset the app")
                                    .font(.body)
                                    .adaptiveForegroundColor()

                                Text("Use this option if something goes wrong")
                                    .font(.caption)
                                    .adaptiveSecondaryForeground()
                            }
                        }

                        Text("This will reset the app to its initial state, clearing all your data and restoring default settings with sample recipes. Use this if you encounter issues or want a fresh start.")
                            .font(.subheadline)
                            .adaptiveSecondaryForeground()
                            .fixedSize(horizontal: false, vertical: true)

                        // Destructive is never the primary (Screen rule 1): the alert carries the red Reset.
                        PrimaryButton("Reset to default", systemImage: "arrow.counterclockwise", fillWidth: true,
                                      variant: .secondary) {
                            showingResetAlert = true
                        }
                    }
                    .padding(AppTheme.spacing20)
                }
            }

            if dataCleared {
                HStack(spacing: AppTheme.spacing8) {
                    Image(systemName: "checkmark.circle.fill")
                    Text("Data cleared successfully")
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(AppTheme.onAccent)
                .chipStyle(AppTheme.accentColor)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.appSpring, value: dataCleared)
        .alert("Reset to default", isPresented: $showingResetAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Reset", role: .destructive) {
                resetToDefault()
            }
        } message: {
            Text(resetWarning)
        }
    }

    /// With iCloud sync in play the store is shared, so Reset erases the library on every device too.
    private var resetWarning: String {
        let status = SyncStatus(
            wanted: SyncPreference.isWanted(in: .shared),
            launchedOn: SyncPreference.isOn(in: .shared),
            isSyncing: PersistenceController.shared.isSyncing,
            hasICloudAccount: nil
        )
        let base = "This will reset the app to factory defaults, clearing all your data and restoring sample recipes."
        return status.resetErasesEveryDevice(everSynced: SyncPreference.hasEverSynced(in: .shared))
            ? base + " With iCloud sync, this also clears your data on every device signed in to your iCloud. This action cannot be undone!"
            : base + " Use this if you encounter any issues. This action cannot be undone!"
    }

    private func resetToDefault() {
        let recipesErased = PersistenceController.shared.deleteAllRecipes()
        LocalStore.shared.clearAll(keeping: SyncPreference.keptThroughReset)
        // Photo rows went with the recipes above; the files they mirrored (and kept web copies) go too — but only if
        // the recipes really went, or the cook would keep recipes whose photos are gone.
        if recipesErased {
            do {
                try RecipeImageStore().deleteAllPhotos()
            } catch {
                resetLogger.error("❌ Reset couldn't delete recipe photos: \(error.localizedDescription)")
            }
        }

        // Kingfisher's own copies of drawn pictures (website pictures among them) live outside the photo folder.
        Task { await RecipeImageStore.clearPictureCache() }
        URLSessionHTMLFetcher.clearSharedSessionData()

        // Settings live under global @AppStorage keys — restore defaults (Privacy §4.3). Observers react: the root
        // lets the screen sleep again, and the daily groceries reminder is cancelled with its switch.
        ThemeStore.shared.theme = .teal
        LocalStore.shared.clearPreferences()
        NotificationManager.shared.syncGroceriesReminder(isOn: false, time: "10:00")

        // Seed flags were cleared above, so this re-seeds the starters + bundled collection a fresh install gets and
        // refreshes the visible list (previously the list kept showing the deleted recipes).
        recipeStore.load()

        // Refresh in-memory managers so the UI reflects the reset immediately.
        ShoppingListManager.shared.removeAllShoppingData()
        KitchenInventoryManager.shared.removeAllKitchenData()
        MealPlanningManager.shared.removeAllMealPlans()
        CollectionManager.shared.removeAllCollections()
        BadgeManager.shared.removeAllBadges()
        CookingStreakManager.shared.removeAllCookDates()
        ProfileManager.shared.removeProfile()
        FoodPreferencesManager.shared.removeAll()
        ProfileManager.shared.updateStats()

        dataCleared = true
        HapticManager.shared.success()

        DispatchQueue.main.asyncAfter(deadline: .now() + AppTheme.animationDelayFeedback) {
            dataCleared = false
        }
    }
}

#Preview {
    NavigationStack {
        ResetSettingsView()
    }
}
