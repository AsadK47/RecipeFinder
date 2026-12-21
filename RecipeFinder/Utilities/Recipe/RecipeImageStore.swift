import UIKit
import Kingfisher

private let logger = AppLogger.logger(category: "RecipeImageStore")

/// Persists recipe photos to disk and resolves a saved recipe's image reference; FileManager/dir injectable for tests.
struct RecipeImageStore {
    private let fileManager: FileManager
    private let documentsDirectory: URL?

    init(
        fileManager: FileManager = .default,
        documentsDirectory: URL? = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    ) {
        self.fileManager = fileManager
        self.documentsDirectory = documentsDirectory
    }

    /// Picks the save-time image ref: persist a new image, else keep existing ref, else clean up stale local file and return nil.
    func resolveReference(
        recipeId: UUID,
        selectedImage: UIImage?,
        existingReference: String?,
        previousReference: String?
    ) -> String? {
        if let selectedImage {
            return persist(selectedImage, recipeId: recipeId) ?? previousReference
        }

        if existingReference?.isEmpty == false {
            return existingReference
        }

        if let previousReference, isLocalReference(previousReference),
           let path = absolutePath(for: previousReference) {
            removeFile(atPath: path)
        }

        return nil
    }

    /// Writes JPEG under `RecipeImages/<id>.jpg`; returns a relative path so refs survive container changes (rebuilds, OS updates, reinstalls).
    func persist(_ image: UIImage, recipeId: UUID) -> String? {
        guard let imageData = image.jpegData(compressionQuality: AppTheme.jpegCompressionQuality) else {
            return nil
        }
        guard let documentsDirectory else { return nil }

        let relativePath = "RecipeImages/\(recipeId.uuidString).jpg"
        let imageURL = documentsDirectory.appendingPathComponent(relativePath)

        do {
            try fileManager.createDirectory(
                at: imageURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try imageData.write(to: imageURL, options: .atomic)
            return relativePath
        } catch {
            logger.error("❌ Failed to persist recipe image for \(recipeId): \(error)")
            return nil
        }
    }

    /// Persists non-hero gallery images as `<id>_g<uuid>.jpg`. A count-based index repeated after a delete and
    /// overwrote a kept photo, so every file gets a fresh UUID.
    func persistGallery(_ images: [UIImage], recipeId: UUID) -> [String] {
        var paths: [String] = []
        for (idx, img) in images.enumerated() {
            guard let imageData = img.jpegData(compressionQuality: AppTheme.jpegCompressionQuality),
                  let documentsDirectory else { continue }
            let relativePath = "RecipeImages/\(recipeId.uuidString)_g\(UUID().uuidString).jpg"
            let imageURL = documentsDirectory.appendingPathComponent(relativePath)
            do {
                try fileManager.createDirectory(
                    at: imageURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try imageData.write(to: imageURL, options: .atomic)
                paths.append(relativePath)
            } catch {
                logger.error("❌ Failed to persist gallery image \(idx) for \(recipeId): \(error)")
                continue
            }
        }
        return paths
    }

    /// Deletes the owned on-disk file (no-op for remote/missing), so removed photos don't leak orphaned files.
    func deleteIfLocal(_ reference: String) {
        guard isLocalReference(reference), let path = absolutePath(for: reference) else { return }
        removeFile(atPath: path)
    }

    /// A file gone since the `isLocalReference` check (two deletes at once) is already the wanted state; any other
    /// failure is logged, since it leaves an orphaned photo on disk.
    private func removeFile(atPath path: String) {
        do {
            try fileManager.removeItem(atPath: path)
        } catch CocoaError.fileNoSuchFile {
            return
        } catch {
            logger.error("Couldn't delete a recipe photo file: \(error)")
        }
    }

    /// Reset: removes the whole photo folder (the cook's photos and kept web-picture copies). A missing folder is
    /// already the wanted state; any other failure throws so the caller can report it.
    func deleteAllPhotos() throws {
        guard let documentsDirectory else { return }
        let folder = documentsDirectory.appendingPathComponent("RecipeImages", isDirectory: true)
        guard fileManager.fileExists(atPath: folder.path) else { return }
        try fileManager.removeItem(at: folder)
    }

    /// Whether `reference` is an owned on-disk file (not a URL); accepts legacy absolute and current relative formats.
    func isLocalReference(_ reference: String) -> Bool {
        guard !reference.isEmpty, !reference.hasPrefix("http") else { return false }
        guard let path = absolutePath(for: reference) else { return false }
        return fileManager.fileExists(atPath: path)
    }

    /// Resolves a stored reference (legacy absolute or new relative) to an absolute path; nil if it's a URL.
    func absolutePath(for reference: String) -> String? {
        guard !reference.isEmpty, !reference.hasPrefix("http") else { return nil }
        if reference.hasPrefix("/") { return reference }
        return documentsDirectory?.appendingPathComponent(reference).path
    }
}

extension RecipeImageStore {
    /// Reset (Privacy 4.3): Kingfisher keeps its own copies of every picture it has drawn — website pictures among
    /// them — in memory and in Caches, outside the photo folder `deleteAllPhotos` removes. Returns once the disk copies
    /// are gone; the cache is injectable for tests.
    @MainActor
    static func clearPictureCache(_ cache: ImageCache = .default) async {
        cache.clearMemoryCache()
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            cache.clearDiskCache { done.resume() }
        }
    }
}
