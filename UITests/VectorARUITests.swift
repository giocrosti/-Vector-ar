import XCTest

final class VectorARUITests: XCTestCase {
    @MainActor
    func testQuickPlayOpensCameraWithoutSurvey() {
        let app = XCUIApplication()
        app.launch()
        let play = app.buttons["home.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 20))
        play.tap()
        #if targetEnvironment(simulator)
        let status = app.staticTexts["quick.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 8))
        XCTAssertTrue(status.label.contains("LiDAR"))
        XCTAssertFalse(app.buttons["Avvia partita"].exists)
        XCTAssertFalse(app.staticTexts["scanner.instruction"].exists)
        #endif
    }

    @MainActor
    func testSetupAndScanner() {
        let app = XCUIApplication()
        app.launch()
        let play = app.buttons["home.setup"]
        XCTAssertTrue(play.waitForExistence(timeout: 20))
        if !play.isHittable { app.swipeUp() }
        play.tap()
        let scan = app.buttons["setup.scan"]
        if !scan.isHittable { app.swipeUp() }
        XCTAssertTrue(scan.waitForExistence(timeout: 5))
        scan.tap()
        XCTAssertTrue(app.navigationBars["Scansione LiDAR"].waitForExistence(timeout: 5))
        let instruction = app.staticTexts["scanner.instruction"]
        XCTAssertTrue(instruction.waitForExistence(timeout: 5))
        #if targetEnvironment(simulator)
        XCTAssertTrue(instruction.label.contains("LiDAR"))
        #endif
    }

    @MainActor
    func testEquipment() {
        let app = XCUIApplication()
        app.launch()
        let link = app.buttons["home.equipment"]
        XCTAssertTrue(link.waitForExistence(timeout: 20))
        if !link.isHittable { app.swipeUp() }
        link.tap()
        XCTAssertTrue(app.navigationBars["Equipaggiamento"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Pulse"].exists)
    }

    @MainActor
    func testSettings() {
        let app = XCUIApplication()
        app.launch()
        let link = app.buttons["home.settings"]
        XCTAssertTrue(link.waitForExistence(timeout: 20))
        if !link.isHittable { app.swipeUp() }
        link.tap()
        XCTAssertTrue(app.navigationBars["Impostazioni"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.switches["Comandi per mancini"].exists)
    }
}
