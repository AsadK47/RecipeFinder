# Changelog

What changed for you, one entry per change that ships in a TestFlight build, newest first. Write the entry when the change lands on `main`
(BACKLOG "How an agent works this file" step 8). The website's "Behind the build" page is generated from this file
by `tools/website-behind-the-build.py`; the team's detailed Log history is in `docs/LOG.md`.

Each entry is exactly three lines; run `python3 tools/website-behind-the-build.py --check` before committing (it rejects
anything else between entries):

```
## YYYY-MM-DD · <BACKLOG item> · <commit>
- For you: one or two plain sentences on what's new or better, written for the cook (copy rule in root CLAUDE.md).
- Behind the build: one sentence on how it was made or checked — tests, reviews, what was tricky.
```

## 2027-01-02 · Each food finds its aisle with far less work · 6bc7b130
- For you: your shopping list and kitchen look up each food's aisle with far less work on your phone, and every food stays in the same aisle as before.
- Behind the build: the old and new code put the same 21,729 food names in the same aisles before it shipped.

## 2027-01-02 · Chicken, meat or fish gets its own use-by date in any list of three foods · 2ea64e0b
- For you: "rice, prawns and peas", "pasta, mustard and bacon" and "ketchup, onions and beef burgers" now sit with the fish or meat and get its use-by date in days.
- Behind the build: two reviews caught "olive oil, garlic, vegetable stock, prawns" going from one day to a year before it shipped.

## 2027-01-02 · "Salt and 1 tsp paprika" puts both on your list · 5b0bc495
- For you: recipe lines such as "salt and 1 tsp paprika" or "olive oil and 50g butter" now list each food by itself, with the amount on the right one, and "2 tbsp juice of 2 lemons" beside another food lists both lemons.
- Behind the build: two reviews caught "butter and 2 tbsp juice of 2 lemons" listing one lemon before it shipped.

## 2027-01-02 · Chicken, meat or fish in a list gets its own use-by date · 346d18aa
- For you: "olive oil, garlic and prawns" and "rice, olive oil and chicken" now sit with the fish or chicken and get its one-day use-by date, and "chicken, garlic, olive oil" gets a day too.
- Behind the build: two reviews caught "olive oil, mixed veg and chicken" still getting a year before it shipped.

## 2027-01-02 · Chicken, meat or fish with any sauce or paste gets its own use-by date · b946643d
- For you: "noodles with fish sauce and prawns", "broccoli with oyster sauce and beef" and "rice with curry paste and chicken" now sit with the fish, meat or chicken and get its use-by date in days.
- Behind the build: two reviews caught "sweet chilli sauce with chicken breasts" still getting a year before it shipped.

## 2027-01-02 · Chicken, meat or fish with oil or soy sauce gets its own use-by date · 7bafd74d
- For you: "rice with olive oil and chicken", "noodles with soy sauce and beef" and "olive oil and prawns" now sit with the chicken, meat or fish and get its use-by date in days.
- Behind the build: two reviews caught "mushroom mix with olive oil and prawns" getting a year in place of one day before it shipped.

## 2027-01-02 · Chicken or fish beside vegetables and oil gets its own use-by date · 7303b73f
- For you: "carrots with olive oil and chicken" and "tomatoes with olive oil with cod" now sit with the chicken or fish and get its one-day use-by date.
- Behind the build: two reviews caught "potatoes with olive oil and goose fat" filed as poultry before it shipped.

## 2027-01-02 · Chicken seasoning, goat's gouda and goat horn peppers find their own aisle · 0119bf25
- For you: "chicken seasoning" now sits with the spices, "goat's gouda" and "goat's brie" with the cheese, and "goat horn peppers" under Produce, each with its own use-by date.
- Behind the build: two reviews caught a recipe's "500g diced chicken seasoning" getting a spice's long date before it shipped.

## 2027-01-02 · Vegetables and fruit with oil, salt or honey keep the right use-by date · aff26e6b
- For you: "tomatoes with olive oil", "carrots with honey and olive oil" and "potatoes with salt" now sit under Produce with a use-by date in days.
- Behind the build: two reviews caught "potatoes with duck fat" filed with the poultry before it shipped.

## 2027-01-02 · Butter keeps its own use-by date however you write it · 41adaf9d
- For you: "250g butter", "soft unsalted butter" and "cold butter" now get butter's month at home, and "soft margarine" gets margarine's six months.
- Behind the build: two reviews caught "butter, clarified" and "butter spray" losing their long dates before it shipped.

## 2027-01-02 · Kidney beans, plum tomatoes and cheddar keep their name and amount · b53c00eb
- For you: "garlic, 1 onion, beans, kidney, 400g" now puts Kidney Beans 400g on Groceries, and "tomatoes, plum", "rice, basmati" and "cheese, cheddar" beside garlic are listed by their kind too.
- Behind the build: two reviews caught "salt, pepper, cayenne" losing its black pepper before it shipped.

## 2027-01-02 · Peppers with oil, syrup or a stuffing keep the right use-by date · 0d65d8d3
- For you: "romano peppers with olive oil", "long thin peppers with treacle" and "peppers, stuffed with rice" now sit under Produce with a use-by date in days, and peppers stuffed with mince or chicken get the meat's date.
- Behind the build: a review caught "homemade pickled peppers with olive oil, with cod" getting 3 days in place of 1 before it shipped.

## 2027-01-02 · Goat's cheese, duck eggs and beef tomatoes sit where you'd look for them · b1f4106a
- For you: goat's cheese, duck eggs and quail eggs now sit with Dairy & Eggs, and lamb's lettuce, beef tomatoes and crab apples with Produce, each with its own use-by date.
- Behind the build: two reviews caught "goat's cheese and pheasant" getting 7 days in place of 3, so the rule was rewritten before it shipped.

## 2027-01-01 · Stuffed peppers keep as long as what's inside them · f66a077e
- For you: "romano peppers, stuffed with chicken" and other vegetables stuffed with meat or fish now sit with the meat or fish and get its use-by date, and fresh peppers with honey or maple syrup sit under Produce.
- Behind the build: two reviews caught "stuffed with chicken and vegetables" keeping the vegetables' 3 days before it shipped.

## 2027-01-01 · Lamb mince, king prawns and tinned tomatoes keep their place on the list · ee3eb555
- For you: "garlic, 1 onion, lamb mince, 400g" and "garlic, 1 onion, rice, rinsed, 400g" now put every food on Groceries with its own amount, and "creme fraiche" and "gruyere" sit with the dairy however you type them.
- Behind the build: two reviews caught "garlic, cheese, cheddar, grated, 200g" listing the cheddar as a second food before it shipped.

## 2027-01-01 · Corno di toro, frying and stuffed peppers sit with the vegetables · 515b6a7b
- For you: corno di toro, cowhorn, long thin, frying and stuffed peppers now sit under Produce with a use-by date in days, and "Peppadew" or "piquillo" typed alone sits with the jars.
- Behind the build: two reviews caught "piquillos, stuffed with crab" getting 3 days in place of 1 before it shipped.

## 2027-01-01 · Every food after garlic keeps its place on the list · 0840559a
- For you: "garlic, 3 eggs, rice, 400g" and "garlic, 1 onion, bacon, 6 rashers" now put each food on Groceries with its own amount.
- Behind the build: two reviews caught "1 onion, size of an egg, 60g" listing an egg as a food, so the rule was rewritten before it shipped.

## 2027-01-01 · Long, Italian and Turkish peppers sit with the vegetables · 420dd95d
- For you: long, Italian, Turkish, pimento and bullhorn peppers now sit under Produce with a use-by date in days, and piquillo and Peppadew peppers sit with the jars.
- Behind the build: two reviews caught "romano peppers or piquillo peppers" getting a jar's year before it shipped.

## 2027-01-01 · Rashers, fillets and stalks count for their own food · 3da5d2c7
- For you: "garlic, bacon, 6 rashers", "garlic, celery, 2 stalks" and "garlic, beef, 400g lean" now put each food on Groceries with its own amount.
- Behind the build: two reviews caught "onion and celery, 2 stalks" being counted as one food before it shipped.

## 2027-01-01 · Fresh peppers sit with the vegetables · 96048538
- For you: padron, sweet, mixed, banana, ghost and many more fresh peppers now sit under Produce with a use-by date in days, and ground or blended pepper stays with the spices.
- Behind the build: two reviews caught a mixed pepper grinder filed as a fresh vegetable before it shipped.

## 2027-01-01 · An amount between commas goes to the food before it · 01d88593
- For you: "garlic, spaghetti, 400g", "garlic, one head, 400g spaghetti" and "garlic, 400g prawns and ginger" now put each food on Groceries with its own amount.
- Behind the build: two reviews caught "2 cloves garlic, 1 tin tomatoes, plum, 400g" listing plums as a second food before it shipped.

## 2027-01-01 · Garlic leaves the next food its amount, wherever you write it · 2910d613
- For you: "garlic, spaghetti 400g", "garlic and chilli, 400g prawns" and "garlic, 1 head, 400g spaghetti" now put each food on Groceries with its own amount.
- Behind the build: two reviews caught "garlic, crushed to a paste 15g" listing the paste as a food before it shipped.

## 2027-01-01 · Food after garlic keeps its own amount · 7ff35fb6
- For you: "garlic, 400g spaghetti" and "garlic and basil, 400g spaghetti" now put 400 g of spaghetti on Groceries, with the garlic and basil beside it.
- Behind the build: two reviews caught "garlic, ginger and chilli" listing garlic on one launch and ginger on the next before it shipped.

## 2027-01-01 · Garlic and ginger list however you note how much · c9bec8fe
- For you: "200g rice, garlic (2)", "garlic (1 tbsp minced)", "ginger (1-inch knob)" and "2 cloves garlic and basil" now put the garlic, ginger and basil on Groceries beside the rice.
- Behind the build: two reviews caught "garlic and ginger, 500g chicken" listing 100 cloves of garlic before it shipped.

## 2027-01-01 · Frozen, canned and dried stay on food beside homemade jam · 0aced21b
- For you: "200g strawberry jam (homemade), 200g peas (frozen), 2 cloves garlic" now puts Frozen Peas on Groceries, and canned tuna, dried thyme and pickled ginger keep their kind beside homemade jam, chutney or pesto too.
- Behind the build: reviews caught a line starting "about 70% dark chocolate" that never finished reading, and a chutney given the garlic's 5 g, before it shipped.

## 2027-01-01 · Every homemade or opened pickle gets a date in days · cd2c7fad
- For you: "nan's pickled peppers", "homemade pickled ginger" and "pickled gherkins opened last week" now sit under Produce with a use-by date in days, whatever else you type with them.
- Behind the build: two reviews caught jars marked "Newman's Own" or "haven't been opened" getting 3 days instead of a jar's year before it shipped.

## 2027-01-01 · Homemade pickled peppers with onions, eggs or cockles get a date in days · ab2fdaf2
- For you: "homemade pickled peppers and onions", "pickled peppers opened" and "mum's pickled peppers" now sit under Produce with a use-by date in days.
- Behind the build: a review caught "pickled red peppers and roasted potatoes" getting a jar's year instead of 3 days before it shipped.

## 2027-01-01 · Homemade pickled peppers get a date in days · dff989ad
- For you: "homemade pickled peppers", "peppers, pickled, opened" and homemade gherkins or pickled vegetables now sit under Produce with a use-by date in days.
- Behind the build: two reviews caught "homemade pickled gherkins, ready to eat, prawns" getting the gherkins' 3 days instead of the prawns' 1 before it shipped.

## 2027-01-01 · Opened and leftover pickles get a date in days · c1adda1d
- For you: "pickled onions, leftover" and "pickled gherkins, opened" now get a use-by date in days, while "pickled gherkins, sliced" keeps a jar's year.
- Behind the build: a review caught "pickled vegetables, chopped chicken" getting the vegetables' 3 days instead of the chicken's 1 before it shipped.

## 2027-01-01 · Garlic lists beside homemade jam and pesto · bfd70ba5
- For you: "200g strawberry jam (homemade), garlic (2 cloves)" now puts both on Groceries, each with its own amount, and so do lines with homemade pesto, passata or chutney.
- Behind the build: a review caught "mango chutney (homemade), garlic (2 cloves) and ginger (10g)" giving the chutney the garlic's 2 cloves before it shipped.

## 2027-01-01 · Pickles file as a jar whichever way you type them · c2138719
- For you: "onions, pickled" and "vegetables, pickled" now sit under Canned & Jarred with a jar's use-by date, and so do pickled peppers and Chinese, Indian, Polish or Turkish pickles.
- Behind the build: two reviews caught "onions, pickled, leftover" getting a jar's year before it shipped.

## 2027-01-01 · Garlic lists beside a size or a choice · 7688d37c
- For you: "2 salmon fillets, 150g each, 1 garlic clove" now puts both on Groceries, and "200g rice, 1 tbsp butter or oil, 2 cloves garlic" lists all three.
- Behind the build: a review caught "1 tsp garlic, powder or granules" listing fresh garlic before it shipped.

## 2027-01-01 · Every kind of pickle is filed as a jar · 0fd4c36a
- For you: pickled vegetables, pickled samphire and sweet, Japanese or Korean pickles now sit under Canned & Jarred with a jar's use-by date, while homemade pickles and pickled fish get a date in days.
- Behind the build: two reviews ran thousands of made-up names through the code and caught pickled herring getting a jar's year before it shipped.

## 2027-01-01 · Garlic and ginger list beside any food · cfc29ebd
- For you: "200g rice, garlic (10g)" now puts both on Groceries, each with its own amount, and "2 carrots, 1 onion, garlic (2 cloves)" lists all three.
- Behind the build: a review caught "500g pasta, penne, 2 cloves garlic" listing the penne as a second pasta before it shipped.

## 2027-01-01 · Garlic keeps its amount however the bracket says it · 59aad6c4
- For you: "1 tsp salt, garlic (crushed, 2 cloves)" now puts 2 cloves of garlic on Groceries beside the salt, and so do "garlic (2 cloves, 10g)" and "2 fat cloves garlic".
- Behind the build: a review caught "garlic (10g, 4 cloves)" listing 2 cloves instead of the 4 it names, before it shipped.

## 2026-12-31 · Garlic keeps its amount when it comes after the name · 34847cd6
- For you: "1 tsp salt, garlic, 2 cloves" now puts both on Groceries, with 2 cloves of garlic, and "ginger (2cm piece, peeled)" lists beside other foods too.
- Behind the build: two reviews caught garlic taking the weight of the food after it, as in "garlic, 10g chopped parsley", before it shipped.

## 2026-12-31 · Ginger lists beside other foods when its amount comes last · 58c69f2c
- For you: "garlic 15g, ginger 15g" now puts both on Groceries, each with its own amount, and so do "ginger, 2cm piece" and "ginger (15g)" beside other foods.
- Behind the build: we compared the old and new code on thousands of ingredient lines, and two reviews caught ground ginger being listed as fresh before it shipped.

## 2026-12-31 · Garlic and spices by the gram make the list beside other foods · 0f41bb98
- For you: "15g ginger, 15g garlic" now puts both on Groceries, each with its own amount, and so do spices by weight, as in "10g ginger, 5g ground cinnamon".
- Behind the build: we compared the old and new code on more than 10,000 ingredient lines, and a review caught powdered and black garlic hiding the foods beside them before it shipped.

## 2026-12-31 · An inch of ginger makes the list beside other foods · 164495e8
- For you: "1 tsp ground cumin, 1 inch ginger, peeled and grated" now puts Ground Cumin and 1 inch of Ginger on Groceries, and so does ginger by the gram, piece, slice, thumb or centimetre, wherever it stands on the line.
- Behind the build: we compared the old and new code on 4,195 ingredient lines, and a review caught dried ginger being listed as fresh before it shipped.

## 2026-12-31 · Chopped parsley and grated ginger list as fresh beside dried spices · 556937c9
- For you: "1 tsp ground cumin, 1 tbsp grated ginger" now puts Ground Cumin and fresh Ginger on Groceries, and "1 tsp dried oregano, 2 tbsp chopped parsley" puts Oregano and fresh Parsley.
- Behind the build: we compared the old and new code on more than 12,000 ingredient lines, and a review caught fresh herbs after ginger turning dried before it shipped.

## 2026-12-31 · Dried and fresh oregano, coriander and Thai chillies both make the list · d5a6fe7b
- For you: "1 tsp dried oregano plus 1 tbsp fresh" now puts Dried Oregano and Oregano on Groceries, each with its own amount, and so do coriander, turmeric and named chillies such as Thai or bird's eye.
- Behind the build: we compared the old and new code on 5,435 ingredient lines, and two reviews caught ground ginger being listed as fresh before it shipped.

## 2026-12-31 · Two measured foods on one line both make the list · 26b86b1d
- For you: "2 tbsp olive oil and 1 tbsp butter" now puts Olive Oil and Butter on Groceries, each with its own amount, and so does "1 heaped tsp cumin and 1 heaped tsp paprika".
- Behind the build: we compared the old and new code on 2,747 ingredient lines, and two reviews caught fresh parsley being listed as dried before it shipped.

## 2026-12-31 · Fresh mint then dried mint both make the list · 1016e5fb
- For you: "2 tbsp fresh mint plus 1 tsp dried" now puts Mint and Dried Mint on Groceries, each with its own amount, and so do ginger, chillies, mushrooms and fruit.
- Behind the build: we compared the old and new code on thousands of ingredient lines, and two reviews caught half teaspoons and swaps being misread before it shipped.

## 2026-12-31 · A scant half cup is read as half a cup · 01e36054
- For you: "1 scant 1/2 cup sugar" now imports as ½ cup, so it scales with your servings, and "salt, scant 1/2 cup sugar" puts both the salt and the sugar on Groceries.
- Behind the build: we compared scant and plain amounts on 856 made-up ingredient lines, and a review caught a pattern that could freeze an import on a long row of numbers before it shipped.

## 2026-12-31 · Dried and fresh mint both make the list · 5247953b
- For you: "2 tsp dried mint plus 2 tbsp fresh" now puts Dried Mint and Mint on Groceries, each in its own aisle, and so does a line joined by "and", "&" or a semicolon.
- Behind the build: we compared the old and new code on 7,602 ingredient lines, and two reviews caught sultanas and extra Parmesan being dropped before it shipped.

## 2026-12-31 · Every heaped spoonful reaches the list · e0621d3c
- For you: "1 heaped tsp cumin, 1 heaped tsp paprika" now puts both Cumin and Paprika on Groceries, and "salt and 1 heaped tsp pepper" lists the salt and the pepper.
- Behind the build: the new checks failed on the old code first, and a second reviewer compared old and new on all 7,225 built-in ingredient lines without one changing.

## 2026-12-31 · Fresh mint beside dried mint makes the list · 6b248524
- For you: when a recipe line names a second food beside a dried one, as in "2 tsp dried mint, and 2 tbsp fresh", Groceries now lists both, each in its own aisle, and dried mushrooms keep their kind, such as porcini.
- Behind the build: we compared the old and new code on 9,549 ingredient lines along the way, and a review caught ground ginger being filed with the milk before it shipped.

## 2026-12-31 · Dried herbs and fruit from a collection add up · 17d90631
- For you: add a collection to Groceries and dried herbs, fruit, mushrooms and ginger now list by the same names as from a recipe page, so "thyme, dried" and "dried thyme" are one line with the spices.
- Behind the build: we compared the old and new code on hundreds of dried foods, and a review caught fresh mint being dropped from "dried mint, and 2 tbsp fresh" before it shipped.

## 2026-12-31 · More ways of writing fresh noodles are understood · 0b7b66ee
- For you: "egg noodles (fresh, not dried)", "fresh tagliatelle or pappardelle" and a fresh packet of noodles now list as Fresh on Groceries, and once they're At home their use-by is 1 to 3 days away.
- Behind the build: we compared the old and new code on thousands of ingredient lines, and a review caught "packet or fresh noodles" being given 3 days before it shipped.

## 2026-12-31 · A heaped teaspoon is a teaspoon · 377780b2
- For you: "1 heaped tsp cumin" now imports as 1 tsp, so it scales with your servings and lists as Cumin on Groceries, and dry ginger and ginger powder sit with the spices.
- Behind the build: we compared the old and new code on 10,196 ingredient lines, and two reviews caught dry ginger the mixer being listed as the spice before it shipped.

## 2026-12-31 · Fresh pasta and noodles list as fresh · 34132b31
- For you: a recipe's fresh egg noodles, tagliatelle or ravioli now say Fresh on Groceries, and once they're At home their use-by is 1 to 3 days away, to match the chilled pack.
- Behind the build: two reviews ran hundreds of recipe lines through the change, and caught fresh egg pasta keeping a dry pack's 2 years and prawns "for the noodles" being filed as pasta before it shipped.

## 2026-12-31 · Ginger powder and ground ginger are one spice · fe892280
- For you: Ginger Powder At home now covers a recipe's ground ginger, a teaspoon of each lists once on Groceries, and searching for either name finds it.
- Behind the build: tests failed on the old code for the plan and the list, and a second reviewer tried 34 ways of writing it without finding a blocker.

## 2026-12-31 · Ground ginger lists as the spice, not the root · de989fdd
- For you: a teaspoon of dried ginger, or "ginger, ground", now lists as Ground Ginger with the spices on Groceries, beside fresh Ginger when a recipe needs both.
- Behind the build: two reviews caught fresh ginger ground to a paste being listed as the jar before it shipped, and none of the built-in recipes' lines moved.

## 2026-12-31 · Cooked rice and fresh pasta get a fridge date · 654a6437
- For you: add leftover rice At home and its use-by is the next day, as UK food safety advice says; cooked lentils, beans and noodles, and fresh or homemade pasta, get up to 3 days.
- Behind the build: 43 checks failed on the old code, and two reviews caught leftover basmati being given 3 days and half a bag of dry rice being given 1 before it shipped.

## 2026-12-31 · Ginger by the piece is one line on Groceries · 23dc399e
- For you: a "2cm piece" or "thumb-sized piece" of ginger now lists as Ginger and adds up across recipes, chocolate and milk keep their percentage, as in 70% Dark Chocolate, and tinned beans say they're tinned.
- Behind the build: we compared the old and new code on 19,139 names along the way, and two reviews caught a 5cm piece of ginger being counted as five before it shipped.

## 2026-12-31 · Milk chocolate sits with the baking · efafdf72
- For you: milk chocolate, chocolate chips or chunks, shaved chocolate and more now sit with the baking on Groceries, and chocolate you add At home gets a use-by of a year.
- Behind the build: 10 ingredient lines in the built-in recipes changed aisle, and two reviews caught "milk, chocolate" giving fresh milk a year before it shipped.

## 2026-12-31 · Two edits of one early recipe both count in a backup · 8529b1f5
- For you: restore a backup from the app's early builds in which you had edited two copies of the same built-in recipe, and the cooks, favourite, rating, plans and collections of both come back together.
- Behind the build: we compared the old and new code on 2,500 made-up backups, which caught cooks being counted twice and a rewritten recipe being dropped before it shipped.

## 2026-12-31 · Ginger, dals and chocolate get their own aisle · 70b67b8b
- For you: ginger, dals, chocolate, cornflour, breadcrumbs, matcha and more now sit in the aisle you'd find them in on Groceries, and chocolate chips get a use-by of a year At home.
- Behind the build: 159 ingredient lines in the built-in recipes moved, and two reviews caught a cut piece of pumpkin being given 90 days before it shipped.

## 2026-12-31 · Jars of broth and bouillon sit with the stock · 1e816edb
- For you: a jar of chicken broth, reserved broth and chicken bouillon now sit with the sauces on Groceries, and stock marked homemade in a recipe says so on your list and gets a 3-day use-by.
- Behind the build: we compared the old and new code on 27,096 names, and a review caught stock simmered from a carcass being given a week before it shipped.

## 2026-12-30 · Your edits to early built-in recipes come back with a backup · 59d6c92c
- For you: restore a backup from the app's early builds and a built-in recipe you had rewritten comes back in your words, with its cooks, favourite, rating, plans and collections.
- Behind the build: we ran the new code over what an early build really saved, and two reviews caught it choosing the wrong one of two edited copies before it shipped.

## 2026-12-30 · Broth sits with the stock · d4bdc8de
- For you: chicken broth, beef broth, fish stock and more now sit with the sauces on Groceries and get a use-by of a week At home, and stock you made yourself gets 3 days.
- Behind the build: we compared the old and new code on 11,707 names and lines, and a review caught prawns offered beside fish stock being given a week before it shipped.

## 2026-12-30 · Old backups find their built-in recipes · 21a120a6
- For you: restore a backup from the app's early builds and its built-in recipes join the ones you have, bringing your cooks, favourites, ratings, plans and collections with them.
- Behind the build: two reviews caught a recipe you had rewritten being dropped, and cooks being counted twice, before it shipped.

## 2026-12-30 · Owner #47 built-in recipes from the first builds · bbc5558a
- For you: built-in recipes from the app's first builds now get their pictures and today's text, and keep your cooks, favourites, ratings, plans and collections. Any you rewrote keep your words.
- Behind the build: we ran the old builds' recipe reader again to know exactly what they had saved, after two reviews caught early edits being overwritten before it shipped.

## 2026-12-30 · Stock cubes keep for a year, homemade pasta sauce for days · 25f764fa
- For you: stock cubes, bouillon powder and stock granules of every flavour now sit with the sauces on Groceries and get a use-by of a year At home, and pasta sauce you made yourself gets 3 days.
- Behind the build: we compared the old and new code on 11,284 names, and two reviews caught chicken typed beside a stock cube being given a year before it shipped.

## 2026-12-30 · Strawberry yogurt sits with the dairy · c0801235
- For you: yogurt, skyr, quark, kefir and milk named for their flavour, such as strawberry yogurt, apple and cinnamon yogurt or hazelnut milk, now go under Dairy & Eggs on Groceries and get a use-by of a week At home.
- Behind the build: we compared the old and new code on 41,337 names, and two reviews caught condensed and long life milk losing their months before it shipped.

## 2026-12-30 · Apple cobbler with brown sugar keeps like cobbler · b69a0c91
- For you: cobblers, strudels, turnovers, mousses and more named for their fruit, such as apple cobbler with brown sugar or a crumble made with honey, now sit with the food on Groceries and get the food's own use-by At home.
- Behind the build: we compared the old and new code on 4,631 names, and a second review caught coconut sugar being filed as fresh fruit before it shipped.

## 2026-12-30 · Apple crumble with brown sugar keeps like crumble · 4805b9bd
- For you: a crumble, cheesecake, pancakes and more named for their fruit, such as apple crumble with brown sugar or banana pancakes with maple syrup, now sit with the food on Groceries and get the food's own use-by At home.
- Behind the build: we compared the old and new code on 23,983 names, and none got a longer date.

## 2026-12-30 · Rhubarb and sugar keeps like rhubarb · c8a1ffa8
- For you: rhubarb, pancakes, brioche, custard and more, typed with their sugar, honey or syrup after a comma, a dash or "and", now sit with the food on Groceries and get the food's own use-by At home.
- Behind the build: we compared the old and new code on 7,236 names, and two reviews caught pancake and waffle syrup losing its place with the sweeteners before it shipped.

## 2026-12-30 · Try again when a refresh fails · 5a337644
- For you: pull down to refresh on Discover or Recipes, and if your recipes can't be read just then they stay on screen with a note and a Try again button.
- Behind the build: a screen test makes every refresh fail on both screens, and it failed on the old behaviour before the fix went in.

## 2026-12-30 · Bread with brown sugar sits with the bread · 23ca2cd8
- For you: food named before its sugar, honey or syrup, such as bread with brown sugar, butter and honey or yogurt topped with brown sugar, now goes in the food's own aisle on Groceries and gets the food's own use-by At home.
- Behind the build: we compared the old and new code on 12,502 names, and two reviews caught roast potatoes being given a raw potato's 30 days before it shipped.

