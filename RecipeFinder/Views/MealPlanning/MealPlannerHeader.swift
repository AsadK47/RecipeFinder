import SwiftUI

/// Plan's title bar (named like its tab, Screen rule 9) with overflow menu; menu actions delegated via closures.
struct MealPlannerHeader: View {
    let onAddMeal: () -> Void
    let onClearOldPlans: () -> Void

    var body: some View {
        ScreenTitleHeader("Plan") {
            CircleMenuButton(accessibilityLabel: "More options") {
                Button(action: onAddMeal) {
                    Label("Add meal", systemImage: "plus.circle")
                }

                Divider()

                Button(role: .destructive, action: onClearOldPlans) {
                    Label("Clear past plans", systemImage: "trash")
                }
            }
        }
    }
}
