//
//  CardValuesDrillViewController.swift
//  hardway-craps
//
//  Level 1 of the trainer: name the Hi-Lo value of what's dealt. It has its own steps:
//  one card, then two and three dealt one at a time, then four and six dealt into hands
//  of two so you learn to count a pair at a glance. Ten right in a row moves you up.
//

import UIKit

/// The steps inside the Card Values drill.
enum CardValuesStep: Int, CaseIterable {
  case one = 1
  case two
  case three
  case twoHands
  case threeHands

  var cardCount: Int {
    switch self {
    case .one: return 1
    case .two: return 2
    case .three: return 3
    case .twoHands: return 4
    case .threeHands: return 6
    }
  }

  /// Cards per hand; 1 means the cards are dealt as singles in one row.
  var handCount: Int {
    switch self {
    case .twoHands: return 2
    case .threeHands: return 3
    default: return 1
    }
  }

  var dealsHands: Bool { handCount > 1 }

  var title: String {
    switch self {
    case .one: return "1 Card"
    case .two: return "2 Cards"
    case .three: return "3 Cards"
    case .twoHands: return "4 Cards (2 Hands)"
    case .threeHands: return "6 Cards (3 Hands)"
    }
  }

  private static let key = "CountTrainerCardValuesStep"

  static var saved: CardValuesStep {
    get { CardValuesStep(rawValue: UserDefaults.standard.integer(forKey: key)) ?? .one }
    set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
  }
}

final class CardValuesDrillViewController: UIViewController {
  private static let streakToLevelUp = 10

  private let settings = CountTrainerSettings.load()
  private var scorekeeper: CountTrainerScorekeeper
  private var step = CardValuesStep.saved
  private var stepStreak = 0
  private var deck: [CountCard] = []
  private var dealt: [CountCard] = []
  private var hasSaved = false
  private var hasStarted = false
  private var generation = 0

  private let topBar = GameplayTopBar()
  private let instructionLabel = InstructionLabel()
  private let deckView = DeckView()
  private let contentGuide = UILayoutGuide()
  private let tableStack = UIStackView()
  private var rows: [UTHCardRowView] = []
  private var handLabels: [UILabel] = []
  private let resultLabel = makeCountHandLabel()
  private let explainButton = CountExplainButton()
  private let controls = CountTrainerControls()