## 2026-12-30 · Yogurt with brown sugar keeps like yogurt · 3a549bfb
- For you: fresh food named with its sugar, honey or syrup, such as yogurt with brown sugar, carrots and brown sugar or crumpets with maple syrup, now gets the food's own use-by of days or weeks At home.
- Behind the build: we compared the old and new code on 1,283 names, and two reviews caught brown sugar with a note such as "organic" losing its long date before it shipped.

## 2026-12-30 · Honey yogurt sits with the yogurt · d16e94a7
- For you: honey yogurt, honey milk, honey roast carrot soup and honey glazed chipolatas now go in the food's own aisle on Groceries, skyr, quark, fromage frais, crumpets and pigs in blankets have an aisle too, and each gets a use-by of days At home.
- Behind the build: we compared the old and new code on 16,709 names, and two reviews caught honey to go on crumpets being filed with the crumpets before it shipped.

## 2026-12-30 · Honey glazed ham sits with the meat · c071f95e
- For you: food flavoured with honey, maple syrup, molasses or sugar, such as honey glazed ham, maple syrup bacon or honey roast carrots, now goes in the food's own aisle on Groceries and gets the food's own use-by of days At home.
- Behind the build: two reviewers ran the new code against the old, and caught sugar free mints being filed with the fresh herbs before it shipped.

## 2026-12-30 · "500g-1kg potatoes" reads as 1 kg · 78b0531d
- For you: import or type a line such as "500g to 1kg potatoes", "8 oz to 1 lb beef" or "1 tsp to 1 tbsp chilli flakes" and the recipe takes the larger amount, so Groceries lists enough to buy.
- Behind the build: two reviews ran about 125 lines through the old and new code, and "450g or 1 lb", one amount in two measures, stays as written.

## 2026-12-30 · Golden syrup and Marmite find their aisle · 48366255
- For you: golden syrup, treacle, Marmite, redcurrant jelly and tomato purée now go on Groceries in the right aisle with their jar beside them, a jar of salsa or pickles sits with the sauces, and each gets a use-by of about six months to a year At home.
- Behind the build: we compared the old and new code on about 7,300 lines, and two reviews caught treacle-cured salmon being given a year's use-by before it shipped.

## 2026-12-30 · Basil pesto sits with the sauces · f1fd2645
- For you: "1 jar basil pesto" or "passata with basil" now goes on Groceries as the food with its jar beside it, sits with the sauces and gets a use-by of six months to a year At home, while fresh and homemade ones say so and keep a short date.
- Behind the build: we compared the old and new code on 10,812 lines, and three reviews caught homemade pesto already in the kitchen being given six months before it shipped.

## 2026-12-30 · Jam and chutney keep for months · daedc408
- For you: strawberry jam, marmalade, mango chutney, lemon curd and apple butter now sit with the sauces and get a use-by of six months to a year At home, while homemade ones say so on Groceries and keep their short date.
- Behind the build: we compared the old and new code on 469 names, and three reviews caught fresh mango chutney being given a year's use-by before it shipped.

## 2026-12-30 · A jar of passata lists as Passata · 68df3c5f
- For you: a line such as "1 jar passata", "2 jars of pesto" or "1 carton coconut milk" now goes on Groceries as the food with its jars or cartons beside it, passata sits with the sauces, and a jar of honey covers the spoonfuls other recipes need.
- Behind the build: we compared the old and new code on 5,786 lines, and four reviews caught cases such as homemade passata being given a year's use-by before it shipped.

## 2026-12-30 · A packet of tuna stays a packet of tuna · 1bb841b5
- For you: Groceries keeps "Packet Tuna" and "Pot Olives" apart from the fresh ones in your kitchen, and a bottle of oil or pack of butter on the list covers the spoonfuls other recipes need.
- Behind the build: two more reviews of yesterday's change found these cases, and we compared three versions of the code on 3,966 lines.

## 2026-12-29 · A bag of frozen peas lists as Frozen Peas · 34a8d973
- For you: a line such as "1 bag of frozen peas", "2 packs bacon" or "1 punnet strawberries" now goes on Groceries as the food with its packs beside it, so bags from several recipes add up on one line.
- Behind the build: we compared the old and new code on 8,626 lines, and two reviews caught a jar of garlic being listed as fresh cloves before it shipped.

## 2026-12-29 · "Peas (frozen)" lists as Frozen Peas · 645d4616
- For you: import or type a line such as "1 cup peas (frozen)", "400g tomatoes (canned)" or "500g beef (minced)" and Groceries lists Frozen Peas, Canned Tomatoes or Ground Beef, so you buy the right thing.
- Behind the build: we compared the old and new code on 3,703 lines, and two reviews caught unchanged recipes being offered as updated before it shipped.

## 2026-12-29 · Dried fruit and mushrooms keep for months · 1e36b2db
- For you: dried apples, figs, porcini and the like At home now get a use-by of about six months to a year, and so do raisins, sultanas and prunes, so Kitchen reminds you at the right time.
- Behind the build: the figures come from USDA FoodKeeper, and two reviews caught fresh strawberries beside dried cranberries getting the dried fruit's six months before it shipped.

## 2026-12-29 · Frozen peas list in the freezer aisle · f33ada75
- For you: "frozen peas" or "chopped frozen spinach" now goes on Groceries as Frozen Peas or Frozen Spinach in the freezer aisle, and "chopped dried apricots" as Dried Apricots, so you buy the right thing.
- Behind the build: the new checks failed on the old code first, and two reviews caught "beef, partially frozen" listed as frozen beef and washed mushrooms listed as dried before it shipped.

## 2026-12-29 · Minced beef lists as mince · 00bc5f6a
- For you: a line such as "500g minced beef" or "500g lamb, minced" now goes on Groceries as Ground Beef or Ground Lamb, so you buy the right thing.
- Behind the build: we compared the old and new code on 4,659 lines, and two reviews caught cooked chicken listed as raw mince and mince at home matching ground cinnamon before it shipped.

## 2026-12-29 · Finely chopped onion adds up with onions · 01c4f58f
- For you: a line such as "1 finely chopped onion", "100g roughly chopped walnuts" or "2 lightly beaten eggs" now goes on Groceries as the food itself, so it adds up with your other recipes.
- Behind the build: we compared the old and new code on more than 19,000 lines, and two reviews caught "finely minced beef" turning into plain beef before it shipped.

## 2026-12-29 · Packed brown sugar adds up with brown sugar · 07367019
- For you: a line such as "1 cup packed brown sugar", "1 cup lightly packed basil leaves" or "100g slightly softened butter" now goes on Groceries as the food itself, so it adds up with your other recipes.
- Behind the build: we checked 700 packed lines against the same lines without the packing and all matched, and a review caught packed dried basil listed as fresh before it shipped.

## 2026-12-29 · Honey, packed sugar and fresh leaves keep their own amount · b6834e0a
- For you: type or import a line such as "salt, 1/4 cup honey", "salt, 1 cup packed brown sugar" or "salt, 1 cup fresh basil leaves" and Groceries lists each food with its own amount.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught fresh leaves listed as dried before it shipped.

## 2026-12-29 · Cups, weights and bunches stay with their own food · 681cee26
- For you: type or import a line such as "salt, 1/2 cup sugar", "butter, 100g sugar" or "salt, 1 bunch parsley" and Groceries lists each food with its own amount.
- Behind the build: we compared the old and new code on 9,000 lines, and a read of the changes caught a fresh bunch of mint listed as dried before it shipped.

## 2026-12-29 · "1 or 2 onions" means enough onions · 79816d58
- For you: type or import "1 or 2 onions", "100-150g flour" or "1-1½ cups milk" and the larger amount is used, so Groceries lists 2 onions, 150 g of flour and enough milk.
- Behind the build: we compared the old and new code on more than 39,000 lines, and reviews caught "2 - 7g sachets yeast" losing its 2 before it shipped.

## 2026-12-29 · Saved "about 2 onions" scales with the servings · 1933dc1d
- For you: change the servings on a recipe you imported earlier and lines such as "about 2 onions" now change with it on the recipe page, while cooking and in Add to groceries, and "1 and 1/2 cups" imports as one and a half.
- Behind the build: the new checks failed on the old code before passing on the new, and reviews caught "about 93/7 ground beef" turning into 40 of them before it shipped.

## 2026-12-29 · Saved recipes with "about 2 onions" list 2 onions · c9955733
- For you: recipes you imported earlier with amounts such as "about 2 onions" or "about 200g flour" now add 2 onions and 200 g of flour to Groceries.
- Behind the build: we replayed 3,078 lines through the older import to see what it had saved, which showed the flour case, and reviews caught "5-spice powder" losing its 5 before it shipped.

## 2026-12-29 · ".5 kg" is half a kilo · 063f7838
- For you: type or import ".5 kg flour" or ".25 tsp salt" and the amount is read as half a kilo and a quarter of a teaspoon, so Groceries lists 500 g of flour.
- Behind the build: we compared the old and new code on 30,192 lines, and reviews caught ".500 g flour" shrinking to half a gram before it shipped.

## 2026-12-29 · Plan waits for your recipes · 57d87d68
- For you: Fill the week for me now waits until your recipes have loaded, and if they can't be loaded Plan says so and offers Try again in Week and Month.
- Behind the build: the new rules failed on the old code before passing on the new, and a review caught Try again vanishing from a full week while it loaded.

## 2026-12-29 · Try again in Plan and collections · 067c1295
- For you: if your recipes can't be loaded, choosing a meal in Plan or opening a collection now says so and offers Try again, with your library safe behind it.
- Behind the build: the new check failed on all three screens it opens before passing on the fix, and a review caught Try again flashing an empty library while it loaded.

## 2026-12-29 · "About 2 onions" means 2 onions · 45026b89
- For you: type or import "about 2 onions", "approx 200g flour" or "paprika 1 tsp/5 ml" and the amount is read as an amount, so Groceries lists 2 onions, 200 g of flour and paprika.
- Behind the build: we compared the old and new code on more than 17,000 lines, and reviews caught "about 70 percent dark chocolate" turning into 70 of them before it shipped.

## 2026-12-29 · Spoonfuls and cloves stay with their own food · 45b59753
- For you: type or import a line such as "salt, 3 cloves garlic" and Groceries lists the salt and 3 cloves of garlic, and "salt, 1 tsp paprika" keeps its teaspoon with the paprika.
- Behind the build: we compared the old and new code on 26,489 lines, and reviews caught "olive oil, 2 tbsp to serve, salt" losing its 2 tbsp before it shipped.

## 2026-12-29 · Plan's New Year week fits on one line · ebdaf65f
- For you: the week across New Year now reads "28 Dec – 3 Jan" at the top of Plan, with Month beside it as in every other week.
- Behind the build: the new check failed on the old code before passing on the new, and a review added two more, one of them for a week across the Islamic New Year.

## 2026-12-29 · Weights stay with their own food · 07d64fcc
- For you: type or import a line such as "salt, 200g onions" and Groceries lists the salt and 200 g of onions, with weights like 1.3kg, "200 grams", "half a pound" and "half a bunch" all understood.
- Behind the build: a review ran the lines through the import as well as the list, and found the weight going to the salt before it ever reached Groceries.

## 2026-12-29 · Weekly dinners reach Groceries sooner · 7cd09e2d
- For you: the card for your plan in Groceries now counts your weekly dinners as soon as they fall in the next seven days, and follows meals you plan on another device while it's open.
- Behind the build: the new checks failed on the old code before passing on the new, and a review caught a dish cooked at lunch and planned again for dinner losing its ingredients before it shipped.

## 2026-12-29 · Groceries keeps up with the day · 594b27d7
- For you: open the app in the morning and Groceries is already on today: "Use tomorrow" has become "Use today", and the cards for your plan and your kitchen follow the new day.
- Behind the build: the new checks failed with the refresh switched off before passing with it on, and a review caught Plan's week strip relying on a refresh we had tidied away.

## 2026-12-28 · Juice of a lemon means a lemon · d43051ab
- For you: when a recipe says "juice of 1 lemon" or "zest of 2 limes", Groceries now lists the lemons or limes to buy, with the right number.
- Behind the build: the new checks failed on the old code before passing on the new, and reviews caught "juice of 2 lemons (6 tbsp.)" listing one lemon before it shipped.

## 2026-12-28 · Bunches, weights and squeezed lemons · 6cda3331
- For you: when a recipe says "salt, pepper, juice of 1 lemon", "salt, 1 bunch spring onions" or "salt, 200g onions" in one line, Groceries now lists each food, with the right number, bunch or weight.
- Behind the build: the new checks failed on the old code before passing on the new, and reviews caught a kilo of red and white onions being counted wrongly before it shipped.

## 2026-12-28 · Onions and lemons make the list · 94bb750b
- For you: when a recipe says "salt, pepper and 1 onion" or "lemon, salt and pepper" in one line, Groceries now lists each food, with the right number of onions, lemons and limes.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught ".5 tsp salt" hiding the foods beside it before it shipped.

## 2026-12-28 · Garlic counted the way recipes write it · 4ce9c67b
- For you: when a recipe says "salt, pepper, 2-3 garlic cloves", "half a garlic clove", "one bay leaf" or "a head of garlic" in one line, Groceries now lists each food with the right number.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught "one half garlic clove" being read as one and a half before it shipped.

## 2026-12-28 · Garlic makes the list too · c08bb226
- For you: when a recipe says "salt, pepper and 2 garlic cloves" or "salt, pepper, 2 bay leaves" in one line, Groceries now lists each one, with the right number of cloves and leaves.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught ground cloves going missing beside garlic powder before it shipped.

## 2026-12-28 · Two seasonings, two rows · 3b67f559
- For you: when a recipe says "salt, paprika" or "butter, plus extra virgin olive oil" in one line, Groceries now lists both, each on its own row.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught "2 large pepper, olive oil" turning into black pepper before it shipped.

## 2026-12-28 · A collection gets its recipes back · f26f67de
- For you: if a collection's list of recipes gets damaged, the app now puts it back from its own spare copy or from a backup you import, and Export backup tells you when a collection couldn't be read.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught a repair that could have removed collections from your other devices before it shipped.

## 2026-12-28 · Every seasoning in the line makes the list · 45178313
- For you: when a recipe says "olive oil, salt and pepper" or "dried basil, oregano and thyme" in one line, Groceries now lists each of them on its own row.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught a garlic and parsley butter At home hiding the plain butter a plan needs before it shipped.

## 2026-12-28 · Honey cheddar keeps its own date · b73b42c2
- For you: "honey cheddar", "black pepper parmesan", "stilton with honey" and "cream cheese with sweet chilli sauce" now sit with the dairy and eggs in Groceries and get about a week At home, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught "honey cheddar & scrambled eggs" getting a year before it shipped.

## 2026-12-28 · Salt and pepper both make the list · 73e9f728
- For you: when a recipe says "salt and freshly ground black pepper", Groceries now lists Salt and Black Pepper, one row each, and adds them up with your other recipes.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught "salt and 1 small pepper" turning into black pepper before it shipped.

## 2026-12-28 · Flavoured cheese keeps its date in any shape · e122d8cc
- For you: "honey halloumi kebabs", "honey halloumi nuggets" and "black pepper eggs free range" now sit with the dairy and eggs in Groceries and get about a week At home, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught "honey halloumi pesto marinated" getting a year before it shipped.

## 2026-12-28 · A backup can bring a damaged recipe back · 07d656f1
- For you: if a recipe on your iPhone can't be read, Export backup now tells you, and importing an older backup brings that recipe back with the notes, rating, photos and cook history your iPhone still has.
- Behind the build: eight new checks failed on the old code before passing on the new, and two reviews caught a recipe stored twice losing part of its details before it shipped.

## 2026-12-28 · A restore brings back every recipe, or tells you · 8616ca6d
- For you: Import backup now saves all the recipes in your file together, and if your iPhone is out of space it tells you, keeps your library as it was, and lets you try again.
- Behind the build: three new checks failed on the old code before passing on the new, and two reviews caught a recipe that had failed to save earlier being skipped before it shipped.

## 2026-12-28 · Backups wait until your recipes are loaded · 0c991d3c
- For you: if your iPhone can't read your recipes for a moment, Export backup and Import backup now stop, tell you, and leave your library as it is, so you can try again with everything safe.
- Behind the build: new checks showed the old code saving an empty backup and replacing a rating and notes, then passed on the new code, and two reviews read the change before it shipped.

## 2026-12-28 · Honey halloumi keeps its own date · 0d3f9e7e
- For you: "honey halloumi", "black pepper halloumi", "sesame paneer" and "salt & pepper halloumi fries" now sit with the dairy and eggs in Groceries and get about a week At home, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught "olive oil and 1 or 2 eggs" getting a year before it shipped.

## 2026-12-28 · Your recipes stay on screen if loading stumbles · 2175856d
- For you: if your iPhone can't read your recipes for a moment, RecipeFinder now tries again by itself, keeps the recipes you were looking at, and offers a "Try again" button when it needs you.
- Behind the build: seven of the new checks failed on the old code before passing on the new, and two reviews caught erased recipes staying on screen after a Reset before it shipped.

## 2026-12-28 · Salt & pepper halloumi keeps its own date · 3f796b52
- For you: "salt & pepper halloumi", "honey & mustard halloumi" and "salt & pepper eggs" now sit with the dairy and eggs in Groceries and get about a week At home, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews compared thousands of food names to confirm every date stayed the same or got more cautious.

## 2026-12-28 · Flavoured cheese and eggs keep their own date · 0aa9b63d
- For you: "salt & pepper halloumi with sweet chilli sauce", "chilli & lime paneer in curry sauce" and "Honey & Co feta with walnuts" now sit with the dairy and eggs in Groceries and get about a week At home, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews compared thousands of food names and led to extra checks for crackers, honey and spice pastes.

## 2026-12-28 · Garlic on one row, however a recipe words it · df20f0e9
- For you: "3 plump garlic cloves", "garlic cloves peeled and finely chopped" and "2 x garlic cloves" now add up with the rest of your garlic in Groceries, and "1 garlic bulb" lists as Garlic, 1 head.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught "garlic bulb & cloves" losing its cloves before it shipped.

## 2026-12-28 · Cheese and eggs keep their own date under a shop's name · fe4e2233
- For you: "M&S brie with walnuts" and "Marks & Spencer halloumi with sweet chilli sauce" now sit with the dairy and eggs in Groceries and get about a week At home, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and thousands of food names were compared on both to confirm every date stayed the same or got more cautious.

## 2026-12-28 · Garlic stays on the list when a recipe offers powder too · e6311d6d
- For you: when a recipe says "3 garlic cloves or 1 tsp garlic powder", Groceries now lists the garlic, in cloves, and adds it up with the garlic from your other recipes.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught "or garlic paste and ginger" losing its ginger before it shipped.

## 2026-12-27 · Garlic cloves on one row · cf5c26e5
- For you: when an imported recipe says "3 garlic cloves" and another says "3 cloves garlic", Groceries now adds them up on a single Garlic row, and garlic cloves you have At home count for both.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught garlic at home hiding frozen garlic cloves before it shipped.

## 2026-12-27 · Cheese and eggs with nuts or beans keep their own date · 81562ad3
- For you: "brie with walnuts", "halloumi and sesame seeds", "feta with chickpeas" and "eggs with peanut butter" now sit with the dairy and eggs in Groceries and get about a week At home, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews caught "feta and cashew nuts" still getting six months before it shipped.

## 2026-12-27 · Ricotta, feta, brie and cooked eggs keep their own date · 17cdcc15
- For you: "ricotta in tomato sauce", "feta with honey", "brie with honey" and "eggs poached in tomato sauce" now sit with the dairy and eggs in Groceries and get about a week At home, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and a review caught boiled eggs in olive oil still getting a year before it shipped.

## 2026-12-27 · Garlic by weight on one row · e20d2ffd
- For you: when one planned recipe weighs its garlic and another counts cloves, "From your plan" in Groceries now adds them up in cloves on a single Garlic row.
- Behind the build: the new checks failed on the old code before passing on the new, and all 11,935 plans of one or two built-in recipes with garlic were compared before and after.

## 2026-12-27 · Garlic with a swap on one row · eaa96cdb
- For you: when a recipe says "garlic (or 1 tsp garlic powder)", its cloves now cover the spoonful of garlic another planned recipe needs, so "From your plan" in Groceries shows a single Garlic row.
- Behind the build: the new checks failed on the old code before passing on the new, and every pair of the 352 built-in recipes was compared before and after.

## 2026-12-27 · Garlic, milk and flour on one row · acbefa92
- For you: when one planned recipe needs garlic by the clove and another by the spoon, "From your plan" in Groceries now shows a single Garlic row for more of your meals. Milk, flour, sugar and oil get the same tidy-up.
- Behind the build: the new checks failed on the old code before passing on the new, and every pair of built-in recipes the change could touch was compared before and after.

## 2026-12-27 · Eggs, mozzarella and bean curd keep their own date · 77b384fc
- For you: "eggs and black bean sauce", "mozzarella cheese in tomato sauce", "spinach and paneer in curry sauce" and bean curd now sit with the fresh food in Groceries and get the food's own use-by date At home, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and about 6,000 made-up food names were compared before and after to catch any date that grew longer.

## 2026-12-27 · Tofu strips, bites and steaks keep tofu's date · f80f6dde
- For you: sesame tofu strips, honey tofu bites, marinated tofu and more now get tofu's own use-by date At home, about a week, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and a review caught "tofu with canned or cooked chickpeas" getting a tin's date before it shipped.

## 2026-12-27 · Flavoured tofu keeps its own date · 17f41b31
- For you: sesame, black pepper and honey tofu, and tofu with sesame seeds or noodles, now get tofu's own use-by date At home, about a week, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and about 9,000 made-up food names were compared before and after to catch any date that grew longer.

## 2026-12-27 · Every kind of tofu keeps its own date · c0a2e1f3
- For you: firm, silken, smoked and marinated tofu now get tofu's own use-by date At home, about a week, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and a second review caught "tofu in cubes" getting too short a date before it shipped.

## 2026-12-27 · Eggs, soft cheese and tofu keep their own date · eb731b48
- For you: "tofu in black bean sauce", "eggs with hot sauce" and "mozzarella with tomato sauce" now sit with the tofu, eggs and cheese in Groceries and get the food's own use-by date At home, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and about 17,000 made-up food names were compared before and after to catch any date that grew longer.

## 2026-12-27 · Plaice, burgers and ribs find their aisle · 3fbf01e7
- For you: plaice, hake, kippers, scampi, burgers, kebabs, ribs and more now sit with the fresh fish and meat in Groceries, with or without a sauce, and get the food's own use-by date At home, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews made sure chicken burgers and turkey meat balls keep the shorter date of the poultry.

## 2026-12-27 · Fresh food with a sauce keeps its own date · 6eab9a92
- For you: "chicken with hot sauce", "cod & tomato sauce" and "meatballs in tomato sauce" now sit with the fresh meat and fish in Groceries and get the food's own use-by date At home, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and about 19,000 made-up food names were compared before and after to catch any date that grew longer.

## 2026-12-27 · Fresh food in a sauce keeps its own date · 5a481357
- For you: fish, chicken and meat in a sauce, like "cod in hot sauce", now sit with the fresh fish and meat in Groceries and get the food's own use-by date At home, so "Use soon" reminds you in time.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews made sure tins, jars and frozen food keep their own dates.

## 2026-12-27 · Food in oil lists as the food · a1067931
- For you: recipe lines like "white anchovy fillets in vegetable oil" and "feta in extra virgin olive oil" now go on your Groceries list as the anchovies and the feta, with fresh fish at the fish counter.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews compared old and new names on hundreds of recipe lines.

## 2026-12-27 · Fish packed in oil, on the right shelf · 84930090
- For you: recipe lines like "anchovies, packed in oil", "oil-packed tuna" and "tuna (in spring water)" now list with the tins in Groceries, and fish marked fresh, chilled or for frying stays at the fish counter.
- Behind the build: 26 example lines failed on the old code before passing on the new, and two reviews caught three ways fresh fish could have been taken for a tin.

## 2026-12-27 · Tinned fish keeps like a tin · 5b176583
- For you: tuna, anchovies, sardines and mackerel in oil now get a use-by date to match a tin when you put them away, so "Use soon" points you to the food that needs eating first.
- Behind the build: three checks failed on the old code before passing on the new, and two reviews had us add one more so other jars keep their own dates.

## 2026-12-27 · Recipes you delete stay deleted · 8390af5c
- For you: the app now double-checks which built-in recipes it has already given you, so the ones you delete stay gone, and Reset still brings the full collection back.
- Behind the build: four new checks failed on the old code before passing on the new, and two reviews tested the change against new installs, repaired libraries and Reset.

## 2026-12-27 · Tinned fish finds its shelf · 649749ca
- For you: "tuna in spring water", "anchovies in olive oil" and "sardines in tomato sauce" now sit with the tins in Groceries, and tuna in water or brine gets a use-by date to match a tin.
- Behind the build: 15 checks failed on the old code before passing on the new, and two reviews made sure fish marked fresh or smoked stays with the seafood.

## 2026-12-27 · Tins on the tins shelf, whatever they're packed in · 930d4a65
- For you: recipe lines like "tuna, canned in water", "canned pineapple in juice" and "tomatoes, canned and chopped" now list by name with the tins in Groceries, so you head straight to the right aisle.
- Behind the build: 15 checks failed on the old code before passing on the new, and two reviews caught a line where the tin belonged to another food.

## 2026-12-27 · Your plan asks for what's really gone · 12d0142c
- For you: when you share a kitchen across your devices, Groceries now asks for a food your plan needs even if its old use-by date is still saved, so dinner has everything it needs.
- Behind the build: four new checks failed on the old rule before passing on the new, and two reviews made sure food you track with a note still counts as at home.

## 2026-12-27 · A fresh start for your recipes · 665eabe0
- For you: when your recipe list is empty, Recipes now invites you to add one with a single button, and clears any search first so your new recipe shows right away.
- Behind the build: a new test failed on the old screen before passing on the new, and a review caught that a leftover search could hide the recipe you had just added.

## 2026-12-27 · Dried sage, dill and tarragon on the spice shelf · e9d564e5
- For you: dried sage, dill, tarragon and dried green chillies now list by name with the dried spices in Groceries, so you pick up the jar your recipe asks for.
- Behind the build: 12 checks failed on the old code before passing on the new, and two reviews compared every built-in ingredient line before and after.

## 2026-12-26 · Clear kitchen clears the lot · 20d66236
- For you: clearing your kitchen now also takes any use-by dates left in Use soon after their food had gone, along with their reminders, so you start fresh.
- Behind the build: four new checks failed on the old code before passing on the new, and two reviews made sure items you track with a note stay put.

## 2026-12-26 · One egg or six, one line · 96fa4d71
- For you: Groceries now adds up "egg" and "eggs", "lemon" and "lemons" and many more on one line, and the eggs you have At home count for recipes that need just one.
- Behind the build: running all 352 built-in recipes through the real code showed which foods were splitting, and two reviews kept a jar of jalapeños apart from a fresh one.

## 2026-12-26 · Calmer wording across the whole app · 813f3786
- For you: collections, imports, stores, menus and reminders now read like everyday sentences, matching your recipe screens.
- Behind the build: a check that reads the wording of every screen found 44 capitals to change, and now covers each new screen from its first build.

## 2026-12-26 · Carrots counted the way you buy them · a204bd77
- For you: when a recipe asks for a cup of chopped or grated carrot, Groceries now tells you how many carrots to pick up.
- Behind the build: the new checks failed on the old code before passing on the new, and two reviews made sure ready-cut carrot strips keep their own measure.

## 2026-12-26 · Fresh chillies with the fresh vegetables · 293a7c31
- For you: serrano, jalapeño and Scotch bonnet peppers now list under Produce in Groceries, and new ones you put At home get a use-by date that suits fresh chillies. Dried chillies stay with your spices.
- Behind the build: 23 checks failed on the old code before passing on the new, and two reviews caught an early version treating "chilli peppers, dried" as fresh.

## 2026-12-26 · Calmer wording on every recipe screen · 7446d632
- For you: titles, buttons and labels on your recipe screens now read like everyday sentences, and the first cooking badges name the Made it button exactly as you see it.
- Behind the build: a check that reads the screens' wording found 40 capitals to change, and now runs on every build so new screens keep the same style.

