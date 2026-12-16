import SwiftUI

/// Store picked in the Groceries filter bar or for bulk assignment; Identifiable so it can drive `.sheet(item:)`.
struct GroceryStoreSelection: Identifiable, Hashable {
    let name: String
    var id: String { name }
}

/// "Shop at" chips under the Groceries search field: All plus each of the user's stores, and a button to assign
/// items to the selected store.
struct GroceryStoreFilterBar: View {
    let stores: [String]
    /// nil = All.
    let selected: String?
    let onSelect: (String?) -> Void
    let onAssign: (String) -> Void
    let onManage: () -> Void

    var body: some View {
        HStack(spacing: AppTheme.spacing8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: AppTheme.spacing8) {
                    chip("All", isSelected: selected == nil) { onSelect(nil) }
                    ForEach(stores, id: \.self) { store in
                        chip(store, isSelected: selected == store) { onSelect(store) }
                    }
                }
                .padding(.horizontal, AppTheme.spacing20)
            }

            Menu {
                if let selected {
                    Button { onAssign(selected) } label: {
                        Label("Choose Items for \(selected)…", systemImage: "checklist")
                    }
                }
                Button(action: onManage) { Label("Manage Stores…", systemImage: "storefront") }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
                    .adaptiveForegroundColor()
            }
            .accessibilityLabel("Store options")
            .padding(.trailing, AppTheme.spacing20)
        }
        .padding(.bottom, AppTheme.spacing8)
    }

    private func chip(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            HapticManager.shared.selection()
            action()
        } label: {
            Text(title)
                .font(.subheadline)
                .fontWeight(.semibold)
                .lineLimit(1)
                .foregroundStyle(isSelected ? AppTheme.onAccent : AppTheme.adaptiveEmphasis())
                .chipStyle(isSelected ? AppTheme.accentColor : AppTheme.adaptiveFilterChip)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint("Shows groceries to buy at \(title)")
    }
}

/// Shown on To buy when a picked store has nothing set to it yet: every item still shows (items with no store can be
/// bought anywhere), so this offers the step that makes the store's list its own.
struct GroceryStoreHint: View {
    let store: String
    let onChoose: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AppTheme.spacing12) { message; Spacer(minLength: 0); button }
            VStack(alignment: .leading, spacing: AppTheme.spacing8) { message; button }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("groceries.storeHint")
    }

    private var message: some View {
        Text("Pick what you buy at \(store) to see it first.")
            .font(.subheadline)
            .adaptiveSecondaryForeground()
            .fixedSize(horizontal: false, vertical: true)
    }

    private var button: some View {
        PrimaryButton("Choose items", size: .compact, variant: .secondary, action: onChoose)
            .accessibilityHint("Pick the groceries you buy at \(store)")
    }
}

/// Add, rename (tap) and delete (trash button or swipe) the user's grocery stores.
struct GroceryStoresSheet: View {
    @Environment(\.shopping) private var shopping
    @State private var newStoreName = ""
    @State private var renaming: String?
    /// The store the trash button asks about: a tap is easier to make by mistake than a swipe, and deleting forgets
    /// the store's item picks and learned aisle order.
    @State private var confirmingDelete: String?
    @State private var renameText = ""
    @State private var nameError: String?

    var body: some View {
        Form {
            Section {
                HStack {
                    TextField("Add a store, e.g. Lidl", text: $newStoreName)
                        .submitLabel(.done)
                        .onSubmit(addStore)
                        .accessibilityIdentifier("stores.add")
                    Button("Add", action: addStore)
                        .disabled(newStoreName.isBlank)
                }
            } footer: {
                Text("Items without a store show under every store.")
            }

            // Always mounted: removing the Section while a swiped row animates out left a blank cell (owner #45).
            Section {
                if shopping.stores.isEmpty {
                    Text("No stores yet")
                        .adaptiveSecondaryForeground()
                }
                ForEach(shopping.stores, id: \.self) { store in
                    // Plain styles so the row's two buttons take their own taps in a Form row.
                    HStack(spacing: AppTheme.spacing12) {
                        Button {
                            renameText = store
                            renaming = store
                        } label: {
                            Text(store)
                                .adaptiveForegroundColor()
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Double tap to rename")
                        .accessibilityIdentifier("stores.row")

                        // F4: the swipe's visible twin; asks first.
                        Button(role: .destructive) { confirmingDelete = store } label: {
                            Image(systemName: "trash")
                                .adaptiveSecondaryForeground()
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Delete \(store)")
                        .accessibilityIdentifier("stores.delete")
                    }
                    .swipeActions {
                        Button(role: .destructive) { delete(store) } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            } header: {
                Text("Your Stores")
            } footer: {
                if !shopping.stores.isEmpty {
                    Text("Tap a store to rename it. Deleting a store keeps its items on your list.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .alert("Rename Store", isPresented: .isPresent($renaming), presenting: renaming) { store in
            TextField("Store name", text: $renameText)
            Button("Save") { rename(store) }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog(
            "Delete \(confirmingDelete ?? "store")?", isPresented: .isPresent($confirmingDelete),
            titleVisibility: .visible, presenting: confirmingDelete
        ) { store in
            Button("Delete", role: .destructive) { delete(store) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Its items stay on your list without this store, and its aisle order is forgotten.")
        }
        .errorAlert("Couldn't Save Store", message: $nameError)
        .sheetCloseButton()
        .sheetScaffold("Stores")
    }

    private func addStore() {
        guard !newStoreName.isBlank else { return }
        if shopping.addStore(newStoreName) {
            newStoreName = ""
            HapticManager.shared.success()
        } else {
            nameError = "You already have a store called \(newStoreName.trimmed)."
        }
    }

    private func delete(_ store: String) {
        withAnimation { shopping.deleteStore(store) }
    }

    private func rename(_ store: String) {
        nameError = shopping.renameStore(store, to: renameText).failureMessage(store: store, newName: renameText)
    }
}

/// Tick the items to buy at one store — every item on the list, in one place, instead of a menu per row.
struct AssignStoreSheet: View {
    let store: String
    @Environment(\.shopping) private var shopping

    private var sortedItems: [ShoppingListModel] {
        shopping.items.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        Form {
            Section {
                ForEach(sortedItems) { item in
                    let isAssigned = item.stores.contains(store)
                    Button {
                        shopping.setStore(store, assigned: !isAssigned, forItemIDs: [item.id])
                    } label: {
                        HStack {
                            Text(item.name).adaptiveForegroundColor()
                            Spacer()
                            if isAssigned {
                                Image(systemName: "checkmark")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(AppTheme.accentColor)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isAssigned ? .isSelected : [])
                }
            } footer: {
                Text("Unticked items with no store still show under every store.")
            }
        }
        .scrollContentBackground(.hidden)
        .sheetCloseButton()
        .sheetScaffold("Buy at \(store)")
    }
}
