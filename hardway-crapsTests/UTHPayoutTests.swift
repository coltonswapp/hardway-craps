import XCTest
@testable import hardway_craps

final class UTHPayoutTests: XCTestCase {

  private func hand(_ notation: String) -> UTHHandRank {
    UTHHandEvaluator.bestHand(from: notation.split(separator: " ").map { UTHCard(String($0))! })
  }

  private func settle(
    ante: Int = 10, trips: Int = 0, play: Int = 40, folded: Bool = false,
    player: String, dealer: String
  ) -> UTHSettlement {
    UTHPayoutCalculator.settle(
      bets: UTHBets(ante: ante, trips: trips, play: play),
      folded: folded, player: hand(player), dealer: hand(dealer))
  }

  // Shared board for most tests: no pairs, no straight/flush draws completed.
  private let board = "2c 7d 9h Js 4s"

  func testPlayerWinsDealerQualifiesWeakHandBlindPushes() {
    let s = settle(player: "\(board) As Ah", dealer: "\(board) 9d Kc")
    XCTAssertEqual(s.result, .playerWins)
    XCTAssertTrue(s.dealerQualified)
    XCTAssertEqual(s.ante, .win(profit: 10))
    XCTAssertEqual(s.blind, .push)
    XCTAssertEqual(s.play, .win(profit: 40))
    XCTAssertEqual(s.net, 50)
    XCTAssertEqual(s.totalReturned, 10 + 10 + 10 + 40 + 40)
  }

  func testDealerDoesNotQualifyPlayerWinsAntePushes() {
    let s = settle(player: "\(board) As Ah", dealer: "\(board) Kc Qd")
    XCTAssertFalse(s.dealerQualified)
    XCTAssertEqual(s.ante, .push)
    XCTAssertEqual(s.play, .win(profit: 40))
    XCTAssertEqual(s.net, 40)
  }

  func testDealerDoesNotQualifyPlayerLosesAntePushesOthersLose() {
    let s = settle(player: "\(board) 3h 5d", dealer: "\(board) Kc Qd")
    XCTAssertEqual(s.result, .dealerWins)
    XCTAssertEqual(s.ante, .push)
    XCTAssertEqual(s.blind, .lose)
    XCTAssertEqual(s.play, .lose)
    XCTAssertEqual(s.net, -50)
  }

  func testDealerWinsQualifiedAllLose() {
    let s = settle(player: "\(board) 3h 5d", dealer: "\(board) Kc Kd")
    XCTAssertEqual(s.ante, .lose)
    XCTAssertEqual(s.net, -60)
  }

  func testBlindPaysOnStraight() {
    let s = settle(player: "\(board) 8c Tc", dealer: "\(board) Ac Ad")
    XCTAssertEqual(s.result, .playerWins)
    XCTAssertEqual(s.blind, .win(profit: 10))
  }

  func testBlindFlushPaysThreeToTwoRoundedDown() {
    let flushBoard = "2s 7s 9h Js 4d"
    let s = settle(ante: 5, play: 20, player: "\(flushBoard) As 3s", dealer: "\(flushBoard) Kc Kd")
    XCTAssertEqual(s.blind, .win(profit: 7))
  }

  func testBlindRoyalPaysFiveHundred() {
    let royalBoard = "Ts Js Qs 2d 4c"
    let s = settle(player: "\(royalBoard) Ks As", dealer: "\(royalBoard) Kc Kd")
    XCTAssertEqual(s.blind, .win(profit: 5000))
  }

  func testBlindLosesWhenPlayerLosesEvenWithStraight() {
    let flushBoard = "8s 9s Ts Jd 2s"
    let s = settle(player: "\(flushBoard) Qc 3h", dealer: "\(flushBoard) As 4s")
    XCTAssertEqual(s.result, .dealerWins)
    XCTAssertEqual(s.blind, .lose)
  }

  func testTieAllPush() {
    let playsBoard = "As Ks Qd Jc Th"
    let s = settle(trips: 5, player: "\(playsBoard) 2c 3d", dealer: "\(playsBoard) 4h 5s")
    XCTAssertEqual(s.result, .tie)
    XCTAssertEqual(s.ante, .push)
    XCTAssertEqual(s.blind, .push)
    XCTAssertEqual(s.play, .push)
    XCTAssertEqual(s.trips, .win(profit: 20), "Trips pays on a straight even on a tie")
  }