## 2026-12-26 · Kilos and grams, added up for you · efaa112b
- For you: when Groceries has 2 kg of flour and a recipe adds 500 g, you now see one line of 2500 g. Litres and millilitres, and pounds and ounces, add up too, and your meal plan counts them together.
- Behind the build: 31 checks failed on the old code before passing on the new, and two reviews made sure your pinned staples keep their own amount and very large amounts are never short.

## 2026-12-26 · Cooking timers that answer every tap · 62a71909
- For you: cooking timers are easier to tap, and Clear, Stop and Add 1 minute stay put while the clock counts down, so your tap lands the first time.
- Behind the build: a new test caught the timer's menu being rebuilt every second while open; it failed on the old menu before passing on the new.

## 2026-12-26 · Filters that come off with one easy tap · 8af6665d
- For you: above your recipes, tap anywhere on a filter to take it off, and Clear all is easier to hit too.
- Behind the build: a new test failed on the old, smaller buttons and again with Clear all switched off, before passing on the new ones.

## 2026-12-26 · Pickled onions on a line of their own · adf6fc34
- For you: when a recipe asks for pickled onions, garlic or red cabbage, Groceries lists the jar on its own line under Canned & Jarred, and your fresh onions keep their own count.
- Behind the build: 3 tests failed on the old code before passing on the new, and two reviews caught early versions giving foods that spoil quickly the long date of a jar.

## 2026-12-26 · Your whole recipe, clear of the Save button · e8382726
- For you: when you add or import a recipe, Save now sits below it, so every ingredient and step stays readable as you scroll. Done works the same way after you cook.
- Behind the build: the new check failed on both old screens before passing on the new, and all 34 screenshot tests passed with the change in.

## 2026-12-26 · A clearer hint when no recipe matches · f0f87baa
- For you: when your filters match no recipe, the hint now names the Clear all button exactly as you see it above the list.
- Behind the build: 3 checks failed on the old wording before passing on the new, and one of them now reads this screen's capitals on every build.

## 2026-12-26 · Your own foods stay after a fresh start · 5945ed5d
- For you: after you Reset the app, foods you add to At home yourself, like Nan's chutney, are still there the next time you open it, and so are the ones you bring back from a backup.
- Behind the build: 3 tests failed on the old code before passing on the new, and a review made sure your foods stay if you go back to an older build.

## 2026-12-26 · Removing a recipe, clear at every text size · b8ab3721
- For you: when you remove a recipe, the question now grows with your text size and the recipe's name, so Remove Recipe and Keep It are always in view and "Don't ask me again" is easier to tap.
- Behind the build: a new test failed 8 checks on the old screen before passing on the new, and two reviews caught an early version hiding the checkbox at larger text sizes.

## 2026-12-25 · All your onions on one line · 447d6971
- For you: small, medium and large onions now add up on one line in Groceries, a cup of chopped onion counts as a whole one, and tomatoes are listed without their size too.
- Behind the build: 7 tests failed on the old code before passing on the new, and two reviews caught an early version letting tinned tomatoes at home hide a fresh one a recipe needs.

## 2026-12-25 · Two foods on one line, each in its place · cc6f9d85
- For you: when a recipe line names two foods, like canned tomatoes and beef mince, Groceries keeps the beef with the meat, and canned peas and carrots stay with the tins.
- Behind the build: 9 checks failed on the old code before passing on the new, and all 2,467 ingredient names in our recipes list exactly as before.

## 2026-12-25 · Canned tomatoes with the tins · 3c329aae
- For you: canned tomatoes, mandarins, creamed corn and other tinned food now sit under Canned & Jarred in Groceries, right where you'll find them in the shop, and fresh ones stay with the fruit and vegetables.
- Behind the build: 21 checks failed on the old code before passing on the new, and a review caught an early version calling beef mince canned when the same line mentioned canned tomatoes.

## 2026-12-25 · One line for a herb and its leaves · ed8bb984
- For you: when one recipe asks for a handful of coriander leaves and another for a bunch of coriander, Groceries adds them up on one line, and mint, parsley, basil and dill do the same.
- Behind the build: 2 tests failed on the old code before passing on the new, and two reviews led us to read "tender stems" and a single leaf the same way.

## 2026-12-25 · Bay leaves of any size, together · fcaae800
- For you: small, medium and large bay leaves now add up on one line in Groceries, and your plan's "at home" count shows each food once.
- Behind the build: 11 checks failed on the old code before passing on the new, and a review caught an early version letting dried bay leaves at home hide fresh ones a recipe needs.

## 2026-12-25 · Dried herbs by their own name · 7444aeb6
- For you: when a recipe uses dried basil, mint, parsley, rosemary or thyme, Groceries now lists it as dried, with the spices, and fresh herbs keep their own line; dried chillies do the same.
- Behind the build: 38 checks failed on the old code before passing on the new, and we compared all 2,466 ingredient lines in our recipes before and after.

## 2026-12-25 · Chilli flakes with the spices · 10e9c1a2
- For you: chilli flakes, crushed chillies and gochugaru now sit with the dried spices in Groceries, right where you'll find them in the shop, and fresh chillies stay with the vegetables.
- Behind the build: 18 checks failed on the old code before passing on the new, and a review caught an early version moving crushed chilli oil and Kashmiri chilli chicken to the spices too.

## 2026-12-25 · The last thing on your list, clear of Done · 010dd159
- For you: scroll to the end of your list in shop mode and the last item now always stops above the Done button, easy to read and tick.
- Behind the build: a new check failed on the old layout before passing on the new, and we scrolled a list of 95 things to its end 6 times to measure the gap.

## 2026-12-25 · One line for bay leaves · f3bb5016
- For you: when one dinner needs a bay leaf and another needs bay leaves, Groceries now adds them up on one line, and the same goes for curry, pandan and lime leaves.
- Behind the build: 4 tests failed on the old code before passing on the new, and a review caught Put away updating the wrong line when both spellings were At home.

## 2026-12-25 · One line for bell peppers · c2f297c1
- For you: when one dinner needs 2 red bell peppers and another needs 227 g of them, Groceries now adds them up and lists whole peppers on one line, ready to pick up.
- Behind the build: 8 checks failed on the old code before passing on the new, and two reviews caught early versions listing jarred peppers as fresh.

## 2026-12-25 · Canned soup and canned drinks, each in their aisle · eea362ca
- For you: a can of cheddar cheese soup now lists under Canned & Jarred in Groceries, and a can of Coke Zero or tonic lists under Beverages.
- Behind the build: 28 checks failed on the old code before passing on the new, and two reviews caught early versions filing Goose Island Ale with the tins.

## 2026-12-25 · Fresh herbs by the bunch · ac5beb8b
- For you: when one dinner needs a bunch of coriander, another a handful and a third some to serve, your plan now adds it to Groceries once, in bunches, while ground coriander keeps its own line.
- Behind the build: 7 new tests cover it, and two reviews both caught a bunch hiding crushed coriander seed, which now stays on your list.

## 2026-12-25 · One line for garlic · e231217b
- For you: when one dinner needs 4 cloves of garlic and another needs a teaspoon of it, your plan now adds garlic to Groceries once, in cloves, while garlic powder keeps its own line.
- Behind the build: 3 checks failed on the old code before passing on the new, and we compared the lists of all 352 bundled recipes before and after.

## 2026-12-25 · Tins are listed with the tins · 4e41a741
- For you: add a recipe that needs a can of tomatoes or bamboo shoots and Groceries now lists it under Canned & Jarred, while fresh tomatoes stay under Produce.
- Behind the build: 4 checks failed on the old code before passing on the new, and two reviews ran the rule over all 23 canned ingredients in the bundled recipes.

## 2026-12-25 · Cook for 8 tonight, keep the recipe for 4 · 97839e87
- For you: step a recipe up to 8 servings and it stays at 8 on its page while you favourite it, rate it or add a photo, and your saved recipe keeps its own servings for next time.
- Behind the build: 5 checks failed on the old code before passing on the new, and two reviews caught ways a photo or a trip to another tab could still change the servings.

## 2026-12-25 · One line for the oil you pour and the oil you spoon · 1328e582
- For you: when a recipe or your plan needs 125 ml of milk and another tablespoon of it, Groceries now lists milk once, while dried mint and fresh mint each keep their own line.
- Behind the build: we ran the rule over all 352 bundled recipes, and two reviews caught early versions merging foods that you buy separately.

## 2026-12-25 · Missed use-by reminders catch up · b63e7d3f
- For you: open the app and it checks that every use-by date you've set has its "expires tomorrow" reminder, so dates you added before turning notifications on can remind you too.
- Behind the build: 11 new checks cover it, and a review caught that a date set on an older entry would have lost its reminder.

## 2026-12-25 · Use-by reminders keep up across your devices · 8da86f3a
- For you: with iCloud sync on, use up the milk on your iPad and your iPhone drops its "expires tomorrow" reminder once it has synced, and a use-by date you set on one device can remind you on the other too.
- Behind the build: 6 checks failed on the old code before passing on the new, and a review caught a case where two copies of one food could have silenced its reminder.

## 2026-12-25 · Your plan shows at every store · f458d805
- For you: when Groceries is showing Lidl and everything on your list is set to Tesco, the food your plan needs now appears there too, ready to add in one tap, and so does "Still got the chicken breast?".
- Behind the build: a new test walks through both cards at an empty store, and the screenshot tool learned to start its test phone the way our other tests do.

## 2026-12-24 · Your plan's groceries land at the store you're in · f2bbb65f
- For you: when Groceries is showing Lidl and your onions are down for Tesco, adding what your plan needs now puts the missing onions on Lidl's list, and your Tesco line stays as it was.
- Behind the build: 6 checks failed on the old code before passing on the new, and a port of the rules was run on 200,000 random lists to check that nothing is bought twice on one device.

## 2026-12-24 · Shop mode shows what's left to get · f6dc385c
- For you: when you've bought 2 cups of carrots and still need 454 g, shop mode now shows the 454 g that's left, then the whole amount once you tick it.
- Behind the build: 5 checks failed on the old code before passing on the new, and a review added one for a bought item listed last.

## 2026-12-24 · Add a food at the store you're in · d59f87d6
- For you: when Milk is on your list for Tesco and Groceries is showing Lidl, adding Milk now puts it on Lidl's list too, and your Tesco line stays as it was.
- Behind the build: the old rules were run side by side with the new ones to show the gap, and two reviews found the search suggestions needed the same change.

## 2026-12-24 · Adding a food updates the store you're looking at · fc074c66
- For you: when Groceries shows one store and a food is on your list at two, adding more now changes the line in front of you.
- Behind the build: 3 checks failed on the old code before passing on the new, and two reviews read every place that adds to the list.

## 2026-12-24 · The plan counts what you've already bought · 5a05ac6b
- For you: when you've bought 2 onions and your plan needs 5, Groceries now keeps the 2 ticked and adds 3 more to buy, and shop mode shows the 3 that are left.
- Behind the build: 13 checks failed on the old code before passing on the new, and a review traced how two devices share the list over iCloud.

## 2026-12-24 · What you've bought stays ticked · a9b44db4
- For you: when Groceries holds a food under two names, like Zucchini ticked and Courgette still to buy, adding more now goes on the one to buy and the bought one stays ticked.
- Behind the build: 4 checks failed on the old code before passing on the new, and two reviews read every place that adds to the list.

## 2026-12-24 · "Canned, in water water chestnuts" keeps its name · e438fd9d
- For you: name an ingredient "canned, in water water chestnuts" and it now goes on your list as Water Chestnuts, and sugar snap peas and salt cod keep their full names too.
- Behind the build: 17 checks failed on the old code before passing on the new, and two reviews caught "canned, in water salt tuna" turning into "Salt Tuna" in an earlier version.

## 2026-12-24 · A collection lists each food once · 9ab99512
- For you: add a collection to Groceries and "Salt, to taste" and "Salt, for the marinade" now share one Salt line, while notes that say what to buy, like "Tomatoes, canned", stay on your list.
- Behind the build: 7 checks failed on the old code before passing on the new, and reviews caught "Butter, for greasing or oil" losing its oil in an earlier version.

## 2026-12-24 · "Canned, in juice pineapple" keeps its pineapple · 6f2f67cd
- For you: name an ingredient "canned, in juice pineapple" and it now goes on your list as Pineapple, and matches the pineapple you have at home.
- Behind the build: 11 checks failed on the old code before passing on the new, and a comparison of 29,775 pieces of built-in text found every ingredient name unchanged.

## 2026-12-24 · "Fresh (or frozen) peas" keeps its peas · 8a7e6ded
- For you: name an ingredient "fresh (or frozen) peas" and it now goes on your list as Peas, and matches the peas you have at home.
- Behind the build: 9 checks failed on the old code before passing on the new, and a review caught "all-purpose (plain) flour" losing its flour in an earlier version.

## 2026-12-24 · "Bone-in, skin-on chicken thighs" keeps its chicken · 8322e6d5
- For you: an ingredient written as "bone-in, skin-on chicken thighs" now goes on your list as Skin-On Chicken Thighs, and matches the chicken you have at home.
- Behind the build: 9 checks failed on the old code before passing on the new, and a review caught "7 Up" losing its name in an earlier version.

## 2026-12-24 · Clearer names for "boneless & skinless" · 59980c88
- For you: an ingredient written as "boneless & skinless chicken thighs" now goes on your list as Chicken Thighs, and VoiceOver's Add amount button always says which line it's for.
- Behind the build: 11 checks failed on the old code before passing on the new, and a comparison of all 2,467 built-in ingredient names found every one unchanged.

## 2026-12-24 · Groceries feels different when a line is full · ae605d34
- For you: add a food that's already at its limit on your list and your phone gives a warning buzz, with what you typed kept in the field.
- Behind the build: 2 new checks failed with the fix taken out and passed with it in, and a review read every place that adds to your list.

## 2026-12-24 · Light and dark soy sauce each get a line · bdac7601
- For you: when a recipe uses both light and dark soy sauce, Groceries now lists Soy Sauce and Dark Soy Sauce, so you come home with both bottles.
- Behind the build: 24 new checks cover the many ways recipes write the two sauces, and reviews caught "light & dark soy sauce" listing one bottle in an earlier version.

## 2026-12-23 · Groceries names the food, not the prep note · ac404c25
- For you: an ingredient written as "fresh or dried white noodles" now goes on your list as White Noodles, and "peeled and deveined, prawns" as Prawns.
- Behind the build: 12 checks on ingredient names failed on the old code before passing on the new, and a review compared all 2,467 built-in ingredient names.

## 2026-12-23 · A spoonful lists one bottle · 95083d4f
- For you: when several recipes need a spoonful of olive oil or a pinch of salt under the same name, Groceries now lists it once, and the message tells you when everything is already on your list.
- Behind the build: the main checks failed on the old code before passing on the new, and two reviews read every way a recipe reaches your list.

## 2026-12-23 · Collections add the same amounts as a recipe · 6b35c12e
- For you: add a whole collection to Groceries and half a kilo of potatoes now lists as 500 g, and recipes that call for skinless, boneless chicken thighs put Chicken Thighs on your list.
- Behind the build: 13 new checks cover the amounts and names, and two reviews compared the change with every built-in ingredient.

## 2026-12-23 · Collections and Siri tell you when a grocery line is full · 8b367c42
- For you: add a whole collection to Groceries, or ask Siri to add an item, and the reply now says when something is already at its limit on your list.
- Behind the build: 4 new checks failed on the old code before passing on the new, and two reviews read every way an item can be added.

## 2026-12-23 · Groceries tells you when a line is full · d59b6201
- For you: when you add a recipe to Groceries, the message now counts what changed on your list and tells you when an ingredient is already at its limit.
- Behind the build: the new check failed on the old code before passing on the new, and two reviews led to an extra check for scaled grams.

## 2026-12-23 · Grams read as closer pounds · fcdd9591
- For you: in Imperial, 600 g of chicken now reads 1⅓ lb and 510 g of noodles reads 1⅛ lb, so what you buy is closer to the recipe.
- Behind the build: 5 checks failed on the old code before passing on the new, and a review compared every built-in recipe at 1 to 12 servings.

## 2026-12-23 · Small spoonfuls read in teaspoons · de21419a
- For you: cook a big recipe for one and a sixth of a tablespoon now reads ½ tsp, and a share of a pinch reads 1 pinch, ready to measure.
- Behind the build: 10 checks failed on the old code before passing on the new, and a review compared every built-in recipe at 1 to 12 servings.

## 2026-12-23 · Kilos and litres read closer to the recipe · 6cc50904
- For you: in Metric, 1.1 kg of chicken wings now reads 1⅛ kg and 5 cups of water reads 1⅛ L, so what you buy and pour is closer to the recipe.
- Behind the build: the new check failed on the old code before passing on the new, and a review compared every built-in recipe at 1 to 24 servings.

## 2026-12-23 · Imperial amounts read as the nearest measure · 52ef38f0
- For you: in Imperial, 300 g of flour now reads 10½ oz, 18 oz reads 1⅛ lb and 80 ml of milk reads ⅓ cup, so what you weigh or pour is closer to the recipe.
- Behind the build: 17 checks failed on the old code before passing on the new, and a review compared every built-in recipe at several serving sizes.

## 2026-12-23 · Tiny amounts read in measures you have · e1e99ac6
- For you: cook a big recipe for one and its smallest amounts now read as a pinch, a part teaspoon or 1/16 of an onion, ready to measure.
- Behind the build: 17 checks failed on the old code before passing on the new, and a review compared every built-in recipe at each serving size up to its own.

## 2026-12-23 · Cups, pounds and millilitres read as the recipe wrote them · 66ee0fe5
- For you: ⅓ cup of milk now reads ⅓ cup in Imperial and 125 ml reads 125 ml in Metric, and a small amount such as 0.1 lb shows in ounces.
- Behind the build: 17 checks failed on the old code before passing on the new, and two reviews each caught "1 cups" appearing when servings change.

## 2026-12-23 · Pasted lists keep capitalised foods as ingredients · 6eef17fd
- For you: paste a recipe that lists "2 Zwiebeln" or "1 Egg" and those lines land in the ingredients, ready for your shopping list.
- Behind the build: two reviews caught short steps slipping into the ingredients in the first version, and new checks now cover both sides.

## 2026-12-23 · Small amounts show their real size · 09029cd0
- For you: small amounts now read as they are: 1 g of baking soda stays 1 g in Imperial, 0.05 kg shows as 50 g, and a tiny pinch of chilli flakes shows as 1/16 tsp.
- Behind the build: 28 checks failed on the old code before passing on the new, and two reviews caught 0.004 kg slipping through the first version.

## 2026-12-23 · Estimate Amounts reads 1,500 as 1,500 · b6dedda2
- For you: typing "1,500" g in Estimate Amounts now saves 1,500 g, "½" works there too, and small suggestions show in grams or millilitres, such as 4 g for 0.004 kg.
- Behind the build: 18 checks failed on the old code before passing on the new, and two reviews caught "5," losing its amount in the first version.

## 2026-12-23 · Imports read more ways of writing a time in German, French, Italian, Spanish and Portuguese · 7ebe944a
- For you: pasting a recipe that says "Kochzeit: 1 Std. und 30 Min.", "Cuisson : 1h30 à 2h" or "Kochzeit: ca. 30 Min." now fills in the full cook time, and a resting time after "und" or "et" stays out of it.
- Behind the build: 55 checks failed on earlier code before passing on the final version, two reviews caught resting time being counted as cooking time, and the test run caught a slowdown on long pastes before this shipped.

## 2026-12-23 · Imports read times split over several lines · efc7e231
- For you: importing a recipe that shows "1", "hour", "30" and "minutes" on separate lines now fills in 1 hour 30 minutes, and so does a pasted "1:30" with "hours" below it.
- Behind the build: 31 checks failed on earlier code before passing on the final version, and two reviews caught a heading under "between 2 and 3" being read as the time's unit before this shipped.

## 2026-12-23 · Imports read German, French, Italian and Spanish times in full · e1c83fbd
- For you: pasting a recipe that says "Kochzeit: 1-2 Stunden", "Kochzeit: 1.5 Stunden" or "Cuisson : 20 à 25 min" now fills in the full time, taking the longer end of a range.
- Behind the build: 40 checks failed on earlier code before passing on the final version, and two reviews caught "1h30 Portions 4" losing its 30 minutes before this shipped.

## 2026-12-22 · Imports read times split over two lines · fca08df9
- For you: importing a recipe that shows "Cook time: 2" with "hours" on the line below now fills in 2 hours, on web pages and in pasted text.
- Behind the build: 25 checks failed on the old code before passing on the new, and two reviews caught a plan's "Hour 1:" heading being read as the unit before this shipped.

## 2026-12-22 · Oven settings stay out of the timer · 326dfe09
- For you: a step that says "gas mark 4,1 hour" or "180,120 minutes" now offers a timer for the time alone, and a pasted "Prep 30,1 hour cook" fills in 30 minutes of prep.
- Behind the build: 11 test cases failed on the old code before passing on the new, and two reviews caught "24,5 hours" being split in the first version.

## 2026-12-22 · Imports read commas in prep and cook times · 3bb12efd
- For you: importing a recipe that says "Cook time: 1,5 hours" or "Prep time: 1,440 minutes" now fills in the full time, and so do labels such as "Kochzeit" and "Cuisson".
- Behind the build: 40 checks failed on the old code before passing on the new, and two reviews caught an oven temperature being read as part of the time before this shipped.

## 2026-12-22 · Your newest use-by date is the one that counts · 823adaed
- For you: changing a use-by date in At home now also works for a food that came back from a damaged backup: the new date shows, and it alone sets the reminder.
- Behind the build: a reviewer showed that the first two versions could still remind you about the wrong date, so the fix was reworked and new tests failed before it.

## 2026-12-22 · Timers read commas in times · 3f402461
- For you: a step that says "1,440 minutes" or "1,5 hours" now offers a timer for that full time, and prep and cook times written that way read the same.
- Behind the build: 22 test cases failed on the old code before passing on the new, and a review caught ranges such as "1,25-1,5 hours" before this shipped.

## 2026-12-22 · Restored foods remind you again · c3568a72
- For you: restoring a backup now sets up the evening-before reminders for foods with a use-by date you chose, so you hear about them in time to cook them.
- Behind the build: two reviewers found that the first version could also remind you about a date you had since changed, so new tests failed on that version before the fix.

## 2026-12-22 · Backups restore around a damaged use-by row · 28582a5f
- For you: restoring a backup now brings back a food with a use-by date even when part of its entry is damaged, along with the rest of your recipes and lists.
- Behind the build: two reviewers found that the first version could lose track of the date you had set, so new tests now check that your date still counts.

## 2026-12-22 · Backups restore around a damaged recipe amount · b842e63b
- For you: restoring a backup now brings back every recipe even when an ingredient's amount in the file is damaged, and the built-in recipes keep the amounts they came with.
- Behind the build: a reviewer found that the first version could replace a good amount with none, so a new test failed on that version before the fix.

## 2026-12-22 · Recipe times cope with endless text · 302fc40a
- For you: a shared recipe with a damaged, extremely long prep or cook time now opens normally, with the time left for you to add.
- Behind the build: the new test crashed the old code before passing on the new, and two reviewers asked for a test of the longest time the app still reads.

## 2026-12-22 · Backups keep going past a damaged use-by amount · 6613effa
- For you: making or restoring a backup now works even when a food with a use-by date has a damaged amount; the rest of your recipes and lists come through with it.
- Behind the build: five tests failed on the old code before passing on the new, and two reviewers' shared finding keeps a food you track from being removed by mistake.

## 2026-12-22 · Recipe times cope with impossible values · ea4523d8
- For you: a shared recipe or web page with a damaged prep or cook time now opens normally, with the time left for you to add.
- Behind the build: a time counts once it is above zero, and a new test crashed the old code before passing on the new.

## 2026-12-22 · Backups restore around a damaged amount · c78fe153
- For you: restoring a backup now brings back your recipes and lists even when a grocery or At home amount in the file is damaged; an unreadable amount comes back as 1.
- Behind the build: three new tests failed on the old code before passing on the new, and two reviewers' findings kept the lists saved on your device as strictly checked as before.

## 2026-12-22 · Estimate amounts skips impossible suggestions · b2d95274
- For you: Estimate amounts now leaves a row blank for you to fill when the suggested amount is impossibly large.
- Behind the build: a suggestion is kept up to the most a grocery line holds, and three new tests cover impossible, large and second-best suggestions.

## 2026-12-22 · Cooking mode copes with impossible times · 09e3c4c8
- For you: a step with a mistyped, enormous time now opens normally in cooking mode, and everyday times keep their timer button.
- Behind the build: step timers now share one limit with recipe times, and nine test cases cover impossible times and long waits such as a 72-hour cure.

## 2026-12-22 · At home keeps amounts in range · e1d5e15e
- For you: At home now opens normally when a backup or iCloud brings in a damaged amount, and shows it as a number from 1 to 99.
- Behind the build: amounts are kept in range wherever an At home item is loaded, and three new tests failed on the old code before passing on the new.

## 2026-12-22 · Nutrition copes with huge amounts · f838adb3
- For you: a recipe with a mistyped, enormous amount now opens normally, with its Nutrition section in place.
- Behind the build: each ingredient counts for up to a tonne in the sums, and a new test crashed the old code before passing on the new.

## 2026-12-22 · Use-by dates at home have their own home in the code · e9369d35
- For you: At home keeps your use-by dates, sections and ticks exactly as before.
- Behind the build: the rules for setting and dropping a use-by date moved out of the kitchen manager, and three new tests check that changing one food's date leaves every other food's alone.

## 2026-12-22 · Groceries handles very large amounts · ec343cdd
- For you: a recipe with a very large amount, such as 1,000 eggs, now joins your grocery list at the most a line holds, 999.
- Behind the build: amounts are kept in range wherever a grocery line is made, and a new test crashed the old code before passing on the new.

## 2026-12-22 · The meal planner's matching rules have their own home · 8cfa9f3a
- For you: Plan keeps one meal per slot when two devices plan the same night, and planned meals follow a renamed recipe, exactly as before.
- Behind the build: both rules moved out of the meal planner into two small pieces, ten new tests cover which plan is kept and what it takes from the other, and one unused function was removed.

## 2026-12-22 · Groceries keeps the full weight · 295550b6
- For you: grams and millilitres now add up past 999, so 600 g of chicken on your list plus 600 g from your plan reads 1200 g.
- Behind the build: one limit per unit is shared by adding, the plan's card and the amount sheet; the new tests failed on the old code first, then passed.

## 2026-12-22 · The Groceries screen is split into smaller parts · ff8a5a66
- For you: Groceries looks and works as before, on both To buy and At home.
- Behind the build: the switch row, the menus and sharing each moved into their own piece, and six new tests cover when Shop, Quick add and the finished-list confetti appear.

## 2026-12-21 · The grocery list's rules have their own home · ae4e0671
- For you: Groceries adds, ticks, clears and sorts food by store exactly as before.
- Behind the build: the rules for topping up a food, clearing a shop and tagging stores moved out of the list's manager; nine new tests passed on the old code first, then on the new, and six unneeded functions were removed.

## 2026-12-21 · What's at home has its own home in the code · c5fe7f2a
- For you: At home keeps the same sections and order, and putting bought food away works as before.
- Behind the build: the rules for grouping food and putting shopping away moved out of the kitchen manager; four new tests passed on the old code first, then on the new, and three unused functions were removed.

## 2026-12-21 · A planned day's meal order has its own home · 2b2f1089
- For you: Plan lists each day's meals in the same order as before, and keeps the order you drag them into.
- Behind the build: the ordering rule moved out of the meal planner to sit with the meal times it sorts, its eight tests moved with it, and three unused date checks were removed.

## 2026-12-21 · Shopping amounts from your plan have their own home · fd62c178
- For you: Groceries adds up your week's planned meals exactly as before.
- Behind the build: the sums moved out of the meal planner into one small piece; four new tests passed on the old code first, then on the new, covering order, servings, cooked meals and deleted recipes.

