//
//  CountQuizViewController.swift
//  hardway-craps
//
//  Count Quiz: two basic-strategy bots and a dealer play from a shoe, using the same table
//  pieces and pacing as Blackjack. You tap Deal for each round. At random checkpoints
//  (after the deal, or after the round) play stops for the running count, then the true
//  count read off the discard tray.
//

import UIKit

final class CountQuizViewController: UIViewController {
  private let settings = CountTrainerSettings.load()
  private var shoe: CountShoe
  private var scheduler = CountCheckpointScheduler(gap: 2...4)
  private var choiceGenerator = SeededGenerator(seed: UInt64.random(in: 1...UInt64.max))
  private var scorekeeper: CountTrainerScorekeeper

  private var runningCount = 0
  private var countAtLastCheck = 0
  private var cardsSinceCheck: [CountBreakdownEntry] = []
  private var cardsInTray = 0
  private var round: CountQuizRound?
  private var eventIndex = 0
  private var activeHand: CompactPlayerHandView?

  /// Bumped to cancel delayed work (when the screen closes).
  private var generation = 0
  private var isPaused = false
  private var pendingStep = false
  private var hasSaved = false

  private static let seatCount = 2
  private static let baseBet = 10

  private let tableArea = UIView()
  private let topBar = GameplayTopBar()
  private let instructionLabel = InstructionLabel()
  private let deckView = DeckView()
  private let trayView = DiscardTrayView()
  private let dealerHandView = DealerHandView()
  private let handsScrollView = UIScrollView()
  private let handsStack = UIStackView()
  /// Hands per seat; a seat gets more after a split.
  private var seatHands: [[CompactPlayerHandView]] = []
  private let controls = CountTrainerControls()
  /// Between the dealer and the players, in UTH's hand-label style: the running count
  /// (training wheels) while dealing, the working after a miss.
  private let statusLabel = makeCountHandLabel()
  private let explainButton = CountExplainButton()
  private var breakdownEntries: [CountBreakdownEntry] = []
  private var breakdownStart = 0
  private var hasShownTapHint = false

