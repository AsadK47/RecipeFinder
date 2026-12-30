# RecipeFinder

A privacy-first iOS app for one cook: find a dinner, plan it, get the food and cook it (**Find → Plan → Get → Cook**).
These are the project's words. Use them in issues, tests, types and commits. See `docs/agents/domain.md` for how.

## Recipes

**Recipe**:
One dish with ingredients, steps, times and servings (`RecipeModel`).
_Avoid_: dish (in code), meal (that's a **Plan entry**)

**Built-in recipe**:
A **Recipe** shipped in the app bundle (`recipes_seed.json`), flagged `isSampleRecipe`.
_Avoid_: sample, seed recipe, bundled recipe (in copy)

**Starter**:
One of the 6 hand-written **Built-in recipes** in `SeedRecipeProvider` (Spaghetti Bolognese and others).

**Own recipe**:
A **Recipe** the cook imported, typed or saved with *Add to my recipes*; never rewritten by the app.
_Avoid_: user recipe, imported recipe (unless it came from a link)

**Untouched copy**:
A **Built-in recipe** on the device that the cook hasn't favourited, cooked, rated, tagged, photographed, planned or edited.

**Shipped version**:
A past text of a **Built-in recipe** that reached TestFlight, kept in `recipes_seed_history.json`.

**Legacy copy**:
A **Built-in recipe** a build before 3 Nov 2026 saved under a random id; the first launch moves it to its bundled id.

**Sample refresh**:
The once-per-version launch pass that rewrites each **Untouched copy** matching a **Shipped version** to today's text
(`sampleRefreshVersion`).

**Own words**:
A **Built-in recipe** whose method we wrote ourselves; ingredients are facts and may match the source.

**Bundled art**:
The illustration shipped for a **Built-in recipe** (`RecipeSeed/RecipeArt/<id>.jpg`).
_Avoid_: AI image, placeholder (that's the drawn fallback in `RecipePlaceholderArt`)

**Recipe without a picture**:
A **Built-in recipe** with no **Bundled art**. Hidden from browsing and listed in Settings › Recipes without pictures.
_Avoid_: pictureless (in copy)

**Collection**:
A named set of **Recipes** the cook made; a **Smart collection** fills itself from a rule.

## Plan

**Plan entry**:
One **Recipe** on one day for one **Meal** (`MealPlanModel`).
_Avoid_: meal plan item, booking

**Meal**:
Breakfast, Lunch, Dinner or Snack. Dinner is the default.

**Tonight line**:
The slim "Tonight: X · Cook" row at the top of Discover when tonight has a **Plan entry**.

**Plan deck**:
The swipe deck behind *Fill the week for me*: one card per empty dinner.

**Made it**:
The one tap that records a cook: it raises the cook count and feeds badges and history.
_Avoid_: completed, done

## Groceries

**To buy**:
The shopping list. It writes itself from the **Plan** and holds hand-added items.
_Avoid_: shopping list (in copy), cart

**At home**:
The food the cook has, each item with an optional **Use-by**.
_Avoid_: pantry, inventory, kitchen (in copy)

**Use-by**:
An estimated or printed date for fresh food, shown as "about 5 days". A printed date always wins.
_Avoid_: expiry, best-before

**Staple**:
A **To buy** item that comes back after each shop (`isRecurring`).
_Avoid_: recurring item

**Top-up**:
The **To buy** line the **Plan** adds for what's missing once a food's other lines are bought, or a food added by typing or from the **Plan** gets when its other lines are at a **Store** that isn't showing (`topUpNumber`).

**Store**:
A shop the cook names (e.g. Lidl). Items can belong to one or more.

**Shop mode**:
The in-store view of **To buy**, ordered by learned aisle order.

## The cook

**Food preferences**:
Diet, avoid-list, allergies and dislikes. They filter Discover and set **Fits you**. The app never claims a recipe is
allergen-safe.

**Fits you**:
The Recipes filter that shows only recipes matching the **Food preferences**. On by default once they're set.

**Profile**:
The first row in Settings: photo, name, **Food preferences**, cooking history and badges. On-device, not an account.
_Avoid_: account, You, Me

## Process

**Owner ticket**:
A GitHub issue opened and labelled `owner` by AsadK47. The builder works these first.

**F-code**:
A "feels off" defect class F1–F12 from `SHIP_BAR.md`, cited by number.

**Must-ship**:
An item in `docs/LAUNCH.md` that launch waits for.
