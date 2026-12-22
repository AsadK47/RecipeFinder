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
    /// An amount saved as a number or as text ("2"), else `fallback`, logged. Callers keep the result in range.
    func backupAmount(forKey key: Key, default fallback: Double = 1) -> Double {
        if let amount = readableAmount(forKey: key) { return amount }
        backupAmountLogger.error("⚠️ Backup amount '\(key.stringValue, privacy: .public)' missing or unreadable, using the default")
        return fallback
    }

    /// As `backupAmount(forKey:)` for an amount a line may not have: missing is nil, unreadable is 0 and logged.
    func optionalBackupAmount(forKey key: Key) -> Double? {
        if let amount = readableAmount(forKey: key) { return amount }
        guard hasValue(forKey: key) else { return nil }
        backupAmountLogger.error("⚠️ Backup amount '\(key.stringValue, privacy: .public)' unreadable, using 0")
        return 0
    }

    /// Any other field: missing is nil, unreadable is `unreadable` and logged.
    func backupValue<T: Decodable>(_ type: T.Type, forKey key: Key, unreadable: T? = nil) -> T? {
        do {
            return try decodeIfPresent(type, forKey: key)
        } catch {
            backupAmountLogger.error("⚠️ Backup field '\(key.stringValue, privacy: .public)' unreadable, using the default")
            return unreadable
        }
    }

    /// True when the key is there and isn't null, readable or not.
    func hasValue(forKey key: Key) -> Bool {
        // `try?`: a key that can't say it's null has a value.
        contains(key) && (try? decodeNil(forKey: key)) != true
    }

    func hasReadableAmount(forKey key: Key) -> Bool {
        readableAmount(forKey: key)?.isFinite == true
    }

    private func readableAmount(forKey key: Key) -> Double? {
        // `try?`: a miss here is the next form to try; callers log the unreadable case.
        if let amount = try? decode(Double.self, forKey: key) { return amount }
        if let text = try? decode(String.self, forKey: key) { return Double(text.trimmed) }
        return nil
    }
}
