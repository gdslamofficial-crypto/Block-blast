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

        board.swipeRight()
        let auto = app.buttons["Auto play"]
        XCTAssertTrue(auto.waitForExistence(timeout: 5))
        sleep(1)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/menu.png"))
        let before = Int(score.label) ?? 0
        auto.tap()
        sleep(15)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/auto.png"))
        XCTAssertGreaterThan(Int(score.label) ?? 0, before + 10)
    }
}
