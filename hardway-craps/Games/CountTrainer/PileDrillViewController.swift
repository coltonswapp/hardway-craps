//
//  PileDrillViewController.swift
//  hardway-craps
//
//  Pile Drill: one deck dealt face up, one card onto each of three piles per deal.
//  Play stops at random for the running count, and always after the last card.
//  Pause and Reveal Count sit where the games put their action buttons.
//

import UIKit

/// A face-up pile in a UTH-style card outline: each new card lands on top, slightly askew.
final class CountPileView: UIView {
  private var cardViews: [PlayingCardView] = []
  private let outline = UIView()
  private static let visibleDepth = 4
  var cardWidth: CGFloat = 80 {
    didSet { invalidateIntrinsicContentSize() }
  }

  var cardFrame: CGRect {
    CGRect(x: 0, y: 0, width: cardWidth, height: cardWidth / CountCardFactory.aspect)
  }

  override var intrinsicContentSize: CGSize { cardFrame.size }

  override init(frame: CGRect) {
    super.init(frame: frame)
    outline.layer.cornerRadius = 8
    outline.layer.borderWidth = 1.5
    outline.isUserInteractionEnabled = false
    addSubview(outline)
    updateOutline()
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  private func updateOutline() {
    outline.layer.borderColor = HardwayColors.label.withAlphaComponent(0.12).cgColor
  }

  override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
    super.traitCollectionDidChange(previousTraitCollection)
    updateOutline()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    outline.frame = cardFrame
    for card in cardViews {
      let transform = card.transform
      card.transform = .identity
      card.frame = cardFrame
      CountCardFactory.fit(card, height: cardFrame.height)
      card.transform = transform
    }
  }

  /// Deals a card onto the pile, flying in from `origin` with UTH's spring.
  func add(_ card: CountCard, from origin: CGPoint, in container: UIView, duration: TimeInterval) {
    let view = CountCardFactory.make(card, faceUp: true)
    addSubview(view)
    cardViews.append(view)
    view.frame = cardFrame
    CountCardFactory.fit(view, height: cardFrame.height)
    view.layoutIfNeeded()

    let local = convert(origin, from: container)
    let angle = CGFloat.random(in: -0.06...0.06)
    let nudge = CGPoint(x: CGFloat.random(in: -3...3), y: CGFloat.random(in: -3...3))
    view.transform = CGAffineTransform(translationX: local.x - cardFrame.midX, y: local.y - cardFrame.midY)
      .scaledBy(x: 0.6, y: 0.6)
      .rotated(by: .pi / 10)
    UIView.animate(
      withDuration: duration, delay: 0, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.4,
      options: [.curveEaseOut]
    ) {
      view.transform = CGAffineTransform(translationX: nudge.x, y: nudge.y).rotated(by: angle)
    } completion: { _ in
      // Only the top few cards can be seen; drop the rest.
      while self.cardViews.count > Self.visibleDepth {
        self.cardViews.removeFirst().removeFromSuperview()
      }
    }
  }

  func clear(toward point: CGPoint, in container: UIView) {
    let views = cardViews
    cardViews.removeAll()
    let local = convert(point, from: container)
    UIView.animate(withDuration: 0.3, delay: 0, options: [.curveEaseIn]) {
      for view in views {
        view.center = local
        view.alpha = 0
      }
    } completion: { _ in
      views.forEach { $0.removeFromSuperview() }
    }
  }
}

final class PileDrillViewController: UIViewController {
  private let settings = CountTrainerSettings.load()
  private var scheduler = CountCheckpointScheduler(gap: 3...6)
  private var choiceGenerator = SeededGenerator(seed: UInt64.random(in: 1...UInt64.max))
  private var scorekeeper: CountTrainerScorekeeper

  private var passes: [[CountCard]] = []
  private var passIndex = 0
  private var runningCount = 0
  private var countAtLastCheck = 0
  private var cardsSinceCheck: [CountBreakdownEntry] = []
  private var breakdownEntries: [CountBreakdownEntry] = []
  private var breakdownStart = 0

