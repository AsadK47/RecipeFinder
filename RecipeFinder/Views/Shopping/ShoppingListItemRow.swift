import SwiftUI

/// Single shopping-list row: tick, name/stores, the amount when it adds meaning, and an amount/stores/category/delete
/// menu. Tapping the name changes the amount (design pass 2026-11-28: the always-on −/1/+ stepper crowded every row).
struct ShoppingListItemRow: View {
    /// Matches `ShoppingListManager`'s 999 cap; the row used 99, so + went dead at 200 g.
    static let maxQuantity = 999

    let item: ShoppingListModel
    let isInKitchen: Bool
    let onToggle: () -> Void
    /// Opens the amount sheet.
    let onEditAmount: () -> Void
    let onDelete: () -> Void
    let onCategoryChange: (String) -> Void
    /// The user's stores, offered as toggles in the row menu.
    let availableStores: [String]
    let onToggleStore: (String) -> Void
    let onManageStores: () -> Void
    let onToggleRecurring: () -> Void
    let allCategories: [String]
    /// Tapping the "In kitchen" tag shows the kitchen side, so the cook can check what they have.
    var onShowKitchen: (() -> Void)?
    

    private var defaultCategory: String {
        CategoryClassifier.categorize(item.name)
    }

    private var categoryChoices: [String] {
        [defaultCategory] + allCategories.filter { $0 != defaultCategory }
    }

    private var popularCategories: [String] {
        let baseline = ["Produce", "Dairy & Eggs", "Meat", "Poultry", "Seafood", "Sauces & Condiments"]
        let available = baseline.filter { allCategories.contains($0) && $0 != defaultCategory }

        // Keep compact to reduce menu rendering work and UI jitter.
        if available.count >= 5 {
            return available
        }

        let fallback = allCategories.filter { !available.contains($0) && $0 != defaultCategory }
        return Array((available + fallback).prefix(5))
    }

    /// Empty for a lone 1 with no unit, which adds nothing to the name.
    private var amount: String { ShopTrip.amount(item) }

    private var spokenValue: String {
        let ticked = item.isChecked ? "Ticked" : "Not ticked"
        let state = item.isRecurring ? "\(ticked), Pinned" : ticked
        return amount.isEmpty ? state : "\(state), \(amount)"
    }

    private var moreCategories: [String] {
        categoryChoices.dropFirst().filter { !popularCategories.contains($0) }
    }
    