## 2026-12-21 · Recipe editor photo slots share one tile · a093af7b
- For you: the recipe editor's photo slots look and work exactly as before.
- Behind the build: the empty main-photo tile and the empty gallery square now draw through one shared piece, so they stay alike as the editor grows; a reviewer checked every size, spacing and label matches the old tiles.

## 2026-12-21 · Web recipe import notes skipped page data · 5d198c70
- For you: importing a recipe from a web page works exactly as before.
- Behind the build: the sweep for swallowed errors is finished; when a page carries a damaged block of recipe data, the app now notes it in its log and moves on to the next block, and a new test checks the recipe is still found.

## 2026-12-21 · Imports from other recipe apps keep a record of skipped recipes · ee356d66
- For you: importing a Paprika or Mela export brings in the same recipes and tells you how many it skipped, as before.
- Behind the build: the sweep for swallowed errors reached other-app imports; each skipped recipe now writes its reason to the app's log, and new tests check a damaged entry is counted while the good ones beside it still import.

## 2026-12-21 · Shared recipes and photo clean-up keep a record of problems · 05ec3a60
- For you: sharing recipes into the app and removing photos work exactly as before.
- Behind the build: the sweep for swallowed errors reached the share hand-off and photo storage; a damaged shared item or a photo file that can't be removed is now written to the app's log, and new tests check the other shared items and photos stay intact.

## 2026-12-21 · Recipe editor fields share one layout · 01b6d2c4
- For you: the recipe editor looks and works exactly as before.
- Behind the build: the editor's seven labelled fields now draw through one shared piece, so they stay consistent as the editor grows; a reviewer and a challenger checked the layout matches line for line.

## 2026-12-21 · Damaged recipe and shopping details are logged · d367b778
- For you: your recipes and shopping list load exactly as before, even when a stored detail is damaged.
- Behind the build: the sweep for swallowed errors reached recipes and shopping items; a damaged optional detail is now written to the app's log, and new tests check it still loads with its default and keeps the details beside it.

## 2026-12-21 · Clearer records when saved data can't be read · fbc4c69a
- For you: recipes and backups load exactly as before, even when a stored detail is damaged.
- Behind the build: part of a sweep for errors the app used to swallow; damaged dietary details and backup fields are now written to the app's log, and new tests check a damaged one still loads the recipe and restores the rest.

## 2026-12-21 · Photos that can't load now say so · bb4b2eb4
- For you: when you add photos to a recipe and one can't be loaded, you're told how many didn't make it, and the rest are still added.
- Behind the build: part of a sweep for errors the app used to swallow; tests cover the message for one, some and all photos failing.

## 2026-12-21 · Steadier sample cooks for screenshots · 4978c091
- For you: your recipes, cook counts and stars work exactly as before.
- Behind the build: the sample cooks used for App Store pictures and tests now stay saved between loads; three new tests check a recipe's cook history is kept by default and written when asked.

## 2026-12-21 · Share card never sent blank · 6bacd9c4
- For you: if your My Cookbook share card ever fails to draw, you see "Try again" instead of sharing an empty picture.
- Behind the build: the card's corner is checked after drawing; a test feeds the app a blank image and expects "Try again", and a challenge review found the gap that test now closes.

## 2026-12-21 · Simpler cookbook share card · aa7ca743
- For you: sharing a My Cookbook page still makes the same picture of your dish, its name, when you made it and your stars.
- Behind the build: the card is now drawn in one pass; the extra redraw that only ever helped a busy test machine moved into the tests themselves.

## 2026-12-21 · Steadier cooking step and share listeners · f015438c
- For you: Next and Back on the cooking Live Activity, and recipes shared into the app, work exactly as before.
- Behind the build: three listeners moved to Swift's async notifications, and a new code check stops the old style coming back.

## 2026-12-21 · Tidier recipe browsing code · 6a1deeee
- For you: tapping a recipe's cuisine still opens every recipe from that cuisine, exactly as before.
- Behind the build: the cuisine browse request moved into its own file beside the recipe filters; its existing tests and a challenge review confirmed nothing changed.

## 2026-12-21 · One path for saving recipe edits · bcb2aa3b
- For you: editing a recipe saves exactly as before — your cook count stays, and a removed photo stays removed.
- Behind the build: edits now share the save code new recipes use; new tests check every field one by one, and a deliberately broken copy proved they catch a lost photo change.

## 2026-12-20 · Tidier recipe saving code · 91d5fe6e
- For you: recipes save, edit and sync exactly as before.
- Behind the build: an unused setup path was removed; a reviewer confirmed every save already goes through the one remaining path.

## 2026-12-20 · Simpler weekly meal copying · 10e7db15
- For you: weekly meals carry into each new week exactly as before, one per meal slot.
- Behind the build: an unused check was removed, and a new test pins that every slot gets at most one copy.

## 2026-12-20 · One list of ingredient describing words · c37b8220
- For you: ingredient names, nutrition, similar-recipe picks and recipe imports read words like "chopped" and "fresh" exactly as before, now from one shared list.
- Behind the build: new tests pin how all four readers treat each shared word, and a script confirmed every list kept the same words.

## 2026-12-20 · One list of test switches · e6d48fa8
- For you: the app works exactly as before; the switches its automated screen tests use now live in one shared list.
- Behind the build: a new check fails the build if a switch is typed by hand, and all four UI test groups passed against the change.

## 2026-12-20 · Tidier layout code · 164b821c
- For you: recipe rows look exactly as before, with their photo size now set in the same place as the recipe cards.
- Behind the build: unused layout settings were removed, and a reviewer confirmed nothing on screen changed.

## 2026-12-20 · Milestones and streak count weeks alike · 88e61949
- For you: your weekly cooking streak and Profile's "weeks in a row" milestones now count weeks the same way, and keep counting where the clocks change at midnight.
- Behind the build: a reviewer found the midnight clock-change case, and new tests for London and Santiago pin both counts.

## 2026-12-20 · One quantity cap per list · 39920648
- For you: Groceries lines still go up to 999 and At home counts up to 99, now each set in one place so every screen agrees.
- Behind the build: new tests pin the At home stepper's top and bottom, and a reviewer confirmed nothing else changed.

## 2026-12-20 · One empty-state look · 2e9b329f
- For you: when a Recipes search finds nothing, the message now matches the app's other empty screens, centred with the same calm spacing.
- Behind the build: a new check, seen failing first, keeps every empty screen on one shared design, and two reviewers confirmed the Plan day card looks the same.

## 2026-12-20 · One loved-recipe score · 0d249d7a
- For you: Discover's favourites and the cook-it-again pick rank your recipes exactly as before, now from one shared score.
- Behind the build: a new test pins how favourites, stars and cooks count, and a reviewer confirmed both orderings are unchanged.

## 2026-12-19 · Groceries reads every unit spelling · d5c681f2
- For you: adding a recipe to Groceries now understands every way a recipe writes its units, so "2 Tbs" or "1 cucharadita" of salt becomes a plain Salt line and half a kilo of potatoes reads 500 g.
- Behind the build: new tests, seen failing first, check each spelling against the app's one unit dictionary, and a reviewer checked every spelling handled before still behaves the same.

## 2026-12-19 · One timer clock · c9261c9b
- For you: cooking timers count down exactly as before, now from one shared clock that every timer screen uses.
- Behind the build: every timer display case moved into one test that was seen failing first, and a reviewer confirmed the shown text is unchanged.

## 2026-12-19 · Tidier kitchen code · 132f44ed
- For you: the kitchen works as before, on leaner code that makes the next kitchen improvements quicker to build.
- Behind the build: six unused pieces of kitchen code were removed after a reviewer searched every target and found no remaining user, and the full test suite passed.

## 2026-12-19 · One list of settings for Reset · 0e9a467e
- For you: Reset now reads every setting from one shared list, so each new setting returns to its default with the rest when you start fresh.
- Behind the build: a test refuses any setting stored outside that list, and two reviewers checked every stored key kept its old name so your choices carry over.

## 2026-12-19 · Chickpea and chickpeas are one food · 790fe189
- For you: Groceries and your kitchen now treat chickpea and chickpeas, snow pea and snow peas as the same food, so adding one shows it as added and tops up the line you already have.
- Behind the build: new tests, seen failing first, check both numbers of every catalogue name; a reviewer checked all 22 catalogue names and found the other 20 unchanged.

## 2026-12-19 · Plan knows crisps aren't salt · 92655498
- For you: Groceries now keeps asking for salt when the only salty thing in your kitchen is a bag of sea salt and vinegar crisps, while salmon fillets and sea salt you have still count as the salmon and salt your plan needs.
- Behind the build: new tests keep foods that contain another food's name apart and still match plurals like salmon fillets; a reviewer and a challenger both caught the plural case, fixed before it landed.

## 2026-12-19 · Groceries spots the same food · f7670b50
- For you: Groceries now recognises courgette and zucchini, aubergine and eggplant as one food when you add, so it shows them as added and tops up the line you already have, while different foods like dark and light soy sauce each get their own line.
- Behind the build: new tests, seen failing first, check each UK and US pair and keep look-alikes apart; a reviewer and a challenger found three gaps that were fixed before it landed.

## 2026-12-19 · Kitchen knows UK and US names · 8ac966fb
- For you: Courgettes, aubergines and rocket in your kitchen now count for recipes that call them zucchini, eggplant or arugula, and the other way round, so "Use soon" and your recipe matches suggest the dishes that use them.
- Behind the build: new tests, seen failing first, check each pair in both directions and keep sweetcorn apart from corn starch and corn oil — the one look-alike a reviewer and a challenger both caught.

## 2026-12-19 · UK and US food names match · 39af5fc3
- For you: Your plan now knows that courgettes, aubergine, rocket and spring onions are the zucchini, eggplant, arugula and green onions in your kitchen, so Groceries skips what you already have and asks about it once.
- Behind the build: new tests check each UK and US pair and keep look-alikes apart (peppers and black pepper, mince and beef mince); a reviewer and a challenger caught those two before it landed.

## 2026-12-18 · Tidier recovery code · f25df0ab
- For you: The code that keeps your recipe library safe if its file can't be read now lives in its own place, so future safety improvements are quicker to make and check.
- Behind the build: a behaviour-preserving move checked by the existing recovery tests (3,160 passed), a reviewer and a challenger, whose one suggestion went in before it landed.

## 2026-12-18 · Photos kept with safety copies · e0ac3ceb
- For you: The safety copies RecipeFinder keeps of your recipe library now hold your recipe photos and profile picture as well, so every copy is complete if your library ever needs rescuing.
- Behind the build: new tests save a large photo, copy and set aside the library, and open the copy with the original gone; they failed first, then passed, and a reviewer and a challenger checked it before it landed.

## 2026-12-18 · Recovery keeps iCloud sync · 49701b1f
- For you: If your recipe library ever has to start afresh because its file can't be read, iCloud sync now stays on and brings your recipes back straight away, and the old file is still kept safe on your device.
- Behind the build: a new test, seen failing first, walks recovery with sync on, off and switched on after unlock, and two reviewers and a challenger checked it before it landed.

## 2026-12-18 · Badge waits for open sheets · b4424c4d
- For you: A new badge now waits until you close what's open, so Quick add and every other sheet stay put while you're using them, and the badge shows as soon as you're done.
- Behind the build: a nightly UI test caught a badge covering Quick add; five new unit tests pin the wait, all four UI test shards passed, and a reviewer and a challenger checked it before it landed.

## 2026-12-17 · Remove from a collection without a long-press · 69e6f6da
- For you: Every recipe in a collection now has its own ⋯ button with Remove from Collection, so tidying a collection takes two taps, and VoiceOver names each button after its recipe.
- Behind the build: a new UI test adds a recipe to a fresh collection and removes it from the ⋯, checking the row is gone within a second, and a reviewer and a challenger checked it before it landed.

## 2026-12-17 · Collection menu · 98126fdc
- For you: Each collection now has a ⋯ button at the top of its page to rename it, change its colour or delete it, so you can tidy your collections without a long-press. Deleting still checks with you first.
- Behind the build: a new UI test creates a collection, renames it and deletes it from the menu, and a reviewer and a challenger found three fixes that went in before it landed.

## 2026-12-17 · Plan menus you can see · 194d07c5
- For you: Every planned meal in Plan now has a ⋯ menu beside it, so moving dinner, repeating it weekly, setting a reminder or taking a meal off is one tap away in both Week and Month, and VoiceOver names each menu after its dish.
- Behind the build: a new UI test, seen failing first, opens a planned dinner's and breakfast's menu and takes them off, and a reviewer and a challenger found four fixes, including a less crowded Month row, that went in before it landed.

## 2026-12-16 · Pin from the menu · 5e8ebf38
- For you: Each Groceries item's ⋯ menu now has Pin, so you can keep a staple on your list without swiping, and VoiceOver tells you which items are pinned. The ⋯ on every Groceries and At home row is easier to tap too.
- Behind the build: a new UI test, seen failing first, pins and unpins an item from its menu and checks every row menu is 44 points square, and a reviewer and a challenger found five fixes that went in before it landed.

## 2026-12-16 · Allergens checked against the FSA list · 3c19ecdb
- For you: Food preferences now spot sulphites in more ingredients — prunes, dried figs, mango and cranberries, dried mixed fruit, pickled vegetables and sausages — so a recipe with them shows "Contains: sulphites" and leaves your suggestions when you avoid them.
- Behind the build: a new test checks 306 everyday ingredient lines against the Food Standards Agency's list of the 14 allergens, and a reviewer and a challenger found four more gaps that were fixed before it landed.

## 2026-12-16 · Owner #46 recipes without pictures · cdb7c59f
- For you: Built-in recipes still waiting for their picture now stay in Settings › Recipes without pictures on every phone, including ones that have had the app for years, and recipes you edit in the editor keep showing everywhere. Moroccan Jackfruit 'Lamb' and Jackfruit Bulgogi Bao Buns are now tagged Vegan.
- Behind the build: tests seen failing first on the old rule, and a reviewer and a challenger found four more cases (amount estimates, "non-vegan", "vegetarian parmesan", quoted meat titles) that were fixed before it landed.

## 2026-12-16 · Remove without a swipe · f461b0f7
- For you: In Groceries › At home, every Use soon item now has a ⋯ menu to change its date or remove it, and each store in Manage Stores has its own delete button, which checks with you before it goes.
- Behind the build: two new UI tests, each seen failing first, remove an item and a store by their new buttons and still by swiping, and a reviewer and a challenger checked it, adding the confirm step and larger tap areas.

## 2026-12-16 · Calmer cooking steps · f29374b5
- For you: Cooking mode moves between steps more calmly: each step glides in gently from the side you're heading to, without the bounce, and with Reduce Motion on it simply fades.
- Behind the build: a new slower, no-bounce page spring is now a design token with tests for its timing, direction and Reduce Motion, and a reviewer and a challenger checked the change, catching a timer button that could start under the wrong step.

## 2026-12-16 · Largest text sizes · fc727429
- For you: With the largest text sizes, every tab reads in full: the Recipes search hint wraps onto as many lines as it needs, Filter and + sit below it, recipe cards and Settings rows keep their whole words.
- Behind the build: five new UI tests run Apple's own accessibility audit on every tab at the largest text size, checking for clipped text, text that ignores your size setting and tap targets too small to hit.

## 2026-12-16 · Food preferences words · 9c977c76
- For you: Food preferences and Discover's Tailor your suggestions card now say everywhere your choices count: Discover, Plan my week, the Fits you filter in Recipes, and the mark on each recipe.
- Behind the build: a test checks each sentence names those places, and a reviewer and a challenger traced every claim to the code before it landed.

## 2026-12-16 · Empty Discover test · 4c70a782
- For you: Everything works as before; this build adds a check that Discover's Add a recipe keeps working when your library is empty.
- Behind the build: a new UI test starts the app with an empty library, seen failing when the button was unhooked, then checks Add a recipe opens the add screen within a second.

## 2026-12-16 · Empty collection picker test · 2acf9c28
- For you: Everything works as before; this build adds a check that a collection's Add a recipe keeps working when your library is empty.
- Behind the build: a new UI test makes a collection with an empty library on screen and checks Add a recipe closes the picker and Filters and opens the add screen within a second; two reviewers' fixes went in before it landed.

## 2026-12-16 · Empty Plan picker test · 6ff24cc0
- For you: Everything works as before; this build adds a check that Plan's Add a recipe keeps working when your library is empty.
- Behind the build: a new UI test opens Plan with an empty library on screen and checks Add a recipe opens the add screen within a second; it failed first without the test switch.

## 2026-12-15 · Add a recipe from an empty collection picker · 0b6003a2
- For you: Adding recipes to a collection when your library is empty now offers Add a recipe, and a search that finds nothing offers Clear search.
- Behind the build: a reviewer and a challenger traced the hand-off from the collection to the add flow sheet by sheet so the add screen always opens.

## 2026-12-15 · Add a recipe from an empty Plan picker · 8cc629f0
- For you: When your library is empty, Plan's recipe picker now offers Add a recipe, and a Smart collection whose last recipe has moved on takes you back to your collections in one tap.
- Behind the build: a reviewer and a challenger checked it; they caught a first-recipe badge that could have gone missing and a button that couldn't fill two collections, both fixed before landing.

## 2026-12-15 · Add items on an empty Groceries list · 25020232
- For you: An empty Groceries list now has an Add items button that opens Quick add, so you can fill it with everyday items in a couple of taps.
- Behind the build: a new UI test failed first without the button; a reviewer and a challenger then tightened the test and kept Quick add one way in at a time.

## 2026-12-15 · Import times read whole · 65151cd8
- For you: Imported and pasted recipes now read time ranges in full when "Serves 4", a "|" or the Ingredients heading follows on the same line, so "45 minutes to 1 hour Serves 4" saves as 1 hour.
- Behind the build: new test cases failed first on the old reader; a reviewer and a challenger then found three more misreads, fixed with tests before landing.

## 2026-12-15 · Siri What's for Dinner says the current name · f26c641c
- For you: Ask Siri what's for dinner and it answers with the recipe's latest name, even when you renamed it on another device and haven't opened the app since.
- Behind the build: a reviewer and a challenger both checked it; they asked for a test of the lookup itself, added before landing.

## 2026-12-15 · Tonight's dinner on Discover follows iCloud · e4ae5975
- For you: A dinner planned for tonight on another device now appears on Discover's Tonight line as soon as it syncs, while Discover is open.
- Behind the build: a reviewer and a challenger checked it and caught a case where a weekly meal you took off could come back, fixed before landing.

## 2026-12-15 · Recipes empty state Show all icon · 15c31eef
- For you: When Fits you sets recipes aside, the Show all button now carries an eye, so it clearly brings them back; the "Add recipes with +" tip sits neatly centred in its card.
- Behind the build: a reviewer and a challenger both checked the change, and the screenshots of both screens were looked at before landing.

## 2026-12-15 · Food preferences in screenshots · 63041034
- For you: The Privacy Policy now explains that your food preferences also tidy your recipe list while Fits you is on, and show on each recipe whether it fits you.
- Behind the build: a new screenshot test seeds a milk-free profile and checks a milk recipe is set aside, then shown marked "Has milk"; two reviewers checked the wording against the code.

## 2026-12-15 · Plan left open across midnight · cd804bdb
- For you: Plan left open past midnight now moves on to the new today by itself, so the day you see is always the right one.
- Behind the build: a reviewer and a challenger both checked the change and agreed one extra refresh was redundant, removed before landing.

## 2026-12-15 · Plan my week across midnight · 28454de4
- For you: Plan my week left open past midnight now moves on to tonight, so a dinner is never planned on a night that's already over.
- Behind the build: a reviewer and a challenger both caught the first version showing a planned card while nothing was saved, fixed with tests before landing.

## 2026-12-15 · Thousands and tin counts in typed ingredients · 9a0a4345
- For you: Typing "1,250 g flour" now saves 1250 g, and "2 400g tins chopped tomatoes" saves 800 g, the same as "2 x 400g tins"; European amounts like "1,5 dl" and "1,500 kg" still read as decimals.
- Behind the build: new tests failed on the old code first; a challenger caught two cases the first fix got wrong, fixed with tests before landing.

## 2026-12-15 · Amounts like 250.5 g keep their value when you edit · cbd00941
- For you: Editing an ingredient now keeps amounts like 250.5 g, 0.004 kg and ⅙ tsp exactly as saved, and sixths show as ⅙ and ⅚ across the app.
- Behind the build: new tests failed on the old code first; a reviewer and a challenger both caught sixths rounding to six decimals, fixed before landing.

## 2026-12-15 · Decimal amounts keep their value when you edit · 0a288018
- For you: Decimal amounts like 1250.3 g now read with a full stop and no thousands comma on every phone, so editing that ingredient keeps the amount you had.
- Behind the build: two new tests failed on the old code before the fix; a reviewer caught a test value that showed as a fraction, swapped before landing.

## 2026-12-15 · Hidden-recipe count in everyday digits · 32dc4084
- For you: Discover's "12 hidden" count, and what VoiceOver reads for it, now use everyday digits whatever language your phone is set to.
- Behind the build: a reviewer and a challenger both caught that the first test couldn't fail on an English simulator, so it now runs on Arabic and French settings and was seen failing on the old code.

## 2026-12-15 · Dates and day numbers in English on every phone · dce3c4a7
- For you: A recipe's "last cooked" line and Plan's day numbers now read in the app's English with everyday digits, whatever language your phone is set to.
- Behind the build: new tests run both on French and Arabic calendars; a reviewer and a challenger each found no defects.

## 2026-12-15 · Day names in English on every phone · 9f36eb21
- For you: Plan's day letters, "Saturday dinner" and "Planned for Wednesday", plus Me's "Cooking since" line, now read in the app's English whatever language your phone is set to.
- Behind the build: new tests run the Plan labels on a French-language calendar and a Buddhist calendar; a reviewer spotted a test that couldn't fail, rebuilt on a UTC+14 clock before landing.

## 2026-12-15 · Store rename when a store changed elsewhere · 71b5b8f3
- For you: In Groceries › Manage Stores, renaming a store that was just deleted or renamed on another of your devices now tells you it changed there, so you know the list is up to date.
- Behind the build: new tests cover every rename outcome — saved, blank name, name in use and store changed elsewhere; a challenger caught the first wording missing the rename case, fixed before landing.

## 2026-12-15 · iPad ingredient checklist in cooking mode · 0f9b6830
- For you: On iPad, the "Gather your ingredients" screen at the start of cooking mode now uses the same large text as the steps, so you can tick off ingredients from across the counter.
- Behind the build: new layout tests pin the iPad and iPhone text sizes; a reviewer and a challenger both caught the tick icon outgrowing its space at large text sizes, fixed before landing.

## 2026-12-15 · Imports keep "2 x 400g" counts · 26c5ce9b
- For you: When an imported recipe lists "2 x 400g tins chopped tomatoes", the ingredient now reads 800 g, so servings, Groceries and conversions use the full amount; tin and cake-tin sizes like "2 x 20cm tins" stay as written.
- Behind the build: a new import sample and nine parser tests failed on the old code before the fix; a reviewer and a challenger both caught sizes being multiplied, fixed before landing.

## 2026-12-15 · Cooking mode on iPad · f9f444f9
- For you: On iPad, cooking mode now shows each step in large, easy-to-read text in a centred column, with the step's ingredients beneath it, so you can follow along from across the counter.
- Behind the build: a new tested layout picks the iPad look only on a full iPad screen, so iPhones look the same as before; a reviewer and a challenger each caught one layout case, both fixed before landing.

## 2026-12-14 · Stores swipe away cleanly · 8d03cf22
- For you: In Groceries › Manage Stores, swiping a store away now closes the gap neatly, and once the last one goes the list shows "No stores yet" under the box where you add one.
- Behind the build: new tests add two stores, swipe each away and check every row still shows something; a reviewer and a challenger found 6 gaps in the test, all fixed before landing.

## 2026-12-14 · Core tasks stay three taps away · fd7fb168
- For you: Starting to cook, planning a meal, adding a recipe's ingredients to Groceries and starting a link import are each checked on every build to stay within three taps of Recipes.
- Behind the build: four new UI tests count the taps for each task and time the plan and groceries confirmations; a reviewer and a challenger caught a button label shared by two controls, fixed before landing.

## 2026-12-14 · Filters and colour themes reach VoiceOver · f65841dd
- For you: Every chip in Recipes › Filter and every colour in Settings › Appearance & theme is now built up front, so VoiceOver reaches the first row of each set; they look and sit just as before.
- Behind the build: the column layout made for Food preferences now also takes a fixed column count, with new unit tests and UI checks for the first chip and swatch; a reviewer and a challenger agreed on two tweaks, both fixed before landing.

## 2026-12-14 · Food preferences chips reach VoiceOver · d7c21d7d
- For you: Every chip in Food preferences — Mushrooms, Coriander and the top diets included — can now be found and chosen with VoiceOver, and the chips sit in the same tidy two columns as before.
- Behind the build: a UI test showed the first chips were drawn but missing from what VoiceOver reads, so the screen now lays its chips out with a new tested column layout; a reviewer and a challenger checked both rounds.

## 2026-12-14 · Dates read the British way · 31162f24
- For you: Plan's days, weeks and months, the "Planned for …" message and the date saved with an imported recipe now read day first — "Monday 30 Nov", "23–29 Nov", "14 Dec 2026" — whatever region your phone is set to.
- Behind the build: new tests set a United States calendar and failed on the old dates before the fix; a reviewer and a challenger checked it, and their 4 catches were fixed before landing.

## 2026-12-14 · Cards drawn one way · 89de33eb
- For you: Cards, bars and buttons across cooking, web search, Add a recipe, collections, At home and welcome now share the app's one card style — and with Reduce Transparency on, every one of them turns solid so text stays easy to read.
- Behind the build: a new check reads every screen file on each push and fails on a card drawn by hand; it failed on the 14 found first, and a reviewer and a challenger each tested it, their 4 shared catches fixed before landing.

## 2026-12-14 · New starter recipes reach your phone · 00848050
- For you: Starter recipes added in an update now arrive on the phone you already use — the 20 new breakfasts appear in Settings › iCloud & data › Recipes without pictures — and a starter you deleted stays deleted.
- Behind the build: 13 new tests cover old and new installs, iCloud sync and two loads at once; a reviewer and a challenger each found a gap (a double add, and sync users waiting too long), both fixed before landing.

## 2026-12-14 · Shared recipe through first run · e28c08ec
- For you: Open a recipe someone shared with you before you've finished the welcome screens, and it waits for you — even if you close the app partway — then opens once you're in, ready to save.
- Behind the build: a new test closes the app mid-welcome and checks the recipe opens after, then cancels and checks it stays gone; a reviewer and a challenger found six gaps, all fixed before landing.

## 2026-12-14 · More starter breakfasts · bc39803e
- For you: New installs come with 20 more breakfasts — porridge, overnight oats, granola, smoothies, eggs several ways, shakshuka, poha and more — each with prep and cook times. They wait in Settings › iCloud & data › Recipes without pictures until their pictures are drawn, and Add to my recipes brings any of them into Recipes now.
- Behind the build: every recipe was written for RecipeFinder and checked by a fact-checker, whose 11 fixes (including an FSA note on smoked salmon) landed first; a new test checks all 20 ship as timed breakfasts.

## 2026-12-14 · Generic recipe titles · d180e99f
- For you: Starter recipes now have plain, descriptive titles — pressure-cooker dishes say "Pressure Cooker", and the milkshake, frappe and cupcakes are named for what's in them — and recipes you haven't changed update to the new titles.
- Behind the build: a new test keeps brand names out of starter titles and another checks old copies pick up the new names; a reviewer and a challenger found two more titles to rename, both done before landing.

## 2026-12-14 · How cheese is counted · 80354bb5
- For you: Recipes › Filter and Settings › Food preferences now say how cheese is counted for Vegetarian, so you know to check labels for rennet.
- Behind the build: one shared line feeds both screens, and a test pins the wording and the cheese rule behind it; a reviewer and a challenger checked it, and the challenger's catch (Food preferences) was added before landing.

