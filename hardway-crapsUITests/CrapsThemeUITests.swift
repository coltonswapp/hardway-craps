import XCTest
import UIKit

final class CrapsThemeUITests: XCTestCase {
    @MainActor
    func testLandscapeRotationKeepsSideBetsSwipeable() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-UITestDisableSessionRecording", "-NNDismissedTips",
            "(CrapsTapToBetTip,CrapsComeOutRollTip,CrapsBetBoxNumbersTip,CrapsHitPointToWinTip,CrapsDragChipTip)"]
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        defer { XCUIDevice.shared.orientation = .portrait }
        app.descendants(matching: .any)["newGame.craps"].tap()
        let passLine = app.otherElements["passLineControl"]
        XCTAssertTrue(passLine.waitForExistence(timeout: 5))
        passLine.tap()
        let wager = passLine.value as? String
        let balance = app.otherElements["balanceView"].value as? String
        let pager = app.scrollViews["crapsSideBets"]
        for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight] {
            XCUIDevice.shared.orientation = orientation
            XCTAssertTrue(pager.waitForExistence(timeout: 5))
            XCTAssertGreaterThan(pager.frame.minX, passLine.frame.maxX)
            XCTAssertTrue(passLine.isHittable)
            XCTAssertLessThan(app.otherElements["chipSelector"].frame.maxX, pager.frame.minX)
            XCTAssertGreaterThan(app.staticTexts["Come"].frame.minX, passLine.frame.maxX)
            XCTAssertEqual(passLine.value as? String, wager)
            XCTAssertEqual(app.otherElements["balanceView"].value as? String, balance)
            pager.swipeLeft()
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "Landscape side bets \(orientation.rawValue)"
            shot.lifetime = .keepAlways
            add(shot)
            XCTAssertTrue(app.staticTexts["Make Em'"].isHittable, app.debugDescription)
            pager.swipeRight()
            XCTAssertTrue(app.staticTexts["Hardways"].isHittable)
            XCUIDevice.shared.orientation = .portrait
            XCTAssertTrue(passLine.isHittable)
            XCTAssertEqual(passLine.value as? String, wager)
        }
    }

    @MainActor
    func testAppAppearancePersistsFromHomeToGames() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-UITestDisableSessionRecording", "-CrapsLightThemeDraft", "{}"]
        XCUIDevice.shared.orientation = .portrait
        app.launch()

        func chooseAppearance(_ choice: String) {
            app.buttons["appSettings"].tap()
            let appearance = app.buttons["appearanceChoice"]
            XCTAssertTrue(appearance.waitForExistence(timeout: 5))
            if appearance.label != choice {
                appearance.tap()
                app.buttons[choice].tap()
            }
            app.buttons["closeAppSettings"].tap()
        }

        chooseAppearance("Light")
        try assertCanvas(app, light: true)
        for game in ["Craps", "Crapless", "Blackjack", "Baccarat", "UTH"] {
            app.collectionViews.staticTexts[game].firstMatch.tap()
            let start = app.descendants(matching: .any)["newGame.\(game.lowercased())"]
            XCTAssertTrue(start.waitForExistence(timeout: 5))
            start.tap()
            XCTAssertTrue(app.otherElements["balanceView"].waitForExistence(timeout: 5))
            try assertCanvas(app, light: true)
            let screenshot = XCTAttachment(screenshot: app.screenshot())
            screenshot.name = "Light \(game)"
            screenshot.lifetime = .keepAlways
            add(screenshot)
            app.buttons["BackButton"].firstMatch.tap()
            XCTAssertTrue(app.buttons["appSettings"].waitForExistence(timeout: 5))
            try assertCanvas(app, light: true)
        }

        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["appSettings"].waitForExistence(timeout: 5))
        try assertCanvas(app, light: true)

        chooseAppearance("Dark")
        try assertCanvas(app, light: false)
        app.descendants(matching: .any)["newGame.craps"].tap()
        XCTAssertTrue(app.otherElements["balanceView"].waitForExistence(timeout: 5))
        try assertCanvas(app, light: false)
        app.buttons["BackButton"].firstMatch.tap()
        chooseAppearance("Light")
        try assertCanvas(app, light: true)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Light Game Sessions"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    /// Samples the canvas at the screen margin, clear of controls and cards.
    @MainActor
    private func assertCanvas(_ app: XCUIApplication, light: Bool) throws {
        let image = try XCTUnwrap(UIImage(data: app.screenshot().pngRepresentation)?.cgImage)
        let sample = try XCTUnwrap(image.cropping(to: CGRect(
            x: 10, y: image.height * 2 / 5, width: 1, height: 1)))
        var pixel = [UInt8](repeating: 0, count: 4)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        try pixel.withUnsafeMutableBytes { bytes in
            let context = try XCTUnwrap(CGContext(
                data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8,
                bytesPerRow: 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(sample, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        for channel in pixel.prefix(3) {
            if light { XCTAssertGreaterThan(channel, 200) }
            else { XCTAssertLessThan(channel, 60) }
        }
    }

    @MainActor
    func testThemeSwitchPreservesBetsAndBalance() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-UITestDisableSessionRecording", "-CrapsLightThemeDraft", "{}"]
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        defer { XCUIDevice.shared.orientation = .portrait }

        app.staticTexts.matching(identifier: "New Game").element(boundBy: 0).tap()
        let passLine = app.otherElements["passLineControl"]
        XCTAssertTrue(passLine.waitForExistence(timeout: 5))
        passLine.tap()
        let balance = app.otherElements["balanceView"].value as? String
        let wager = passLine.value as? String
        XCTAssertNotNil(balance)
        XCTAssertNotNil(wager)
        XCTAssertNotEqual(wager, "0")

        for choice in ["Dark", "Light", "System", "Light"] {
            app.buttons["crapsSettings"].tap()
            XCTAssertTrue(app.buttons["closeSettings"].waitForExistence(timeout: 5))
            let appearance = app.buttons["appearanceChoice"]
            XCTAssertTrue(appearance.waitForExistence(timeout: 5))
            appearance.tap()
            app.buttons[choice].tap()
            XCTAssertEqual(appearance.label, choice)
            app.buttons["closeSettings"].tap()
            XCTAssertEqual(passLine.value as? String, wager)
            XCTAssertEqual(app.otherElements["balanceView"].value as? String, balance)
            let portrait = XCTAttachment(screenshot: app.screenshot())
            portrait.name = "\(choice) portrait"
            portrait.lifetime = .keepAlways
            add(portrait)
        }

        XCUIDevice.shared.orientation = .landscapeLeft
        let landscapeWindow = app.windows.firstMatch
        if landscapeWindow.frame.width > 700 {
            let rotated = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                landscapeWindow.frame.width > landscapeWindow.frame.height
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [rotated], timeout: 5), .completed)
        }
        let landscape = XCTAttachment(screenshot: app.screenshot())
        landscape.name = "Light landscape"
        landscape.lifetime = .keepAlways
        add(landscape)

        // The theme must also survive returning to the table from the editor.
        app.buttons["crapsSettings"].tap()
        app.buttons["Theme Editor"].tap()
        XCTAssertTrue(app.staticTexts["Light Theme Editor"].waitForExistence(timeout: 5))
    }
}
