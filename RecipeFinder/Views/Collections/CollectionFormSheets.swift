import SwiftUI

/// Sheet for creating a new named, coloured collection.
struct NewCollectionSheet: View {
    let manager: any CollectionManaging
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var selectedColor: CollectionColor = .blue

    var body: some View {
        Form {
            Section("Name") {
                TextField("Collection name", text: $name)
            }

            Section("Colour") {
                colorPicker
            }
        }
        .scrollContentBackground(.hidden)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Create") {
                    manager.createCollection(name: name, color: selectedColor)
                    dismiss()
                }
                .disabled(name.isBlank)
            }
        }
        .sheetCancelButton()
        .sheetScaffold("New collection")
    }

    private var colorPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppTheme.spacing12) {
                ForEach(CollectionColor.allCases) { color in
                    Button {
                        selectedColor = color
                        HapticManager.shared.light()
                    } label: {
                        Circle()
                            .fill(color.swiftUIColor)
                            .frame(width: 32, height: 32)
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        selectedColor == color ? Color.primary : Color.clear,
                                        lineWidth: 2
                                    )
                                    .padding(-3)
                            )
                    }
                    .accessibilityLabel(color.displayName)
                }
            }
            .padding(.vertical, AppTheme.spacing4)
            .padding(.horizontal, AppTheme.spacing16)
        }
        // Remove list-row insets so the trailing inset doesn't clip the last colour swatch.
        .listRowInsets(EdgeInsets())
    }
}

/// Sheet for renaming or recolouring an existing collection.
struct EditCollectionSheet: View {
    let collection: RecipeCollection
    let manager: any CollectionManaging
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var selectedColor: CollectionColor

    init(collection: RecipeCollection, manager: any CollectionManaging) {
        self.collection = collection
        self.manager = manager
        _name = State(initialValue: collection.name)
        _selectedColor = State(initialValue: collection.colorName)
    }

    var body: some View {
        Form {
            Section("Name") {
                TextField("Collection name", text: $name)
            }

            Section("Colour") {
                colorPicker
            }
        }
        .scrollContentBackground(.hidden)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    manager.rename(collection, to: name)
                    manager.recolor(collection, to: selectedColor)
                    dismiss()
                }
                .disabled(name.isBlank)
            }
        }
        .sheetCancelButton()
        .sheetScaffold("Edit Collection")
    }

    private var colorPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppTheme.spacing12) {
                ForEach(CollectionColor.allCases) { color in
                    Button {
                        selectedColor = color
                        HapticManager.shared.light()
                    } label: {
                        Circle()
                            .fill(color.swiftUIColor)
                            .frame(width: 32, height: 32)
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        selectedColor == color ? Color.primary : Color.clear,
                                        lineWidth: 2
                                    )
                                    .padding(-3)
                            )
                    }
                    .accessibilityLabel(color.displayName)
                }
            }
            .padding(.vertical, AppTheme.spacing4)
            .padding(.horizontal, AppTheme.spacing16)
        }
        .listRowInsets(EdgeInsets())
    }
}

extension View {
    /// The one Delete Collection confirmation, shared by the collections grid's long-press and the collection's own
    /// ⋯ menu so both say the same thing. `onDeleted` runs after the delete (the collection's screen closes itself).
    func deleteCollectionAlert(
        _ collection: Binding<RecipeCollection?>,
        manager: any CollectionManaging,
        onDeleted: @escaping () -> Void = {}
    ) -> some View {
        alert("Delete Collection", isPresented: .isPresent(collection)) {
            Button("Delete", role: .destructive) {
                if let c = collection.wrappedValue {
                    manager.delete(c)
                    HapticManager.shared.delete()
                    onDeleted()
                }
                collection.wrappedValue = nil
            }
            Button("Cancel", role: .cancel) { collection.wrappedValue = nil }
        } message: {
            Text("\u{201c}\(collection.wrappedValue?.name ?? "")\u{201d} will be deleted. Your recipes won't be affected.")
        }
    }
}