## 2026-12-14 · Imported cuisine words · 183781fe
- For you: Imported recipes now show a real cuisine like Thai or Italian, a site's diet words such as Vegetarian or Gluten Free arrive as tags you can filter by, and a course word fills an empty category; older imports stop listing words like Christmas or Healthy as a cuisine.
- Behind the build: a test for each of the owner's example words failed first and passes now; a reviewer and a challenger found three gaps, all fixed before landing.

## 2026-12-14 · Import times read whole · d2e38df8
- For you: Imported recipes now keep the full prep and cook time when a site writes a range like "45 minutes to 1 hour", "1/2 - 3/4 hour" or "1 hr 30 - 2 hrs" next to other details, and a web page that was cut off partway through no longer stalls the import.
- Behind the build: a test for each of the owner's example times failed first and passes now; a reviewer found no defects and a challenger found three gaps, all fixed before landing.

## 2026-12-14 · Lists after unlock · 8b83cb00
- For you: Open the app before unlocking your phone after a restart, and once you unlock, your plan, groceries, kitchen and badges all appear, with iCloud sync running as you set it.
- Behind the build: every list now reloads when the database opens after unlock, which also happens when you return to the app; a reviewer and a challenger found two gaps, both fixed before landing.

## 2026-12-13 · Tonight line at midnight · 725c54da
- For you: Leave Discover open past midnight and the Tonight line moves on to the new day's dinner by itself.
- Behind the build: Discover now listens for the calendar day changing, alongside its refresh when you come back to the app; a challenger found no defects.

## 2026-12-13 · Plans stay linked with iCloud · 7818f5c0
- For you: With iCloud sync on, a planned meal finds its recipe again after the recipe is re-imported, so it keeps its photo, groceries and Made it, and weekly meals carry the recipe's current name.
- Behind the build: plans relink by title once iCloud has finished bringing recipes in; a reviewer and a challenger found two timing gaps, both fixed before landing.

## 2026-12-13 · Notifications are off · 9d5464cb
- For you: When iOS has notifications turned off, setting a meal reminder, a use-by date or a cooking timer now shows "Notifications are off" with an Open Settings button, so you know a reminder needs them.
- Behind the build: one shared card reads iOS's answer without asking and disappears when you allow notifications; a reviewer and a challenger found four gaps, all fixed before landing.

## 2026-12-13 · Readable search ideas · 18863a12
- For you: The Ideas and Recent chips in Search the web now show dark-on-light (or light-on-dark) text on frosted pills, so every suggestion is easy to read and tap.
- Behind the build: the chips now use the app's card surface, which turns solid with Reduce Transparency; a reviewer and a challenger found two gaps, both fixed before landing.

## 2026-12-13 · Clearer titles and badges · 44b3313e
- For you: Screen titles and back buttons are now easy to read in Light mode, VoiceOver can move between badge cards with Next badge and Previous badge, and nutrition shows "<1%" for tiny amounts.
- Behind the build: a new test checks every theme's title contrast in Light and Dark; a reviewer and a challenger found five gaps, all fixed before landing.

## 2026-12-13 · Discover shows what it hides · 54cc8375
- For you: With food preferences set, Discover's chip now says how many recipes it's keeping out, like "22 hidden"; tap it to see each one and why, such as "Has mushrooms", and open any of them.
- Behind the build: the count comes from the same matcher pass that fills the feed, with tests that the list and the feed always agree; a reviewer and a challenger found five gaps, all fixed before landing.

## 2026-12-13 · Recipes shows what fits you · ba68460b
- For you: With food preferences set, Recipes opens on the dishes that suit you, with a "Fits you" filter you can switch off in one tap; then any recipe that clashes says why on its card, like "Has milk".
- Behind the build: Recipes, Discover, Plan and the recipe page share one matcher, tested over every built-in recipe; a reviewer and a challenger found four gaps, all fixed before landing.

## 2026-12-13 · Recipe page shows what's in it · 09025d24
- For you: Every recipe now shows the allergens its ingredients name, like "Contains: gluten, milk", and warns you first when it has something you avoid in Food preferences, such as "Has milk – you avoid this".
- Behind the build: one matcher now drives both Discover and the recipe page, tested over every built-in recipe; a reviewer and a challenger caught three wording and edge cases, fixed before landing.

## 2026-12-13 · Profile matches the app · 306600a
- For you: Profile, My Cookbook and Milestones now wear the app's colour and cards, day and night, so Settings › Profile feels like the rest of RecipeFinder.
- Behind the build: new source checks failed on the old screens first, then passed; a reviewer and a challenger agreed on one test fix, made before landing.

## 2026-12-13 · Restores keep built-in recipes tidy · 3ce614df
- For you: Restoring an older backup or syncing with another device keeps the built-in recipes waiting for a picture in Settings, and a collection's Add Recipes list shows recipes with pictures.
- Behind the build: a second reviewer found both; new tests failed on the previous code first, then passed.

## 2026-12-13 · Built-in recipes waiting for a picture move to Settings · 64a8cb41
- For you: Every recipe you browse in Discover, Recipes and Plan now has a picture. The 30 built-in recipes still waiting for theirs are in Settings › Recipes without pictures, and Add to my recipes brings any of them into your library.
- Behind the build: new tests cover hiding, adding, planning and iCloud and backup merges; a reviewer and a challenger found 7 issues, all fixed before landing.

## 2026-12-13 · What to Test lists app changes · 61530d3
- For you: Each TestFlight build's "What to Test" now lists the changes you can try in the app, so the notes are quicker to read.
- Behind the build: the notes script sets aside commits about tests, CI and build tooling; a reviewer and a challenger ran it over the whole commit history and their catches were fixed before landing.

## 2026-12-13 · Cooking steps show the right half of a split ingredient · f91f886f
- For you: When a recipe lists an ingredient twice for different jobs, like caster sugar for the cake and for the drizzle, a cooking step that says "the drizzle sugar" or "the oil for the rice" now shows just that amount.
- Behind the build: new tests failed on the old code first, then passed; a reviewer and a challenger checked every bundled recipe it changes, and the challenger's two tricky phrasings were fixed before landing.

## 2026-12-12 · Chocolate mousse lists the right chocolate · 451b0ee
- For you: The bundled Chocolate Aquafaba Mousse now asks for 100 g dark chocolate, the amount its method melts and grates, so your shopping list matches what you'll use.
- Behind the build: the new test failed on the old 200 g first, then passed; a reviewer caught a test bug before landing and a challenger found nothing to fix.

## 2026-12-12 · Active filter chips stay in order · 548cd21
- For you: The filter chips above your recipes now stay in a steady order — courses, tags and cuisines A to Z, cook times shortest first and diets as in the filter sheet — so a chip stays where you saw it.
- Behind the build: two new tests failed on the old order first, then passed; a reviewer and a challenger found nothing to fix.

## 2026-12-12 · Filter chips read A–Z · c2abd6c
- For you: In Recipes › Filter, tags and cuisines now read A to Z whatever their capitals, and numbers sort by value, so "5-ingredient" comes before "10-ingredient".
- Behind the build: three new tests cover case and number order; a challenger found nothing to fix and flagged two related lists for follow-up.

## 2026-12-12 · Tag pills show once each · 56927ac
- For you: Recipe rows and recipe pages now show each tag once, and the "+N" count matches the tags you'll see, even on recipes saved before tags were tidied.
- Behind the build: the tag row reuses the same shared tag rule as saving; two new tests cover the pills and the count, and a reviewer's catch (an empty Tags card for blank tags) was fixed before landing.

## 2026-12-12 · Tidy tags show straight after saving · 894e696
- For you: After you save a recipe, its tags show tidy and once each right away, with no restart needed.
- Behind the build: the app's in-memory recipe list now keeps the same tidy tags the store saves; the new test failed on the old code first, and a reviewer and a challenger found nothing to fix.

## 2026-12-12 · Saved recipes keep tidy tags · 6dc331b
- For you: Saving a recipe, or adding recipes from a backup, now stores each tag once, with tidy spacing and empty tags left out.
- Behind the build: one shared tag rule now runs on every recipe save; two new tests failed on the old code first, and a reviewer and a challenger found nothing to fix.

## 2026-12-12 · Recipe tags show once each in the editor · bed4f0d
- For you: Editing a recipe that picked up the same tag twice now shows it once, and tapping × removes it cleanly.
- Behind the build: two small tested helpers now pick the chips to show and what to remove; the new tests failed on the old code first, and a reviewer and a challenger found nothing to fix.

## 2026-12-12 · Restored tags arrive tidy · 235a240
- For you: Restoring a backup onto recipes you already have now leaves out empty tags and tidies stray spaces, so " Spicy" arrives as "Spicy".
- Behind the build: two new tests failed on the old code first; a reviewer and a challenger found nothing to fix and flagged the same tidy-up for recipes a backup adds.

## 2026-12-12 · Recipe tags stay one of each as you type · e95f390
- For you: When you add tags to a recipe, typing "vegan" where "Vegan" is already there keeps the one tag, and the suggestions hide any tag you already have, however it's spelled.
- Behind the build: the tag rules moved into a small tested helper; the new tests failed on the old code first, and a reviewer and a challenger found nothing to fix.

## 2026-12-12 · Restoring a backup keeps your tags tidy · d5d6367
- For you: Restoring a backup onto recipes you already have now recognises a tag however it was typed, so "Vegan" stays one tag instead of gaining a " vegan" twin.
- Behind the build: three new tests failed on the old code first; two reviewers found nothing to fix and noted two older tag tidy-ups for next time.

## 2026-12-11 · Tag filters match however a tag is typed · edb8cf4
- For you: In Recipes › Filter, a tag typed "Vegan", "vegan" or " vegan" now shows as one chip and finds every recipe that has it, the same way Discover reads your tags.
- Behind the build: new tests failed on the old code first; a reviewer and a challenger both caught a chip that could look switched off while its filter was on, fixed before it shipped.

## 2026-12-11 · Discover chapters read cleanly however a recipe is labelled · 1a458cf
- For you: Discover's cuisine and category chapters now have tidy, capitalised titles whatever the spacing or case of your recipes' labels, and "Because you loved" picks up recipes that share a tag even when it was typed differently.
- Behind the build: four new tests failed on the old code first; a reviewer and a challenger each found a gap (spacing inside titles, an untested spelling choice), both fixed before it shipped.

## 2026-12-11 · Names match however they're spaced · 1f66a9e
- For you: Recipe, snack and cuisine names now count as the same whether they're typed with one space or two, so a recipe you already have is recognised on every import, a typed snack finds its emoji, Discover and the filter list agree on cuisines, and Siri says recipe names cleanly.
- Behind the build: one shared name rule replaced two that disagreed; new tests failed on the old code (11 checks), and a reviewer's catch — the cuisine filter still used the older rule — was fixed before it shipped.

## 2026-12-11 · Tapping a shared recipe again reads it fresh · cceeae3f
- For you: If you tap a recipe someone sent you again while it's still opening, for example while it downloads from iCloud Drive, RecipeFinder now starts reading it fresh and shows it once.
- Behind the build: each tap is now held as its own value, so the second tap replaces the first; two new tests failed on the old behaviour, and a reviewer and a challenger found nothing to fix.

## 2026-12-11 · Badges wait for a shared recipe to finish saving · 47e23f7
- For you: Saving a recipe someone sent you that earns a badge now shows the badge celebration once the save sheet has closed, so you see both.
- Behind the build: the badge now waits for the import sheet the same way it waits for the "+" and Made it sheets; a reviewer and a challenger each read the change and found nothing to fix.

## 2026-12-11 · A shared recipe opened on first launch waits for you · 4371437
- For you: Opening a RecipeFinder recipe someone sent you as your very first launch now keeps it safe while you set up, and shows it as soon as you're in.
- Behind the build: the opened file is now held at the top of the app and shown only once; a reviewer caught two timing edges (a newer file and the first-frame swap), both fixed and covered by tests before it shipped.

## 2026-12-11 · Shared recipes open after the sheet you're in · 9b02ce6
- For you: Tapping a shared RecipeFinder recipe while a sheet is open in the app now brings it up as soon as you close that sheet.
- Behind the build: new tests failed on the old code and pass on the new wait; a reviewer and a challenger read the change, and the challenger's catch — the moment between cooking mode closing and Made it opening — was fixed before it shipped.

## 2026-12-11 · Cooking mode reads "1 cup frosting" as frosting · 4e7cd03
- For you: When a step measures something out, like "spread over about 1 cup frosting", cooking mode now leaves out ingredients that happen to be called cups, so Peanut Butter Chocolate Layer Cake's frosting steps stop showing the Reese's cups.
- Behind the build: new tests failed on the old matcher and pass on the new one; a reviewer and a challenger checked it on every bundled recipe, and the challenger's catches — "4 slices bacon" and "2 sticks then simmer" losing their row — were fixed before it shipped.

## 2026-12-11 · Cooking mode knows chocolate chips are the chocolate · 1158a6b
- For you: When a step says "melt the chocolate", cooking mode now shows your chocolate chips, and Chocolate Mousse's folding step shows the cream you whipped instead of the cream set aside to serve.
- Behind the build: new tests failed on the old matcher and pass on the new one; a reviewer and a challenger tried it on every bundled recipe and on tricky imports, and their catches — "chocolate frosting", a separate chocolate bar, white versus dark chips — were fixed before it shipped.

## 2026-12-11 · Cooking mode keeps garnishes for the finish · e184e50
- For you: Cooking mode now shows the cream you cook with on steps like "a quarter of the cream", and keeps cream, sugar or herbs set aside to serve for the steps where you finish the dish.
- Behind the build: new tests failed on the old matcher and pass on the new one; a reviewer and a challenger ran it over every bundled recipe twice, and their catches — serving steps losing their garnish, frying oil read as a garnish — were fixed before it shipped.

## 2026-12-11 · Imported dinners join Plan my week · ce65ff1
- For you: Recipes you import as "Dinner", "Main Course" or "Main Meal" now count as dinners everywhere — Plan my week deals them, Use soon suggests them and your profile counts them when you cook.
- Behind the build: new tests failed on the old rule and pass on the new one shared by all three places; a reviewer and a challenger read the change, and the challenger's catch — "Main Meal" missing — was fixed before it shipped.

## 2026-12-11 · Cooking mode tells same-name ingredients apart · e41c191
- For you: When a recipe lists an ingredient twice, like cream for the ganache and cream for the filling, cooking mode now shows the right one on each step whenever the step says which, and tinned tuna shows up on the steps that use it.
- Behind the build: new tests failed on the old matcher and pass on the new one; a reviewer and a challenger ran it over every bundled recipe twice, and their catches — guesses on steps that didn't say which — now keep both lines instead.

## 2026-12-11 · Profile redesign, slice 3 · fce728d
- For you: Your profile now shows your taste in one clear card and your Milestones — first cook, meals cooked and weeks in a row — with See all for the rest, then Food preferences at the bottom. Dates across your profile read the British way, like "26 Nov".
- Behind the build: new tests pin British dates on any device and calendar and the order of milestones; a reviewer and a challenger read the change, and their catch — years on non-Gregorian calendars — was fixed and checked by CI before it shipped.

## 2026-12-11 · Profile redesign, slice 2 · cdb5460
- For you: My Cookbook on your profile is now a row of photo cards you scroll sideways, each with the day you made it and your stars, and See all opens every page ready to share. Your four latest badges sit beneath as medals, with See all for the rest.
- Behind the build: new tests pin British dates on the cards and that no badge shows twice; a challenger and a reviewer read the change, and their catch — medals too wide for the smallest screens — was fixed and checked by CI before it shipped.

## 2026-12-11 · Cooking mode reads partial amounts · 97a963c
- For you: When a cooking step uses a third, a quarter, most or the last of an ingredient, cooking mode now shows it by name for that step, so you never see the full amount when the step needs part of it.
- Behind the build: new tests failed on the old matcher and pass on the new one, and a new test runs it over every step of every bundled recipe; a challenger read the change and its test catches were fixed before it shipped.

## 2026-12-11 · Profile redesign, slice 1 · 4ca1e90
- For you: Your profile opens with a large photo, your name and the month you started cooking, then your dinners cooked, weeks in a row and recipes saved at a glance. Edit, top right, changes your photo and name together, on calm solid cards.
- Behind the build: new tests pin each number, what counts as a dinner and the "Cooking since" month; a reviewer and a challenger read the change, and their catches — imported dinners not counted and a swipe that could lose a typed name — were fixed and checked by CI before it shipped.

## 2026-12-11 · Seafood Paella and Mandarin Coconut Sponge Cake methods · 135cb26
- For you: Seafood Paella now stirs its parsley into the rice, and the Mandarin Coconut Sponge Cake sweetens its cream with icing sugar, with cornstarch as a handy extra to help it hold its shape.
- Behind the build: new tests failed on the old methods and pass on the new ones; a reviewer checked both recipes against their sources and the cooking-mode ingredient chips.

## 2026-12-11 · Tuna Pasta Bake and Yule Log methods · 9c6cb2d
- For you: Tuna Pasta Bake now boils the pasta, fries every vegetable it lists and uses all the tomato paste, and the Yule Log finishes with a whipped-cream filling and a ganache bark, ready to chill and serve.
- Behind the build: new tests failed on the old methods and pass on the new ones; a fact-checker and a challenger read both recipes, and their catch — bake times written for raw pasta — was shortened before it shipped.

## 2026-12-11 · Settings audit, slice 2b · dd848c4
- For you: iCloud sync, Backup & restore, Import from another app, Ask before deleting and Reset each have their own row under Settings › iCloud & data, so every one is a tap away. The iCloud sync row tells you whether sync is running or starts the next time you open the app, and About links the open-source licence.
- Behind the build: new tests pin each row, the Reset confirmation and the delete switch's direction; a reviewer and a challenger read the change, and their catches — an iCloud row that missed your switch and could say On before syncing started — were fixed and checked by CI before it shipped.

## 2026-12-11 · nameKey everywhere · e43c33a
- For you: Sharing a recipe you already have no longer saves a second copy when its name ends in a stray line break, and asking Siri to open or cook a recipe finds the one you meant.
- Behind the build: new tests reproduce both cases and failed on the old code; a reviewer and a challenger read the change and found no defects.

## 2026-12-11 · Settings audit, slice 2a · a058c87
- For you: The Privacy Policy and Terms of Service now open with one tap from Settings, and About RecipeFinder shows your version and whether AI recipe import is ready on your iPhone.
- Behind the build: new tests check the legal documents open from the main Settings list and that support email has one home; a reviewer and a challenger read the change, and their small catches — a missing tap feel and a test that could miss an unreachable policy — were fixed before it shipped.

## 2026-12-11 · Settings audit, slice 1 follow-up · 0f95b62
- For you: The Units row on Settings lines up with its neighbours, and VoiceOver now reads which units you're using.
- Behind the build: a challenger's two catches on slice 1 — a shorter row and a hidden unit hint — were fixed and checked by CI before it shipped.

## 2026-12-11 · Settings audit, slice 1 · 9737fef
- For you: Settings is tidier — Units and Keep screen awake now sit right on the main list, and everything is grouped into General, iCloud & data, Support and About, so each setting is a tap away.
- Behind the build: new tests pin the Settings groups and check the retired screens are gone; a reviewer and a challenger read the change, and their catches — a Units row that crowded at the largest text sizes and read twice in VoiceOver — were fixed before it shipped.

## 2026-12-10 · Recipes in our own words, batch 14 · 05b7e59
- For you: Every bundled recipe now has a freshly written method — the last five, including Instant Pot Chana Dal, Apam Balik and Thai Banana Pancakes, join the rest with clear steps and handy tips.
- Behind the build: a new test checks that all 332 bundled recipes are written in our own words; a fact-checker and a challenger read the last five, and their catches — a dal step showing ingredients already used and a greasing step showing the filling butter — were fixed before it shipped.

## 2026-12-10 · Recipes in our own words, batch 13 · e024b07
- For you: Twenty-five more bundled recipes, from Thai Green Curry Chicken and Beef Lo Mein to Matcha Scones and Masala Chips, have freshly written methods with clear steps, °C temperatures and metric sizes.
- Behind the build: a test checks every rewrite against its original text; a fact-checker and a challenger read all 25, and their catches — a cake that finished with strawberries nobody saved, doneness checks for pho and shawarma chicken, and steps that showed a whole ingredient where only part was used — were fixed before it shipped.

## 2026-12-10 · Recipes in our own words, batch 12 · 397cb44
- For you: Twenty-five more bundled recipes, from Tofu Stir Fry and Bhindi Masala to Vietnamese Egg Rolls and Baked Malaysian Curry Wings, have freshly written methods with clear steps, °C temperatures and metric sizes.
- Behind the build: a test checks every rewrite against its original text; a fact-checker and a challenger read all 25, and their catches — a cookie oven nudged 5°C too hot, cupcake steps that didn't say which butter and flour, and icing, iced-tea and sauce steps that showed ingredients already used — were fixed before it shipped.

## 2026-12-10 · Recipes in our own words, batch 11 · d4720b2
- For you: Twenty-five more bundled recipes, from Sichuan-Style Braised Tofu and Chicken Pot Pie to Yule Log and Oat Milk Tangzhong Bread, have freshly written methods with clear steps, °C temperatures and metric sizes.
- Behind the build: a test checks every rewrite against its original text; a fact-checker and a challenger read all 25, and their catches — a tangzhong step that showed the dough's flour in cooking mode, doneness checks for drumsticks and meat pies, and a tofu that should boil, not simmer — were fixed before it shipped.

## 2026-12-10 · Recipes in our own words, batch 10 · 2b1494c
- For you: Twenty-five more bundled recipes, from Vegan Bao Buns and Tomato Tofu Soup to Biang Biang Noodles and Vietnamese Rice Paper Rolls, have freshly written methods with clear steps, °C temperatures and metric sizes.
- Behind the build: a test checks every rewrite against its original text; a fact-checker and a challenger read all 25, and their catches — butter, sugar and oil steps that hid their amounts in cooking mode and a boiling step that showed the dough's water — were fixed before it shipped.

## 2026-12-10 · Safer chicken and meat prep · 9c5a707
- For you: Ten bundled recipes, including Chicken 65, Sticky Asian Wings and Lamb Chops, now have you pat raw chicken and meat dry instead of washing it, which keeps germs from splashing round your kitchen.
- Behind the build: a test reads every bundled step and note for washing raw poultry or meat; a food-safety reviewer found two more cases and a challenger checked the rest before it shipped.

## 2026-12-10 · Centred tab titles · f355619
- For you: Recipes, Plan, Groceries, Discover and Settings now have their titles centred at the top, for a cleaner, balanced look.
- Behind the build: a design test keeps the title header centred, and screenshots of every tab were checked before it shipped.

## 2026-12-10 · Recipes in our own words, batch 9 · 69b856d
- For you: Twenty-five more bundled recipes, from Seafood Paella and Japchae to Chapati and Matcha Steamed Cake, have freshly written methods with clear steps, °C temperatures and metric sizes.
- Behind the build: a test checks every rewrite against its original text; a fact-checker and a challenger read all 25, and their catches — a frying time that lost "per side", a bun rolled from the wrong edge and oil steps that showed every oil in cooking mode — were fixed before it shipped.

## 2026-12-10 · Recipes in our own words, batch 8 · d852759
- For you: Twenty-five more bundled recipes, from Mapo Tofu and Pad See Ew to Pandan Kaya Milk Buns and Chocolate Kunafa, have freshly written methods with clear steps, °C oven temperatures and metric tin sizes.
- Behind the build: a test checks every rewrite against its original text; a fact-checker and a challenger read all 25, and their catches — oil steps that showed the whole amount in cooking mode and an old tip to rinse raw chicken — were fixed before it shipped.

## 2026-12-10 · Recipes in our own words, batch 7 · 8b9cb3e
- For you: Twenty-five more bundled recipes, from Hotteok and Japanese Milk Buns to Beijing Beef and Matcha Pound Cake, have freshly written methods with clear steps, °C oven temperatures and metric tin sizes.
- Behind the build: a test checks every rewrite against its original text; a fact-checker and a challenger read all 25, and their catch — a lychee jelly step that showed both agar amounts in cooking mode — was fixed before it shipped.

## 2026-12-10 · Recipes in our own words, batch 6 · 721271e
- For you: Twenty-five more bundled recipes, from Bao Buns and Scallion Pancakes to Seafood Laksa and Black Sesame Rugelach, have freshly written methods with clear steps, °C oven temperatures and metric tin sizes.
- Behind the build: a test checks every rewrite against its original text; a fact-checker and a challenger read all 25, and their catches — a mousse step that melted all the chocolate and a refresh history that would have come out short — were fixed before it shipped.

## 2026-12-10 · Recipes in our own words, batch 5 · d8e6940
- For you: Twenty-five more bundled recipes, from Tandoori Chicken and Lemon Drizzle Cake to Masala Chai and Meat Lasagne, have freshly written methods with clear steps, °C oven temperatures and doneness checks.
- Behind the build: a test checks every rewrite against its original text; a fact-checker and a challenger read all 25, and their catch — a Haleem step that showed the full water amount in cooking mode — was fixed before it shipped.

## 2026-12-10 · Recipes in our own words, batch 4 · 409ca96
- For you: Twenty-five more bundled recipes, from Chicken Mei Fun and Char Kway Teow to Matcha Cupcakes, have freshly written methods with clear steps, °C oven temperatures and doneness checks.
- Behind the build: a test checks every rewrite against its original text; a fact-checker and a challenger read all 25, adding a cooked-through check to the wings and keeping amounts out of steps so they scale with servings.

## 2026-12-10 · Recipes in our own words, batch 3 · f9535d2
- For you: Twenty-five more bundled recipes, from Red Lentil Dal and Chicken Pad Thai to Chimney Cake, have freshly written methods with clear, friendly steps and oven temperatures in °C.
- Behind the build: every rewrite is checked against its original text by a test; a fact-checker and a challenger read all 25 and their catches, like a missing oven preheat, were fixed before it shipped.

## 2026-12-10 · Inbox taste tags key · e843cf9
- For you: Your taste profile on Me counts imported recipes toward Quick, Spicy, Comforting, Baking or Fresh even when their tags came in with a stray line break.
- Behind the build: five new test cases failed first on the old code and pass with the fix; a challenger traced it and found no defects.

## 2026-12-10 · Inbox Settings tab · c8fcd49
- For you: Settings now has its own tab at the end of the tab bar, with your Profile at the top — photo, name, food preferences, cookbook and badges — and every setting below it.
- Behind the build: UI tests open everything through the new tab; two independent reviews found a badge celebration could clash with a Settings alert, fixed before landing.

## 2026-12-10 · Inbox taste category key · 6acf328
- For you: Your taste profile on Me counts imported soups as comforting and baked desserts as baking even when their course came in with stray spacing.
- Behind the build: five new test cases failed first on the old code and pass with the fix; a challenger traced it and found no defects.

## 2026-12-10 · Inbox plan recipe name key · a976d65
- For you: A planned dish finds its recipe even when its name came in with stray spacing, so its photo, groceries and Made it stay linked.
- Behind the build: a new test failed first on the old code and passes with the fix; a reviewer traced every caller and found no defects.

## 2026-12-10 · Inbox use soon planned names · 8bea224
- For you: The Use soon line on Plan recognises a dish you've already planned this week even when its name came in with stray spacing, so it suggests something new instead.
- Behind the build: a new test failed first on the old code and passes with the fix; a reviewer traced it and found no defects.

## 2026-12-10 · Inbox saved course-word cuisines · ce79d21
- For you: Recipes you imported a while ago with a course like "Dinner" in place of a cuisine now show no cuisine, so the cuisine filter and Globetrotter count real cuisines; anything you typed yourself stays as you wrote it.
- Behind the build: a new test failed first on the old code; a reviewer and a challenger each caught the same two issues in the first draft, both fixed before landing.

## 2026-12-09 · Inbox plan deck dinner key · 3dac8f4
- For you: Plan my week and the Use soon line on Plan recognise imported mains and soups even when their course came in with stray spacing, so they're offered for dinner.
- Behind the build: two new tests failed first on the old code and pass with the fix; a reviewer and a challenger found no defects.

