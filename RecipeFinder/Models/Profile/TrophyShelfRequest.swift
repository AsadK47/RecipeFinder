import Foundation

/// Asks You to show the trophy shelf (Badges), opening one badge's card when `badgeID` is set.
struct TrophyShelfRequest: Equatable {
    let badgeID: String?
}
