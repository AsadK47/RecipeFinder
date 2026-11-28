# Challenger — design pass (2) Groceries (`agent/design-groceries`, 5521eda)

Read-only review of `git diff origin/main...origin/agent/design-groceries`. CI "Build & Test" runs 46173726647 /
46173250971 were still pending/in progress at review time, so **no compile evidence yet**; nightly UI tests not run.

## Findings (most severe first)

1. **Copy now names a button that's gone — Privacy Policy + Settings (important, fix-without-asking class).**
   `RecipeFinder/Views/Settings/Legal/PrivacyPolicyView.swift:63,68` ("learned from your ticks in I'm in the shop",
   "the aisle order learned in I'm in the shop") and `Views/Settings/Screens/DisplaySettingsView.swift:35` ("Cooking
   mode and I'm in the shop keep the screen on"). Evidence: the only entry point is now `PrimaryButton("Shop", …)`
   (`KitchenShoppingView.swift` modePicker) and shop mode's own title is "In the shop"/"In <store>"
   (`ShopModeView.swift:72`). A cook can't find "I'm in the shop" anywhere. Fix: say "shop mode" (or "Shop") in all
   three; Privacy edit needs the two-reviewer rule; update CHANGELOG/website copy if it names the button.

2. **Add Ingredient's browse-by-category is unreachable once the kitchen has anything (important).**
   `KitchenShoppingView.swift` kitchenMenu drops `Button { showAddIngredient = true }`; `KitchenAtHomeView.swift:25`
   keeps it only in the empty state. WORK.md says "the header field searches the same FoodsList … Quick Add covers
   browsing" — premise is wrong: `QuickAddSheetView` is a fixed `QuickAddItems.items` grid, while
   `AddIngredientSheet.swift:3,65-77` browses `FoodsList.getFoods(forCategory:)` per category. A cook stocking the
   kitchen after the first item ("what dairy do I have?") loses the only browse path. Fix: keep "Add Ingredient" in ⋯
   (rule 3 allows rare options one tap deeper, menu ≤ 7), or fold category browsing into Quick Add — not delete it.

3. **Changing an amount in the shop went from 1 tap to 3, and big amounts are still ±1 (medium).**
   `ShoppingListItemRow.swift` name/amount `onTapGesture(perform: onEditAmount)` → `ShoppingAmountSheet` (Stepper
   ±1, `in: 1...999`) → Done. "2 → 3 lemons" was one tap on the row; now tap, +, Done. For "200 g → 500 g" it's 300
   taps (pre-existing, but the new sheet was the chance to fix it). Fix: add a number field (or step by unit:
   ×50 g / ×100 ml) in the sheet, and consider a swipe/long-press "+1" on the row. Not a blocker for the design pass.

4. **Amount sheet is fixed at 200 pt (medium, Operations: largest text).**
   `ShoppingAmountSheet.swift:44` `.presentationDetents([.height(200)])` holds a nav bar + `.title3` stepper in a
   padded card. At AX3–AX5 Dynamic Type the stepper wraps/clips and the sheet can't grow. Fix:
   `[.height(200), .medium]` or measure content; screenshot it at AX5.

5. **Still got is hidden while the plan card is up, even if the cook goes straight to Shop (medium, caveated).**
   `GroceriesMode.contextCard` (`GroceriesMode.swift:76`) returns `.fromPlan` whenever the plan needs more; Still got
   only shows after Add or Not now. A cook who taps Shop with the card ignored never sees "Still got the coriander?"
   — the one question that stops a wasted or missed buy. Owner-approved reversal of slice 4, so not a blocker; but
   either keep Still got reachable (e.g. folded into the plan card as "and check: coriander?") or ask it on Shop tap.
   Tests: `showsOneContextCardPlanFirst` pins the order; nothing checks that Still got is ever reached without Not now.

6. **UI-test queries — likely fine, two to watch on the nightly (low, PLAUSIBLE).**
   - `RecipeFinderSheetPresentationUITests.swift:161` `removeRow` uses `app.staticTexts[name]`; the name `Text` now
     carries `.accessibilityIdentifier("groceries.row.name")` + an `accessibilityAction`. XCTest's subscript matches
     label as well as identifier, so it should still resolve, but this is the first time these rows have an id —
     confirm on the nightly shard. Also the tick button now has `accessibilityLabel(item.name)`, so
     `app.buttons[name]`-style queries would now hit the tick (none exist today).
   - `testCaptureTodayUseSoon` (`RecipeFinderScreenshotTests.swift:660`) finds "Spinach" via `label CONTAINS` inside
     `groceries.atHome`; the new Use soon row is a plain `Text(item.name)`, so OK — unless `kitchenCollapsed` ever
     persists "Use soon" (it's `@State` today; keep it that way).
   - `groceries.shopMode` is still a `PrimaryButton` (a button) and only shows while not searching and something is
     unticked — `testZZZZGroceriesFromPlan` reaches it after Add, so OK. The new amount-sheet step taps
     `navigationBars.buttons["Done"].firstMatch` — the sheet uses `sheetDismissButton()` ("Done"), OK.

7. **Shop pill is ~32 pt tall (nit, rule 2).** `KitchenShoppingView.swift` modePicker: `fillHeight` + row
   `.fixedSize(vertical:)` sizes the pill to the segmented control (~32 pt). Rule 2 says compact is 32 pt *and* every
   target ≥ 44×44 — the rule contradicts itself; pad the hit area (`contentShape(Rectangle().inset(by: -6))`) as the
   "In kitchen" tag does. At AX sizes `fixedSize(horizontal: true)` on "Shop" also squeezes "At home" in the picker.

8. **VoiceOver reads each row name twice (nit).** `ShoppingListItemRow.swift`: tick button `accessibilityLabel(item.name)`
   + the name `Text`. Consider `.accessibilityElement(children: .combine)` on the row with the tick as the default
   action and "Change amount" as a named action.

9. **Use soon rows look like `KitchenItemRow` but have no ⋯ (nit, rule 9).** `PantryAlertsSectionContent.swift` row
   copies the card look; aisle rows below have a menu, these don't, and low-stock rows have no swipe-delete either
   (pre-existing). Either give them the same menu or keep them visibly different.

## Key assumptions
| Assumption | Rating |
|---|---|
| Header field + Quick Add replace Add Ingredient | **unsupported** — Quick Add is a fixed grid (#2) |
| Cooks rarely change amounts in the aisle | caveated — true in shop mode (no edit there); not on To buy (#3) |
| One card at a time beats two | caveated — loses Still got for cooks who skip the card (#5) |
| Hiding a lone "1" loses nothing | solid — `ShopTrip.amount` is only used by the To buy row and the sheet (shows "1") |
| Removing "N ingredients"/Add More is safe | solid — header field adds; `atHomeCount` had no other caller |

## Premortem (three months on, a cook)
1. "I can't find how to add cheese by browsing" (#2) — no test would catch it.
2. "The privacy page talks about a button I don't have" (#1) — no test; caught only by reading copy.
3. "Changing 200 g of mince is painful" (#3) — no test; screenshots don't show it.

## Simplify / Chesterton's fence
- `atHomeCount` (DECISIONS "Kitchen you can find slice 2", line ~566) existed so the count matched the rows; the row
  is gone, so deleting it is right.
- ⋯ Add Ingredient existed as the browse path (`AddIngredientSheet` doc comment); its reason still holds → keep (#2).
- `.padding(.top, -6)` on the List was removed with the button move; check shot 58 for a new gap.

## Would the tests notice?
- `ShoppingAmountSheet` `set:` writing to the wrong index / not saving → **no test** (UI test only opens and closes
  the sheet). Add: tap +, assert the row's amount text changes.
- `offersShopMode` inverted (`!$0.isChecked` → `$0.isChecked`) → only the nightly UI test.
- Use soon dropping low-stock items or the header collapse not hiding rows → **no test**.
- `remainingLabel` wired wrongly (VoiceOver) → unit test covers the function, nothing covers the wiring.
- Context-card order / progress-after-first-tick / "(1/1)" hidden → covered by new unit tests.

## Swift 6 compile risk (low)
Memberwise inits line up (`GroceryCategoryHeader(category:count:collapsed:spokenCount:systemImage:)`,
`PrimaryButton` param order, `PantryAlertsSectionContent(manager:collapsed:)`); all old callers of
`KitchenSectionsView(onAddMore:)`, `onQuantityChange`, `atHomeCount` are gone. `Binding(get:set:)` capturing the
`@Environment(\.shopping)` existential has prior art (`ICloudSyncSection.swift:25`). `switch` with `case nil:` inside
`List`/`ScrollView` builders is fine. Wait for run 46173726647 before landing.
