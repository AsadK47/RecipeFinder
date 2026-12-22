import Testing
import XCTest
@testable import RecipeFinder

final class KitchenInventoryModelTests: XCTestCase {

    // MARK: - daysUntilExpiry

    func testDaysUntilExpiry_nilWhenNoExpiryDate() {
        let item = makeItem(expiryDate: nil)
        XCTAssertNil(item.daysUntilExpiry)
    }

    func testDaysUntilExpiry_positiveForFutureDate() {
        let item = makeItem(expiryDate: daysFromNow(5))
        XCTAssertEqual(item.daysUntilExpiry, 5)
    }

    func testDaysUntilExpiry_negativeForPastDate() {
        let item = makeItem(expiryDate: daysFromNow(-3))
        XCTAssertEqual(item.daysUntilExpiry, -3)
    }

    // MARK: - isExpired

    func testIsExpired_falseWhenNoExpiryDate() {
        XCTAssertFalse(makeItem(expiryDate: nil).isExpired)
    }

    func testIsExpired_trueForPastDate() {
        XCTAssertTrue(makeItem(expiryDate: daysFromNow(-1)).isExpired)
    }

    func testIsExpired_falseForFutureDate() {
        XCTAssertFalse(makeItem(expiryDate: daysFromNow(1)).isExpired)
    }

    // MARK: - isExpiringSoon

    func testIsExpiringSoon_falseWhenNoExpiryDate() {
        XCTAssertFalse(makeItem(expiryDate: nil).isExpiringSoon)
    }

    func testIsExpiringSoon_trueWithin3Days() {
        XCTAssertTrue(makeItem(expiryDate: daysFromNow(2)).isExpiringSoon)
    }

    func testIsExpiringSoon_trueAtExactly3Days() {
        XCTAssertTrue(makeItem(expiryDate: daysFromNow(3)).isExpiringSoon)
    }

    func testIsExpiringSoon_falseAt4Days() {
        XCTAssertFalse(makeItem(expiryDate: daysFromNow(4)).isExpiringSoon)
    }

    func testIsExpiringSoon_falseForExpiredItem() {
        XCTAssertFalse(makeItem(expiryDate: daysFromNow(-1)).isExpiringSoon)
    }

    // MARK: - expiryStatusText

    func testExpiryStatusText_noExpiryDate() {
        XCTAssertEqual(makeItem(expiryDate: nil).expiryStatusText, "No expiry date")
    }

    func testExpiryStatusText_expiredOneDayAgo() {
        XCTAssertEqual(makeItem(expiryDate: daysFromNow(-1)).expiryStatusText, "Expired 1 day ago")
    }

    func testExpiryStatusText_expiredMultipleDaysAgo() {
        XCTAssertEqual(makeItem(expiryDate: daysFromNow(-3)).expiryStatusText, "Expired 3 days ago")
    }

    func testExpiryStatusText_expiresToday() {
        XCTAssertEqual(makeItem(expiryDate: daysFromNow(0)).expiryStatusText, "Expires today")
    }

    func testExpiryStatusText_expiresTomorrow() {
        XCTAssertEqual(makeItem(expiryDate: daysFromNow(1)).expiryStatusText, "Expires tomorrow")
    }

    func testExpiryStatusText_expiresInSeveralDays() {
        XCTAssertEqual(makeItem(expiryDate: daysFromNow(5)).expiryStatusText, "Expires in 5 days")
    }

    // MARK: - needsRestock

    func testNeedsRestock_noMinimum_usesIsLowStock_true() {
        XCTAssertTrue(makeItem(isLowStock: true, minimumQuantity: nil).needsRestock)
    }

    func testNeedsRestock_noMinimum_usesIsLowStock_false() {
        XCTAssertFalse(makeItem(isLowStock: false, minimumQuantity: nil).needsRestock)
    }

    func testNeedsRestock_withMinimum_quantityAtMinimum() {
        XCTAssertTrue(makeItem(quantity: 2.0, isLowStock: false, minimumQuantity: 2.0).needsRestock)
    }

    func testNeedsRestock_withMinimum_quantityBelowMinimum() {
        XCTAssertTrue(makeItem(quantity: 1.0, isLowStock: false, minimumQuantity: 2.0).needsRestock)
    }

    func testNeedsRestock_withMinimum_quantityAboveMinimum() {
        XCTAssertFalse(makeItem(quantity: 5.0, isLowStock: false, minimumQuantity: 2.0).needsRestock)
    }

    // MARK: - Helpers