  private var generation = 0
  private var isPaused = false
  private var pendingDeal = false
  private var hasSaved = false

  private let topBar = GameplayTopBar()
  private let instructionLabel = InstructionLabel()
  private let deckView = DeckView()
  private let contentGuide = UILayoutGuide()
  private let pilesStack = UIStackView()
  private let piles = [CountPileView(), CountPileView(), CountPileView()]
  private let progressLabel = makeCountHandLabel()
  private let resultLabel = makeCountHandLabel()
  private let explainButton = CountExplainButton()
  private let controls = CountTrainerControls()

  init() {
    scorekeeper = CountTrainerScorekeeper(drill: .pileDrill, settings: settings, deckCount: 1)
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "Pile Drill"
    view.backgroundColor = HardwayColors.canvas
    setupViews()
    deckView.setCardCount(52)
    deckView.setCountLabelVisible(false)
    updateScore()
    instructionLabel.showMessage("Tap Start. Keep a running count as the cards land.", shouldFade: false)
    controls.show([.init(title: "Start", id: "countTrainer.deal") { [weak self] in self?.startDeck() }])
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

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    let frame = contentGuide.layoutFrame
    guard frame.width > 0 else { return }
    let regular = view.layoutMetrics.usesRegularMetrics
    let byWidth = (min(frame.width, 560) - 2 * 16) / 3
    let byHeight = (frame.height - 80) * CountCardFactory.aspect
    let width = floor(max(48, min(regular ? 150 : 104, byWidth, byHeight)))
    piles.forEach { if $0.cardWidth != width { $0.cardWidth = width } }
  }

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

    pilesStack.axis = .horizontal
    pilesStack.alignment = .center
    pilesStack.spacing = 16
    piles.forEach { pilesStack.addArrangedSubview($0) }

    let resultRow = UIStackView(arrangedSubviews: [resultLabel, explainButton])
    resultRow.axis = .horizontal
    resultRow.spacing = 6
    resultRow.alignment = .center