  func testFoldLosesAnteAndBlindButTripsStillPays() {
    let s = settle(trips: 5, play: 0, folded: true, player: "\(board) 9c 9d", dealer: "\(board) Ac Ad")
    XCTAssertEqual(s.result, .folded)
    XCTAssertEqual(s.ante, .lose)
    XCTAssertEqual(s.blind, .lose)
    XCTAssertEqual(s.play, .none)
    XCTAssertEqual(s.trips, .win(profit: 15))
    XCTAssertEqual(s.net, -20 + 15)
  }

  func testTripsLosesBelowThreeOfAKind() {
    let s = settle(trips: 5, player: "\(board) As Ah", dealer: "\(board) 3c 5d")
    XCTAssertEqual(s.trips, .lose)
  }

  func testTripsPayTable() {
    XCTAssertEqual(UTHPayoutCalculator.tripsPayout(for: .royalFlush), 50)
    XCTAssertEqual(UTHPayoutCalculator.tripsPayout(for: .straightFlush), 40)
    XCTAssertEqual(UTHPayoutCalculator.tripsPayout(for: .fourOfAKind), 30)
    XCTAssertEqual(UTHPayoutCalculator.tripsPayout(for: .fullHouse), 8)
    XCTAssertEqual(UTHPayoutCalculator.tripsPayout(for: .flush), 7)
    XCTAssertEqual(UTHPayoutCalculator.tripsPayout(for: .straight), 4)
    XCTAssertEqual(UTHPayoutCalculator.tripsPayout(for: .threeOfAKind), 3)
    XCTAssertNil(UTHPayoutCalculator.tripsPayout(for: .twoPair))
  }

  // MARK: - Game state

  private func stackedDeck(player: String, dealer: String, board: String) -> UTHDeck {
    let p = player.split(separator: " ").map { UTHCard(String($0))! }
    let d = dealer.split(separator: " ").map { UTHCard(String($0))! }
    let b = board.split(separator: " ").map { UTHCard(String($0))! }
    return UTHDeck(stacked: [p[0], d[0], p[1], d[1]] + b)
  }

  func testDealOrderAndPreflopFourX() throws {
    var state = UTHGameState(deck: stackedDeck(player: "As Ah", dealer: "Kc Qd", board: board))
    try state.deal(ante: 10, trips: 0)
    XCTAssertEqual(state.playerCards, [UTHCard("As")!, UTHCard("Ah")!])
    XCTAssertEqual(state.dealerCards, [UTHCard("Kc")!, UTHCard("Qd")!])
    XCTAssertEqual(state.allowedRaiseMultiples, [3, 4])
    let revealed = try state.apply(.raise(multiple: 4))
    XCTAssertEqual(revealed.count, 5)
    XCTAssertEqual(state.phase, .settled)
    XCTAssertEqual(state.bets.play, 40)
    XCTAssertEqual(state.settlement?.net, 40)
  }

  func testCheckCheckThenFlopRaiseTwoX() throws {
    var state = UTHGameState(deck: stackedDeck(player: "As Ah", dealer: "Kc Qd", board: board))
    try state.deal(ante: 10, trips: 0)
    XCTAssertEqual(try state.apply(.check).count, 3)
    XCTAssertEqual(state.phase, .flop)
    XCTAssertThrowsError(try state.apply(.raise(multiple: 4)))
    XCTAssertEqual(try state.apply(.raise(multiple: 2)).count, 2)
    XCTAssertEqual(state.bets.play, 20)
  }

  func testRiverMustBetOrFold() throws {
    var state = UTHGameState(deck: stackedDeck(player: "3h 5d", dealer: "Kc Qd", board: board))
    try state.deal(ante: 10, trips: 0)
    try state.apply(.check)
    try state.apply(.check)
    XCTAssertEqual(state.phase, .river)
    XCTAssertFalse(state.canCheck)
    XCTAssertThrowsError(try state.apply(.check))
    try state.apply(.fold)
    XCTAssertEqual(state.settlement?.result, .folded)
    XCTAssertEqual(state.settlement?.net, -20)
  }

  func testCannotFoldBeforeRiverOrDealWithoutAnte() throws {
    var state = UTHGameState()
    XCTAssertThrowsError(try state.deal(ante: 0, trips: 5))
    try state.deal(ante: 5, trips: 0)
    XCTAssertThrowsError(try state.apply(.fold))
  }
}
