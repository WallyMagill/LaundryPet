import XCTest

final class LaundryCycleUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testManualCycleCompletesIntoCelebrationAndHistory() {
        let app = launch(scenario: "cycle")

        let finish = app.buttons["Mark put away done"]
        XCTAssertTrue(finish.waitForExistence(timeout: 8))
        finish.tap()

        XCTAssertTrue(app.staticTexts["Back in rhythm"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["A full routine is finished. Tumble is looking bright."].exists)

        app.tabBars.buttons["History"].tap()
        XCTAssertTrue(app.staticTexts["Completed loads"].waitForExistence(timeout: 3))
        let completedEntry = app.buttons
            .matching(NSPredicate(format: "label CONTAINS[c] 'Towels' AND label CONTAINS[c] 'Completed'"))
            .firstMatch
        XCTAssertTrue(completedEntry.waitForExistence(timeout: 3))
    }

    @MainActor
    func testRunningTimerCanAddTimeAndEndWithoutLosingHistory() {
        let app = launch(scenario: "timing")

        XCTAssertTrue(app.staticTexts["Wash in progress"].waitForExistence(timeout: 8))
        let addTime = app.buttons["Add 10 Minutes"]
        XCTAssertTrue(addTime.exists)
        addTime.tap()
        XCTAssertTrue(app.buttons["Cancel Cycle"].waitForExistence(timeout: 3))

        app.buttons["Cancel Cycle"].tap()
        let confirmEnd = app.buttons["End Cycle"]
        XCTAssertTrue(confirmEnd.waitForExistence(timeout: 3))
        confirmEnd.tap()
        XCTAssertTrue(app.buttons["Start wash"].waitForExistence(timeout: 5))

        app.tabBars.buttons["History"].tap()
        let endedEntry = app.buttons
            .matching(NSPredicate(format: "label CONTAINS[c] 'Sheets' AND label CONTAINS[c] 'Ended early'"))
            .firstMatch
        if !endedEntry.waitForExistence(timeout: 1) {
            app.swipeUp()
        }
        XCTAssertTrue(endedEntry.waitForExistence(timeout: 3))
    }

    @MainActor
    func testLongLocalizedWidthContentUsesAdaptiveHomeLayouts() {
        let app = launch(scenario: "longContent")
        let companionName = "Lumière’s Laundry Constellation"
        let responsibility = "Hand-embroidered celebration linens, guest towels, and café aprons"
        let statusTitle = "Steam-refresh ceremonial textiles in progress"
        let statusDetail = "The timer is based on its saved finish time."

        let petSelector = app.buttons["home.petSelector"]
        XCTAssertTrue(petSelector.waitForExistence(timeout: 8))
        XCTAssertEqual(petSelector.label, "Manage \(companionName)")
        XCTAssertEqual(petSelector.value as? String, responsibility)
        XCTAssertGreaterThan(petSelector.frame.height, 44)
        XCTAssertTrue(petSelector.isHittable)

        let horizon = app.descendants(matching: .any)["home.petHorizon"]
        let nameText = app.staticTexts["home.petName"]
        let responsibilityText = app.staticTexts["home.petResponsibility"]
        XCTAssertTrue(horizon.exists)
        XCTAssertTrue(nameText.exists)
        XCTAssertTrue(responsibilityText.exists)
        assertFrame(petSelector.frame, isContainedIn: horizon.frame)
        assertFrame(nameText.frame, isContainedIn: petSelector.frame)
        assertFrame(responsibilityText.frame, isContainedIn: petSelector.frame)
        assertFrame(petSelector.frame, fitsHorizontallyIn: app.windows.firstMatch.frame)

        let statusCopy = app.staticTexts["\(statusTitle). \(statusDetail)"]
        let countdown = app.staticTexts["Time remaining"]
        scrollUntilReachable(statusCopy, in: app)
        assertFrame(statusCopy.frame, fitsHorizontallyIn: app.windows.firstMatch.frame)
        scrollUntilReachable(countdown, in: app)
        assertFrame(countdown.frame, fitsHorizontallyIn: app.windows.firstMatch.frame)
        XCTAssertGreaterThanOrEqual(
            countdown.frame.minY,
            statusCopy.frame.maxY,
            "Expanded copy should place the countdown below the status summary."
        )
    }

