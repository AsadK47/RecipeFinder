#!/usr/bin/env python3
"""Trim USDA FSIS FoodKeeper (CC0) to the bundled shelf-life table the app's use-by estimate reads.

Source: tools/foodkeeper/foodkeeper-v128.json — FoodKeeper data version 128 (modified 09-06-2018), the dataset at
https://catalog.data.gov/dataset/fsis-foodkeeper-data (licence on that page: CC0 1.0,
https://creativecommons.org/publicdomain/zero/1.0/). fsis.usda.gov answers 403 to this sandbox, so the copy is a
GitHub mirror (lakshita-07/FoodGuard backend/data/foodkeeper.json — its own header says "Public domain (U.S. Government
work)", retrieved 2026-09-28; fetched from GitHub here 2026-11-29). Spot-checked against two independent mirrors: every
storage field of the 128 products in FlamingLasrSwrd/structr-recipe and the 29 in JarmonN/HealthyFresh matched (about
a fifth of the 661 products). The mirror leaves out the "after opening" columns, which this table doesn't use.

Run from the repo root:  python3 tools/shelf-life.py          (writes the app's JSON)
                         python3 tools/shelf-life.py --check  (fails if the committed JSON is stale)
"""
import json, os, re, statistics, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(ROOT, "tools", "foodkeeper", "foodkeeper-v128.json")
OUTPUT = os.path.join(ROOT, "RecipeFinder", "Models", "KitchenInventory", "shelf-life.json")

# "Hours" is a counter limit ("2 hours" for a cream pie), not a shelf life: it counts as no cupboard figure.
DAYS_PER = {"Days": 1, "Weeks": 7, "Months": 30, "Years": 365}
INDEFINITELY = 3650

# FoodKeeper groups left out: food for babies, ready meals and leftovers, and shelf-stable or frozen versions of
# meat — "chicken" should never borrow canned chicken's five years or a nugget's freezer life.
SKIPPED_GROUPS = {
    ("Baby Food", None), ("Food Purchased Frozen", None), ("Meat", "Shelf Stable Foods"),
    ("Meat", "Stuffed or Assembled"), ("Poultry", "Cooked or Processed"), ("Poultry", "Shelf Stable Foods"),
    ("Poultry", "Stuffed or Assembled"), ("Baked Goods", "Refrigerated Dough"),
}
SKIPPED_NAME_WORDS = {"leftover", "leftovers", "dishes", "salad"}  # whole words: "Radishes" stays

# UK changes, each with its source. Eggs: UK eggs carry a best-before of at most 28 days after laying (Regulation
# (EC) No 589/2008 Art. 13, retained UK law — legislation.gov.uk/eur/2008/589/article/13), and the FSA's "Advice on
# safe storage, handling and use of eggs for catering" (gov.uk, 2026-08-20) says "ideally keep refrigerated" and not to
# use them past that date. So the top of FoodKeeper's 3–5 weeks can't apply here: the range becomes 3–4 weeks, its low
# end (counted from purchase, like every figure here) unchanged — the box's own date wins once the cook sets it.
# Fridges: the FSA asks for 5 °C or below (food.gov.uk "best-before and use-by dates"), a touch warmer than
# FoodKeeper's 40 °F (4.4 °C) — covered by always taking the cautious end of a range, so no number changes for it.
# Mozzarella: UK shops sell it as the fresh ball in brine, so it (and burrata) belongs with FoodKeeper's soft cheeses,
# not its shredded block — a keyword moves, no figure changes.
UK_OVERRIDES = {
    ("Eggs", "in shell"): {"fridge": [21, 28]},
}
UK_KEYWORDS = {
    ("Cheese", "soft such as brie, bel paese, goat"): {"add": ["mozzarella", "burrata"]},
    ("Cheese", "shredded; cheddar, mozzarella, etc."): {"remove": ["mozzarella"]},
}

