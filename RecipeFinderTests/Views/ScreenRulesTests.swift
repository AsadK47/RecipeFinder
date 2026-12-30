import Testing
import Foundation
import SwiftUI
@testable import RecipeFinder

/// Scans the app source so Screen rules 7 and 9 (`RecipeFinder/DesignSystem.md`) hold after the next change:
/// calm colour in Settings and aisle icons, sentence case on every screen, and one way to close a sheet.
@Suite("Screen rules in the source")
struct ScreenRulesTests {

    private static let appDir = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("RecipeFinder")

    /// Every screen and shared component, plus the copy they show that lives elsewhere.
    static let sentenceCasePaths = [
        "Views", "Components", "Models/Collection/SmartCollection.swift",
        "Utilities/Managers/NotificationManager.swift",
        "Utilities/Recipe/RecipeDiff.swift", "Utilities/Recipe/RecipeFilterCriteria.swift"
    ]

    /// Legal documents keep their drafted wording (defined terms such as "the Application").
    static let legalDocuments: Set<String> = ["PrivacyPolicyView.swift", "TermsOfServiceView.swift"]

    /// Names that keep their capitals mid-sentence. Recipes and Groceries are also everyday words, so those tabs are phrases below.
    static let properNames: Set<String> = [
        "RecipeFinder", "iCloud", "iOS", "Paprika", "Mela", "CSV", "AI", "Sunday", "Apple", "GitHub", "UK", "I",
        "Me", "Today", "Discover", "Plan", "Settings", "Shop", "Reset", "OK", "URL", "GDPR", "Asad", "Khan",
        "FoodKeeper", "Safari", "Instagram", "TikTok", "Mexican", "Indian", "October", "November", "December"
    ]
    static let properPhrases = ["Privacy Policy", "Terms of Service", "Data Protection Act", "My Cookbook", "BBC Good Food", "Clear all", "At home", "iCloud Drive",
                                "to Recipes", "to Groceries", "Discover, Recipes and Plan"]

    // MARK: - Rule 9: sentence case

    @Test("Titles, buttons and labels are sentence case on every screen")
    func copyIsSentenceCase() throws {
        let literal = try Self.copyLiteral()
        var scanned = 0
        for url in try Self.swiftFiles(in: Self.sentenceCasePaths) where !Self.legalDocuments.contains(url.lastPathComponent) {
            for (number, line) in try Self.codeLines(of: url) {
                for copy in Self.copy(in: line, matching: literal) {
                    scanned += 1
                    let capitals = try Self.midSentenceCapitals(in: copy)
                    #expect(capitals.isEmpty, "\(url.lastPathComponent):\(number) \"\(copy)\" — \(capitals) should be lower case")
                }
            }
        }
        #expect(scanned > 100, "The scan should find the screens' copy")
    }

    @Test("Sentence case: what counts as a capital mid-sentence", arguments: [
        ("Data Management", ["Management"]),
        ("Data management", []),
        ("Sync with iCloud", []),
        ("A Sunday-evening nudge", []),
        ("Saved. Next time it opens here", []),
        ("Search \\(engine.displayName) for a recipe", []),
        ("Read the Privacy Policy", []),
        ("They're in Settings › Legal information", []),
        ("Appearance & Theme", ["Theme"]),
        ("Pre-Prep", ["Pre-Prep"]),
        ("Pre-prep steps", []),
        ("2 Photos", ["Photos"]),
        ("Add Recipes", ["Recipes"]),
        ("Save to Recipes", []),
        ("* Reference intakes for an average adult", [])
    ] as [(String, [String])])
    func midSentenceCapitalsAreFound(copy: String, expected: [String]) throws {
        #expect(try Self.midSentenceCapitals(in: copy) == expected)
    }

