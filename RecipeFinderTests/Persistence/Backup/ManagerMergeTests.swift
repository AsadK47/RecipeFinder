import Testing
import Foundation
import UserNotifications
@testable import RecipeFinder

/// Each store manager's `merge(_:)` restore seam must be non-destructive, dedupe by identity, and persist across a fresh manager.
/// Critically it must NOT re-stamp `createdDate` (root cause of the old "corrupted on restore" export — see data-durability notes).
@MainActor
@Suite struct ManagerMergeTests {

    // MARK: - ShoppingListManager

    @Test func shopping_mergeIsNonDestructiveAndPersists() throws {
        let storage = try TestFixtures.storage()
        let shoppingListStore = InMemoryShoppingListStore()
        let sut = ShoppingListManager(storage: storage, shoppingListStore: shoppingListStore)
        sut.addItem(name: "Milk")

        sut.merge([ShoppingListModel(name: "Backup Bread")])

        #expect(sut.items.contains { $0.name == "Milk" })
        #expect(sut.items.contains { $0.name == "Backup Bread" })

        let reloaded = ShoppingListManager(storage: storage, shoppingListStore: shoppingListStore)
        #expect(reloaded.items.count == 2)
    }

    @Test func shopping_mergeDedupesById() throws {
        let sut = ShoppingListManager(storage: try TestFixtures.storage(), shoppingListStore: InMemoryShoppingListStore())
        let id = UUID()
        sut.merge([ShoppingListModel(id: id, name: "Eggs")])
        sut.merge([ShoppingListModel(id: id, name: "Eggs-dupe")])
        #expect(sut.items.filter { $0.id == id }.count == 1)
    }

    // MARK: - KitchenInventoryManager (two stores)

    @Test func kitchen_mergeUnionsBothStoresAndPersists() throws {
        let storage = try TestFixtures.storage()
        let kitchenStore = InMemoryKitchenStore()
        let sut = TestManagers.kitchen(storage: storage, kitchenStore: kitchenStore)
        sut.addItem(name: "Flour")
        sut.addInventoryItem(KitchenInventoryModel(name: "Rice", category: .grains, quantity: 1, unit: "kg"))

        sut.merge(
            items: [KitchenItem(name: "Sugar", category: "Baking")],
            inventory: [KitchenInventoryModel(name: "Beans", category: .grains, quantity: 2, unit: "cans")]
        )

        #expect(sut.items.contains { $0.name == "Flour" })
        #expect(sut.items.contains { $0.name == "Sugar" })
        #expect(sut.inventoryItems.contains { $0.name == "Rice" })
        #expect(sut.inventoryItems.contains { $0.name == "Beans" })

        let reloaded = TestManagers.kitchen(storage: storage, kitchenStore: kitchenStore)
        #expect(reloaded.items.count == 2)
        #expect(reloaded.inventoryItems.count == 2)
    }

    @Test func kitchen_mergeDedupesById() throws {
        let sut = TestManagers.kitchen(storage: try TestFixtures.storage())
        let itemID = UUID()
        let invID = UUID()
        let item = KitchenItem(id: itemID, name: "Salt", category: "Baking")
        let inv = KitchenInventoryModel(id: invID, name: "Oats", category: .grains, quantity: 1, unit: "kg")
        sut.merge(items: [item], inventory: [inv])
        sut.merge(items: [item], inventory: [inv])
        #expect(sut.items.filter { $0.id == itemID }.count == 1)
        #expect(sut.inventoryItems.filter { $0.id == invID }.count == 1)
    }

    /// From 3 days on, 18:00 the evening before is always ahead, so the row is due a reminder.
    private static func row(_ name: String, id: UUID = UUID(), useByInDays days: Int?) -> KitchenInventoryModel {
        KitchenInventoryModel(id: id, name: name, category: .dairy, quantity: 1, unit: "",
                              expiryDate: days.map { Date(timeIntervalSinceNow: Double($0) * 86_400) })
    }

    private static func reminderIDs(_ rows: KitchenInventoryModel...) -> Set<String> {
        Set(rows.map { NotificationManager.expiryIdentifier(for: $0.id) })
    }

    @Test func kitchen_mergeSchedulesTheUseByReminders_askingOnce() throws {
        let center = FakeNotificationCenter()
        let sut = TestManagers.kitchen(storage: try TestFixtures.storage(), center: center)
        let milk = Self.row("Milk", useByInDays: 3)
        let cream = Self.row("Cream", useByInDays: 5)

        sut.merge(items: [], inventory: [
            milk, Self.row("Rice", useByInDays: nil), Self.row("Ham", useByInDays: -2), cream,
        ])

        #expect(center.added.count == 2)
        #expect(Set(center.added.map { $0.identifier }) == Self.reminderIDs(milk, cream))
        #expect(center.asks == 1)
    }