## 2026-12-09 · Inbox discovery category chapters · 2a5f71a
- For you: Imported recipes of the same course, like desserts or soups, now sit together in one discovery chapter, and "Because you loved…" ranks dishes from the same course a little higher.
- Behind the build: two new tests failed first on the old code and pass with the fix; a challenger traced both.

## 2026-12-09 · Inbox discovery cuisine key · 162f821
- For you: Recipes you import with the same cuisine now sit together in one discovery chapter, and "Because you loved…" suggestions match on cuisine more reliably.
- Behind the build: three new tests pin the rule; a challenger traced each one failing on the old code.

## 2026-12-09 · Inbox plan deck cuisine key · 5572e1b
- For you: Plan my week keeps your dinners varied even for imported recipes whose cuisine came in with stray spacing, so you won't get the same cuisine two nights running.
- Behind the build: three new tests pin the rule and the card's reason line; a challenger traced each one failing on the old code.

## 2026-12-09 · Inbox course words kept as imported cuisine · 86c9682
- For you: Recipes you import come in with their real cuisine, like Italian or Thai, even when the page labels it "Dinner" or "Main Course", so the cuisine filter and the Globetrotter badge stay true to what you cook.
- Behind the build: new tests failed first on the old import; a reviewer and a challenger found joined labels like "Lunch/Dinner", which were fixed and tested before landing.

## 2026-12-09 · Inbox cuisines tried counts real cuisines · 460d7bd
- For you: The Globetrotter badge counts the cuisines you cook, like Thai or Italian, so a main and a dessert no longer count as two cuisines. Badges you've earned stay yours.
- Behind the build: a new test failed first on the old count; a reviewer and a challenger checked it, and earned badges are pinned by a test.

## 2026-12-09 · Inbox name-linked plans re-point to their recipe · cdb5997
- For you: Planned meals for a recipe you re-imported find it again, so they show its photo, add its ingredients to your groceries and keep its new name when you rename it.
- Behind the build: new tests failed first; a reviewer and a challenger both spotted that a half-synced library could link a plan to the wrong dish, so linking waits for the whole library.

## 2026-12-09 · Inbox plan names follow a renamed recipe · ff86415
- For you: Rename a recipe and your planned meals and meal reminders use the new name straight away, on every device.
- Behind the build: a reviewer and a challenger both found plans synced in later kept the old name; that was fixed and tested before landing.

## 2026-12-09 · Inbox difficulty label · b64fd0a
- For you: Imported recipes get their difficulty right more often — a page that says "Difficulty: Easy" next to its ingredients or other details now comes in as easy, and a sentence that happens to mention difficulty no longer sets it.
- Behind the build: new tests failed first on the old reading; a reviewer and a challenger both found real page layouts the first version dropped, fixed and pinned before landing.

## 2026-12-09 · Inbox glued web text, label left side · 99c281a
- For you: More website recipe times come in right — "1 hr 30 - 2 hrs" or "45 MINUTES TO 1 HOUR" now read as the full time even when the page runs the next detail straight on.
- Behind the build: new tests failed first on the old reading; a challenger found a page layout the first version summed into a time the page never gave, fixed and pinned before landing.

## 2026-12-09 · Inbox glued web range end · 437302e
- For you: Recipe times from websites that give a range, like "Cook time: 45 minutes to 1 hour", now come in as the longer time even when the page runs the next detail straight on, so your timers plan for the full cook.
- Behind the build: new tests failed first on the old reading; a reviewer and a challenger each found a page layout the first version read wrong, both fixed and pinned before landing.

## 2026-12-09 · Inbox web label unit word-break · 6dda87e
- For you: Recipe times from websites read more carefully — a time label followed by "5 mint leaves" or "2 minced garlic" no longer turns an ingredient into minutes, and times written "between 1 and 2 h" now come in.
- Behind the build: new tests failed first on the old reading; a reviewer and a challenger both found a capital-letters recipe page in our test library that the first version missed, fixed and pinned before landing.

## 2026-12-08 · Inbox cleanHTML omitted close tags · 350682b
- For you: More recipe websites come in cleanly — pages written in shorthand or capital-letter HTML now keep each ingredient, servings and time on its own line, and hidden page code stays out of your recipe text.
- Behind the build: new tests failed first on the old reading; a reviewer and a challenger traced every case by hand and in a port of the code, and the one cosmetic gap they spotted was fixed before landing.

## 2026-12-08 · Inbox cleanHTML cell gluing · 8afe1e5
- For you: Recipes from websites that lay out their details in a table or a list of labels, like "Serves | 4" or "200g | flour", now keep each value with its label, so servings and ingredients come in right.
- Behind the build: new tests failed first on the old reading; a reviewer caught a difficulty label the first version lost and CI caught a row break the second swallowed, both fixed and pinned before landing.

## 2026-12-08 · Inbox non-breaking spaces in web times · 4a124d3
- For you: Recipes from websites that space their times with special typeset spaces, like "1½ hours" or "45 min – 1½ hrs", now fill in the right time for your timers and Quick Meals.
- Behind the build: new tests failed first on the old reading; a reviewer and a challenger both caught one wrong test expectation and the challenger found more space characters to cover, all fixed before landing.

## 2026-12-08 · Inbox Two ways into Settings · 72e02de
- For you: Settings now has one home — the gear at the top left of You, one tap from your avatar.
- Behind the build: a new test failed first while two ways in existed, and a reviewer and a challenger checked every UI test that opens Settings now goes through the gear.

## 2026-12-08 · Inbox web label "Prep time: 1h30" · dcc1007
- For you: Recipes saved from a website that write a time like "Prep time: 1h30" or "Cook time: 1 hr 30 - 2 hrs" now fill in the right time, an hour and a half or two hours.
- Behind the build: new tests failed first on the old reading; a reviewer and a challenger found two ways real web pages could still trip it up, both fixed and pinned before landing.

## 2026-12-08 · Inbox glyph fraction on a range's right side · f9ac5ee
- For you: Recipes that give a time like "Cook time: 45 minutes to 1½ hours" or "1 - 1 1/2 hours" now fill in an hour and a half, and web recipes written "1½ hours" or "½ hour" get their time too.
- Behind the build: new tests failed first on the old reading, and a reviewer and a challenger each tried dozens of tricky times against the new rule without finding a wrong answer.

## 2026-12-08 · Inbox text label "Cook time: 1h30" · c8a48c0
- For you: Pasted or scanned recipes that write a time like "Cook time: 1h30" or "1 hr 30 - 2 hrs" now fill in the right time, an hour and a half or two hours, ready for your timers and Quick Meals.
- Behind the build: new tests failed first on the old reading, and a reviewer and a challenger found three ways a stray number could be counted as minutes, all fixed and pinned before landing.

## 2026-12-08 · Inbox label vs bare range rule · 3441578
- For you: A recipe time written high to low, like "Cook time: 25 min - 15 min", now counts as 40 minutes wherever it appears, so timers and Quick Meals read it the same way.
- Behind the build: two competing fixes were weighed by a challenger and a reviewer; the one that never shortens a saved recipe's time won, and a new test failed first on the old label reading.

## 2026-12-08 · Inbox At home search render · 654dbe6
- For you: Typing in the Groceries search box is much quicker — ingredient suggestions keep up with every letter, on both To buy and At home.
- Behind the build: a new speed test took over 5 seconds for one typed word before the fix and passes well inside its budget after it, and a challenger spotted that the slow part was the ingredient search itself.

## 2026-12-08 · Plan week Month dots · b312ea8
- For you: Plan's Month shows a small dot under each day for every breakfast, lunch or snack you've planned, beside the dinner photo, and VoiceOver reads each meal by name.
- Behind the build: new tests pin one dot per meal and every meal in the spoken label, and a challenger noticed the month screenshot had no dots to check, so the UI test now plans a breakfast first.

## 2026-12-07 · Plan week Fill the week · d8eb8a0
- For you: "Fill the week for me" now sits under the day's meals as Plan's one big button, and suggests a dinner for each free night. Your shopping list lives in Groceries, where the "From your plan" card turns the week into a list.
- Behind the build: tests pin when the button shows (a free night ahead) and when it doesn't, and two independent reviewers led to a larger button, clearer Help text and some unused code removed.

## 2026-12-07 · Plan week Use soon · 38a2ecb
- For you: When something in your kitchen is going off soon, Plan suggests a dinner that uses it in one quiet line under a free day — tap it and it's that day's dinner, with Undo.
- Behind the build: new tests pin mains only, food preferences, nights already taken and dishes already planned, and two independent reviewers caught a build break and a dish that could be suggested twice, fixed before landing.

## 2026-12-07 · Plan week header · df44f34
- For you: Plan's top line now reads "‹ Dec 7 – 13 ›" with a Month button beside it, so you always see which dates you're planning and the meals sit higher on the screen.
- Behind the build: new tests pin the dates in the phone's own time zone, and two independent reviewers caught a test that would fail west of London and a header that could squeeze on small phones, both fixed before landing.

## 2026-12-07 · Inbox Clear past plans · 879f0aa
- For you: Plan keeps itself tidy — meals you didn't cook drop away by themselves after a week, so the ⋯ menu is gone and the Week / Month switch has the whole row. Dinners you cooked stay on their day.
- Behind the build: new tests pin that only meals Plan already hides are tidied, and two independent reviewers caught a cook on another device that might not have synced yet, so tidying waits a week.

## 2026-12-07 · Plan week day strip · 2f42c61
- For you: Plan's week is now a row of days with the picked day's meals underneath — tonight's dinner as a big photo with Cook, then breakfast, lunch and snacks, all on show the moment you open Plan. Hold a meal to move it, repeat it or set a reminder.
- Behind the build: new tests pin every meal showing on its day, the full UI suite ran green on the branch, and two independent reviewers caught a midnight edge case and a lost snack route, fixed before landing.

## 2026-12-07 · Inbox recipe times like 1 hr 30 to 2 hrs · f9dd259
- For you: Recipe times written like "1 hr 30 - 2 hrs" or "1h30-2h" now read as 2 hr, so cards, filters and Today plan around the real time.
- Behind the build: new tests failed first on the old code, and a challenger caught a range on the next line being pulled in, fixed and pinned before landing.

## 2026-12-07 · Inbox label times with a unit range · c90a0b7
- For you: Pasted, photographed and web recipes labelled "Cook time: 45 minutes to 1 hour" or "between 20 and 30 min" now come in as 1 hr and 30 minutes.
- Behind the build: new tests failed first on the old code, and a challenger caught "15 minutes - 2 hours chilling" being read as 2 hours, fixed and pinned before landing.

## 2026-12-07 · Inbox recipe time ranges with units · 4809d19
- For you: Recipe times written like "45 minutes to 1 hour" or "between 20 and 30 min" now read as 1 hr and 30 minutes, so cards, filters and Today plan around the real time.
- Behind the build: new tests failed first on the old code, and a challenger caught "25 min - 15 min rest" being cut to 25, fixed and pinned before landing.

## 2026-12-07 · Inbox pasted recipe times as ranges or clocks · 2416415
- For you: Pasted, photographed and web recipes with times like "Cook 2-3 hours", "Cook time: 1:30" or "1 hour 30 minutes" now come in with the full time.
- Behind the build: new tests failed first on the old code, and a challenger caught a video's chapter timestamps being read as hours of cooking, fixed and pinned before landing.

## 2026-12-07 · Inbox recipe times written as ranges or clocks · e51efe4
- For you: Recipe times like "20 to 30 min" now read as 30 minutes and "1:30" as 1 hr 30 min, so cards, filters and Today plan around the real time.
- Behind the build: new tests failed first on the old code, and a challenger caught "1:30 horas" and "10:00 min" reading far too long, fixed and pinned before landing.

## 2026-12-06 · Inbox text import time amounts · 008076d
- For you: Pasted or photographed recipes with times like "Prep: 1 1/2 hours" or "Cook ½ hour" now come in as the full 1 hr 30 min or 30 minutes.
- Behind the build: new tests failed first on the old code, and a reviewer and a challenger both caught that a "½ cup" in the method could have been read as the cook time, fixed and pinned before landing.

## 2026-12-06 · Inbox one dash-join helper · fe891c2
- For you: Step timers keep reading "gas mark 4 – ½ hour" as half an hour, and recipe times, step timers and ingredient amounts now share one rule for numbers like "1-½".
- Behind the build: a reviewer and a challenger both caught that joining every spaced dash would have set a 4½-hour timer for a gas mark, so the rule stays narrow and that case is pinned by a test.

## 2026-12-06 · Inbox dead after one timer home · 1edfa44
- For you: Behind-the-scenes tidy-up: the retired cooking timer and its saved state are cleared away, so your recipe and cooking timers all run from one place.
- Behind the build: two new tests failed first on the old code, and a reviewer and a challenger checked nothing still reached the old timer before it was deleted.

## 2026-12-06 · Inbox recipe times with a long dash · 7753519
- For you: Recipe times written with a long dash, like "1–¾ hours", now read as the full 1 hr 45 min, so cards, filters and Today plan around the real time.
- Behind the build: three new cases failed first on the old code, and a reviewer and a challenger traced ranges and every bundled time field before it landed.

## 2026-12-06 · Inbox two timer systems in cooking · 86c5825
- For you: Cooking has one set of timers: start one on a recipe page and it follows you into cooking mode as a pill, stays put if iOS closes the app, and offers lengths up to two hours when a recipe has no cook time.
- Behind the build: a test failed first on the old code, and two rounds of a reviewer plus a challenger caught a timer vanishing in cooking mode and one lost on relaunch, both fixed before landing.

## 2026-12-06 · Inbox seed after recovery without iCloud · 9030d8f
- For you: If the app ever has to rebuild its recipe database while you're signed out of iCloud, your starter and built-in recipes come straight back, so your library is ready to cook from.
- Behind the build: new tests failed first on the old code, and a reviewer and a challenger both caught a timing case where two loads could add recipes twice, fixed before landing.

## 2026-12-06 · Inbox plan deck weekly dinners · 3566702
- For you: Plan my week knows your weekly dinners, so a dish you already have every Sunday stays off the cards for your other nights.
- Behind the build: new tests cover weekly dinners, busy nights and lunches, and a reviewer and a challenger steered the fix onto the planner's existing weekly-copy logic.

## 2026-12-06 · Inbox dead code after the design passes · 8810ed6
- For you: Behind-the-scenes tidy-up of cooking stats code the redesigned screens no longer use, keeping the app lean as it grows.
- Behind the build: a reviewer and a challenger confirmed nothing still read the yearly count before it and its tests were removed.

## 2026-12-06 · Inbox shop row key · 7cbf4a7
- For you: Shop mode keeps grouping the same item under one row however it was typed, now through the app's shared name matching so it stays consistent as the app grows.
- Behind the build: a new test pins padded and differently cased names merging within an aisle, and a challenger checked the change is exactly equivalent.

## 2026-12-05 · Inbox whitespace-only unit · b3aa5bd
- For you: Grocery amounts read cleanly everywhere, so "200 g", "2 cups" and a lone "Lemons" look the same on your list, in the shop and in the list you share.
- Behind the build: new tests caught the stray spaces first, then one shared trim fixed every amount, and a challenger traced each case before landing.

## 2026-12-05 · Inbox help meal planning tip · 47287ef
- For you: The Meal planning tip in Help now walks you through Plan as it is today: add a dinner to a free night, fill the week in one go, or tap a day for breakfast, lunch or a snack.
- Behind the build: every button name in the tip was checked against the Plan screen, and a challenger confirmed each claim before landing.

## 2026-12-05 · Inbox shop mode lone one · fb59d3f
- For you: In the shop, an item you need one of shows its name alone, matching your To buy list, so each row reads at a glance.
- Behind the build: a test caught the stray "1" first, the shop screenshot was checked after the fix, and a reviewer plus a challenger found nothing to change.

## 2026-12-05 · Inbox classifier tin · 8e34091
- For you: Groceries now files a cake or springform tin as kitchen kit rather than a tin of food, and a note like "butter, frozen and grated" keeps the butter in its usual aisle.
- Behind the build: new tests caught the old sorting first, and two reviewers plus a challenger traced every case, catching one wrong expectation before landing.

## 2026-12-05 · Inbox import toast copy · 59876c3
- For you: The message after you import or add a recipe reads the same as before, now kept in one tested place so it stays clear as the app grows.
- Behind the build: tests pin the Imported and Added wording and that every save shows a tick; a challenger's catch made the save path accept only success messages before landing.

## 2026-12-05 · Inbox backup file type · d3a92fe
- For you: Backups you save from Settings are now a proper RecipeFinder backup file, so they keep their name and are easy to find and pick again when you restore.
- Behind the build: tests check the backup file type and a byte-for-byte save-and-restore round trip; one of them caught a crash on picking a folder, fixed before landing, and two reviewers checked it.

## 2026-12-05 · Inbox dead code servings · 79de103
- For you: Changing a recipe's servings works as before, with a leaner app underneath.
- Behind the build: two old servings helpers no screen used any more were removed with their tests, and a challenger confirmed nothing still reached them.

## 2026-12-05 · Inbox Made it calm icons · 4ed7fa3
- For you: The Made it sheet's tick, streak and this-week icons now wear your theme colour, so the moment after cooking reads in one calm palette.
- Behind the build: a source test now checks the Made it sheet for stray colours, and a challenger checked the change before landing.

## 2026-12-05 · Inbox import toast glyph · 1b7ed58
- For you: The message at the top of Recipes after you share a recipe in now shows a tick when it's saved, an info mark when you already have it and an alert mark when something went wrong, so you can tell at a glance.
- Behind the build: tests pin each import message to its mark, and a challenger's catch moved the save-failure wording into the tested type before landing.

## 2026-12-05 · Inbox calm ticks · c32a507
- For you: Ticks in Add ingredients, your planned meals and the Recipes import message now wear your theme colour, and a planned meal's card border matches, so every screen reads in one calm palette.
- Behind the build: a source test now checks these screens for stray colours, including theme names that hide a green; a challenger caught the green card border before landing.

## 2026-12-05 · Inbox Plan any meal · 91b3517
- For you: Planning a recipe now shows Breakfast, Lunch, Dinner and Snack right at the top, set to the recipe's own meal, so a breakfast lands on breakfast in one tap and the confirmation says which meal it went to.
- Behind the build: tests check a breakfast planned from a recipe lands on that day's breakfast and leaves dinner alone; a code reviewer and a challenger checked it, and the challenger's toast wording catch was fixed before landing.

## 2026-12-04 · Inbox Groceries row colours · 6d4667c
- For you: Groceries rows read calmer: the In kitchen tag is a clear grey pill, Pin on a swipe is grey, and an item added from search shows a tick in your theme colour.
- Behind the build: a source test now checks both Groceries row files for stray colours; a challenger caught two contrast problems in the first try, fixed before landing.

## 2026-12-04 · Inbox Groceries search Add button · f9cf9a5
- For you: Adding an item from Groceries search keeps the row steady, so the name stays where you're reading it.
- Behind the build: a view test first failed on the old layout and now checks the tick sits in the Add button's own space; a reviewer and a challenger found no defects.

## 2026-12-04 · Inbox Fruits aisle icon · d62ed3f
- For you: The Fruits aisle in Groceries now shows a basket icon.
- Behind the build: a source test now rejects Apple's own logo symbols on any aisle, and a challenger checked the new icon stays distinct from every other aisle.

## 2026-12-04 · Inbox rainbow icons · a97cf11
- For you: The Add a recipe choices, the pin on repeat groceries and the aisle icons in Groceries search now wear your theme colour, so these screens read calmer and the icons stay clear with Increase Contrast in dark mode.
- Behind the build: source tests first failed on the old per-icon colours and now check each icon's colour; a challenger caught a white glyph that faded on a light accent, fixed before landing.

## 2026-12-04 · Inbox accent buttons left · b8ed9fd
- For you: Add snack and the Scan a photo choices now use the app's shared buttons, with your photo library as the clear first choice and PDF or camera right beneath it.
- Behind the build: the source test that flags hand-drawn accent buttons now covers these two sheets too; a challenger found no defects and one title-case fix.

## 2026-12-04 · Inbox accent buttons · 6646641
- For you: The Add button in Groceries search and Start timer on the cook timer now match the app's other buttons, so actions look and feel the same everywhere.
- Behind the build: a new source test flags any hand-drawn accent button so new ones use the shared button; a challenger checked the change and found no defects.

## 2026-12-04 · Inbox aisle icons calm colour · ebc4e43
- For you: Groceries aisle headers and Add ingredients now draw every aisle icon in your theme colour, and each aisle has its own icon, so the list reads calmer and is still easy to scan.
- Behind the build: a source test first failed on the old per-aisle colours and now checks the colour each aisle icon draws in, plus one icon per aisle; a reviewer and a challenger shaped both checks.

## 2026-12-04 · Inbox ingredient group headers · 53bc240
- For you: Ingredient groups like "For the 2 layers" or "SAUCE" now stay as headings when you edit a recipe, with their ingredients kept underneath.
- Behind the build: new tests round-trip groups with numbers, colons, capitals and long names through the editor; a reviewer and a challenger found no defects.

## 2026-12-04 · Inbox dead code meal time sheet · 00a59c9
- For you: Plan keeps working as before, with a leaner app underneath.
- Behind the build: an old meal-time sheet no screen opened any more was removed, and a challenger confirmed nothing in the app or tests still reached it.

## 2026-12-04 · Inbox title row · 60cf0d1
- For you: Each tab's top row is now its title and your avatar, with the tab's own buttons right by what they act on: Filter beside the Recipes search, ••• on the Groceries and Plan switches. Snacks without a recipe are a tap away in the recipe picker.
- Behind the build: a new screen test checks each tab's buttons sit below the title row; two reviewers caught the quick snack path the old menu held, fixed before it shipped.

## 2026-12-04 · Inbox Plan expiry strip food preferences · 1792847
- For you: Plan's Cook before they expire ideas now follow your food preferences, so every recipe it suggests to use up your food fits how you eat.
- Behind the build: new tests check clashing recipes are left out before the three ideas are picked; a reviewer and a challenger found no defects and one test made sturdier.

## 2026-12-04 · Inbox Privacy food preferences wording · 6a6281e
- For you: The Privacy Policy now says your food preferences shape the recipes the app suggests across Discover and Plan my week.
- Behind the build: a legal reviewer checked every claim against the code and a challenger found one more suggestion row to bring in line next.

## 2026-12-03 · Inbox overflow menu and Settings gear · e2800b9
- For you: Each tab's menu now shows Apple's familiar ••• button, and Settings is a tap away from the gear at the top of You.
- Behind the build: a new test keeps the menu icon in place and another taps the gear straight into Settings; a reviewer and a challenger caught three details, fixed before it shipped.

## 2026-12-03 · Inbox Plan my week food preferences · deae24a
- For you: Plan my week now follows your food preferences, so every dish it deals fits how you eat.
- Behind the build: new tests deal whole decks with allergens, diets and dislikes set; a reviewer and a challenger caught three gaps, fixed before it shipped.

## 2026-12-03 · Inbox Discover food preferences · 06c9709
- For you: Discover's Recently cooked row now follows your food preferences too, and when they leave few suggestions, one tap on Show everything fills the feed again while your preferences stay saved.
- Behind the build: new tests check the row filters before it trims to five and when the few-fit note appears; a reviewer and a challenger caught three gaps, fixed before it shipped.

## 2026-12-03 · Inbox What to Test notes · d9a8cf2
- For you: Each TestFlight build again tells you what changed, in its What to Test notes.
- Behind the build: Apple's own error named a symbol it won't accept; new tests check the notes are cleaned and retried in plain text, and a reviewer and a challenger checked the fix.

## 2026-12-03 · Inbox private picture hosts · 11139e3
- For you: Recipe pictures from the web now come from public websites every time, keeping your home network and the devices on it to themselves.
- Behind the build: new tests try every way to spell a local address, names that point home and redirects; a reviewer and a challenger caught four gaps, fixed before it shipped.

## 2026-12-03 · Inbox export zip caps · 21daa9f
- For you: Importing from Paprika or Mela stays smooth with any export file, and a very large library gets a clear tip to export it in smaller batches.
- Behind the build: new tests build crafted zip files that try to unpack far past their size; a reviewer and a challenger caught four gaps, fixed before it shipped.

## 2026-12-03 · Inbox start cooking shortcut · 8071744
- For you: Say "Start cooking" and a recipe name to Siri, or run it from Shortcuts, and RecipeFinder opens that recipe straight into cooking mode, one step at a time, from whichever tab you were on.
- Behind the build: new tests check the request the shortcut sends and its reply while you are already cooking; a reviewer and a challenger traced it from every tab and caught three details, fixed before it shipped.

## 2026-11-29 · Privacy 10.1 beta screenshots · 4f9c49f
- For you: The Privacy Policy now explains how a beta screenshot showing your food preferences is handled, and that you can ask for it to be deleted at any time.
- Behind the build: two privacy reviewers checked the wording against the app and UK GDPR.

## 2026-11-29 · App vision reset food preferences · ab8bc8c
- For you: Tell RecipeFinder how you eat, what to avoid and what you'd rather skip, and Discover suggests recipes that fit; it stays on your device and you can show everything again with one tap.
- Behind the build: new tests check the matcher across diets, allergens and dislikes; a reviewer, a challenger and two privacy reviewers checked the screens and the Privacy Policy.

## 2026-11-29 · App vision reset tabs and You · 2f2fc78
- For you: The app opens on Discover, with tonight's dinner up top and fresh ideas below; Recipes holds your whole library, and your cooking story, badges and Settings live behind your picture in the corner.
- Behind the build: UI tests drive all four tabs and the You sheet; a reviewer and a challenger caught five details, fixed before it shipped.

## 2026-11-29 · App vision reset Plan calendar · 3ff6c19
- For you: Plan is now a calendar — see your week Monday to Sunday or the whole month, tap + to plan a night, and add any recipe to your plan from its page, with Undo if you change your mind.
- Behind the build: new tests pin the week, month grid and add-to-plan; a reviewer and a challenger caught three details, fixed before it shipped.

## 2026-11-29 · App vision reset use-by · 3d96dc1
- For you: Fresh food you put away at home gets a use-by guess from USDA food-safety data, tuned for UK names like coriander, aubergine and mince, and shown as "Use in about 5 days"; change it or pick No date whenever you like.
- Behind the build: a script builds the shelf-life table from the public-domain FoodKeeper data and tests check every figure; a reviewer and a challenger caught seven wrong guesses, fixed before it shipped.

## 2026-11-29 · Inbox 8 cloves · 91e270e
- For you: An ingredient written as "8 cloves" (the spice) now stays on your recipe when you type, paste or import it, alongside "8 cloves garlic".
- Behind the build: new tests cover a unit word on its own and round-trip the bundled recipes that use it; a reviewer and a challenger traced every caller.

## 2026-11-29 · Inbox finished step timer · 716be43
- For you: When a step's timer finishes, its Done pill stays the one place to look — the step's Start button comes back once you clear it.
- Behind the build: a new test follows a step timer from finished to cleared; a reviewer caught a test that wouldn't build, fixed before it shipped.

## 2026-11-29 · Design pass Settings and app-wide · 00ba106
- For you: Settings is calmer, with one colour for its icons, plain sentence-case names and one clear Export backup button; buttons come in three steady sizes and every sheet closes the same way.
- Behind the build: new tests scan the screens for stray colours, title case and home-made close buttons; a reviewer and a challenger caught seven details, fixed before it shipped.

## 2026-11-29 · Inbox editor round-trip · cc3b2b4
- For you: Editing a recipe now keeps every ingredient line you leave alone exactly as it was, so "egg (large)" or "2 tins" stay as written when you save.
- Behind the build: a new test opens and saves every bundled recipe and checks each line comes back the same; a challenger and a second reviewer caught six cases, fixed before it shipped.

## 2026-11-29 · Inbox shopping amounts · 517037b
- For you: Groceries, shop mode and shared lists now say "1 cup" and "1 clove" for a single one, as you'd say it.
- Behind the build: new tests cover every count unit at one; a reviewer and a challenger turned down a tablespoon conversion that would have split cups on the list.