    let content = UIStackView(arrangedSubviews: [pilesStack, progressLabel, resultRow])
    content.axis = .vertical
    content.alignment = .center
    content.spacing = 12
    content.setCustomSpacing(20, after: progressLabel)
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
      resultLabel.widthAnchor.constraint(lessThanOrEqualTo: contentGuide.widthAnchor, constant: -40),
    ])
  }

  // MARK: - Timing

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

  private func updateScore() {
    let record = scorekeeper.record
    controls.setScore(correct: record.correct, asked: record.asked, streak: scorekeeper.streak)
  }

  // MARK: - Pause and reveal

  private func showDealingControls() {
    controls.show([
      .init(title: isPaused ? "Resume" : "Pause", id: "countTrainer.pause") { [weak self] in self?.togglePause() },
      .init(title: "Reveal\nCount", id: "countTrainer.reveal") { [weak self] in self?.revealCount() },
    ])
  }

  private func togglePause() {
    isPaused.toggle()
    controls.setTitle(isPaused ? "Resume" : "Pause", forActionAt: 0)
    if isPaused {
      instructionLabel.showMessage("Paused. Take your time.", shouldFade: false)
    } else {
      instructionLabel.showMessage("Dealing...", shouldFade: false)
      if pendingDeal {
        pendingDeal = false
        dealNextPass()
      }
    }
  }

  private func revealCount() {
    instructionLabel.showMessage("The running count is \(HiLo.format(runningCount)).", shouldFade: true, duration: 2.5)
  }

  // MARK: - Dealing

  private func startDeck() {
    let corner = CGPoint(x: -100, y: -100)
    piles.forEach { $0.clear(toward: corner, in: view) }
    passes = PileDrill.passes(from: CountShoe(deckCount: 1).cards)
    passIndex = 0
    runningCount = 0
    countAtLastCheck = 0
    cardsSinceCheck = []
    resultLabel.text = " "
    explainButton.setVisible(false)
    scheduler.reset()
    isPaused = false
    deckView.setCardCount(52, animated: true)
    updateProgress()
    instructionLabel.showMessage("Shuffling...", shouldFade: false)
    showDealingControls()
    after(1.2) {
      self.instructionLabel.showMessage("Dealing...", shouldFade: false)
      self.dealNextPass()
    }
  }

  private func updateProgress() {
    progressLabel.text = passes.isEmpty ? " " : "Deal \(passIndex) of \(passes.count)"
  }

  private func dealNextPass() {
    guard !isPaused else {
      pendingDeal = true
      return
    }
    guard passIndex < passes.count else { return }
    let pass = passes[passIndex]
    passIndex += 1
    updateProgress()

    // Blackjack's deal rhythm: 0.35s between cards.
    let stagger = t(0.35)
    let flight = 0.35
    for (i, card) in pass.enumerated() {
      after(stagger * Double(i)) {
        self.deckView.drawCard()
        let origin = self.view.convert(self.deckView.deckCenter, from: self.deckView)
        self.piles[i].add(card, from: origin, in: self.view, duration: flight)
      }
      runningCount += card.hiLoValue
      cardsSinceCheck.append(CountBreakdownEntry(card: card, place: "Pile \(i + 1)"))
    }
    after(stagger * Double(pass.count - 1) + flight) { self.checkpoint() }
  }

  private func checkpoint() {
    let isLast = passIndex == passes.count
    if isLast || scheduler.shouldAsk() {
      ask(isLast: isLast)
    } else {
      after(t(0.6)) { self.dealNextPass() }
    }
  }

  private func ask(isLast: Bool) {
    let correct = runningCount
    let choices = CountAnswerChoices.make(correct: correct, using: &choiceGenerator)
    instructionLabel.showMessage(
      isLast ? "That's the whole deck. What's the running count?" : "What's the running count?",
      shouldFade: false)
    controls.showChoices(choices, timerSeconds: settings.answerTimerSeconds) { [weak self] choice, time in
      self?.answered(choice, correct: correct, isLast: isLast, time: time)
    }
  }

  private func answered(_ choice: Int?, correct: Int, isLast: Bool, time: TimeInterval) {
    let isCorrect = choice == correct
    scorekeeper.recordAnswer(kind: .running, correct: isCorrect, answerTime: time)
    updateScore()
    controls.markResult(chosen: choice, correct: correct)

    breakdownEntries = cardsSinceCheck
    breakdownStart = countAtLastCheck
    let since = correct - countAtLastCheck
    countAtLastCheck = runningCount
    cardsSinceCheck = []

    if isCorrect {
      instructionLabel.showMessage("Correct! \(HiLo.format(correct))", shouldFade: false)
    } else {
      instructionLabel.showMessage(
        choice == nil ? "Time's up: it's \(HiLo.format(correct))" : "Not quite: it's \(HiLo.format(correct))",
        shouldFade: false)
    }
    if isLast {
      resultLabel.text = "A full deck always adds up to 0."
    } else if !isCorrect {
      resultLabel.text =
        "\(HiLo.format(breakdownStart)) at the last check, \(HiLo.format(since)) from the \(breakdownEntries.count) cards since"
    }
    explainButton.setVisible(!isCorrect)

    let resume = { [weak self] in
      guard let self else { return }
      self.resultLabel.text = " "
      self.explainButton.setVisible(false)
      self.instructionLabel.showMessage("Dealing...", shouldFade: false)
      self.showDealingControls()
      self.after(self.t(0.3)) { self.dealNextPass() }
    }

    if isLast {
      after(0.6) {
        self.controls.show([.init(title: "New Deck", id: "countTrainer.continue") { [weak self] in self?.startDeck() }])
      }
    } else if isCorrect {
      after(1.0) { resume() }
    } else {
      after(0.6) { self.controls.show([.init(title: "Next", id: "countTrainer.continue") { resume() }]) }
    }
  }

  @objc private func explainTapped() {
    HapticsHelper.lightHaptic()
    CountBreakdownViewController.present(from: self, entries: breakdownEntries, startCount: breakdownStart)
  }
}
