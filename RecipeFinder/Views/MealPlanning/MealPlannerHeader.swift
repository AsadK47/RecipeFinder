import SwiftUI

/// Plan's title bar (named like its tab, Screen rule 9). Its ⋯ (Clear past plans) ends the Week / Month row
/// (`PlanWeekBar`), and each day's + adds a meal (owner 2026-12-03: title row = title + You).
struct MealPlannerHeader: View {
    var body: some View {
        ScreenTitleHeader("Plan")
    }
}
