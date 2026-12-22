import Foundation

/// Two devices planning the same night make two rows for one slot: which every device keeps, and what it takes from
/// the others (`MirroredSnapshot.SyncRules.SameThing`).
extension MealPlanModel {
    /// Same-slot twins: a dish the cook picked beats a weekly copy made automatically, a cooked one beats an uncooked
    /// one, then the most recently planned wins; the id breaks ties. Identical on every device, as `SameThing.rank`
    /// requires: lowest rank is kept.
    var twinRank: String {
        let newestFirst = Int64(1e13) - Int64(createdDate.timeIntervalSince1970 * 1000)
        return (isRecurring ? "1" : "0") + (isCompleted ? "0" : "1")
            + String(format: "%014lld-", max(newestFirst, 0)) + id.uuidString
    }

    /// The kept twin stays cooked, weekly or reminded if either was, so a merge never hides a cooked night or drops
    /// a reminder (earliest reminder time, so the order rows arrive in doesn't matter).
    func foldingIn(_ others: [MealPlanModel]) -> MealPlanModel {
        var merged = self
        merged.isCompleted = ([self] + others).contains(where: \.isCompleted)
        merged.isRecurring = ([self] + others).contains(where: \.isRecurring)
        merged.reminderTime = reminderTime ?? others.compactMap(\.reminderTime).min()
        return merged
    }
}
