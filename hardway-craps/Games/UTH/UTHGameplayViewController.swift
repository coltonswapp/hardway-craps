//
//  UTHGameplayViewController.swift
//  hardway-craps
//
//  Single-player Ultimate Texas Hold'em.
//

import UIKit

final class UTHGameplayViewController: BaseGameplayViewController {

  // MARK: - UI

  private let deckView = DeckView()
  private let contentGuide = UILayoutGuide()
  private var contentStack: UIStackView!

  private let dealerRow: UTHCardRowView = {
    let row = UTHCardRowView(slotCount: 2)
    row.showsSlotOutlines = false
    return row
  }()
  private let boardRow = UTHCardRowView(slotCount: 5)
  private let playerRow: UTHCardRowView = {
    let row = UTHCardRowView(slotCount: 2)
    row.showsSlotOutlines = false
    return row
  }()
  /// Hand names shown under the dealer and player cards at showdown.
  private var dealerHandLabel: UILabel!
  private var playerHandLabel: UILabel!

  private var tripsControl: PlainControl!
  private var anteControl: PlainControl!
  private var blindControl: PlainControl!
  private var playControl: PlainControl!
  private var betControlHeightConstraints: [NSLayoutConstraint] = []

  /// Two stacked buttons in the bottom-right corner, like Blackjack's Stand/Double.
  private var actionStack: UIStackView!
  private let playButton = ActionButton(title: "Play")
  private let passButton = ActionButton(title: "Check")

  /// Shown at showdown; explains why each bet won, lost or pushed.
  private let explainButton = UIButton(type: .system)
  private var lastExplanation: UTHResultExplanation?

  private var dealButton: UIButton!
  private var newHandButton: UIButton!
  private var chipAnimator: ChipAnimationHelper!

  // MARK: - State

  private var game = UTHGameState()
  /// True while cards or chips are moving; blocks decisions.
  private var isBusy = false
  private var raiseMultiple: Int?
  private var balanceBeforeRound = 0
  private var lastAnte = 0
  private var lastTrips = 0
  /// Ante and Trips amounts the balance has already been charged for. Bets can change by tap,
  /// by dragging between spots, or by dragging back to the chip tray; `reconcileBets()`
  /// settles the difference whichever way it happened.
  private var committedAnte = 0
  private var committedTrips = 0

  private var settings = UTHSettings.load()
  private var sessionManager: UTHSessionManager!
  private let resumingSession: GameSession?
  private var initialBalance: Int = AppSettingsViewController.startingBankroll

  /// Game speed from settings: 0.5 is half speed, 2 is double. Scales dealing and showdown pauses.
  private var speed: Double { settings.gameSpeed }
  private var dealStep: TimeInterval { 0.25 / speed }
  /// Chip payouts run a bit slower than dealing at every game speed, so wins are easy to follow.
  private var payoutSpeed: Double { speed / 1.5 }
  /// Time to read the hands before any chips move.
  private var revealPause: TimeInterval { 1.6 / speed }

  private var balance: Int {
    get { sessionManager?.currentBalance ?? balanceView.balance }
    set {
      sessionManager?.currentBalance = newValue
      balanceView.balance = newValue
      chipSelector.updateAvailableChips(balance: newValue)
    }
  }

  private var selectedChipValue: Int { chipSelector.selectedValue }

  // MARK: - Init

  init(resumingSession: GameSession? = nil) {
    self.resumingSession = resumingSession
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  // MARK: - Lifecycle

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "Ultimate Texas Hold'em"
    navigationItem.largeTitleDisplayMode = .never

    navigationController?.interactivePopGestureRecognizer?.isEnabled = false
    if #available(iOS 26.0, *) {
      navigationController?.interactiveContentPopGestureRecognizer?.isEnabled = false
    }

    sessionManager = UTHSessionManager(
      startingBalance: AppSettingsViewController.startingBankroll,
      resumingSession: resumingSession)
    sessionManager.delegate = self
    initialBalance = sessionManager.currentBalance
    if resumingSession == nil {
      sessionManager.startSession()
      GameAnalyticsEvent.uthGameStarted.log()
    }

