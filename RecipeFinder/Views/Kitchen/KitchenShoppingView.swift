import ConfettiSwiftUI
import SwiftUI

/// "Groceries" tab: a To buy | At home switch over the shopping list and the kitchen (remembered between launches).
struct KitchenShoppingView: View {
    @Environment(\.shopping) var shopping
    @Environment(\.kitchen) var kitchen
    @Environment(\.mealPlanning) var mealPlanning
    @Environment(\.recipeStore) var recipeStore
    @AppStorage(GroceriesMode.modeKey) private var mode: GroceriesMode = GroceriesMode.defaultMode
    @State private var searchText = ""
    /// Suggestions for `searchText`, worked out once per keystroke rather than on every render.
    @State private var suggestions = GrocerySuggestions.empty
    @FocusState private var isSearchFocused: Bool
    @State private var shoppingCollapsed: Set<String> = []
    /// Kept here so typing in the header (which swaps in suggestions) doesn't re-open collapsed kitchen categories.
    @State private var kitchenCollapsed: Set<String> = []
    @State private var confettiTrigger = 0
    @State private var showShoppingQuickAdd = false
    @State private var showClearShopping = false
    @State private var showAddIngredient = false
    @State private var showKitchenQuickAdd = false
    @State private var showClearKitchen = false
    @State private var showManageStores = false
    @State private var assigningStore: GroceryStoreSelection?
    @State private var shopMode: ShopModeRequest?
    @State private var editingAmount: ShoppingAmountRequest?
    /// When the cards and use-by labels were last worked out; a new one redraws the rows below. Refreshed with `planNeeds`.
    @State var today = Date()
    /// What the next seven days of plans still need; refreshed on data change, not in `body`.
    @State var planNeeds = WeekGroceryPlan.empty
    /// "Still got the coriander?" questions for what the plan counts on At home; refreshed with `planNeeds`.
    @State var stillGot = StillGotCheck.empty
    /// Questions the cook said "Ask me later" to, for as long as the app runs (nothing stored).
    @State var skippedStillGot: Set<UUID> = []
    /// What the cook said "Not now" to, for as long as the app runs (nothing stored).
    @State private var dismissedPlanNeeds: WeekGroceryPlan?
    /// Last store filter, remembered between launches; "" means All.
    @AppStorage(PreferenceKey.groceriesStoreFilter.rawValue) private var storeFilter = ""

