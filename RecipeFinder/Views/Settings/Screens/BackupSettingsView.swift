import SwiftUI

/// Settings › iCloud & data › Backup & restore: the library to a file and back (photos not included).
struct BackupSettingsView: View {
    @Environment(\.recipeStore) private var recipeStore
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var export: BackupExport?
    @State private var backupMessage: String?
    @State private var backupMessageIsError = false
    @State private var isPreparingBackup = false

    var body: some View {
        SettingsScreen("Backup & restore") {
            SettingsCard {
                VStack(alignment: .leading, spacing: AppTheme.spacing16) {
                    HStack(spacing: AppTheme.spacing12) {
                        SettingsIconTile(systemName: "externaldrive.fill")

                        VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                            Text("Back up your library")
                                .font(.body)
                                .adaptiveForegroundColor()

                            Text("Save your library to a file, or restore from one")
                                .font(.caption)
                                .adaptiveSecondaryForeground()
                        }
                    }

                    Text("Exports your recipes, notes, groceries, kitchen, meal plans, badges, cooking streak and tips to a single file. Photos aren't included. Importing merges a backup into your current library without overwriting anything.")
                        .font(.subheadline)
                        .adaptiveSecondaryForeground()
                        .fixedSize(horizontal: false, vertical: true)

                    // The screen's one filled button (Screen rule 1); restoring is the lesser, rarer action.
                    PrimaryButton("Export backup", systemImage: "square.and.arrow.up", fillWidth: true,
                                  isLoading: isPreparingBackup, action: exportBackup)
                        .accessibilityLabel(isPreparingBackup ? "Preparing backup" : "Export backup")

                    PrimaryButton("Import backup", systemImage: "square.and.arrow.down", fillWidth: true,
                                  variant: .secondary) {
                        isImporting = true
                    }
                }
                .padding(AppTheme.spacing20)
            }
        }
        // An alert, not an inline label: the label rendered below the fold and auto-hid, so users saw no feedback.
        .errorAlert(backupMessageIsError ? "Backup problem" : "Done", message: $backupMessage)
        .fileExporter(
            isPresented: $isExporting,
            document: export.map { BackupDocument(data: $0.data) },
            contentType: BackupDocument.backupType,
            defaultFilename: BackupCodec.defaultFilename()
        ) { result in
            if case .failure = result {
                showBackupMessage("Couldn't save the backup.", isError: true)
            } else if let export {
                showBackupMessage(export.savedMessage, isError: export.recipesLeftOut > 0)
            }
        }
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [BackupDocument.backupType, .json]
        ) { result in
            switch result {
            case let .success(url):
                importBackup(from: url)
            case .failure:
                showBackupMessage("Couldn't open that file.", isError: true)
            }
        }
    }

    private func exportBackup() {
        isPreparingBackup = true
        Task {
            // Yield so the spinner renders before the (multi-second) export work runs.
            await Task.yield()
            defer { isPreparingBackup = false }
            do {
                export = try BackupService().exportData()
                isExporting = true
            } catch {
                showBackupMessage((error as? BackupError)?.errorDescription ?? "Couldn't create the backup.", isError: true)
            }
        }
    }

    private func importBackup(from url: URL) {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }

        do {
            let data = try Data(contentsOf: url)
            try BackupService().importData(data)

            // Re-fetch so the merged recipes appear in the library immediately.
            recipeStore.load()

            showBackupMessage("Backup restored. Anything your library was missing has been added.", isError: false)
            HapticManager.shared.success()
        } catch let error as BackupError {
            showBackupMessage(error.errorDescription ?? "That backup couldn't be restored.", isError: true)
            HapticManager.shared.error()
        } catch {
            showBackupMessage("Couldn't read that backup.", isError: true)
            HapticManager.shared.error()
        }
    }

    private func showBackupMessage(_ message: String, isError: Bool) {
        backupMessageIsError = isError
        backupMessage = message
    }
}

#Preview {
    NavigationStack {
        BackupSettingsView()
    }
}
