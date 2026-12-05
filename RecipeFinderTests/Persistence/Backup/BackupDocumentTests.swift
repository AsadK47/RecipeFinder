import Testing
import Foundation
import UniformTypeIdentifiers
@testable import RecipeFinder

/// Pins the `.recipefinderbackup` file type: declared in Info.plist (not a dynamic `dyn.` type) and a byte-exact round trip.
@Suite struct BackupDocumentTests {

    @Test func backupType_isTheDeclaredRecipeFinderType() {
        #expect(BackupDocument.backupType.identifier == "com.recipefinder.backup")
        #expect(!BackupDocument.backupType.isDynamic)
    }

    @Test func backupType_isJSONWithTheBackupExtension() {
        #expect(BackupDocument.backupType.conforms(to: .json))
        #expect(BackupDocument.backupType.preferredFilenameExtension == BackupCodec.fileExtension)
    }

    @Test func backupExtension_resolvesToTheDeclaredType() throws {
        let resolved = try #require(UTType(filenameExtension: BackupCodec.fileExtension))
        #expect(resolved == BackupDocument.backupType)
    }

    @Test func readableTypes_acceptBackupAndPlainJSON() {
        #expect(BackupDocument.readableContentTypes == [BackupDocument.backupType, .json])
    }

    @Test func fileRoundTrip_restoresTheSameArchive() throws {
        let recipe = RecipeModel(
            name: "Soup", category: "Main", difficulty: "Basic", prepTime: "5 min", cookingTime: "10 min",
            baseServings: 2, ingredients: [], prePrepInstructions: [], instructions: ["Stir."], notes: ""
        )
        let data = try BackupCodec.encode(BackupArchive(exportedAt: Date(timeIntervalSince1970: 1_700_000_000),
                                                        recipes: [recipe]))

        let wrapper = BackupDocument.fileWrapper(for: data)
        let read = try BackupDocument.contents(of: wrapper)

        #expect(read == data)
        let restored = try BackupCodec.decode(read)
        #expect(restored.recipes.map(\.id) == [recipe.id])
        #expect(restored.recipes.map(\.name) == ["Soup"])
    }

    @Test func contents_rejectsAFolder() {
        let folder = FileWrapper(directoryWithFileWrappers: [:])
        #expect(throws: CocoaError.self) {
            try BackupDocument.contents(of: folder)
        }
    }
}
