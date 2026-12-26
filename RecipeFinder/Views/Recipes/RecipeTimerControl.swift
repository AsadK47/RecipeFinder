import SwiftUI

/// The recipe page's timer, beside its steps: Start from the cook time (or a few common lengths when there's none),
/// then a live row with Pause / +1 min / Stop. It runs on the same `CookingTimers` as the step timers, so the same
/// timer shows as a pill in cooking mode — one timer home.
struct RecipeTimerControl: View {
    let recipeID: UUID
    let recipeName: String
    /// The recipe's cook time as written ("30 minutes"); 0 parsed minutes means "offer common lengths".
    let cookingTime: String
    @Environment(\.cookingTimers) private var cookingTimers

    private var key: String { CookingTimers.recipeKey(recipeID: recipeID) }

    var body: some View {
        if let timer = CookingTimerBoard.pill(cookingTimers.timers, forKey: key) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                activeRow(timer, now: context.date)
            }
        } else {
            startControl
        }
    }

    private func activeRow(_ timer: CookingTimerBoard.Timer, now: Date) -> some View {
        CookingTimerMenu(timer: timer, now: now) { left in
            rowLabel(
                icon: CookingTimerMenu<EmptyView>.icon(timer, left: left),
                text: left == 0 ? "Done" : DurationFormatter.clock(seconds: left),
                monospaced: left > 0
            )
        }
        // The pills buzz in cooking mode; here too, in case the alert is off or not allowed.
        .onChange(of: timer.isDone(at: now)) { _, done in
            if done { HapticManager.shared.celebrate() }
        }
    }

    @ViewBuilder
    private var startControl: some View {
        let minutes = TimeExtractor.extractMinutes(from: cookingTime)
        if minutes > 0 {
            Button { start(minutes: minutes) } label: {
                rowLabel(icon: "timer", text: RecipeDetailCopy.timerStartTitle(minutes: minutes), monospaced: false)
            }
            .buttonStyle(.plain)
            .accessibilityHint(RecipeDetailCopy.timerStartHint(minutes: minutes))
        } else {
            Menu {
                ForEach(RecipeDetailCopy.timerPresets, id: \.self) { preset in
                    Button(RecipeDetailCopy.presetTitle(minutes: preset)) { start(minutes: preset) }
                }
            } label: {
                rowLabel(icon: "timer", text: RecipeDetailCopy.timerStartTitle(minutes: 0), monospaced: false)
            }
            .accessibilityHint(RecipeDetailCopy.timerStartHint(minutes: 0))
        }
    }

    private func start(minutes: Int) {
        HapticManager.shared.light()
        withAnimation(.appSnappy) {
            _ = cookingTimers.start(name: CookingTimerName.recipe(recipeName), minutes: minutes, key: key)
        }
    }

    private func rowLabel(icon: String, text: String, monospaced: Bool) -> some View {
        HStack(spacing: AppTheme.spacing8) {
            Image(systemName: icon)
                .font(.subheadline)
            Text(text)
                .font(monospaced ? .system(.subheadline, design: .monospaced).weight(.semibold) : .subheadline.weight(.medium))
            Spacer(minLength: 0)
        }
        .adaptiveForegroundColor()
        .padding(.horizontal, AppTheme.spacing12)
        .padding(.vertical, AppTheme.spacing10)
        .frame(maxWidth: .infinity, minHeight: AppTheme.height44, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: AppTheme.cornerRadius8)
                .fill(AppTheme.adaptive(light: Color.black.opacity(AppTheme.dividerOpacity), dark: Color.white.opacity(AppTheme.overlayLightOpacity)))
        )
    }
}
