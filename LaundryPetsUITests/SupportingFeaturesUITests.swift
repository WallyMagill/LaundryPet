import XCTest

final class SupportingFeaturesUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testFirstPetSetupReachesAnIntentionalOnePetHome() {
        let app: XCUIApplication = launchFreshApp()

        completeOnboarding(in: app, companionName: "Mochi")

        XCTAssertTrue(app.buttons["Manage Mochi"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Everyday clothes"].exists)
        XCTAssertTrue(app.buttons["Start wash"].exists)
    }

    @MainActor
    func testOnePetHistoryAndPrivacyStatesAreUseful() {
        let app: XCUIApplication = launchFreshApp()
        completeOnboarding(in: app, companionName: "Mochi")

        app.tabBars.buttons["History"].tap()
        XCTAssertTrue(app.staticTexts["No completed loads yet"].waitForExistence(timeout: 3))
        XCTAssertTrue(
            app.staticTexts["Finished laundry routines will appear here with their steps and timing."].exists
        )

        app.tabBars.buttons["Settings"].tap()
        XCTAssertFalse(
            app.descendants(matching: .any)["settings.supportLink"].exists
        )
        let haptics: XCUIElement = app.switches["Haptic feedback"]
        XCTAssertTrue(haptics.waitForExistence(timeout: 3))
        XCTAssertEqual(haptics.value as? String, "1")
        haptics.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        app.tabBars.buttons["Home"].tap()
        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(haptics.waitForExistence(timeout: 3))
        expectation(for: NSPredicate(format: "value == '0'"), evaluatedWith: haptics)
        waitForExpectations(timeout: 3)

        let privacyButton = app.buttons["Privacy"]
        XCTAssertTrue(
            scrollToReachable(privacyButton, in: app, direction: .up),
            "Privacy should be reachable in Settings"
        )
        privacyButton.tap()
        XCTAssertTrue(app.navigationBars["Privacy"].waitForExistence(timeout: 3))
        let account: XCUIElement = app.descendants(matching: .any)["privacy.account"]
        let analytics: XCUIElement = app.descendants(matching: .any)["privacy.analytics"]
        XCTAssertTrue(
            scrollToReachable(account, in: app, direction: .up),
            "The privacy summary should be reachable"
        )
        XCTAssertEqual(account.value as? String, "Not required")
        XCTAssertTrue(analytics.waitForExistence(timeout: 3))
        XCTAssertEqual(analytics.value as? String, "None")
        XCTAssertFalse(
            app.descendants(matching: .any)["privacy.policyLink"].exists
        )
    }

    @MainActor
    func testConfiguredExternalLinksAreDiscoverableWithoutOpeningThem() {
        let privacyURL = "https://privacy.example.invalid/laundry-pets"
        let supportURL = "https://support.example.invalid/laundry-pets"
        let app: XCUIApplication = XCUIApplication()
        app.launchArguments = [
            "-ui-testing",
            "-disable-animations",
            "-seed-scenario",
            "settled",
            "-initial-tab",
            "settings",
            "-privacy-policy-url",
            privacyURL,
            "-support-url",
            supportURL
        ]
        app.launch()

        let supportLink = app.descendants(matching: .any)["settings.supportLink"]
        XCTAssertTrue(
            scrollToReachable(supportLink, in: app, direction: .up),
            "The support link should be reachable without opening it"
        )
        XCTAssertEqual(supportLink.label, "Help & Support")

        let privacyButton = app.buttons["Privacy"]
        XCTAssertTrue(
            scrollToReachable(privacyButton, in: app, direction: .down),
            "Privacy should remain reachable after inspecting support"
        )
        privacyButton.tap()
        XCTAssertTrue(app.navigationBars["Privacy"].waitForExistence(timeout: 3))
        let policyLink = app.descendants(matching: .any)["privacy.policyLink"]
        XCTAssertTrue(
            scrollToReachable(policyLink, in: app, direction: .up),
            "The policy link should be reachable without opening it"
        )
        XCTAssertEqual(policyLink.label, "View full privacy policy")
    }

    @MainActor
    func testCompanionManagementAddsAndDeletesASecondResponsibility() {
        let app: XCUIApplication = launchFreshApp()
        completeOnboarding(in: app, companionName: "Mochi")

        app.tabBars.buttons["Settings"].tap()
        app.buttons["Companions"].tap()
        XCTAssertTrue(app.navigationBars["Companions"].waitForExistence(timeout: 3))

        app.buttons["pets.add"].tap()
        XCTAssertTrue(app.navigationBars["Add companion"].waitForExistence(timeout: 3))
        let nameField: XCUIElement = app.textFields["Companion name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 3))
        nameField.tap()
        nameField.typeText("Bree")
        app.buttons["petEditor.save"].tap()

        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        app.buttons["Companions"].tap()
        XCTAssertTrue(app.navigationBars["Companions"].waitForExistence(timeout: 3))

        let firstPet: XCUIElement = app.buttons
            .matching(NSPredicate(format: "label BEGINSWITH 'Mochi,'"))
            .firstMatch
        let secondPet: XCUIElement = app.buttons
            .matching(NSPredicate(format: "label BEGINSWITH 'Bree,'"))
            .firstMatch
        XCTAssertTrue(firstPet.waitForExistence(timeout: 3))
        XCTAssertTrue(secondPet.exists)

        secondPet.tap()
        XCTAssertTrue(app.navigationBars["Edit companion"].waitForExistence(timeout: 3))
        let editedNameField: XCUIElement = app.textFields["Companion name"]
        XCTAssertTrue(editedNameField.waitForExistence(timeout: 3))
        editedNameField.tap()
        let deleteExistingName = String(
            repeating: XCUIKeyboardKey.delete.rawValue,
            count: 4
        )
        editedNameField.typeText(deleteExistingName + "Breeze")
        XCTAssertEqual(editedNameField.value as? String, "Breeze")
        app.buttons["petEditor.save"].tap()

        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        app.buttons["Companions"].tap()
        XCTAssertTrue(app.navigationBars["Companions"].waitForExistence(timeout: 3))
        let editedPet: XCUIElement = app.buttons
            .matching(NSPredicate(format: "label BEGINSWITH 'Breeze,'"))
            .firstMatch
        XCTAssertTrue(editedPet.waitForExistence(timeout: 3))

        firstPet.swipeLeft()
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 2))
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.buttons["Delete Companion"].waitForExistence(timeout: 2))
        app.buttons["Delete Companion"].tap()

