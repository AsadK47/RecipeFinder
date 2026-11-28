import SwiftUI

/// Collapsible aisle header for both halves of Groceries (To buy and At home): icon, name, count, chevron. Tapping
/// adds or removes its category in `collapsed`.
struct GroceryCategoryHeader: View {
    let category: String
    /// Shown after the name, e.g. "(3)" at home or "(1/3)" left to buy; empty shows none.
    let count: String
    @Binding var collapsed: Set<String>
    /// Read by VoiceOver after the name instead of `count`, e.g. "1 of 3 left".
    var spokenCount: String?
    /// Replaces the category's own icon for groups that aren't an aisle (At home's "Use soon").
    var systemImage: String?

    private var isCollapsed: Bool { collapsed.contains(category) }

    /// An up chevron while open, turned to point down once collapsed.
    static func chevronDegrees(isCollapsed: Bool) -> Double { isCollapsed ? 180 : 0 }

    /// To buy's count: items still unticked over all items in the aisle. None for a one-item aisle, where "(1/1)"
    /// restates the row under it.
    static func remainingCount(_ items: [ShoppingListModel]) -> String {
        guard items.count > 1 else { return "" }
        return "(\(items.filter { !$0.isChecked }.count)/\(items.count))"
    }

    /// What VoiceOver says for To buy's count, in words rather than "(1/3)".
    static func remainingLabel(_ items: [ShoppingListModel]) -> String {
        let left = items.filter { !$0.isChecked }.count
        if left == 0 { return "All done" }
        return items.count > 1 ? "\(left) of \(items.count) left" : "\(left) left"
    }

    private var accessibilityText: String {
        let spoken = spokenCount ?? count
        return spoken.isEmpty ? category : "\(category), \(spoken)"
    }

    var body: some View {
        Button(
            action: {
                withAnimation(.appSpring) {
                    if isCollapsed {
                        collapsed.remove(category)
                    } else {
                        collapsed.insert(category)
                    }
                }
            },
            label: {
                HStack(spacing: AppTheme.spacing12) {
                    Image(systemName: systemImage ?? CategoryClassifier.categoryIcon(for: category))
                        .font(.body)
                        .foregroundStyle(systemImage == nil
                                         ? CategoryClassifier.categoryColor(for: category) : AppTheme.accentColor)
                        .frame(width: AppTheme.iconSize28)

                    Text(category)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .adaptiveForegroundColor()

                    if !count.isEmpty {
                        Text(count)
                            .font(.footnote)
                            .foregroundStyle(AppTheme.adaptiveMediumEmphasis)
                    }

                    Spacer()

                    Image(systemName: "chevron.up")
                        .font(.caption)
                        .foregroundStyle(AppTheme.adaptiveMediumEmphasis)
                        .rotationEffect(.degrees(Self.chevronDegrees(isCollapsed: isCollapsed)))
                }
                .padding(.horizontal, AppTheme.spacing16)
                .padding(.vertical, AppTheme.spacing8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCard(cornerRadius: AppTheme.cornerRadius12)
                .padding(.horizontal, AppTheme.spacing16)
                .padding(.top, AppTheme.spacing2)
            }
        )
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText)
        .accessibilityValue(isCollapsed ? "Collapsed" : "Expanded")
        .textCase(nil)
        .listRowInsets(EdgeInsets())
        .headerProminence(.standard)
    }
}
