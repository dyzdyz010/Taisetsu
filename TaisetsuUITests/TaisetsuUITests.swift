import XCTest

final class TaisetsuUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCreatesAnAnniversaryFromTheEmptyState() throws {
        let app = makeApplication()
        app.launch()

        XCTAssertTrue(tabButton("首页", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(tabButton("日历", in: app).exists)
        XCTAssertTrue(tabButton("设置", in: app).exists)

        let addButton = app.buttons["add-anniversary"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()

        let nameField = app.textFields["名称"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 3))
        nameField.tap()
        nameField.typeText("UI 测试纪念日")
        app.buttons["save-anniversary"].tap()

        XCTAssertTrue(app.staticTexts["UI 测试纪念日"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testDeletesAnAnniversaryFromEditorAfterConfirmation() throws {
        let app = makeApplication(language: "en")
        app.launch()
        let addButton = app.buttons["add-anniversary"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()
        let name = app.textFields["Name"]
        XCTAssertTrue(name.waitForExistence(timeout: 3))
        name.tap()
        name.typeText("Delete me")
        app.swipeUp()
        app.swipeUp()
        XCTAssertFalse(app.buttons["delete-anniversary"].exists)
        app.buttons["save-anniversary"].tap()
        XCTAssertTrue(app.buttons["save-anniversary"].waitForNonExistence(timeout: 5))
        let later = app.buttons["Remind Me Later"]
        XCTAssertFalse(later.waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["Enable Automatic Sync"].exists)
        let record = app.staticTexts["Delete me"].firstMatch
        XCTAssertTrue(record.waitForExistence(timeout: 5))
        record.tap()
        app.buttons["Edit"].tap()

        let delete = app.buttons["delete-anniversary"]
        scrollEditor(app, until: delete)
        XCTAssertTrue(delete.waitForExistence(timeout: 3))
        delete.tap()
        let confirmation = app.alerts["Delete Important Day?"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 3))
        confirmation.buttons["Cancel"].tap()
        XCTAssertTrue(delete.exists)
        delete.tap()
        confirmation.buttons["Delete"].tap()

        XCTAssertTrue(app.staticTexts["No important days yet"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Delete me"].exists)
        XCTAssertFalse(app.navigationBars["Edit Important Day"].exists)
    }

    @MainActor
    func testCalendarPermissionIsRequestedOnlyFromSyncSettings() throws {
        let app = makeApplication(language: "en")
        app.resetAuthorizationStatus(for: .calendar)
        app.launch()
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertTrue(app.buttons["add-anniversary"].waitForExistence(timeout: 5))
        XCTAssertFalse(system.alerts.firstMatch.exists)
        tabButton("Settings", in: app).tap()
        app.buttons["calendar-sync-settings"].tap()
        let enable = app.buttons["Enable Automatic Sync"]
        XCTAssertTrue(enable.waitForExistence(timeout: 3))
        XCTAssertFalse(system.alerts.firstMatch.exists)
        enable.tap()
        let permission = system.alerts.firstMatch
        XCTAssertTrue(permission.waitForExistence(timeout: 5))
        XCTAssertTrue(
            permission.staticTexts.containing(
                NSPredicate(format: "label MATCHES[c] %@", ".*(birthday|生日|Geburtstag|bursdag).*")
            ).firstMatch
                .exists)
        let deny = permission.buttons.matching(
            NSPredicate(format: "label CONTAINS[c] %@ OR label CONTAINS %@", "Don't Allow", "不允许")
        ).firstMatch
        XCTAssertTrue(deny.exists)
        deny.tap()
        XCTAssertTrue(permission.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Calendar access is not available"].waitForExistence(timeout: 5))
        tabButton("Home", in: app).tap()
        XCTAssertTrue(app.buttons["add-anniversary"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testEditorUsesDateWheelsAndStructuredRecurrenceControls() throws {
        let app = makeApplication()
        app.launch()

        let addButton = app.buttons["add-anniversary"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()

        XCTAssertTrue(app.pickers["date-wheel-year"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.pickers["date-wheel-month"].exists)
        XCTAssertTrue(app.pickers["date-wheel-day"].exists)

        enableRecurrence(in: app)
        let interval = app.steppers["recurrence-interval"]
        scrollEditor(app, until: interval)
        XCTAssertTrue(interval.waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["recurrence-unit"].waitForExistence(timeout: 3))
        XCTAssertTrue(
            app.descendants(matching: .any)["next-occurrence-preview"].waitForExistence(timeout: 3)
        )
    }

    @MainActor
    func testRepeatUnitMenuRespondsToTap() throws {
        let app = makeApplication(language: "en")
        app.launch()

        let addButton = app.buttons["add-anniversary"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()

        enableRecurrence(in: app)

        let recurrenceUnit = app.buttons["recurrence-unit"]
        scrollEditor(app, until: recurrenceUnit)
        XCTAssertTrue(recurrenceUnit.waitForExistence(timeout: 5))
        recurrenceUnit.tap()

        XCTAssertTrue(app.buttons["Week"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testCountStylePickerRespondsToTap() throws {
        let app = makeApplication(language: "en")
        app.launch()

        let addButton = app.buttons["add-anniversary"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()

        let countStyle = app.descendants(matching: .any)["count-style"]
        scrollEditor(app, until: countStyle)
        XCTAssertTrue(countStyle.waitForExistence(timeout: 3))
        countStyle.tap()

        XCTAssertTrue(
            app.descendants(matching: .any)["Count Up"].waitForExistence(timeout: 3)
        )
    }

    @MainActor
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            makeApplication().launch()
        }
    }

    @MainActor
    func testCalendarNavigationPerformance() throws {
        let app = makeApplication(language: "en")
        app.launch()

        let calendarTab = tabButton("Calendar", in: app)
        XCTAssertTrue(calendarTab.waitForExistence(timeout: 5))
        calendarTab.tap()
        let next = app.buttons["calendar-next-month"]
        let previous = app.buttons["calendar-previous-month"]
        XCTAssertTrue(next.waitForExistence(timeout: 3))
        XCTAssertTrue(previous.exists)

        measure(metrics: [XCTClockMetric()]) {
            for _ in 0..<5 {
                next.tap()
                previous.tap()
            }
        }

        XCTAssertTrue(next.exists)
        XCTAssertTrue(previous.exists)
    }

    @MainActor
    func testLaunchesWithEnglishLocalization() throws {
        let app = makeApplication(language: "en")
        app.launch()

        XCTAssertTrue(tabButton("Home", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(tabButton("Calendar", in: app).exists)
        XCTAssertTrue(tabButton("Settings", in: app).exists)
        XCTAssertTrue(app.navigationBars["Taisetsu"].exists)
    }

    @MainActor
    func testCalendarTodayJumpReturnsToCurrentMonth() throws {
        let app = makeApplication(language: "en")
        app.launch()

        let calendarTab = tabButton("Calendar", in: app)
        XCTAssertTrue(calendarTab.waitForExistence(timeout: 5))
        calendarTab.tap()

        let next = app.buttons["calendar-next-month"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        let initialTitle = app.staticTexts["calendar-month-title"].label
        next.tap()
        let today = app.buttons["calendar-today"]
        XCTAssertTrue(today.waitForExistence(timeout: 5))
        today.tap()
        XCTAssertEqual(app.staticTexts["calendar-month-title"].label, initialTitle)
    }

    @MainActor
    func testIPadUsesSidebarNavigation() throws {
        let app = makeApplication(language: "en", orientation: .landscapeLeft)
        app.launch()

        guard app.windows.firstMatch.frame.width >= 1_100 else {
            throw XCTSkip("This navigation contract applies only to scenes wide enough for the sidebar.")
        }

        XCTAssertTrue(app.navigationBars["Taisetsu"].waitForExistence(timeout: 5))
        attachScreenshot(named: "ipad-sidebar")

        let calendar = app.cells["Calendar"].firstMatch
        XCTAssertTrue(calendar.waitForExistence(timeout: 3))
        calendar.tap()
        XCTAssertTrue(app.navigationBars["Calendar"].waitForExistence(timeout: 3))

        let settings = app.cells["Settings"].firstMatch
        XCTAssertTrue(settings.exists)
        settings.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 3))

        let home = app.cells["Home"].firstMatch
        XCTAssertTrue(home.exists)
        home.tap()
        XCTAssertTrue(app.navigationBars["Taisetsu"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testSizeClassChangesKeepSelectionAndOpenEditor() throws {
        let app = makeApplication(language: "en")
        app.launchArguments.append("-app-store-screenshots")
        app.launch()
        guard app.windows.firstMatch.frame.width < 700 else {
            throw XCTSkip("This continuity check starts from a compact-width iPhone in portrait.")
        }

        let birthday = app.staticTexts["妈妈的生日"].firstMatch
        XCTAssertTrue(birthday.waitForExistence(timeout: 5))
        birthday.tap()
        XCTAssertTrue(app.navigationBars["Important Day Details"].waitForExistence(timeout: 3))
        attachScreenshot(named: "compact-detail")

        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.navigationBars["Important Day Details"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["妈妈的生日"].firstMatch.exists)
        if app.windows.firstMatch.frame.width >= 900 {
            XCTAssertTrue(app.staticTexts["下一次旅行"].firstMatch.exists)
        }
        attachScreenshot(named: "rotated-detail")

        app.buttons["Edit"].firstMatch.tap()
        let save = app.buttons["save-anniversary"]
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        XCTAssertEqual(app.textFields["Name"].value as? String, "妈妈的生日")
        attachScreenshot(named: "rotated-editor")

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        XCTAssertEqual(app.textFields["Name"].value as? String, "妈妈的生日")
        attachScreenshot(named: "compact-editor")

        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.navigationBars["Important Day Details"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["妈妈的生日"].firstMatch.exists)
    }

    @MainActor
    func testCollapsingWithoutSelectionShowsTheList() throws {
        let app = makeApplication(language: "en", orientation: .landscapeLeft)
        app.launchArguments.append("-app-store-screenshots")
        app.launch()
        XCTAssertTrue(app.staticTexts["妈妈的生日"].firstMatch.waitForExistence(timeout: 5))

        XCUIDevice.shared.orientation = .portrait
        guard app.windows.firstMatch.frame.width < 700 else {
            throw XCTSkip("This check needs a scene that is compact width in portrait.")
        }
        XCTAssertTrue(app.navigationBars["Taisetsu"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.navigationBars["Important Day Details"].exists)
    }

    @MainActor
    func testCalendarSyncSettingsFollowSupportedLocales() throws {
        let cases = [
            ("en", "en_US", "Settings", "Calendar Sync", "Stopped"),
            ("zh-Hans", "zh_CN", "设置", "日历同步", "已停止"),
            ("zh-Hant", "zh_TW", "設定", "行事曆同步", "已停止"),
            ("nb", "nb_NO", "Innstillinger", "Kalendersynkronisering", "Stoppet"),
            ("de", "de_DE", "Einstellungen", "Kalendersynchronisierung", "Gestoppt"),
        ]

        for (language, locale, settingsTitle, syncTitle, stopped) in cases {
            let app = makeApplication(language: language, locale: locale)
            app.launch()

            let settingsTab = tabButton(settingsTitle, in: app)
            XCTAssertTrue(settingsTab.waitForExistence(timeout: 5))
            settingsTab.tap()
            XCTAssertTrue(app.navigationBars[settingsTitle].waitForExistence(timeout: 3))

            let calendarSync = app.buttons["calendar-sync-settings"]
            XCTAssertTrue(calendarSync.waitForExistence(timeout: 3))
            calendarSync.tap()
            XCTAssertTrue(app.navigationBars[syncTitle].waitForExistence(timeout: 3))
            let syncStatus = app.staticTexts["calendar-sync-status"]
            XCTAssertTrue(syncStatus.waitForExistence(timeout: 3))
            XCTAssertEqual(syncStatus.label, stopped)

            app.terminate()
        }
    }

    @MainActor
    private func enableRecurrence(in app: XCUIApplication) {
        let recurrenceToggle = app.switches["recurrence-enabled"]
        scrollEditor(app, until: recurrenceToggle)
        XCTAssertTrue(recurrenceToggle.waitForExistence(timeout: 5))
        for _ in 0..<3 {
            if recurrenceToggle.value as? String == "1" { return }
            recurrenceToggle.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
            if recurrenceToggle.value as? String == "1" { return }
            let form = app.collectionViews["anniversary-editor-form"]
            form.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.7))
                .press(
                    forDuration: 0.05,
                    thenDragTo: form.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.35))
                )
        }
        XCTAssertEqual(recurrenceToggle.value as? String, "1")
    }

    /// Drags along the form's leading margin so the gesture never starts on a date wheel, which
    /// would spin the wheel instead of scrolling the editor.
    @MainActor
    private func scrollEditor(_ app: XCUIApplication, until element: XCUIElement) {
        XCTAssertTrue(app.buttons["save-anniversary"].waitForExistence(timeout: 3))
        let form = app.collectionViews["anniversary-editor-form"]
        for _ in 0..<8 where !(element.exists && element.isHittable) {
            form.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.85))
                .press(
                    forDuration: 0.05,
                    thenDragTo: form.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.2))
                )
        }
    }

    @MainActor
    private func tabButton(_ title: String, in app: XCUIApplication) -> XCUIElement {
        let horizontalTab = app.tabBars.buttons[title]
        if horizontalTab.exists { return horizontalTab }
        return app.buttons[title].firstMatch
    }

    @MainActor
    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func makeApplication(
        language: String = "zh-Hans",
        locale: String? = nil,
        orientation: UIDeviceOrientation = .portrait
    ) -> XCUIApplication {
        XCUIDevice.shared.orientation = orientation
        let app = XCUIApplication()
        let locale = locale ?? (language == "zh-Hans" ? "zh_CN" : "en_US")
        app.launchArguments = [
            "-ui-testing",
            "-AppleLanguages", "(\(language))",
            "-AppleLocale", locale,
        ]
        return app
    }
}
