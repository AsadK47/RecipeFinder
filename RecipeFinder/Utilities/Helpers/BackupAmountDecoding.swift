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
        if let amount = readableAmount(forKey: key) { return amount }
        backupAmountLogger.error("⚠️ Backup amount '\(key.stringValue, privacy: .public)' missing or unreadable, using 1")
        return 1
    }

    /// As `backupAmount(forKey:)` for an amount a line may not have: missing is nil, unreadable is nil and logged.
    func optionalBackupAmount(forKey key: Key) -> Double? {
        if let amount = readableAmount(forKey: key) { return amount }
        // `try?`: only tells "missing" from "unreadable" for the log.
        if contains(key), (try? decodeNil(forKey: key)) != true {
            backupAmountLogger.error("⚠️ Backup amount '\(key.stringValue, privacy: .public)' unreadable, leaving it off")
        }
        return nil
    }

    private func readableAmount(forKey key: Key) -> Double? {
        // `try?`: a miss here is the next form to try; callers log the unreadable case.
        if let amount = try? decode(Double.self, forKey: key) { return amount }
        if let text = try? decode(String.self, forKey: key) { return Double(text.trimmed) }
        return nil
    }
}