    var body: some View {
        ZStack {
            HStack(spacing: AppTheme.spacing12) {
                Button(action: onToggle, label: {
                    ZStack {
                        Circle()
                            .strokeBorder(
                                item.isChecked ? AppTheme.accentColor : Color.gray,
                                lineWidth: 2
                            )
                            .frame(width: 28, height: AppTheme.height28)
                        
                        if item.isChecked {
                            Image(systemName: "checkmark")
                                .font(.system(size: AppTheme.fontSize14, weight: .bold))
                                .foregroundStyle(AppTheme.onAccent)
                                .frame(width: 28, height: AppTheme.height28)
                                .background(Circle().fill(AppTheme.accentColor))
                        }
                    }
                    // 44 pt to hit, laid out at 28 so the row keeps its height.
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                })
                .buttonStyle(PlainButtonStyle())
                .padding(-AppTheme.spacing8)
                // The row's one VoiceOver stop: name, state and amount, with Change amount as an action.
                .accessibilityLabel(item.name)
                .accessibilityValue(spokenValue)
                .accessibilityHint(item.isChecked ? "Unticks it" : "Ticks it off")
                .accessibilityAction(named: "Change amount", onEditAmount)
                
                VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                    HStack(alignment: .firstTextBaseline, spacing: AppTheme.spacing8) {
                        Text(item.name)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .strikethrough(item.isChecked)
                            .foregroundStyle(item.isChecked ? .gray : AppTheme.adaptiveEmphasis())
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                            // Read on the tick; UI tests still find it by name and id.
                            .accessibilityHidden(true)
                            .accessibilityIdentifier("groceries.row.name")

                        if item.isRecurring {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .rotationEffect(.degrees(45))
                                // Read as "Pinned" on the tick; alone it read "Pin", like the action.
                                .accessibilityHidden(true)
                        }

                        if isInKitchen {
                            Button { onShowKitchen?() } label: {
                                Text("In kitchen")
                                    .font(.caption2)
                                    .fontWeight(.semibold)
                                    // Neutral: accent text on a frosted card is too faint (DesignSystem.md 2026-10-09), and a
                                    // filled accent pill would read as a primary action beside the row's own controls.
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, AppTheme.spacing6)
                                    .padding(.vertical, AppTheme.spacing2)
                                    .background(Color.primary.opacity(0.08), in: Capsule())
                                    .fixedSize()
                                    // The capsule is ~18pt tall; pad the hit area without growing the row. 8pt, not 12:
                                    // the stack spacing is 12 and the ⋯ (`RowMenuButton`) takes 4 of it.
                                    .contentShape(Rectangle().inset(by: -AppTheme.spacing8))
                            }
                            .buttonStyle(PlainButtonStyle())
                            .disabled(onShowKitchen == nil)
                            .accessibilityHint("Shows what you have at home")
                            .accessibilityIdentifier("groceries.inKitchen")
                        }
                    }
                    
                    if !item.stores.isEmpty {
                        // Scheme-aware secondary colour — teal accent text was unreadable on the frosted card.
                        Text(item.stores.joined(separator: ", "))
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .adaptiveSecondaryForeground()
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture(perform: onEditAmount)

                if !amount.isEmpty {
                    // Show the unit too — "200" alone (for 200 g) read as 200 items.
                    Text(amount)
                        .font(.subheadline)
                        .adaptiveSecondaryForeground()
                        .lineLimit(1)
                        .fixedSize()
                        .contentShape(Rectangle())
                        .onTapGesture(perform: onEditAmount)
                        .accessibilityHidden(true)
                }
                
                RowMenuButton(accessibilityLabel: "More for \(item.name)") {
                    Button(action: onEditAmount) {
                        Label("Change Amount…", systemImage: "plusminus")
                    }
                    Menu("Stores") {
                        ForEach(availableStores, id: \.self) { store in
                            Button(action: { onToggleStore(store) }) {
                                if item.stores.contains(store) {
                                    Label(store, systemImage: "checkmark")
                                } else {
                                    Text(store)
                                }
                            }
                        }
                        if !availableStores.isEmpty { Divider() }
                        Button(action: onManageStores) {
                            Label(availableStores.isEmpty ? "Add a Store…" : "Manage Stores…", systemImage: "storefront")
                        }
                    }
                    Menu("Change Category") {
                        Button(action: { onCategoryChange(defaultCategory) }) {
                            Label("Default (\(defaultCategory))", systemImage: CategoryClassifier.categoryIcon(for: defaultCategory))
                        }

                        Divider()

                        ForEach(popularCategories, id: \.self) { category in
                            Button(action: { onCategoryChange(category) }) {
                                Label(category, systemImage: CategoryClassifier.categoryIcon(for: category))
                            }
                        }

                        if !moreCategories.isEmpty {
                            Menu("More Categories") {
                                ForEach(moreCategories, id: \.self) { category in
                                    Button(action: { onCategoryChange(category) }) {
                                        Label(category, systemImage: CategoryClassifier.categoryIcon(for: category))
                                    }
                                }
                            }
                        }
                    }
                    // The leading swipe's twin, so pinning isn't swipe-only (SHIP_BAR F4).
                    Button(action: onToggleRecurring) {
                        Label(
                            item.isRecurring ? "Unpin" : "Pin",
                            systemImage: item.isRecurring ? "pin.slash" : "pin"
                        )
                    }
                    Divider()
                    Button(role: .destructive, action: onDelete) {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
            .padding(.horizontal, AppTheme.spacing12)
            .padding(.vertical, AppTheme.spacing10)
            .appCard(elevated: true)
            .opacity(item.isChecked ? 0.6 : 1)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button(action: onToggleRecurring) {
                Label(
                    item.isRecurring ? "Unpin" : "Pin",
                    systemImage: item.isRecurring ? "pin.slash.fill" : "pin.fill"
                )
            }
            // A fixed dark neutral: the swipe glyph is always white, and the accent and system grays turn light in
            // Increase Contrast + Dark (white on 0.4 grey is ~5.7:1).
            .tint(Color(white: 0.4))
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(
                role: .destructive,
                action: onDelete
            ) {
                Label("Delete", systemImage: "trash")
            }
            .tint(AppTheme.error)
        }
    }
}
