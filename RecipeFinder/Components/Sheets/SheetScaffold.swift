import SwiftUI

/// The app's standard sheet frame in one place: its own navigation stack, the themed background, and the
/// inline transparent bar. Apply it last, after `.toolbar` and friends, so they sit inside the stack.
extension View {
    func sheetScaffold(_ title: LocalizedStringKey) -> some View {
        sheetScaffold(title: Text(title))
    }

    func sheetScaffold<S: StringProtocol>(_ title: S) -> some View {
        sheetScaffold(title: Text(title))
    }

    /// For sheets that show their own heading in the content instead of a bar title.
    func sheetScaffold() -> some View {
        sheetScaffold(title: Text(verbatim: ""))
    }

    private func sheetScaffold(title: Text) -> some View {
        NavigationStack {
            ZStack {
                AppBackground()
                self
            }
            .navigationTitle(title)
            .appNavigationChrome()
        }
    }

    /// Screen rule 9, one way to close: a viewer (or a sheet whose changes apply as you go) closes with ✕ in the bar.
    func sheetCloseButton() -> some View {
        toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                SheetBarCloseButton()
            }
        }
    }

    /// An editor with its own Save / Add / Apply cancels with "Cancel" in the bar's leading spot.
    func sheetCancelButton() -> some View {
        toolbar {
            ToolbarItem(placement: .cancellationAction) {
                SheetCancelButton()
            }
        }
    }
}

/// ✕ for screens that draw their own header instead of a bar (badge cards, shop mode, the add-recipe sheet):
/// a 44 pt frosted circle. `action` runs instead of `dismiss` when the screen closes some other way.
struct SheetCloseButton: View {
    let identifier: String
    let action: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    init(identifier: String = "sheet.close", action: (() -> Void)? = nil) {
        self.identifier = identifier
        self.action = action
    }

    var body: some View {
        Button {
            if let action { action() } else { dismiss() }
        } label: {
            Image(systemName: "xmark")
                .font(.headline)
                .adaptiveForegroundColor()
                .frame(width: 44, height: 44)
                .appCard(in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
        .accessibilityIdentifier(identifier)
    }
}

private struct SheetBarCloseButton: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button { dismiss() } label: {
            Label("Close", systemImage: "xmark")
                .labelStyle(.iconOnly)
        }
        .accessibilityIdentifier("sheet.close")
    }
}

private struct SheetCancelButton: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button("Cancel") { dismiss() }
    }
}