    let center = NotificationCenter.default
    center.addObserver(self, selector: #selector(pauseTimer), name: UIApplication.willResignActiveNotification, object: nil)
    center.addObserver(self, selector: #selector(pauseTimer), name: UIApplication.didEnterBackgroundNotification, object: nil)
    center.addObserver(self, selector: #selector(resumeTimer), name: UIApplication.didBecomeActiveNotification, object: nil)
    center.addObserver(self, selector: #selector(appWillTerminate), name: UIApplication.willTerminateNotification, object: nil)

    setupUI()
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    updateCardSize()
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    if isMovingFromParent && sessionManager.hasActiveSession() {
      refundUnsettledBets()
      sessionManager.saveCurrentSessionForced()
    }
  }

  @MainActor deinit {
    NotificationCenter.default.removeObserver(self)
  }

  @objc private func pauseTimer() { sessionManager.pauseSessionTimer() }
  @objc private func resumeTimer() { sessionManager.resumeSessionTimer() }
  @objc private func appWillTerminate() {
    guard sessionManager.hasActiveSession() else { return }
    sessionManager.pauseSessionTimer()
    refundUnsettledBets()
    sessionManager.saveCurrentSessionForced()
  }

  /// Chips sitting on the spots between rounds (placed, or left from the last hand) are still
  /// the player's money; return them before saving.
  private func refundUnsettledBets() {
    guard game.phase == .betting || (game.phase == .settled && !isBusy) else { return }
    let pending = anteControl.betAmount + blindControl.betAmount + tripsControl.betAmount
    guard pending > 0 else { return }
    anteControl.betAmount = 0
    blindControl.betAmount = 0
    tripsControl.betAmount = 0
    committedAnte = 0
    committedTrips = 0
    balance += pending
  }

  // MARK: - Base Class Hooks

  override func configureTopBarTrailingView() -> UIView? {
    deckView.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      deckView.widthAnchor.constraint(equalToConstant: 80),
      deckView.heightAnchor.constraint(equalToConstant: 110),
    ])
    return deckView
  }

  override func createChipSelector() -> ChipSelector {
    let selector = ChipSelector(compact: [1, 5, 25, 50, 100])
    // A bet dragged back to the tray is cleared from its spot just after this fires;
    // reconcile once it's gone so the refund (and the Blind) follow.
    selector.onBetReturned = { [weak self] _ in self?.reconcileBetsAfterDrag() }
    return selector
  }

  override func settingsButtonTapped() {
    let settingsViewController = UTHSettingsViewController()
    let nav = UINavigationController(rootViewController: settingsViewController)
    if let sheet = nav.sheetPresentationController {
      sheet.applyAppSheetStyle()
      sheet.largestUndimmedDetentIdentifier = .medium
    }
    settingsViewController.onSettingsChanged = { [weak self] in
      self?.applySettings(UTHSettings.load())
    }
    settingsViewController.onShowGameDetails = { [weak self] in
      nav.dismiss(animated: true) { self?.showCurrentGameDetails() }
    }
    settingsViewController.onHitATM = { [weak self] amount in
      nav.dismiss(animated: true) { self?.hitATM(amount: amount) }
    }
    present(nav, animated: true)
  }

  // MARK: - Setup

  private func setupUI() {
    setupBetControls()
    setupActionButtons()

    dealerHandLabel = makeHandLabel()
    playerHandLabel = makeHandLabel()

    // Dealer sits at the top under the instruction label, like Blackjack.
    let dealerSection = verticalStack([dealerRow, dealerHandLabel], spacing: 6)

    let betSection = makeBetSection()
    betSection.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(betSection)

    view.addLayoutGuide(contentGuide)
    NSLayoutConstraint.activate([
      contentGuide.topAnchor.constraint(equalTo: instructionLabel.bottomAnchor, constant: 16),
      contentGuide.bottomAnchor.constraint(equalTo: betSection.topAnchor, constant: -16),
      contentGuide.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
      contentGuide.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
    ])

    let playerSection = verticalStack([playerRow, playerHandLabel], spacing: 6)

    // Dealer at the top, player at the bottom, board halfway: equal gaps between them.
    contentStack = UIStackView(arrangedSubviews: [dealerSection, boardRow, playerSection])
    contentStack.translatesAutoresizingMaskIntoConstraints = false
    contentStack.axis = .vertical
    contentStack.alignment = .center
    contentStack.distribution = .equalSpacing
    view.addSubview(contentStack)

    let maxWidth = contentStack.widthAnchor.constraint(lessThanOrEqualToConstant: 560)
    let fillWidth = contentStack.widthAnchor.constraint(equalTo: contentGuide.widthAnchor)
    fillWidth.priority = .defaultHigh
    NSLayoutConstraint.activate([
      contentStack.centerXAnchor.constraint(equalTo: contentGuide.centerXAnchor),
      contentStack.topAnchor.constraint(equalTo: contentGuide.topAnchor),
      contentStack.bottomAnchor.constraint(equalTo: contentGuide.bottomAnchor),
      maxWidth, fillWidth,
      // Bets sit just above the chips and balance.
      betSection.bottomAnchor.constraint(equalTo: bottomBar.topAnchor, constant: -24),
      betSection.centerXAnchor.constraint(equalTo: contentGuide.centerXAnchor),
      betSection.widthAnchor.constraint(equalTo: contentStack.widthAnchor, constant: -24),
    ])

    dealButton = UIButton.createActionButton(title: "Deal", target: self, action: #selector(dealTapped))
    dealButton.accessibilityIdentifier = "uth.deal"
    newHandButton = UIButton.createActionButton(
      title: "New Hand", target: self, action: #selector(newHandTapped),
      isInitiallyHidden: true, initialAlpha: 0)
    for button in [dealButton!, newHandButton!] {
      view.addSubview(button)
      NSLayoutConstraint.activate([
        button.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
        button.bottomAnchor.constraint(equalTo: bottomBar.bottomAnchor),
        button.heightAnchor.constraint(equalToConstant: 98),
        button.widthAnchor.constraint(equalToConstant: 120),
      ])
    }

    setupExplainButton()

    chipAnimator = ChipAnimationHelper(containerView: view, balanceView: balanceView)
    balance = initialBalance
    deckView.setCardCount(52, animated: false)
    deckView.setCountLabelVisible(false)

    view.registerForLayoutMetricsChanges { [weak self] metrics in
      self?.betControlHeightConstraints.forEach { $0.constant = metrics.plainControlHeight }
      self?.view.setNeedsLayout()
    }

    applySettings(settings)
    showActions(for: .betting)
    instructionLabel.showMessage("Place your Ante", shouldFade: false)
    updateDealButtonState()
  }

  private func makeHandLabel() -> UILabel {
    let label = UILabel()
    // A space keeps the line height reserved so cards don't shift at showdown.
    label.text = " "
    // Secondary styling, matching the instruction label.
    label.font = .systemFont(ofSize: 14, weight: .medium)
    label.textColor = HardwayColors.label
    label.textAlignment = .center
    return label
  }

  private func verticalStack(_ views: [UIView], spacing: CGFloat) -> UIStackView {
    let stack = UIStackView(arrangedSubviews: views)
    stack.axis = .vertical
    stack.alignment = .center
    stack.spacing = spacing
    return stack
  }

  private func makeControl(title: String) -> PlainControl {
    let control = PlainControl(title: title)
    control.translatesAutoresizingMaskIntoConstraints = false
    // Slide the title left when a chip lands so the chip doesn't cover it.
    control.shouldAnimateTitleShift = true
    control.getSelectedChipValue = { [weak self] in self?.selectedChipValue ?? 5 }
    let height = control.heightAnchor.constraint(equalToConstant: view.layoutMetrics.plainControlHeight)
    height.isActive = true
    betControlHeightConstraints.append(height)
    return control
  }

  private func setupBetControls() {
    anteControl = makeControl(title: "Ante")
    anteControl.accessibilityIdentifier = "uth.ante"
    // Every Ante chip is matched on the Blind, so only half the balance is available.
    anteControl.getBalance = { [weak self] in (self?.balance ?? 0) / 2 }
    anteControl.onBetPlaced = { [weak self] _ in self?.reconcileBets() }
    anteControl.onBetRemoved = { [weak self] _ in self?.reconcileBets() }
    // Fires when a chip is moved here from another spot (no placed/removed callback).
    anteControl.addedBetCompletionHandler = { [weak self] in self?.reconcileBetsAfterDrag() }

    blindControl = makeControl(title: "Blind")
    blindControl.isUserInteractionEnabled = false
    blindControl.accessibilityHint = "Always matches the Ante"

    playControl = makeControl(title: "Play")
    playControl.isUserInteractionEnabled = false

    // Blind and Play are set by the game, so chips can't be dropped on them.
    BetDragManager.shared.unregisterDropTarget(blindControl)
    BetDragManager.shared.unregisterDropTarget(playControl)

    tripsControl = makeControl(title: "Trips")
    tripsControl.accessibilityIdentifier = "uth.trips"
    tripsControl.getBalance = { [weak self] in self?.balance ?? 0 }
    tripsControl.onBetPlaced = { [weak self] _ in self?.reconcileBets() }
    tripsControl.onBetRemoved = { [weak self] _ in self?.reconcileBets() }
    tripsControl.addedBetCompletionHandler = { [weak self] in self?.reconcileBetsAfterDrag() }
  }

  /// Charges or refunds the balance for any change to the Ante or Trips since the last commit,
  /// and keeps the Blind matched to the Ante. Only runs while bets are open.
  private func reconcileBets() {
    guard game.phase == .betting, !isBusy else { return }
    let anteDelta = anteControl.betAmount - committedAnte
    let tripsDelta = tripsControl.betAmount - committedTrips
    let cost = anteDelta * 2 + tripsDelta
    if cost > balance {
      // Can't cover it (e.g. a Trips chip moved onto the Ante): put the bets back.
      anteControl.betAmount = committedAnte
      tripsControl.betAmount = committedTrips
      HapticsHelper.failureHaptic()
    } else if cost != 0 {
      balance -= cost
    }
    commitBets()
  }

  /// Drags update the source spot after the drop callbacks fire; wait for both ends to settle.
  private func reconcileBetsAfterDrag() {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
      self?.reconcileBets()
    }
  }

  /// Records the current Ante and Trips as paid for and matches the Blind to the Ante.
  private func commitBets() {
    committedAnte = anteControl.betAmount
    committedTrips = tripsControl.betAmount
    if blindControl.betAmount != committedAnte {
      if committedAnte > 0 {
        blindControl.setDirectBet(committedAnte)
      } else {
        blindControl.betAmount = 0
      }
    }
    updateDealButtonState()
  }

  private static let betSpacing: CGFloat = 32

  /// Trips beside Play on top, Ante = Blind underneath.
  private func makeBetSection() -> UIStackView {
    let topRow = UIStackView(arrangedSubviews: [tripsControl, playControl])
    let bottomRow = UIStackView(arrangedSubviews: [anteControl, blindControl])
    for row in [topRow, bottomRow] {
      row.axis = .horizontal
      row.distribution = .fillEqually
      row.spacing = Self.betSpacing
    }

    let equals = UILabel()
    equals.translatesAutoresizingMaskIntoConstraints = false
    equals.text = "="
    equals.font = .systemFont(ofSize: 17, weight: .semibold)
    equals.textColor = HardwayColors.label.withAlphaComponent(0.45)
    equals.isAccessibilityElement = false
    bottomRow.addSubview(equals)
    NSLayoutConstraint.activate([
      equals.centerYAnchor.constraint(equalTo: anteControl.centerYAnchor),
      equals.centerXAnchor.constraint(equalTo: anteControl.trailingAnchor, constant: Self.betSpacing / 2),
    ])

    let section = UIStackView(arrangedSubviews: [topRow, bottomRow])
    section.axis = .vertical
    section.alignment = .fill
    section.spacing = 10
    return section
  }

  private func setupExplainButton() {
    let config = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
    explainButton.setImage(UIImage(systemName: "questionmark.circle", withConfiguration: config), for: .normal)
    explainButton.tintColor = HardwayColors.label
    explainButton.translatesAutoresizingMaskIntoConstraints = false
    explainButton.accessibilityLabel = "Why did this happen?"
    explainButton.accessibilityIdentifier = "uth.explain"
    explainButton.alpha = 0
    explainButton.isHidden = true
    explainButton.addTarget(self, action: #selector(explainTapped), for: .touchUpInside)
    view.addSubview(explainButton)
    NSLayoutConstraint.activate([
      explainButton.centerYAnchor.constraint(equalTo: playerHandLabel.centerYAnchor),
      explainButton.leadingAnchor.constraint(equalTo: playerHandLabel.trailingAnchor, constant: 6),
      explainButton.widthAnchor.constraint(equalToConstant: 32),
      explainButton.heightAnchor.constraint(equalToConstant: 32),
    ])
  }

  @objc private func explainTapped() {
    guard let explanation = lastExplanation else { return }
    HapticsHelper.lightHaptic()
    let nav = UINavigationController(rootViewController: UTHResultExplanationViewController(explanation: explanation))
    if let sheet = nav.sheetPresentationController {
      sheet.applyAppSheetStyle()
    }
    present(nav, animated: true)
  }

  private func setExplainButtonVisible(_ visible: Bool) {
    if visible {
      explainButton.isHidden = false
      UIView.animate(withDuration: 0.25) { self.explainButton.alpha = 1 }
    } else {
      explainButton.alpha = 0
      explainButton.isHidden = true
    }
  }

  private func setupActionButtons() {
    playButton.accessibilityIdentifier = "uth.action.play"
    for button in [playButton, passButton] {
      button.titleLabel?.numberOfLines = 2
      button.titleLabel?.textAlignment = .center
      // ActionButton pins itself to 45pt for Blackjack's stacked layout; side by side,
      // these fill the same height as the Deal button instead.
      button.constraints
        .filter { $0.firstAttribute == .height && $0.secondItem == nil }
        .forEach { $0.isActive = false }
    }
    playButton.addTarget(self, action: #selector(playTapped), for: .touchUpInside)
    passButton.addTarget(self, action: #selector(passTapped), for: .touchUpInside)

    actionStack = UIStackView(arrangedSubviews: [playButton, passButton])
    actionStack.translatesAutoresizingMaskIntoConstraints = false
    // Side by side in the bottom-right corner, leaving room for the chips on the left.
    actionStack.axis = .horizontal
    actionStack.spacing = 8
    actionStack.alignment = .fill
    actionStack.distribution = .fillEqually
    actionStack.isHidden = true
    actionStack.alpha = 0
    view.addSubview(actionStack)
    NSLayoutConstraint.activate([
      actionStack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
      actionStack.bottomAnchor.constraint(equalTo: bottomBar.bottomAnchor),
      actionStack.heightAnchor.constraint(equalToConstant: 98),
      actionStack.widthAnchor.constraint(equalToConstant: 196),
    ])
  }

  private func updateCardSize() {
    let guideFrame = contentGuide.layoutFrame
    guard guideFrame.width > 0 else { return }
    // Measure from the instruction label rather than the content guide: the guide
    // moves with the dealer row, which is itself sized here.
    let top = view.convert(instructionLabel.bounds, from: instructionLabel).maxY + 16
    let available = view.convert(bottomBar.bounds, from: bottomBar).minY - 12 - top
    guard available > 0 else { return }
    let metrics = view.layoutMetrics
    let spacing: CGFloat = metrics.usesRegularMetrics ? 12 : 8
    let preferred: CGFloat = metrics.usesRegularMetrics ? 84 : 66
    let byWidth = (min(guideFrame.width, 560) - spacing * 4) / 5
    // Hand labels, bet spots and gaps; the three card rows share the rest.
    // Two bet rows + their gaps, two hand-name lines, and the minimum gaps between rows.
    let nonCardHeight = metrics.plainControlHeight * 2 + 2 * 26 + 112
    let byHeight = (available - nonCardHeight) / 3 * UTHCardRowView.cardAspectRatio
    let width = max(36, floor(min(preferred, byWidth, byHeight)))
    for row in [dealerRow, boardRow, playerRow] {
      row.spacing = spacing
      row.cardWidth = width
    }
  }

  // MARK: - Settings

  private func applySettings(_ newSettings: UTHSettings) {
    settings = newSettings
    // Only change the Trips spot between rounds; refund any Trips bet when hiding it.
    if game.phase == .betting {
      if !settings.showTrips && tripsControl.betAmount > 0 {
        balance += tripsControl.betAmount
        tripsControl.betAmount = 0
        committedTrips = 0
      }
      // Fade rather than hide so Play keeps its place above the Blind.
      tripsControl.alpha = settings.showTrips ? 1 : 0
      tripsControl.isUserInteractionEnabled = settings.showTrips
      tripsControl.isAccessibilityElement = settings.showTrips
    }
  }

  private func showCurrentGameDetails() {
    guard let snapshot = sessionManager.currentSessionSnapshot() else { return }
    navigationController?.pushViewController(GameDetailViewController(session: snapshot), animated: true)
  }

  private func hitATM(amount: Int) {
    balance += amount
    sessionManager.recordBalanceSnapshot()
    sessionManager.trackATMVisit(amount: amount)
    instructionLabel.showMessage(ATMWithdrawalPresenter.randomMessage(for: amount), shouldFade: true)
    HapticsHelper.successHaptic()
    updateDealButtonState()
  }

  // MARK: - Betting

  private func updateDealButtonState() {
    let canDeal = game.phase == .betting && anteControl.betAmount > 0 && !isBusy
    dealButton.isEnabled = canDeal
    dealButton.alpha = canDeal ? 1 : 0.5
  }

  private func setBettingLocked(_ locked: Bool) {
    for control in [anteControl!, tripsControl!] {
      control.setBetRemovalDisabled(locked)
      control.isEnabled = !locked
      control.canRemoveBet = { !locked }
    }
    // Blind and Play are never tapped directly; dim them with the Ante so the row reads as one.
    blindControl.setBetRemovalDisabled(locked)
    playControl.setBetRemovalDisabled(locked)
  }

  // MARK: - Round Flow

  @objc private func dealTapped() {
    guard game.phase == .betting, !isBusy else { return }
    reconcileBets()
    let ante = anteControl.betAmount
    guard ante > 0 else { return }
    let trips = settings.showTrips ? tripsControl.betAmount : 0

    do {
      try game.deal(ante: ante, trips: trips, deck: UTHDeck())
    } catch {
      return
    }
    HapticsHelper.lightHaptic()
    lastAnte = ante
    lastTrips = trips
    raiseMultiple = nil
    balanceBeforeRound = balance + ante * 2 + trips
    sessionManager.trackRoundStart(openingWager: ante * 2 + trips, balanceAfterWager: balance)

    setBettingLocked(true)
    dealButton.fadeOut()
    isBusy = true
    instructionLabel.showMessage("Dealing...", shouldFade: false)
    deckView.setCardCount(52, animated: false)

    // Player, dealer, player, dealer.
    let sequence: [(UTHCardRowView, Int, UTHCard, Bool)] = [
      (playerRow, 0, game.playerCards[0], false),
      (dealerRow, 0, game.dealerCards[0], true),
      (playerRow, 1, game.playerCards[1], false),
      (dealerRow, 1, game.dealerCards[1], true),
    ]
    dealSequence(sequence) { [weak self] in
      guard let self else { return }
      self.isBusy = false
      self.showActions(for: .preflop)
    }
  }

  private func dealSequence(_ items: [(UTHCardRowView, Int, UTHCard, Bool)], completion: @escaping () -> Void) {
    guard !items.isEmpty else {
      completion()
      return
    }
    let origin = view.convert(deckView.deckCenter, from: deckView)
    for (offset, item) in items.enumerated() {
      DispatchQueue.main.asyncAfter(deadline: .now() + dealStep * Double(offset)) { [weak self] in
        guard let self else { return }
        let (row, slot, card, faceDown) = item
        self.deckView.drawCard()
        row.deal(card, toSlot: slot, from: origin, in: self.view, faceDown: faceDown)
        HapticsHelper.superLightHaptic()
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + dealStep * Double(items.count) + 0.3) {
      completion()
    }
  }

  private func dealBoardCards(_ revealed: [UTHCard], completion: @escaping () -> Void) {
    let firstSlot = game.board.count - revealed.count
    let items = revealed.enumerated().map { offset, card in
      (boardRow, firstSlot + offset, card, false)
    }
    dealSequence(items, completion: completion)
  }

  /// Before the flop, Play opens a 3x/4x menu instead; this handles 2x and 1x.
  @objc private func playTapped() {
    guard let multiple = game.allowedRaiseMultiples.first, game.phase != .preflop else { return }
    apply(.raise(multiple: multiple))
  }

  @objc private func passTapped() {
    apply(game.canFold ? .fold : .check)
  }

  private func apply(_ decision: UTHDecision) {
    guard !isBusy else { return }
    if case .raise(let multiple) = decision {
      let amount = game.bets.ante * multiple
      guard amount <= balance else { return }
      balance -= amount
      playControl.setDirectBet(amount)
      raiseMultiple = multiple
    }

    let revealed: [UTHCard]
    do {
      revealed = try game.apply(decision)
    } catch {
      return
    }

    isBusy = true
    hideActions()
    dealBoardCards(revealed) { [weak self] in
      guard let self else { return }
      if self.game.phase == .settled {
        self.showdown()
      } else {
        self.isBusy = false
        self.showActions(for: self.game.phase)
      }
    }
  }

  // MARK: - Actions UI

  private func showActions(for phase: UTHPhase) {
    let ante = game.bets.ante
    switch phase {
    case .preflop:
      // One Play button; tapping it asks 3x or 4x.
      let options = [4, 3].map { multiple -> UIAction in
        let amount = ante * multiple
        let action = UIAction(title: "\(multiple)x · $\(amount)") { [weak self] _ in
          self?.apply(.raise(multiple: multiple))
        }
        action.accessibilityIdentifier = "uth.play.\(multiple)x"
        if amount > balance { action.attributes = .disabled }
        return action
      }
      playButton.menu = UIMenu(title: "Play how much?", children: options)
      playButton.showsMenuAsPrimaryAction = true
      playButton.setTitle("Play", for: .normal)
      playButton.setDisabled(ante * 3 > balance)
      playButton.accessibilityLabel = "Play 3x or 4x"
      setPassTitle("Check")
      instructionLabel.showMessage("Play 3x or 4x, or check", shouldFade: false)
    case .flop:
      configurePlayButton(multiple: 2)
      setPassTitle("Check")
      instructionLabel.showMessage("Play 2x or check", shouldFade: false)
    case .river:
      configurePlayButton(multiple: 1)
      setPassTitle("Fold")
      instructionLabel.showMessage("Play 1x or fold", shouldFade: false)
    case .betting, .settled:
      hideActions(animated: false)
      return
    }
    guard actionStack.isHidden else { return }
    actionStack.isHidden = false
    actionStack.fadeIn()
  }

  private func configurePlayButton(multiple: Int) {
    let amount = game.bets.ante * multiple
    playButton.menu = nil
    playButton.showsMenuAsPrimaryAction = false
    playButton.setTitle("Play \(multiple)x\n$\(amount)", for: .normal)
    playButton.setDisabled(amount > balance)
    playButton.accessibilityLabel = "Play \(multiple)x, \(amount) dollars"
  }

  private func setPassTitle(_ title: String) {
    passButton.setTitle(title, for: .normal)
    passButton.setDisabled(false)
    passButton.accessibilityIdentifier = "uth.action.\(title.lowercased())"
  }

  private func hideActions(animated: Bool = true) {
    guard !actionStack.isHidden else { return }
    if animated {
      actionStack.fadeOut(duration: 0.15, hideOnComplete: true)
    } else {
      actionStack.alpha = 0
      actionStack.isHidden = true
    }
  }

  // MARK: - Showdown

  private func showdown() {
    guard let settlement = game.settlement,
      let playerHand = game.playerHand,
      let dealerHand = game.dealerHand
    else { return }

    dealerRow.flip(slot: 0)
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
      self?.dealerRow.flip(slot: 1)
    }

    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6 / speed) { [weak self] in
      guard let self else { return }
      if settlement.result != .folded {
        self.highlightWinningHand(settlement, player: playerHand, dealer: dealerHand)
      }
      if self.settings.showHandNames {
        self.setHandNames(dealer: dealerHand.displayName, player: playerHand.displayName)
      }
      self.instructionLabel.showMessage(
        self.resultMessage(settlement, player: playerHand, dealer: dealerHand), shouldFade: false)
      self.lastExplanation = UTHResultExplainer.explain(settlement, player: playerHand, dealer: dealerHand)
      self.setExplainButtonVisible(true)
      // Give the player time to read the hands before paying out.
      DispatchQueue.main.asyncAfter(deadline: .now() + self.revealPause) { [weak self] in
        self?.settle(settlement, playerHandName: playerHand.displayName)
      }
    }
  }

  /// Lifts and rings the five cards of the winning hand across all three rows and fades
  /// everything else. On a tie the player's hand is shown.
  private func highlightWinningHand(_ settlement: UTHSettlement, player: UTHHandRank, dealer: UTHHandRank) {
    let winner = settlement.result == .dealerWins ? dealer : player
    let cards = Set(winner.cards)
    for row in [dealerRow, boardRow, playerRow] {
      row.highlight(cards)
    }
  }

  private func resultMessage(_ s: UTHSettlement, player: UTHHandRank, dealer: UTHHandRank) -> String {
    switch s.result {
    case .folded:
      return "You folded"
    case .tie:
      return "Push: both have \(player.displayName)"
    case .playerWins:
      let base = dealer.category == player.category
        ? "Your \(player.displayName) wins on kicker"
        : "\(player.displayName) beats \(dealer.displayName)"
      return s.dealerQualified ? base : "\(base). Dealer doesn't qualify"
    case .dealerWins:
      let base = dealer.category == player.category
        ? "Dealer's \(dealer.displayName) wins on kicker"
        : "Dealer's \(dealer.displayName) beats \(player.displayName)"
      return s.dealerQualified ? base : "\(base). Ante pushes"
    }
  }

  private func settle(_ settlement: UTHSettlement, playerHandName: String) {
    let group = DispatchGroup()
    let spots: [(PlainControl, Int, UTHSpotOutcome)] = [
      (anteControl, settlement.bets.ante, settlement.ante),
      (blindControl, settlement.bets.blind, settlement.blind),
      (playControl, settlement.bets.play, settlement.play),
      (tripsControl, settlement.bets.trips, settlement.trips),
    ]
    for (index, (control, stake, outcome)) in spots.enumerated() {
      guard stake > 0 else { continue }
      group.enter()
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.12 / payoutSpeed * Double(index)) { [weak self] in
        guard let self else {
          group.leave()
          return
        }
        self.animate(outcome: outcome, stake: stake, on: control) { group.leave() }
      }
    }

    var hand: UTHHandRecord?
    if let player = game.playerHand, let dealer = game.dealerHand {
      hand = UTHHandRecord(
        settlement: settlement, raiseMultiple: raiseMultiple, player: player, dealer: dealer,
        playerCards: game.playerCards, dealerCards: game.dealerCards, board: game.board)
    }
    sessionManager.recordRound(
      settlement, raiseMultiple: raiseMultiple, balanceBeforeRound: balanceBeforeRound, hand: hand)

    let net = settlement.net
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
      guard self != nil, net != 0 else { return }
      let bonus = settlement.result == .playerWins
        && UTHPayoutCalculator.blindPayout(for: self?.game.playerHand?.category ?? .highCard) != nil
      self?.showBetResult(
        amount: abs(net), isWin: net > 0, showBonus: false,
        description: bonus ? playerHandName : nil)
    }

    group.notify(queue: .main) { [weak self] in
      guard let self else { return }
      self.sessionManager.recordBalanceSnapshot()
      self.sessionManager.updateSession()
      self.isBusy = false
      self.newHandButton.isHidden = false
      self.newHandButton.fadeIn()
    }
  }

  /// Wins and pushes leave the original bet on Ante, Blind and Trips for the next hand;
  /// only the Play bet comes back to the balance. Losses are collected.
  private func animate(outcome: UTHSpotOutcome, stake: Int, on control: PlainControl, completion: @escaping () -> Void) {
    let returnsStake = control === playControl
    switch outcome {
    case .lose:
      chipAnimator.animateChipsAway(from: control, onComplete: completion)

    case .push:
      if returnsStake {
        returnStake(stake, from: control, completion: completion)
      } else {
        completion()
      }

    case .win(let profit):
      chipAnimator.animateChip(amount: profit, steps: [
        .standard(
          path: .houseToControl(control: control, offset: control.winningsAnimationOffset),
          duration: 0.6 / payoutSpeed, scaleTransform: CGAffineTransform(scaleX: 1.4, y: 1.4)),
        .standard(
          path: .controlToBalance(control: control), duration: 0.45 / payoutSpeed, delay: 0.15 / payoutSpeed,
          scaleTransform: CGAffineTransform(scaleX: 0.2, y: 0.2),
          onCompletion: { [weak self] in
            self?.balance += profit
            if !returnsStake { completion() }
          }),
      ])
      if returnsStake {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7 / payoutSpeed) { [weak self] in
          self?.returnStake(stake, from: control, completion: completion)
        }
      }

    case .none:
      completion()
    }
  }

