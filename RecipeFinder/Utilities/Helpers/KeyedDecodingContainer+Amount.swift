import Foundation

private let amountDecodingLogger = AppLogger.logger(category: "AmountDecoding")

extension KeyedDecodingContainer {
    /// An amount saved as a number or as text ("2"). Nil when it's missing or unreadable, so one damaged line reads
    /// as its default instead of failing the whole backup or saved list. Callers keep the result in range.
    func amountIfReadable(forKey key: Key) -> Double? {
        // `try?`: a miss here is the next form to try; the unreadable case is logged below.
        if let amount = try? decode(Double.self, forKey: key) { return amount }
        if let text = try? decode(String.self, forKey: key), let amount = Double(text.trimmed) { return amount }
        if contains(key) {
            amountDecodingLogger.error("⚠️ Amount '\(key.stringValue, privacy: .public)' unreadable, using its default")
        }
        return nil
    }
}