  init() {
    shoe = CountShoe(deckCount: settings.quizDeckCount)
    scorekeeper = CountTrainerScorekeeper(drill: .countQuiz, settings: settings, deckCount: settings.quizDeckCount)
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "Count Quiz"
    view.backgroundColor = HardwayColors.canvas
    setupViews()
    trayView.deckCount = settings.quizDeckCount
    deckView.setCardCount(shoe.totalCards)
    deckView.setCountLabelVisible(false)
    resetSeats()
    updateScore()
    updateStatus()
    showDealButton(message: "Tap Deal. Count every card as it turns face up.")
  }

  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    if isMovingFromParent || isBeingDismissed || navigationController?.isBeingDismissed == true {
      generation += 1
      guard !hasSaved else { return }
      hasSaved = true
      CountTrainerHistory.shared.save(scorekeeper.record)
    }
  }

  // MARK: - Layout

  private func setupViews() {
    tableArea.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(tableArea)
    controls.install(in: view)
    explainButton.addTarget(self, action: #selector(explainTapped), for: .touchUpInside)

    // Top bar: instructions on the left; the discard tray beside the shoe on the right.
    trayView.translatesAutoresizingMaskIntoConstraints = false
    deckView.translatesAutoresizingMaskIntoConstraints = false
    let trailing = UIStackView(arrangedSubviews: [trayView, deckView])
    trailing.axis = .horizontal
    trailing.spacing = 12
    trailing.alignment = .top
    NSLayoutConstraint.activate([
      trayView.widthAnchor.constraint(equalToConstant: 34),
      trayView.heightAnchor.constraint(equalToConstant: 110),
      deckView.widthAnchor.constraint(equalToConstant: 80),
      deckView.heightAnchor.constraint(equalToConstant: 110),
    ])
    instructionLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    instructionLabel.setContentHuggingPriority(.defaultLow, for: .vertical)
    topBar.configure(leadingView: instructionLabel, trailingView: trailing)

    dealerHandView.translatesAutoresizingMaskIntoConstraints = false
    dealerHandView.isUserInteractionEnabled = false

    handsScrollView.translatesAutoresizingMaskIntoConstraints = false
    handsScrollView.showsHorizontalScrollIndicator = false
    handsScrollView.clipsToBounds = false
    handsStack.translatesAutoresizingMaskIntoConstraints = false
    handsStack.axis = .horizontal
    handsStack.alignment = .bottom
    handsStack.spacing = 16
    handsScrollView.addSubview(handsStack)

    let statusRow = UIStackView(arrangedSubviews: [statusLabel, explainButton])
    statusRow.axis = .horizontal
    statusRow.spacing = 6
    statusRow.alignment = .center
    statusRow.translatesAutoresizingMaskIntoConstraints = false
    for v in [topBar, dealerHandView, handsScrollView, statusRow] as [UIView] {
      tableArea.addSubview(v)
    }
    tableArea.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tableTapped)))

    let content = handsScrollView.contentLayoutGuide
    let frame = handsScrollView.frameLayoutGuide
    let centered = handsStack.centerXAnchor.constraint(equalTo: content.centerXAnchor)
    let safe = view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      tableArea.topAnchor.constraint(equalTo: safe.topAnchor),
      tableArea.leadingAnchor.constraint(equalTo: safe.leadingAnchor),

      topBar.topAnchor.constraint(equalTo: tableArea.topAnchor, constant: 12),
      topBar.leadingAnchor.constraint(equalTo: tableArea.leadingAnchor, constant: 16),
      topBar.trailingAnchor.constraint(equalTo: tableArea.trailingAnchor, constant: -16),

      dealerHandView.centerXAnchor.constraint(equalTo: tableArea.centerXAnchor),
      dealerHandView.topAnchor.constraint(equalTo: topBar.bottomAnchor, constant: 8),

      statusRow.centerXAnchor.constraint(equalTo: tableArea.centerXAnchor),
      statusRow.bottomAnchor.constraint(equalTo: handsScrollView.topAnchor, constant: -16),
      statusRow.topAnchor.constraint(greaterThanOrEqualTo: dealerHandView.bottomAnchor, constant: 8),
      statusLabel.widthAnchor.constraint(lessThanOrEqualTo: tableArea.widthAnchor, constant: -72),

      handsScrollView.leadingAnchor.constraint(equalTo: tableArea.leadingAnchor),
      handsScrollView.trailingAnchor.constraint(equalTo: tableArea.trailingAnchor),
      handsScrollView.bottomAnchor.constraint(equalTo: tableArea.bottomAnchor),
      handsScrollView.topAnchor.constraint(greaterThanOrEqualTo: dealerHandView.bottomAnchor, constant: 8),
      frame.heightAnchor.constraint(equalTo: handsStack.heightAnchor),

      handsStack.topAnchor.constraint(equalTo: content.topAnchor),
      handsStack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
      handsStack.leadingAnchor.constraint(greaterThanOrEqualTo: content.leadingAnchor, constant: 16),
      handsStack.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -16),
      content.widthAnchor.constraint(greaterThanOrEqualTo: frame.widthAnchor),
      content.widthAnchor.constraint(equalTo: handsStack.widthAnchor, constant: 32).withPriority(.defaultHigh),
      centered,
    ])

    NSLayoutConstraint.activate([
      tableArea.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
      // Like UTH's bet spots: the players sit just above the bottom controls.
      tableArea.bottomAnchor.constraint(equalTo: controls.topAnchor, constant: -24),
    ])
  }

  private func makeHand(seat: Int) -> CompactPlayerHandView {
    let hand = CompactPlayerHandView()
    hand.translatesAutoresizingMaskIntoConstraints = false
    hand.isUserInteractionEnabled = false
    hand.betControl.betAmount = Self.baseBet
    hand.configureTableSpot(title: "Player \(seat + 1)")
    return hand
  }

  /// One empty hand per seat.
  private func resetSeats() {
    handsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
    seatHands = (0..<Self.seatCount).map { [makeHand(seat: $0)] }
    seatHands.flatMap { $0 }.forEach { handsStack.addArrangedSubview($0) }
    activeHand = nil
  }

  private func updateCaptions(seat: Int) {
    let hands = seatHands[seat]
    for (index, hand) in hands.enumerated() {
      let title = hands.count > 1 ? "Player \(seat + 1) · \(index + 1)" : "Player \(seat + 1)"
      hand.configureTableSpot(title: title)
    }
  }

  // MARK: - Pause

  /// While cards deal by themselves, Pause sits in the action corner.
  private func showAutoControls() {
    controls.show([
      .init(title: isPaused ? "Resume" : "Pause", id: "countTrainer.pause") { [weak self] in self?.togglePause() }
    ])
  }

  private func togglePause() {
    isPaused.toggle()
    controls.setTitle(isPaused ? "Resume" : "Pause", forActionAt: 0)
    if isPaused {
      instructionLabel.showMessage("Paused. Take your time.", shouldFade: false)
    } else if pendingStep {
      pendingStep = false
      step()
    }
  }

  private func updateScore() {
    let record = scorekeeper.record
    controls.setScore(correct: record.correct, asked: record.asked, streak: scorekeeper.streak)
  }

  /// The running count line (training wheels), or nothing.
  private func updateStatus() {
    explainButton.setVisible(false)
    statusLabel.text = settings.showRunningCount ? "Running count \(HiLo.format(runningCount))" : " "
  }

  @objc private func explainTapped() {
    HapticsHelper.lightHaptic()
    CountBreakdownViewController.present(from: self, entries: breakdownEntries, startCount: breakdownStart)
  }

  // MARK: - Timing

  /// Blackjack's pacing scaled by the speed setting.
  private func t(_ seconds: TimeInterval) -> TimeInterval {
    seconds * settings.speed.durationScale
  }

  private func after(_ delay: TimeInterval, _ work: @escaping () -> Void) {
    let token = generation
    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
      guard let self, self.generation == token else { return }
      work()
    }
  }

  private var deckOrigin: CGPoint {
    view.convert(deckView.deckCenter, from: deckView)
  }

  // MARK: - Rounds

  private func showDealButton(message: String) {
    instructionLabel.showMessage(message, shouldFade: false)
    controls.show([.init(title: "Deal", id: "countTrainer.deal") { [weak self] in self?.startRound() }])
  }

  private func startRound() {
    if settings.autoDeal { showAutoControls() } else { controls.hideActions() }
    if shoe.needsReshuffle {
      shoe.shuffle()
      runningCount = 0
      countAtLastCheck = 0
      cardsSinceCheck = []
      cardsInTray = 0
      trayView.setCards(0, animated: true)
      updateStatus()
      scheduler.reset()
      deckView.setCardCount(shoe.totalCards, animated: true)
      instructionLabel.showMessage("New shoe. The count starts over at 0.", shouldFade: false)
      after(2.0) { self.beginRound() }
    } else {
      beginRound()
    }
  }

  private func beginRound() {
    resetSeats()
    round = CountQuizRound.play(seats: Self.seatCount, shoe: &shoe)
    eventIndex = 0
    instructionLabel.showMessage("Dealing cards...", shouldFade: false)
    step()
  }

  private func count(_ card: CountCard, place: String) {
    runningCount += card.hiLoValue
    cardsSinceCheck.append(CountBreakdownEntry(card: card, place: place))
    after(0.3) { self.updateStatus() }
  }

  /// Training wheels: pops the card's value onto it once it has landed.
  private func tagCard(_ card: CountCard, frame: @escaping () -> CGRect?) {
    guard settings.showCardValues else { return }
    after(0.35) {
      guard let rect = frame() else { return }
      CountValueTag.show(card.hiLoValue, over: rect, in: self.view, duration: self.settings.autoDeal ? self.t(1.0) : 1.6)
    }
  }

  /// After a counted card: keep dealing on a timer, or wait for Next Card.
  private func continueAfterCard(autoDelay: TimeInterval) {
    if settings.autoDeal {
      after(t(autoDelay)) { self.step() }
      return
    }
    after(0.4) {
      if !self.hasShownTapHint {
        self.hasShownTapHint = true
        self.instructionLabel.showMessage("Tap Next Card (or the table) when you're ready.", shouldFade: false)
      }
      self.controls.show([.init(title: "Next Card", id: "countTrainer.deal") { [weak self] in self?.step() }])
    }
  }

  @objc private func tableTapped() {
    // Tapping the table presses Deal / Next Card (not Pause).
    if !settings.autoDeal || round == nil || eventIndex >= (round?.events.count ?? 0) {
      controls.triggerSingleAction()
    }
  }

  private func place(for target: CountQuizTarget) -> String {
    switch target {
    case .dealer: return "Dealer"
    case .player(let seat, let hand):
      return seatHands[seat].count > 1 ? "Player \(seat + 1), hand \(hand + 1)" : "Player \(seat + 1)"
    }
  }

  private func setActive(_ hand: CompactPlayerHandView?) {
    guard hand !== activeHand else { return }
    activeHand?.setActive(false)
    activeHand = hand
    hand?.setActive(true)
    if let hand {
      let frame = hand.convert(hand.bounds, to: handsScrollView)
      handsScrollView.scrollRectToVisible(frame.insetBy(dx: -16, dy: 0), animated: true)
    }
  }

  private func step() {
    guard !isPaused else {
      pendingStep = true
      return
    }
    guard let round, eventIndex < round.events.count else {
      showDealButton(message: "Tap Deal for the next round.")
      return
    }
    let event = round.events[eventIndex]
    eventIndex += 1
    let isInitialDeal = !round.events[..<eventIndex].contains {
      if case .checkpoint(.afterInitialDeal, _) = $0 { return true }
      return false
    }

    switch event {
    case .deal(let card, let target, let faceUp):
      let bjCard = BlackjackHandView.Card(rank: card.rank, suit: card.suit)
      deckView.drawCard()
      switch target {
      case .dealer:
        dealerHandView.dealCard(bjCard, from: deckOrigin, in: view)
        let index = dealerHandView.currentCards.count - 1
        if faceUp {
          tagCard(card) { [weak self] in
            guard let self else { return nil }
            return self.dealerHandView.getCardViewFrame(at: index, in: self.view)
          }
        }
      case .player(let seat, let hand):
        let handView = seatHands[seat][hand]
        handView.dealCard(bjCard, from: deckOrigin, in: view)
        let index = handView.currentCards.count - 1
        tagCard(card) { [weak self, weak handView] in
          guard let self, let handView else { return nil }
          return handView.getCardViewFrame(at: index, in: self.view)
        }
      }
      if faceUp {
        count(card, place: place(for: target))
        continueAfterCard(autoDelay: isInitialDeal ? 0.35 : 0.7)
      } else {
        after(t(0.35)) { self.step() }
      }

    case .action(let action, let seat, let hand):
      let handView = seatHands[seat][hand]
      if activeHand !== handView {
        setActive(handView)
        instructionLabel.showMessage("Player \(seat + 1)'s turn", shouldFade: false)
      }
      let callout: String
      switch action {
      case .hit: callout = "Hit"
      case .stand: callout = "Stand"
      case .double:
        callout = "Double!"
        handView.betControl.setBetAmount(Self.baseBet * 2, animated: true)
      case .split: callout = "Split!"
      }
      handView.broadcastAction(callout)
      after(t(0.8)) { self.step() }

    case .split(let seat, let hand):
      split(seat: seat, hand: hand)
      after(t(0.6)) { self.step() }

    case .revealHole(let card):
      setActive(nil)
      instructionLabel.showMessage("Dealer reveals the hole card", shouldFade: false)
      dealerHandView.revealHoleCard(animated: true)
      count(card, place: "Dealer (hole card)")
      tagCard(card) { [weak self] in
        guard let self else { return nil }
        return self.dealerHandView.getCardViewFrame(at: 0, in: self.view)
      }
      continueAfterCard(autoDelay: 0.9)

    case .outcomes(let outcomes):
      instructionLabel.showMessage(dealerSummary, shouldFade: false)
      for (seat, seatOutcomes) in outcomes.enumerated() {
        for (hand, outcome) in seatOutcomes.enumerated() {
          seatHands[seat][hand].broadcastAction(Self.title(for: outcome))
        }
      }
      after(t(1.6)) { self.step() }

    case .checkpoint(let kind, _):
      if kind == .endOfRound {
        discardTable { self.checkpoint(kind) }
      } else {
        after(t(0.4)) { self.checkpoint(kind) }
      }
    }
  }

  private var dealerSummary: String {
    let cards = dealerHandView.currentCards.map { CountCard(rank: $0.rank, suit: $0.suit) }
    let total = BlackjackTotal(cards: cards)
    if total.isBust { return "Dealer busts with \(total.value)" }
    if cards.count == 2 && total.value == 21 { return "Dealer has blackjack" }
    return "Dealer has \(total.value)"
  }

  private func split(seat: Int, hand: Int) {
    let source = seatHands[seat][hand]
    let cards = source.currentCards
    guard cards.count == 2 else { return }
    let newHand = makeHand(seat: seat)
    seatHands[seat].insert(newHand, at: hand + 1)
    let stackIndex = (handsStack.arrangedSubviews.firstIndex(of: source) ?? 0) + 1
    newHand.alpha = 0
    handsStack.insertArrangedSubview(newHand, at: stackIndex)
    source.setCardsWithoutAnimation([cards[0]])
    newHand.setCardsWithoutAnimation([cards[1]])
    updateCaptions(seat: seat)
    UIView.animate(withDuration: t(0.35)) {
      newHand.alpha = 1
      self.handsScrollView.layoutIfNeeded()
    }
    setActive(nil)
    setActive(source)
  }

  /// Sweeps every card into the discard tray, as Blackjack clears the table.
  private func discardTable(completion: @escaping () -> Void) {
    setActive(nil)
    let target = view.convert(CGPoint(x: trayView.bounds.midX, y: trayView.bounds.minY), from: trayView)
    let hands = seatHands.flatMap { $0 }.filter { !$0.currentCards.isEmpty }
    var remaining = hands.count + (dealerHandView.currentCards.isEmpty ? 0 : 1)
    let dealt = round?.cards.count ?? 0
    let finish = {
      self.cardsInTray += dealt
      self.trayView.setCards(self.cardsInTray, animated: true)
      self.after(self.t(0.4)) { completion() }
    }
    guard remaining > 0 else {
      finish()
      return
    }
    let token = generation
    func done() {
      remaining -= 1
      if remaining == 0, generation == token { finish() }
    }
    if !dealerHandView.currentCards.isEmpty {
      dealerHandView.discardCards(to: target, in: view, completion: done)
    }
    for hand in hands { hand.discardCards(to: target, in: view, completion: done) }
  }

  // MARK: - Questions

  private func checkpoint(_ kind: CountCheckpointKind) {
    guard scheduler.shouldAsk() else {
      step()
      return
    }
    askRunningCount(kind)
  }

  private func askRunningCount(_ kind: CountCheckpointKind) {
    let correct = runningCount
    let choices = CountAnswerChoices.make(correct: correct, using: &choiceGenerator)
    statusLabel.text = " "
    instructionLabel.showMessage(
      kind == .afterInitialDeal
        ? "What's the running count? (The face-down card doesn't count yet.)"
        : "Round over. What's the running count?",
      shouldFade: false)
    controls.showChoices(choices, timerSeconds: settings.answerTimerSeconds) { [weak self] choice, time in
      guard let self else { return }
      let isCorrect = choice == correct
      self.scorekeeper.recordAnswer(kind: .running, correct: isCorrect, answerTime: time)
      self.updateScore()
      self.controls.markResult(chosen: choice, correct: correct)
      self.breakdownEntries = self.cardsSinceCheck
      self.breakdownStart = self.countAtLastCheck
      let next = { [weak self] in
        guard let self else { return }
        if self.settings.askTrueCount {
          self.askTrueCount(runningCount: correct)
        } else {
          self.finishCheckpoint()
        }
      }
      if isCorrect {
        self.instructionLabel.showMessage("Correct! \(HiLo.format(correct))", shouldFade: false)
        self.after(1.0) { next() }
      } else {
        let since = correct - self.countAtLastCheck
        let n = self.cardsSinceCheck.count
        self.instructionLabel.showMessage(
          choice == nil ? "Time's up: it's \(HiLo.format(correct))" : "Not quite: it's \(HiLo.format(correct))",
          shouldFade: false)
        self.statusLabel.text =
          "\(HiLo.format(self.countAtLastCheck)) at the last check, \(HiLo.format(since)) from \(n) card\(n == 1 ? "" : "s") since"
        self.explainButton.setVisible(true)
        self.after(0.6) { self.controls.show([.init(title: "Next", id: "countTrainer.continue") { next() }]) }
      }
    }
  }

  private func askTrueCount(runningCount rc: Int) {
    let decks = HiLo.decksRemaining(cardsRemaining: shoe.totalCards - cardsInTray)
    let correct = HiLo.trueCount(runningCount: rc, decksRemaining: decks)
    let choices = CountAnswerChoices.make(correct: correct, using: &choiceGenerator)
    explainButton.setVisible(false)
    statusLabel.text = "Running count \(HiLo.format(rc)) ÷ decks left in the shoe"
    instructionLabel.showMessage("What's the true count? Read the discard tray.", shouldFade: false)
    controls.showChoices(choices, timerSeconds: settings.answerTimerSeconds) { [weak self] choice, time in
      guard let self else { return }
      let isCorrect = choice == correct
      self.scorekeeper.recordAnswer(kind: .trueCount, correct: isCorrect, answerTime: time)
      self.updateScore()
      self.controls.markResult(chosen: choice, correct: correct)
      self.instructionLabel.showMessage(
        isCorrect ? "Correct! \(HiLo.format(correct))" : "Not quite: it's \(HiLo.format(correct))", shouldFade: false)
      self.statusLabel.text =
        "\(HiLo.format(rc)) ÷ \(HiLo.formatDecks(decks)) decks = \(Self.formatDecimal(Double(rc) / decks)), rounded toward 0"
      if isCorrect {
        self.after(1.8) { self.finishCheckpoint() }
      } else {
        self.after(0.6) {
          self.controls.show([.init(title: "Next", id: "countTrainer.continue") { [weak self] in self?.finishCheckpoint() }])
        }
      }
    }
  }

  private func finishCheckpoint() {
    countAtLastCheck = runningCount
    cardsSinceCheck = []
    updateStatus()
    if let round, eventIndex < round.events.count {
      if settings.autoDeal { showAutoControls() } else { controls.hideActions() }
      instructionLabel.showMessage("Keep counting.", shouldFade: false)
      after(t(0.5)) { self.step() }
    } else {
      step()
    }
  }

  // MARK: - Text

  static func formatDecimal(_ value: Double) -> String {
    let text = String(format: "%.1f", abs(value))
    if value > 0.0001 { return "+" + text }
    if value < -0.0001 { return "−" + text }
    return "0"
  }

  private static func title(for outcome: CountHandOutcome) -> String {
    switch outcome {
    case .blackjack: return "Blackjack!"
    case .win: return "Win"
    case .lose: return "Lose"
    case .push: return "Push"
    case .bust: return "Bust"
    }
  }
}

private extension NSLayoutConstraint {
  func withPriority(_ priority: UILayoutPriority) -> NSLayoutConstraint {
    self.priority = priority
    return self
  }
}
