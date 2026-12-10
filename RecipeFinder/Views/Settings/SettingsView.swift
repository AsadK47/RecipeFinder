import SwiftUI

/// The Settings tab (owner 2026-12-10), a plain grouped list like iOS Settings: Profile first (photo, name — opens what
/// the You sheet held), then the settings groups. Each sub-screen lives in Views/Settings/Screens/.
struct SettingsTabView: View {
    /// "View all badges" sets it: the tab opens Profile on Badges (the trophy shelf), then clears it.
    @Binding var badgesRequest: Bool

    @Environment(\.profile) private var profileManager
    /// Type-erased: Profile pushes recipes (UUID) and taste traits onto the same stack.
    @State private var path = NavigationPath()
    @State private var profileImage: UIImage?
    @AppStorage("appearanceMode") private var appearanceMode: AppearanceMode = .system
    @AppStorage("measurementSystem") private var measurementSystem: MeasurementSystem = .metric
    @AppStorage("webSearchEngine") private var webSearchEngine = WebRecipeSearchEngine.default.rawValue
    @State private var debugResetMessage: String?
    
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

            SettingsSection(title: "Preferences", items: [
                .init(
                    row: SettingsRow(icon: "paintpalette.fill", title: "Appearance & theme", value: ThemeStore.shared.theme.rawValue),
                    destination: AppearanceAndThemeSettingsView()
                ),
                .init(
                    row: SettingsRow(icon: "bell.fill", title: "Notifications"),
                    destination: NotificationSettingsView()
                ),
                .init(
                    row: SettingsRow(icon: "ruler.fill", title: "Units & measurements", value: measurementSystem.rawValue),
                    destination: UnitsSettingsView()
                ),
                .init(
                    row: SettingsRow(icon: "display", title: "Display"),
                    destination: DisplaySettingsView()
                ),
                .init(
                    row: SettingsRow(
                        icon: "globe", title: "Recipe search",
                        value: (WebRecipeSearchEngine(rawValue: webSearchEngine) ?? .default).displayName
                    ),
                    destination: RecipeSearchSettingsView()
                )
            ])

            SettingsSection(title: "Privacy & data", items: [
                .init(
                    row: SettingsRow(icon: "hand.raised.fill", title: "Privacy"),
                    destination: PrivacySettingsView()
                ),
                .init(
                    row: SettingsRow(icon: "externaldrive.fill", title: "Data management"),
                    destination: DataManagementSettingsView()
                ),
                .init(
                    row: SettingsRow(icon: "building.2.fill", title: "Legal information"),
                    destination: LegalInformationView()
                )
            ])

            SettingsSection(title: "Support", items: [
                .init(
                    row: SettingsRow(icon: "questionmark.circle.fill", title: "Help & support"),
                    destination: HelpView()
                ),
                .init(
                    row: SettingsRow(icon: "book.circle.fill", title: "About RecipeFinder"),
                    destination: AboutView()
                )
            ])

            // Until the App Store listing is live, share the marketing site (swap to the apps.apple.com link at launch).
            if let shareURL = URL(string: "https://recipefinder.uk") {
                SettingsCard {
                    ShareLink(
                        item: shareURL,
                        subject: Text("RecipeFinder"),
                        message: Text("Check out RecipeFinder — a private, offline-first recipe app.")
                    ) {
                        SettingsRow(
                            icon: "square.and.arrow.up",
                            title: "Share with a friend",
                            accessory: .externalLink
                        )
                        .padding(AppTheme.spacing20)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }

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
