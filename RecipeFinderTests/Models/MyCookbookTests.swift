import Foundation
import Testing
import UIKit
@testable import RecipeFinder

/// My Cookbook builds itself from cook history: which dishes get a page, in what order, with which picture and line.
@Suite("MyCookbook")
struct MyCookbookTests {

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London") ?? .gmt
        return calendar
    }()

    private static func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 19) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
    }

    private func recipe(
        _ name: String,
        cookCount: Int = 0,
        lastCookedAt: Date? = nil,
        rating: Int = 0,
        imageName: String? = nil,
        photoNames: [String] = []
    ) -> RecipeModel {
        TestFixtures.recipe(
            name: name, difficulty: "Easy", prepTime: "10 min", cookingTime: "20 min", instructions: ["Cook"],
            imageName: imageName, cookCount: cookCount, lastCookedAt: lastCookedAt, rating: rating,
            photoNames: photoNames
        )
    }

    // MARK: - Pages

    @Test("a library with nothing cooked has no pages")
    func nothingCookedNoPages() {
        let pages = MyCookbook.pages(from: [recipe("Dal"), recipe("Soup")])
        #expect(pages.isEmpty)
    }

    @Test("only cooked dishes get a page")
    func onlyCookedDishes() {
        let pages = MyCookbook.pages(from: [
            recipe("Dal", cookCount: 2, lastCookedAt: Self.date(2026, 11, 10)),
            recipe("Soup"),
        ])
        #expect(pages.map(\.name) == ["Dal"])
    }

    @Test("a dish with a cook date but no count still gets a page (older data)")
    func cookDateWithoutCount() {
        let pages = MyCookbook.pages(from: [recipe("Dal", lastCookedAt: Self.date(2026, 11, 10))])
        #expect(pages.map(\.name) == ["Dal"])
        #expect(pages.first?.timesCooked == 1)
    }

    @Test("the most recently cooked dish is the first page")
    func newestFirst() {
        let pages = MyCookbook.pages(from: [
            recipe("Old", cookCount: 1, lastCookedAt: Self.date(2026, 10, 1)),
            recipe("New", cookCount: 1, lastCookedAt: Self.date(2026, 11, 14)),
            recipe("Middle", cookCount: 3, lastCookedAt: Self.date(2026, 11, 2)),
        ])
        #expect(pages.map(\.name) == ["New", "Middle", "Old"])
    }

    @Test("dishes without a cook date come after dated ones, A to Z")
    func undatedLast() {
        let pages = MyCookbook.pages(from: [
            recipe("Zest", cookCount: 1),
            recipe("Apple", cookCount: 2),
            recipe("Dated", cookCount: 1, lastCookedAt: Self.date(2026, 1, 1)),
        ])
        #expect(pages.map(\.name) == ["Dated", "Apple", "Zest"])
    }

    @Test("dishes cooked at the same moment are in A to Z order")
    func sameDateByName() {
        let when = Self.date(2026, 11, 10)
        let pages = MyCookbook.pages(from: [
            recipe("Soup", cookCount: 1, lastCookedAt: when),
            recipe("Bread", cookCount: 1, lastCookedAt: when),
        ])
        #expect(pages.map(\.name) == ["Bread", "Soup"])
    }

    @Test("a page keeps the dish's rating and cook count and points at the recipe")
    func pageCarriesDish() throws {
        let dal = recipe("Dal", cookCount: 4, lastCookedAt: Self.date(2026, 11, 10), rating: 5)
        let page = try #require(MyCookbook.pages(from: [dal]).first)
        #expect(page.id == dal.id)
        #expect(page.timesCooked == 4)
        #expect(page.rating == 5)
    }

    // MARK: - Picture: the cook's own photo first

    @Test("the cook's latest photo is the page picture, even when the recipe has a web picture")
    func ownPhotoWins() throws {
        let dal = recipe("Dal", cookCount: 1, lastCookedAt: Self.date(2026, 11, 10),
                         imageName: "https://example.com/dal.jpg", photoNames: ["first.jpg", "latest.jpg"])
        #expect(try #require(MyCookbook.pages(from: [dal]).first).imageName == "latest.jpg")
    }

    @Test("without a photo of their own the page shows the recipe picture")
    func recipePictureOtherwise() throws {
        let dal = recipe("Dal", cookCount: 1, lastCookedAt: Self.date(2026, 11, 10),
                         imageName: "https://example.com/dal.jpg")
        #expect(try #require(MyCookbook.pages(from: [dal]).first).imageName == "https://example.com/dal.jpg")
    }

    // MARK: - Lines

    @Test("a page line says how often and when", arguments: [
        (1, MyCookbookTests.date(2026, 11, 15, hour: 8), "Made once · today"),
        (2, MyCookbookTests.date(2026, 11, 14), "Made 2 times · yesterday"),
        (3, MyCookbookTests.date(2026, 11, 2), "Made 3 times · 2 Nov"),
        (1, MyCookbookTests.date(2025, 12, 25), "Made once · 25 Dec 2025"),
    ])
    func pageLine(times: Int, cooked: Date, expected: String) throws {
        let page = try #require(MyCookbook.pages(
            from: [recipe("Dal", cookCount: times, lastCookedAt: cooked)],
            now: Self.date(2026, 11, 15, hour: 20), calendar: Self.calendar
        ).first)
        #expect(page.line == expected)
    }

    @Test("a page with no cook date says only how often")
    func pageLineWithoutDate() throws {
        let page = try #require(MyCookbook.pages(from: [recipe("Dal", cookCount: 2)], now: Self.date(2026, 11, 15),
                                                 calendar: Self.calendar).first)
        #expect(page.line == "Made 2 times")
    }

    // MARK: - Cards (Profile's photo row)

    @Test("a card says when and the stars, in British dates", arguments: [
        (MyCookbookTests.date(2026, 11, 15, hour: 8), 4, "Today · ★★★★"),
        (MyCookbookTests.date(2026, 11, 14), 0, "Yesterday"),
        (MyCookbookTests.date(2026, 11, 2), 5, "2 Nov · ★★★★★"),
        (MyCookbookTests.date(2025, 12, 25), 3, "25 Dec 2025 · ★★★"),
    ])
    func cardLine(cooked: Date, rating: Int, expected: String) throws {
        let page = try #require(MyCookbook.pages(
            from: [recipe("Dal", cookCount: 2, lastCookedAt: cooked, rating: rating)],
            now: Self.date(2026, 11, 15, hour: 20), calendar: Self.calendar
        ).first)
        #expect(page.cardLine == expected)
    }

    @Test("a card with no cook date says how often, then the stars")
    func cardLineWithoutDate() throws {
        let page = try #require(MyCookbook.pages(from: [recipe("Dal", cookCount: 2, rating: 9)],
                                                 now: Self.date(2026, 11, 15), calendar: Self.calendar).first)
        #expect(page.cardLine == "Made 2 times · ★★★★★")
    }

    // MARK: - Share a page

    @Test("a shared page's stars read as filled and empty stars", arguments: [
        (1, "★☆☆☆☆"), (4, "★★★★☆"), (5, "★★★★★"), (9, "★★★★★")
    ])
    func shareStars(rating: Int, expected: String) {
        #expect(MyCookbook.starText(rating: rating) == expected)
    }

    @Test("an unrated page shares without stars", arguments: [0, -1])
    func shareNoStars(rating: Int) {
        #expect(MyCookbook.starText(rating: rating) == nil)
    }

    @Test("the share caption names the dish and when it was made")
    func shareCaption() {
        let now = Self.date(2026, 11, 16)
        let pages = MyCookbook.pages(
            from: [recipe("Chicken Curry", cookCount: 3, lastCookedAt: Self.date(2026, 11, 2))],
            now: now, calendar: Self.calendar
        )
        #expect(pages.count == 1)
        #expect(pages.first.map { MyCookbook.shareCaption(for: $0, now: now, calendar: Self.calendar) }
                == "Chicken Curry · Made 3 times · 2 Nov — from my cookbook in RecipeFinder")
    }

    @Test("a shared page gives the date, never today or yesterday, since the picture is seen later", arguments: [
        (16, "Made once · 16 Nov"), (15, "Made once · 15 Nov")
    ])
    func shareLineIsAbsolute(day: Int, expected: String) {
        let now = Self.date(2026, 11, 16, hour: 21)
        let pages = MyCookbook.pages(from: [recipe("Dal", cookCount: 1, lastCookedAt: Self.date(2026, 11, day))],
                                     now: now, calendar: Self.calendar)
        #expect(pages.first?.line != expected)   // the page itself still says today / yesterday
        #expect(pages.first.map { MyCookbook.shareLine(for: $0, now: now, calendar: Self.calendar) }
                == expected)
    }

    @Test("a shared page from an earlier year keeps its year")
    func shareLineOtherYear() {
        let now = Self.date(2026, 11, 16)
        let pages = MyCookbook.pages(from: [recipe("Dal", cookCount: 2, lastCookedAt: Self.date(2025, 12, 30))],
                                     now: now, calendar: Self.calendar)
        #expect(pages.first.map { MyCookbook.shareLine(for: $0, now: now, calendar: Self.calendar) }
                == "Made 2 times · 30 Dec 2025")
    }
}

