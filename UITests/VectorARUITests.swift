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
        app.buttons["Esci"].tap()
        XCTAssertTrue(play.waitForExistence(timeout: 10))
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
    func testTenStaticShotsAtThreeMetres() throws {
        try runShotTest(moving: false)
    }

    @MainActor
    func testTwentyMovingShots() throws {
        try runShotTest(moving: true)
    }

    @MainActor
    private func runShotTest(moving: Bool) throws {
        let app = XCUIApplication()
        app.launchArguments.append(moving ? "-MovingShotTest" : "-StaticShotTest")
        app.launch()
        let setup = app.buttons["home.setup"]
        XCTAssertTrue(setup.waitForExistence(timeout: 20))
        if !setup.isHittable { app.swipeUp() }
        setup.tap()
        let room = app.buttons["setup.virtual"]
        XCUIDevice.shared.orientation = .landscapeRight
        defer { XCUIDevice.shared.orientation = .portrait }
        if !room.isHittable { app.swipeUp() }
        XCTAssertTrue(room.waitForExistence(timeout: 8))
        room.tap()
        let fire = app.buttons["Spara"]
        XCTAssertTrue(fire.waitForExistence(timeout: 30))
        let status = app.staticTexts["match.drones"]
        XCTAssertTrue(status.waitForExistence(timeout: 20))
        func read(_ count: Int) throws -> [Int] {
            // Sample once per poll. Repeated XCUI predicates can read different
            // snapshots during the transition from a kill to the next spawn.
            let deadline = ProcessInfo.processInfo.systemUptime + 45
            var value = ""
            repeat {
                value = status.value as? String ?? ""
                let fields = value.split(separator: " ")
                if fields.count == 8, fields.last == "ready", Int(fields[0]) == count {
                    let numbers = fields.dropLast().compactMap { Int($0) }
                    if numbers.count == 7 { return numbers }
                }
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.25))
            } while ProcessInfo.processInfo.systemUptime < deadline
            throw NSError(domain: "StaticShots", code: count, userInfo: [
                NSLocalizedDescriptionKey: "Bersaglio a 3 m non pronto dopo \(count) colpi. Stato \(value)"
            ])
        }
        var previous = try read(0)
        var lostHealth = false
        let total = moving ? 20 : 10
        for count in 1...total {
            if !moving && (count == 1 || count == 6) {
                XCUIDevice.shared.orientation = count == 1 ? .landscapeRight : .landscapeLeft
                let reticle = app.descendants(matching: .any)["match.reticle"]
                XCTAssertTrue(reticle.waitForExistence(timeout: 10))
                let expected = app.frame
                let deadline = Date(timeIntervalSinceNow: 10)
                repeat {
                    let frame = reticle.frame
                    if abs(frame.midX - expected.midX) < 2 && abs(frame.midY - expected.midY) < 2 { break }
                    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.25))
                } while Date() < deadline
                XCTAssertEqual(reticle.frame.midX, app.frame.midX, accuracy: 2)
                XCTAssertEqual(reticle.frame.midY, app.frame.midY, accuracy: 2)
            }
            // read() returns only after reload and cooldown have completed.
            // Spara uses DragGesture(minimumDistance: 0). Keep the contact
            // across render frames on a loaded simulator, once per shot.
            fire.press(forDuration: 0.18)
            let current = try read(count)
            if previous[3] == current[3] && current[2] < previous[2] { lostHealth = true }
            let label = moving ? "MOVING_SHOT" : "STATIC_SHOT"
            print("\(label) shots=\(current[0]) hits=\(current[1]) hull=\(current[2]) kills=\(current[3]) trigger=\(current[4]) sphere=\(current[5]) surface=\(current[6])")
            previous = current
        }
        XCTAssertEqual(previous[0], total)
        XCTAssertGreaterThanOrEqual(previous[1], moving ? 12 : 9)
        if !moving { XCTAssertTrue(lostHealth, "Lo scafo deve perdere vita prima della distruzione") }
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
        XCTAssertTrue(app.buttons["equipment.p9"].exists)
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
