import XCTest

final class DragTest: XCTestCase {
    func testDraggingAPieceScores() {
        let app = XCUIApplication()
        app.launch()
        let score = app.staticTexts["score"]
        XCTAssertTrue(score.waitForExistence(timeout: 20))
        XCTAssertEqual(score.label, "0")

        let slot = app.descendants(matching: .any)["slot1"].firstMatch
        let board = app.descendants(matching: .any)["board"].firstMatch
        let start = slot.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
        start.press(forDuration: 0.2, thenDragTo: end)

        XCTAssertNotEqual(score.label, "0")
    }
}