  private func returnStake(_ stake: Int, from control: PlainControl, completion: @escaping () -> Void) {
    control.betView.alpha = 0
    chipAnimator.animateChip(amount: stake, steps: [
      .standard(
        path: .controlToBalance(control: control), duration: 0.45 / payoutSpeed,
        scaleTransform: CGAffineTransform(scaleX: 0.2, y: 0.2),
        onCompletion: { [weak self] in
          self?.balance += stake
          control.betAmount = 0
          control.betView.alpha = 1
          completion()
        }),
    ])
  }

  /// Shows hand names under the dealer and player cards; pass nil to clear them.
  private func setHandNames(dealer: String?, player: String?) {
    for (label, hand) in [(dealerHandLabel!, dealer), (playerHandLabel!, player)] {
      UIView.transition(with: label, duration: 0.25, options: .transitionCrossDissolve) {
        label.text = hand ?? " "
      }
    }
  }

  // MARK: - New Hand

  @objc private func newHandTapped() {
    guard game.phase == .settled, !isBusy else { return }
    HapticsHelper.lightHaptic()
    newHandButton.fadeOut()
    isBusy = true
    setHandNames(dealer: nil, player: nil)
    setExplainButtonVisible(false)

    let discard = CGPoint(x: -100, y: -100)
    let group = DispatchGroup()
    for row in [dealerRow, boardRow, playerRow] {
      group.enter()
      row.clear(toward: discard, in: view) { group.leave() }
    }
    group.notify(queue: .main) { [weak self] in
      self?.resetForBetting()
    }
  }