/// The shared picture itself: drawn at full size, opaque, with the dish photo when there is one.
@Suite("Cookbook share card")
@MainActor
struct CookbookShareCardTests {

    private let page = CookbookPage(
        id: UUID(), name: "Chicken Curry", imageName: nil, category: "Main", cuisine: "Indian",
        lastCookedAt: Date(timeIntervalSince1970: 1_700_000_000), timesCooked: 3, rating: 4, line: "Made 3 times · today",
        cardLine: "Today · ★★★★"
    )

    private static func solid(_ color: UIColor, size: CGSize) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            color.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }

    /// Alpha and colour of one pixel (x, y from the top-left) of the rendered card, read back through a bitmap context.
    private static func pixel(_ image: UIImage, x: Int, y: Int)
        -> (alpha: UInt8, red: UInt8, green: UInt8, blue: UInt8)? {
        guard let cgImage = image.cgImage else { return nil }
        var bytes = [UInt8](repeating: 0, count: 4)
        let drawn: Bool = bytes.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8,
                                          bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(cgImage, in: CGRect(x: -x, y: -(cgImage.height - 1 - y), width: cgImage.width,
                                              height: cgImage.height))
            return true
        }
        return drawn ? (bytes[3], bytes[0], bytes[1], bytes[2]) : nil
    }

    /// Renders the card, retrying up to 3 times when a stalled simulator hands back a bitmap with nothing drawn (corner
    /// alpha 0, CI runs 45101329693 and 45135500689; the app then returns nil → "Try again"). The app draws once; the retry
    /// lives here so a CI stall isn't a red test, while a card that never draws still fails the caller's checks.
    private func drawnCard(picture: UIImage?) async throws -> UIImage {
        var last: UIImage?
        for attempt in 1...3 {
            if attempt > 1 { try await Task.sleep(for: .milliseconds(200)) }
            last = CookbookShareCard.render(page: page, picture: picture)
            if let last, Self.pixel(last, x: 2, y: 2)?.alpha == 255 { return last }
        }
        return try #require(last)
    }

    @Test("a bitmap with nothing drawn in its corner never reaches the share sheet")
    func undrawnBitmapIsNotACard() {
        #expect(CookbookShareCard.drawnOrNil(Self.solid(.clear, size: CGSize(width: 64, height: 64))) == nil)
        #expect(CookbookShareCard.drawnOrNil(nil) == nil)
    }

    @Test("a renderer that hands back a blank bitmap makes render return nil, so the sheet offers Try again")
    func blankRenderIsNil() {
        let blank = Self.solid(.clear, size: CGSize(width: 64, height: 64))
        #expect(CookbookShareCard.render(page: page, picture: nil, draw: { _ in blank }) == nil)
    }

    @Test("a bitmap with a solid corner is passed through as the card")
    func solidBitmapIsACard() {
        let image = Self.solid(.black, size: CGSize(width: 64, height: 64))
        #expect(CookbookShareCard.drawnOrNil(image) === image)
    }

    @Test("the card renders 1080 × 1350 pixels, a 4:5 portrait that fits feeds and messages")
    func cardPixelSize() async throws {
        let card = try await drawnCard(picture: nil)
        let cgImage = try #require(card.cgImage)
        #expect(cgImage.width == 1080)
        #expect(cgImage.height == 1350)
    }

    @Test("a card without a photo is still fully opaque, not see-through placeholder tints")
    func placeholderCardIsOpaque() async throws {
        let card = try await drawnCard(picture: nil)
        let corner = try #require(Self.pixel(card, x: 2, y: 2))
        #expect(corner.alpha == 255)
        // The placeholder art's tint, not a blank card on its black background.
        #expect(Int(corner.red) + Int(corner.green) + Int(corner.blue) > 30)
    }

    @Test("the card shows the dish photo, filling the top of the card")
    func cardShowsPhoto() async throws {
        let photo = Self.solid(.red, size: CGSize(width: 400, height: 300))
        let card = try await drawnCard(picture: photo)
        let top = try #require(Self.pixel(card, x: 540, y: 20))
        #expect(top.red > 200)
        #expect(top.alpha == 255)
    }

    @Test("the card's photo is loaded from a file on the phone")
    func pictureLoadsFromFile() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("dish.jpg")
        let jpeg = try #require(Self.solid(.green, size: CGSize(width: 64, height: 48))
            .jpegData(compressionQuality: 0.9))
        try jpeg.write(to: file)
        let picture = await CookbookShareCard.picture(for: file.path)
        #expect(picture != nil)
    }

    @Test("no picture name means the placeholder art")
    func noPictureName() async {
        #expect(await CookbookShareCard.picture(for: nil) == nil)
        #expect(await CookbookShareCard.picture(for: "") == nil)
    }
}


