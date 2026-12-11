import SwiftUI

/// App identity, version, what on-device import can do on this iPhone, and the licence. The Privacy Policy and Terms
/// open from the Settings root's About group; the support email lives in Help & support.
struct AboutView: View {
    // Read on appear: whether this device's on-device model is ready can change between visits.
    @State private var importStatus: OnDeviceRecipeImportStatus = .unknown

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "Unknown"
    }

    var body: some View {
        SettingsScreen("About") {
            VStack(spacing: AppTheme.spacing16) {
                Image(systemName: "book.circle.fill")
                    .font(.system(size: AppTheme.fontSize80))
                    .foregroundStyle(AppTheme.accentColor)

                Text("RecipeFinder")
                    .font(.system(size: AppTheme.fontSize32, weight: .bold))
                    .adaptiveForegroundColor()

                Text("Your personal cooking companion")
                    .font(.subheadline)
                    .adaptiveForegroundColor(opacity: AppTheme.highEmphasisOpacity)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, AppTheme.spacing20)
            .padding(.bottom, AppTheme.spacing16)

            SettingsCard {
                VStack(spacing: AppTheme.spacing16) {
                    HStack {
                        Text("Version")
                            .adaptiveSecondaryForeground()
                        Spacer()
                        Text(appVersion)
                            .fontWeight(.medium)
                            .adaptiveForegroundColor()
                    }

                    Divider()

                    HStack {
                        Text("Build")
                            .adaptiveSecondaryForeground()
                        Spacer()
                        Text(buildNumber)
                            .fontWeight(.medium)
                            .adaptiveForegroundColor()
                    }
                }
                .padding(AppTheme.spacing20)
            }

            importStatusSection

            VStack(spacing: AppTheme.spacing8) {
                SettingsSectionHeader(title: "Licence")

                SettingsCard {
                    VStack(spacing: 0) {
                        Text("© 2024–2026 Asad Khan")
                            .font(.subheadline)
                            .adaptiveSecondaryForeground()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(AppTheme.spacing20)

                        // The licence text itself, one tap away: AGPL asks that users can read the terms.
                        if let licenceURL = URL(string: "https://www.gnu.org/licenses/agpl-3.0.html") {
                            SettingsRowDivider()
                            Link(destination: licenceURL) {
                                SettingsRow(icon: "doc.plaintext", title: "Open source licence",
                                            subtitle: "GNU AGPL v3", accessory: .externalLink)
                                    .padding(AppTheme.spacing20)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Opens the licence in Safari")
                        }
                    }
                }
            }

            Text("Made with ❤️ for home cooks")
                .font(.caption)
                .adaptiveForegroundColor(opacity: AppTheme.mediumEmphasisOpacity)
                .padding(.top, AppTheme.spacing16)
        }
        .onAppear { importStatus = OnDeviceRecipeImport.currentStatus() }
    }

    /// A status, not a setting: whether AI recipe import runs on this iPhone, and why not when it doesn't.
    private var importStatusSection: some View {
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
}

#Preview {
    NavigationStack {
        AboutView()
    }
}
