import SwiftUI

// Pieces of `CookingModeView`, split out so the screen reads as layout + state only.

/// How cooking mode uses the screen. A phone keeps its edge-to-edge layout; a regular-width screen (iPad) gets a
/// readable 760 pt column, larger step text and the step centred, so a tablet on the counter reads from a step away
/// instead of leaving most of the screen empty under one line of text.
struct CookingModeLayout: Equatable {
    let maxContentWidth: CGFloat?
    let stepTextStyle: Font.TextStyle
    let stepIngredientStyle: Font.TextStyle
    /// Centre the step when it fits; it still scrolls when it doesn't.
    let centersStep: Bool
    /// Step 0, "Gather your ingredients": the same scale as the steps, so the first screen isn't the smallest.
    let checklistTitleStyle: Font.TextStyle
    let checklistRowStyle: Font.TextStyle
    let checklistIconStyle: Font.TextStyle

    /// iPad layout only when both size classes are regular: a Plus/Max iPhone held sideways is regular *width* but
    /// compact height, and needs the phone's smaller type to fit a step in ~400 pt.
    init(horizontal: UserInterfaceSizeClass?, vertical: UserInterfaceSizeClass?) {
        let isPad = horizontal == .regular && vertical == .regular
        maxContentWidth = isPad ? 760 : nil
        stepTextStyle = isPad ? .largeTitle : .title2
        stepIngredientStyle = isPad ? .title3 : .body
        centersStep = isPad
        checklistTitleStyle = isPad ? .largeTitle : .title2
        checklistRowStyle = stepIngredientStyle
        checklistIconStyle = isPad ? .title2 : .title3
    }
}

/// How cooking mode moves between steps (owner 2026-11-22: the old 0.3 s spring felt "slightly aggressive"). A
/// step cross-fades in on the calm page spring with a small slide from the side you're heading to; Reduce Motion
/// keeps the cross-fade and drops the slide and the spring.
struct CookingStepMotion: Equatable {
    enum Curve: Equatable {
        /// `.appPage`: critically damped, ≥375 ms.
        case pageSpring
        /// A plain ease in and out over `AppTheme.fadeDuration`.
        case crossFade
    }

    /// Points an arriving step starts from (0 = cross-fade only).
    let slideDistance: CGFloat
    let curve: Curve

    init(reduceMotion: Bool) {
        slideDistance = reduceMotion ? 0 : AppTheme.pageSlideDistance
        curve = reduceMotion ? .crossFade : .pageSpring
    }

    var animation: Animation {
        switch curve {
        case .pageSpring: .appPage
        case .crossFade: .easeInOut(duration: AppTheme.fadeDuration)
        }
    }

    /// Signed x offset an arriving step starts at: Next brings it from the trailing side, Back from the leading.
    func insertionOffset(forward: Bool) -> CGFloat {
        forward ? slideDistance : -slideDistance
    }

    /// The leaving step only fades: SwiftUI removes a view with the transition it last rendered, so a slide on
    /// removal would go the wrong way after a change of direction.
    func transition(forward: Bool) -> AnyTransition {
        .asymmetric(insertion: .opacity.combined(with: .offset(x: insertionOffset(forward: forward))),
                    removal: .opacity)
    }
}

/// Thin bar across the top: how far through the cook you are. It's the one place that says so (no "Step 3 of 8"
/// header), so VoiceOver reads the position from it.
struct CookingProgressBar: View {
    let progress: Double
    let position: String

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(.white.opacity(0.2))
                    .frame(height: 4)
                RoundedRectangle(cornerRadius: 2)
                    .fill(.white.opacity(0.85))
                    .frame(width: geo.size.width * CGFloat(progress), height: 4)
                    .animation(.appGentle, value: progress)
            }
        }
        .frame(height: 4)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue(position)
        .accessibilityIdentifier("cooking.progress")
        .padding(.top, AppTheme.spacing8)
        .padding(.bottom, AppTheme.spacing16)
    }
}

