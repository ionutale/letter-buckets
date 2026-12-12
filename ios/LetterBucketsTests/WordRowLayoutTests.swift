import XCTest
@testable import LetterBuckets

/// The 8-letter word row on the narrowest phone.
///
/// The product has two requirements that conflict at 320 pt: every control
/// should be 44 pt, and eight letters must fit without scrolling. Eight 44 pt
/// targets plus 7 × 4 pt spacing need 380 pt. We keep the row whole, the letters
/// never reflow, the tray stays the 44 pt target, and these tests pin the
/// resulting inline size of ~32.5 pt so it is a recorded decision, not an
/// accident.
final class WordRowLayoutTests: XCTestCase {
    func testEightLettersOnA320PointPhoneAre32Point5Points() {
        // 320 pt screen − 16 pt horizontal padding on each side = 288 pt row.
        let size = WordRowLayout.tileSize(forWidth: 288, letterCount: 8)

        XCTAssertEqual(size, 32.5, accuracy: 0.01)
        XCTAssertLessThan(
            size,
            44,
            "The recorded trade-off: an 8-letter inline gap is below 44 pt."
        )
    }

    func testTheRowStillFitsTheNarrowestPhone() {
        for count in 3...8 {
            let rowWidth: CGFloat = 288
            let total = CGFloat(count) * WordRowLayout.tileSize(
                forWidth: rowWidth,
                letterCount: count
            ) + CGFloat(count - 1) * WordRowLayout.spacing
            XCTAssertLessThanOrEqual(
                total,
                rowWidth + 0.01,
                "A \(count)-letter row must fit 320 pt."
            )
        }
    }

    func testShortWordsKeepTheFullSize() {
        XCTAssertEqual(WordRowLayout.tileSize(forWidth: 288, letterCount: 3), 52)
        XCTAssertEqual(WordRowLayout.tileSize(forWidth: 400, letterCount: 8), 46.5, accuracy: 0.01)
    }
}