    private func makeItem(
        quantity: Double = 1.0,
        expiryDate: Date? = nil,
        isLowStock: Bool = false,
        minimumQuantity: Double? = nil
    ) -> KitchenInventoryModel {
        KitchenInventoryModel(
            name: "Test Item",
            category: .produce,
            quantity: quantity,
            unit: "kg",
            expiryDate: expiryDate,
            isLowStock: isLowStock,
            minimumQuantity: minimumQuantity
        )
    }

    private func daysFromNow(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: Date())!
    }
}

/// Amounts from a damaged backup or iCloud row: one of them must not stop a restore, or stop a backup being made.
@MainActor
@Suite struct KitchenInventoryAmountTests {
    private func json(_ quantity: String, minimum: String = "null") -> Data {
        Data("""
        {"id":"55555555-5555-4555-8555-555555555555","name":"Milk","category":"Dairy & Eggs","quantity":\(quantity),\
        "unit":"pint","storageLocation":"Refrigerator","purchaseDate":"2026-12-01T00:00:00Z","isLowStock":false,\
        "minimumQuantity":\(minimum)}
        """.utf8)
    }

    @Test("A backup's odd amount still gives a row", arguments: [
        (#""2""#, 2), (#"" 2.5 ""#, 2.5), (#""a few""#, 1), (#""inf""#, 1), (#""nan""#, 1), ("null", 1), ("[]", 1),
        ("500", 500), ("0", 0),
    ] as [(String, Double)])
    func oddBackupAmountsStillDecode(_ amount: String, _ expected: Double) throws {
        #expect(try BackupCodec.makeDecoder().decode(KitchenInventoryModel.self, from: json(amount)).quantity == expected)
    }

    @Test("A backup's odd restock level keeps the row tracked", arguments: [
        ("0.5", 0.5), (#""2""#, 2), (#""a few""#, 0), (#""inf""#, 0), ("[]", 0), ("null", nil),
    ] as [(String, Double?)])
    func oddBackupRestockLevelsStillDecode(_ amount: String, _ expected: Double?) throws {
        let row = try BackupCodec.makeDecoder().decode(KitchenInventoryModel.self, from: json("1", minimum: amount))
        #expect(row.minimumQuantity == expected)
    }

    @Test func aBackupRowWithoutAnAmountOrRestockLevelStillDecodes() throws {
        let data = Data("""
        {"id":"55555555-5555-4555-8555-555555555555","name":"Milk","category":"Dairy & Eggs","unit":"pint",\
        "storageLocation":"Refrigerator","purchaseDate":"2026-12-01T00:00:00Z","isLowStock":false}
        """.utf8)
        let row = try BackupCodec.makeDecoder().decode(KitchenInventoryModel.self, from: data)
        #expect(row.quantity == 1)
        #expect(row.minimumQuantity == nil)
    }

    /// A default would overwrite the good Core Data row; failing keeps the damaged copy aside and the row wins.
    @Test("A saved list with an unreadable amount is refused", arguments: [
        (#""2""#, "null"), ("null", "null"), ("1", #""2""#),
    ])
    func savedListsStayStrict(_ quantity: String, _ minimum: String) {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let data = json(quantity, minimum: minimum)
        #expect(throws: DecodingError.self) { try decoder.decode(KitchenInventoryModel.self, from: data) }
    }

    @Test func aNotANumberAmountReadsAsADefault() {
        let milk = KitchenInventoryModel(name: "Milk", category: .dairy, quantity: .nan, unit: "", minimumQuantity: .nan)
        #expect(milk.quantity == 1)
        #expect(milk.minimumQuantity == 0)
    }

    @Test("A damaged iCloud row can still be backed up", arguments: [Double.infinity, -.infinity])
    func aDamagedStoredRowCanBeBackedUp(_ amount: Double) throws {
        let store = CoreDataKitchenStore(persistence: PersistenceController(inMemory: true))
        var milk = KitchenInventoryModel(name: "Milk", category: .dairy, quantity: 2, unit: "pint")
        milk.quantity = amount
        milk.minimumQuantity = amount
        try store.replaceInventory(with: [milk])

        let rows = try store.fetchInventory()
        let restored = try BackupCodec.decode(BackupCodec.encode(BackupArchive(kitchenInventory: rows)))

        #expect(restored.kitchenInventory.map(\.name) == ["Milk"])
        #expect(restored.kitchenInventory.map(\.quantity) == [1])
        #expect(restored.kitchenInventory.map(\.minimumQuantity) == [0])
        #expect(!restored.kitchenInventory.contains(where: UseByDate.isDateOnly))
    }
}
