import SwiftUI

/// Which To buy row's amount is being changed; carried by `.sheet(item:)` so the sheet never opens on a stale row.
struct ShoppingAmountRequest: Identifiable, Equatable {
    let id: UUID
}

/// A small sheet that changes one To buy item's amount, opened by tapping the row's name or ⋯ › Change Amount.
/// Reads the live item, so each step shows at once.
struct ShoppingAmountSheet: View {
    let itemID: UUID

    @Environment(\.shopping) private var shopping

    private var index: Int? { shopping.items.firstIndex { $0.id == itemID } }

    var body: some View {
        VStack(spacing: AppTheme.spacing16) {
            if let index {
                let item = shopping.items[index]
                Stepper(
                    value: Binding(
                        get: { item.quantity },
                        // By id when the step lands: a sync or a swipe behind the sheet can move the row.
                        set: { quantity in
                            if let current = shopping.items.firstIndex(where: { $0.id == itemID }) {
                                shopping.updateQuantity(at: current, quantity: quantity)
                            }
                        }
                    ),
                    in: 1...ShoppingListModel.maxQuantity(unit: item.unit)
                ) {
                    // A lone 1 hides on the row; here the number is the point, so show it.
                    Text(ShopTrip.amount(item).isEmpty ? "1" : ShopTrip.amount(item))
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                        .adaptiveForegroundColor()
                }
                .accessibilityLabel("Amount")
                .accessibilityValue(ShopTrip.amount(item).isEmpty ? "1" : ShopTrip.amount(item))
                .accessibilityIdentifier("groceries.amount.stepper")
                .padding()
                .appCard()
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, AppTheme.cardHorizontalPadding)
        .padding(.top, AppTheme.spacing8)
        .sheetCloseButton()
        .sheetScaffold(index.map { shopping.items[$0].name } ?? "Amount")
        .presentationDetents([.height(200), .medium])
    }
}
