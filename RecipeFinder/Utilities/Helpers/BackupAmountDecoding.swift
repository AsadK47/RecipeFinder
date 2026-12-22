import Foundation

private let backupAmountLogger = AppLogger.logger(category: "BackupAmount")

extension CodingUserInfoKey {
    /// Set by `BackupCodec.makeDecoder()`.
    static let readingBackup = CodingUserInfoKey(rawValue: "readingBackup")
}

extension Decoder {
    /// True for a backup file, where one odd amount must not cost the cook the rest. A list saved on the device stays
    /// strict: failing keeps its damaged copy aside and the good stored row, where a default would overwrite that row.
    var isReadingBackup: Bool {
        guard let key = CodingUserInfoKey.readingBackup else { return false }
        return userInfo[key] as? Bool == true
    }
}

extension KeyedDecodingContainer {
    /// An amount saved as a number or as text ("2"), else 1, logged. Callers keep the result in range.
    func backupAmount(forKey key: Key) -> Double {
        // `try?`: a miss here is the next form to try; the unreadable case is logged below.
        if let amount = try? decode(Double.self, forKey: key) { return amount }
        if let text = try? decode(String.self, forKey: key), let amount = Double(text.trimmed) { return amount }
        backupAmountLogger.error("⚠️ Backup amount '\(key.stringValue, privacy: .public)' missing or unreadable, using 1")
        return 1
    }
}