## 2026-11-29 · Design pass Recipes tab · cd76e80
- For you: Recipes now opens straight onto your food, with calmer rows and a Clear All that's always first when filters are on.
- Behind the build: new tests pin the row facts, chapter lines and the empty-state clear action; a reviewer and a challenger checked it against the design rules.

## 2026-11-29 · Design pass use-by dates · a6cb3e6
- For you: Fresh food at home gets a suggested use-by date, shows "Use today" or "in 3 days", and once the date passes asks whether you used it, it's still good, or it went in the bin.
- Behind the build: tests cover the estimates, labels and past-date answers; a reviewer and a challenger caught eight details, fixed before it shipped.

## 2026-11-29 · Badge reveals · 3175443
- For you: Earning two badges at once now shows each in turn, and both close as they should.
- Behind the build: found while fixing a screenshot test; the test now earns two badges and closes each one.

## 2026-11-28 · Design pass recipe page and cooking · 441365e
- For you: Each recipe now leads with one big Cook button, with times and servings on a single calm line, and cooking mode gives you a large Next button with the timer shown once.
- Behind the build: new tests pin the facts line, the timer offer and your place in cooking mode; a reviewer and a challenger caught seven details, fixed before it shipped.

## 2026-11-28 · Inbox notification switches while denied · 07279db
- For you: When notifications are turned off for RecipeFinder in iOS Settings, Settings › Notifications now shows each switch off and says so, and your choices come back as soon as you allow notifications again.
- Behind the build: a UI test now checks every switch after "Don't Allow"; a reviewer and a challenger caught the Sunday Planning switch, fixed before it shipped.

## 2026-11-28 · Inbox shop mode same-name rows · ba89a33
- For you: In shop mode, the same item from two recipes now shows as one row, like "Carrots · 454 g + 2 cups", and one tap puts it all in the basket.
- Behind the build: new tests cover merged amounts, ticking and aisles; a reviewer and a challenger caught a row jumping when half-ticked and items in two aisles, fixed before it shipped.

## 2026-11-28 · Inbox shop mode plural units · a8be9f1
- For you: Groceries and shop mode now read naturally, with "16 cloves", "2 cups" and "4 handfuls" for anything you buy more than one of.
- Behind the build: a new test covers count units, weights and spoons; a challenger read every place amounts show or are spoken before it shipped.

## 2026-11-28 · Recipes in our own words, batch 2 · 981d2db
- For you: Twenty-five more bundled recipes, from Chicken Chow Mein to Harissa Fish Pie, have freshly written methods with clear, friendly steps.
- Behind the build: every rewrite is checked against its original text by a test; a fact-checker and a challenger read all 25 and their catches were fixed before it shipped.

## 2026-11-28 · Recipes in our own words, batch 1 · ff14a1a
- For you: Twenty-seven bundled recipes, from Citrus Bars to Chicken 65, have freshly written methods with clearer steps, and a few now say when the food is properly hot through.
- Behind the build: a new test checks every rewritten method against its original text; a fact-checker and a challenger read all of them and caught small slips, fixed before it shipped.

## 2026-11-28 · Inbox seconds-first step timer · 32fabc8
- For you: Steps that start with a quick stir, like "Stir for 30 seconds, then simmer 10 minutes", now offer a timer for the simmer.
- Behind the build: new tests failed on the old timer first; a reviewer and a challenger both caught ranges and make-ahead notes taking over, fixed before it shipped.

## 2026-11-28 · Inbox dash before a fraction glyph · a44107d
- For you: Amounts written like "1-½ cups" now come in as one and a half cups, and the amount field takes them too, so scaling and groceries add up right.
- Behind the build: a new test failed on the old parser first; a reviewer and a challenger both caught the em dash, and step timers now read amounts the same way.

## 2026-11-28 · Inbox tens number-word step timers · 791d7a6
- For you: Steps that spell out their time, like "forty-five minutes" or "twenty-one minutes", now offer a timer for the full time.
- Behind the build: a new test failed on the old timer first; a reviewer and a challenger both caught "a hundred and twenty minutes" and dashed words, fixed before it shipped.

## 2026-11-28 · Inbox Vegetable Lo Mein vegan note · 4988956
- For you: The Vegetable Lo Mein, Hakka Noodles and Cantonese Chow Mein notes now name every swap you need for a vegan or vegetarian version, egg-free noodles and vegetarian oyster sauce included.
- Behind the build: a new test checks every vegan or vegetarian tip against the recipe's ingredients; a reviewer and a challenger both asked for the vegetarian check, which found the other two notes.

## 2026-11-27 · Inbox empty take-off toast · 96d4bbe
- For you: Taking off a meal that was already gone, say after a sync, no longer shows a "taken off" message with an Undo that does nothing.
- Behind the build: new tests cover the toast before it shows; a reviewer and a challenger both caught a tap that removed nothing hiding the "stayed off" note, fixed before it shipped.

## 2026-11-27 · Inbox same-dish take-off fallback · ac6a6ae
- For you: Taking a meal off from a screen that hadn't caught up yet now leaves the same dish you've planned again that night right where it is.
- Behind the build: a new test failed on the old take-off first; a reviewer and a challenger read it, and the reviewer caught next week's dropped copy of a weekly meal, fixed before it shipped.

## 2026-11-27 · Inbox Privacy sharing and feedback wording · d23f5d9
- For you: The Privacy Policy now describes what a shared My Cookbook page shows (your photo or the recipe's picture, the dish's name, how often and when you last made it, and your stars) and how beta feedback is deleted on request.
- Behind the build: each sentence was checked against the share card and feedback code; a reviewer and a challenger both caught the photo order, fixed before it shipped.

## 2026-11-27 · Inbox TimeExtractor dash/fraction normalisation · 227fa51
- For you: Recipe times copied from websites, like "1 1/2 hours", "1½ hours" or "20‑30 min", now show the right length, and amounts written "1⁄2 cup" read as half a cup.
- Behind the build: new tests failed on the old reader first; a reviewer and a challenger both caught "10/12 minutes" reading as one minute, fixed before it shipped.

## 2026-11-27 · Inbox seed gates vs a recovered store · 7f538b7
- For you: If the app ever has to start your recipe library afresh after it couldn't be read, the starter and built-in recipes come straight back, so the app is ready to cook from; with iCloud sync on, your library returns from iCloud as before.
- Behind the build: new tests failed on the old seeding first; two reviewers and a challenger read it, and caught that with sync on it would have brought back recipes you'd deleted, fixed before it shipped.

## 2026-11-27 · Inbox timer normalisation · 93c1f1b
- For you: Cooking mode reads times copied from websites with special fraction and dash characters, like "1⁄2" or "1‑1/2 hours", so the step timer runs as long as the recipe says.
- Behind the build: new tests failed on the old timer reader first; a reviewer found nothing and a challenger caught a superscript "1½" that would have read as 5½ hours, fixed before it shipped.

## 2026-11-27 · Inbox dashed mixed-number step timers · 13693da
- For you: Cooking mode reads times written the American way, like "1-1/2 hours", as the full hour and a half, so the step timer runs as long as the recipe says.
- Behind the build: new tests failed on the old timer reader first; a reviewer and a challenger traced the change by hand and the challenger's one untested case got its own test.

## 2026-11-27 · Inbox and a half step timers · f976eaa
- For you: Cooking mode reads "an hour and a half", "1 and a half hours" or "two and a half hours" as the full time, so the step timer runs as long as the recipe says.
- Behind the build: new tests failed on the old timer reader first; a reviewer and a challenger both caught spelled-out numbers still coming out short, fixed before it shipped.

## 2026-11-27 · Inbox sample refresh keeps synced changes · addaf9b
- For you: When a built-in recipe updates itself, a rating, favourite or edit you made on another device in the same moment stays as you left it.
- Behind the build: the update now re-checks each recipe right before saving it; a reviewer and a challenger both caught that a skipped recipe briefly showed its older copy, fixed before it shipped.

## 2026-11-27 · Inbox store opened after unlock · f1b15a8
- For you: If iPhone starts RecipeFinder while it's still locked, your recipes appear as soon as you unlock, so you don't need to restart the app.
- Behind the build: new tests failed on the old code first; a reviewer and a challenger read the change and tightened one test.

## 2026-11-26 · Inbox copy merge keeps the losing hero · 9f45133
- For you: When iCloud brings two of your devices together, a photo you set as a built-in recipe's main picture on one of them stays as that recipe's main picture.
- Behind the build: new tests failed on the old merge first; a reviewer and a challenger both caught that the first draft put the photo where the next main picture would overwrite it, fixed before it shipped.

## 2026-11-26 · Inbox step timer phrases · 33ab63f
- For you: Cooking mode offers a timer for steps like "simmer for an hour", "rest for half an hour" or "bake 1½ hours", and a range such as "10-15 minutes" starts at the shorter time so you can check early.
- Behind the build: new tests failed on the old timer reader first; a reviewer caught "in a second bowl" hiding the real timer and a challenger caught "gas mark 4 - 25 minutes", both fixed before it shipped.

## 2026-11-26 · Inbox difficulty parser · c07ac7a
- For you: Recipe difficulty reads labels the way you would — "not easy", "medium-hard" or "not for beginners" now land on the right level in filters, Easy recipes and the difficulty bars, including on imported recipes.
- Behind the build: one tested difficulty reader replaces three word-fragment matches; new tests failed on the old code first, and a reviewer and a challenger read the change.

## 2026-11-26 · Inbox Mary Berry Fish Pie rename · 513679a
- For you: The built-in fish pie is now Classic Fish Pie and the chocolate almond butter cookies have a fresh name too, both with methods written in our own words; copies you haven't changed update by themselves.
- Behind the build: a new test keeps people's and shops' names out of built-in recipe titles and failed on the old ones first; a reviewer and a challenger read the change.

## 2026-11-26 · Inbox expiry reminder evening · df62ded
- For you: "Expiring tomorrow" reminders arrive at 6 pm the evening before, including for things that run out early the next morning.
- Behind the build: the reminder time is worked out by one tested function, checked by tests that failed on the old code; a reviewer and a challenger read the change.

## 2026-11-26 · Today drops the Plan the week row · 10886b4
- For you: Today stays focused on tonight; swipe through dinners for the week from Plan → Plan my week.
- Behind the build: the row and the code that only it used are gone; a reviewer checked nothing else still pointed at them.

## 2026-11-26 · Today leads with the next meal · e96eceb
- For you: In the morning and at lunchtime, Today now leads with an idea for that meal, with tonight's planned dinner one Shuffle away; a dinner that needs defrosting or marinating still comes first in the morning so you see the reminder.
- Behind the build: a new test reproduced the 8am dinner card first; a reviewer caught the morning prep reminder getting hidden and tonight's plan sinking behind every idea, both fixed before it shipped.

## 2026-11-26 · Today Shuffle keeps going · e70be1c
- For you: Shuffle on Today now keeps going past the quick recipes with longer ones for the same meal, each marked with how long it takes.
- Behind the build: a new test failed on the old Shuffle first; a reviewer caught longer picks crowding out Plan tomorrow and drifting into the wrong meal, fixed before it shipped.

## 2026-11-26 · Inbox Import file coordination · 719e3ef
- For you: Opening a shared recipe file from Files or iCloud Drive now fetches it from iCloud first when it isn't on your phone yet, and tells you clearly if it isn't ready to open.
- Behind the build: the file is read through the system's file coordinator with a 30-second limit, checked by tests that failed on the old code; a reviewer and a challenger read the change.

## 2026-11-26 · Groceries store filter · 257c3c4
- For you: Picking a store on To buy now shows that store's items first, then the things you can buy anywhere; if nothing is set to the store yet, Choose items gets you started.
- Behind the build: the filter worked, but items with no store show everywhere, so the list looked the same; a reviewer caught the list rebuilding on the first assignment, fixed before it shipped.

## 2026-11-26 · Inbox Import resource limits · 6fe121d
- For you: Importing from a link now stays quick and steady on very large or slow web pages, with a clear suggestion to paste the recipe text when a page can't be read, and sharing from Safari hands over to the app sooner.
- Behind the build: page downloads now stop at 5 MB and one minute, checked by new tests that failed on the old code with a page that never ends; a reviewer and a challenger read the change.

## 2026-11-26 · Inbox CI hardening · 4318d7c
- For you: Every build now uses the exact versions of the app's picture, confetti and test libraries we checked, so updates arrive when we choose them.
- Behind the build: the build tools are pinned to fixed versions and reviewed weekly, the build stops if a library drifts, and a reviewer and a challenger read the change.

## 2026-11-26 · Inbox store recovery waits for unlock · cc506b3
- For you: If your phone opens the app in the background while it's still locked, your recipes now stay safely in place and open as soon as you unlock.
- Behind the build: a new test that failed on the old code checks a locked device leaves the recipe store untouched; a reviewer and a challenger both caught that iCloud sync could pause, fixed before landing.

## 2026-11-26 · Inbox Reset clears the picture cache · 40a86b8
- For you: Reset in Data Management now also clears the copies of pictures the app keeps for quick drawing, website pictures included, as the Privacy Policy describes.
- Behind the build: a new test stores pictures in a scratch cache and checks Reset's clear empties both memory and disk, and it failed with the clear switched off; a reviewer and a challenger read the change.

## 2026-11-25 · Inbox Apple Jalebi title/tag · 6c4cf6b
- For you: Three bundled recipe titles now match their labels: Vegan Apple Jalebi, Oat Milk Tangzhong Bread and Meat Lasagne. If you haven't changed your copy, it updates on its own and keeps your favourite and rating.
- Behind the build: a new test that failed on the old titles checks no bundled title promises a diet its labels don't carry, and another makes sure recipe fixes always reach your copies; a reviewer and a challenger both found the lasagne.

## 2026-11-25 · Inbox refreshStaleSamples wiring test · 4008773
- For you: Fixes to the starter recipes keep reaching your copies when you open the app, with your favourites and ratings kept.
- Behind the build: new tests run the launch refresh against a fresh store and failed when it was wired to the bundled recipes alone; a reviewer and a challenger read the change.

## 2026-11-25 · Inbox starter Avocado Toast vegan claim · c2afa17
- For you: The starter Avocado Toast is now labelled vegetarian rather than vegan, since it lists eggs and suggests feta. If you haven't changed your copy, it updates on its own and keeps your favourite and rating.
- Behind the build: a test that failed on the old recipe now checks every vegan starter names no animal product; a reviewer caught a build-breaking slip before it landed.

## 2026-11-25 · Inbox starter Greek salad gluten-free claim · bd8decf
- For you: The starter Greek Salad is no longer labelled gluten-free, since it's served with crusty bread. If you haven't changed your copy, it updates on its own and keeps your favourite and rating.
- Behind the build: a test that failed on the old recipe now checks every gluten-free starter names no gluten source; a reviewer and a challenger checked the update path.

## 2026-11-25 · Inbox hide unmatched diet chips · 138fb26
- For you: Recipe filters now offer Vegetarian and Vegan, the diets the bundled recipes are tagged with, so each chip you tap finds dishes. More diets arrive with a fuller diet feature.
- Behind the build: a test now checks every diet chip on offer finds bundled recipes; a reviewer and a challenger read the change.

## 2026-11-25 · TestFlight feedback stays private · 8b04b9f
- For you: Feedback you send while testing a beta stays in App Store Connect, and the Privacy Policy now explains who sees it and how to have it deleted.
- Behind the build: the feedback job now posts a short notice with no tester content; two reviewers checked the policy text against the scripts.

## 2026-11-25 · Inbox FilterSheet/NotesStepView placeholder copy · 8eaf4af
- For you: The ingredient filter hint now reads "e.g. chicken, tomato…" and the recipe notes box reads "Add your notes here…", matching the rest of the app's prompts.
- Behind the build: a two-line copy change, checked by a challenger for tests or screens that read the old wording.

## 2026-11-25 · Inbox dead dailyReminder kind · 5de2fad
- For you: Reminders work as before — timers, meal reminders, the Sunday nudge and groceries reminders each open the right tab when you tap them.
- Behind the build: a leftover reminder type nothing sends any more was removed, with a test that failed on the old code first and a challenger pass.

## 2026-11-25 · Inbox take-off deletes by slot · 7df56e5
- For you: On Plan, taking a meal off removes that meal, so a dish you've planned on the same night since stays on your plan and Undo brings back what you took off.
- Behind the build: new tests failed on the old code first; a reviewer and a challenger checked it, and the challenger's iCloud case is now handled too.

## 2026-11-25 · Inbox undoNote Task not cancelled · 061585b
- For you: On Plan, taking a meal off straight after an Undo now shows its own message and Undo button, without the earlier "stayed off" note covering it.
- Behind the build: a reviewer and a challenger checked the timing; the challenger also caught a note that could appear late after leaving Plan, fixed too.

## 2026-11-25 · Inbox take-off count counts later-week copies · 5476015
- For you: When you take meals off Plan in a row, the message counts each meal you took off once — a weekly dinner counts as one meal, even with later weeks already showing.
- Behind the build: a reviewer and a challenger each found a miscount in the first fix, so the count now follows your taps, with tests for every case they found.

## 2026-11-24 · Inbox Privacy 6.5 + 7.3 wording · d4f516e
- For you: The Privacy Policy now describes the sharing you can already do — recipes, your shopping list and My Cookbook pages through the share sheet — and said beta crash reports were public (private since 25 Nov).
- Behind the build: a reviewer and a challenger checked every line against the app's code and both found the shopping list share the first draft missed.

## 2026-11-24 · Inbox search placeholder copy · 57e10d0
- For you: Search prompts in Groceries, Kitchen and the recipe pickers now end with a tidy ellipsis, like "Search recipes…", "Search foods…" and "Add or search groceries…".
- Behind the build: a challenger checked every search field and found one more ingredient prompt to match.

## 2026-11-24 · Inbox f952384 review: search field name + large text · 1d9a2cc
- For you: With VoiceOver, the search fields now say what they're for, like "Add or search groceries…". At the largest text sizes the prompt wraps onto more lines, so you can read all of it.
- Behind the build: a new VoiceOver test failed on the old field first; a reviewer and a challenger both found the unnamed field and the cut-off prompt at large text sizes.

## 2026-11-24 · Inbox Plan empty-night contrast · 931ade6
- For you: On Plan, a night that has passed without a dinner now reads "No dinner planned" clearly, so your week is easy to read at a glance.
- Behind the build: a new test failed on the old tile first, and before-and-after screenshots confirmed the cause; a challenger's dark-mode check led to the clearer text colour.

## 2026-11-24 · Inbox Toast VoiceOver announcement · 508a17b
- For you: With VoiceOver on, every confirmation message is now read aloud as it appears, such as the note when you add ingredients to Groceries, or when a meal stayed off your plan.
- Behind the build: a new test failed on the old code first; a reviewer and a challenger both checked no message is read twice.

## 2026-11-24 · Inbox take-off toast count · 4355abd
- For you: When you take several meals off Plan in a row, the message now counts exactly the meals that came off, so a weekly dinner that stays on an earlier night isn't counted.
- Behind the build: a new test failed on the old count first; a challenger found two more miscounts (a repeated tap and a moved meal), both fixed with tests before it shipped.

## 2026-11-24 · Inbox MealPlanningManager restore skipped plans · 45dc4be
- For you: When you undo taking a meal off Plan and another meal has taken its place since, Plan now tells you what stayed off — the meal by name, or how many meals when several did — so nothing disappears quietly.
- Behind the build: new tests failed on the old code first; a reviewer and a challenger reworded the message to be accurate, gave it its own calendar note and stopped it covering the Undo message.

## 2026-11-24 · Inbox placeholderCardIsOpaque flake · 2405a30
- For you: Sharing a My Cookbook page now checks the card was drawn before it sends; if it wasn't, the sheet offers Try again.
- Behind the build: CI logs showed a rare empty render; a challenger turned down a first fix that would have sent it as a black card, so the card is now checked and redrawn instead.

## 2026-11-23 · Privacy policy vs public TestFlight · 1854908
- For you: The Privacy Policy now explains beta testing: what TestFlight feedback reaches the Developer, what is posted publicly to help fix it, who handles it, and how to have it removed.
- Behind the build: drafted from the feedback scripts and checked by two independent reviewers (text against code, and against UK GDPR notice needs), who caught the first draft calling the 14-day files private.

## 2026-11-23 · Inbox Toast cancel clears newer toast · ac70a1a
- For you: Taking several meals off Plan in a row now keeps the "meals taken off" message on screen with its Undo, so every meal you took off can come back with one tap.
- Behind the build: a new test failed on the old timer first; a challenger caught the first fix leaving an old Undo to reappear after leaving the screen, fixed before it shipped.

## 2026-11-23 · Inbox CookingResumeMemory host test · 5ec7f83
- For you: Cooking mode keeps picking up where you left off — the step you were on and the ingredients you ticked — now checked by tests that open the real cooking screen.
- Behind the build: the new tests were first run against a deliberately broken screen and failed, proving they notice; a challenger kept them clear of the app's own timers and settings.

## 2026-11-23 · Inbox NotificationManager coverage · 3e1525a
- For you: Reminders work as before — cooking timers, meal and Sunday planning reminders, groceries and use-it-up alerts are now each checked by their own tests, so they keep arriving with the right words at the right time.
- Behind the build: a new test seam lets every reminder be read without scheduling a real one; a reviewer and a challenger led to deleting seven unused helpers and adding a check that taps still open the right tab.

## 2026-11-23 · Inbox Settings nav bar fade · 3959ed6
- For you: Settings screens keep their title and back button clear as you scroll, even with large text — rows now fade softly under the top bar.
- Behind the build: checked on the large-text theme picker screenshot; a reviewer and a challenger went through all thirteen settings screens that share the fix.

## 2026-11-23 · Inbox DietaryInference word lists · 1ed14dc
- For you: Every built-in recipe tagged Vegetarian or Vegan is now checked against a longer ingredient list, from lardons, 'nduja and monkfish to feta, halloumi and crème fraîche, so the tags keep fitting what's in the dish.
- Behind the build: new tests failed on the old lists first; a reviewer and a challenger both caught a test that confused "pomegranate" with grana padano, fixed before it shipped.

## 2026-11-23 · Inbox vegan Chapati and Chai methods · b752fc0
- For you: The built-in Chapati and Homemade Chai Concentrate now finish with plant-based choices — vegan butter or oil to brush, oat or soy milk for your cup — so every step fits their Vegan tag.
- Behind the build: a new test reads the method of every recipe tagged Vegan and failed on the old wording first; a reviewer and a challenger tightened it so a fixed exception can't hide a new dairy step.

## 2026-11-23 · Inbox WeekDinners VoiceOver hint · 533fe1b
- For you: With VoiceOver, each dinner on Plan's week photos now tells you exactly what you can do with it — cook it, move it, or take it off the plan — including weekly dinners.
- Behind the build: a reviewer and a challenger both caught the first version offering a move that weekly dinners don't have; the hint is now built from the same rules as the menu, with tests.

## 2026-11-23 · Inbox Favourites spelling · f34ca95
- For you: The recipe filter and the heart button now say "Favourites", and VoiceOver reads the Favourites switch once, by name.
- Behind the build: a reviewer checked every string and test for the old spelling and caught the switch being read twice, fixed before it shipped.

## 2026-11-23 · Search placeholder on one line · f952384
- For you: Search fields keep their prompt neatly beside the cursor, even when Cancel appears.
- Behind the build: one shared search field across the app, so the fix reaches Recipes, Groceries and every recipe picker at once.

## 2026-11-22 · Inbox Sunday nudge weekly dinner · af59876
- For you: The Sunday "Plan next week's dinners?" reminder now looks at the nights a weekly dinner actually lands on, so a weekly Sunday roast no longer hides an empty Monday-to-Saturday when your week starts on Sunday.
- Behind the build: a new test failed on the old code first, then passed with the fix; a reviewer caught one test with the wrong expectation and a challenger's question about which nights count went to the owner.

## 2026-11-22 · Inbox WeekDinners past dinners · 4d5c943
- For you: Dinners you've already cooked this week stay put on Plan's week photos as a record of what you made, and VoiceOver describes exactly what you can do with each one.
- Behind the build: a reviewer spotted a rule for moving missed dinners that could never run; it was removed with tests for cooked nights and for moving tonight's dinner late in the evening, checked by a reviewer and a challenger.

## 2026-11-22 · Inbox MealPlanningManager+Series split · 2c5638a
- For you: Weekly repeating meals keep filling each new week exactly as before, including the week the clocks go back.
- Behind the build: the weekly-repeat rules moved into their own tested file, with a new test for the autumn clock change; a reviewer and a challenger found no change in behaviour.

## 2026-11-22 · Inbox CookingResumeMemory seam · cbfba3f
- For you: Cooking mode still picks up where you left off — same step, same ingredients ticked — when you close it mid-cook and come back.
- Behind the build: the resume memory now plugs into cooking mode the same way its timers do, so tests can swap in their own; a reviewer and a challenger found no change in behaviour.

## 2026-11-22 · Inbox HelpView appearance tip · a3df262
- For you: Help and the Appearance & Theme screen now read naturally in British English — colour, favourites, customise — and the appearance tip tells you exactly where to choose System, Light or Dark.
- Behind the build: a reviewer checked every help string against the real settings screens and spotted the Appearance screen still said "Color", fixed before it shipped.

## 2026-11-22 · Inbox seed dietary tags · c4e1ed7
- For you: The Vegetarian and Vegan filters now find recipes in the built-in collection — 184 vegetarian and 59 vegan dishes, worked out from their ingredients.
- Behind the build: tests showed both filters empty first; tagging errs on the side of caution, and a reviewer and a challenger read every tagged recipe's ingredients before it shipped.

## 2026-11-22 · Inbox Privacy aisle-order wording · b52d55d
- For you: The Privacy Policy now describes exactly how your aisle order is remembered — for each shop you pick, and for trips with no shop picked.
- Behind the build: two reviewers checked the new sentence against the code that learns the order, and both found it accurate.

## 2026-11-22 · Inbox plan deck pass decision · 26f4481
- For you: Plan my week works as before — dishes you pass on wait behind fresh ones next time, while Busy night and Leave open keep every dish fresh.
- Behind the build: the rule for what counts as passing a dish moved back into the tested planning model, with its two tests restored, checked by a reviewer and a challenger.

## 2026-11-22 · Plan take-off with Undo · fde4a2e
- For you: Take a meal off Plan with one tap on the bin beside it or a swipe — it goes straight away, weekly meals too, and Undo on the toast brings it back just as it was.
- Behind the build: two reviewers made sure Undo is easy to reach with VoiceOver and brings back several meals taken off in a row, and tests check a whole weekly series and its reminders come back.

## 2026-11-22 · Plan meals in time order · e85cf25
- For you: Each day on Plan now lists meals in the order you'll eat them — by the reminder time you set, or the usual time for breakfast, lunch, a snack and dinner — and a meal you add slots straight into place.
- Behind the build: tests showed lunch landing below dinner first; a reviewer and a challenger then made a dragged order stay on its own day and a new reminder time re-order the day.

## 2026-11-22 · Inbox Sunday nudge week · e34cec0
- For you: The Sunday evening planning nudge now follows the first day of the week your phone uses, and a tap opens the same week it asked about.
- Behind the build: tests reproduced the mismatch first, and a reviewer and a challenger both caught that the first fix also counted tonight's dinner — fixed before it shipped.

## 2026-11-22 · Inbox Stop Repeating on a later copy · 88d5ed9
- For you: Stop Repeating from any week of a weekly dinner, and every night already on your plan keeps its own reminder.
- Behind the build: tests reproduced the missing reminder first, then a reviewer and a challenger checked the fix and tightened it before it shipped.

## 2026-11-22 · Inbox restore weekly reminders · 9ab758b
- For you: After restoring a backup, each weekly dinner rings once a week at the reminder time you set on this phone.
- Behind the build: tests reproduced the double reminder first, and a reviewer and a challenger both caught a restored older reminder time that could take over — fixed before it shipped.

