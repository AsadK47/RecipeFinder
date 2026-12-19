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
    private var activeStore: String? {
        shopping.stores.contains(storeFilter) ? storeFilter : nil
    }
    private var visibleItems: [ShoppingListModel] { shopping.items.filter { $0.isAvailable(at: activeStore) } }
    private var isAllCollapsed: Bool {
        shoppingCollapsed.count == CategoryClassifier.categoryOrder.count
    }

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
                        modePicker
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
        .onChange(of: searchText, initial: true) { suggestions = GrocerySuggestions.make(query: searchText) }
        .onChange(of: shopping.items) { refreshPlanNeeds() }
        .onChange(of: kitchen.items) { refreshPlanNeeds() }
        .onChange(of: kitchen.inventoryItems) { refreshPlanNeeds() }
        .onChange(of: recipeStore.recipes.count) { refreshPlanNeeds() }
        .confettiCannon(trigger: $confettiTrigger, num: AppTheme.confettiCount, radius: AppTheme.confettiRadius)
        .onChange(of: checkedCount) { oldValue, newValue in
            // Only celebrate when a check completes the list — `newValue > oldValue` avoids firing when deleting a checked item drops the count onto totalCount.
            if !shopping.items.isEmpty && newValue == totalCount && newValue > oldValue {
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
        .sheet(isPresented: $showShoppingQuickAdd) { ShoppingQuickAddSheet() }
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
            KitchenAtHomeView(collapsed: $kitchenCollapsed, onAddIngredient: { showAddIngredient = true })
        } else if shopping.items.isEmpty {
            emptyState
        } else if let activeStore, visibleItems.isEmpty {
            storeEmptyState(activeStore)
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

    /// "Shop" opens shop mode while anything here is still to buy.
    private var offersShopMode: Bool {
        mode == .toBuy && !showingSearchResults && visibleItems.contains { !$0.isChecked }
    }

    private var shoppingList: some View {
        let checkedHere = visibleItems.filter(\.isChecked).count
        return List {
            switch contextCard {
            case .fromPlan?:
                PlanGroceriesCard(plan: planNeeds, onAdd: addPlanNeeds, onNotNow: { dismissedPlanNeeds = planNeeds })
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 12, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            case .stillGot?:
                stillGotCard
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 12, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            case nil:
                EmptyView()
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

    private var emptyState: some View {
        ScrollView {
            switch contextCard {
            case .fromPlan?:
                PlanGroceriesCard(plan: planNeeds, onAdd: addPlanNeeds, onNotNow: { dismissedPlanNeeds = planNeeds })
                    .padding(.horizontal, AppTheme.cardHorizontalPadding)
            case .stillGot?:
                stillGotCard
                    .padding(.horizontal, AppTheme.cardHorizontalPadding)
                    .padding(.bottom, AppTheme.spacing12)
                emptyMessage
            case nil:
                emptyMessage
            }
        }
    }

    private var emptyMessage: some View {
        EmptyStateView(
            icon: "cart.circle.fill",
            title: "Your groceries list is empty",
            message: "Search above, or pick from everyday items.",
            // F11: an empty list always offers a button that fills it.
            actionTitle: "Add items",
            onAction: { showShoppingQuickAdd = true }
        )
    }

    private func storeEmptyState(_ store: String) -> some View {
        ScrollView {
            EmptyStateView(
                icon: "storefront",
                title: "Nothing to buy at \(store)",
                message: "Every item on your list is set to another store.",
                actionTitle: "Choose items",
                onAction: { assigningStore = GroceryStoreSelection(name: store) }
            )
        }
    }

    private var modePicker: some View {
        HStack(spacing: AppTheme.spacing8) {
            Picker("Show", selection: $mode) {
                ForEach(GroceriesMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("groceries.mode")
            if offersShopMode {
                // The list's main job; secondary while the plan's card asks, so there's one filled button at a time.
                PrimaryButton("Shop", systemImage: "cart", fillHeight: true, size: .compact,
                              variant: contextCard == .fromPlan ? .secondary : .primary) {
                    shopMode = ShopModeRequest(store: activeStore)
                }
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityHint("Big rows to tick, in the order you usually shop; the screen stays on")
                .accessibilityIdentifier("groceries.shopMode")
            }
            // The side's actions end its own row, not the title row (owner 2026-12-03).
            CircleMenuButton(accessibilityLabel: "More options", content: { overflowMenu })
                .accessibilityIdentifier("groceries.more")
        }
        // Rows share the segmented control's height, so the pill matches it whatever the system draws.
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, AppTheme.cardHorizontalPadding)
        .padding(.bottom, AppTheme.spacing8)
    }

    @ViewBuilder
    private var overflowMenu: some View {
        switch mode {
        case .toBuy: shoppingMenu
        case .atHome: kitchenMenu
        }
    }

    @ViewBuilder
    private var kitchenMenu: some View {
        // Not a duplicate of the header field: the sheet browses foods by category.
        Button { showAddIngredient = true } label: { Label("Add ingredient", systemImage: "plus.circle") }
        Button { showKitchenQuickAdd = true } label: { Label("Quick add", systemImage: "bolt") }
        if !kitchen.items.isEmpty {
            Divider()
            Button(role: .destructive) { showClearKitchen = true } label: {
                Label("Clear kitchen", systemImage: "trash")
            }
        }
    }

    @ViewBuilder
    private var shoppingMenu: some View {
        // While the empty message shows Add items (same sheet), the menu leaves Quick add out: one way in (F5).
        // The plan's card takes that message's place, so Quick add stays here then.
        if !(shopping.items.isEmpty && contextCard != .fromPlan) {
            Button { showShoppingQuickAdd = true } label: { Label("Quick add", systemImage: "plus.circle") }
        }
        Button { showManageStores = true } label: { Label("Stores", systemImage: "storefront") }
        Button(action: shareShoppingList) { Label("Share Groceries", systemImage: "square.and.arrow.up") }
        Button(action: toggleCollapseAll) {
            Label(isAllCollapsed ? "Expand All" : "Collapse All",
                  systemImage: isAllCollapsed ? "chevron.down" : "chevron.up")
        }
        Button(role: .destructive) { showClearShopping = true } label: { Label("Clear groceries", systemImage: "trash") }
    }

    /// Names on the side that's showing, for "already added" checks.
    private var sideNames: [String] {
        switch mode {
        case .toBuy: shopping.items.map(\.name)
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
            shopping.addItem(name: name)
            HapticManager.shared.success()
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

    private func toggleCollapseAll() {
        if isAllCollapsed {
            shoppingCollapsed.removeAll()
        } else {
            shoppingCollapsed = Set(CategoryClassifier.categoryOrder)
        }
    }

    private func shareShoppingList() {
        let text = ShoppingListGrouping.shareText(for: ShoppingListGrouping.grouped(shopping.items))

        guard let windowScene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
              let rootViewController = windowScene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
            return
        }

        var topController = rootViewController
        while let presented = topController.presentedViewController {
            topController = presented
        }

        let activityController = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        if let popover = activityController.popoverPresentationController {
            let viewBounds = topController.view.bounds
            popover.sourceView = topController.view
            popover.sourceRect = CGRect(x: viewBounds.midX, y: viewBounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        topController.present(activityController, animated: true)
    }
}

#Preview {
    KitchenShoppingView()
}