    @MainActor
    private func launch(scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-ui-testing",
            "-disable-animations",
            "-seed-scenario",
            scenario
        ]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 8))
        return app
    }

    private func assertFrame(
        _ inner: CGRect,
        isContainedIn outer: CGRect,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let tolerance: CGFloat = 1
        XCTAssertGreaterThanOrEqual(inner.minX, outer.minX - tolerance, file: file, line: line)
        XCTAssertGreaterThanOrEqual(inner.minY, outer.minY - tolerance, file: file, line: line)
        XCTAssertLessThanOrEqual(inner.maxX, outer.maxX + tolerance, file: file, line: line)
        XCTAssertLessThanOrEqual(inner.maxY, outer.maxY + tolerance, file: file, line: line)
    }

    private func assertFrame(
        _ inner: CGRect,
        fitsHorizontallyIn outer: CGRect,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let tolerance: CGFloat = 1
        XCTAssertGreaterThanOrEqual(inner.minX, outer.minX - tolerance, file: file, line: line)
        XCTAssertLessThanOrEqual(inner.maxX, outer.maxX + tolerance, file: file, line: line)
    }

    @MainActor
    private func scrollUntilReachable(
        _ element: XCUIElement,
        in app: XCUIApplication,
        maximumSwipes: Int = 12,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let scrollView = app.scrollViews.firstMatch
        XCTAssertTrue(scrollView.exists, "Expected a scrollable Home view.", file: file, line: line)

        for _ in 0..<maximumSwipes {
            if isSubstantiallyVisible(element, in: app) {
                return
            }

            let viewport = visibleContentFrame(in: app)
            let shouldScrollDown = element.exists && element.frame.maxY < viewport.minY
            let startOffset = shouldScrollDown
                ? CGVector(dx: 0.5, dy: 0.42)
                : CGVector(dx: 0.5, dy: 0.72)
            let endOffset = shouldScrollDown
                ? CGVector(dx: 0.5, dy: 0.66)
                : CGVector(dx: 0.5, dy: 0.48)
            scrollView.coordinate(withNormalizedOffset: startOffset)
                .press(
                    forDuration: 0.01,
                    thenDragTo: scrollView.coordinate(withNormalizedOffset: endOffset)
                )
        }

        XCTAssertTrue(element.exists, "Expected element never appeared.", file: file, line: line)
        XCTAssertTrue(
            isSubstantiallyVisible(element, in: app),
            "Expected element was not reachable after \(maximumSwipes) bounded swipes.",
            file: file,
            line: line
        )
    }

    @MainActor
    private func isSubstantiallyVisible(
        _ element: XCUIElement,
        in app: XCUIApplication
    ) -> Bool {
        guard element.exists else { return false }
        let elementFrame = element.frame
        let viewport = visibleContentFrame(in: app)
        let intersection = elementFrame.intersection(viewport)
        guard !intersection.isNull, !intersection.isEmpty else { return false }

        let requiredHeight = min(elementFrame.height, viewport.height) * 0.5
        let requiredWidth = min(elementFrame.width, viewport.width) - 1
        return intersection.height >= requiredHeight && intersection.width >= requiredWidth
    }

    @MainActor
    private func visibleContentFrame(in app: XCUIApplication) -> CGRect {
        let windowFrame = app.windows.firstMatch.frame
        let navigationBar = app.navigationBars.firstMatch
        let tabBar = app.tabBars.firstMatch
        let minimumY = navigationBar.exists ? max(windowFrame.minY, navigationBar.frame.maxY) : windowFrame.minY
        let maximumY = tabBar.exists ? min(windowFrame.maxY, tabBar.frame.minY) : windowFrame.maxY
        return CGRect(
            x: windowFrame.minX,
            y: minimumY,
            width: windowFrame.width,
            height: max(0, maximumY - minimumY)
        )
    }
}
