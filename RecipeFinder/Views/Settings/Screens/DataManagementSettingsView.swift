import SwiftUI

private let resetLogger = AppLogger.logger(category: "Reset")

/// Factory reset and destructive-action confirmation preferences.
struct DataManagementSettingsView: View {
    @Environment(\.recipeStore) private var recipeStore
    @State private var showingResetAlert = false
    @State private var dataCleared = false
    @AppStorage("skipRecipeDeleteConfirmation") private var skipDeleteConfirmation: Bool = false

    @State private var isExporting = false
    @State private var isImporting = false
    @State private var exportDocument: BackupDocument?
    @State private var backupMessage: String?
    @State private var backupMessageIsError = false
    @State private var isPreparingBackup = false

    // On-device import availability, read on appear.
    @State private var importStatus: OnDeviceRecipeImportStatus = .unknown

    var body: some View {
        SettingsScreen("Data management") {
            ICloudSyncSection()

            backupSection

            OtherAppImportSection()

            onDeviceImportSection

            VStack(spacing: AppTheme.spacing8) {
                SettingsSectionHeader(title: "Reset")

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

            VStack(spacing: AppTheme.spacing8) {
                SettingsSectionHeader(title: "Delete confirmations")

                SettingsCard {
                    SettingsToggleRow(
                        icon: "trash.fill",
                        title: "Ask before deleting recipes",
                        subtitle: skipDeleteConfirmation ? "Recipes delete straight away" : "You'll be asked to confirm first",
                        isOn: Binding(
                            get: { !skipDeleteConfirmation },
                            set: { skipDeleteConfirmation = !$0 }
                        )
                    )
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
        // An alert, not an inline label: the label rendered below the fold and auto-hid, so users saw no feedback.
        .errorAlert(backupMessageIsError ? "Backup problem" : "Done", message: $backupMessage)
        .onAppear { importStatus = OnDeviceRecipeImport.currentStatus() }
        .fileExporter(
            isPresented: $isExporting,
            document: exportDocument,
            contentType: BackupDocument.backupType,
            defaultFilename: BackupCodec.defaultFilename()
        ) { result in
            if case .failure = result {
                showBackupMessage("Couldn't save the backup.", isError: true)
            } else {
                showBackupMessage("Backup saved.", isError: false)
            }
        }
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [BackupDocument.backupType, .json]
        ) { result in
            switch result {
            case let .success(url):
                importBackup(from: url)
            case .failure:
                showBackupMessage("Couldn't open that file.", isError: true)
            }
        }
        .alert("Reset to default", isPresented: $showingResetAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Reset", role: .destructive) {
                resetToDefault()
            }
        } message: {
            Text(resetWarning)
        }
    }

    private var onDeviceImportSection: some View {
        VStack(spacing: AppTheme.spacing8) {
            SettingsSectionHeader(title: "On-device import")

            SettingsCard {
                HStack(alignment: .top, spacing: AppTheme.spacing12) {
                    SettingsIconTile(systemName: "sparkles")

                    VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                        Text("AI recipe import")
                            .font(.body)
                            .adaptiveForegroundColor()

                        Text(importStatus.title)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(importStatus.isAvailable ? AppTheme.accentColor : .secondary)

                        Text(importStatus.detail)
                            .font(.caption)
                            .adaptiveSecondaryForeground()
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 0)
                }
                .padding(AppTheme.spacing20)
            }
        }
    }

    private var backupSection: some View {
        VStack(spacing: AppTheme.spacing8) {
            SettingsSectionHeader(title: "Backup & restore")

            SettingsCard {
                VStack(alignment: .leading, spacing: AppTheme.spacing16) {
                    HStack(spacing: AppTheme.spacing12) {
                        SettingsIconTile(systemName: "externaldrive.fill")

                        VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                            Text("Back up your library")
                                .font(.body)
                                .adaptiveForegroundColor()

                            Text("Save your library to a file (photos not included), or restore from one")
                                .font(.caption)
                                .adaptiveSecondaryForeground()
                        }
                    }

                    Text("Exports your recipes, notes, groceries, kitchen, meal plans, badges, cooking streak and tips to a single file. Photos aren't included. Importing merges a backup into your current library without overwriting anything.")
                        .font(.subheadline)
                        .adaptiveSecondaryForeground()
                        .fixedSize(horizontal: false, vertical: true)

                    // The screen's one filled button (Screen rule 1); restoring is the lesser, rarer action.
                    PrimaryButton("Export backup", systemImage: "square.and.arrow.up", fillWidth: true,
                                  isLoading: isPreparingBackup, action: exportBackup)
                        .accessibilityLabel(isPreparingBackup ? "Preparing backup" : "Export backup")

                    PrimaryButton("Import backup", systemImage: "square.and.arrow.down", fillWidth: true,
                                  variant: .secondary) {
                        isImporting = true
                    }
                }
                .padding(AppTheme.spacing20)
            }
        }
    }

    private func exportBackup() {
        isPreparingBackup = true
        Task {
            // Yield so the spinner renders before the (multi-second) export work runs.
            await Task.yield()
            defer { isPreparingBackup = false }
            do {
                exportDocument = BackupDocument(data: try BackupService().exportData())
                isExporting = true
            } catch {
                showBackupMessage("Couldn't create the backup.", isError: true)
            }
        }
    }

    private func importBackup(from url: URL) {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }

        do {
            let data = try Data(contentsOf: url)
            try BackupService().importData(data)

            // Re-fetch so the merged recipes appear in the library immediately.
            recipeStore.load()

            showBackupMessage("Backup restored. New recipes and items were added to your library.", isError: false)
            HapticManager.shared.success()
        } catch let error as BackupError {
            showBackupMessage(error.errorDescription ?? "That backup couldn't be restored.", isError: true)
            HapticManager.shared.error()
        } catch {
            showBackupMessage("Couldn't read that backup.", isError: true)
            HapticManager.shared.error()
        }
    }

    private func showBackupMessage(_ message: String, isError: Bool) {
        backupMessageIsError = isError
        backupMessage = message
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
        DataManagementSettingsView()
    }
}
