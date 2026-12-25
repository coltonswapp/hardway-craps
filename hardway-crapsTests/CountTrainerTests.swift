import XCTest
@testable import hardway_craps

final class CountTrainerTests: XCTestCase {

  // MARK: - Helpers

  /// Parses "A K 10 5" (suits are irrelevant here) into cards.
  private func cards(_ notation: String) -> [CountCard] {
    notation.split(separator: " ").map { token in
      CountCard(rank: PlayingCardView.Rank(rawValue: String(token))!, suit: .spades)
    }
  }

  private func card(_ rank: String) -> CountCard { cards(rank)[0] }

  // MARK: - Hi-Lo

  func testHiLoValues() {
    XCTAssertEqual(cards("2 3 4 5 6").map(\.hiLoValue), [1, 1, 1, 1, 1])
    XCTAssertEqual(cards("7 8 9").map(\.hiLoValue), [0, 0, 0])
    XCTAssertEqual(cards("10 J Q K A").map(\.hiLoValue), [-1, -1, -1, -1, -1])
  }

  func testFullDeckCountsToZero() {
    XCTAssertEqual(HiLo.runningCount(of: CountShoe.freshDecks(1)), 0)
    XCTAssertEqual(HiLo.runningCount(of: CountShoe.freshDecks(6)), 0)
  }

  func testTrueCountTruncatesTowardZero() {
    XCTAssertEqual(HiLo.trueCount(runningCount: 7, decksRemaining: 2.5), 2)
    XCTAssertEqual(HiLo.trueCount(runningCount: -7, decksRemaining: 2.5), -2)
    XCTAssertEqual(HiLo.trueCount(runningCount: 5, decksRemaining: 6), 0)
    XCTAssertEqual(HiLo.trueCount(runningCount: 12, decksRemaining: 3), 4)
    XCTAssertEqual(HiLo.trueCount(runningCount: 3, decksRemaining: 0.5), 6)
  }

  func testDecksRemainingRoundsToHalfDeck() {
    XCTAssertEqual(HiLo.decksRemaining(cardsRemaining: 312), 6)
    XCTAssertEqual(HiLo.decksRemaining(cardsRemaining: 130), 2.5)
    XCTAssertEqual(HiLo.decksRemaining(cardsRemaining: 140), 2.5)  // 2.69 → 2.5
    XCTAssertEqual(HiLo.decksRemaining(cardsRemaining: 150), 3)  // 2.88 → 3
    XCTAssertEqual(HiLo.decksRemaining(cardsRemaining: 5), 0.5)  // never below half a deck
  }

  func testFormat() {
    XCTAssertEqual(HiLo.format(3), "+3")
    XCTAssertEqual(HiLo.format(0), "0")
    XCTAssertEqual(HiLo.format(-2), "−2")
    XCTAssertEqual(HiLo.formatDecks(2.5), "2.5")
    XCTAssertEqual(HiLo.formatDecks(3), "3")
  }

  // MARK: - Shoe

  func testShoeHasAllCardsAndReshufflesAtPenetration() {
    var generator = SeededGenerator(seed: 42)
    var shoe = CountShoe(deckCount: 2, penetration: 0.75, using: &generator)
    XCTAssertEqual(shoe.cardsRemaining, 104)
    XCTAssertEqual(Set(shoe.cards).count, 52)
    for _ in 0..<77 { _ = shoe.draw() }
    XCTAssertFalse(shoe.needsReshuffle)
    _ = shoe.draw()
    XCTAssertTrue(shoe.needsReshuffle)  // 78 of 104 = 75%
    shoe.shuffle(using: &generator)
    XCTAssertEqual(shoe.cardsRemaining, 104)
    XCTAssertEqual(shoe.dealtCount, 0)
  }

  func testSeededShuffleIsReproducible() {
    var a = SeededGenerator(seed: 7)
    var b = SeededGenerator(seed: 7)
    XCTAssertEqual(CountShoe(deckCount: 1, using: &a).cards, CountShoe(deckCount: 1, using: &b).cards)
  }

  // MARK: - Basic strategy

  private func action(_ hand: String, vs up: String, canDouble: Bool = true, canSplit: Bool = true) -> BlackjackAction {
    BasicStrategy.action(for: cards(hand), dealerUpcard: card(up), canDouble: canDouble, canSplit: canSplit)
  }