  init() {
    scorekeeper = CountTrainerScorekeeper(drill: .cardValues, settings: settings, deckCount: 1)
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "Card Values"
    view.backgroundColor = HardwayColors.canvas
    setupViews()
    updateLevelMenu()
    buildTable()
    updateScore()
    deckView.setCardCount(52)
    deckView.setCountLabelVisible(false)
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    guard !hasStarted else { return }
    hasStarted = true
    deal()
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
    deckView.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      deckView.widthAnchor.constraint(equalToConstant: 80),
      deckView.heightAnchor.constraint(equalToConstant: 110),
    ])
    instructionLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    instructionLabel.setContentHuggingPriority(.defaultLow, for: .vertical)
    topBar.configure(leadingView: instructionLabel, trailingView: deckView)
    topBar.installConstraints(in: view)
    controls.install(in: view)

    tableStack.axis = .horizontal
    tableStack.alignment = .top
    tableStack.spacing = 24
    tableStack.translatesAutoresizingMaskIntoConstraints = false

    let resultRow = UIStackView(arrangedSubviews: [resultLabel, explainButton])
    resultRow.axis = .horizontal
    resultRow.spacing = 6
    resultRow.alignment = .center

    let content = UIStackView(arrangedSubviews: [tableStack, resultRow])
    content.axis = .vertical
    content.alignment = .center
    content.spacing = 20
    content.translatesAutoresizingMaskIntoConstraints = false

    view.addLayoutGuide(contentGuide)
    view.addSubview(content)
    explainButton.addTarget(self, action: #selector(explainTapped), for: .touchUpInside)
    NSLayoutConstraint.activate([
      contentGuide.topAnchor.constraint(equalTo: topBar.bottomAnchor, constant: 16),
      contentGuide.bottomAnchor.constraint(equalTo: controls.topAnchor, constant: -24),
      contentGuide.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
      contentGuide.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
      content.centerXAnchor.constraint(equalTo: contentGuide.centerXAnchor),
      content.centerYAnchor.constraint(equalTo: contentGuide.centerYAnchor),
      content.widthAnchor.constraint(lessThanOrEqualTo: contentGuide.widthAnchor),
      resultLabel.widthAnchor.constraint(lessThanOrEqualTo: contentGuide.widthAnchor, constant: -40),
    ])
  }

  private func updateLevelMenu() {
    let menu = UIMenu(
      title: "Cards at a time", options: .singleSelection,
      children: CardValuesStep.allCases.map { option in
        UIAction(title: option.title, state: option == step ? .on : .off) { [weak self] _ in
          self?.changeStep(to: option, announce: false)
        }
      })
    let item = UIBarButtonItem(title: step.title, menu: menu)
    item.accessibilityIdentifier = "cardValues.level"
    navigationItem.rightBarButtonItem = item
  }

  /// Card size: bigger when there are fewer cards, like UTH's hole cards vs. its board.
  private var cardWidth: CGFloat {
    let available = max(200, view.bounds.width - 32)
    let regular = view.layoutMetrics.usesRegularMetrics
    switch step {
    case .one: return regular ? 140 : 110
    case .two: return regular ? 120 : 96
    case .three: return regular ? 104 : 84
    case .twoHands: return min(regular ? 96 : 72, (available - 24 - 16) / 4)
    case .threeHands: return min(regular ? 84 : 66, (available - 48 - 24) / 6)
    }
  }

  private func buildTable() {
    tableStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
    rows = []
    handLabels = []
    let width = cardWidth
    if step.dealsHands {
      for _ in 0..<step.handCount {
        let row = UTHCardRowView(slotCount: 2)
        row.cardWidth = width
        let label = makeCountHandLabel()
        let hand = UIStackView(arrangedSubviews: [row, label])
        hand.axis = .vertical
        hand.alignment = .center
        hand.spacing = 6
        rows.append(row)
        handLabels.append(label)
        tableStack.addArrangedSubview(hand)
      }
    } else {
      let row = UTHCardRowView(slotCount: step.cardCount)
      row.cardWidth = width
      row.spacing = 10
      rows.append(row)
      tableStack.addArrangedSubview(row)
    }
    view.layoutIfNeeded()
  }

  private func changeStep(to newStep: CardValuesStep, announce: Bool) {
    guard newStep != step else { return }
    step = newStep
    CardValuesStep.saved = newStep
    stepStreak = 0
    updateLevelMenu()
    generation += 1
    rows.forEach { $0.clear() }
    buildTable()
    if announce {
      instructionLabel.showMessage("Level up! Now \(newStep.title.lowercased()).", shouldFade: false)
      let token = generation
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in
        guard let self, self.generation == token else { return }
        self.deal()
      }
    } else {
      deal()
    }
  }

  // MARK: - Dealing

  private func updateScore() {
    let record = scorekeeper.record
    controls.setScore(correct: record.correct, asked: record.asked, streak: scorekeeper.streak)
  }

  private func drawCard() -> CountCard {
    if deck.isEmpty {
      deck = CountShoe.freshDecks(1).shuffled()
      deckView.setCardCount(52, animated: true)
    }
    deckView.drawCard()
    return deck.removeFirst()
  }

  private func after(_ delay: TimeInterval, _ work: @escaping () -> Void) {
    let token = generation
    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
      guard let self, self.generation == token else { return }
      work()
    }
  }

  private func deal() {
    generation += 1
    resultLabel.text = " "
    explainButton.setVisible(false)
    handLabels.forEach { $0.text = " " }
    controls.hideActions()
    dealt = (0..<step.cardCount).map { _ in drawCard() }

    // Singles go left to right; hands get one card each, then a second (like Blackjack).
    var order: [(row: UTHCardRowView, slot: Int, card: CountCard)] = []
    if step.dealsHands {
      for pass in 0..<2 {
        for hand in 0..<step.handCount {
          order.append((rows[hand], pass, dealt[hand * 2 + pass]))
        }
      }
    } else {
      for (slot, card) in dealt.enumerated() { order.append((rows[0], slot, card)) }
    }

    let quick = step == .one
    let stagger: TimeInterval = quick ? 0 : 0.3
    let duration: TimeInterval = quick ? 0.25 : 0.35
    let origin = view.convert(deckView.deckCenter, from: deckView)
    for (index, item) in order.enumerated() {
      after(stagger * Double(index)) {
        item.row.deal(
          UTHCard(rank: item.card.rank, suit: item.card.suit), toSlot: item.slot,
          from: origin, in: self.view, faceDown: false, duration: duration)
      }
    }
    after(stagger * Double(max(0, order.count - 1)) + duration) { self.ask() }
  }

  private func ask() {
    let correct = HiLo.runningCount(of: dealt)
    let choices: [Int]
    if step == .one {
      choices = [-1, 0, 1]
      instructionLabel.showMessage("What's this card worth?", shouldFade: false)
    } else {
      choices = CountAnswerChoices.make(correct: correct, within: -step.cardCount...step.cardCount)
      instructionLabel.showMessage(
        step.dealsHands ? "Count each hand, then add them up." : "What do these cards add up to?",
        shouldFade: false)
    }
    controls.showChoices(choices, timerSeconds: settings.answerTimerSeconds) { [weak self] choice, time in
      self?.answered(choice, correct: correct, time: time)
    }
  }

  private func answered(_ choice: Int?, correct: Int, time: TimeInterval) {
    let isCorrect = choice == correct
    scorekeeper.recordAnswer(kind: .running, correct: isCorrect, answerTime: time)
    stepStreak = isCorrect ? stepStreak + 1 : 0
    updateScore()
    controls.markResult(chosen: choice, correct: correct)

    // Show the working: each hand's value, then the total.
    if step.dealsHands {
      for (hand, label) in handLabels.enumerated() {
        label.text = HiLo.format(HiLo.runningCount(of: dealt[(hand * 2)..<(hand * 2 + 2)]))
      }
      let parts = handLabels.map { $0.text ?? "" }
      resultLabel.text = parts.joined(separator: "  +  ") + "  =  " + HiLo.format(correct)
    } else if step == .one {
      resultLabel.text = Self.explain(dealt[0])
    } else {
      resultLabel.text =
        dealt.map { "\($0.rank.rawValue) \(HiLo.format($0.hiLoValue))" }.joined(separator: "  ·  ")
        + "  =  " + HiLo.format(correct)
    }

    if isCorrect {
      instructionLabel.showMessage("Correct! \(HiLo.format(correct))", shouldFade: false)
      if stepStreak >= Self.streakToLevelUp, let next = CardValuesStep(rawValue: step.rawValue + 1) {
        after(1.0) { self.clearTable { self.changeStep(to: next, announce: true) } }
      } else {
        after(step == .one ? 0.7 : 1.1) { self.clearTable { self.deal() } }
      }
    } else {
      instructionLabel.showMessage(
        choice == nil ? "Time's up: it's \(HiLo.format(correct))" : "Not quite: it's \(HiLo.format(correct))",
        shouldFade: false)
      explainButton.setVisible(step != .one)
      after(0.6) {
        self.controls.show([
          .init(title: "Next", id: "countTrainer.continue") { [weak self] in
            self?.clearTable { self?.deal() }
          }
        ])
      }
    }
  }

  private func clearTable(completion: @escaping () -> Void) {
    let target = CGPoint(x: -100, y: -100)
    var remaining = rows.count
    for row in rows {
      row.clear(toward: target, in: view) {
        remaining -= 1
        if remaining == 0 { completion() }
      }
    }
  }

  @objc private func explainTapped() {
    HapticsHelper.lightHaptic()
    let entries = dealt.enumerated().map { index, card in
      CountBreakdownEntry(
        card: card, place: step.dealsHands ? "Hand \(index / 2 + 1)" : "Card \(index + 1)")
    }
    CountBreakdownViewController.present(from: self, entries: entries, startCount: 0)
  }

  static func explain(_ card: CountCard) -> String {
    switch card.hiLoValue {
    case 1: return "\(card.rank.rawValue) is a low card (2–6), so it's +1."
    case 0: return "\(card.rank.rawValue) is a middle card (7–9), so it's 0."
    default: return "\(card.rank.rawValue) is a high card (10–A), so it's −1."
    }
  }
}
