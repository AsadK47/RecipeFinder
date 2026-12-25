# App Store listing — draft for owner approval (owner #31, Launch kit)

Status: **draft, waiting for the owner's OK at LAUNCH gate 4.** Paste each block into App Store Connect as written.
Limits, copy rules and other apps' names are checked by `python3 tools/app-store-check.py` (Script tests run it on
every change to this file); edit a block, re-run it. Before submitting, import one Instagram reel and one TikTok
from a device; if either fails, say "your browser or social apps" instead of naming them.
Every feature claim was checked against the code on 2026-12-13 (evidence column below). Change a claim here in the
same commit as the feature it describes.

## Text fields

<!-- field: name max=30 -->
```text
RecipeFinder: Dinner, Sorted
```

<!-- field: subtitle max=30 -->
```text
Save, plan, shop and cook
```

<!-- field: promotional max=170 -->
```text
Paste a recipe link and get a clean recipe with its picture. Plan your week, fill your grocery list from it in one tap and cook step by step with big, clear text.
```

<!-- field: keywords max=100 -->
```text
recipe,recipes,meal,planner,shopping,grocery,list,cookbook,organiser,pantry,kitchen,allergy,vegan
```

<!-- field: description max=4000 -->
```text
Dinner, sorted. RecipeFinder helps you find something you'll love, plan your week, get what you need and cook it well, with your kitchen kept private on your iPhone and iPad.

BRING IN ANY RECIPE
• Paste a link and RecipeFinder reads the recipe straight from the page: ingredients, steps, times and picture, tidied and ready to cook
• Share a recipe from Safari, Instagram, TikTok or any app with the share sheet
• Scan cookbook pages, handwritten cards and screenshots, or open a PDF, all read on your device
• Search the web inside the app and bring in the recipe you're looking at with a tap of Import
• Move your collection over from other recipe apps or a CSV file

DISCOVER WHAT TO COOK
• 300+ starter recipes in an endless picture feed, so there's something good to cook from the first day
• Tell it how you eat (vegetarian, vegan, pescatarian, gluten-free, dairy-free, the 14 UK and EU allergens and foods you'd rather skip) and suggestions follow your choices
• Each recipe shows the allergens found in its ingredients, so you can check at a glance (always check labels too)

PLAN YOUR WEEK
• A week calendar with tonight up front: add any recipe to any of the next 14 days in two taps
• Plan my week deals you recipe cards to swipe through until the week is full
• Meal reminders, so dinner is decided before you're hungry

SHOP IN ONE PASS
• Add everything your week's plan needs to your grocery list in one tap, sorted by aisle
• Shop mode learns the order you walk the aisles
• At home keeps track of what you have, with a use-by guess for fresh food

COOK WITH CONFIDENCE
• Cooking mode shows one step at a time in large, clear text and keeps the screen on
• Step timers keep running in the background and tell you when they're done
• Scale servings and switch between metric and imperial
• Missing amounts? Apple Intelligence suggests them on your device for you to review, on supported devices

REMEMBER WHAT YOU LOVE
• Tap Made it to rate a dish and add your photo
• My Cookbook gives every dish you make its own page
• Streaks and badges celebrate your cooking

PRIVATE BY DESIGN
• Your recipes, plans and lists live on your device, and iCloud sync, when you turn it on, keeps them on every device signed in to your iCloud account
• Smart features like reading photos and tidying text run on your device
• Siri & Shortcuts: "What's for dinner in RecipeFinder", "Start cooking in RecipeFinder", "Add item to my RecipeFinder list"
• Open source under AGPL-3.0: read the code on GitHub
```

## Other App Store Connect fields

| Field | Value | Evidence |
|---|---|---|
| Primary category | Food & Drink | `INFOPLIST_KEY_LSApplicationCategoryType = public.app-category.food-and-drink` (project.pbxproj:3697) |
| Secondary category | Lifestyle | website JSON-LD `applicationCategory: LifestyleApplication` |
| Price | Free (owner confirms at gate 4 — LAUNCH.md › Owner tasks) | — |
| Support URL | https://recipefinder.uk/support.html | HTTP 200 on 2026-12-13 |
| Marketing URL | https://recipefinder.uk | HTTP 200 on 2026-12-13 |
| Privacy Policy URL | https://recipefinder.uk/privacy | `/privacy.html` 308 → `/privacy` 200 on 2026-12-13 |
| Copyright | 2026 Asad Khan | CLAUDE.md › Apple Developer (individual, no company) |
| Version | 1.0 | `MARKETING_VERSION = 1.0` (project.pbxproj:3709) |
| Devices | iPhone and iPad | `TARGETED_DEVICE_FAMILY = "1,2"` (project.pbxproj:3715) |

## App Privacy ("nutrition label")

