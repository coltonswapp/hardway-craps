import XCTest

final class UTHGameplayUITests: XCTestCase {

  @MainActor
  private func openUTH(_ app: XCUIApplication) {
    // The tab bar only exposes tabs near the selection, so step across to UTH.
    for tab in ["Blackjack", "Baccarat", "UTH"] {
      let label = app.collectionViews.staticTexts[tab].firstMatch
      XCTAssertTrue(label.waitForExistence(timeout: 5))
      label.tap()
    }
    let start = app.descendants(matching: .any)["newGame.uth"]
    XCTAssertTrue(start.waitForExistence(timeout: 5))
    start.tap()
    XCTAssertTrue(app.otherElements["uth.ante"].waitForExistence(timeout: 5))
  }

  @MainActor
  private func snapshot(_ app: XCUIApplication, _ name: String) {
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = name
    shot.lifetime = .keepAlways
    add(shot)
  }

  @MainActor
  func testPlayRoundCheckingToRiver() throws {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-UITestDisableSessionRecording"]
    XCUIDevice.shared.orientation = .portrait
    app.launch()
    openUTH(app)
    snapshot(app, "UTH betting empty")

    let balance = app.otherElements["balanceView"]
    let startBalance = balance.value as? String
    app.otherElements["uth.ante"].tap()
    app.otherElements["uth.trips"].tap()
    XCTAssertNotEqual(balance.value as? String, startBalance, "Ante, Blind and Trips are taken from the balance")
    snapshot(app, "UTH bets placed")

    app.buttons["uth.deal"].tap()
    let check = app.buttons["uth.action.check"]
    XCTAssertTrue(check.waitForExistence(timeout: 5))
    sleep(1)
    snapshot(app, "UTH preflop")
    check.tap()

    // Flop: Play 2x / Check.
    let play = app.buttons["uth.action.play"]
    XCTAssertTrue(app.buttons["uth.action.check"].waitForExistence(timeout: 5))
    sleep(1)
    XCTAssertTrue(play.label.hasPrefix("Play 2x"), play.label)
    snapshot(app, "UTH flop")
    app.buttons["uth.action.check"].tap()

    // River: Play 1x / Fold.
    XCTAssertTrue(app.buttons["uth.action.fold"].waitForExistence(timeout: 5))
    sleep(1)
    XCTAssertTrue(play.label.hasPrefix("Play 1x"), play.label)
    snapshot(app, "UTH river")
    play.tap()

    let newHand = app.buttons["New Hand"]
    XCTAssertTrue(newHand.waitForExistence(timeout: 10))
    sleep(2)
    snapshot(app, "UTH showdown")
    newHand.tap()
    sleep(1)
    snapshot(app, "UTH rebet")
  }

  @MainActor
  func testPreflopRaise() throws {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-UITestDisableSessionRecording"]
    XCUIDevice.shared.orientation = .portrait
    app.launch()
    openUTH(app)
    app.otherElements["uth.ante"].tap()
    app.buttons["uth.deal"].tap()
    let play = app.buttons["uth.action.play"]
    XCTAssertTrue(play.waitForExistence(timeout: 5))
    sleep(1)
    play.tap()
    let fourX = app.buttons["uth.play.4x"]
    XCTAssertTrue(fourX.waitForExistence(timeout: 5), app.debugDescription)
    snapshot(app, "UTH play menu")
    fourX.tap()
    XCTAssertTrue(app.buttons["New Hand"].waitForExistence(timeout: 10))
    sleep(2)
    snapshot(app, "UTH 4x showdown")
  }

  @MainActor
  func testCardDesignPersistsIntoGames() throws {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-UITestDisableSessionRecording"]
    XCUIDevice.shared.orientation = .portrait
    app.launch()

    func chooseDesign(_ name: String) {
      app.buttons["appSettings"].tap()
      let row = app.staticTexts["Card Design"]
      XCTAssertTrue(row.waitForExistence(timeout: 5))
      row.tap()
      let design = app.cells[name]
      XCTAssertTrue(design.waitForExistence(timeout: 5))
      design.tap()
      XCTAssertTrue(design.isSelected)
    }

    chooseDesign("Midnight")
    snapshot(app, "Card design picker")
    app.buttons["BackButton"].firstMatch.tap()
    let close = app.buttons["closeAppSettings"]
    XCTAssertTrue(close.waitForExistence(timeout: 5))
    close.tap()

    openUTH(app)
    app.otherElements["uth.ante"].tap()
    app.buttons["uth.deal"].tap()
    XCTAssertTrue(app.buttons["uth.action.check"].waitForExistence(timeout: 5))
    sleep(1)
    snapshot(app, "UTH with Midnight backs")

    // Restore the default so other runs start from Hardways.
    app.buttons["BackButton"].firstMatch.tap()
    chooseDesign("Hardways")
  }
}
