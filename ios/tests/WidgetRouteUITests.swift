import XCTest

// Only built in the temporary UI test project. Never sign or install on a physical device.
final class WidgetRouteUITests: XCTestCase {
    @MainActor func testWidgetEditor() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        let url = try XCTUnwrap(URL(string: "espeluncatwitter://compose/widget/write"))
        let device = XCUIDevice.shared
        app.terminate()
        for step in 1...3 {
            if step == 3 {
                device.press(.home)
                XCTAssertTrue(app.wait(for: .runningBackground, timeout: 15) ||
                              app.state == .runningBackgroundSuspended)
            }
            if step == 1 { app.open(url) }
            else { device.system.open(url) }
            let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
            let alert = springboard.alerts.firstMatch
            if alert.waitForExistence(timeout: 3), alert.staticTexts.containing(
                NSPredicate(format: "label CONTAINS[c] 'Twitter'")).count > 0 {
                let open = alert.buttons.matching(NSPredicate(format: "label IN %@", ["Open", "Abrir"])).firstMatch
                if open.exists { open.tap() }
            }
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 50))
            let field = app.textViews["QuickTweetEditor"]
            XCTAssertTrue(field.waitForExistence(timeout: 30), "Missing quick editor at step \(step)")
            let ready = NSPredicate(format: "label == %@", "Quick route \(step)")
            let result = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: ready, object: field)], timeout: 45)
            print("Widget URL \(step) field=\(field.label) keyboard=\(app.keyboards.count) hittable=\(field.isHittable)")
            XCTAssertEqual(result, .completed)
            XCTAssertTrue(field.isHittable)
            XCTAssertTrue(app.buttons["Continuar"].isHittable)
            XCTAssertTrue((field.value as? String)?.hasSuffix("fim") == true)
            XCTAssertEqual(app.textViews.matching(identifier: "QuickTweetEditor").count, 1)
        }
        app.buttons["Cancelar"].tap()
        let keep = app.buttons["Manter"]
        XCTAssertTrue(keep.waitForExistence(timeout: 10))
        keep.tap()
        XCTAssertTrue((app.textViews["QuickTweetEditor"].value as? String)?.hasSuffix("fim") == true)
    }
}
