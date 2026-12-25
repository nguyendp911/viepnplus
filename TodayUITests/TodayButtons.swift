import XCTest

final class TodayButtons:XCTestCase {
    @MainActor private func open(_ id:String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"] = "0"
        app.launch()
        let button = app.descendants(matching:.any).matching(identifier:id).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout:40),id)
        XCTAssertTrue(button.isHittable,id)
        button.tap()
        return app
    }
    @MainActor func testAlbum() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="17"
        app.launch()
        let card=app.buttons.matching(identifier:"album.photo").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout:60))
        card.tap()
        XCTAssertTrue(app.navigationBars["Kỷ niệm"].waitForExistence(timeout:25))
        app.buttons["Xem toàn màn hình"].firstMatch.tap()
        XCTAssertTrue(app.buttons["album.closeLarge"].firstMatch.waitForExistence(timeout:20))
    }
    @MainActor func testPhotos() {
        let app = open("home.photos")
        XCTAssertTrue(app.buttons["Đổi tranh"].waitForExistence(timeout:15))
    }
    @MainActor func testNewEvent() {
        let app = open("home.add")
        XCTAssertTrue(app.textFields["Tên sự kiện"].waitForExistence(timeout:15))
    }
    @MainActor func testSentence() {
        let app = open("home.sentence")
        XCTAssertTrue(app.navigationBars["Nhập lịch nhanh"].waitForExistence(timeout:15))
    }
    @MainActor func testFamily() {
        let app = open("home.family")
        XCTAssertTrue(app.navigationBars["Lịch gia đình"].waitForExistence(timeout:15))
    }
}
