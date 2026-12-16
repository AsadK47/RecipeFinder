import SwiftUI

// MARK: - Settings Design System
//
// Shared building blocks (rows, sections, icon tiles) defined once so alignment stays consistent by construction.

// MARK: - Icon Tile

/// Rounded-square leading icon, matching the iOS Settings app anatomy. Every tile is the theme's accent (Screen
/// rule 7: no multi-colour icon sets), so there's no colour to pass.
struct SettingsIconTile: View {
    let systemName: String

    var body: some View {
        RoundedRectangle(cornerRadius: AppTheme.cornerRadius6, style: .continuous)
            .fill(AppTheme.accentColor)
            .frame(width: AppTheme.width29, height: AppTheme.width29)
            .overlay {
                Image(systemName: systemName)
                    .font(.system(size: AppTheme.fontSize15, weight: .semibold))
                    .foregroundStyle(AppTheme.onAccent)
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Row

/// Layout-only settings row (icon tile, title, optional value, accessory); wrap in a `NavigationLink`/`Button` or use `SettingsSection`.
struct SettingsRow: View {
    enum Accessory {
        case chevron
        case externalLink
        case none
    }
    
    let icon: String
    let title: String
    var subtitle: String?
    var value: String?
    var accessory: Accessory = .chevron
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            // At accessibility text sizes the icon and a trailing value squeezed the title until it broke mid-word
            // ("Appearance & theme" was clipped, SHIP_BAR F8 audit): there the icon and chevron share the top line
            // and the title, subtitle and value get the row's full width below them.
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: AppTheme.spacing8) {
                    HStack(spacing: AppTheme.spacing12) {
                        SettingsIconTile(systemName: icon)
                        Spacer(minLength: AppTheme.spacing8)
                        accessoryImage
                    }
                    texts(showsValue: true)
                }
            } else {
                HStack(spacing: AppTheme.spacing12) {
                    SettingsIconTile(systemName: icon)
                    texts(showsValue: false)
                    Spacer(minLength: AppTheme.spacing8)
                    if let value {
                        valueText(value)
                            .lineLimit(1)
                    }
                    accessoryImage
                }
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(value ?? "")
    }

    private func texts(showsValue: Bool) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing2) {
            Text(title)
                .font(.body)
                .adaptiveForegroundColor()

            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .adaptiveSecondaryForeground()
            }

            if showsValue, let value {
                valueText(value)
            }
        }
    }

    @ViewBuilder
    private var accessoryImage: some View {
        switch accessory {
        case .chevron:
            Image(systemName: "chevron.right")
                .font(.caption)
                .adaptiveSecondaryForeground()
        case .externalLink:
            Image(systemName: "arrow.up.right")
                .font(.caption)
                .adaptiveSecondaryForeground()
        case .none:
            EmptyView()
        }
    }

    private func valueText(_ value: String) -> some View {
        Text(value)
            .font(.subheadline)
            .adaptiveSecondaryForeground()
    }
}

// MARK: - Toggle Row

/// Settings row with a trailing switch, sharing the standard row anatomy.
struct SettingsToggleRow: View {
    
    let icon: String
    let title: String
    var subtitle: String?
    @Binding var isOn: Bool
    
    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: AppTheme.spacing12) {
                SettingsIconTile(systemName: icon)
                
                VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                    Text(title)
                        .font(.body)
                        .adaptiveForegroundColor()
                    
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .adaptiveSecondaryForeground()
                    }
                }
            }
        }
        .tint(AppTheme.accentColor)
        .padding(AppTheme.spacing20)
    }
}

// MARK: - Choice Row

/// Settings row for one option in a mutually exclusive group; shows a checkmark when selected and fires a selection haptic on tap.
struct SettingsChoiceRow: View {
    
    let icon: String
    let title: String
    var subtitle: String?
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: {
            action()
            HapticManager.shared.selection()
        }) {
            HStack(spacing: AppTheme.spacing12) {
                SettingsIconTile(systemName: icon)
                
                VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                    Text(title)
                        .font(.body)
                        .adaptiveForegroundColor()
                    
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .adaptiveSecondaryForeground()
                    }
                }
                
                Spacer(minLength: AppTheme.spacing8)
                
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppTheme.accentColor)
                }
            }
            .contentShape(Rectangle())
            .padding(AppTheme.spacing20)
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Row Divider

