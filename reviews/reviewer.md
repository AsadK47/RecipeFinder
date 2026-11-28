# Review — agent/design-groceries (aa38308 red tests, 5521eda change)

Reviewer A, read-only, 2026-11-28. Diff: `git diff origin/main...origin/agent/design-groceries`. No compiler here; every
finding below is from reading the code. **No blocking compile error or broken UI test found.** Brief items all present.

## Findings (most severe first)

1. **Shop pill tap target < 44 pt — Screen rule 2.** `RecipeFinder/Views/Kitchen/KitchenShoppingView.swift:266`
   (`PrimaryButton("Shop", … fillHeight: true, size: .compact …)`), severity **medium (regression)**.
   Evidence: the pill takes the segmented control's height (~32 pt) via the row's `.fixedSize(vertical:)`; its hit area is
   the label + `Capsule` background, so ~32 pt tall. The old full-width "I'm in the shop" was regular (≥44). The list's main
   job is now the smallest target on screen. Fix: keep the 32 pt look but pad the hit area, e.g.
   `.contentShape(Rectangle().inset(by: -6))` on the label / `.frame(minHeight: 44)` around it (as the tick button does).

2. **Amount sheet: VoiceOver never hears the amount.** `RecipeFinder/Views/Shopping/ShoppingAmountSheet.swift:34`,
   severity **medium (a11y)**, PLAUSIBLE. Evidence: `.accessibilityLabel("Amount")` replaces the Stepper's label (the Text
   that holds "200 g"); nothing sets `.accessibilityValue`, so incrementing announces "Amount" with no number. Brief says
   VoiceOver labels are kept. Fix: add `.accessibilityValue(<the same amount text>)`.

3. **Amount sheet writes through a render-time index.** `ShoppingAmountSheet.swift:21-24`, severity **low**.
   Evidence: `index` is computed in `body` and captured in the Binding's `set`; `updateQuantity(at: index, …)` runs on the
   next tap. If `shopping.items` is reordered/shrunk between render and tap (iCloud merge, another row deleted by swipe
   behind the sheet's 200 pt detent), the step lands on another item, or the manager's index guard drops it. Fix: look the
   index up by `itemID` inside `set`.

4. **Each To buy row is two VoiceOver stops that both say the name.** `RecipeFinder/Views/Shopping/ShoppingListItemRow.swift:79`
   (tick `.accessibilityLabel(item.name)`) and `:86` (name `Text`), severity **low (a11y)**. Evidence: tick button is now
   labelled with the name, and the name Text is still its own element; the "Change amount" custom action sits only on the
   Text (and amount), not on the tick element VoiceOver lands on first. Fix: give the tick button the
   `accessibilityAction(named: "Change amount", …)` too, and hide the name Text from a11y — but keep the
   `groceries.row.name` identifier reachable (the UI test at `RecipeFinderScreenshotTests.swift:1253` queries it), e.g.
   move the identifier to the tick button and update that query.

5. **Segmented control width jumps when switching modes.** `KitchenShoppingView.swift:256-275`, severity **low (Screen rule 9)**.
   Evidence: `offersShopMode` requires `mode == .toBuy`, so tapping "At home" removes the pill and the segmented control
   re-lays out wider under the finger (also when the last item is ticked). Consider reserving the space (hidden/disabled
   pill) or accept and note in DECISIONS.

6. **Pill and segmented control can disagree in height at large Dynamic Type.** `PrimaryButton.swift:47` +
   `KitchenShoppingView.swift:276`, severity **nit**. Evidence: `.fixedSize(vertical:)` uses the taller ideal height; at
   accessibility sizes the caption label outgrows the (fixed-height) segmented control, so the pill becomes the taller one.
   Brief asks "at its height". Clamp with `.lineLimit(1)` + `dynamicTypeSize(...DynamicTypeSize.xxxLarge)` or accept.

7. **New copy not in sentence case — Screen rule 9.** `ShoppingListItemRow.swift:150` "Change Amount…" vs the a11y action
   "Change amount" on `:89`. Severity **nit**. Neighbours ("Change Category", "More Categories") are already title case
   (pre-existing), so either fix the menu as a set or match the action label to the menu.

8. **VoiceOver header for At home aisles reads the parenthesised count.** `RecipeFinder/Views/Shopping/GroceryCategoryHeader.swift:35-38`,
   severity **nit**. Evidence: `spokenCount` is nil at home, so the new `.accessibilityLabel` is "Produce, (3)". Pass
   `spokenCount: "3 items"` from `KitchenSectionsView.swift:35`.

9. **Pre-existing, not introduced here (record only):** row ⋯ is 18×36 pt (`ShoppingListItemRow.swift:199`, rule 2);
   pin icon orange and "In kitchen" blue on rows, category icons multi-colour (rule 7); "Use soon" low-stock rows have no
   swipe/menu action (same as old Pantry Alerts).

## Checked and OK
- Swift: `switch contextCard { case .fromPlan?: … case nil: EmptyView() }` inside `List`/`ScrollView` builders is valid;
  `contextCard == .fromPlan` compares `Optional<ContextCard>` (Equatable) fine; `GroceryCategoryHeader` memberwise init
  order `category, count, collapsed, spokenCount, systemImage` matches both call sites (defaulted optionals omitted);
  `accessibilityAction(named:_:)` string-literal overload exists; `let item = …` inside `if let` in a ViewBuilder is fine;
  `PrimaryButton(fillHeight:)` added with a default, all callers labelled.
- Callers updated: no remaining `onQuantityChange`, `onAddMore`, `atHomeCount`; `ShopTrip.amount(_:)` only used by the row
  and sheet (shop mode/totals use the private overload), so hiding a lone "1" doesn't leak elsewhere.
- `ForEach(expired + expiringSoon)`: buckets are disjoint (`days < 0` vs `0...3`), no duplicate IDs; `lowStockOnly`
  filters both out (`PantryAlertsCategorisationTests`).
- `.sheet(item:)` with an `Identifiable` request (UX checklist), `.sheetScaffold` + `.sheetDismissButton()` → "Done",
  which the new UI step taps. pbxproj has all four entries for `ShoppingAmountSheet.swift`.
- UI tests: `groceries.shopMode` identifier kept; `To buy`/`At home` still segment buttons; stillGot test now dismisses
  the plan card first ("Not now"), matching the one-card rule. No UI test queried "Pantry Alerts", "Add More",
  "I'm in the shop" or the old stepper.
- Unit tests match the brief: one card, plan first; progress from first tick; no "(1/1)"; "2 of 3 left" / "All done".
- Brief: Add More + "N ingredients" row removed; ⋯ keeps Quick Add + Clear (duplicate Add Ingredient gone); "Use soon"
  uses the shared header, no warning icon/count, neutral status words; Not now equal width.
