import Foundation

extension RecipeImporter {
    /// The importer the add flow reads links with. In DEBUG, `-import-fixture` answers every link with
    /// `ShowcaseImportFixture`'s page (App Store frame 1), so the frame never depends on someone else's website.
    static func forAddFlow() -> RecipeImporter {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains(ShowcaseImportFixture.launchArgument) {
            return RecipeImporter(fetcher: ShowcaseImportFixture.Fetcher(), isNetworkAvailable: { true })
        }
        #endif
        return RecipeImporter()
    }
}

#if DEBUG
/// A recipe blog page kept in the app for App Store frame 1 ("Paste a link. Get a recipe."): schema.org JSON-LD
/// like most recipe sites, read by the real parser. The picture is a bundled illustration (Meat Lasagne's), and the
/// name differs from every bundled recipe so no "Recipe Already Saved" alert covers the frame (`ShowcaseSeedTests`).
enum ShowcaseImportFixture {
    static let launchArgument = "-import-fixture"
    /// What the UI test pastes; `example.com` is reserved, so the link can't belong to a real blog.
    static let pastedLink = "https://www.example.com/recipes/weeknight-lasagne"
    static let recipeName = "Weeknight Lasagne"
    static let pictureReference = BundledRecipeArt.referencePrefix + "87CED887-4C83-5788-829E-E54BF1208E4A"

    /// Answers any request with the page, as a 200 for the requested URL.
    struct Fetcher: HTMLFetching {
        func fetch(_ request: URLRequest) async throws -> (data: Data, response: HTTPURLResponse) {
            guard let url = request.url,
                  let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                                 headerFields: ["Content-Type": "text/html; charset=utf-8"])
            else { throw RecipeImportError.invalidResponse }
            return (Data(ShowcaseImportFixture.page.utf8), response)
        }
    }

    static let page = """
    <!doctype html>
    <html lang="en"><head><meta charset="utf-8"><title>\(recipeName)</title>
    <script type="application/ld+json">
    {
      "@context": "https://schema.org",
      "@type": "Recipe",
      "name": "\(recipeName)",
      "description": "A rich beef ragù layered with silky white sauce, ready for the oven in twenty minutes.",
      "image": "\(pictureReference)",
      "prepTime": "PT20M",
      "cookTime": "PT45M",
      "recipeYield": "6",
      "recipeCategory": "Main",
      "recipeCuisine": "Italian",
      "recipeIngredient": [
        "500g beef mince",
        "1 onion, finely chopped",
        "2 garlic cloves, crushed",
        "2 x 400g tins chopped tomatoes",
        "2 tbsp tomato purée",
        "1 tsp dried oregano",
        "50g butter",
        "50g plain flour",
        "600ml milk",
        "12 dried lasagne sheets",
        "100g cheddar, grated"
      ],
      "recipeInstructions": [
        {"@type": "HowToStep", "text": "Heat the oven to 190°C (170°C fan)."},
        {"@type": "HowToStep", "text": "Brown the mince in a large pan, then add the onion and garlic and cook for 5 minutes until soft."},
        {"@type": "HowToStep", "text": "Stir in the tomatoes, purée and oregano and simmer for 15 minutes until thick."},
        {"@type": "HowToStep", "text": "Melt the butter, stir in the flour for 1 minute, then whisk in the milk until smooth and thickened."},
        {"@type": "HowToStep", "text": "Layer ragù, pasta and white sauce in a baking dish three times, finishing with white sauce and the cheese."},
        {"@type": "HowToStep", "text": "Bake for 40–45 minutes until golden and bubbling, then rest for 10 minutes before slicing."}
      ]
    }
    </script></head>
    <body><h1>\(recipeName)</h1></body></html>
    """
}
#endif
