import XCTest
import UIKit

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
    func testVirtualRoom() throws {
        let app = XCUIApplication()
        app.launch()
        let setup = app.buttons["home.setup"]
        XCTAssertTrue(setup.waitForExistence(timeout: 20))
        if !setup.isHittable { app.swipeUp() }
        setup.tap()
        let room = app.buttons["setup.virtual"]
        if !room.isHittable { app.swipeUp() }
        XCTAssertTrue(room.waitForExistence(timeout: 8))
        XCUIDevice.shared.orientation = .landscapeRight
        defer { XCUIDevice.shared.orientation = .portrait }
        if !room.isHittable { app.swipeUp() }
        room.tap()
        let fire = app.buttons["Spara"]
        XCTAssertTrue(fire.waitForExistence(timeout: 30))
        XCTAssertTrue(fire.wait(for: \.isHittable, toEqual: true, timeout: 10))
        let drones = app.descendants(matching: .any)["match.drones"]
        let spawned = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND value != '0'"), object: drones)
        XCTAssertEqual(XCTWaiter.wait(for: [spawned], timeout: 15), .completed)
        let initial = try XCTUnwrap(fire.value as? String)
        func capture(_ name: String) {
            let image = XCUIScreen.main.screenshot().image
            let rotate = image.size.height > image.size.width
            let size = rotate ? CGSize(width: image.size.height, height: image.size.width) : image.size
            let format = UIGraphicsImageRendererFormat()
            format.scale = image.scale
            let png = UIGraphicsImageRenderer(size: size, format: format).pngData { context in
                if rotate {
                    context.cgContext.translateBy(x: size.width, y: 0)
                    context.cgContext.rotate(by: .pi / 2)
                }
                image.draw(at: .zero)
            }
            let shot = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
            shot.name = name
            shot.lifetime = .keepAlways
            add(shot)
        }
        capture("Stanza-virtuale")
        fire.tap()
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", initial), object: fire)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 6), .completed)
        XCTAssertTrue(fire.exists)
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.39, dy: 0.54))
        start.press(forDuration: 0.15, thenDragTo: start.withOffset(CGVector(dx: 54, dy: -12)))
        capture("Visuale-dopo-sparo")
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
