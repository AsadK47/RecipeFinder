import Testing
import XCTest
@testable import RecipeFinder

final class ShoppingListModelTests: XCTestCase {

    // MARK: - Default init values

    func testInit_defaultQuantity_isOne() {
        let item = ShoppingListModel(name: "Milk")
        XCTAssertEqual(item.quantity, 1)
    }

    func testInit_defaultUnit_isEmpty() {
        let item = ShoppingListModel(name: "Milk")
        XCTAssertEqual(item.unit, "")
    }

    func testInit_defaultCategory_isOther() {
        let item = ShoppingListModel(name: "Milk")
        XCTAssertEqual(item.category, "Other")
    }

    func testInit_defaultIsChecked_isFalse() {
        let item = ShoppingListModel(name: "Milk")
        XCTAssertFalse(item.isChecked)
    }

    func testInit_defaultIsCompleted_isFalse() {
        let item = ShoppingListModel(name: "Milk")
        XCTAssertFalse(item.isCompleted)
    }

    func testInit_defaultStores_isEmpty() {
        let item = ShoppingListModel(name: "Milk")
        XCTAssertTrue(item.stores.isEmpty)
    }

    // MARK: - isChecked / isCompleted sync on init

    func testInit_isCheckedTrue_setsIsCompletedTrue() {
        let item = ShoppingListModel(name: "Eggs", isChecked: true)
        XCTAssertTrue(item.isChecked)
        XCTAssertTrue(item.isCompleted)
    }

    func testInit_isCheckedFalse_keepsIsCompletedFalse() {
        let item = ShoppingListModel(name: "Eggs", isChecked: false)
        XCTAssertFalse(item.isChecked)
        XCTAssertFalse(item.isCompleted)
    }

    // MARK: - Custom init values

    func testInit_customCategory_storedCorrectly() {
        let item = ShoppingListModel(name: "Salmon", category: "Seafood")
        XCTAssertEqual(item.category, "Seafood")
    }

    func testInit_customQuantityAndUnit() {
        let item = ShoppingListModel(name: "Flour", quantity: 3, unit: "cups")
        XCTAssertEqual(item.quantity, 3)
        XCTAssertEqual(item.unit, "cups")
    }

    func testInit_customStores() {
        let item = ShoppingListModel(name: "Butter", stores: ["Whole Foods"])
        XCTAssertEqual(item.stores, ["Whole Foods"])
    }

    // MARK: - Identifiable / Hashable

    func testCopyOfItem_isEqual() {
        // Equality is now all-field (see testEquality_detectsCheckAndQuantityChanges), so compare a true copy.
        let a = ShoppingListModel(name: "Bread")
        let b = a
        XCTAssertEqual(a, b)
    }

    func testTwoItemsWithDifferentIds_areNotEqual() {
        let a = ShoppingListModel(name: "Bread")
        let b = ShoppingListModel(name: "Bread")
        XCTAssertNotEqual(a, b)
    }

    // MARK: - isRecurring

    func testInit_defaultIsRecurring_isFalse() {
        XCTAssertFalse(ShoppingListModel(name: "Eggs").isRecurring)
    }

    func testInit_isRecurringTrue_persists() {
        XCTAssertTrue(ShoppingListModel(name: "Eggs", isRecurring: true).isRecurring)
    }

    func testCodable_roundTrips_isRecurring() throws {
        let item = ShoppingListModel(name: "Eggs", isRecurring: true)
        let data = try JSONEncoder().encode(item)
        let decoded = try JSONDecoder().decode(ShoppingListModel.self, from: data)
        XCTAssertTrue(decoded.isRecurring)
    }

    func testCodable_missingIsRecurring_decodesAsFalse() throws {
        // Simulate JSON written before isRecurring was added.
        let legacy = """
        {"id":"\(UUID())","name":"Milk","quantity":1,"unit":"","isChecked":false,"isCompleted":false,"category":"Dairy","dateAdded":0}
        """
        let decoded = try JSONDecoder().decode(ShoppingListModel.self, from: Data(legacy.utf8))
        XCTAssertFalse(decoded.isRecurring)
    }
}

@Suite("ShoppingListModel equality")
struct ShoppingListModelEqualityTests {
    @Test("Equality sees check-off and quantity changes (id-only == skipped row redraws)")
    func detectsCheckAndQuantityChanges() {
        let item = ShoppingListModel(name: "Lemon")
        var checked = item
        checked.isChecked = true
        var more = item
        more.quantity = 2
        #expect(item != checked)
        #expect(item != more)
        #expect(item == item)
    }
}

@Suite("ShoppingListModel tolerant decode")
struct ShoppingListModelTolerantDecodeTests {
    private func json(_ extra: String) -> Data {
        Data("""
        {"id":"\(UUID())","name":"Milk","quantity":2,"unit":"pt","isChecked":true,"category":"Dairy","dateAdded":0\(extra)}
        """.utf8)
    }

    @Test("Malformed optional fields read as their defaults and the line still decodes")
    func malformedOptionalFieldsReadAsDefaults() throws {
        let decoded = try JSONDecoder().decode(
            ShoppingListModel.self, from: json(#","isCompleted":"no","stores":7,"isRecurring":"yes""#)
        )
        #expect(decoded.name == "Milk")
        #expect(decoded.quantity == 2)
        #expect(decoded.isCompleted == true) // falls back to isChecked
        #expect(decoded.stores.isEmpty)
        #expect(decoded.isRecurring == false)
    }

    @Test("A backup's odd amount still gives a line, a part amount rounded to a whole one", arguments: [
        ("1.5", 2), ("1e30", 999), ("-1e30", 1), (#""2""#, 2), (#""a few""#, 1), ("true", 1), ("null", 1),
    ])
    func oddAmountsStillDecode(_ amount: String, _ expected: Int) throws {
        let line = """
        {"id":"\(UUID())","name":"Milk","quantity":\(amount),"unit":"pt","isChecked":false,"category":"Dairy","dateAdded":"2026-12-22T00:00:00Z"}
        """
        #expect(try BackupCodec.makeDecoder().decode(ShoppingListModel.self, from: Data(line.utf8)).quantity == expected)
    }

    /// A default would overwrite the good Core Data row; failing keeps the damaged copy aside and the row wins.
    @Test("A list saved on the device refuses an unreadable amount")
    func savedListRefusesAnUnreadableAmount() {
        let line = """
        {"id":"\(UUID())","name":"Milk","quantity":"a few","unit":"pt","isChecked":false,"category":"Dairy","dateAdded":0}
        """
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(ShoppingListModel.self, from: Data(line.utf8)) }
    }

    @Test("Malformed stores falls back to the legacy single store")
    func malformedStoresFallsBackToLegacyStore() throws {
        let decoded = try JSONDecoder().decode(
            ShoppingListModel.self, from: json(#","stores":7,"preferredStore":"Tesco""#)
        )
        #expect(decoded.stores == ["Tesco"])
    }

    @Test("Readable stores win over the legacy store")
    func storesWinOverLegacyStore() throws {
        let decoded = try JSONDecoder().decode(
            ShoppingListModel.self, from: json(#","stores":["Lidl"],"preferredStore":"Tesco""#)
        )
        #expect(decoded.stores == ["Lidl"])
    }
}