/// Profile's dates read British on every device (owner 2026-12-10): "23 Nov", the year only when it isn't this year.
@Suite("BritishDate")
struct BritishDateTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London") ?? .gmt
        return calendar
    }()

    private static func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 19) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
    }

    private static let now = date(2026, 11, 23, hour: 20)

    @Test("day first, short month, no year this year", arguments: [
        (BritishDateTests.date(2026, 11, 23, hour: 8), "23 Nov"),
        (BritishDateTests.date(2026, 11, 2), "2 Nov"),
        (BritishDateTests.date(2025, 12, 30), "30 Dec 2025"),
    ])
    func day(date: Date, expected: String) {
        #expect(BritishDate.day(date, now: Self.now, calendar: Self.calendar) == expected)
    }

    @Test("relative: today and yesterday by name, other days as dates", arguments: [
        (BritishDateTests.date(2026, 11, 23, hour: 8), "today"),
        (BritishDateTests.date(2026, 11, 22), "yesterday"),
        (BritishDateTests.date(2026, 11, 21), "21 Nov"),
    ])
    func relative(date: Date, expected: String) {
        #expect(BritishDate.day(date, now: Self.now, calendar: Self.calendar, relative: true) == expected)
    }

    @Test("British wording whatever the device language")
    func locale() {
        #expect(BritishDate.locale.identifier == "en_GB")
    }

    @Test("a Buddhist-calendar device still sees Gregorian years")
    func gregorianYears() {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = Self.calendar.timeZone
        #expect(BritishDate.day(Self.date(2025, 12, 30), now: Self.now, calendar: buddhist) == "30 Dec 2025")
        #expect(BritishDate.day(Self.date(2026, 11, 2), now: Self.now, calendar: buddhist) == "2 Nov")
    }

    @Test("VoiceOver hears the whole date, day first")
    func spoken() {
        #expect(BritishDate.spoken(Self.date(2026, 11, 23), calendar: Self.calendar) == "23 November 2026")
    }
    // MARK: SHIP_BAR F10 — en_GB on a US device

    /// What a phone set to the United States hands the formatters: US locale, Sunday-first weeks, New York time.
    private static let american: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        calendar.firstWeekday = 1
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        return calendar
    }()

    private static func usDate(_ year: Int, _ month: Int, _ day: Int) -> Date {
        american.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .distantPast
    }

    @Test("a US device still reads day before month, no comma")
    func americanDevice() {
        let date = Self.usDate(2026, 11, 28)
        #expect(BritishDate.full(date, calendar: Self.american) == "28 Nov 2026")
        #expect(BritishDate.weekdayDay(date, calendar: Self.american) == "Saturday 28 Nov")
        #expect(BritishDate.month(date, calendar: Self.american) == "November 2026")
        #expect(BritishDate.day(date, now: Self.usDate(2026, 12, 1), calendar: Self.american) == "28 Nov")
        #expect(BritishDate.spoken(date, calendar: Self.american) == "28 November 2026")
    }

    /// Plan's grid follows the device calendar, so its headers must too: on an Islamic calendar "Nov" would name a
    /// different month from the grid's (challenger 2026-12-14).
    @Test("Plan's headers keep the device calendar")
    func planHeadersKeepTheCalendar() {
        var islamic = Calendar(identifier: .islamicUmmAlQura)
        islamic.timeZone = Self.american.timeZone
        let date = Self.usDate(2026, 11, 28)
        #expect(!BritishDate.month(date, calendar: islamic).contains("November"))
        #expect(!BritishDate.weekdayDay(date, calendar: islamic).contains("Nov"))
        #expect(BritishDate.weekdayDay(date, calendar: islamic).hasPrefix("Saturday"))
    }

    /// The range's separators are ICU's (an en dash, spacing varies by iOS), so only the order is pinned.
    @Test("a week's range reads day first on a US device", arguments: [
        (BritishDateTests.usDate(2026, 11, 23), BritishDateTests.usDate(2026, 11, 29), "23", "29 Nov"),
        (BritishDateTests.usDate(2026, 11, 30), BritishDateTests.usDate(2026, 12, 6), "30 Nov", "6 Dec"),
    ])
    func americanRange(first: Date, last: Date, starts: String, ends: String) {
        let range = BritishDate.range(first, last, calendar: Self.american)
        #expect(range.hasPrefix(starts))
        #expect(range.hasSuffix(ends))
        #expect(range.contains("–"))
    }

    /// The two years pushed Plan's "Month" button onto a second line in the week of 28 December; a week's days and
    /// months already say which days it means.
    @Test("a week across New Year reads like any other week", arguments: [
        (BritishDateTests.usDate(2025, 12, 29), BritishDateTests.usDate(2026, 1, 4), "29 Dec\u{2009}–\u{2009}4 Jan"),
        (BritishDateTests.usDate(2026, 12, 28), BritishDateTests.usDate(2027, 1, 3), "28 Dec\u{2009}–\u{2009}3 Jan"),
        (BritishDateTests.usDate(2027, 12, 27), BritishDateTests.usDate(2028, 1, 2), "27 Dec\u{2009}–\u{2009}2 Jan"),
    ])
    func newYearRange(first: Date, last: Date, expected: String) {
        #expect(BritishDate.range(first, last, calendar: Self.american) == expected)
        #expect(BritishDate.range(last, first, calendar: Self.american) == expected)
    }

    @Test("a week inside one month names it once")
    func oneMonthRange() {
        let range = BritishDate.range(Self.usDate(2026, 11, 23), Self.usDate(2026, 11, 29), calendar: Self.american)
        #expect(range.components(separatedBy: "Nov").count == 2)
    }

    /// The year that turns is the caller's calendar's own: on an Islamic calendar 1448 starts on 16 June 2026.
    @Test("a week across an Islamic New Year keeps that calendar's months and shows no year")
    func islamicNewYearRange() {
        var islamic = Calendar(identifier: .islamicUmmAlQura)
        islamic.timeZone = Self.american.timeZone
        let range = BritishDate.range(Self.usDate(2026, 6, 15), Self.usDate(2026, 6, 21), calendar: islamic)
        #expect(range.hasPrefix("29 "))
        #expect(!range.contains("144"))
        #expect(!range.contains("Jun"))
    }
}