## 2026-11-21 · Theme palette slice 2b colour-blind symbols · 408dd08
- For you: Each colour theme now carries its own symbol — a flame for Tomato, a leaf for Herb, a heart for Raspberry and more — so every theme is easy to pick out at a glance, whatever colours you see.
- Behind the build: we checked the palette through colour-blindness simulations, chose symbols to make every theme distinct, and a reviewer swapped two shapes that looked alike at small sizes.

## 2026-11-21 · Inbox Stop Repeating crash · 4d9ef95
- For you: Stop Repeating on a weekly dinner now works smoothly every time, including for meals planned on another of your devices, and this week's dinner stays on your plan.
- Behind the build: a test reproduced the crash first, then a one-line fix made it pass, checked by a reviewer and a challenger.

## 2026-11-21 · Theme palette slice 2a accessibility · b3d81b7
- For you: The app now follows Increase Contrast with stronger colours and crisper buttons in Light and Dark, shows solid cards when Reduce Transparency is on, and the colour picker reads clearly at the largest text sizes and in VoiceOver.
- Behind the build: every contrast level is checked by a test for each theme, and a reviewer and a challenger found twelve buttons that needed to follow the new colours before it shipped.

## 2026-11-21 · Theme palette by colour theory slice 1 · a45fecd
- For you: Eight new colour themes named after food — Tomato, Saffron, Honey, Herb, Teal, Blueberry, Plum and Raspberry — spread round the colour wheel, with buttons that stay easy to read in Light and Dark. Your current theme carries over to its closest new colour.
- Behind the build: every colour was worked out with colour theory and checked by a contrast test for each theme in both modes, and a reviewer and a challenger caught buttons that needed white text before it shipped.

## 2026-11-21 · Today — decide tonight slice 3 one do-this-now nudge · 86d5811
- For you: Today now shows one thing to do next — start tomorrow's marinade tonight, or use up the spinach before it goes off — with the recipe a tap away, so Today stays calm and to the point.
- Behind the build: the choice of what comes first is a small tested model, and a reviewer and a challenger shaped it — late in the evening, tomorrow's prep now comes before food you can no longer cook today.

## 2026-11-21 · Today — decide tonight slice 2 next-meal hero · cd999ad
- For you: Today now follows your day — breakfast ideas in the morning, lunch at midday, dinner in the evening and tomorrow's breakfast once dinner is done — and a new card shows breakfast, lunch and dinner at a glance, so you can plan any of them with a tap.
- Behind the build: the meal-by-clock rules are a small tested model, and a reviewer and a challenger caught two edge cases before it shipped — a late-afternoon dessert no longer counts as dinner.

## 2026-11-21 · Today — decide tonight slice 1 browsing on Recipes · 22a48d0
- For you: Today stays focused on what to cook tonight, and Recipes → Discover is where to browse more — Keep browsing takes you straight there, even on nights with no pick ready.
- Behind the build: about 250 lines came out of Today, and a reviewer and a challenger checked that everything it showed still has a home in Discover.

## 2026-11-21 · Smell Batch E recipe-writes split · 46d6749
- For you: everything works as before — this build tidies how recipes are saved behind the scenes, making room for upcoming features to land smoothly.
- Behind the build: one long file became three focused ones with every line of code carried over unchanged, checked line by line by a reviewer and a challenger.

## 2026-11-21 · Groceries writes itself slice 4 still got the coriander · 3f81c28
- For you: Groceries now checks in on fresh food your plan is counting on — "Still got the coriander?" — so herbs, milk or chicken that have been at home a while make it onto your list when you need them. One tap answers, and the ✕ asks you later.
- Behind the build: a small tested model decides what's worth asking about, and a reviewer and a challenger made sure it asks about fresh coriander, leaves onions, eggs and butter in peace, and never doubles your list.

## 2026-11-21 · Groceries writes itself slice 5 delete duplicates · 39bf095
- For you: To buy and At home now share one tidy aisle header, so folding an aisle looks and works the same on both sides, and shopping for your plan lives in one place — the From your plan card in Groceries.
- Behind the build: two copies of the same screen piece became one, the app got about 150 lines smaller, and a reviewer and a challenger checked nothing a cook uses went missing.

## 2026-11-21 · Inbox 🟡 Reset clears preferences · 216eb49
- For you: Reset App to Default now gives you a true fresh start — your settings and colour theme return to their defaults too, while your iCloud sync choice stays as you set it.
- Behind the build: a new test reads the app's own code and fails if a future setting would be missed by Reset, and a reviewer plus a challenger checked it against the Privacy Policy.

## 2026-11-20 · Inbox 🟡 Shop mode keep-awake re-hold · ac8a211
- For you: I'm in the shop keeps your screen on after you check a message or lock the phone mid-trip, and your Keep Screen Awake setting stays as you set it when you leave.
- Behind the build: cooking and the shop now share one small tested model for holding the screen awake, and a reviewer and a challenger both caught the same edge case before it landed.

## 2026-11-20 · 🐞 Meal planning is buggy · 0acb4fd
- For you: Plan my week is always one tap away — on Plan and from Today — and moves on to next week once this one is planned. Clear Past Plans and a swipe tidy your week, past days show what you cooked, tapping a dinner opens its recipe, and weekly meals now stop cleanly with one friendly reminder a week.
- Behind the build: two separate bug hunts, a deep review and a challenger found fifteen fixes, and every bug got a test that was seen failing before it was fixed.

## 2026-11-20 · Inbox 🟡 Keep screen awake · 7e70ceb
- For you: turn on Keep Screen Awake in Settings › Display and your screen stays on whenever RecipeFinder is open, so a recipe stays readable while your hands are busy — and it stays on after you finish cooking mode too.
- Behind the build: the switch is applied by a small tested model at the app's root, and a reviewer plus a challenger checked it can't fight cooking mode or the shop over the screen.

## 2026-11-20 · Groceries writes itself slice 3 aisle order · 9dda50b
- For you: I'm in the shop now learns the way you walk each shop — after a trip, your list and shop rows come in the order you usually pick things up, so the next shop flows aisle by aisle.
- Behind the build: the learning is a small tested model kept on your device and listed in the Privacy Policy, and two separate reviewers made sure a mis-tap, a quick top-up trip or ticking at the checkout can't scramble it.

## 2026-11-20 · Groceries writes itself slice 2 I'm in the shop · 1505253
- For you: tap I'm in the shop on your groceries list for big, easy-to-tap rows in aisle order, with the screen staying on while you shop. Tap Done at the end and everything you ticked moves to At home.
- Behind the build: the trip is a small tested model, and two separate reviewers made sure Done at one store leaves the other stores' ticks where they are.

## 2026-11-20 · Groceries writes itself slice 1 plan → list · 257c72b
- For you: plan a few dinners and Groceries offers everything they need in one tap — scaled to your servings, skipping what's at home or already on your list. When you're back from the shop, Put Checked Items Away moves what you bought to At home.
- Behind the build: the shopping maths is a small tested model shared by Plan and Groceries, and two separate reviewers caught five things to fix first — like a big week of chicken that could never fit on one line.

## 2026-11-20 · Plan — swipe to match slice 4 30-day memory · 47a3e95
- For you: Plan my week now remembers the dishes you pass on for a month, so next week's cards lead with something fresh — and a passed dish still turns up when it's the best one left.
- Behind the build: the memory is a small tested model kept on your device and listed in the Privacy Policy, and two separate reviewers made it save each pass straight away and tidy up after 30 days.

## 2026-11-20 · Inbox 🐞 Sunday Planning denied · 9a01bb5
- For you: turn on Sunday Planning with notifications off for RecipeFinder and the switch now tells you straight away — it goes back off with a note that takes you to Settings, so it always shows what you'll really get.
- Behind the build: a UI test taps Don't Allow and checks the switch and note; it was seen failing before the fix, and two separate reviewers checked the change.

## 2026-11-20 · Plan — swipe to match slice 6 busy nights · 6f5d2eb
- For you: tap Busy night on a Plan my week card and that night's ideas switch to quick dishes — the shortest cooks come up first, and the rest of your week keeps its usual picks.
- Behind the build: the busy-night ranking is a small seeded model with 13 new tests, and two separate reviewers tightened the ordering and made the card fade rather than look like it was planned.

## 2026-11-20 · Plan — swipe to match slice 5 Sunday nudge · 6954ab2
- For you: turn on Sunday Planning in Settings › Notifications and, when next week's dinners are still open, a Sunday-evening nudge takes you straight to Plan on that week so you can sort it in a minute.
- Behind the build: the when-to-nudge rule is a small tested model, clock change included, and two separate reviewers found four things to tighten — like the tap opening next week rather than the one ending tonight.

## 2026-11-19 · Plan — swipe to match slice 2 week photos · 06094b2
- For you: Plan now shows your week as seven dinner photos — tap one to start cooking it, hold it to move it to another night or swap two nights, and tap an empty night to pick its dinner.
- Behind the build: the move and swap rules are a small tested model, and two separate reviewers caught a swap that could push a dinner into the past before it landed.

## 2026-11-19 · Plan — swipe to match slice 1 deck · 23134c8
- For you: tap Plan my week and swipe through big dinner cards, one for each open night — swipe right to plan it, left for another idea. Quick dishes come up on weeknights, longer cooks at the weekend, and anything using up what's in your kitchen comes first.
- Behind the build: the picking rules are a small seeded model with 29 tests, and two separate reviewers found ten things to tighten, from VoiceOver focus to a quick double tap.

## 2026-11-19 · Cooking flow slice 4 last step → Made it · c1cafb8
- For you: finish the last step in cooking mode and you go straight to your Made it moment — cook number, streak, rating and a photo, one tap from the end.
- Behind the build: a UI test now cooks a recipe from the first step to Finish and checks the celebration opens, then finishes again to check a same-day repeat is handled kindly.

## 2026-11-19 · Cooking flow slice 3b named timers · 4d04ae3
- For you: run several timers at once in cooking mode — each step's timer appears as a named pill like "Rice 12:00" that stays in sight as you move through the steps, with pause, add a minute and stop a tap away.
- Behind the build: the timer rules were built as a small tested model with time passed in, then checked by two separate reviewers who found six things to tighten before it landed.

## 2026-11-19 · Cooking flow slice 3a resume · 7a3d86e
- For you: step away from cooking mode mid-recipe and come back — it opens at the step you left, with your ingredients still ticked.
- Behind the build: a recipe edited in between starts from the top so you never land on the wrong step, checked by unit tests and a UI test that leaves and reopens.

## 2026-11-19 · Cooking flow slice 2 step ingredients · 0e81fd8
- For you: in cooking mode each step now shows the ingredients it uses with their amounts, so you can keep cooking without flipping back to the list.
- Behind the build: the matching was tested on all 332 bundled recipes and tuned so "sesame oil" or "garlic powder" never shows up as plain oil or garlic.

## 2026-11-19 · Smell Batch D screen 3 · 7f4580c
- For you: cooking mode works just as before — ingredient checklist, step timers and the "Nice cooking!" finish — on tidier code that's ready for the next round of cooking improvements.
- Behind the build: the screen was split into small parts with step timers and checklist amounts pinned by tests first, then checked by two separate reviewers.

## 2026-11-19 · Inbox 🟡 quick snack difficulty · 0df3dc4
- For you: quick snacks you add to your plan now show as Basic — one difficulty bar — and turn up when you filter for Basic.
- Behind the build: a new test was seen failing on the old code before the fix, then the snack recipe was built in one tested place.

## 2026-11-19 · Inbox 🟡 active filter chips difficulty order · 9cac1cd
- For you: the filter chips above your recipes now show difficulty easiest first — Basic, Intermediate, Expert — matching the filter sheet.
- Behind the build: the chips read the same shared list as the filter sheet and editor, with tests that every chosen difficulty keeps its chip in order.

## 2026-11-18 · Inbox 🟡 difficulty bars · 532ecc7
- For you: the difficulty bars on recipe cards now match the level — one bar for Basic, two for Intermediate, three for Expert.
- Behind the build: the bars now read the same three levels the editor and filters use, with a test that each level fills one more bar than the last.

## 2026-11-18 · Inbox 🟡 difficulty order · 599cf90
- For you: the Recipes filter now lists difficulty easiest first — Basic, Intermediate, Expert — the same order you pick it in when adding a recipe.
- Behind the build: both screens now share one list, and tests check its order and that every difficulty a recipe can have is one the filter can find.

## 2026-11-18 · iOS 27 SDK warnings · bd96990
- For you: alerts, the photo picker button and Today's "recipe link on your clipboard" card work as before, now on code that's ready for future iOS updates.
- Behind the build: Xcode 27 flagged three spots that later versions will reject; each was rewritten with the same behaviour, pinned by new tests, and the build now finishes with no warnings.

## 2026-11-18 · Build with Xcode 27 / iOS 27 SDK · 6608835
- For you: RecipeFinder is now built with Apple's latest iOS 27 tools, keeping it ready for the App Store while it still runs on iOS 17.5 and later.
- Behind the build: every check now runs on Xcode 27; two spots that its stricter compiler couldn't read quickly were rewritten with the same results, and two reviewers made sure uploads can't use a beta Xcode.

## 2026-11-18 · Smell Batch D screen 2 · eaaccc2
- For you: Recipes works just as before — search, filters, Discover and recipes you share from other apps now have their own tidy code.
- Behind the build: tests pin how shared links and recipes are saved, opened or kept for later, and a reviewer and a challenger compared the move line by line before it built green on Xcode 27.

## 2026-11-18 · Smell Batch D screen 1 · d52b80d
- For you: Plan works just as before — adding the week to Groceries, the day's empty states and moving between weeks now have their own tidy code.
- Behind the build: tests pin every Groceries message and which empty state each day shows, including a clock-change day, and a reviewer and a challenger compared the move line by line.

## 2026-11-18 · Me with character slice 4b · 40253df
- For you: Me now tells "Your cooking story" — your first cook, meal milestones, weeks in a row and the badges you've earned, newest first, with this year's meal count on top; tap a badge to see it on your shelf.
- Behind the build: two reviewers caught an earned badge that could go untold and a busy import day crowding out your cooking; both fixed and tested, and the timeline was checked on a seeded cook's screenshot.

## 2026-11-18 · Inbox 🐞 sweet chilli in a recipe name · d92e13c
- For you: "Your taste" now reads a Sweet Chilli Chicken or Mild Chilli Beef for what it is, so the spicy share reflects dishes that bring real heat.
- Behind the build: a reviewer spotted the name rule missing the sweet-chilli check the ingredients already had; the new test was seen failing first, and a challenger caught hyphenated "Sweet-Chilli" too.

## 2026-11-18 · Me with character slice 4a · 0dd898f
- For you: Me now shows "Your taste" — what you love to cook, as a shape and five rows (spicy, comforting, quick, baking, fresh), built from the meals you've made; tap a row to see the recipes behind it.
- Behind the build: two reviewers ran the rules over all 332 bundled recipes and caught pancakes counting as baking and dried spices as fresh, fixed and tested before it shipped.

## 2026-11-18 · Me with character slice 3 · 82d238c
- For you: your Profile now leads with the medals you've earned, newest first, then "Next up" — the three badges you're closest to, each with a ring and how far along you are; the whole shelf opens with See all.
- Behind the build: a challenger caught Next up filling with three steps of the same badge (hiding your first cook) and a badge from Today vanishing once its card closed — both fixed and tested before it shipped.

## 2026-11-18 · Me with character slice 1b · 1acdedc
- For you: tap your name on Me to change it right there, and your full name and photo form now sits in Settings › Profile, leaving Me's profile for your badges and chef type.
- Behind the build: a reviewer and a challenger both caught a test that could pass with saving broken and a two-word first name like "Mary Ann" being split, fixed before it shipped.

## 2026-11-17 · Kitchen you can find slice 2 · f8960bb
- For you: Today's "Use it up" and "Fits your kitchen" now have a "Your kitchen →" link that opens Groceries on At home, and tapping an "In kitchen" tag on your shopping list takes you to what you already have.
- Behind the build: a reviewer and a challenger both caught the ingredient count including items it didn't show, fixed before it shipped; screenshots follow the link from Today to the spinach waiting at home.

## 2026-11-17 · Kitchen you can find slice 1 · 6f924c9
- For you: Groceries now has a To buy | At home switch at the top, so your kitchen is one tap away — add what you have at home right from the same field, and an expiry reminder opens straight to it.
- Behind the build: a reviewer and a challenger checked that adding an item already in your kitchen keeps it, and an accessibility audit caught the whole app redrawing on a settings change, fixed before it shipped.

## 2026-11-17 · Me with character slice 1 · 57fae8c
- For you: Me now opens with your own hero card — your photo or initials on your chef type's colour, your name, and how many meals you've cooked, your week streak and the cuisines you've tried.
- Behind the build: the numbers come from the same counts as your badges so they always agree, and a reviewer and a challenger reshaped it — "meals" rather than "dinners", since every cook counts.

## 2026-11-17 · Smell Batch C · e39fe71
- For you: filter, grocery-store and status chips look and work just as before, and now share one style so they stay consistent as the app grows.
- Behind the build: four copies of the same chip styling became one, and a challenger checked each swap kept every colour and spacing identical.

## 2026-11-17 · Tester feedback 1 slice 3 · d7bf8f7
- For you: paste or share a recipe in French, Spanish, Italian, German, Portuguese, Japanese or Arabic and it comes in with its ingredients, amounts, steps, servings and times in place — "2 EL Olivenöl", "醤油 大さじ2" and "٢ ملعقة كبيرة" all read as tablespoons.
- Behind the build: nine real-style recipes in seven languages are now import tests, and a reviewer and a challenger hunted for English recipes that might read differently — brand names like "De Cecco" and "El Paso" stay whole.

## 2026-11-17 · 🐞 Inbox: opening a recipe file · 642f8b6
- For you: recipe files someone shares with you open straight from Files and iCloud Drive, and if one is still downloading the app tells you to give it a moment and try again.
- Behind the build: new tests failed on the old code first; two reviewers checked the file handling, and the app now reads shared files in the background with a sensible size limit.

## 2026-11-17 · Tester feedback 1 slice 2 · 7f8e5b1
- For you: on Today, tap the next badge under "Your cooking" to jump to it on your trophy shelf in Me, with its card open showing how close you are and where to earn it.
- Behind the build: a reviewer and a challenger both spotted that the badge card could open too early while Me was still sliding in, so it now waits a moment; a new UI test taps the row twice and checks the right badge opens.

## 2026-11-17 · Smell Batch A slice 4 · 2ce0a78
- For you: recipe pages work just as before — adding to Groceries, Made it, ratings and cook photos now have their own tidy code, which finishes the recipe page tidy-up.
- Behind the build: tests pin the one-cook-a-day rule and every Groceries message, and a reviewer and a challenger compared the move line by line.

## 2026-11-17 · Smell Batch A slice 3 · 2f6ade8
- For you: recipe pages look and work just as before — the facts card (prep, cook, difficulty, category, cuisine) and your notes now have their own tidy code, ready for what's next.
- Behind the build: tests pin every fact's words, icon and colour plus the "View Original" link, and a reviewer and a challenger compared the move line by line.

## 2026-11-17 · Smell Batch A slice 2 · 0a1dfc9
- For you: recipe pages work just as before — the cooking timer and your cook history now have their own tidy code, so the timer updates smoothly without redrawing the whole page.
- Behind the build: tests pin every word on the timer button and cook-history card, and a reviewer and a challenger compared the move line by line; the challenger added tests for how a one-tap timer splits hours and minutes.

## 2026-11-16 · 🟡 Inbox: Keep browsing leaves a recipe open · 877d75a
- For you: "Keep browsing" on Today now takes you straight to Discover, even when you'd left a recipe open on Recipes.
- Behind the build: a new UI test opens a recipe, taps Keep browsing and checks the recipe closes; it failed on the old code first.

## 2026-11-16 · Tester feedback 1 slice 1 · 3ed805c
- For you: a recipe with a cuisine shows a "More Italian recipes" button under its name — tap it to see every Italian recipe you have. Set the cuisine with the times and category, and imported recipes bring a clean cuisine with them.
- Behind the build: two reviewers caught that the button could leave you on the recipe and that "Italian" and "italian" counted twice; both are fixed and a UI test taps the button end to end.

## 2026-11-16 · 🟡 Inbox: nutrition 0 g → 0% RI · 23d2025d
- For you: the Nutrition card reads 0% for anything a recipe doesn't contain, like salt in a salt-free dish, so the label matches what's on the plate.
- Behind the build: new tests failed on the old code first, and a challenger added checks so odd numbers can never crash the label.

## 2026-11-16 · Smell Batch A slice 1 · 9fc278a
- For you: recipe pages work just as before, with tidier code behind the Nutrition card so it's easier to keep improving.
- Behind the build: every line of the nutrition label — value, unit and reference intake — is now checked by tests, and a reviewer and a challenger compared the move line by line.

## 2026-11-16 · My Cookbook slice 3 · 0adbf0b
- For you: share any page of your cookbook — tap the share icon on a dish and send a picture of it, with your photo, when you made it and your stars, to anyone you like.
- Behind the build: a reviewer and a challenger found eight things to fix first, from sharper landscape photos to a darker shade under the name, and new tests check the picture itself.

## 2026-11-16 · My Cookbook slice 2 · dde3797
- For you: Me opens on your cookbook with a row for you underneath — your name, photo, cooks this year and badges earned. Tap it for your profile and trophy shelf; View all badges takes you straight there.
- Behind the build: a reviewer and a challenger found seven things to fix first, including a VoiceOver label that read out a slash.

## 2026-11-15 · My Cookbook slice 1 · 53fb4b1
- For you: Me now opens on My Cookbook — a full page for every dish you've cooked, with your photo (or the recipe's picture), how many times you've made it and your stars. Tap a page to cook it again.
- Behind the build: a reviewer and a challenger found nine things to fix first, and pages grow with your text size.

## 2026-11-15 · Made-it moment · e48fd5c
- For you: finishing a recipe now celebrates properly — the dish pops in with a tick, you see how many times you've made it and your cooks this week, with confetti and a haptic of its own.
- Behind the build: the moment follows Reduce Motion, and VoiceOver hears it as one summary.

## 2026-11-15 · 🐞 Inbox: View-all badge UI test red · 732ec22
- For you: on a new install, Welcome Aboard joins your badges quietly, and View all badges takes you straight to your trophy shelf.
- Behind the build: the cause came from the failing test's accessibility tree, and a new test failed before the fix and passes with it.

## 2026-11-15 · Inbox 🟡 ephemeral link import · 7041540
- For you: recipe sites you import from keep their cookies in memory while the app is open, and Reset clears what the app kept from earlier builds.
- Behind the build: a test now checks cookies in a separate jar so it can tell when they leak.

## 2026-11-15 · Discovery perf budget (main red at 0.565 s) · 19250ff
- For you: Recipes opens and updates faster, especially with a big library.
- Behind the build: a speed test with 300+ recipes keeps it fast; the fix made the code quicker rather than loosening the test.

## 2026-11-15 · Recipes — endless discovery · 2b6847f
- For you: the Recipes tab now keeps going — below your library come chapters like Under 30 minutes, Dinner ideas and New to you, in changing layouts, for as long as you like to scroll.
- Behind the build: tested so each recipe waits its turn before coming back, and screenshotted three screens deep.

## 2026-11-15 · Cooking flow slice 1 (ingredient ticking) · 85bfddf
- For you: tap an ingredient to tick it off — ticked ones settle into "Got it" at the bottom, and when everything's ticked you're asked if you're ready to start cooking. Hold a row to edit its amount.
- Behind the build: a reviewer and a challenger found nine things to polish, from rows moving under your finger to VoiceOver actions.

## 2026-11-15 · 🐞 #16 froze on badge reveal after a web import with sync on · aed7309
- For you: with iCloud sync on, importing a web recipe right after opening the app runs more smoothly while a badge appears.
- Behind the build: the likely cause was fixed, and slow steps now leave a note in the device log so anything left is quicker to find.

## 2026-11-15 · Inbox 🟡 privacy §5.1 recent searches + policy audit · 037a8ea
- For you: the Privacy Policy is dated 15 Nov 2026 and explains in more detail what's kept on your phone and what goes to your own iCloud; the web search screen says your recent searches stay on this device.
- Behind the build: two separate reviewers checked every claim in the policy against the code.

## 2026-11-15 · Inbox 🔴 photo files kept on other devices after a Reset elsewhere · e67da6f
- For you: with iCloud sync on, a Reset on one device also clears your recipe photos from your other devices the next time they open the app.
- Behind the build: a guard keeps any photo that hasn't reached iCloud yet, so everything unsent stays safe.

## 2026-11-15 · Inbox 🔴 store history purged while sync is off · 8be3cb1
- For you: recipes you delete while sync is off stay deleted on your other devices when you turn it back on, even weeks later.
- Behind the build: history is tidied up to the last finished iCloud upload, so every change is sent first.

## 2026-11-14 · 🐞 Inbox: photo removals made while sync is off never reached iCloud · 4b28065
- For you: a photo you remove while sync is off is removed from your other devices once sync is back on.
- Behind the build: two reviewers checked it, and their shared note became the next fix above.

## 2026-11-14 · Inbox 🔴 cook history came back after a Reset elsewhere (sync on) · 29addf7
- For you: with iCloud sync on, a Reset on one device keeps your cooking streak fresh on your other devices too.
- Behind the build: two reviewers agreed on the fix — the on-device copy now follows the synced library every time it loads.

## 2026-11-14 · 🐞 Inbox: Reset left photo files + recent web searches · 3d042a4
- For you: Reset now also clears the photos you added and your recent web searches.
- Behind the build: two reviewers agreed on two fixes, including keeping your existing recent searches through the update.

## 2026-11-14 · 🔴 Privacy text said recipe photos stay on device (they sync since 9a44acb) · 4af4f67
- For you: the Privacy Policy and the iCloud sync switch explain clearly that recipe photos sync to your own iCloud, list everything that syncs and when sync starts and stops.
- Behind the build: two independent reviewers compared the text with the app's behaviour.

## 2026-11-14 · Data safety 2/4 slice 4b-2c (erased elsewhere while closed) · cf12e72
- For you: with iCloud sync on, a shopping list you clear on one device stays clear when you open another.
- Behind the build: a challenge pass caught a threading risk before it reached a build.

## 2026-11-14 · Data safety 2/4 slice 4b-2b (fold same shopping/kitchen item from two devices) · ab755c3
- For you: with iCloud sync on, adding "Eggs" on two devices gives you one line on your shopping list, with the larger amount.
- Behind the build: a two-step merge keeps every amount safe when both devices tidy up at the same moment.

## 2026-11-14 · Data safety 2/4 slice 4b-2a (photo deletes reach iCloud) · 481cd33
- For you: with iCloud sync on, a recipe or photo you delete on one device stays deleted on your others.
- Behind the build: a review caught a clean-up that could have removed photos after a failed download; the design changed so deletes happen at the moment you make them.

## 2026-11-14 · Data safety 2/4 slice 4b-1 (recipe photo sync, RecipeModel 17) · 3c995f9
- For you: with iCloud sync on, recipe photos you add or replace appear on your other devices too.
- Behind the build: the library upgrades in place on launch, with every recipe kept.

## 2026-11-14 · 🐞 Recipe facts card overlap (owner screenshot: "Intermediate" ran into "Main course") · f2cd226
- For you: the facts card on a recipe fits neatly — one row when everything fits, two when it doesn't, with words wrapping cleanly.
- Behind the build: started from a screenshot sent in from a phone; new tests cover each layout.

## 2026-11-14 · Data safety 2/4 slice 3b-2b (opt-in iCloud sync switch + Privacy §7) · a4ee07f
- For you: a new "Sync with iCloud" switch in Me → Settings → Data Management keeps your recipes, plans and lists in step across your devices, using your own iCloud. It takes effect the next time you open the app.
- Behind the build: a challenge pass made sure your choice survives a Reset and that the Privacy Policy matches what syncs.

Earlier builds are in the Log in `BACKLOG.md` (older lines move to `docs/LOG.md`).