/// Divider inset to align with row text when stacking rows inside one card.
struct SettingsRowDivider: View {
    var body: some View {
        Divider()
            .padding(.leading, AppTheme.spacing60)
    }
}

// MARK: - Screen Scaffold

/// Standard settings screen chrome (themed gradient, scroll view, inline title) so every sub-screen's backgrounds and margins stay identical.
struct SettingsScreen<Content: View>: View {
    
    let title: String
    let content: Content
    
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    
    var body: some View {
        ZStack {
            AppBackground()
            
            ScrollView {
                VStack(spacing: AppTheme.spacing20) {
                    content
                }
                .padding(.horizontal, AppTheme.spacing20)
                .padding(.top, AppTheme.spacing20)
                .padding(.bottom, AppTheme.spacing40)
            }

            // The bar is transparent: without this, scrolled rows (tall at AX text sizes) show through the title.
            NavigationBarScrollFade()
        }
        .appNavigationTitle(title)
    }
}

// MARK: - Section

/// Section header label used above each settings card.
struct SettingsSectionHeader: View {
    let title: String
    
    var body: some View {
        Text(title)
            .font(.headline)
            .fontWeight(.semibold)
            .adaptiveForegroundColor(opacity: AppTheme.highEmphasisOpacity)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, AppTheme.spacing4)
    }
}

/// Card container matching the app-wide card surface.
struct SettingsCard<Content: View>: View {
    let content: Content
    
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    
    var body: some View {
        content
            .frame(maxWidth: .infinity)
            .appCard(cornerRadius: AppTheme.cornerRadius16)
    }
}

/// A titled group of rows inside a card; rows passed as configs so dividers/padding apply uniformly and call sites can't misalign them.
struct SettingsSection: View {
    struct Item: Identifiable {
        let id = UUID()
        let row: SettingsRow
        let destination: AnyView?
        let action: (() -> Void)?
        
        /// Navigation row: tapping pushes the destination.
        init<D: View>(row: SettingsRow, destination: D) {
            self.row = row
            self.destination = AnyView(destination)
            self.action = nil
        }
        
        /// Action row: tapping runs the closure.
        init(row: SettingsRow, action: @escaping () -> Void) {
            self.row = row
            self.destination = nil
            self.action = action
        }
    }
    
    let title: String
    let items: [Item]
    
    var body: some View {
        VStack(spacing: AppTheme.spacing8) {
            SettingsSectionHeader(title: title)
            
            SettingsCard {
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        itemView(item)
                        
                        if index < items.count - 1 {
                            Divider()
                                .padding(.leading, AppTheme.spacing60)
                        }
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    private func itemView(_ item: Item) -> some View {
        if let destination = item.destination {
            NavigationLink(destination: destination) {
                item.row
                    .padding(AppTheme.spacing20)
            }
            .buttonStyle(PlainButtonStyle())
        } else if let action = item.action {
            Button(action: action) {
                item.row
                    .padding(AppTheme.spacing20)
            }
            .buttonStyle(PlainButtonStyle())
        }
    }
}

// MARK: - Previews

#Preview("Rows") {
    VStack(spacing: AppTheme.spacing16) {
        SettingsRow(icon: "paintpalette.fill", title: "Appearance & theme", value: "Teal")
        SettingsRow(icon: "ruler.fill", title: "Units", value: "Metric")
        SettingsRow(icon: "bell.fill", title: "Notifications")
        SettingsRow(icon: "trash.fill", title: "Delete", accessory: .none)
    }
    .padding()
}

#Preview("Section") {
    NavigationStack {
        SettingsSection(title: "Preferences", items: [
            .init(
                row: SettingsRow(icon: "paintpalette.fill", title: "Appearance & theme", value: "Teal"),
                destination: Text("Appearance")
            ),
            .init(
                row: SettingsRow(icon: "ruler.fill", title: "Recipe search", value: "Google"),
                destination: Text("Recipe search")
            )
        ])
        .padding()
    }
}
