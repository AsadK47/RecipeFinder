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

/// Every other field of a use-by row from a damaged backup: the row comes back, and what can't be read never reads as
/// a date or a "No date" the cook didn't set.
@MainActor
@Suite struct KitchenInventoryFieldTests {
    private static let undated = Date(timeIntervalSinceReferenceDate: 0)
    private static let bought = Date(timeIntervalSince1970: 1_796_083_200) // 2026-12-01
    private static let useBy = Date(timeIntervalSince1970: 1_796_860_800) // 2026-12-10

    /// A good row with one field replaced by `value` (JSON), or left out when nil.
    private func json(_ field: String, _ value: String?) -> Data {
        var fields = [
            "id": #""55555555-5555-4555-8555-555555555555""#, "name": #""Milk""#, "category": #""Dairy & Eggs""#,
            "quantity": "2", "unit": #""pint""#, "storageLocation": #""Refrigerator""#,
            "purchaseDate": #""2026-12-01T00:00:00Z""#, "expiryDate": #""2026-12-10T00:00:00Z""#,
            "notes": #""Top shelf""#, "isLowStock": "false",
        ]
        fields[field] = value
        return Data("{\(fields.map { "\"\($0.key)\":\($0.value)" }.joined(separator: ","))}".utf8)
    }

    private func backupRow(_ field: String, _ value: String?) throws -> KitchenInventoryModel {
        try BackupCodec.makeDecoder().decode(KitchenInventoryModel.self, from: json(field, value))
    }

    @Test("An unreadable bought date keeps the cook's use-by on the At home item",
          arguments: [#""soon""#, "5", "[]", "null", nil] as [String?])
    func oddBoughtDate(_ value: String?) throws {
        let row = try backupRow("purchaseDate", value)
        #expect(row.expiryDate == Self.useBy)
        // Put away days before the use-by, and at 14:00 on the use-by day itself.
        for dateAdded in [Self.bought, Self.useBy.addingTimeInterval(14 * 60 * 60)] {
            let milk = KitchenItem(name: "Milk", category: "Dairy & Eggs", dateAdded: dateAdded)
            #expect(UseByDate.setRow(for: milk, in: [row]) == row)
            #expect(UseByDate.useBy(for: milk, inventory: [row])?.isEstimate == false)
        }
    }

    @Test func anUnreadableBoughtDateWithNoUseByReadsAsUnknown() throws {
        let data = Data("""
        {"id":"55555555-5555-4555-8555-555555555555","name":"Milk","purchaseDate":"soon"}
        """.utf8)
        let row = try BackupCodec.makeDecoder().decode(KitchenInventoryModel.self, from: data)
        #expect(row.purchaseDate == Self.undated)
        #expect(row.expiryDate == nil)
    }

    /// Unknown bought date too: the row then can't stand in for the cook's own "No date", which would hide the
    /// At home item's estimate.
    @Test("An unreadable use-by isn't a \"No date\"", arguments: [#""soon""#, "5", "[]"])
    func oddUseBy(_ value: String) throws {
        let row = try backupRow("expiryDate", value)
        #expect(row.expiryDate == nil)
        let milk = KitchenItem(name: "Milk", category: "Dairy & Eggs", dateAdded: Self.bought)
        #expect(UseByDate.setRow(for: milk, in: [row]) == nil)
        #expect(UseByDate.useBy(for: milk, inventory: [row])?.isEstimate == true)
    }

    @Test("A \"No date\" the cook set stays one", arguments: ["null", nil] as [String?])
    func noDateStays(_ value: String?) throws {
        let row = try backupRow("expiryDate", value)
        #expect(row.expiryDate == nil)
        #expect(row.purchaseDate == Self.bought)
    }

    /// Never true: At home would say "Low stock", and the row would outlive a new date the cook sets.
    @Test("An unreadable low-stock mark reads as none", arguments: [
        (#""yes""#, false), ("[]", false), ("true", true), ("false", false), ("null", false), (nil, false),
    ] as [(String?, Bool)])
    func oddLowStock(_ value: String?, _ expected: Bool) throws {
        #expect(try backupRow("isLowStock", value).isLowStock == expected)
    }

    @Test("The other fields read as an iCloud row's do", arguments: ["5", "[]", "null", nil] as [String?])
    func oddTextFields(_ value: String?) throws {
        #expect(try backupRow("category", value).category == .other)
        #expect(try backupRow("storageLocation", value).storageLocation == .pantry)
        #expect(try backupRow("unit", value).unit.isEmpty)
        #expect(try backupRow("notes", value).notes == nil)
        #expect(try backupRow("notes", value).name == "Milk")
    }

    @Test func aGoodRowIsUnchanged() throws {
        let row = try backupRow("quantity", "2")
        let expected = KitchenInventoryModel(
            id: try #require(UUID(uuidString: "55555555-5555-4555-8555-555555555555")), name: "Milk", category: .dairy, quantity: 2, unit: "pint", storageLocation: .fridge,
            purchaseDate: Self.bought, expiryDate: Self.useBy, notes: "Top shelf"
        )
        #expect(row == expected)
    }

    /// A row restored around a damaged field takes a new date like any other: one row, the new date.
    @Test("A restored row still takes a new date", arguments: ["purchaseDate", "expiryDate", "isLowStock", "notes"])
    func aRestoredRowTakesANewDate(_ field: String) throws {
        let row = try backupRow(field, "[]")
        var plain = row
        plain.notes = nil // A note keeps a row on purpose.
        let milk = KitchenItem(name: "Milk", category: "Dairy & Eggs", dateAdded: Self.bought)
        let result = UseByDate.setting(Self.useBy.addingTimeInterval(-86_400), for: milk, in: [plain], now: Self.bought)
        #expect(result.inventory == [result.row])
        #expect(result.replaced == [plain])
    }

    @Test("A saved list with an unreadable field is refused", arguments: [
        "purchaseDate", "expiryDate", "isLowStock", "category", "storageLocation", "unit", "notes",
    ])
    func savedListsStayStrict(_ field: String) {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        #expect(throws: DecodingError.self) {
            try decoder.decode(KitchenInventoryModel.self, from: json(field, "[]"))
        }
    }
}