    /// The row on this device is kept, so its own date sets the reminder, not the backup's.
    @Test func kitchen_mergeRemindsForTheDateOnThisDevice() throws {
        let center = FakeNotificationCenter()
        let kept = Self.row("Milk", useByInDays: 9)
        let cleared = Self.row("Cream", useByInDays: nil)
        let other = Self.row("Eggs", useByInDays: 4)
        let sut = TestManagers.kitchen(
            storage: try TestFixtures.storage(),
            kitchenStore: InMemoryKitchenStore([], inventory: [kept, cleared, other]), center: center
        )

        sut.merge(items: [], inventory: [
            Self.row("Milk", id: kept.id, useByInDays: 3), Self.row("Cream", id: cleared.id, useByInDays: 3),
        ])

        #expect(Set(center.added.map { $0.identifier }) == Self.reminderIDs(kept))
        let trigger = center.added.first?.trigger as? UNCalendarNotificationTrigger
        let evening = try #require(NotificationManager.expiryReminderDate(for: kept.expiryDate, now: Date.now))
        #expect(trigger?.nextTriggerDate() == evening)
    }

    /// The old row comes back beside the one that replaced it (a new id), but its date is no longer the cook's.
    @Test(arguments: [9, nil])
    func kitchen_mergeLeavesAReplacedDateSilent(newDate days: Int?) throws {
        let center = FakeNotificationCenter()
        let sut = TestManagers.kitchen(storage: try TestFixtures.storage(), center: center)
        sut.addItem(name: "Milk")
        let milk = try #require(sut.items.first)
        sut.setUseBy(Date(timeIntervalSinceNow: 4 * 86_400), for: milk)
        let backup = sut.inventoryItems
        sut.setUseBy(days.map { Date(timeIntervalSinceNow: Double($0) * 86_400) }, for: milk)
        let before = center.added.count

        sut.merge(items: [milk], inventory: backup)

        #expect(sut.inventoryItems.count == 2)
        #expect(center.added.count == before)
    }

    @Test func kitchen_mergeLeavesAnEarlierPurchasesDateSilent() throws {
        let center = FakeNotificationCenter()
        let sut = TestManagers.kitchen(storage: try TestFixtures.storage(), center: center)
        sut.addItem(name: "Milk")
        let old = KitchenInventoryModel(name: "Milk", category: .dairy, quantity: 1, unit: "",
                                        purchaseDate: Date(timeIntervalSinceNow: -86_400),
                                        expiryDate: Date(timeIntervalSinceNow: 4 * 86_400))

        sut.merge(items: [], inventory: [old])

        #expect(center.added.isEmpty)
    }

