import SwiftUI

/// Which item's use-by is being changed; carried by `.sheet(item:)` so the sheet never opens on a stale row.
struct UseByRequest: Identifiable, Equatable {
    enum Subject: Equatable {
        case atHome(UUID)
        case tracked(UUID)
    }

    let subject: Subject
    let name: String
    /// The use-by when the sheet opened (nil = none), so the picker starts there.
    let current: UseBy?

    var id: String {
        switch subject {
        case .atHome(let id): "atHome-\(id.uuidString)"
        case .tracked(let id): "tracked-\(id.uuidString)"
        }
    }

    init(row: UseByRow) {
        switch row.subject {
        case .atHome(let item): subject = .atHome(item.id)
        case .tracked(let item): subject = .tracked(item.id)
        }
        name = row.name
        current = row.useBy
    }

    init(subject: Subject, name: String, current: UseBy?) {
        self.subject = subject
        self.name = name
        self.current = current
    }
}

/// Pick the day to use something by, or "No date". Opened by tapping an At home row.
struct UseBySheet: View {
    let request: UseByRequest

    @Environment(\.kitchen) private var kitchen
    @Environment(\.dismiss) private var dismiss
    @State private var day: Date

    init(request: UseByRequest) {
        self.request = request
        let today = Calendar.current.startOfDay(for: Date())
        // A date already past opens on today: the picker starts from today.
        _day = State(initialValue: max(request.current?.day ?? today, today))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AppTheme.spacing16) {
                if request.current?.isEstimate == true {
                    VStack(alignment: .leading, spacing: AppTheme.spacing4) {
                        Text("A guess from how long it usually keeps. Set the date on the pack for a reminder the evening before.")
                            .font(.subheadline)
                        Text("Typical storage times from USDA FoodKeeper")
                            .font(.caption)
                            .accessibilityIdentifier("useBy.credit")
                    }
                    .adaptiveSecondaryForeground()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                DatePicker("Use by", selection: $day, in: Calendar.current.startOfDay(for: Date())..., displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .padding(AppTheme.spacing8)
                    .appCard()
                    .accessibilityIdentifier("useBy.picker")
                NotificationsOffNote(reminder: .useBy)
                PrimaryButton("No date", fillWidth: true, variant: .secondary) { save(nil) }
                    .accessibilityIdentifier("useBy.none")
            }
            .padding(.horizontal, AppTheme.cardHorizontalPadding)
            .padding(.vertical, AppTheme.spacing8)
        }
        // An editor: Cancel and Save in the bar (Screen rule 9).
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save(day) }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("useBy.save")
            }
        }
        .sheetCancelButton()
        .sheetScaffold(request.name)
        .presentationDetents([.large])
    }

    /// By id when saving: a sync or a swipe behind the sheet can change the list.
    private func save(_ date: Date?) {
        switch request.subject {
        case .atHome(let id):
            if let item = kitchen.items.first(where: { $0.id == id }) { kitchen.setUseBy(date, for: item) }
        case .tracked(let id):
            if let item = kitchen.inventoryItems.first(where: { $0.id == id }) { kitchen.setUseBy(date, forTracked: item) }
        }
        dismiss()
    }
}