  func testHardTotals() {
    XCTAssertEqual(action("10 6", vs: "6"), .stand)
    XCTAssertEqual(action("10 6", vs: "7"), .hit)
    XCTAssertEqual(action("10 2", vs: "3"), .hit)
    XCTAssertEqual(action("10 2", vs: "4"), .stand)
    XCTAssertEqual(action("6 5", vs: "10"), .double)
    XCTAssertEqual(action("6 5", vs: "A"), .hit)
    XCTAssertEqual(action("6 4", vs: "10"), .hit)
    XCTAssertEqual(action("5 4", vs: "3"), .double)
    XCTAssertEqual(action("5 4", vs: "2"), .hit)
    XCTAssertEqual(action("6 3 2", vs: "6", canDouble: false), .hit)
    XCTAssertEqual(action("10 7", vs: "A"), .stand)
  }

  func testSoftTotals() {
    XCTAssertEqual(action("A 7", vs: "2"), .stand)
    XCTAssertEqual(action("A 7", vs: "4"), .double)
    XCTAssertEqual(action("A 7", vs: "9"), .hit)
    XCTAssertEqual(action("A 2 5", vs: "5", canDouble: false), .stand)  // soft 18, can't double
    XCTAssertEqual(action("A 6", vs: "3"), .double)
    XCTAssertEqual(action("A 6", vs: "7"), .hit)
    XCTAssertEqual(action("A 2", vs: "4"), .hit)
    XCTAssertEqual(action("A 2", vs: "5"), .double)
    XCTAssertEqual(action("A 8", vs: "6"), .stand)
  }

  func testPairs() {
    XCTAssertEqual(action("A A", vs: "10"), .split)
    XCTAssertEqual(action("8 8", vs: "A"), .split)
    XCTAssertEqual(action("K Q", vs: "6"), .stand)
    XCTAssertEqual(action("9 9", vs: "7"), .stand)
    XCTAssertEqual(action("9 9", vs: "8"), .split)
    XCTAssertEqual(action("5 5", vs: "6"), .double)
    XCTAssertEqual(action("4 4", vs: "5"), .split)
    XCTAssertEqual(action("4 4", vs: "4"), .hit)
    XCTAssertEqual(action("8 8", vs: "10", canSplit: false), .hit)
  }

  func testTotals() {
    XCTAssertEqual(BlackjackTotal(cards: cards("A A 9")), BlackjackTotal(cards: cards("A 10")))
    XCTAssertTrue(BlackjackTotal(cards: cards("A 6")).isSoft)
    XCTAssertFalse(BlackjackTotal(cards: cards("A 6 10")).isSoft)
    XCTAssertEqual(BlackjackTotal(cards: cards("A 6 10")).value, 17)
    XCTAssertTrue(BlackjackTotal(cards: cards("10 6 9")).isBust)
  }

  // MARK: - Rounds

  private func play(_ notation: String) -> CountQuizRound {
    var shoe = CountShoe(stacked: cards(notation))
    return CountQuizRound.play(shoe: &shoe)
  }

  private func countedCards(_ round: CountQuizRound, upTo kind: CountCheckpointKind? = nil) -> [CountCard] {
    var counted: [CountCard] = []
    for event in round.events {
      switch event {
      case .deal(let card, _, let faceUp) where faceUp: counted.append(card)
      case .revealHole(let card): counted.append(card)
      case .checkpoint(let k, _) where k == kind: return counted
      default: break
      }
    }
    return counted
  }

  func testInitialDealOrderAndHoleCardNotCountedAtFirstCheckpoint() {
    // P1 10, P2 9, dealer 5 (hole), P1 8, P2 7, dealer 6 (up). Both stand (18, 16 vs 6).
    // Dealer 11 draws 10 → 21.
    let round = play("10 9 5 8 7 6 10")
    XCTAssertEqual(
      Array(round.events.prefix(6)),
      [
        .deal(card("10"), to: .player(seat: 0, hand: 0), faceUp: true),
        .deal(card("9"), to: .player(seat: 1, hand: 0), faceUp: true),
        .deal(card("5"), to: .dealer, faceUp: false),
        .deal(card("8"), to: .player(seat: 0, hand: 0), faceUp: true),
        .deal(card("7"), to: .player(seat: 1, hand: 0), faceUp: true),
        .deal(card("6"), to: .dealer, faceUp: true),
      ])
    XCTAssertEqual(round.events[6], .checkpoint(.afterInitialDeal, cardsRemaining: 1))
    // 10(−1) 9(0) 8(0) 7(0) 6(+1) = 0; hole 5 not counted yet.
    XCTAssertEqual(HiLo.runningCount(of: countedCards(round, upTo: .afterInitialDeal)), 0)
    XCTAssertEqual(countedCards(round, upTo: .afterInitialDeal).count, 5)
    // After the round: + hole 5 (+1) + dealer 10 (−1) = +1.
    XCTAssertEqual(countedCards(round).count, 7)
    XCTAssertEqual(round.events.last, .checkpoint(.endOfRound, cardsRemaining: 0))
    XCTAssertTrue(round.events.contains(.outcomes([[.lose], [.lose]])))
  }