    private var showingSearchResults: Bool {
        !searchText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var checkedCount: Int { shopping.items.filter { $0.isChecked }.count }
    private var totalCount: Int { shopping.items.count }

    /// The filter's store, or nil (All) when none is picked or the picked one was renamed/deleted.
    var activeStore: String? { GroceriesMode.activeStore(storeFilter, in: shopping.stores) }
    private var visibleItems: [ShoppingListModel] { shopping.items.filter { $0.isAvailable(at: activeStore) } }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                VStack(spacing: 0) {
                    GroceriesHeader(
                        searchText: $searchText,
                        isSearchFocused: $isSearchFocused,
                        placeholder: mode.searchPlaceholder,
                        onSubmit: addTypedItem
                    )

                    if GroceriesMode.showsModePicker(isSearching: showingSearchResults) {
                        modeBar
                    }

                    if GroceriesMode.showsStoreFilter(
                        mode: mode, hasStores: !shopping.stores.isEmpty, isSearching: showingSearchResults
                    ) {
                        GroceryStoreFilterBar(
                            stores: shopping.stores,
                            selected: activeStore,
                            onSelect: { storeFilter = $0 ?? "" },
                            onAssign: { assigningStore = GroceryStoreSelection(name: $0) },
                            onManage: { showManageStores = true }
                        )
                    }

                    content
                }
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button { isSearchFocused = false } label: {
                            Image(systemName: "keyboard.chevron.compact.down")
                                .adaptiveSecondaryForeground()
                                .frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("Dismiss keyboard")
                    }
                }
            }
            .appNavigationChrome()
        }
        .onAppear(perform: refreshPlanNeeds)
        .onReturnOrNewDay(perform: refreshPlanNeeds)
        .onChange(of: searchText, initial: true) { suggestions = GrocerySuggestions.make(query: searchText) }
        .onChange(of: shopping.items) { refreshPlanNeeds() }
        .onChange(of: kitchen.items) { refreshPlanNeeds() }
        .onChange(of: kitchen.inventoryItems) { refreshPlanNeeds() }
        .onChange(of: recipeStore.recipes.count) { refreshPlanNeeds() }
        // A plan arriving from iCloud while Groceries is open. Looking stores nothing, so it can't rebuild a weekly meal
        // taken off on another device mid-import (why Discover doesn't copy weekly meals here).
        .onChange(of: mealPlanning.weekShoppingPlans(from: today)) { refreshPlanNeeds() }
        .confettiCannon(trigger: $confettiTrigger, num: AppTheme.confettiCount, radius: AppTheme.confettiRadius)
        .onChange(of: checkedCount) { oldValue, newValue in
            if GroceriesMode.finishesList(checkedBefore: oldValue, checkedNow: newValue, total: totalCount) {
                HapticManager.shared.success()
                confettiTrigger += 1
            }
        }
        .confirmationDialog("Clear groceries", isPresented: $showClearShopping, titleVisibility: .visible) {
            if checkedCount > 0 {
                // Bought = at home: ticked items move into At home, so the plan's card doesn't ask for them again.
                Button("Put checked items away (\(checkedCount))") {
                    shopping.putAway(Set(shopping.items.filter(\.isChecked).map(\.id)), into: kitchen)
                }
            }
            Button("Clear all items (\(totalCount))", role: .destructive) { shopping.clearAllItems() }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: $showShoppingQuickAdd) { ShoppingQuickAddSheet(store: activeStore) }
        .confirmationDialog("Clear kitchen", isPresented: $showClearKitchen, titleVisibility: .visible) {
            Button("Clear all ingredients", role: .destructive) { kitchen.clearAll() }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: $showAddIngredient) { AddIngredientSheet() }
        .sheet(isPresented: $showKitchenQuickAdd) { KitchenQuickAddSheet() }
        .sheet(isPresented: $showManageStores) { GroceryStoresSheet() }
        .sheet(item: $assigningStore) { AssignStoreSheet(store: $0.name) }
        .sheet(item: $editingAmount) { ShoppingAmountSheet(itemID: $0.id) }
        .fullScreenCover(item: $shopMode) { ShopModeView(store: $0.store) }
    }

    @ViewBuilder
    private var content: some View {
        if showingSearchResults {
            GrocerySearchResultsView(
                suggestions: suggestions,
                listName: mode.listName,
                addedKeys: GrocerySuggestions.addedKeys(sideNames),
                onAdd: addItemFromSearch
            )
        } else if mode == .atHome {
            KitchenAtHomeView(today: today, collapsed: $kitchenCollapsed, onAddIngredient: { showAddIngredient = true })
        } else if shopping.items.isEmpty {
            emptyScreen(emptyMessage)
        } else if let activeStore, visibleItems.isEmpty {
            emptyScreen(storeEmptyMessage(activeStore))
        } else {
            shoppingList
        }
    }

    /// The one card above the list: the plan's first, then "Still got…?" (Screen rule 1).
    private var contextCard: GroceriesMode.ContextCard? {
        GroceriesMode.contextCard(
            showsPlan: planNeeds.needsMore(than: dismissedPlanNeeds),
            hasStillGot: stillGot.first(skipping: skippedStillGot) != nil
        )
    }

    @ViewBuilder
    private var contextCardView: some View {
        switch contextCard {
        case .fromPlan?:
            PlanGroceriesCard(plan: planNeeds, onAdd: addPlanNeeds, onNotNow: { dismissedPlanNeeds = planNeeds })
        case .stillGot?:
            stillGotCard
        case nil:
            EmptyView()
        }
    }

    private var shoppingList: some View {
        let checkedHere = visibleItems.filter(\.isChecked).count
        return List {
            if contextCard != nil {
                contextCardView
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 12, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            if let activeStore, ShoppingListGrouping.offersChooseItems(visibleItems, at: activeStore) {
                GroceryStoreHint(store: activeStore) { assigningStore = GroceryStoreSelection(name: activeStore) }
                    .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 8, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            if GroceriesMode.showsProgress(checkedCount: checkedHere) {
                ShoppingProgressBar(checkedCount: checkedHere, totalCount: visibleItems.count)
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 8, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            ShoppingSectionsView(
                today: today,
                collapsedCategories: $shoppingCollapsed,
                store: activeStore,
                onManageStores: { showManageStores = true },
                onEditAmount: { editingAmount = ShoppingAmountRequest(id: $0.id) },
                onShowKitchen: { mode = .atHome }
            )
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.clear)
        .environment(\.defaultMinListHeaderHeight, 0)
    }

    /// Nothing to list, on All or at one store: To buy's card still asks, above what `message` says.
    private func emptyScreen(_ message: EmptyStateView) -> some View {
        ScrollView {
            if contextCard != nil {
                contextCardView
                    .padding(.horizontal, AppTheme.cardHorizontalPadding)
                    .padding(.bottom, contextCard == .stillGot ? AppTheme.spacing12 : 0)
            }
            // The plan's card fills the list itself, so it stands alone.
            if contextCard != .fromPlan { message }
        }
    }

    private var emptyMessage: EmptyStateView {
        EmptyStateView(
            icon: "cart.circle.fill",
            title: "Your groceries list is empty",
            message: "Search above, or pick from everyday items.",
            // F11: an empty list always offers a button that fills it.
            actionTitle: "Add items",
            onAction: { showShoppingQuickAdd = true }
        )
    }

    private func storeEmptyMessage(_ store: String) -> EmptyStateView {
        EmptyStateView(
            icon: "storefront",
            title: "Nothing to buy at \(store)",
            message: "Every item on your list is set to another store.",
            actionTitle: "Choose items",
            onAction: { assigningStore = GroceryStoreSelection(name: store) }
        )
    }

    private var modeBar: some View {
        GroceriesModeBar(
            mode: $mode,
            offersShopMode: GroceriesMode.offersShopMode(mode: mode, isSearching: showingSearchResults, items: visibleItems),
            // The list's main job; secondary while the plan's card asks, so there's one filled button at a time.
            shopVariant: contextCard == .fromPlan ? .secondary : .primary,
            onShop: { shopMode = ShopModeRequest(store: activeStore) },
            menu: { overflowMenu }
        )
    }

    @ViewBuilder
    private var overflowMenu: some View {
        switch mode {
        case .toBuy:
            ToBuyMenu(
                offersQuickAdd: GroceriesMode.menuOffersQuickAdd(listIsEmpty: shopping.items.isEmpty, card: contextCard),
                isAllCollapsed: ShoppingListGrouping.isAllCollapsed(shoppingCollapsed),
                onQuickAdd: { showShoppingQuickAdd = true },
                onStores: { showManageStores = true },
                onShare: { GroceriesShareSheet.present(ShoppingListGrouping.shareText(for: ShoppingListGrouping.grouped(shopping.items))) },
                onToggleCollapseAll: { shoppingCollapsed = ShoppingListGrouping.togglingAll(shoppingCollapsed) },
                onClear: { showClearShopping = true }
            )
        case .atHome:
            AtHomeMenu(
                offersClear: UseByDate.offersClear(items: kitchen.items, inventory: kitchen.inventoryItems, now: today),
                onAddIngredient: { showAddIngredient = true },
                onQuickAdd: { showKitchenQuickAdd = true },
                onClear: { showClearKitchen = true }
            )
        }
    }

    /// Names on the side that's showing, for "already added" checks.
    private var sideNames: [String] {
        switch mode {
        case .toBuy: GroceriesMode.listedNames(shopping.items, at: activeStore)
        case .atHome: kitchen.items.map(\.name)
        }
    }

    private func isAdded(_ name: String) -> Bool {
        GroceriesMode.contains(name, in: sideNames)
    }

    /// Return in the header field: adds what was typed to the side that's showing.
    private func addTypedItem() {
        add(searchText)
    }

    private func addItemFromSearch(_ ingredient: String) {
        guard !isAdded(ingredient) else { return }
        add(ingredient)
    }

    private func add(_ text: String) {
        switch mode.add(text, kitchenNames: kitchen.items.map(\.name)) {
        case .shopping(let name):
            let changed = shopping.addItem(name: name, at: activeStore)
            HapticManager.shared.added(changed)
            // Its line is full: keep the text so the suggestions show it as "Already in groceries".
            guard changed else { return }
        case .kitchen(let name):
            // The kitchen plays its own add haptic.
            kitchen.toggleItem(name, category: nil)
        case .alreadyInKitchen:
            // Nothing added: keep the text so the suggestions show it as "Already in kitchen".
            HapticManager.shared.warning()
            return
        case .nothing:
            return
        }
        searchText = ""
        isSearchFocused = false
    }
}

#Preview {
    KitchenShoppingView()
}