**Answer: Data Not Collected.** Apple counts data as *collected* when it leaves the device so that the developer or
its third-party partners can access it for longer than it takes to service the request in real time
(developer.apple.com/app-store/app-privacy-details). Each path that leaves the device:

| Path | Who can read it | Collected? | Evidence |
|---|---|---|---|
| Recipe import from a link | the website the cook names, request only | No — direct, real-time | `Services/HTMLFetcher.swift:23` ephemeral `URLSession`; Privacy 5.1 |
| Pictures from recipe websites | that website, request only | No | `Services/RemoteImageFetcher.swift:35` ephemeral session; Kingfisher loads uncached ones directly (`Components/Recipe/RecipeImageView.swift:51`); Privacy 5.2 |
| Hang and crash reports (MetricKit) | nobody — written to the on-device log | No | `Utilities/Managers/DiagnosticReporter.swift:6-13` |
| In-app web search | the search engine the cook picks | No — the cook's own browsing, not sent to us | `Views/Import/RecipeWebSearchView.swift:266-267` `WKWebView`, `.nonPersistent()` data store; Privacy 5.1 |
| iCloud sync (off until turned on) | the cook's own iCloud private database | No — the developer can't read it | Privacy 7.1; `CloudSyncStore` |
| Analytics, ads, tracking | — | None present | `PrivacyInfo.xcprivacy`: `NSPrivacyTracking` false, `NSPrivacyCollectedDataTypes` empty; packages = ConfettiSwiftUI, Kingfisher, ViewInspector (tests) |
| TestFlight feedback | Apple → developer | Beta only, outside the App Store label | Privacy 6.4–6.6 |

Tracking: **No.** Food preferences (health data) stay in `LocalStore` on the device (Privacy 4.2).

## Age rating → **16+** (Apple's 2025 bands 4+/9+/13+/16+/18+)

Source: developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions
(read 2026-12-13). Answer *No/None* to every item except:
- **Unrestricted Web Access: Yes → 16+** — in-app web search is a full `WKWebView` with no site list
  (`RecipeWebSearchView.swift:264-274`).
- **Alcohol, Tobacco, or Drug Use or References: Infrequent → 13+** — 40 of 352 starter recipes cook with wine or
  spirits (e.g. Shaoxing wine, red wine).
- **Health or Wellness Topics: Yes → 9+** — food preferences filter by diet and the 14 allergens.

The highest answer sets the band, so the app is **16+**. ⚠️ Owner either/or before submitting: keep the open web
search (16+) or limit search to recipe sites (later item → 13+, because of the alcohol in recipes).

## Screenshots (6.9" iPhone 1320 × 2868 required; 13" iPad 2064 × 2752 required because the app runs on iPad)

Order follows the loop (PRODUCT.md: Find → Plan → Get → Cook). Captions sit above the device frame, ≤ 32 characters.
Frames 2–6 come from the DEBUG `-seed-showcase` state (`ShowcaseSeed.swift`) via
`testZZZZZZShowcaseFrames` as `appstore-<#>-<screen>.png` (dispatch Screenshots with
`tests=RecipeFinderScreenshotTests/testZZZZZZShowcaseFrames`; on `main` they publish to the `screenshots` release). The 13" iPad set is the same test with `device=ipad` (iPad Pro 13-inch, 2064 × 2752; a whole-class iPad run narrows to it), published as `ipad-appstore-<#>-<screen>.png` beside the iPhone set.
Frame 1 pastes a link answered by a local blog page (DEBUG `-import-fixture`, `ShowcaseImportFixture.swift`: JSON-LD read by the real parser, Meat Lasagne's illustration as its picture) and shows the recipe ready to save; it isn't saved, so later frames and runs never see it. Frame 5 is tonight's "Step 5 of 8" (`ShowcaseSeed.cookingFrameStep`) with its timer running. Frame 4's two ticked lines sit at the end of their aisle (ticked lines sink), so
the "2/100 completed" bar shows them.

| # | Caption | Screen (UI test name) | Must show |
|---|---|---|---|
| 1 | Paste a link. Get a recipe. | Add → Paste a link → recipe ready to save (`appstore-1-import`) | a real blog link becoming a clean recipe with its picture |
| 2 | Find dinner you'll love | Discover feed | photo cards from mixed cuisines, a filled "Tonight" line |
| 3 | Your week, planned | Plan | all 7 days filled whatever day it's taken (days gone are cooked), tonight highlighted |
| 4 | The list writes itself | Groceries › To buy | items from 3+ recipes grouped by aisle, 2 ticked |
| 5 | Cook one step at a time | Cooking mode | a step mid-recipe with a running timer |
| 6 | Every dish you make, kept | My Cookbook | 4+ pages with the cook's photos and stars, a made-up name (Maya) |