  func testDealerBlackjackEndsRoundBeforePlayersAct() {
    // Dealer A hole, K up.
    let round = play("10 5 A 6 5 K")
    XCTAssertFalse(round.events.contains { if case .action = $0 { return true }; return false })
    XCTAssertTrue(round.events.contains(.revealHole(card("A"))))
    XCTAssertTrue(round.events.contains(.outcomes([[.lose], [.lose]])))
  }

  func testPlayerBlackjackDoesNotAct() {
    // P1 A+K natural; P2 10+7 stands vs 10. Dealer 6+10 = 16, draws 5 → 21.
    let round = play("A 10 6 K 7 10 5")
    XCTAssertFalse(round.events.contains(.action(.stand, seat: 0, hand: 0)))
    XCTAssertTrue(round.events.contains(.action(.stand, seat: 1, hand: 0)))
    XCTAssertTrue(round.events.contains(.outcomes([[.blackjack], [.lose]])))
  }

  func testSplitAcesGetOneCardEach() {
    // P1 A A vs dealer 10 (6 in the hole); P2 10 10 stands. Split aces: 9, then K.
    let round = play("A 10 6 A 10 10 9 K 2")
    let p1Deals = round.events.compactMap { event -> (CountCard, Int)? in
      if case .deal(let c, .player(0, let hand), _) = event { return (c, hand) }
      return nil
    }
    XCTAssertTrue(round.events.contains(.split(seat: 0, hand: 0)))
    XCTAssertEqual(p1Deals.map(\.1), [0, 0, 0, 1])
    XCTAssertEqual(p1Deals.map(\.0.rank), [.ace, .ace, .nine, .king])
    // A+K after a split is 21, not blackjack. Dealer 6 10 2 = 18.
    XCTAssertTrue(round.events.contains(.outcomes([[.win, .win], [.win]])))
  }

  func testDealerSkipsDrawingWhenAllPlayersBust() {
    // P1 10 6 vs 10 hits → K bust. P2 10 5 hits → Q bust. Dealer 6 hole + 10 up: no draw.
    let round = play("10 10 6 6 5 10 K Q 9")
    XCTAssertTrue(round.events.contains(.revealHole(card("6"))))
    XCTAssertEqual(round.cards.count, 8)
    XCTAssertTrue(round.events.contains(.outcomes([[.bust], [.bust]])))
  }

  func testManyRandomRoundsAreConsistent() {
    var generator = SeededGenerator(seed: 2026)
    var shoe = CountShoe(deckCount: 6, using: &generator)
    var runningCount = 0
    for _ in 0..<500 {
      if shoe.needsReshuffle {
        shoe.shuffle(using: &generator)
        runningCount = 0
      }
      let round = CountQuizRound.play(shoe: &shoe)
      let counted = countedCards(round)
      // Every dealt card is counted by the end of the round (the hole card through its reveal).
      XCTAssertEqual(counted.count, round.cards.count)
      runningCount += HiLo.runningCount(of: counted)
      for event in round.events {
        if case .outcomes(let outcomes) = event {
          XCTAssertEqual(outcomes.count, 2)
          XCTAssertTrue(outcomes.allSatisfy { (1...CountQuizRound.maxHandsPerSeat).contains($0.count) })
        }
      }
    }
    // Remaining shoe + counted cards balance to zero.
    XCTAssertEqual(runningCount + HiLo.runningCount(of: shoe.cards), 0)
  }

  // MARK: - Choices and scheduling

  func testAnswerChoices() {
    var generator = SeededGenerator(seed: 1)
    for correct in -12...12 {
      for _ in 0..<20 {
        let choices = CountAnswerChoices.make(correct: correct, using: &generator)
        XCTAssertEqual(choices.count, 4)
        XCTAssertEqual(Set(choices).count, 4)
        XCTAssertTrue(choices.contains(correct))
        XCTAssertEqual(choices, choices.sorted())
        XCTAssertTrue(choices.allSatisfy { abs($0 - correct) <= 3 })
      }
    }
  }

