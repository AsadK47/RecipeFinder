import SwiftUI

/// Settings root, opened from the gear on the Me tab. Each sub-screen lives in Views/Settings/Screens/.
struct SettingsTabView: View {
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
        ZStack {
            AppBackground()
            
            ScrollView {
                VStack(spacing: AppTheme.spacing20) {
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
                    .padding(.bottom, AppTheme.spacing40)
                }
                .padding(.horizontal, AppTheme.spacing20)
                .padding(.top, AppTheme.spacing20)
            }
        }
        .appNavigationTitle("Settings")
    }

    private func resetOnboarding() {
        LocalStore.shared.set(false, forKey: "hasCompletedOnboarding")
        debugResetMessage = "Onboarding reset. Relaunch the app to run onboarding again."
        HapticManager.shared.success()
    }
}

#Preview {
    SettingsTabView()
}
