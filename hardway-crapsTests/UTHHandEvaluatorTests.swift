import XCTest
@testable import hardway_craps

final class UTHHandEvaluatorTests: XCTestCase {

  private func cards(_ notation: String) -> [UTHCard] {
    notation.split(separator: " ").map { UTHCard(String($0))! }
  }

  private func best(_ notation: String) -> UTHHandRank {
    UTHHandEvaluator.bestHand(from: cards(notation))
  }

  func testParsesNotation() {
    XCTAssertEqual(UTHCard("As"), UTHCard(rank: .ace, suit: .spades))
    XCTAssertEqual(UTHCard("Td"), UTHCard(rank: .ten, suit: .diamonds))
    XCTAssertEqual(UTHCard("10h"), UTHCard(rank: .ten, suit: .hearts))
    XCTAssertNil(UTHCard("1x"))
  }

  func testEveryCategory() {
    XCTAssertEqual(best("As Ks Qs Js Ts 2d 3c").category, .royalFlush)
    XCTAssertEqual(best("9h 8h 7h 6h 5h Ad Ac").category, .straightFlush)
    XCTAssertEqual(best("9h 9d 9s 9c 5h Ad 2c").category, .fourOfAKind)
    XCTAssertEqual(best("9h 9d 9s 5c 5h Ad 2c").category, .fullHouse)
    XCTAssertEqual(best("Ah 9h 7h 4h 2h Kd Qc").category, .flush)
    XCTAssertEqual(best("9h 8d 7s 6c 5h Ad 2c").category, .straight)
    XCTAssertEqual(best("9h 9d 9s 6c 4h Ad 2c").category, .threeOfAKind)
    XCTAssertEqual(best("9h 9d 6s 6c 4h Ad 2c").category, .twoPair)
    XCTAssertEqual(best("9h 9d 7s 6c 4h Ad 2c").category, .pair)
    XCTAssertEqual(best("9h 8d 7s 5c 4h Ad Jc").category, .highCard)
  }

  func testWheelIsFiveHighStraight() {
    let wheel = best("Ah 2d 3s 4c 5h 9d Kc")
    XCTAssertEqual(wheel.category, .straight)
    XCTAssertEqual(wheel.tiebreakers, [5])
    XCTAssertEqual(wheel.cards.last?.rank, .ace, "Ace plays low and sorts last")
    let sixHigh = best("2h 3d 4s 5c 6h 9d Kc")
    XCTAssertLessThan(wheel, sixHigh)
  }

  func testBroadwayAndNoWraparound() {
    XCTAssertEqual(best("Ah Kd Qs Jc Th 2d 3c").tiebreakers, [14])
    XCTAssertEqual(best("Qh Kd As 2c 3h 8d 9c").category, .highCard)
  }

  func testSteelWheelIsStraightFlushNotRoyal() {
    let hand = best("Ac 2c 3c 4c 5c Kd Qh")
    XCTAssertEqual(hand.category, .straightFlush)
    XCTAssertEqual(hand.tiebreakers, [5])
  }

  func testFlushBeatsStraightInSameSevenCards() {
    XCTAssertEqual(best("9h 8h 7d 6h 5c 2h Kh").category, .flush)
  }

  func testFlushUsesHighestFiveOfSuit() {
    let hand = best("Ah Kh 9h 7h 4h 3h 2h")
    XCTAssertEqual(hand.tiebreakers, [14, 13, 9, 7, 4])
  }

  func testTwoTripsMakesBestFullHouse() {
    let hand = best("Kh Kd Ks 9c 9h 9d 2c")
    XCTAssertEqual(hand.category, .fullHouse)
    XCTAssertEqual(hand.tiebreakers, [13, 9])
  }

  func testThreePairsUsesTopTwoAndBestKicker() {
    let hand = best("Kh Kd 9s 9c 4h 4d Qc")
    XCTAssertEqual(hand.category, .twoPair)
    XCTAssertEqual(hand.tiebreakers, [13, 9, 12])
  }

  func testTwoPairKickerDecides() {
    let board = "Kh Kd 9s 9c 2h"
    let a = best("\(board) Ac 3d")
    let b = best("\(board) Qc 3s")
    XCTAssertGreaterThan(a, b)
  }

  func testPairKickers() {
    let a = best("8h 8d As Jc 6h 3d 2c")
    let b = best("8s 8c As Tc 6d 3h 2s")
    XCTAssertGreaterThan(a, b)
    XCTAssertEqual(a.tiebreakers, [8, 14, 11, 6])
  }

  func testBoardPlaysIsATie() {
    let board = "As Ks Qd Jc Th"
    let player = best("\(board) 2c 3d")
    let dealer = best("\(board) 4h 5s")
    XCTAssertEqual(player, dealer)
    XCTAssertFalse(player < dealer)
    XCTAssertFalse(dealer < player)
  }

  func testDealerQualification() {
    XCTAssertTrue(best("2h 2d 7s 9c Jh Ad 4c").qualifiesForDealer)
    XCTAssertFalse(best("Kh Qd 7s 9c Jh 2d 4c").qualifiesForDealer)
  }

  func testWinningCardsAreTheFiveUsed() {
    let hand = best("9h 9d 9s 6c 4h Ad 2c")
    XCTAssertEqual(hand.cards.count, 5)
    XCTAssertEqual(Set(hand.cards), Set(cards("9h 9d 9s Ad 6c")))
  }

  func testDisplayNames() {
    XCTAssertEqual(best("Kh Kd 7s 9c Jh 2d 4c").displayName, "Pair of Kings")
    XCTAssertEqual(best("Ah Qd 7s 9c Jh 2d 4c").displayName, "Ace High")
    XCTAssertEqual(best("6h 6d 6s 9c Jh 2d 4c").displayName, "Three 6s")
    XCTAssertEqual(best("Ah 9h 7h 4h 2h Kd Qc").displayName, "Flush")
  }
}