# The app's categories (CategoryClassifier) → FoodKeeper groups, for a food no entry matches. Chilled groups take the
# lower quartile of the group's cautious keeps-days (an unknown cheese or fish errs early); cupboard groups the median
# (the lower quartile gave bakery one day). Categories with no sensible group (Other, Frozen) get none: no date beats
# a wild guess.
CATEGORY_GROUPS = {
    "Meat": [("Meat", "Fresh")],
    "Poultry": [("Poultry", "Fresh")],
    "Seafood": [("Seafood", "Fresh"), ("Seafood", "Shellfish")],
    "Dairy & Eggs": [("Dairy Products & Eggs", None)],
    "Produce": [("Produce", "Fresh Vegetables"), ("Produce", "Fresh Fruits")],
    "Vegetables": [("Produce", "Fresh Vegetables")],
    "Fruits": [("Produce", "Fresh Fruits")],
    "Herbs & Fresh Spices": [("Produce", "Fresh Vegetables")],
    "Bakery": [("Baked Goods", "Bakery")],
    "Grains & Pasta": [("Grains, Beans & Pasta", None)],
    "Legumes & Pulses": [("Grains, Beans & Pasta", None)],
    "Baking Supplies": [("Baked Goods", "Baking and Cooking")],
    "Sauces & Condiments": [("Condiments, Sauces & Canned Goods", None)],
    "Canned & Jarred": [("Condiments, Sauces & Canned Goods", None), ("Shelf Stable Foods", None)],
    "Beverages": [("Beverages", None)],
    "Nuts & Seeds": [("Shelf Stable Foods", None)],
    "Oils & Fats": [("Shelf Stable Foods", None)],
    "Sweeteners": [("Shelf Stable Foods", None)],
    "Snacks": [("Shelf Stable Foods", None)],
    "Dried Spices & Seasonings": [("Shelf Stable Foods", None)],
}


def to_days(value, metric):
    if metric == "Indefinitely":
        return INDEFINITELY
    if metric not in DAYS_PER or value in (None, ""):
        return None
    return int(round(float(value) * DAYS_PER[metric]))


def storage(product, *prefixes):
    """The widest [min, max] in days over the given column prefixes ("Pantry", "DOP_Pantry"); None without numbers."""
    lows, highs = [], []
    for prefix in prefixes:
        metric = product.get(prefix + "_Metric")
        low = to_days(product.get(prefix + "_Min"), metric)
        high = to_days(product.get(prefix + "_Max"), metric)
        if metric == "Indefinitely":
            low = high = INDEFINITELY
        if low is not None:
            lows.append(low)
            highs.append(high if high is not None else low)
    return [min(lows), max(highs)] if lows else None


def says_pack_date(product):
    return any(product.get(k) == "Package use-by date" for k in product if k.endswith("_Metric"))


# Where a food lives decides which range counts. Fresh food (FoodKeeper's chilled groups) lives in the fridge, the
# rest in the cupboard; each falls back to the other place when FoodKeeper gives no figure for it. UK kitchens keep
# these few fresh foods in the cupboard, so their cupboard figure counts.
FRIDGE_GROUPS = ("Dairy Products & Eggs", "Meat", "Poultry", "Seafood", "Produce", "Deli & Prepared Foods",
                 "Vegetarian Proteins")
KEPT_IN_THE_CUPBOARD = {("Potatoes", ""), ("Onions", "yellow, white, red, etc."), ("Garlic", "")}


def keeps(entry):
    """Cautious days at home: the short end of the range for where it's kept."""
    places = ("fridge", "pantry")
    if not entry["group"].startswith(FRIDGE_GROUPS) or (entry["name"], entry.get("subtitle", "")) in KEPT_IN_THE_CUPBOARD:
        places = ("pantry", "fridge")
    for place in places:
        if place in entry:
            return entry[place][0]
    return entry.get("groupGuess")