  private func resetForBetting() {
    game.reset()
    raiseMultiple = nil
    // Play always clears; Ante, Blind and Trips may still hold bets left from a win or push.
    playControl.betAmount = 0
    applySettings(settings)
    setBettingLocked(false)

    // The Blind must match the Ante. It can be short when the Ante pushed (dealer didn't
    // qualify) but the Blind lost.
    let ante = anteControl.betAmount
    let blindShortfall = ante - blindControl.betAmount
    if blindShortfall > 0 {
      if blindShortfall <= balance {
        balance -= blindShortfall
        blindControl.setDirectBet(ante)
      } else {
        balance += ante + blindControl.betAmount
        anteControl.betAmount = 0
        blindControl.betAmount = 0
      }
    }

    var message = anteControl.betAmount > 0 ? "Deal or adjust your bets" : "Place your Ante"
    // Repeat the last bet on any spot that was cleared by a loss.
    if settings.autoRebet && lastAnte > 0 {
      let needsAnte = anteControl.betAmount == 0
      let trips = settings.showTrips && tripsControl.betAmount == 0 ? lastTrips : 0
      let cost = (needsAnte ? lastAnte * 2 : 0) + trips
      if cost > 0 && cost <= balance {
        if needsAnte {
          anteControl.setDirectBet(lastAnte)
          blindControl.setDirectBet(lastAnte)
        }
        if trips > 0 { tripsControl.setDirectBet(trips) }
        balance -= cost
        message = "Deal or adjust your bets"
      } else if cost > balance {
        message = "Not enough to repeat your last bet"
      }
    }

    commitBets()
    isBusy = false
    dealButton.isHidden = false
    dealButton.alpha = 0
    updateDealButtonState()
    UIView.animate(withDuration: 0.3) {
      self.dealButton.alpha = self.dealButton.isEnabled ? 1 : 0.5
    }
    instructionLabel.showMessage(message, shouldFade: false)
  }
}

// MARK: - UTHSessionManagerDelegate

extension UTHGameplayViewController: UTHSessionManagerDelegate {
  func sessionDidStart(id: String) {}
  func sessionWasSaved(session: GameSession) {}
  func balanceDidChange(from oldBalance: Int, to newBalance: Int) {}
  func handCountDidChange(count: Int) {}
}
