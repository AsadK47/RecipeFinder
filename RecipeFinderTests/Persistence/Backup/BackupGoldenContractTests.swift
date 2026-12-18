import Testing
import Foundation
@testable import RecipeFinder

/// Data contract (Kaizen (d)): a committed v1 backup with every field of every store filled must restore into an
/// empty library and export again unchanged. A renamed or dropped key, a field that silently falls back to its default
/// on decode, or a store that loses a field on restore all fail here. The golden file is never rewritten to match the
/// app: a backup a cook saved last year is fixed too. A new field gets a new golden (or a schemaVersion bump), and this
/// file keeps restoring.
@MainActor
@Suite struct BackupGoldenContractTests {

    private static var goldenURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/Backup/golden-v1.recipefinderbackup")
    }

    private static func goldenData() throws -> Data {
        try Data(contentsOf: goldenURL)
    }

    /// The JSON object without `exportedAt`, which a fresh export stamps with now.
    private static func comparable(_ data: Data) throws -> NSDictionary {
        var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "exportedAt")
        return object as NSDictionary
    }

    /// Every key path in a JSON value ("recipes[].ingredients[].section"); keys under `badges` are badge ids, not schema.
    static func keyPaths(_ value: Any, prefix: String = "") -> Set<String> {
        if let array = value as? [Any] {
            return array.reduce(into: Set<String>()) { $0.formUnion(keyPaths($1, prefix: prefix + "[]")) }
        }
        guard let object = value as? [String: Any] else { return [] }
        var paths = Set<String>()
        for (key, child) in object {
            let name = prefix == "badges" ? "*" : key
            let path = prefix.isEmpty ? name : "\(prefix).\(name)"
            paths.insert(path)
            paths.formUnion(keyPaths(child, prefix: path))
        }
        return paths
    }

    @Test func goldenFillsEveryKeyTheAppWrites() throws {
        let golden = try Self.goldenData()
        let written = try BackupCodec.encode(BackupCodec.decode(golden))

        let goldenPaths = Self.keyPaths(try JSONSerialization.jsonObject(with: golden))
        let writtenPaths = Self.keyPaths(try JSONSerialization.jsonObject(with: written))

        #expect(writtenPaths.subtracting(goldenPaths).sorted() == [],
                "The app writes keys the golden backup lacks — add them to a new golden and keep this one restoring")
        #expect(goldenPaths.subtracting(writtenPaths).sorted() == [],
                "Keys in the golden backup the app no longer writes — an old backup would lose them on restore")
    }

    @Test func goldenDecodesAndEncodesUnchanged() throws {
        let golden = try Self.goldenData()
        let written = try BackupCodec.encode(BackupCodec.decode(golden))
        #expect(try Self.comparable(written) == Self.comparable(golden))
    }

    @Test func goldenRestoresIntoEmptyLibraryAndExportsUnchanged() throws {
        let golden = try Self.goldenData()
        let h = BackupServiceTests.makeHarness()

        try h.service.importData(golden)
        let exported = try h.service.exportData()

        #expect(try Self.comparable(exported) == Self.comparable(golden))
    }

    @Test func keyPathsNameNestedFieldsAndTreatBadgeIdsAsData() {
        let json: [String: Any] = [
            "recipes": [["ingredients": [["section": "Sauce"]]]],
            "badges": ["first_recipe": ["title": "First"]],
        ]
        #expect(Self.keyPaths(json) == [
            "recipes", "recipes[].ingredients", "recipes[].ingredients[].section",
            "badges", "badges.*", "badges.*.title",
        ])
    }
}