/// First screen of a cook: tap each ingredient off as you gather it.
struct CookingIngredientChecklist: View {
    let recipe: RecipeModel
    @Binding var completed: Set<Int>
    let layout: CookingModeLayout
    @AppStorage(PreferenceKey.measurementSystem.rawValue) private var measurementSystem: MeasurementSystem = .metric

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.spacing8) {
                Text("Gather your ingredients")
                    .font(.system(layout.checklistTitleStyle, weight: .bold))
                    .adaptiveForegroundColor()
                    .padding(.bottom, AppTheme.spacing8)

                ForEach(recipe.ingredients.indices, id: \.self) { i in
                    row(i)
                }
            }
            .padding(.vertical, AppTheme.spacing8)
        }
    }

    private func row(_ i: Int) -> some View {
        let isChecked = completed.contains(i)
        return Button {
            withAnimation(.appSnappy) {
                if isChecked { completed.remove(i) } else { completed.insert(i) }
            }
            HapticManager.shared.selection()
        } label: {
            HStack(spacing: AppTheme.spacing16) {
                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.system(layout.checklistIconStyle))
                    .foregroundStyle(isChecked ? AppTheme.accentColor : .white.opacity(0.6))
                    // A floor, not a fixed width: the icon grows with Dynamic Type instead of spilling into the text.
                    .frame(minWidth: AppTheme.iconSize28)

                Text(IngredientLineText.line(for: recipe.ingredients[i], scaleFactor: recipe.scaleFactor, system: measurementSystem))
                    .font(.system(layout.checklistRowStyle))
                    .adaptiveForegroundColor()
                    .strikethrough(isChecked, color: .secondary)
                    .opacity(isChecked ? 0.5 : 1)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, AppTheme.spacing10)
            .padding(.horizontal, AppTheme.spacing16)
            .background(
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius10)
                    .fill(.white.opacity(isChecked ? 0.05 : 0.1))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Back / Next (or Finish on the last item) along the bottom: Next/Finish is the screen's one large filled button;
/// Back is secondary at the same height (Screen rules 1–2).
struct CookingNavigationRow: View {
    let isFirst: Bool
    let isLast: Bool
    let onBack: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack(spacing: AppTheme.spacing12) {
            if !isFirst {
                PrimaryButton("Back", systemImage: "chevron.left", fillWidth: true, size: .large, variant: .secondary,
                              action: onBack)
                    .accessibilityIdentifier("cooking.back")
            }

            // Label puts its icon first, so Next has none (a leading "›" reads backwards); Finish keeps its tick.
            PrimaryButton(isLast ? "Finish" : "Next", systemImage: isLast ? "checkmark" : nil,
                          fillWidth: true, size: .large, action: onNext)
                .accessibilityIdentifier("cooking.next")
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.top, AppTheme.spacing16)
    }
}

/// Finishing a recipe already cooked today: no Made it sheet to close into (one cook a day), so say so here.
struct CookingFinishedCard: View {
    let recipeName: String
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: AppTheme.spacing20) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(AppTheme.accentColor)
                .accessibilityHidden(true)

            VStack(spacing: AppTheme.spacing8) {
                Text("Nice cooking!")
                    .font(.title.weight(.bold))
                    .adaptiveForegroundColor()
                Text("\(recipeName) is already in today's cooks.")
                    .font(.body)
                    .adaptiveSecondaryForeground()
                    .multilineTextAlignment(.center)
            }

            PrimaryButton("Done", systemImage: "checkmark", fillWidth: true, action: onDone)
                .padding(.top, AppTheme.spacing8)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cooking.finished")
    }
}

/// Under a step: the ingredients it uses, so the cook needn't flip back to the list. Amounts are the recipe's,
/// left off where the step sets its own ("1 tbsp oil", "the remaining oil").
struct CookingStepIngredients: View {
    let uses: [StepIngredientMatcher.Use]
    let ingredients: [Ingredient]
    let scaleFactor: Double
    var lineStyle: Font.TextStyle = .body
    @AppStorage(PreferenceKey.measurementSystem.rawValue) private var measurementSystem: MeasurementSystem = .metric

    /// One line per use: "200 g butter", or just "Oil" when the step gives its own amount.
    static func lines(for uses: [StepIngredientMatcher.Use], in ingredients: [Ingredient], scaleFactor: Double,
                      system: MeasurementSystem) -> [String] {
        uses.compactMap { use in
            guard ingredients.indices.contains(use.index) else { return nil }
            let ingredient = ingredients[use.index]
            return use.stepGivesAmount
                ? IngredientLineText.shown(ingredient, scaleFactor: scaleFactor).displayName
                : IngredientLineText.line(for: ingredient, scaleFactor: scaleFactor, system: system)
        }
    }

    var body: some View {
        let lines = Self.lines(for: uses, in: ingredients, scaleFactor: scaleFactor, system: measurementSystem)
        VStack(alignment: .leading, spacing: AppTheme.spacing8) {
            Text("Ingredients in this step")
                .font(.subheadline.weight(.semibold))
                .adaptiveSecondaryForeground()
            ForEach(lines.indices, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: AppTheme.spacing10) {
                    Circle()
                        .fill(.white.opacity(0.6))
                        .frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                    Text(lines[i])
                        .font(.system(lineStyle))
                        .adaptiveForegroundColor()
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(AppTheme.spacing16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: AppTheme.cornerRadius16).fill(.white.opacity(0.08)))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cooking.stepIngredients")
    }
}
