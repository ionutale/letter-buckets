import XCTest
@testable import LetterBuckets

final class SmokeTests: XCTestCase {
    func testWorldIDsAreNumberedInOrder() {
        XCTAssertEqual(WorldID.allCases.map(\.number), [1, 2, 3])
    }
}