    /// An empty phone: the At home item and its date come back together, so the date rings.
    @Test func kitchen_mergeOfAnItemWithItsDateReminds() throws {
        let source = TestManagers.kitchen(storage: try TestFixtures.storage())
        source.addItem(name: "Milk")
        source.setUseBy(Date(timeIntervalSinceNow: 4 * 86_400), for: try #require(source.items.first))
        let center = FakeNotificationCenter()
        let sut = TestManagers.kitchen(storage: try TestFixtures.storage(), center: center)

        sut.merge(items: source.items, inventory: source.inventoryItems)

        #expect(center.added.map { $0.identifier } == source.inventoryItems.map { NotificationManager.expiryIdentifier(for: $0.id) })
    }

    /// The tracked row (a restock level) stays beside the date the cook set after it, and both ring after a restore.
    @Test func kitchen_mergeRemindsForTheCooksDateBesideATrackedRow() throws {
        let source = TestManagers.kitchen(storage: try TestFixtures.storage())
        source.addItem(name: "Milk")
        var tracked = Self.row("Milk", useByInDays: 3)
        tracked.minimumQuantity = 0
        source.merge(items: [], inventory: [tracked])
        source.setUseBy(Date(timeIntervalSinceNow: 6 * 86_400), for: try #require(source.items.first))
        let cooks = try #require(source.inventoryItems.last)
        let center = FakeNotificationCenter()
        let sut = TestManagers.kitchen(storage: try TestFixtures.storage(), center: center)

        sut.merge(items: source.items, inventory: source.inventoryItems)

        #expect(Set(center.added.map { $0.identifier }) == Self.reminderIDs(tracked, cooks))
    }

    @Test func kitchen_mergeWithNothingDueAsksForNoPermission() throws {
        let center = FakeNotificationCenter()
        let sut = TestManagers.kitchen(storage: try TestFixtures.storage(), center: center)

        sut.merge(items: [KitchenItem(name: "Flour", category: "Baking")], inventory: [Self.row("Rice", useByInDays: nil)])

        #expect(center.added.isEmpty)
        #expect(center.asks == 0)
    }

    // MARK: - MealPlanningManager

    @Test func mealPlans_mergeIsNonDestructiveAndPersists() throws {
        let storage = try TestFixtures.storage()
        let mealPlanStore = InMemoryMealPlanStore()
        let sut = TestManagers.mealPlanning(storage: storage, mealPlanStore: mealPlanStore)
        let existing = MealPlanModel(recipeId: UUID(), recipeName: "Existing", date: Date(), mealTime: .breakfast)
        sut.addMealPlan(existing)

        let incoming = MealPlanModel(recipeId: UUID(), recipeName: "Imported", date: Date(), mealTime: .dinner)
        sut.merge([incoming])

        #expect(sut.mealPlans.contains { $0.recipeName == "Existing" })
        #expect(sut.mealPlans.contains { $0.recipeName == "Imported" })

        let reloaded = TestManagers.mealPlanning(storage: storage, mealPlanStore: mealPlanStore)
        #expect(reloaded.mealPlans.count == 2)
    }

    @Test func mealPlans_mergePreservesIncomingDate() throws {
        let sut = TestManagers.mealPlanning(storage: try TestFixtures.storage(), mealPlanStore: InMemoryMealPlanStore())
        let created = Date(timeIntervalSince1970: 5_000)
        let plan = MealPlanModel(recipeId: UUID(), recipeName: "Backup", date: Date(), mealTime: .lunch, createdDate: created)

        sut.merge([plan])

        #expect(sut.mealPlans.first { $0.recipeName == "Backup" }?.createdDate == created)
    }

    // MARK: - BadgeManager

    @Test func badges_mergeUnionsAndExistingWins() throws {
        let storage = try TestFixtures.storage()
        let sut = BadgeManager(storage: storage, badgeStore: InMemoryEarnedBadgeStore())
        let mine = Date(timeIntervalSince1970: 1_000)
        sut.merge(["first": Badge(id: "first", title: "First", description: "", icon: "", color: "green", dateEarned: mine, isUnlocked: true, howToEarn: "")])

        sut.merge([
            "first": Badge(id: "first", title: "First", description: "", icon: "", color: "green", dateEarned: Date(timeIntervalSince1970: 9_999), isUnlocked: true, howToEarn: ""),
            "second": Badge(id: "second", title: "Second", description: "", icon: "", color: "blue", dateEarned: Date(), isUnlocked: true, howToEarn: "")
        ])

        #expect(Set(sut.unlockedBadges.keys) == ["first", "second"])
        #expect(sut.unlockedBadges["first"]?.dateEarned == mine)

        let reloaded = BadgeManager(storage: storage, badgeStore: InMemoryEarnedBadgeStore())
        #expect(Set(reloaded.unlockedBadges.keys) == ["first", "second"])
    }

    // MARK: - CollectionManager

    @Test func collections_mergeIsNonDestructiveAndPersists() throws {
        let storage = try TestFixtures.storage()
        let store = InMemoryCollectionStore()
        let sut = CollectionManager(storage: storage, collectionStore: store)
        sut.createCollection(name: "Local")

        sut.merge([RecipeCollection(name: "Backup Collection")])

        #expect(sut.collections.contains { $0.name == "Local" })
        #expect(sut.collections.contains { $0.name == "Backup Collection" })

        let reloaded = CollectionManager(storage: storage, collectionStore: store)
        #expect(reloaded.collections.count == 2)
    }

    @Test func collections_mergeDedupesById() throws {
        let sut = CollectionManager(storage: try TestFixtures.storage(), collectionStore: InMemoryCollectionStore())
        let existing = RecipeCollection(name: "Pasta Night")
        sut.merge([existing])
        sut.merge([existing])
        #expect(sut.collections.filter { $0.id == existing.id }.count == 1)
    }

    @Test func collections_mergePreservesRecipeMembership() throws {
        let storage = try TestFixtures.storage()
        let store = InMemoryCollectionStore()
        let sut = CollectionManager(storage: storage, collectionStore: store)
        let recipeID = UUID()
        let collection = RecipeCollection(name: "Soups", recipeIDs: [recipeID])
        sut.merge([collection])

        let reloaded = CollectionManager(storage: storage, collectionStore: store)
        #expect(reloaded.collections.first?.contains(recipeID) == true)
    }

    @Test func collections_purgeRemovesRecipeFromAllCollections() throws {
        let sut = CollectionManager(storage: try TestFixtures.storage(), collectionStore: InMemoryCollectionStore())
        sut.createCollection(name: "A")
        sut.createCollection(name: "B")
        let id = UUID()
        sut.add(recipeID: id, to: sut.collections[0])
        sut.add(recipeID: id, to: sut.collections[1])

        sut.purge(recipeID: id)

        #expect(!sut.collections[0].contains(id))
        #expect(!sut.collections[1].contains(id))
    }
}
