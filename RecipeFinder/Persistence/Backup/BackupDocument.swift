import SwiftUI
import UniformTypeIdentifiers

/// `FileDocument` wrapper letting `fileExporter`/`fileImporter` move `BackupCodec` bytes as a `.recipefinderbackup` file.
struct BackupDocument: FileDocument {
    /// Declared in Info.plist (`UTExportedTypeDeclarations`, conforms to `public.json`, extension `BackupCodec.fileExtension`).
    static let backupType = UTType(exportedAs: "com.recipefinder.backup", conformingTo: .json)

    static var readableContentTypes: [UTType] { [backupType, .json] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = try Self.contents(of: configuration.file)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        Self.fileWrapper(for: data)
    }

    static func fileWrapper(for data: Data) -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }

    /// Checks `isRegularFile` first: `regularFileContents` raises an uncatchable exception on a folder wrapper.
    static func contents(of wrapper: FileWrapper) throws -> Data {
        guard wrapper.isRegularFile, let contents = wrapper.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return contents
    }
}
