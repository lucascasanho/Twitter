import XCTest

// Only built in the temporary UI test project. Never sign or install on a physical device.
final class WidgetRouteUITests: XCTestCase {
    @MainActor func testNormalLaunchAndWebReview() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--review-fixture"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Timeline pronta"].waitForExistence(timeout: 35))
        let compose = app.buttons["Novo rascunho web"]
        XCTAssertTrue(hittable(compose, name: "web compose"))
        compose.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.15)
        let field = app.textViews["Rascunho web"]
        XCTAssertTrue(hittable(field, name: "web draft"))
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.15)
        field.typeText("Rascunho para revisar")
        let review = app.buttons["WebTweetReview"]
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20))
        XCTAssertTrue(hittable(review, name: "web review with keyboard"))
        review.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.15)
        XCTAssertTrue(app.navigationBars["Melhore seu tweet com o Grok"].waitForExistence(timeout: 20))
    }

    @MainActor private func hittable(_ element: XCUIElement, name: String) -> Bool {
        let ready = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND hittable == true"), object: element)
        let result = XCTWaiter.wait(for: [ready], timeout: 25)
        print("Widget UI \(name) \(result == .completed)")
        return result == .completed
    }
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
            XCTAssertTrue(hittable(field, name: "editor \(step)"))
            XCTAssertTrue(hittable(app.buttons["QuickTweetContinue"], name: "continue \(step)"))
            XCTAssertTrue(app.staticTexts["Novo Tweet"].exists, "The composer header must remain visible")
            XCTAssertTrue((field.value as? String)?.hasSuffix("fim") == true)
            XCTAssertEqual(app.textViews.matching(identifier: "QuickTweetEditor").count, 1)
        }
        // XCUISystem was the last actor. Restore the foreground application
        // as the destination for direct UI interaction without relaunching it.
        app.activate()
        let cancel = app.buttons["QuickTweetCancel"]
        XCTAssertTrue(hittable(cancel, name: "cancel"))
        print("Widget UI cancel frame=\(cancel.frame) editor=\(app.textViews["QuickTweetEditor"].frame)")
        cancel.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.15)
        let keep = app.buttons["QuickTweetKeep"]
        let visible = app.staticTexts["Descartar rascunho?"].waitForExistence(timeout: 20)
        print("Widget UI prompt=\(visible) keep=\(keep.exists) cancel=\(cancel.exists) keyboard=\(app.keyboards.count)")
        if !visible {
            print("Widget UI controls \(app.buttons.allElementsBoundByIndex.prefix(15).map(\.identifier))")
        }
        XCTAssertTrue(visible)
        XCTAssertTrue(hittable(app.buttons["QuickTweetDiscard"], name: "discard"))
        XCTAssertTrue(hittable(keep, name: "keep"))
        keep.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.15)
        XCTAssertTrue(hittable(app.textViews["QuickTweetEditor"], name: "retained editor"))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20))
        XCTAssertTrue((app.textViews["QuickTweetEditor"].value as? String)?.hasSuffix("fim") == true)
    }
}
