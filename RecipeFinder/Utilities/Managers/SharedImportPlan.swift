import Foundation

/// What the Recipes tab does with the share extension's inbox, decided off the view so the rules are unit tested:
/// every finished recipe is saved, the first link or text opens a sheet (one sheet at a time), and later links/texts
/// go back into the inbox for the next foreground.
struct SharedImportPlan: Equatable {
    /// A share that needs the cook's review in a sheet.
    enum Interactive: Equatable {
        case url(String)
        case text(String)
    }

    /// Whether a finished recipe from the extension may be saved silently.
    enum Verdict: Equatable {
        case add
        /// A recipe with the same name (ignoring case and surrounding spaces) is already in the library.
        case duplicate
        /// Missing ingredients or steps — the interactive import gates on this, so the silent path must too.
        case incomplete
    }

    private(set) var extracted: [ExtractedRecipeData] = []
    private(set) var interactive: Interactive?
    /// Oldest first, as they were shared.
    private(set) var requeued: [Interactive] = []

    init(payloads: [SharedImportInbox.Payload]) {
        for payload in payloads {
            let share: Interactive
            switch payload {
            case .extracted(let data):
                extracted.append(data)
                continue
            case .url(let url): share = .url(url)
            case .text(let text): share = .text(text)
            }
            if interactive == nil {
                interactive = share
            } else {
                requeued.append(share)
            }
        }
    }

    /// Puts the shares that didn't get the sheet back into the inbox, oldest first.
    func requeue(storeURL: (String) -> Void, storeText: (String) -> Void) {
        for share in requeued {
            switch share {
            case .url(let url): storeURL(url)
            case .text(let text): storeText(text)
            }
        }
    }

    static func verdict(for recipe: RecipeModel, existingNames: [String]) -> Verdict {
        let key = recipe.name.nameKey
        if existingNames.contains(where: { $0.nameKey == key }) { return .duplicate }
        if recipe.ingredients.isEmpty || recipe.instructions.isEmpty { return .incomplete }
        return .add
    }
}

/// The Recipes tab's import toast: its words and how the import went, so a failure never wears a success tick.
struct RecipeImportNote: Equatable {
    enum Kind: Equatable {
        case saved
        /// Nothing went wrong, but nothing was added (the recipe is already there).
        case notice
        case failed
    }

    let message: String
    let kind: Kind

    static func saved(_ message: String) -> Self { Self(message: message, kind: .saved) }
    static func notice(_ message: String) -> Self { Self(message: message, kind: .notice) }
    static func failed(_ message: String) -> Self { Self(message: message, kind: .failed) }

    var symbol: String {
        switch kind {
        case .saved: "checkmark.circle.fill"
        case .notice: "info.circle.fill"
        case .failed: "exclamationmark.circle.fill"
        }
    }

    /// How a saved recipe arrived; the success toast is built from it so a save always wears the tick.
    enum SaveSource: CaseIterable {
        case imported
        case added

        func note(name: String) -> RecipeImportNote {
            switch self {
            case .imported: .imported(name: name)
            case .added: .added(name: name)
            }
        }
    }

    /// The save toast when Fits you keeps the recipe out of the list, so it isn't a mystery where it went.
    var hiddenByFitsYou: Self { Self(message: message + " · hidden by Fits you", kind: kind) }

    /// A recipe from a link or share was saved to the library.
    static func imported(name: String) -> Self { .saved("Imported \"\(name)\"") }

    /// A recipe the cook reviewed in the wizard was saved to the library.
    static func added(name: String) -> Self { .saved("Added \"\(name)\"") }

    /// Saving the recipe to the library failed; the cook can try again.
    static func saveFailed(name: String) -> Self { .failed("Couldn't save \"\(name)\". Please try again.") }

    /// Shared free text held no recipe the importer could read.
    static let noRecipeInText = Self.failed("Couldn't find a recipe in the shared text")

    /// The toast for a share that wasn't saved silently; `nil` for `.add`, whose toast follows the save.
    static func forShare(_ verdict: SharedImportPlan.Verdict, name: String) -> Self? {
        switch verdict {
        case .add: nil
        case .duplicate: .notice("\"\(name)\" is already in your recipes")
        case .incomplete: .failed("Couldn't read a full recipe from that share")
        }
    }
}
