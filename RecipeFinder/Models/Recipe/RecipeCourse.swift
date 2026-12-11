import Foundation

/// One rule for "is this a dinner?", shared by Profile's stats, Plan my week's deck and Plan's Use soon line.
/// Imports keep the source's course name ("Dinner", "Main Course"), so a dinner is any of these, not only the
/// bundled "Main" / "Soup" (challenger 2026-12-11: imported dinners counted 0 and never reached the deck).
enum RecipeCourse {
    /// Keep in step with the parser's course words (`RecipeParser+WPRM.swift` `courseWords`).
    static let dinnerCourses: Set<String> = [
        "main meal", "main meals", "main", "mains", "main course", "main courses", "main dish", "main dishes", "dinner", "dinners", "supper",
        "entree", "entrée", "entrees", "entrées", "soup", "soups",
    ]

    static func isDinner(_ recipe: RecipeModel) -> Bool {
        dinnerCourses.contains(recipe.category.nameKey)
    }
}
