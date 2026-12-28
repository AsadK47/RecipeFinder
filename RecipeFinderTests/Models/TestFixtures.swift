import Foundation
import Testing
@testable import RecipeFinder

/// The one way tests build a plain `RecipeModel`: every field has a dull default, so a test names only the
/// fields its behaviour reads. Keep defaults stable — tests rely on them (pinned by `TestFixturesTests`).
enum TestFixtures {
    static func recipe(
        id: UUID = UUID(),
        name: String = "Dinner",
        category: String = "Main",
        difficulty: String = "Basic",
        prepTime: String = "10 minutes",
        cookingTime: String = "20 minutes",
        baseServings: Int = 2,
        currentServings: Int? = nil,
        ingredients: [Ingredient] = [],
        prePrepInstructions: [String] = [],
        instructions: [String] = [],
        notes: String = "",
        imageName: String? = nil,
        isFavorite: Bool = false,
        tags: [String] = [],
        dietaryInfo: DietaryInfo = DietaryInfo(),
        isSampleRecipe: Bool = false,
        cookCount: Int = 0,
        lastCookedAt: Date? = nil,
        rating: Int = 0,
        cuisine: String? = nil,
        photoNames: [String] = [],
        sourceText: String? = nil
    ) -> RecipeModel {
        RecipeModel(
            id: id, name: name, category: category, difficulty: difficulty,
            prepTime: prepTime, cookingTime: cookingTime,
            baseServings: baseServings, currentServings: currentServings,
            ingredients: ingredients, prePrepInstructions: prePrepInstructions, instructions: instructions,
            notes: notes, imageName: imageName, isFavorite: isFavorite, tags: tags, dietaryInfo: dietaryInfo,
            isSampleRecipe: isSampleRecipe, cookCount: cookCount, lastCookedAt: lastCookedAt, rating: rating,
            cuisine: cuisine, photoNames: photoNames, sourceText: sourceText
        )
    }

    /// A fresh, empty `UserDefaults` suite of its own — never `.standard`, so a test can't read or leak app state.
    static func defaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: "RecipeFinderTests.\(UUID().uuidString)"))
    }

    /// A `LocalStore` over its own fresh `defaults()` suite.
    static func storage() throws -> LocalStore {
        LocalStore(userDefaults: try defaults())
    }

    /// One of each named food, no amount or unit ("1 × onion").
    static func ingredients(_ names: [String]) -> [Ingredient] {
        names.map { Ingredient(baseQuantity: 1, unit: "", name: $0) }
    }

    /// The one canned `HTMLFetching` for tests: answers by absolute URL string, so a test scripts status codes,
    /// redirects and bodies with no network. An unscripted URL throws `RecipeImportError.invalidResponse`.
    struct FakeFetcher: HTMLFetching {
        struct Stub {
            var status: Int = 200
            var headers: [String: String] = [:]
            var body: String = ""
            /// Raw bytes returned verbatim; when set, overrides `body` (e.g. ISO-8859-1 recipe blogs).
            var bodyData: Data? = nil
        }

        let stubs: [String: Stub]

        init(stubs: [String: Stub]) {
            self.stubs = stubs
        }

        /// One page, status 200, at one URL.
        init(url: String, body: String) {
            self.init(stubs: [url: Stub(body: body)])
        }

        func fetch(_ request: URLRequest) async throws -> (data: Data, response: HTTPURLResponse) {
            guard let url = request.url, let stub = stubs[url.absoluteString],
                  let response = HTTPURLResponse(
                      url: url, statusCode: stub.status, httpVersion: nil, headerFields: stub.headers
                  ) else {
                throw RecipeImportError.invalidResponse
            }
            return (stub.bodyData ?? Data(stub.body.utf8), response)
        }
    }
}

extension PersistenceController {
    /// The stored library, empty when it can't be read; the app tells the two apart (`readLibrary`).
    func fetchRecipesAsync() async -> [RecipeModel] {
        await readLibrary() ?? []
    }
}

/// Defaults that live in memory, for a test whose outcome turns on a stored flag. The simulator now and then refuses
/// a suite's write ("Couldn't write values for keys … Path not accessible", 1,048 times in Build & Test 52218823952),
/// and the flag then reads as never set. Overrides every accessor `LocalStore` uses.
final class InMemoryDefaults: UserDefaults, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: Any] = [:]

    override func object(forKey defaultName: String) -> Any? { lock.withLock { values[defaultName] } }
    override func string(forKey defaultName: String) -> String? { object(forKey: defaultName) as? String }
    override func data(forKey defaultName: String) -> Data? { object(forKey: defaultName) as? Data }
    override func array(forKey defaultName: String) -> [Any]? { object(forKey: defaultName) as? [Any] }
    override func bool(forKey defaultName: String) -> Bool { object(forKey: defaultName) as? Bool ?? false }
    override func integer(forKey defaultName: String) -> Int { object(forKey: defaultName) as? Int ?? 0 }
    override func double(forKey defaultName: String) -> Double { object(forKey: defaultName) as? Double ?? 0 }
    override func dictionaryRepresentation() -> [String: Any] { lock.withLock { values } }

    override func set(_ value: Any?, forKey defaultName: String) { lock.withLock { values[defaultName] = value } }
    override func set(_ value: Bool, forKey defaultName: String) { set(value as Any?, forKey: defaultName) }
    override func set(_ value: Int, forKey defaultName: String) { set(value as Any?, forKey: defaultName) }
    override func set(_ value: Double, forKey defaultName: String) { set(value as Any?, forKey: defaultName) }
    override func removeObject(forKey defaultName: String) { lock.withLock { values[defaultName] = nil } }
}