        expectation(
            for: NSPredicate(format: "exists == false"),
            evaluatedWith: firstPet
        )
        waitForExpectations(timeout: 5)
        XCTAssertTrue(editedPet.exists)
    }

    @MainActor
    func testCustomRoutineCanFinishOnboarding() {
        let app: XCUIApplication = launchFreshApp()

        reachRoutineStep(in: app, companionName: "Mochi")
        app.buttons["routine.template.custom"].tap()

        XCTAssertTrue(app.navigationBars["Custom routine"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.textFields["Routine name"].exists)
        XCTAssertTrue(app.buttons["routineEditor.addStep"].exists)
        app.buttons["routineEditor.save"].tap()

        let customTemplate: XCUIElement = app.buttons["routine.template.custom"]
        XCTAssertTrue(customTemplate.waitForExistence(timeout: 3))
        XCTAssertEqual(customTemplate.value as? String, "Selected")
        app.buttons["onboarding.primaryAction"].tap()
        XCTAssertTrue(app.buttons["onboarding.notifications.allow"].waitForExistence(timeout: 3))
        app.buttons["onboarding.primaryAction"].tap()

        XCTAssertTrue(app.buttons["Manage Mochi"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Start wash"].exists)
    }

    @MainActor
    func testDeniedNotificationsDoNotBlockSetup() {
        let app: XCUIApplication = launchFreshApp(
            additionalArguments: ["-notification-status", "denied"]
        )

        reachRoutineStep(in: app, companionName: "Mochi")
        app.buttons["onboarding.primaryAction"].tap()

        XCTAssertTrue(
            app.staticTexts["Notifications are off in iPhone Settings"].waitForExistence(timeout: 3)
        )
        XCTAssertTrue(app.buttons["Open iPhone Settings"].exists)
        app.buttons["onboarding.primaryAction"].tap()

        XCTAssertTrue(app.buttons["Manage Mochi"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Start wash"].exists)
    }

    @MainActor
    func testCorruptSettingsRecoverWithoutDiscardingSilently() {
        let app: XCUIApplication = XCUIApplication()
        app.launchArguments = [
            "-ui-testing",
            "-disable-animations",
            "-seed-corrupt-settings",
            "YES"
        ]
        app.launch()

        let reset: XCUIElement = app.buttons["Reset Saved Settings"]
        XCTAssertTrue(reset.waitForExistence(timeout: 8))
        reset.tap()

        XCTAssertTrue(app.buttons["onboarding.skipIntro"].waitForExistence(timeout: 8))
    }

    @MainActor
    private func launchFreshApp(additionalArguments: [String] = []) -> XCUIApplication {
        let app: XCUIApplication = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-disable-animations"] + additionalArguments
        app.launch()
        XCTAssertTrue(app.buttons["onboarding.skipIntro"].waitForExistence(timeout: 8))
        return app
    }

    @MainActor
    private func scrollToReachable(
        _ element: XCUIElement,
        in app: XCUIApplication,
        direction: ScrollDirection,
        maximumAttempts: Int = 8
    ) -> Bool {
        for _ in 0..<maximumAttempts {
            if element.exists, element.isHittable {
                return true
            }
            switch direction {
            case .up:
                app.swipeUp()
            case .down:
                app.swipeDown()
            }
        }
        return element.exists && element.isHittable
    }

    @MainActor
    private func completeOnboarding(
        in app: XCUIApplication,
        companionName: String
    ) {
        reachRoutineStep(in: app, companionName: companionName)
        app.buttons["onboarding.primaryAction"].tap()

        XCTAssertTrue(app.buttons["onboarding.notifications.allow"].waitForExistence(timeout: 3))
        app.buttons["onboarding.primaryAction"].tap()

        XCTAssertTrue(app.buttons["Manage \(companionName)"].waitForExistence(timeout: 8))
    }

    @MainActor
    private func reachRoutineStep(
        in app: XCUIApplication,
        companionName: String
    ) {
        app.buttons["onboarding.skipIntro"].tap()

        let nameField: XCUIElement = app.textFields["Companion name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 3))
        nameField.tap()
        nameField.typeText(companionName)
        app.buttons["onboarding.primaryAction"].tap()

        XCTAssertTrue(app.staticTexts["Care rhythm"].firstMatch.waitForExistence(timeout: 3))
        app.buttons["onboarding.primaryAction"].tap()

        XCTAssertTrue(
            app.buttons["routine.template.washDryPutAway"].waitForExistence(timeout: 3)
        )
    }
}

private enum ScrollDirection {
    case up
    case down
}
