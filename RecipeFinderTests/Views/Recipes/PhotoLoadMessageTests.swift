import Testing
@testable import RecipeFinder

/// What the cook is told when picked photos don't load (Batch F: the photo manager dropped them without a word).
@Suite("PhotoLoadMessage")
struct PhotoLoadMessageTests {

    @Test func everyPhotoLoadedSaysNothing() {
        #expect(PhotoLoadMessage.text(failed: 0, of: 3) == nil)
        #expect(PhotoLoadMessage.text(failed: 0, of: 0) == nil)
    }

    @Test func theOnePhotoFailing() {
        #expect(PhotoLoadMessage.text(failed: 1, of: 1) == "That photo couldn't be loaded. Please try another.")
    }

    @Test func everyPhotoFailing() {
        #expect(PhotoLoadMessage.text(failed: 3, of: 3) == "Those 3 photos couldn't be loaded. Please try others.")
    }

    @Test(arguments: [(1, 3, "1 of 3 photos couldn't be loaded. The other 2 have been added."),
                      (2, 3, "2 of 3 photos couldn't be loaded. The other photo has been added.")])
    func somePhotosFailing(failed: Int, total: Int, expected: String) {
        #expect(PhotoLoadMessage.text(failed: failed, of: total) == expected)
    }
}
