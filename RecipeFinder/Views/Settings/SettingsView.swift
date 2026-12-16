import SwiftUI

/// The Settings tab (owner 2026-12-10), a plain grouped list like iOS Settings: Profile first (photo, name — opens what
/// the You sheet held), then the settings groups. Each sub-screen lives in Views/Settings/Screens/.
struct SettingsTabView: View {
    /// "View all badges" sets it: the tab opens Profile on Badges (the trophy shelf), then clears it.
    @Binding var badgesRequest: Bool

    @Environment(\.profile) private var profileManager
    @Environment(\.recipeStore) private var recipeStore
    /// The Recipes without pictures row's count, read when this screen shows: the row leaving while its screen is
    /// pushed (the cook added the last one) would pop the cook back here mid-action.
    @State private var picturelessCount = 0
    /// Type-erased: Profile pushes recipes (UUID) and taste traits onto the same stack.
    @State private var path = NavigationPath()
    @State private var profileImage: UIImage?
    @AppStorage("appearanceMode") private var appearanceMode: AppearanceMode = .system
    @AppStorage("measurementSystem") private var measurementSystem: MeasurementSystem = .metric
    @AppStorage("webSearchEngine") private var webSearchEngine = WebRecipeSearchEngine.default.rawValue
    @AppStorage("keepScreenAwake") private var keepScreenAwake = false
    @AppStorage("skipRecipeDeleteConfirmation") private var skipDeleteConfirmation = false
    /// The iCloud switch as `SyncPreference.setWanted` stores it (LocalStore's prefix); nil until first touched, when
    /// `SyncPreference.isWanted` falls back to this launch's setting. Read here so the row updates on Back.
    @AppStorage(LocalStore.keyPrefix + SyncPreference.wantedKey) private var iCloudSyncWanted: Bool?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var debugResetMessage: String?
    // The legal documents open as sheets from the About group, one tap from the root.
    @State private var showPrivacyPolicy = false
    @State private var showTermsOfService = false
    