    @Test("Sentence case: the copy read from a line of source", arguments: [
        (#"Text("Quick add:")"#, ["Quick add:"]),
        (#".accessibilityLabel(done ? "Cooked today" : "Made it")"#, ["Cooked today", "Made it"]),
        (#"case .prepTime:     "Prep time""#, ["Prep time"]),
        (#"case rating = "Highest rated""#, ["Highest rated"]),
        (#".accessibilityAction(named: "Pin item") { pin() }"#, ["Pin item"]),
        (#"content.title = "Use it tomorrow""#, ["Use it tomorrow"]),
        (#"placeholder: "Store name", text: $name"#, ["Store name"]),
        (#"case .easyRecipes:    return "Easy recipes""#, ["Easy recipes"]),
        (#"expandedSections.contains("Pre-prep")"#, [])
    ])
    func copyIsReadFromSource(line: String, expected: [String]) throws {
        #expect(try Self.copy(in: line, matching: Self.copyLiteral()) == expected)
    }

    // MARK: - Rule 7: calm colour

    @Test("Settings uses the accent and neutrals, not a hue per row")
    func settingsHasNoRainbow() throws {
        let hue = try Regex(#"(?:Color)?\.(red|orange|yellow|green|mint|teal|cyan|blue|indigo|purple|pink|brown)\b"#)
        let perRowColour = try Regex(#"iconColor|SettingsIconTile\([^)]*color:"#)
        var scanned = 0
        for url in try Self.swiftFiles(in: ["Views/Settings", "Components/Settings"]) {
            scanned += 1
            for (number, line) in try Self.codeLines(of: url) {
                // Reset's default theme (`ThemeStore.shared.theme = .teal`) is a theme name, not a colour on screen.
                let colours = line.contains("theme = .") ? [] : line.matches(of: hue).map { String(line[$0.range]) }
                #expect(colours.isEmpty, "\(url.lastPathComponent):\(number) uses \(colours) — use AppTheme.accentColor or a neutral")
                #expect(line.firstMatch(of: perRowColour) == nil, "\(url.lastPathComponent):\(number) gives an icon its own colour")
            }
        }
        #expect(scanned > 10, "The scan should find the Settings screens")
    }

    /// Groceries' aisle headers and Add ingredients drew each aisle in its own hue (green leaf, yellow, red, brown).
    @Test("Aisle icons wear the accent, not a hue per aisle")
    func aisleIconsAreCalm() throws {
        let hue = try Regex(#"(?:Color)?\.(red|orange|yellow|green|mint|teal|cyan|blue|indigo|purple|pink|brown)\b"#)
        var icons = 0
        for url in try Self.swiftFiles(in: [""]) {
            let lines = try Self.codeLines(of: url)
            for (index, (number, line)) in lines.enumerated() {
                #expect(!line.contains("categoryColor("),
                        "\(url.lastPathComponent):\(number) colours an aisle by category — use AppTheme.accentColor")
                guard line.contains("categoryIcon(for:") else { continue }
                // The icon's colour is the next `foregroundStyle` in the modifier chain under it.
                guard let style = lines[(index + 1)...].prefix(4).first(where: { $0.1.contains(".foregroundStyle(") })
                else { continue }
                icons += 1
                #expect(style.1.contains("AppTheme.accentColor") && style.1.firstMatch(of: hue) == nil,
                        "\(url.lastPathComponent):\(style.0) draws an aisle icon off the accent — use AppTheme.accentColor")
            }
        }
        #expect(icons >= 3, "The scan should find the aisle icons (Groceries headers, Add ingredients)")
    }

    /// Add a recipe's four tiles were blue, purple, pink and teal, and a grocery row's recurring pin was orange;
    /// the row's "In kitchen" tag was blue, its Pin swipe orange and search's added ✓ green. Add ingredients'
    /// in-kitchen ✓, a planned meal's ✓ and repeat, and the Recipes import toast's ✓ were bare green/orange; the Made it
    /// sheet's ✓, streak flame and week fork were green, orange and green.
    @Test("Icon sets wear the accent or a neutral, not a hue per icon", arguments: [
        "Views/Import/AddRecipeOption.swift", "Views/Import/ImportView.swift",
        "Views/Shopping/ShoppingListItemRow.swift", "Views/Shopping/GrocerySearchResultsView.swift",
        "Views/Kitchen/AddIngredientSheet.swift", "Views/MealPlanning/MealTimeCard.swift",
        "Views/Recipes/RecipeSearchView+Content.swift", "Views/Recipes/MadeItSheet.swift"
    ])
    func iconSetsAreCalm(path: String) throws {
        // `AppTheme.success` / `.warning` are `.green` / `.orange` under another name (a planned meal's card border).
        let hue = try Regex(#"(?:Color)?\.(red|orange|yellow|green|mint|teal|cyan|blue|indigo|purple|pink|brown)\b|AppTheme\.(success|warning)\b"#)
        for url in try Self.swiftFiles(in: [path]) {
            for (number, line) in try Self.codeLines(of: url) {
                #expect(line.firstMatch(of: hue) == nil, "\(url.lastPathComponent):\(number) gives an icon its own hue")
            }
        }
    }

    /// The accent turns light in Increase Contrast + Dark, where `AppTheme.onAccent` turns black; a white glyph vanishes.
    @Test("A solid accent badge draws its glyph in onAccent")
    func solidAccentBadgesUseOnAccent() throws {
        var badges = 0
        for url in try Self.swiftFiles(in: [""]) where url.lastPathComponent != "IconBadge.swift" {
            let lines = try Self.codeLines(of: url)
            for (index, (number, line)) in lines.enumerated() where line.contains("IconBadge(") {
                let call = lines[index...].prefix(3).map(\.1).joined(separator: " ")
                guard call.contains("tint: AppTheme.accentColor"), call.contains(".solid") else { continue }
                badges += 1
                #expect(call.contains("glyph: AppTheme.onAccent"),
                        "\(url.lastPathComponent):\(number) draws a solid accent badge without glyph: AppTheme.onAccent")
            }
        }
        #expect(badges >= 2, "The scan should find the solid accent badges (Add a recipe, Plan deck)")
    }

    @Test("A recurring grocery's pin is neutral")
    func recurringPinIsCalm() throws {
        let url = try #require(Self.swiftFiles(in: ["Views/Shopping/ShoppingListItemRow.swift"]).first)
        let lines = try Self.codeLines(of: url)
        let pin = try #require(lines.firstIndex { $0.1.contains("\"pin.fill\"") }, "The scan should find the pin")
        let style = try #require(lines[(pin + 1)...].prefix(4).first { $0.1.contains(".foregroundStyle(") })
        #expect(style.1.contains(".secondary"), "ShoppingListItemRow.swift:\(style.0) colours the pin — use .secondary")
    }

    /// With every aisle icon in the accent, the glyph is the only thing telling two aisles apart at a glance
    /// (Dairy & Eggs and Sauces & Condiments were both a drop, told apart by cyan and purple).
    @Test("Each aisle on a list has its own icon", arguments: [
        CategoryClassifier.categoryOrder, CategoryClassifier.kitchenCategories
    ])
    func aisleIconsAreDistinct(aisles: [String]) {
        var seen: [String: String] = [:]
        for aisle in aisles {
            let icon = CategoryClassifier.categoryIcon(for: aisle)
            #expect(seen[icon] == nil, "\(aisle) and \(seen[icon] ?? "") share \(icon)")
            seen[icon] = aisle
        }
    }

    /// Apple reserves its logo symbols for referring to Apple itself (SF Symbols licence), so Fruits wearing
    /// `apple.logo` risks App Review.
    @Test("No aisle wears an Apple-reserved symbol", arguments: [
        CategoryClassifier.categoryOrder, CategoryClassifier.kitchenCategories
    ])
    func aisleIconsAvoidAppleLogo(aisles: [String]) {
        for aisle in aisles {
            let icon = CategoryClassifier.categoryIcon(for: aisle)
            #expect(!icon.hasPrefix("apple"), "\(aisle) uses \(icon)")
        }
    }

    // MARK: - Rule 2: one button style

    /// Accent fills that aren't action buttons: a taste bar, the deck's swipe hint (a label, no tap) and the chosen
    /// theme row's faint tint.
    static let accentFillUses: Set<String> = [
        "PrimaryButton.swift", "TasteFingerprintCard.swift", "PlanDeckView.swift", "AppearanceAndThemeSettingsView.swift"
    ]

    /// An accent capsule or background drawn by hand (`Circle` fills are dots and badges, not buttons).
    static func handRolledAccent() throws -> Regex<AnyRegexOutput> {
        try Regex(#"(?:Capsule\(\)\.fill\(|\.background\()[^)]*AppTheme\.accentColor"#)
    }

    /// Groceries' search Add, the cook timer's Start, Add snack and the photo import sources drew their own accent fill.
    @Test("Accent action buttons are PrimaryButton, not a hand-rolled fill")
    func accentButtonsArePrimaryButton() throws {
        let handRolled = try Self.handRolledAccent()
        var scanned = 0
        for url in try Self.swiftFiles(in: [""]) where !Self.accentFillUses.contains(url.lastPathComponent) {
            scanned += 1
            for (number, line) in try Self.codeLines(of: url) {
                #expect(line.firstMatch(of: handRolled) == nil,
                        "\(url.lastPathComponent):\(number) fills its own accent button — use PrimaryButton / PrimaryButtonLabel")
            }
        }
        #expect(scanned > 100, "The scan should find the app source")
    }

    @Test("The hand-rolled accent pattern is what the scan catches", arguments: [
        (".background(Capsule().fill(AppTheme.accentColor))", true),
        (".background(AppTheme.accentColor)", true),
        (".background(AppTheme.accentColor(for: theme), in: RoundedRectangle(cornerRadius: 16))", true),
        (".background(Circle().fill(AppTheme.accentColor))", false),
        (".foregroundStyle(AppTheme.accentColor)", false)
    ])
    func handRolledAccentPattern(line: String, caught: Bool) throws {
        let handRolled = try Self.handRolledAccent()
        #expect((line.firstMatch(of: handRolled) != nil) == caught)
    }

    // MARK: - Rule 9: one way to close

    /// ✕ closes a viewer through `SheetCloseButton` / `.sheetCloseButton()`; these are other jobs for the glyph.
    static let xmarkCircleUses: Set<String> = [
        "AppSearchField.swift", "FilterChip.swift", "RecipeEmptyStateView.swift", "RecipePhotoManagerSheet.swift",
        "QuickSnackSheet.swift", "RecipePicker.swift"
    ]

    @Test("Every close button is the shared ✕")
    func oneCloseButton() throws {
        var scanned = 0
        for url in try Self.swiftFiles(in: [""]) {
            scanned += 1
            let name = url.lastPathComponent
            for (number, line) in try Self.codeLines(of: url) {
                if line.contains(#"accessibilityLabel("Close")"#) {
                    #expect(name == "SheetScaffold.swift", "\(name):\(number) hand-rolls a close button — use SheetCloseButton")
                }
                if line.contains(#""xmark.circle.fill""#) {
                    #expect(Self.xmarkCircleUses.contains(name), "\(name):\(number) closes with ⓧ — use SheetCloseButton")
                }
                #expect(!line.contains(#"Button("Close")"#) && !line.contains("sheetDismissButton"),
                        "\(name):\(number) — close with .sheetCloseButton(), cancel an editor with .sheetCancelButton()")
            }
        }
        #expect(scanned > 100, "The scan should find the app source")
    }

    /// Owner 2026-12-03: testers took the tab menu's ☰ for Settings. Overflow is Apple's More (•••); Settings lives in You.
    @Test("Tab overflow menus use More (•••), not ☰")
    func overflowIsMore() throws {
        var menus = 0
        // Files that build a tab menu; ≡ elsewhere (a drag handle) is fine.
        for url in try Self.swiftFiles(in: [""])
        where try String(contentsOf: url, encoding: .utf8).contains("CircleMenuButton") {
            let name = url.lastPathComponent
            for (number, line) in try Self.codeLines(of: url) {
                if line.contains("CircleMenuButton(") && !line.contains("struct ") { menus += 1 }
                #expect(!line.contains(#""line.3.horizontal""#),
                        "\(name):\(number) draws ☰ — use ellipsis (More); ☰ reads as navigation or Settings")
            }
        }
        // Groceries' ⋯ and CircleMenuButton's preview (Plan's ⋯ went with Clear past plans, owner 2026-12-07).
        #expect(menus >= 2, "The scan should find the tab menus")
    }

    /// Owner 2026-12-10: Settings is the last tab, not a gear inside a You sheet behind an avatar on every tab.
    @Test("Settings is a tab: no avatar, no gear, Profile opens from it")
    func settingsIsATab() throws {
        var leftovers: [String] = []
        var profiles: [String] = []
        for url in try Self.swiftFiles(in: [""]) {
            let lines = try Self.codeLines(of: url)
            for (index, (number, line)) in lines.enumerated() {
                for gone in ["YouAvatarButton", "openYou", "you.settings.bar", "showSettings = true"] where line.contains(gone) {
                    leftovers.append("\(url.lastPathComponent):\(number) \(gone)")
                }
                // A #Preview's is not a way in.
                let inPreview = index > 0 && lines[index - 1].1.contains("#Preview")
                if line.contains("YouView(") && !inPreview { profiles.append("\(url.lastPathComponent):\(number)") }
            }
        }
        #expect(leftovers.isEmpty, "The You avatar and its gear are gone — found \(leftovers)")
        #expect(profiles.count == 1 && profiles.allSatisfy { $0.hasPrefix("SettingsView.swift:") },
                "Profile should open from one place, the Settings tab's Profile row — found \(profiles)")
    }

    /// Owner 2026-12-10 ("no app that's worth its salt does that"): tab titles are centred, not leading.
    @Test("Tab titles are centred")
    func tabTitlesAreCentred() throws {
        let url = try #require(try Self.swiftFiles(in: ["Components/Layout/ScreenTitleHeader.swift"]).first)
        let code = try Self.codeLines(of: url).map(\.1).joined(separator: "\n")
        #expect(code.contains(".multilineTextAlignment(.center)"), "ScreenTitleHeader should centre its title")
        #expect(code.contains("alignment: .center"), "ScreenTitleHeader should centre its title's frame")
        #expect(!code.contains(".leading"), "ScreenTitleHeader should not align its title leading")
    }

    /// Owner 2026-12-13: Profile went black at night on Apple's grouped colours — every screen wears the app's
    /// background and frosted cards, so no screen can drift onto a system grey/black again.
    @Test("No screen draws Apple's grouped background or grouped cards")
    func noGroupedSurfaces() throws {
        // `.secondarySystemGroupedBackground` stays allowed: it's `AppTheme.solidCard`, `.appCard()` under Reduce Transparency.
        let grouped = try Regex(#"\bgroupedBackground|\bgroupedCard|\.systemGroupedBackground\b"#)
        var scanned = 0
        for url in try Self.swiftFiles(in: ["Views", "Components", "Theme"]) {
            scanned += 1
            for (number, line) in try Self.codeLines(of: url) where line.contains(grouped) {
                Issue.record("\(url.lastPathComponent):\(number) uses a grouped surface — use AppBackground() and .appCard()")
            }
        }
        #expect(scanned > 50, "The scan should find the app's views")
    }

    /// Code dup sweep 2026-11-28: empty states drifted (icon tint, spacing, message colour) when screens copied the
    /// block, so every `*EmptyState*` view draws through the one `EmptyStateView`.
    @Test("Every empty-state view draws through EmptyStateView")
    func oneEmptyState() throws {
        var checked = 0
        for url in try Self.swiftFiles(in: ["Views", "Components"])
        where url.lastPathComponent.contains("EmptyState") && url.lastPathComponent != "EmptyStateView.swift" {
            checked += 1
            let code = try Self.codeLines(of: url).map(\.1).joined(separator: "\n")
            #expect(code.contains(" EmptyStateView("), "\(url.lastPathComponent) copies the empty-state block — use EmptyStateView")
        }
        #expect(checked >= 2, "The scan should find RecipeEmptyStateView and MealPlanEmptyStates")
    }

    @Test("Profile and its pushed screens draw the app background", arguments: [
        "Views/Main/YouView.swift", "Views/Profile/MyCookbookView.swift", "Views/Profile/MilestonesSection.swift"
    ])
    func profileScreensUseAppBackground(path: String) throws {
        let url = try #require(try Self.swiftFiles(in: [path]).first)
        let code = try Self.codeLines(of: url).map(\.1).joined(separator: "\n")
        #expect(code.contains("AppBackground()"), "\(path) should draw AppBackground()")
        #expect(code.contains("appNavigationTitle("), "\(path) should use the app's transparent bar")
        #expect(code.contains("NavigationBarScrollFade()"), "\(path) should fade content under the transparent bar")
    }

    /// Black at night came from a system colour; Profile's screens take every surface from the theme.
    @Test("Profile draws no system colour")
    func profileHasNoSystemColour() throws {
        let system = try Regex(#"Color\((?:uiColor:\s*)?\.system|\.insetGrouped|systemGray"#)
        for url in try Self.swiftFiles(in: ["Views/Profile", "Views/Main/YouView.swift"]) {
            for (number, line) in try Self.codeLines(of: url) where line.contains(system) {
                Issue.record("\(url.lastPathComponent):\(number) draws a system colour — use AppBackground() and .appCard()")
            }
        }
    }

    @Test("A tab menu's default icon is More (•••)")
    func overflowDefaultIsEllipsis() {
        #expect(CircleMenuButton(accessibilityLabel: "More options") { EmptyView() }.icon == "ellipsis")
    }

    // MARK: - SHIP_BAR F10: dates that stay true

    /// Each screen that works out "tonight", the next seven days or a use-by and keeps the answer.
    @Test("A screen that keeps today's answer looks again on return and on a new day", arguments: [
        "Views/Main/DiscoverView.swift", "Views/MealPlanning/MealPlanningView.swift", "Views/MealPlanning/PlanDeckView.swift",
        "Views/Kitchen/KitchenShoppingView.swift",
    ])
    func aScreenKeepingTodayLooksAgain(path: String) throws {
        let url = try #require(try Self.swiftFiles(in: [path]).first)
        #expect(try Self.codeLines(of: url).contains { $0.1.contains(".onReturnOrNewDay") })
    }

    /// A row that asks the clock itself isn't redrawn when only the day changes: SwiftUI redraws it when what it's given does.
    @Test("What a screen says about today is drawn from its last look", arguments: [
        ("Views/Kitchen/KitchenShoppingView+Plan.swift", "today = now"), ("Views/Kitchen/KitchenSectionsView.swift", "now: today)"),
        ("Views/Kitchen/PantryAlertsSectionContent.swift", "now: today)"), ("Views/Shopping/ShoppingSectionsView.swift", "now: today)"),
        ("Views/MealPlanning/MealPlanningView+Sections.swift", "let now = lastToday"),
        ("Views/MealPlanning/MealPlanningView+Actions.swift", "let now = lastToday"),
    ])
    func todayIsDrawnFromTheLastLook(path: String, code: String) throws {
        let url = try #require(try Self.swiftFiles(in: [path]).first)
        #expect(try Self.codeLines(of: url).contains { $0.1.contains(code) })
    }

    /// Groceries' cards are worked out from the plan, so a plan arriving from iCloud while it's open has to redraw them.
    @Test("Groceries looks again when the plan changes under it")
    func groceriesFollowsThePlan() throws {
        let url = try #require(try Self.swiftFiles(in: ["Views/Kitchen/KitchenShoppingView.swift"]).first)
        #expect(try Self.codeLines(of: url).contains {
            $0.1.contains(".onChange(of: mealPlanning.weekShoppingPlans(from: today)) { refreshPlanNeeds() }")
        })
    }

    // MARK: - Settings audit (owner 2026-12-10: every row earns its place)

    /// The Settings tab's root, outside its debug-only rows.
    private static func settingsRootSource() throws -> String {
        let source = try String(contentsOf: appDir.appendingPathComponent("Views/Settings/SettingsView.swift"), encoding: .utf8)
        return source.replacing(try Regex(#"(?s)#if DEBUG.*?#endif"#), with: "")
    }

    @Test("The Settings root lists General, iCloud & data, Support and About, in that order")
    func settingsRootGroups() throws {
        let header = try Regex(#"(?:SettingsSection|SettingsSectionHeader)\(title:\s*"([^"]+)""#)
        let titles = try Self.settingsRootSource().matches(of: header).compactMap { $0.output[1].substring.map(String.init) }
        #expect(titles == ["General", "iCloud & data", "Support", "About"])
    }

    /// Display and Units were screens holding one control each; they're rows on the root now.
    @Test("Units and Keep screen awake are inline on the Settings root")
    func oneControlScreensAreInline() throws {
        let root = try Self.settingsRootSource()
        #expect(root.contains("$keepScreenAwake"), "Keep screen awake should be a switch on the root")
        #expect(root.contains("$measurementSystem"), "Units should be a picker on the root")
    }

    /// Legal information was a screen in front of two documents; the About group opens them in one tap now.
    @Test("The Settings root opens the Privacy Policy and Terms of Service")
    func legalDocumentsAreOnTheRoot() throws {
        let root = try Self.settingsRootSource()
        // Both the sheet and a row that raises it: a sheet nobody can open would still pass a sheet-only check.
        #expect(root.contains("PrivacyPolicyView()") && root.contains("showPrivacyPolicy = true"),
                "Privacy Policy should open from a row on the Settings root")
        #expect(root.contains("TermsOfServiceView()") && root.contains("showTermsOfService = true"),
                "Terms of Service should open from a row on the Settings root")
    }

    /// The AI import card reports what this iPhone can do — a fact about the app, not a setting.
    @Test("AI recipe import status lives in About, not another settings screen")
    func importStatusIsInAbout() throws {
        let screens = try Self.swiftFiles(in: ["Views/Settings/Screens"])
        let holders = try screens.filter {
            try String(contentsOf: $0, encoding: .utf8).contains("OnDeviceRecipeImport.currentStatus()")
        }
        #expect(holders.map(\.lastPathComponent) == ["AboutView.swift"])
    }

    /// Data management was one long screen of five unrelated jobs; each is its own row on the root now, and the
    /// one-switch job (Ask before deleting) is a switch right there.
    @Test("iCloud & data lists iCloud sync, Backup, Import, Ask before deleting and Reset on the root")
    func dataRowsAreOnTheRoot() throws {
        let root = try Self.settingsRootSource()
        for destination in ["ICloudSyncSettingsView()", "BackupSettingsView()", "OtherAppImportSection(isPrimary: true)",
                            "ResetSettingsView()"] {
            #expect(root.contains(destination), "The root should open \(destination)")
        }
        // SyncPreference writes through LocalStore, which prefixes every key: a bare key would read nil forever.
        #expect(root.contains("@AppStorage(LocalStore.keyPrefix + SyncPreference.wantedKey)"),
                "The iCloud sync row should read the switch where SyncPreference stores it")
        // The switch is "ask", the key is "skip": only the negated binding is right ($skip would invert it).
        #expect(root.contains("set: { skipDeleteConfirmation = !$0 }") && !root.contains("$skipDeleteConfirmation"),
                "Ask before deleting recipes should be a switch on the root, on when the cook is asked")
        #expect(root.contains("SettingsCard { dataRows }"), "The data rows should be placed on the root")
        #expect(root.contains("SyncStatus(") && root.contains(".shortTitle"),
                "The iCloud sync row should say what sync is doing, not just the switch")
    }

    /// Reset erases data: its screen holds Reset alone, so Backup's buttons never sit beside it.
    @Test("Reset and Backup are separate screens")
    func resetStandsAlone() throws {
        let screens = Self.appDir.appendingPathComponent("Views/Settings/Screens")
        let reset = try String(contentsOf: screens.appendingPathComponent("ResetSettingsView.swift"), encoding: .utf8)
        let backup = try String(contentsOf: screens.appendingPathComponent("BackupSettingsView.swift"), encoding: .utf8)
        #expect(!reset.contains("BackupService") && !reset.contains("ICloudSyncSettingsView") && !reset.contains("OtherAppImportSection"))
        #expect(backup.contains("BackupService().exportData()") && !backup.contains("deleteAllRecipes"))
        // Reset wipes every synced device: its button only raises the confirmation; the alert holds the red Reset.
        #expect(reset.contains("showingResetAlert = true") && reset.contains(#"Button("Reset", role: .destructive)"#))
        let button = try #require(reset.firstRange(of: #"PrimaryButton("Reset to default""#))
        let buttonCall = reset[button.lowerBound...].prefix(400)
        #expect(!buttonCall.contains("resetToDefault()"), "Reset to default should ask first, not reset on tap")
        // Asked for after the wipe (which would clear it) and before the load that reads it; without it a pass still
        // running could record the bundle as offered and leave the library empty.
        let wipe = try #require(reset.firstRange(of: "LocalStore.shared.clearAll("))
        let fullSeed = try #require(reset.firstRange(of: "RecipeStore.requestFullSeed(in: .shared)"))
        // Erased: the recipes on screen go too. Not erased (the store wouldn't delete): they stay.
        for call in ["if recipesErased { recipeStore.loadAfterErase() }", "recipeStore.load()"] {
            let load = try #require(reset.firstRange(of: call))
            #expect(wipe.lowerBound < fullSeed.lowerBound && fullSeed.lowerBound < load.lowerBound,
                    "Reset should wipe, ask for a full seed, then load")
        }
    }

    @Test("About links the open-source licence")
    func licenceIsTappable() throws {
        let about = try String(contentsOf: Self.appDir.appendingPathComponent("Views/Settings/Screens/AboutView.swift"),
                               encoding: .utf8)
        #expect(about.contains("https://www.gnu.org/licenses/agpl-3.0.html"))
        #expect(about.contains("Link("))
    }

    @Test("Only Help & support opens the support email")
    func supportEmailHasOneHome() throws {
        let files = try Self.swiftFiles(in: ["Views", "Components"]).filter {
            try String(contentsOf: $0, encoding: .utf8).contains("mailto:")
        }
        #expect(files.map(\.lastPathComponent) == ["HelpView.swift"])
    }

    @Test("Removed settings screens are gone from the app", arguments: [
        "PartyTimeView", "DisplaySettingsView", "UnitsSettingsView", "PrivacySettingsView", "Party Time",
        "Units & measurements", "Settings › Display", "LegalInformationView", "LegalContactCard", "ComplianceBadge",
        "LegalDocRow", "Legal information", "DataManagementSettingsView", "Data management"
    ])
    func removedSettingsScreensAreGone(name: String) throws {
        for url in try Self.swiftFiles(in: [""]) {
            let source = try String(contentsOf: url, encoding: .utf8)
            #expect(!source.contains(name), "\(url.lastPathComponent) still mentions \(name)")
        }
    }

    /// Recipes shows its two behind its own check, so they are left out (`RecipeSearchView.recipeContentArea`).
    @Test("A screen that says it has no recipes first knows the library was read")
    func noRecipesIsSaidOfAReadLibrary() throws {
        let checked: Set = ["RecipeSearchView+Content.swift", "RecipeEmptyStateView.swift"]
        let saying = try Self.swiftFiles(in: ["Views"]).filter { url in
            try !checked.contains(url.lastPathComponent)
                && Self.codeLines(of: url).contains { $0.1.contains("\"No recipes") }
        }
        #expect(!saying.isEmpty)
        for url in saying {
            let source = try String(contentsOf: url, encoding: .utf8)
            #expect(source.contains("LibraryContent("), "\(url.lastPathComponent) calls an unread library empty")
        }
    }

    @Test("Pull to refresh says when it fails: every screen uses refreshesLibrary()")
    func pullToRefreshSaysWhenItFails() throws {
        let bare = try Self.swiftFiles(in: ["Views", "Components"])
            .filter { try Self.codeLines(of: $0).contains { $0.1.contains(".refreshable") } }
            .map(\.lastPathComponent)
        #expect(bare == ["UnreadLibraryView.swift"])
    }

    // MARK: - Helpers

    /// Copy a cook sees or hears. The closing quote isn't consumed, so both answers of a `? "a" : "b"` are read.
    static func copyLiteral() throws -> Regex<AnyRegexOutput> {
        try Regex(
            #"(?:title:\s*|actionTitle:\s*|SettingsScreen\(|SettingsSectionHeader\(title:\s*|appNavigationTitle\(|navigationTitle\(|Button\(|Label\(|PrimaryButton\(|Text\(|Toggle\(|sheetScaffold\(|errorAlert\(|alert\(|WizardField\(|TextField\(|FilterChip\(label:\s*|confirmationDialog\(|accessibilityLabel\(|\?\s+|"\s+:\s+|accessibilityHint\(|accessibilityAction\(named:\s*|accessibilityValue\(|Announcement\(|placeholder:\s*|actionLabel:\s*|content\.title = |return\s+|Menu\(|Section\(|Picker\(|emptyPrompt:\s*|template:\s*|case [^"]*[:=]\s+)"((?:[^"\\]|\\.)*)(?=")"#
        )
    }

    static func copy(in line: String, matching literal: Regex<AnyRegexOutput>) -> [String] {
        line.matches(of: literal).compactMap { $0.output[1].substring.map(String.init) }
    }

    /// Words after a clause's first that start with a capital and aren't a name. Interpolations and named phrases
    /// are blanked first; a clause starts after ". ", ": ", "; ", " — ", " · ", " → ", " › ", " / " or "(".
    static func midSentenceCapitals(in copy: String) throws -> [String] {
        var text = copy.replacing(try Regex(#"\\\([^)]*\)"#), with: "x")
        for phrase in properPhrases { text = text.replacing(phrase, with: "x") }
        let clauses = text.split(separator: try Regex(#"[.!?:;]\s+|\s+[—·–→›>/]\s+|\("#))
        let trim = CharacterSet(charactersIn: "(),.\"'!?:;…")
        return clauses.flatMap { clause in
            // A bullet or footnote mark isn't the clause's first word.
            let words = clause.split(separator: " ").map { String($0).trimmingCharacters(in: trim) }
                .filter { $0.contains { $0.isLetter || $0.isNumber } }
            return words.enumerated().compactMap { index, word -> String? in
                // The word that opens a clause keeps its capital; what follows its hyphen doesn't ("Pre-prep").
                let parts = word.split(separator: "-").map(String.init).dropFirst(index == 0 ? 1 : 0)
                let isCapital = parts.contains { part in
                    guard let first = part.first else { return false }
                    return first.isUppercase && part != part.uppercased() && !properNames.contains(part)
                }
                return isCapital ? word : nil
            }
        }
    }

    private static func swiftFiles(in paths: [String]) throws -> [URL] {
        try paths.flatMap { path -> [URL] in
            let url = path.isEmpty ? appDir : appDir.appendingPathComponent(path)
            if url.pathExtension == "swift" { return [url] }
            let files = try #require(FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil))
            return files.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        }
    }

    /// Numbered lines that aren't comments.
    private static func codeLines(of url: URL) throws -> [(Int, String)] {
        try String(contentsOf: url, encoding: .utf8)
            .components(separatedBy: .newlines)
            .enumerated()
            .map { ($0.offset + 1, $0.element) }
            .filter { !$0.1.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
    }
}