def build(source):
    groups = {c["ID"]: (c["Category_Name"], c["Subcategory_Name"]) for c in source["categories"]}
    entries = []
    for product in sorted(source["products"], key=lambda p: p["ID"]):
        group = groups[product["Category_ID"]]
        name = product["Name"].strip()
        subtitle = (product.get("Name_subtitle") or "").strip()
        if group in SKIPPED_GROUPS or set(re.findall(r"[a-z]+", (name + " " + subtitle).lower())) & SKIPPED_NAME_WORDS:
            continue
        entry = {"name": name}
        if subtitle:
            entry["subtitle"] = subtitle
        keywords = {k.strip() for k in (product.get("Keywords") or "").split(",") if k.strip()}
        change = UK_KEYWORDS.get((name, subtitle), {})
        keywords = sorted((keywords | set(change.get("add", []))) - set(change.get("remove", [])), key=str.lower)
        entry["keywords"] = keywords
        entry["group"] = group[0] if group[1] is None else f"{group[0]} / {group[1]}"
        # The freezer is left out: a use-by guess is for food kept in the cupboard or fridge.
        for place, prefixes in (("pantry", ("Pantry", "DOP_Pantry")), ("fridge", ("Refrigerate", "DOP_Refrigerate"))):
            days = storage(product, *prefixes)
            if days:
                entry[place] = days
        entry.update(UK_OVERRIDES.get((name, subtitle), {}))
        if keeps(entry) is None:
            if not says_pack_date(product):
                continue  # nothing at home to go on ("When Ripe", freezer only): leave it out
            entry["packDate"] = True  # FoodKeeper says "use the date on the pack" (milk, chilled sauces)
        entries.append((group, entry))

    # "Use the pack date" has no number, but milk is exactly what wants a nudge: until the cook sets the printed date,
    # such a food gets the short end of its own group — the lower quartile of its neighbours' cautious keeps-days.
    for group, entry in entries:
        if entry.get("packDate"):
            days = sorted(keeps(e) for g, e in entries if g == group and not e.get("packDate"))
            low = int(statistics.quantiles(days, n=4, method="inclusive")[0]) if len(days) > 1 else days[0]
            entry["groupGuess"] = low
    for _, entry in entries:
        entry["days"] = keeps(entry)

    fallback = {}
    for category, wanted in CATEGORY_GROUPS.items():
        days = sorted(keeps(e) for g, e in entries if g in wanted and not e.get("packDate"))
        if days:
            chilled = wanted[0][0].startswith(FRIDGE_GROUPS)
            fallback[category] = (int(statistics.quantiles(days, n=4, method="inclusive")[0]) if chilled
                                  else int(statistics.median_low(days)))

    return {
        "source": "USDA FSIS FoodKeeper data, version 128 (2018-09-06)",
        "sourceURL": "https://catalog.data.gov/dataset/fsis-foodkeeper-data",
        "licence": "CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/)",
        "retrieved": "2026-11-29",
        "note": "Generated by tools/shelf-life.py — edit the script, not this file.",
        "categoryFallback": dict(sorted(fallback.items())),
        "entries": [e for _, e in entries],
    }


def render(table):
    """One entry per line: small to bundle, readable in a diff."""
    head = {k: v for k, v in table.items() if k != "entries"}
    lines = [json.dumps(e, ensure_ascii=False, separators=(",", ":")) for e in table["entries"]]
    body = json.dumps(head, ensure_ascii=False, indent=1)[:-2]
    return body + ',\n "entries": [\n  ' + ",\n  ".join(lines) + "\n ]\n}\n"


def main(argv):
    with open(SOURCE, encoding="utf-8") as f:
        text = render(build(json.load(f)))
    if "--check" in argv:
        with open(OUTPUT, encoding="utf-8") as f:
            if f.read() != text:
                sys.exit("shelf-life.json is stale: run python3 tools/shelf-life.py")
        return
    os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)
    with open(OUTPUT, "w", encoding="utf-8") as f:
        f.write(text)


if __name__ == "__main__":
    main(sys.argv[1:])