    /// Real version string from the bundle — can never drift from the build settings
    private var versionLabel: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "Version \(version) (Build \(build))"
    }
    
    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                AppBackground()

                VStack(spacing: 0) {
                    ScreenTitleHeader("Settings")
                    ScrollView {
                        list
                            .onAppear { picturelessCount = recipeStore.picturelessRecipes.count }
                            // Grows live (the library loads late); shrinks only on the next visit, see above.
                            .onChange(of: recipeStore.picturelessRecipes.count) { _, count in
                                if count > 0 { picturelessCount = count }
                            }
                            .padding(.horizontal, AppTheme.spacing20)
                            .padding(.top, AppTheme.spacing8)
                            .padding(.bottom, AppTheme.spacing40)
                    }
                }
            }
            // Back from a settings screen reads "Settings"; the tab draws its own title header, so the bar stays hidden.
            .appNavigationTitle("Settings")
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: ProfileRoute.self) { route in
                YouView(startsOnBadges: route.startsOnBadges)
            }
        }
        // Back from Profile: the photo or name may have changed there.
        .onAppear { profileImage = profileManager.loadProfileImage() }
        .onChange(of: path.count) { _, count in
            if count == 0 { profileImage = profileManager.loadProfileImage() }
        }
        .sheet(isPresented: $showPrivacyPolicy) { PrivacyPolicyView() }
        .sheet(isPresented: $showTermsOfService) { TermsOfServiceView() }
        .onChange(of: badgesRequest, initial: true) { _, requested in
            guard requested else { return }
            badgesRequest = false
            path = NavigationPath([ProfileRoute(startsOnBadges: true)])
        }
    }

    private var hasName: Bool { !(profileManager.firstName.isEmpty && profileManager.lastName.isEmpty) }

    /// Profile, first: the photo (or initials / a person symbol), the name, and what's inside.
    private var profileRow: some View {
        SettingsCard {
            NavigationLink(value: ProfileRoute(startsOnBadges: false)) {
                HStack(spacing: AppTheme.spacing12) {
                    ChefAvatar(image: profileImage, initials: hasName ? profileManager.initials : "",
                               chefType: profileManager.chefType, size: AppTheme.height44)
                    VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                        Text(hasName ? profileManager.fullName : "Profile")
                            .font(.body.weight(.semibold))
                            .adaptiveForegroundColor()
                        Text("Food preferences · Badges")
                            .font(.caption)
                            .adaptiveSecondaryForeground()
                    }
                    Spacer(minLength: AppTheme.spacing8)
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .adaptiveSecondaryForeground()
                }
                .contentShape(Rectangle())
                .padding(AppTheme.spacing20)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(hasName ? "Profile, \(profileManager.fullName)" : "Profile")
            .accessibilityHint("Food preferences, cooking history and badges")
            .accessibilityIdentifier("settings.profile")
        }
    }

    private var list: some View {
        VStack(spacing: AppTheme.spacing20) {
            profileRow

            VStack(spacing: AppTheme.spacing8) {
                SettingsSectionHeader(title: "General")
                SettingsCard { generalRows }
            }

            VStack(spacing: AppTheme.spacing8) {
                SettingsSectionHeader(title: "iCloud & data")
                SettingsCard { dataRows }
            }

            VStack(spacing: AppTheme.spacing8) {
                SettingsSectionHeader(title: "Support")
                SettingsCard { supportRows }
            }

            SettingsSection(title: "About", items: [
                .init(
                    row: SettingsRow(icon: "book.circle.fill", title: "About RecipeFinder"),
                    destination: AboutView()
                ),
                .init(
                    row: SettingsRow(icon: "hand.raised.fill", title: "Privacy Policy"),
                    action: {
                        showPrivacyPolicy = true
                        HapticManager.shared.light()
                    }
                ),
                .init(
                    row: SettingsRow(icon: "doc.text.fill", title: "Terms of Service"),
                    action: {
                        showTermsOfService = true
                        HapticManager.shared.light()
                    }
                )
            ])

#if DEBUG
            SettingsSection(title: "Developer (debug)", items: [
                .init(
                    row: SettingsRow(icon: "arrow.counterclockwise.circle.fill", title: "Reset onboarding", accessory: .none),
                    action: { resetOnboarding() }
                )
            ])

            if let debugResetMessage {
                Text(debugResetMessage)
                    .font(.caption)
                    .adaptiveForegroundColor(opacity: AppTheme.mediumEmphasisOpacity)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, AppTheme.spacing6)
            }
#endif
            
            VStack(spacing: AppTheme.spacing4) {
                Text("RecipeFinder")
                    .font(.caption)
                    .adaptiveForegroundColor(opacity: AppTheme.mediumEmphasisOpacity)
                Text(versionLabel)
                    .font(.caption2)
                    .adaptiveForegroundColor(opacity: AppTheme.glassLightOpacity)
            }
            .padding(.top, AppTheme.spacing16)
        }
    }

    /// One card, iOS-Settings style: a setting with one control is a row here, not a screen of its own.
    private var generalRows: some View {
        VStack(spacing: 0) {
            link(SettingsRow(icon: "paintpalette.fill", title: "Appearance & theme", value: ThemeStore.shared.theme.rawValue)) {
                AppearanceAndThemeSettingsView()
            }
            SettingsRowDivider()
            unitsRow
            SettingsRowDivider()
            SettingsToggleRow(
                icon: "light.max",
                title: "Keep screen awake",
                subtitle: "Keeps the screen on while RecipeFinder is open",
                isOn: $keepScreenAwake
            )
            .accessibilityIdentifier("settings.keepScreenAwake")
            SettingsRowDivider()
            link(SettingsRow(icon: "bell.fill", title: "Notifications")) {
                NotificationSettingsView()
            }
            SettingsRowDivider()
            link(SettingsRow(
                icon: "globe", title: "Recipe search",
                value: (WebRecipeSearchEngine(rawValue: webSearchEngine) ?? .default).displayName
            )) {
                RecipeSearchSettingsView()
            }
        }
    }

    /// Each data job is its own row (they were one long screen); the one-switch job is a switch right here.
    private var dataRows: some View {
        VStack(spacing: 0) {
            link(SettingsRow(icon: "icloud.fill", title: "iCloud sync", value: iCloudSyncLabel)) {
                ICloudSyncSettingsView()
            }
            SettingsRowDivider()
            link(SettingsRow(icon: "externaldrive.fill", title: "Backup & restore")) {
                BackupSettingsView()
            }
            SettingsRowDivider()
            link(SettingsRow(icon: "tray.and.arrow.down.fill", title: "Import from another app")) {
                SettingsScreen("Import from another app") { OtherAppImportSection(isPrimary: true) }
            }
            // Built-ins waiting for their picture stay out of browsing; here they're one tap away (owner 2026-12-13).
            if picturelessCount > 0 {
                SettingsRowDivider()
                link(SettingsRow(icon: "photo.on.rectangle.angled", title: "Recipes without pictures",
                                 value: "\(picturelessCount)")) {
                    PicturelessRecipesView()
                }
                .accessibilityIdentifier("settings.picturelessRecipes")
            }
            SettingsRowDivider()
            // Deleted recipes wait here 30 days (Data safety 4/4); the count shows only when some wait.
            link(SettingsRow(icon: "clock.arrow.circlepath", title: "Recently deleted",
                             value: recipeStore.recentlyDeleted.isEmpty ? nil : "\(recipeStore.recentlyDeleted.count)")) {
                RecentlyDeletedView()
            }
            .accessibilityIdentifier("settings.recentlyDeleted")
            SettingsRowDivider()
            SettingsToggleRow(
                icon: "trash.fill",
                title: "Ask before deleting recipes",
                subtitle: skipDeleteConfirmation ? "Recipes go straight to Recently deleted" : "You'll be asked to confirm first",
                isOn: Binding(
                    get: { !skipDeleteConfirmation },
                    set: { skipDeleteConfirmation = !$0 }
                )
            )
            .accessibilityIdentifier("settings.askBeforeDeleting")
            SettingsRowDivider()
            link(SettingsRow(icon: "arrow.counterclockwise", title: "Reset")) {
                ResetSettingsView()
            }
        }
    }

    /// What sync is doing, not just the switch: "On" only once it runs (the switch takes effect next open). The
    /// account check is async, so the row can't say "Sign in"; the screen behind it does.
    private var iCloudSyncLabel: String {
        let launchedOn = SyncPreference.isOn(in: .shared)
        return SyncStatus(wanted: iCloudSyncWanted ?? launchedOn, launchedOn: launchedOn,
                          isSyncing: PersistenceController.shared.isSyncing, hasICloudAccount: nil).shortTitle
    }

    /// Stacks the menu under the label at accessibility text sizes, where "Units" and "Imperial" won't share a line.
    private var unitsRow: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppTheme.spacing8))
            : AnyLayout(HStackLayout(spacing: AppTheme.spacing12))
        return layout {
            HStack(spacing: AppTheme.spacing12) {
                SettingsIconTile(systemName: "ruler.fill")
                VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                    Text("Units")
                        .font(.body)
                        .adaptiveForegroundColor()
                    Text(unitsExample)
                        .font(.caption)
                        .adaptiveSecondaryForeground()
                }
            }
            // The picker below reads "Units, Metric" itself: one VoiceOver stop for the row.
            .accessibilityHidden(true)
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: AppTheme.spacing8) }
            Picker("Units", selection: $measurementSystem) {
                ForEach(MeasurementSystem.allCases, id: \.self) { system in
                    Text(system.rawValue).tag(system)
                }
            }
            .pickerStyle(.menu)
            .tint(AppTheme.accentColor)
            .labelsHidden()
            .accessibilityLabel("Units")
            .accessibilityHint(unitsExample)
            .accessibilityIdentifier("settings.units")
        }
        .padding(AppTheme.spacing20)
    }

    private var unitsExample: String {
        measurementSystem == .metric ? "kg, g, ml, l" : "lb, oz, cups, fl oz"
    }

    private var supportRows: some View {
        VStack(spacing: 0) {
            link(SettingsRow(icon: "questionmark.circle.fill", title: "Help & support")) {
                HelpView()
            }
            // Until the App Store listing is live, share the marketing site (swap to the apps.apple.com link at launch).
            if let shareURL = URL(string: "https://recipefinder.uk") {
                SettingsRowDivider()
                ShareLink(
                    item: shareURL,
                    subject: Text("RecipeFinder"),
                    message: Text("Check out RecipeFinder — a private, offline-first recipe app.")
                ) {
                    SettingsRow(icon: "square.and.arrow.up", title: "Share with a friend", accessory: .externalLink)
                        .padding(AppTheme.spacing20)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
    }

    private func link<Destination: View>(_ row: SettingsRow, @ViewBuilder to destination: () -> Destination) -> some View {
        NavigationLink(destination: destination()) {
            row.padding(AppTheme.spacing20)
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func resetOnboarding() {
        LocalStore.shared.set(false, forKey: "hasCompletedOnboarding")
        debugResetMessage = "Onboarding reset. Relaunch the app to run onboarding again."
        HapticManager.shared.success()
    }
}

/// Opens Profile; `startsOnBadges` is "View all badges".
struct ProfileRoute: Hashable {
    let startsOnBadges: Bool
    /// Each request is a new screen: a second "View all badges" after Back to Profile would otherwise equal the path
    /// already shown and leave Profile up, not Badges.
    let id = UUID()
}

#Preview {
    SettingsTabView(badgesRequest: .constant(false))
}