  func testSchedulerAsksWithinGap() {
    var scheduler = CountCheckpointScheduler(gap: 2...4, generator: SeededGenerator(seed: 9))
    var since = 0
    var asked = 0
    for _ in 0..<200 {
      since += 1
      if scheduler.shouldAsk() {
        XCTAssertTrue((2...4).contains(since))
        since = 0
        asked += 1
      }
    }
    XCTAssertGreaterThan(asked, 40)
  }

  func testPileDrillPasses() {
    let passes = PileDrill.passes(from: CountShoe.freshDecks(1))
    XCTAssertEqual(passes.count, 18)
    XCTAssertTrue(passes.dropLast().allSatisfy { $0.count == 3 })
    XCTAssertEqual(passes.last?.count, 1)
  }

  // MARK: - Stats

  func testScorekeeperTracksStreaksAndAccuracy() {
    var keeper = CountTrainerScorekeeper(drill: .countQuiz, settings: CountTrainerSettings(), deckCount: 6)
    keeper.recordAnswer(kind: .running, correct: true, answerTime: 2)
    keeper.recordAnswer(kind: .trueCount, correct: true, answerTime: 2)
    keeper.recordAnswer(kind: .running, correct: true, answerTime: 2)
    keeper.recordAnswer(kind: .trueCount, correct: false, answerTime: 2)
    keeper.recordAnswer(kind: .running, correct: true, answerTime: 2)
    XCTAssertEqual(keeper.streak, 1)
    XCTAssertEqual(keeper.record.bestStreak, 3)
    XCTAssertEqual(keeper.record.runningCorrect, 3)
    XCTAssertEqual(keeper.record.trueAsked, 2)
    XCTAssertEqual(keeper.record.accuracy, 0.8, accuracy: 0.0001)
    XCTAssertEqual(keeper.record.averageAnswerTime, 2)
  }

  func testHistoryPersistsAndSkipsEmptySessions() {
    let defaults = UserDefaults(suiteName: "CountTrainerTests")!
    defaults.removePersistentDomain(forName: "CountTrainerTests")
    let history = CountTrainerHistory(defaults: defaults)
    let empty = CountTrainerScorekeeper(drill: .pileDrill, settings: CountTrainerSettings(), deckCount: 1)
    history.save(empty.record)
    XCTAssertTrue(history.all().isEmpty)

    var keeper = empty
    keeper.recordAnswer(kind: .running, correct: true, answerTime: 1)
    history.save(keeper.record)
    XCTAssertEqual(history.records(for: .pileDrill), [keeper.record])
    XCTAssertTrue(history.records(for: .countQuiz).isEmpty)
    defaults.removePersistentDomain(forName: "CountTrainerTests")
  }

  func testBeginnerDefaults() {
    let settings = CountTrainerSettings()
    XCTAssertFalse(settings.autoDeal, "Cards wait for a tap by default")
    XCTAssertTrue(settings.showCardValues)
    XCTAssertTrue(settings.showRunningCount)
    XCTAssertFalse(settings.askTrueCount)
    XCTAssertEqual(CountDrill.allCases, [.cardValues, .pileDrill, .countQuiz])
    XCTAssertEqual(CountDrill.countQuiz.level, 3)
  }

  func testCardValueExplanations() {
    XCTAssertEqual(CardValuesDrillViewController.explain(card("5")), "5 is a low card (2–6), so it's +1.")
    XCTAssertEqual(CardValuesDrillViewController.explain(card("8")), "8 is a middle card (7–9), so it's 0.")
    XCTAssertEqual(CardValuesDrillViewController.explain(card("K")), "K is a high card (10–A), so it's −1.")
  }

  func testSettingsRoundTrip() {
    let defaults = UserDefaults(suiteName: "CountTrainerSettingsTests")!
    defaults.removePersistentDomain(forName: "CountTrainerSettingsTests")
    XCTAssertEqual(CountTrainerSettings.load(from: defaults), CountTrainerSettings())
    var settings = CountTrainerSettings(quizDeckCount: 2, speed: .casino, answerTimerSeconds: 5)
    settings.autoDeal = true
    settings.showCardValues = false
    settings.showRunningCount = false
    settings.askTrueCount = true
    settings.save(to: defaults)
    XCTAssertEqual(CountTrainerSettings.load(from: defaults), settings)
    defaults.removePersistentDomain(forName: "CountTrainerSettingsTests")
  }
}
