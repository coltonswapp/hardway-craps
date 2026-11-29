//
//  BlackjackGameplayViewController.swift
//  hardway-craps
//
//  Created by Colton Swapp on 1/15/26.
//

import UIKit

class BlackjackGameplayViewController: BaseGameplayViewController {

    // Use SideBetType from BlackjackSettingsViewController
    typealias SideBetType = BlackjackSettingsViewController.SideBetType
    
    // Session tracking (managed by SessionManager)
    private var startingBalance: Int {
        return AppSettingsViewController.startingBankroll
    }
    private var initialBalance: Int = AppSettingsViewController.startingBankroll

    private let dealerHandView = DealerHandView()
    private let playerHandView = CompactPlayerHandView()
    /// All additional starting and split hands, in play order. The primary view is separate.
    private var splitHandViews: [CompactPlayerHandView] = []

    // Action buttons
    private let standButton = ActionButton(title: "Stand")
    private let doubleButton = ActionButton(title: "Double")
    private let splitButton = CircularActionButton(systemIconName: "arrow.triangle.branch")
    private let insuranceControl = InsuranceControl()
    private var rightButtonStack: UIStackView!
    private var newHandButton: UIButton!
    private var readyButton: UIButton!
    private var bonusStackView: UIStackView!
    private var bonusStackHeightConstraint: NSLayoutConstraint!
    private var bonusControlsBySpot: [[BonusBetControl]] = [[], []]
    private var bonusSpotByControl: [ObjectIdentifier: Int] = [:]
    private var selectedBettingSpot = 0
    private var bonusBetControls: [BonusBetControl] { bonusControlsBySpot.flatMap { $0 } }

    private let deckView = DeckView()
    private var cutCardView: PlayingCardView? // Visible cut card when dealt

    // Hands scroll view for split support
    private var handsScrollView: UIScrollView!
    private var handsContentStackView: UIStackView!
    private var playerHandWidthConstraint: NSLayoutConstraint!

    private var handsLeadingConstraint: NSLayoutConstraint!
    private var startingHandCount: Int { settingsManager.currentSettings.startingHandCount }
    private var roundHandViews: [CompactPlayerHandView] = []
    private var roundStartingSpots: [Int] = []
    private var roundPrimaryHand: CompactPlayerHandView { roundHandViews.first ?? playerHandView }
    private var startingHandViews: [CompactPlayerHandView] = []
    private var isPerformingAction = false
    private var isSettlingRound = false
    private var roundSettled = false
    private var roundID = UUID()
    private var roundWagerTotal = 0
    private var completedHandAnnouncements: Set<UUID> = []
    private var blackjackAnnouncements: Set<UUID> = []
    private var manuallyClearedSpots: Set<Int> = []
    private var insuranceBets: [Int: Int] = [:]
    private var rebetUnavailable = false

    // MARK: - Managers

    private var settingsManager: BlackjackSettingsManager!
    private var deckManager: BlackjackDeckManager!
    private var sessionManager: BlackjackSessionManager!
    private var gameStateManager: BlackjackGameStateManager!
    private var betManager: BlackjackBetManager!

    // MARK: - Helpers

    private var chipAnimator: ChipAnimationHelper!

    // MARK: - Settings Computed Properties (for backward compatibility)

    private var showTotals: Bool { settingsManager.currentSettings.showTotals }
    private var showDeckCount: Bool { settingsManager.currentSettings.showDeckCount }
    private var showCardCount: Bool { settingsManager.currentSettings.showCardCount }
    private var fixedHandType: FixedHandType? { settingsManager.currentSettings.fixedHandType }

    // MARK: - Deck Computed Properties (for backward compatibility)

    private var deck: [BlackjackHandView.Card] { deckManager.deck }
    private var runningCount: Int { deckManager.runningCount }
    private var shouldShuffleAfterHand: Bool { deckManager.shouldShuffleAfterHand }

    // MARK: - Session Computed Properties (for backward compatibility)

    private var sessionId: String? { sessionManager.sessionId }
    private var handCount: Int { sessionManager.handCount }
    private var blackjackMetrics: BlackjackGameplayMetrics { sessionManager.blackjackMetrics }

    // MARK: - Game State Computed Properties (for backward compatibility)

    private var gamePhase: PlayerControlStack.GamePhase {
        get { gameStateManager.gamePhase }
        set { gameStateManager.setGamePhase(newValue) }
    }

    private var hasPlayerHit: Bool { gameStateManager.hasPlayerHit }
    private var hasPlayerStood: Bool { gameStateManager.hasPlayerStood }
    private var hasPlayerDoubled: Bool { gameStateManager.hasPlayerDoubled }
    private var hasInsuranceBeenChecked: Bool { gameStateManager.hasInsuranceBeenChecked }
    private var playerDoubleDownCardIndex: Int? { gameStateManager.playerDoubleDownCardIndex }
    private var playerBusted: Bool {
        get { gameStateManager.playerBusted }
        set { gameStateManager.setPlayerBusted(newValue) }
    }

    private var hasMultipleHands: Bool { gameStateManager.hasMultipleHands }
    private var activeHandIndex: Int {
        get { gameStateManager.activeHandIndex }
        set { gameStateManager.setActiveHandIndex(newValue) }
    }
    private var playerHands: [BlackjackGameStateManager.PlayerHand] { gameStateManager.playerHands }

    // MARK: - Active-hand helpers

    /// Player hand views in the same play order as the state manager.
    private var allCompactPlayerHandViews: [CompactPlayerHandView] {
        return roundHandViews.isEmpty ? startingHandViews : roundHandViews
    }

    /// The hand view currently receiving player actions.
    private var activeHandView: CompactPlayerHandView {
        let idx = activeHandIndex
        let views = allCompactPlayerHandViews
        guard idx >= 0 && idx < views.count else { return playerHandView }
        return views[idx]
    }

    /// The state of the hand currently receiving player actions (nil only if hands aren't set up yet).
    private var activePlayerHand: BlackjackGameStateManager.PlayerHand? {
        return gameStateManager.playerHand(at: activeHandIndex)
    }

    private func handLabel(at index: Int) -> String {
        guard let hand = gameStateManager.playerHand(at: index) else { return "Hand \(index + 1)" }
        let group = hand.startingHandIndex
        let siblings = playerHands.enumerated().filter { $0.element.startingHandIndex == group }
        let suffix = siblings.count > 1 ? String(UnicodeScalar(65 + (siblings.firstIndex { $0.offset == index } ?? 0))!) : ""
        return "Hand \(group + 1)\(suffix)"
    }

    // MARK: - Bet Computed Properties (for backward compatibility)

    private var rebetEnabled: Bool {
        get { betManager.rebetEnabled }
        set { betManager.setRebetEnabled(newValue) }
    }
    private var rebetAmount: Int {
        get { betManager.rebetAmount }
        set { betManager.setRebetAmount(newValue) }
    }

    private var deckCount: Int = 1 // Number of decks (1, 2, 4, or 6)
    private var deckPenetration: Double? = nil // nil = full deck, -1.0 = random, otherwise percentage (0.5 = 50%, etc.)
    private var cutCardPosition: Int? = nil // Position in deck where cut card is placed (nil if no cut card)
    private var faceUpDoubleDown: Bool = false // Deal double down card face up instead of face down
    private var isDealingCards: Bool = false // Prevent multiple simultaneous calls to dealCards()
    private var isStartingDealingSequence: Bool = false // Prevent multiple simultaneous calls to startDealingSequence()
    private var cardsDrawnButNotDealt: Int = 0 // Track cards drawn but not yet visually dealt

    // Tip tracking
    private var hasShownPlaceBetTip: Bool = false
    private var hasShownTapToHitTip: Bool = false
    private var hasShownBonusBetsTip: Bool = false
    private var hasShownSettingsTip: Bool = false
    private var hasShownDragChipTip: Bool = false
    private var hasShownInsuranceTip: Bool = false
    private var hasShownTapReadyTip: Bool = false

    // Optional session to resume from
    private var resumingSession: GameSession?
    
    // Flag to prevent recursive calls to updateControls()
    private var isUpdatingControls: Bool = false

    // Custom initializer for resuming a session
    init(resumingSession: GameSession? = nil) {
        self.resumingSession = resumingSession
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    struct HandResult {
        let isWin: Bool
        let isPush: Bool
        let isBlackjack: Bool
        let playerTotal: Int
        let dealerTotal: Int
        
        var message: String {
            if isPush {
                if isBlackjack {
                    return "Both have blackjack! Push!"
                } else {
                    return "Push! Both have \(playerTotal)."
                }
            } else if isWin {
                if isBlackjack {
                    return dealerTotal > 21 ? "Blackjack! Dealer busts! You win!" : "Blackjack! You win!"
                } else {
                    return dealerTotal > 21 ? "Dealer busts! You win!" : "You win! \(playerTotal) beats \(dealerTotal)."
                }
            } else {
                if playerTotal > 21 && dealerTotal > 21 {
                    return "Both bust! Dealer wins."
                } else if playerTotal > 21 {
                    return "Bust! You went over 21. Dealer wins."
                } else {
                    return "Dealer wins! \(dealerTotal) beats \(playerTotal)."
                }
            }
        }
        
        var winOdds: Double {
            return isBlackjack ? 1.5 : 1.0
        }
    }
    
    var selectedChipValue: Int {
        return chipSelector.selectedValue
    }

    /// Spacing between split hands when displayed side by side
    private let handSpacing: CGFloat = 16
    /// Match multiplayer hand widths; scroll rather than shrinking cards on narrow screens.
    private var cardSizeMultiplier: CGFloat {
        CGFloat((settingsManager.currentSettings.cardSize ?? (traitCollection.userInterfaceIdiom == .pad ? .medium : .small)).multiplier)
    }
    private var splitHandWidth: CGFloat { (layoutMetrics.usesRegularMetrics ? 225 : 180) * cardSizeMultiplier }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Blackjack"

        // Disable interactive pop gesture to prevent accidental dismissal when dragging bets
        navigationController?.interactivePopGestureRecognizer?.isEnabled = false
        if #available(iOS 26.0, *) {
           navigationController?.interactiveContentPopGestureRecognizer?.isEnabled = false
        }

        // Initialize managers
        setupManagers()

        // Start session tracking
        startSession()

        // Register for app lifecycle notifications
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppWillResignActive),
            name: UIApplication.willResignActiveNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppWillTerminate),
            name: UIApplication.willTerminateNotification,
            object: nil
        )

        setupDealerHandView()
        setupBonusStackView()

        // Initialize chip animation helper after balanceView is created
        chipAnimator = ChipAnimationHelper(containerView: view, balanceView: balanceView)

        // Set the initial balance now that balanceView is created
        balance = initialBalance

        setupCompactPlayerHandView()
        setupActionButtons()

        // Apply loaded settings to UI
        dealerHandView.setTotalsHidden(!showTotals)
        playerHandView.setTotalsHidden(!showTotals)
        deckView.setCountLabelVisible(showDeckCount)
        deckView.setCardCountLabelVisible(showCardCount)

        // Initialize deck visual with correct card count (deckCount is now properly set from settings)
        deckView.setCardCount(52 * deckCount, animated: false)

        // Create and shuffle the deck after all UI is set up
        createAndShuffleDeck()

        resetGame()
        // Ensure controls are updated after initial setup
        updateControls()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard handsLeadingConstraint != nil else { return }
        updateBonusStackVisibility()
        let handCount = handsContentStackView.arrangedSubviews.count
        let viewportWidth = handsScrollView.bounds.width
        guard viewportWidth > 0 else { return }
        // Let the two normal spots fit without manufacturing overflow from padding.
        let minimumWidth = 160 * cardSizeMultiplier
        let handWidth = max(minimumWidth, min(splitHandWidth, (viewportWidth - 56) / CGFloat(min(2, max(1, handCount)))))
        dealerHandView.setDisplaySizeMultiplier(cardSizeMultiplier)
        allCompactPlayerHandViews.forEach { $0.setDisplaySizeMultiplier(cardSizeMultiplier) }
        for hand in handsContentStackView.arrangedSubviews {
            for constraint in hand.constraints where constraint.firstItem === hand && constraint.firstAttribute == .width && constraint.secondItem == nil {
                if abs(constraint.constant - handWidth) > 0.5 { constraint.constant = handWidth }
            }
        }
        let contentWidth = CGFloat(handCount) * handWidth + CGFloat(max(0, handCount - 1)) * handSpacing
        let inset = max(12, (viewportWidth - contentWidth) / 2)
        if abs(handsLeadingConstraint.constant - inset) > 0.5 { handsLeadingConstraint.constant = inset }
        let needsScrolling = contentWidth + 24 > viewportWidth + 0.5
        handsScrollView.isScrollEnabled = needsScrolling
        handsScrollView.alwaysBounceHorizontal = false
        handsScrollView.showsHorizontalScrollIndicator = needsScrolling
        if !needsScrolling && abs(handsScrollView.contentOffset.x) > 0.5 {
            handsScrollView.setContentOffset(.zero, animated: false)
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // Track screen visit for tip rules
        trackScreenVisit()
        // Show tips if appropriate
        showTips()
    }

    @MainActor deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    @objc private func handleAppWillResignActive() {
        // Pause the session timer when app becomes inactive
        pauseSessionTimer()
    }

    @objc private func handleAppDidEnterBackground() {
        // Pause the session timer when app enters background
        pauseSessionTimer()
    }

    @objc private func handleAppDidBecomeActive() {
        // Resume the session timer when app becomes active
        resumeSessionTimer()
    }

    @objc private func handleAppWillTerminate() {
        // Save session when app is about to terminate
        if hasActiveSession() {
            pauseSessionTimer() // Ensure we capture final active time
            saveCurrentSessionForced()
        }
    }

    private func pauseSessionTimer() {
        sessionManager.pauseSessionTimer()
    }

    private func resumeSessionTimer() {
        sessionManager.resumeSessionTimer()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)

        // Stop all tip observations
        stopAllTipObservations()

        // Save session if view controller is being dismissed (e.g., popped from navigation)
        if isMovingFromParent && hasActiveSession() {
            saveCurrentSessionForced()
        }
    }
    
    override func settingsButtonTapped() {
        showSettingsViewController()
    }
    
    // MARK: - Manager Setup

    private func setupManagers() {
        // Initialize settings manager
        settingsManager = BlackjackSettingsManager()
        settingsManager.delegate = self

        // Initialize deck manager with settings
        deckManager = BlackjackDeckManager(
            deckCount: settingsManager.currentSettings.deckCount,
            deckPenetration: settingsManager.currentSettings.deckPenetration,
            fixedHandType: settingsManager.currentSettings.fixedHandType
        )
        deckManager.delegate = self

        // Initialize session manager (with resuming session if available)
        sessionManager = BlackjackSessionManager(
            startingBalance: startingBalance,
            resumingSession: resumingSession
        )
        sessionManager.delegate = self

        // Initialize game state manager
        gameStateManager = BlackjackGameStateManager()
        gameStateManager.delegate = self

        // Initialize bet manager with settings
        betManager = BlackjackBetManager(
            rebetEnabled: settingsManager.currentSettings.rebetEnabled,
            rebetAmount: settingsManager.currentSettings.rebetAmount
        )
        betManager.delegate = self

        // Set initial balance from session manager
        initialBalance = sessionManager.currentBalance

        // Apply loaded settings to deck count (moved from loadSettings)
        deckCount = settingsManager.currentSettings.deckCount
        deckPenetration = settingsManager.currentSettings.deckPenetration
        rebetEnabled = settingsManager.currentSettings.rebetEnabled
        rebetAmount = settingsManager.currentSettings.rebetAmount
        faceUpDoubleDown = settingsManager.currentSettings.faceUpDoubleDown
    }
    
    private func toggleTotals() {
        settingsManager.toggleTotals()
        // UI updates handled in settingsDidChange delegate method
    }

    private func toggleDeckCount() {
        settingsManager.toggleDeckCount()
        // UI updates handled in settingsDidChange delegate method
    }

    private func setDeckCount(_ count: Int) {
        settingsManager.setDeckCount(count)
        // UI updates handled in settingsDidChange delegate method
        instructionLabel.showMessage("Deck count set to \(count)", shouldFade: true)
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
        let cs = ChipSelector()
        cs.delegate = self
        cs.onBetReturned = { [weak self] amount in
            guard let self = self else { return }
            self.balance += amount
        }
        return cs
    }

    private func setupDealerHandView() {
        dealerHandView.translatesAutoresizingMaskIntoConstraints = false
        dealerHandView.isUserInteractionEnabled = true // Enable for pan gesture
        view.addSubview(dealerHandView)

        NSLayoutConstraint.activate([
            dealerHandView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            dealerHandView.topAnchor.constraint(equalTo: instructionLabel.bottomAnchor, constant: 16)
        ])
    }

    private func setupBonusStackView() {
        bonusStackView = UIStackView()
        bonusStackView.translatesAutoresizingMaskIntoConstraints = false
        bonusStackView.axis = .horizontal
        bonusStackView.alignment = .fill
        bonusStackView.distribution = .fillEqually
        bonusStackView.spacing = 8

        // Configure insurance control (separate from bonus stack)
        configureInsuranceControl()

        view.addSubview(bonusStackView)

        // Position bonus stack at a fixed distance from instructionLabel (which is stable)
        // This keeps it completely stable regardless of how hands grow
        let fixedTopPosition = bonusStackView.topAnchor.constraint(
            equalTo: instructionLabel.bottomAnchor,
            constant: 200  // Fixed offset - adjust this value to position it between hands
        )
        fixedTopPosition.priority = .required
        
        // Optional: Lower priority constraints to try to maintain spacing from hands
        // These will be broken if they conflict with the fixed position
        let minSpacingFromDealer = bonusStackView.topAnchor.constraint(
            greaterThanOrEqualTo: dealerHandView.bottomAnchor,
            constant: 20
        )
        minSpacingFromDealer.priority = .defaultLow

        bonusStackHeightConstraint = bonusStackView.heightAnchor.constraint(equalToConstant: layoutMetrics.plainControlHeight)

        NSLayoutConstraint.activate([
            bonusStackView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            bonusStackView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            bonusStackHeightConstraint,
            fixedTopPosition,
            minSpacingFromDealer
        ])

        // After height constraint exists so updateBonusStackVisibility() can run
        setupBonusBetControls()
    }

    private func setupCompactPlayerHandView() {
        // Create the scroll view for hands
        handsScrollView = UIScrollView()
        handsScrollView.translatesAutoresizingMaskIntoConstraints = false
        handsScrollView.showsHorizontalScrollIndicator = true  // Show when content overflows (many cards)
        handsScrollView.showsVerticalScrollIndicator = false
        handsScrollView.alwaysBounceVertical = false
        handsScrollView.alwaysBounceHorizontal = false
        handsScrollView.bounces = true
        handsScrollView.isDirectionalLockEnabled = true
        handsScrollView.contentInsetAdjustmentBehavior = .never
        handsScrollView.isScrollEnabled = false
        handsScrollView.clipsToBounds = false
        view.addSubview(handsScrollView)
        handsContentStackView = UIStackView()
        handsContentStackView.translatesAutoresizingMaskIntoConstraints = false
        handsContentStackView.axis = .horizontal
        handsContentStackView.alignment = .bottom
        handsContentStackView.distribution = .fill
        handsContentStackView.spacing = handSpacing
        handsScrollView.addSubview(handsContentStackView)
        
        // Add player hand view to the stack
        playerHandView.translatesAutoresizingMaskIntoConstraints = false
        handsContentStackView.addArrangedSubview(playerHandView)

        // Configure tap action to trigger hit on the primary hand — only routes when
        // the primary is also the active hand.
        playerHandView.onTap = { [weak self] in
            guard let self = self else { return }
            guard self.gamePhase == .playerTurn, self.activeHandView === self.playerHandView else { return }
            self.playerHitTapped()
        }

        // Tapping the primary hand is allowed only when it's the active hand and not complete.
        playerHandView.canTap = { [weak self] in
            guard let self = self else { return false }
            guard self.gamePhase == .playerTurn, self.activeHandView === self.playerHandView else { return false }
            guard !self.isPerformingAction, let state = self.activePlayerHand else { return false }
            return !state.isComplete
        }

        // Configure the bet control with closures
        configurePlayerHandBetControl(playerHandView.betControl)

        // Set lower compression resistance on playerHandView so it compresses before balanceView
        playerHandView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)

        playerHandWidthConstraint = playerHandView.widthAnchor.constraint(equalToConstant: splitHandWidth)

        handsLeadingConstraint = handsContentStackView.leadingAnchor.constraint(equalTo: handsScrollView.contentLayoutGuide.leadingAnchor, constant: 20)
        NSLayoutConstraint.activate([
            // Scroll view constraints - edge to edge for better split hand visibility
            handsScrollView.topAnchor.constraint(equalTo: bonusStackView.bottomAnchor, constant: 32),
            handsScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            handsScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            handsScrollView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor, constant: -24),

            // Content stack view: pin to content layout guide (content size = stack width when split)
            handsContentStackView.topAnchor.constraint(equalTo: handsScrollView.contentLayoutGuide.topAnchor),
            handsContentStackView.bottomAnchor.constraint(equalTo: handsScrollView.contentLayoutGuide.bottomAnchor),
            handsLeadingConstraint,
            handsContentStackView.trailingAnchor.constraint(equalTo: handsScrollView.contentLayoutGuide.trailingAnchor, constant: -20),
            handsContentStackView.heightAnchor.constraint(equalTo: handsScrollView.frameLayoutGuide.heightAnchor),

            playerHandWidthConstraint
        ])
        playerHandView.handView.showsEmptyPlaceholders = false
        startingHandViews = [playerHandView]
        rebuildStartingHands(count: startingHandCount)
    }
    
    private func configurePlayerHandBetControl(_ betControl: PlainControl) {
        betControl.getSelectedChipValue = { [weak self] in
            guard let self = self, self.gamePhase == .waitingForBet || self.gamePhase == .readyToDeal else { return 0 }
            return self.selectedChipValue
        }
        betControl.getBalance = { [weak self] in
            return self?.balance ?? 200
        }
        betControl.onBetPlaced = { [weak self, weak betControl] amount in
            guard let self = self, let betControl = betControl else { return }
            // Prevent bet addition once hand has begun
            let canPlaceBet = self.gamePhase == .waitingForBet || self.gamePhase == .readyToDeal
            if !canPlaceBet {
                // Revert the bet addition by removing it
                betControl.betAmount -= amount
                HapticsHelper.lightHaptic()
                return
            }
            self.rebetUnavailable = false
            if let spot = self.startingHandViews.firstIndex(where: { $0.betControl === betControl }) { self.showSideBets(for: spot) }
            self.balance -= amount
            self.trackBet(amount: amount, isMainBet: true)
            self.checkBetStatus()

            // Dismiss place bet tip once user places their first bet (with 1 second delay)
            NNTipManager.shared.dismissTip(BlackjackTips.placeBetTip, afterDelay: 1.0)
        }
        betControl.onBetRemoved = { [weak self, weak betControl] amount in
            guard let self = self, let betControl = betControl else { return }
            self.balance += amount
            if self.gamePhase == .gameOver, betControl.betAmount == 0,
               let handIndex = self.allCompactPlayerHandViews.firstIndex(where: { $0.betControl === betControl }),
               let state = self.gameStateManager.playerHand(at: handIndex) {
                self.manuallyClearedSpots.insert(state.startingHandIndex)
            }
            if betControl.betAmount == 0, let spot = self.startingHandViews.firstIndex(where: { $0.betControl === betControl }) { self.refundSideBets(for: spot) }
            self.checkBetStatus()

            // Dismiss drag chip tip once user removes a bet
            NNTipManager.shared.dismissTip(BlackjackTips.drapChipTip)
        }
        betControl.addedBetCompletionHandler = { [weak self] in
            guard let self = self else { return }
            // Stop shimmer when bet is added
            // Don't call checkBetStatus() here - it's called explicitly in the flow
            self.updateBetShimmer()
        }
        betControl.canRemoveBet = { [weak self] in
            // Bet cannot be removed once hand has begun
            guard let self = self else { return true }
            return self.gamePhase == .waitingForBet || self.gamePhase == .readyToDeal || (self.gamePhase == .gameOver && !self.isSettlingRound)
        }
    }
    
    
    private func wireHand(_ hand: CompactPlayerHandView) {
        hand.setTotalsHidden(!showTotals)
        hand.handView.showsEmptyPlaceholders = false
        configurePlayerHandBetControl(hand.betControl)
        hand.onTap = { [weak self, weak hand] in
            guard let self = self, let hand = hand, self.activeHandView === hand else { return }
            self.playerHitTapped()
        }
        hand.canTap = { [weak self, weak hand] in
            guard let self = self, let hand = hand else { return false }
            return self.gamePhase == .playerTurn && !self.isPerformingAction && self.activeHandView === hand && self.activePlayerHand?.isComplete == false
        }
    }

    private func rebuildStartingHands(count: Int) {
        while startingHandViews.count > count {
            let hand = startingHandViews.removeLast()
            balance += hand.betControl.betAmount
            hand.betControl.betAmount = 0
            handsContentStackView.removeArrangedSubview(hand)
            hand.removeFromSuperview()
        }
        while startingHandViews.count < count {
            let hand = CompactPlayerHandView()
            hand.translatesAutoresizingMaskIntoConstraints = false
            hand.widthAnchor.constraint(equalToConstant: splitHandWidth).isActive = true
            wireHand(hand)
            startingHandViews.append(hand)
            handsContentStackView.addArrangedSubview(hand)
        }
        splitHandViews = Array(startingHandViews.dropFirst())
        for (index, hand) in startingHandViews.enumerated() {
            hand.configureTableSpot(title: "Hand \(index + 1)")
            hand.betControl.accessibilityIdentifier = "blackjackBet\(index + 1)"
            hand.betControl.accessibilityLabel = "Hand \(index + 1) bet"
            hand.setActive(false, animated: false)
        }
        handsScrollView.setContentOffset(.zero, animated: false)
        view.setNeedsLayout()
    }

    private func updateHandCaptions() {
        guard playerHands.count == allCompactPlayerHandViews.count else { return }
        for (index, hand) in allCompactPlayerHandViews.enumerated() {
            let state = playerHands[index]
            let status: String? = state.busted ? "Bust" : state.hasStood ? (state.hasDoubled ? "Doubled" : "Stand") : nil
            hand.configureTableSpot(title: handLabel(at: index), status: status)
            hand.setActive(gamePhase == .playerTurn && index == activeHandIndex && !isInsuranceAvailable)
        }
    }

    private func scrollToHand(_ handIndex: Int, animated: Bool) {
        view.layoutIfNeeded()
        guard hasMultipleHands && handsScrollView.isScrollEnabled else {
            handsScrollView.setContentOffset(.zero, animated: animated)
            return
        }
        view.layoutIfNeeded()
        guard allCompactPlayerHandViews.indices.contains(handIndex) else { return }
        let hand = allCompactPlayerHandViews[handIndex]
        let frame = handsScrollView.convert(hand.bounds, from: hand)
        let targetX = frame.midX - handsScrollView.bounds.width / 2
        let maxX = max(0, handsScrollView.contentSize.width - handsScrollView.bounds.width)
        handsScrollView.setContentOffset(CGPoint(x: max(0, min(targetX, maxX)), y: 0), animated: animated && !UIAccessibility.isReduceMotionEnabled)
    }

    private func setupActionButtons() {
        // Stand button action
        standButton.accessibilityIdentifier = "blackjackStand"
        doubleButton.accessibilityIdentifier = "blackjackDouble"
        splitButton.accessibilityIdentifier = "blackjackSplit"
        standButton.addTarget(self, action: #selector(playerStandTapped), for: .touchUpInside)

        // Double button action
        doubleButton.addTarget(self, action: #selector(playerDoubleTapped), for: .touchUpInside)

        // Split button action
        splitButton.addTarget(self, action: #selector(playerSplitTapped), for: .touchUpInside)

        // Set up New Hand button
        newHandButton = UIButton(type: .system)
        newHandButton.translatesAutoresizingMaskIntoConstraints = false
        newHandButton.setTitle("Next Hand", for: .normal)
        newHandButton.accessibilityIdentifier = "blackjackNewRound"
        newHandButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        newHandButton.backgroundColor = HardwayColors.surfaceGray
        newHandButton.setTitleColor(HardwayColors.primaryText, for: .normal)
        newHandButton.layer.cornerRadius = 16
        newHandButton.layer.borderWidth = 1.5
        newHandButton.layer.borderColor = HardwayColors.label.withAlphaComponent(0.35).cgColor
        newHandButton.isHidden = true
        newHandButton.alpha = 0
        newHandButton.addTarget(self, action: #selector(newHandTapped), for: .touchUpInside)

        // Set up Ready button with subtitle label for insurance status
        readyButton = UIButton(type: .system)
        readyButton.accessibilityIdentifier = "blackjackDeal"
        readyButton.translatesAutoresizingMaskIntoConstraints = false
        readyButton.setTitle("Ready?", for: .normal)
        readyButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        readyButton.backgroundColor = HardwayColors.surfaceGray
        readyButton.setTitleColor(HardwayColors.primaryText, for: .normal)
        readyButton.layer.cornerRadius = 16
        readyButton.layer.borderWidth = 1.5
        readyButton.layer.borderColor = HardwayColors.label.withAlphaComponent(0.35).cgColor
        readyButton.isHidden = false
        readyButton.alpha = 1
        readyButton.isEnabled = false
        readyButton.backgroundColor = HardwayColors.surfaceGray.withAlphaComponent(0.5)
        readyButton.setTitleColor(HardwayColors.label.withAlphaComponent(0.5), for: .normal)
        readyButton.layer.borderColor = HardwayColors.label.withAlphaComponent(0.2).cgColor
        readyButton.addTarget(self, action: #selector(readyTapped), for: .touchUpInside)
        
        // Add subtitle label for insurance status
        let insuranceStatusLabel = UILabel()
        insuranceStatusLabel.translatesAutoresizingMaskIntoConstraints = false
        insuranceStatusLabel.textAlignment = .center
        insuranceStatusLabel.font = .systemFont(ofSize: 10, weight: .regular)
        insuranceStatusLabel.textColor = HardwayColors.label.withAlphaComponent(0.7)
        insuranceStatusLabel.tag = 999 // Tag to find it later
        readyButton.addSubview(insuranceStatusLabel)
        
        NSLayoutConstraint.activate([
            insuranceStatusLabel.centerXAnchor.constraint(equalTo: readyButton.centerXAnchor),
            insuranceStatusLabel.topAnchor.constraint(equalTo: readyButton.titleLabel!.bottomAnchor, constant: 2),
            insuranceStatusLabel.leadingAnchor.constraint(greaterThanOrEqualTo: readyButton.leadingAnchor, constant: 4),
            insuranceStatusLabel.trailingAnchor.constraint(lessThanOrEqualTo: readyButton.trailingAnchor, constant: -4)
        ])

        // Create vertical stack for Stand and Double buttons in bottom right
        rightButtonStack = UIStackView()
        rightButtonStack.translatesAutoresizingMaskIntoConstraints = false
        rightButtonStack.axis = .vertical
        rightButtonStack.spacing = 8
        rightButtonStack.alignment = .fill
        rightButtonStack.distribution = .fillEqually

        // Add Stand and Double to stack
        rightButtonStack.addArrangedSubview(standButton)
        rightButtonStack.addArrangedSubview(doubleButton)

        view.addSubview(rightButtonStack)
        view.addSubview(newHandButton)
        view.addSubview(readyButton)

        // Set up split button on the right side
        splitButton.isHidden = true
        splitButton.alpha = 0
        view.addSubview(splitButton)
        
        // Set up insurance control on the left side (same pattern as split button)
        insuranceControl.isHidden = true
        insuranceControl.alpha = 0
        view.addSubview(insuranceControl)

        NSLayoutConstraint.activate([
            // Right button stack (Stand/Double) in bottom right corner
            rightButtonStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            rightButtonStack.bottomAnchor.constraint(equalTo: bottomBar.bottomAnchor),
            rightButtonStack.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            rightButtonStack.widthAnchor.constraint(equalToConstant: 120),

            // New Hand button in bottom RIGHT (same position as Stand/Double stack)
            newHandButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            newHandButton.bottomAnchor.constraint(equalTo: bottomBar.bottomAnchor),
            newHandButton.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            newHandButton.widthAnchor.constraint(equalToConstant: 120),

            // Ready button in bottom RIGHT (same position as New Hand button)
            readyButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            readyButton.bottomAnchor.constraint(equalTo: bottomBar.bottomAnchor),
            readyButton.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            readyButton.widthAnchor.constraint(equalToConstant: 120),

            // Split button positioned on right side
            splitButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            splitButton.centerYAnchor.constraint(equalTo: playerHandView.centerYAnchor, constant: 0),
            
            // Keep insurance centered above the player cards, clear of both betting spots.
            insuranceControl.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            insuranceControl.bottomAnchor.constraint(equalTo: playerHandView.handView.cardContainer.topAnchor, constant: -24)
        ])

        // Initially hide the Stand/Double stack
        rightButtonStack.isHidden = true
        rightButtonStack.alpha = 0
    }
    
    var balance: Int {
        get { sessionManager?.currentBalance ?? (balanceView.balance) }
        set {
            sessionManager?.currentBalance = newValue
            balanceView.balance = newValue
            chipSelector.updateAvailableChips(balance: newValue)
        }
    }
    
    private func startSession() {
        // Session is already initialized in setupManagers
        // Just start it if it's a new session
        if resumingSession == nil {
            sessionManager.startSession()
            GameAnalyticsEvent.blackjackGameStarted.log()
        }
    }

    private func recordBalanceSnapshot() {
        sessionManager.recordBalanceSnapshot()
    }
    
    private func trackBet(amount: Int, isMainBet: Bool) {
        sessionManager.trackBet(amount: amount, isMainBet: isMainBet)
        updateConcurrentBets()
    }
    
    private func updateConcurrentBets() {
        var concurrentCount = 0
        concurrentCount += allCompactPlayerHandViews.filter { $0.betControl.betAmount > 0 }.count
        for control in bonusBetControls {
            if control.betAmount > 0 { concurrentCount += 1 }
        }

        sessionManager.updateConcurrentBets(count: concurrentCount)
    }
    
    private func saveCurrentSession() -> GameSession? {
        return sessionManager.saveCurrentSession()
    }

    private func saveCurrentSessionForced() -> GameSession? {
        return sessionManager.saveCurrentSessionForced()
    }

    private func hasActiveSession() -> Bool {
        return sessionManager.hasActiveSession()
    }
    
    @objc private func shuffleTapped() {
        resetGame()
    }
    
    private func showCurrentGameDetails() {
        guard let snapshot = currentSessionSnapshot() else { return }
        let detailViewController = GameDetailViewController(session: snapshot)

        // Don't allow continuing from current session view (user is already playing)
        // The onContinueSession callback is intentionally left nil here

        navigationController?.pushViewController(detailViewController, animated: true)
    }
    
    private func showSettingsViewController() {
        let settingsViewController = BlackjackSettingsViewController()
        let navigationController = UINavigationController(rootViewController: settingsViewController)

        // Configure sheet presentation with detents
        if let sheet = navigationController.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            sheet.largestUndimmedDetentIdentifier = .medium
        }

        // Set callback to refresh UI when settings change
        settingsViewController.onSettingsChanged = { [weak self] in
            self?.refreshSettings()
        }

        // Set callback to show game details
        settingsViewController.onShowGameDetails = { [weak self] in
            navigationController.dismiss(animated: true) {
                self?.showCurrentGameDetails()
            }
        }

        settingsViewController.onHitATM = { [weak self] amount in
            guard let self = self else { return }
            navigationController.dismiss(animated: true) {
                self.hitATM(amount: amount)
            }
        }

        present(navigationController, animated: true)
    }
    
    private func refreshSettings() {
        // Reload settings from UserDefaults and notify delegate
        // This ensures all settings (including faceUpDoubleDown) are immediately applied
        settingsManager.loadSettings()
        settingsManager.delegate?.settingsDidChange(settingsManager.currentSettings)
    }
    
    private func hitATM(amount: Int) {
        balance += amount

        recordBalanceSnapshot()
        sessionManager.trackATMVisit(amount: amount)

        instructionLabel.showMessage(ATMWithdrawalPresenter.randomMessage(for: amount), shouldFade: true)
        HapticsHelper.successHaptic()
    }

    private func showTips() {
        // Priority 1: Place bet tip (highest priority - first thing users need to do)
        if NNTipManager.shared.shouldShowTip(BlackjackTips.placeBetTip),
           !hasShownPlaceBetTip,
           gamePhase == .waitingForBet {

            hasShownPlaceBetTip = true

            // Show tip anchored to the bottom of the chip selector
            NNTipManager.shared.showTip(
                BlackjackTips.placeBetTip,
                sourceView: playerHandView.betControl,
                in: self,
                pinToEdge: .top,
                offset: CGPoint(x: 0, y: -8),
                centerHorizontally: true
            )
            return // Always return after attempting to show this highest priority tip
        }
        
        // Priority 1.5: Tap Ready tip (show after bet is placed, before dealing)
        // Check if ready button should be visible (gamePhase == .readyToDeal and no insurance)
        let shouldShowReadyButton = gamePhase == .readyToDeal && !isInsuranceAvailable
        if NNTipManager.shared.shouldShowTip(BlackjackTips.tapReadyTip),
           !hasShownTapReadyTip,
           gamePhase == .readyToDeal,
           playerHandView.betControl.betAmount > 0,
           shouldShowReadyButton {
            
            // Don't show ready tip if bet tip is still showing - wait for it to dismiss first
            if NNTipManager.shared.isShowingTip(BlackjackTips.placeBetTip) {
                // Check again after the bet tip dismisses (1 second delay + animation time)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { [weak self] in
                    guard let self = self,
                          !self.hasShownTapReadyTip,
                          self.gamePhase == .readyToDeal,
                          self.playerHandView.betControl.betAmount > 0,
                          !self.readyButton.isHidden,
                          !NNTipManager.shared.isShowingTip(BlackjackTips.placeBetTip) else { return }
                    
                    self.hasShownTapReadyTip = true
                    NNTipManager.shared.showTip(
                        BlackjackTips.tapReadyTip,
                        sourceView: self.readyButton,
                        in: self,
                        pinToEdge: .top,
                        offset: CGPoint(x: 0, y: -8),
                        centerHorizontally: true
                    )
                }
            } else {
                // Bet tip is not showing, show ready tip immediately
                hasShownTapReadyTip = true
                
                // Small delay to ensure button is visible
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                    guard let self = self, !self.readyButton.isHidden else { return }
                    NNTipManager.shared.showTip(
                        BlackjackTips.tapReadyTip,
                        sourceView: self.readyButton,
                        in: self,
                        pinToEdge: .top,
                        offset: CGPoint(x: 0, y: -8),
                        centerHorizontally: true
                    )
                }
            }
            return // Return after successfully showing the tip
        }

        // Priority 2: Tap to hit tip (second priority - show during player's turn)
        if NNTipManager.shared.shouldShowTip(BlackjackTips.tapToHitTip),
           !hasShownTapToHitTip,
           gamePhase == .playerTurn,
           !hasMultipleHands {

            hasShownTapToHitTip = true

            // Show tip anchored to the top of the player hand view
            NNTipManager.shared.showTip(
                BlackjackTips.tapToHitTip,
                sourceView: playerHandView.handView.cardContainer,
                in: self,
                pinToEdge: .top,
                offset: CGPoint(x: 0, y: -8),
                centerHorizontally: true
            )
            return // Return after successfully showing the tip
        }

        // Priority 3: Bonus bets tip (third priority - show after 3 hands played)
        if NNTipManager.shared.shouldShowTip(BlackjackTips.bonusBetsTip),
           !hasShownBonusBetsTip,
           handCount >= 3,
           gamePhase == .waitingForBet,
           !bonusBetControls.isEmpty {

            hasShownBonusBetsTip = true

            // Show tip anchored to the bottom of the first bonus bet control
            if let firstBonusBet = bonusBetControls.first {
                NNTipManager.shared.showTip(
                    BlackjackTips.bonusBetsTip,
                    sourceView: firstBonusBet,
                    in: self,
                    pinToEdge: .top,
                    offset: CGPoint(x: 0, y: -8)
                )
            }
            return // Return after successfully showing the tip
        }

        // Priority 4: Drag chip tip (fourth priority - show after 5-6 hands)
        if NNTipManager.shared.shouldShowTip(BlackjackTips.drapChipTip),
           !hasShownDragChipTip,
           handCount >= 5,
           gamePhase == .waitingForBet,
           playerHandView.betControl.betAmount > 0 {

            hasShownDragChipTip = true

            // Show tip centered horizontally, anchored to the bet control
            NNTipManager.shared.showTip(
                BlackjackTips.drapChipTip,
                sourceView: playerHandView.betControl,
                in: self,
                pinToEdge: .top,
                offset: CGPoint(x: 0, y: -8),
                centerHorizontally: true
            )
            return // Return after successfully showing the tip
        }
        
        // Priority 5: Insurance tip (show when insurance becomes available for the first time)
        if NNTipManager.shared.shouldShowTip(BlackjackTips.insuranceTip),
           !hasShownInsuranceTip,
           isInsuranceAvailable,
           !insuranceControl.isHidden {

            hasShownInsuranceTip = true

            // Show tip anchored to the insurance control
            NNTipManager.shared.showTip(
                BlackjackTips.insuranceTip,
                sourceView: insuranceControl,
                in: self,
                pinToEdge: .top,
                offset: CGPoint(x: 0, y: -8)
            )
            return // Return after successfully showing the tip
        }
    }
    
    private func currentSessionSnapshot() -> GameSession? {
        return sessionManager.currentSessionSnapshot()
    }
    
    private func resetGame() {
        gameStateManager.resetToWaitingForBet()
        dealerHandView.clearCards()
        allCompactPlayerHandViews.forEach { $0.clearCards() }
        rebuildStartingHands(count: startingHandCount)
        cardsDrawnButNotDealt = 0
        createAndShuffleDeck()
        updateInstructionMessage()
        checkBetStatus()
    }

    @objc private func newHandTapped() {
        guard gamePhase == .gameOver, !isSettlingRound, !isPerformingAction else { return }
        HapticsHelper.lightHaptic()
        isPerformingAction = true
        newHandButton.isEnabled = false
        discardHandsToTopLeft { [weak self] in
            guard let self = self else { return }
            for (index, hand) in self.allCompactPlayerHandViews.enumerated() where !self.startingHandViews.contains(where: { $0 === hand }) {
                if let state = self.gameStateManager.playerHand(at: index), self.startingHandViews.indices.contains(state.startingHandIndex) {
                    let control = self.startingHandViews[state.startingHandIndex].betControl
                    control.setDirectBet(control.betAmount + hand.betControl.betAmount)
                }
                hand.betControl.betAmount = 0
                self.handsContentStackView.removeArrangedSubview(hand)
                hand.removeFromSuperview()
            }
            self.splitHandViews = Array(self.startingHandViews.dropFirst())
            self.roundID = UUID()
            self.isPerformingAction = false
            self.isDealingCards = false
            self.isStartingDealingSequence = false
            self.cardsDrawnButNotDealt = 0
            self.gameStateManager.resetToWaitingForBet()
            self.roundHandViews.removeAll()
            self.roundStartingSpots.removeAll()
            self.rebuildStartingHands(count: self.startingHandCount)
            self.applyRebetIfNeeded()
            self.checkBetStatus()
            self.updateInstructionMessage()
        }
    }

    private func checkBetStatus() {
        guard gamePhase == .waitingForBet || gamePhase == .readyToDeal else { return }
        let fundedSpots = startingHandViews.indices.filter { startingHandViews[$0].betControl.betAmount > 0 }
        if fundedSpots.count > 1 {
            for spot in startingHandViews.indices { refundSideBets(for: spot) }
        } else if let spot = fundedSpots.first {
            showSideBets(for: spot)
        }
        let isReady = !fundedSpots.isEmpty
        gameStateManager.setGamePhase(isReady ? .readyToDeal : .waitingForBet)
        updateControls()
        updateInstructionMessage()
    }

    @objc private func readyTapped() {
        // Dismiss tap ready tip when user taps ready button
        NNTipManager.shared.dismissTip(BlackjackTips.tapReadyTip)
        
        // Check if insurance is available and needs to be checked
        if isInsuranceAvailable {
            // Check dealer blackjack for insurance
            checkDealerBlackjackAfterInsurance()
            return
        }

        // Normal ready flow - only proceed if in readyToDeal phase
        guard gamePhase == .readyToDeal else { return }
        guard startingHandViews.contains(where: { $0.betControl.betAmount > 0 }) else { return }

        startDealingFromReady()
    }
    
    private func startDealingFromReady() {
        // Record balance before hand starts
        sessionManager.updateLastBalanceBeforeHand(balance)

        // Snapshot bet size before dealing
        for spot in startingHandViews.indices where startingHandViews[spot].betControl.betAmount == 0 { refundSideBets(for: spot) }
        roundStartingSpots = startingHandViews.indices.filter { startingHandViews[$0].betControl.betAmount > 0 }
        roundHandViews = roundStartingSpots.map { startingHandViews[$0] }
        if roundStartingSpots.count > 1 {
            for spot in startingHandViews.indices { refundSideBets(for: spot) }
        }
        let spotBets = startingHandViews.map { $0.betControl.betAmount }
        let bets = roundHandViews.map { $0.betControl.betAmount }
        let mainBet = bets.reduce(0, +)
        var totalBonusBet = 0
        for control in bonusBetControls {
            totalBonusBet += control.betAmount
        }
        let totalBetSize = mainBet + totalBonusBet
        roundWagerTotal = totalBetSize
        sessionManager.snapshotBetSize(totalBetSize)

        // Track bet for rebet functionality
        betManager.snapshotStartingBets(spotBets)
        roundID = UUID()
        roundSettled = false
        completedHandAnnouncements.removeAll()
        blackjackAnnouncements.removeAll()
        manuallyClearedSpots.removeAll()
        insuranceBets = [:]
        gameStateManager.beginRound(bets: bets, startingSpotIndices: roundStartingSpots)
        updateHandCaptions()
        
        // Check if we need to reshuffle before dealing
        if deck.count < 2 * (roundHandViews.count + 1) + 2 {
            gameStateManager.setGamePhase(.dealing)
            // updateControls() called by delegate
            instructionLabel.showMessage("Reshuffling deck...", shouldFade: false)

            // Reshuffle the deck
            createAndShuffleDeck()
            // deckView.setCardCount is called by deckWasShuffled delegate method

            // Wait for shuffle animation to complete (1.4s animation + small buffer)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in
                guard let self = self else { return }
                self.startDealingSequence()
            }
        } else {
            gameStateManager.setGamePhase(.dealing)
            // updateControls() and updateInstructionMessage() called by delegate
            startDealingSequence()
        }
    }
    
    private func startDealingSequence() {
        // Prevent multiple simultaneous calls
        guard !isStartingDealingSequence else {
            return
        }
        isStartingDealingSequence = true
        
        // Reset dealing flag before starting
        isDealingCards = false
        // Clear any existing cards
        dealerHandView.clearCards()
        allCompactPlayerHandViews.forEach { $0.clearCards() }
        // Clear insurance bet
        insuranceControl.betAmount = 0
        dealCards()
        
        // Reset flag after dealing completes (in dealCards completion)
    }
    
    private func setFixedHand(_ handType: FixedHandType?) {
        deckManager.setFixedHandType(handType)
        let message = handType == nil ? "Fixed hand disabled" : "Fixed hand: \(handTypeDescription(handType!))"
        instructionLabel.showMessage(message, shouldFade: true)
    }
    
    private func handTypeDescription(_ handType: FixedHandType) -> String {
        switch handType {
        case .perfectPair: return "Perfect Pair"
        case .coloredPair: return "Colored Pair"
        case .mixedPair: return "Mixed Pair"
        case .royalMatch: return "Royal Match"
        case .suitedCards: return "Suited Cards"
        case .regular: return "Regular Hand"
        case .aceUp: return "Ace Up"
        case .dealerBlackjack: return "Dealer BlackJack"
        case .random: return "Random"
        }
    }
    
    private func dealCards() {
        guard !isDealingCards else { return }
        isDealingCards = true
        let token = roundID
        let views = roundHandViews
        // Debug fixtures specify hand 1 and the dealer; remaining hands draw from the same shoe.
        var fixed: (BlackjackHandView.Card, BlackjackHandView.Card, BlackjackHandView.Card, BlackjackHandView.Card)?
        if let type = fixedHandType {
            let before = deckManager.cardsRemaining
            fixed = dealFixedHand(type: type)
            cardsDrawnButNotDealt += before - deckManager.cardsRemaining
        }
        var sequence: [(hand: CompactPlayerHandView?, card: BlackjackHandView.Card)] = []
        for pass in 0..<2 {
            for (index, hand) in views.enumerated() {
                let card: BlackjackHandView.Card
                if index == 0, let fixed = fixed { card = pass == 0 ? fixed.0 : fixed.1 }
                else { card = randomHandCard() }
                sequence.append((hand, card))
            }
            let dealerCard: BlackjackHandView.Card
            if let fixed = fixed { dealerCard = pass == 0 ? fixed.2 : fixed.3 }
            else { dealerCard = randomHandCard() }
            sequence.append((nil, dealerCard))
        }
        instructionLabel.showMessage("Dealing cards...", shouldFade: false)
        func dealNext(_ index: Int) {
            guard self.roundID == token else { return }
            guard index < sequence.count else {
                self.scrollToHand(0, animated: true)
                let cards = self.dealerHandView.currentCards
                self.peekForDealerBlackjack(dealerCard1: cards[0], dealerCard2: cards[1])
                return
            }
            let item = sequence[index]
            let origin = self.view.convert(self.deckView.deckCenter, from: self.deckView)
            if let hand = item.hand { hand.dealCard(item.card, from: origin, in: self.view) }
            else { self.dealerHandView.dealCard(item.card, from: origin, in: self.view) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { dealNext(index + 1) }
        }
        dealNext(0)
    }

    @objc private func playerHitTapped() {
        guard gamePhase == .playerTurn, !isPerformingAction else { return }
        
        // Dismiss tap to hit tip when user taps to hit (either via button or card tap)
        NNTipManager.shared.dismissTip(BlackjackTips.tapToHitTip)
        
        // If insurance is available, trigger insurance check instead of hitting
        if isInsuranceAvailable {
            checkDealerBlackjackAfterInsurance()
            return
        }
        
        executePlayerHit()
    }
    
    private func executePlayerHit() {
        guard !isPerformingAction, let state = activePlayerHand, !state.isComplete else { return }
        NNTipManager.shared.dismissTip(BlackjackTips.tapToHitTip)
        let index = activeHandIndex
        let hand = activeHandView
        let token = roundID
        isPerformingAction = true
        gameStateManager.setPlayerHit()
        scrollToHand(index, animated: true)
        hand.dealCard(randomHandCard(), from: view.convert(deckView.deckCenter, from: deckView), in: view)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self = self, self.roundID == token else { return }
            let total = self.calculateHandTotal(cards: hand.currentCards)
            self.gameStateManager.updatePlayerHand(at: index) {
                $0.busted = total > 21
                $0.hasStood = total == 21
            }
            self.isPerformingAction = false
            self.advanceToNextHandOrDealer()
        }
    }

    /// Legacy entry point — now funnels through `advanceToNextHandOrDealer()`.
    private func checkSplitHandsCompletion() {
        advanceToNextHandOrDealer()
    }
    
    @objc private func playerStandTapped() {
        guard gamePhase == .playerTurn, !isPerformingAction else { return }
        
        // If insurance is available, trigger insurance check instead of standing
        if isInsuranceAvailable {
            checkDealerBlackjackAfterInsurance()
            return
        }
        
        executePlayerStand()
    }
    
    private func executePlayerStand() {
        guard !isPerformingAction, activePlayerHand?.isComplete == false else { return }
        activeHandView.broadcastAction("Stand")
        gameStateManager.setPlayerStood()
        advanceToNextHandOrDealer()
    }

    @objc private func playerSplitTapped() {
        guard gamePhase == .playerTurn, !isPerformingAction else { return }

        // If insurance is available, check for dealer blackjack BEFORE allowing split
        if isInsuranceAvailable {
            checkDealerBlackjackAfterInsurance()
            return
        }

        // Split operates on whichever hand is currently active (supports re-splits).
        let sourceHandView = activeHandView
        let sourceIndex = activeHandIndex
        let splitRoundID = roundID
        guard let sourceState = activePlayerHand else { return }
        guard !sourceState.isComplete && !sourceState.hasHit && !sourceState.hasDoubled else { return }

        let cards = sourceHandView.currentCards
        guard cards.count == 2 else { return }
        guard cards[0].rank == cards[1].rank else { return }

        let betAmount = sourceHandView.betControl.betAmount
        guard betAmount > 0 else { return }

        // Max hands cap
        guard gameStateManager.canAddSplitHand(at: sourceIndex) else { return }

        // Check if player has enough balance to split
        if betAmount > balance {
            HapticsHelper.lightHaptic()
            return
        }

        isPerformingAction = true
        // Deduct the additional bet for the new split hand
        balance -= betAmount
        trackBet(amount: betAmount, isMainBet: true)
        roundWagerTotal += betAmount
        sessionManager.snapshotBetSize(roundWagerTotal)

        // Insert a new PlayerHand record right after the source hand.
        guard let newIndex = gameStateManager.appendSplitHand(fromHandIndex: sourceIndex, bet: betAmount) else {
            // Shouldn't happen — cap was checked above — but refund and bail if it does.
            balance += betAmount
            isPerformingAction = false
            return
        }

        sourceHandView.broadcastAction("Split!")
        // Also reset the source hand's bet-on-record to match its remaining bet control amount.
        gameStateManager.setBet(at: sourceIndex, bet: betAmount)

        // Create the new split hand view and wire it up.
        let newHandView = CompactPlayerHandView()
        newHandView.translatesAutoresizingMaskIntoConstraints = false
        newHandView.setTotalsHidden(!showTotals)

        wireHand(newHandView)
        newHandView.betControl.betAmount = betAmount

        // Insert into our tracking array at (newIndex - 1) — splitHandViews is 0-based relative
        // to the additional hands (doesn't include the primary).
        roundHandViews.insert(newHandView, at: newIndex)
        splitHandViews = Array(roundHandViews.dropFirst())

        // The card to transfer from the source hand → new hand.
        let secondCard = cards[1]
        let firstCard = cards[0]

        // Add to scroll stack and animate in.
        animateSplitHandIn(newHandView: newHandView, stackInsertIndex: handsContentStackView.arrangedSubviews.firstIndex(of: sourceHandView).map { $0 + 1 } ?? newIndex)

        // Seed the new hand with the card (hidden) so we can animate to its slot.
        newHandView.setCardsWithoutAnimation([secondCard])

        // Animate the second card from the source hand to the new hand.
        animateCardToSplitHand(card: secondCard, from: sourceHandView, to: newHandView, completion: { [weak self] in
            guard let self = self else { return }

            guard self.roundID == splitRoundID else { return }
            // Source hand now holds just the first card.
            sourceHandView.setCardsWithoutAnimation([firstCard])

            // New hand holds the transferred card.
            newHandView.setCardsWithoutAnimation([secondCard])
            if let firstCardView = newHandView.cardViewsForAnimation.first {
                firstCardView.alpha = 1
            }

            // Deal a fresh second card to the source hand (standard blackjack split rules).
            let deckCenter = self.view.convert(self.deckView.deckCenter, from: self.deckView)
            sourceHandView.dealCard(self.randomHandCard(), from: deckCenter, in: self.view)

            // After the replacement card lands, check for bust/21 on the source hand. The new
            // sibling gets its second card dealt the moment focus advances to it.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                guard let self = self else { return }
                guard self.roundID == splitRoundID else { return }
                self.isPerformingAction = false
                let total = self.calculateHandTotal(cards: sourceHandView.currentCards)
                if total > 21 {
                    self.gameStateManager.updatePlayerHand(at: sourceIndex) { $0.busted = true }
                    self.advanceToNextHandOrDealer()
                } else if total == 21 {
                    self.gameStateManager.updatePlayerHand(at: sourceIndex) { $0.hasStood = true }
                    self.advanceToNextHandOrDealer()
                } else {
                    self.updateControls()
                    self.updateInstructionMessage()
                }
            }
        })
    }
    
    private func animateSplitHandIn(newHandView: CompactPlayerHandView, stackInsertIndex: Int) {
        // Insert the new hand view into the horizontal stack at the correct spot so hands
        // stay in their play order. stackInsertIndex is the position in playerHands (>= 1).
        let safeIndex = min(stackInsertIndex, handsContentStackView.arrangedSubviews.count)
        handsContentStackView.insertArrangedSubview(newHandView, at: safeIndex)

        // Every hand in the stack uses a fixed splitHandWidth. On the first split we have to
        // swap out the primary hand's equal-width constraint; on subsequent splits it's
        // already fixed-width so we just need to pin the new view.
        if playerHandWidthConstraint.firstAttribute == .width && playerHandWidthConstraint.constant == 0 {
            // Still the "equal to scroll view" constraint — switch primary to a fixed width.
            playerHandWidthConstraint.isActive = false
            playerHandWidthConstraint = playerHandView.widthAnchor.constraint(equalToConstant: splitHandWidth)
            playerHandWidthConstraint.isActive = true
        }
        newHandView.widthAnchor.constraint(equalToConstant: splitHandWidth).isActive = true

        // Layout enables scrolling only if the added hand overflows the viewport.
        view.setNeedsLayout()

        // Start new hand at zero alpha for the fade-in animation
        newHandView.alpha = 0

        // Force layout to update content size
        view.layoutIfNeeded()

        // Animate split hand appearing
        UIView.animate(withDuration: 0.4, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0.5, options: [.curveEaseOut]) {
            newHandView.alpha = 1
        }

        // Apply active-hand highlight to whichever hand currently owns focus.
        let views = allCompactPlayerHandViews
        for (i, view) in views.enumerated() {
            view.setActive(i == activeHandIndex, animated: true)
        }

        // Update controls for split state
        updateHandCaptions()
        scrollToHand(activeHandIndex, animated: true)
        updateControls()
    }

    private func animateCardToSplitHand(card: BlackjackHandView.Card, from sourceHandView: CompactPlayerHandView, to targetHandView: CompactPlayerHandView, completion: @escaping () -> Void) {
        // Force layout to ensure accurate positions
        view.layoutIfNeeded()

        // Get the second card view from the source hand (index 1)
        let sourceCardViews = sourceHandView.cardViewsForAnimation
        guard sourceCardViews.count >= 2 else {
            // Fallback: just complete immediately if we can't find the card
            completion()
            return
        }

        let secondCardView = sourceCardViews[1]

        // Get source position (second card in the original hand)
        guard let sourceFrame = sourceHandView.getCardViewFrame(at: 1, in: view) else {
            completion()
            return
        }
        let sourceCenter = CGPoint(x: sourceFrame.midX, y: sourceFrame.midY)

        // Get target position from the actual card position in the split hand
        // The split hand should already have the card added (but hidden)
        let targetCardViews = targetHandView.cardViewsForAnimation
        guard targetCardViews.count >= 1 else {
            completion()
            return
        }

        // Hide the target card initially so we can animate to its position
        targetCardViews[0].alpha = 0

        // Force layout on target hand to get accurate position
        targetHandView.layoutIfNeeded()

        // Get the actual target frame of the first card in the split hand
        guard let targetFrame = targetHandView.getCardViewFrame(at: 0, in: view) else {
            completion()
            return
        }
        let targetCenter = CGPoint(x: targetFrame.midX, y: targetFrame.midY)

        // Get the transform of the target card
        let targetTransform = targetCardViews[0].transform

        // Create temporary card for animation
        let tempCard = PlayingCardView()
        if card.isCutCard {
            tempCard.configureCutCard()
        } else {
            tempCard.configure(rank: card.rank, suit: card.suit)
        }
        tempCard.setFaceDown(false, animated: false)

        // Apply shadow
        tempCard.layer.masksToBounds = false
        tempCard.layer.shadowColor = UIColor.black.cgColor
        tempCard.layer.shadowOpacity = 0.18
        tempCard.layer.shadowRadius = 6
        tempCard.layer.shadowOffset = CGSize(width: 0, height: 3)

        // Match the size and transform of the source card
        tempCard.bounds = CGRect(origin: .zero, size: sourceFrame.size)
        tempCard.center = sourceCenter
        tempCard.transform = secondCardView.transform

        view.addSubview(tempCard)

        // Hide the original second card immediately
        secondCardView.alpha = 0

        // Animate to target position
        UIView.animate(withDuration: 0.4, delay: 0.1, usingSpringWithDamping: 0.75, initialSpringVelocity: 0.3, options: [.curveEaseInOut]) {
            tempCard.center = targetCenter
            tempCard.transform = targetTransform // Match the target card's transform
        } completion: { _ in
            // Remove temporary card
            tempCard.removeFromSuperview()

            // Call completion to update the actual hands
            completion()
        }

        // Trigger haptic
        HapticsHelper.superLightHaptic()
    }

    private func switchFocusToHand(_ handIndex: Int) {
        guard hasMultipleHands, handIndex >= 0 && handIndex < playerHands.count else { return }
        guard activeHandIndex != handIndex else { return }

        // Deactivate the previously active hand view and activate the new one.
        let views = allCompactPlayerHandViews
        for (i, view) in views.enumerated() {
            view.setActive(i == handIndex, animated: true)
        }

        activeHandIndex = handIndex
        if let spot = activePlayerHand?.startingHandIndex { showSideBets(for: spot) }
        updateHandCaptions()
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .announcement, argument: "\(handLabel(at: handIndex)), your turn")
        }

        // Keep the page-control indicator in sync with the active hand.

        // Scroll to the correct hand
        scrollToHand(handIndex, animated: true)

        updateControls()
    }

    /// Single exit point from every player action. If the active hand is complete, advance to
    /// the next uncomplete hand (dealing a second card if it's a freshly-split hand with only
    /// one card). If no more hands remain, transition to the dealer's turn.
    private func advanceToNextHandOrDealer() {
        guard gamePhase == .playerTurn, !isInsuranceAvailable else { return }
        updateHandCaptions()
        guard activePlayerHand?.isComplete == true else {
            updateControls()
            updateInstructionMessage()
            return
        }
        if let state = activePlayerHand, completedHandAnnouncements.insert(state.id).inserted {
            let hand = activeHandView
            let cards = hand.currentCards
            gameStateManager.updatePlayerHand(at: activeHandIndex) { $0.completedCards = cards }
            if state.busted {
                hand.broadcastAction("Bust!")
                if hasMultipleHands && !cards.isEmpty {
                    let token = roundID
                    isPerformingAction = true
                    updateControls()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                        guard let self = self, self.roundID == token, self.activePlayerHand?.id == state.id else { return }
                        hand.discardCards(to: CGPoint(x: -100, y: -100), in: self.view) { [weak self] in
                            guard let self = self, self.roundID == token, self.activePlayerHand?.id == state.id else { return }
                            self.isPerformingAction = false
                            self.advanceToNextHandOrDealer()
                        }
                    }
                    return
                }
            } else if calculateHandTotal(cards: cards) == 21 && !state.hasDoubled {
                if !state.isFromSplit && isBlackjack(cards: cards) { announceBlackjack(for: hand, state: state) }
                else { hand.broadcastAction("21!") }
            }
        }
        if let next = gameStateManager.nextIncompleteHandIndex(after: activeHandIndex) {
            switchFocusToHand(next)
            let hand = activeHandView
            if hand.currentCards.count == 1 {
                let token = roundID
                isPerformingAction = true
                updateControls()
                hand.dealCard(randomHandCard(), from: view.convert(deckView.deckCenter, from: deckView), in: view)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                    guard let self = self, self.roundID == token else { return }
                    let total = self.calculateHandTotal(cards: hand.currentCards)
                    self.gameStateManager.updatePlayerHand(at: next) {
                        $0.busted = total > 21
                        $0.hasStood = total == 21
                    }
                    self.isPerformingAction = false
                    self.advanceToNextHandOrDealer()
                }
            } else {
                updateControls()
                updateInstructionMessage()
            }
        } else {
            gameStateManager.setGamePhase(.dealerTurn)
            startDealerTurn()
        }
    }

    @objc private func playerDoubleTapped() {
        guard gamePhase == .playerTurn, !isPerformingAction, let state = activePlayerHand, !state.isComplete else { return }
        if isInsuranceAvailable { checkDealerBlackjackAfterInsurance(); return }
        let hand = activeHandView
        guard hand.currentCards.count == 2, !state.hasHit, !state.hasDoubled else { return }
        let bet = hand.betControl.betAmount
        guard bet > 0, balance >= bet else { HapticsHelper.lightHaptic(); return }
        let index = activeHandIndex
        let token = roundID
        isPerformingAction = true
        balance -= bet
        hand.betControl.betAmount = bet * 2
        gameStateManager.setBet(at: index, bet: bet * 2)
        gameStateManager.setPlayerDoubled(cardIndex: 2)
        sessionManager.recordDoubleDown()
        hand.broadcastAction("Double!")
        trackBet(amount: bet, isMainBet: true)
        roundWagerTotal += bet
        sessionManager.snapshotBetSize(roundWagerTotal)
        scrollToHand(index, animated: true)
        let card = randomHandCard()
        let origin = view.convert(deckView.deckCenter, from: deckView)
        if faceUpDoubleDown { hand.dealCard(card, from: origin, in: view) }
        else { hand.dealCardFaceDown(card, from: origin, in: view) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self = self, self.roundID == token else { return }
            self.gameStateManager.updatePlayerHand(at: index) {
                $0.hasStood = true
                $0.busted = self.calculateHandTotal(cards: hand.currentCards) > 21
            }
            self.isPerformingAction = false
            self.advanceToNextHandOrDealer()
        }
    }

    private func startDealerTurn() {
        // Don't check pause here - if pause was tapped during dealer turn,
        // we want dealer to finish their turn, then pause at gameOver
        
        // First, reveal the dealer's face-down card
        dealerHandView.revealHoleCard(animated: true)

        let isPlayerBlackjack = allCompactPlayerHandViews.enumerated().allSatisfy { index, hand in
            playerHands[index].busted || (!playerHands[index].isFromSplit && isBlackjack(cards: hand.currentCards))
        }
        let needsDealerOutcome = bonusBetControls.contains { $0.betAmount > 0 && ($0.title == "Buster" || $0.title == "Lucky 7") }
        if isPlayerBlackjack && !needsDealerOutcome {
            // Player has blackjack - just check dealer's hand, don't let dealer play
            // Wait for hole card reveal, then immediately end game
            // Don't check pause - if pause was tapped, dealer should finish turn, then pause at gameOver
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.endGame()
            }
        } else {
            // Normal game - let dealer play their hand
            // Don't check pause - if pause was tapped, dealer should finish turn, then pause at gameOver
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                guard let self = self else { return }
                self.dealerPlay()
            }
        }
    }
    
    private func dealerPlay() {
        // Don't check pause here - if pause was tapped during dealer turn,
        // we want dealer to finish their turn, then pause at gameOver
        
        let dealerCards = dealerHandView.currentCards
        let dealerTotal = calculateHandTotal(cards: dealerCards)

        // Dealer must hit until they reach 17 or higher
        // Dealer must also hit on soft 17
        let isSoft17 = gameStateManager.isSoft17(cards: dealerCards)
        if dealerTotal < 17 || isSoft17 {
            // Dealer hits
            let deckCenter = view.convert(deckView.deckCenter, from: deckView)
            // Note: randomHandCard() already calls drawCard() internally, so deck count updates automatically
            dealerHandView.dealCard(randomHandCard(), from: deckCenter, in: view)

            // Wait for card animation, then check again
            // Don't check pause - if pause was tapped, dealer should finish turn, then pause at gameOver
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                guard let self = self else { return }
                self.dealerPlay()
            }
        } else {
            // Dealer stands (17 or higher, and not soft 17)
            // If split, reveal any double down cards across all hands.
            if hasMultipleHands {
                var cardsToReveal: [(view: CompactPlayerHandView, index: Int)] = []
                let allViews = allCompactPlayerHandViews
                for (i, handView) in allViews.enumerated() {
                    guard let handState = gameStateManager.playerHand(at: i), handState.hasDoubled else { continue }
                    let handCards = handView.currentCards
                    if handCards.count >= 2 {
                        // Double-down card is the last card on the hand.
                        cardsToReveal.append((view: handView, index: handCards.count - 1))
                    }
                }
                
                if !cardsToReveal.isEmpty {
                    // Reveal cards sequentially
                    var revealIndex = 0
                    func revealNext() {
                        guard revealIndex < cardsToReveal.count else {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                                self?.endGame()
                            }
                            return
                        }
                        
                        let cardToReveal = cardsToReveal[revealIndex]
                        cardToReveal.view.revealCard(at: cardToReveal.index, animated: true)
                        revealIndex += 1
                        
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                            revealNext()
                        }
                    }
                    
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        revealNext()
                    }
                } else {
                    // No double down cards to reveal
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                        self?.endGame()
                    }
                }
            } else {
                // Single hand - if player doubled down, reveal their face-down card before ending game
                if hasPlayerDoubled, let cardIndex = playerDoubleDownCardIndex {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                        guard let self = self else { return }
                        self.roundPrimaryHand.revealCard(at: cardIndex, animated: true)
                        // Wait for card flip animation, then end game
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                            self?.endGame()
                        }
                    }
                } else {
                    // No double down, end game immediately
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                        self?.endGame()
                    }
                }
            }
        }
    }
    
    private func endGame() {
        guard !roundSettled else { return }
        roundSettled = true
        isSettlingRound = true
        isPerformingAction = false
        gameStateManager.setGamePhase(.gameOver)
        let dealerCards = dealerHandView.currentCards
        var wins = 0
        var losses = 0
        var pushes = 0
        var netProfit = 0
        for (index, hand) in allCompactPlayerHandViews.enumerated() {
            guard let state = gameStateManager.playerHand(at: index) else { continue }
            if let cardIndex = state.doubleDownCardIndex { hand.revealCard(at: cardIndex, animated: true) }
            let result = gameStateManager.evaluate(playerCards: state.completedCards ?? hand.currentCards, dealerCards: dealerCards, isFromSplit: state.isFromSplit, busted: state.busted)
            let bet = state.bet
            let profit = result.isWin ? Int(Double(bet) * result.winOdds) : 0
            // The stake is still on the table. Credit profit exactly once.
            balance += result.credit(for: bet, retainingStake: true)
            netProfit += result.isWin ? profit : result.isPush ? 0 : -bet
            let status: String
            if result.isBlackjack { announceBlackjack(for: hand, state: state) }
            if result.isWin {
                wins += 1
                sessionManager.recordWin(isBlackjack: result.isBlackjack)
                status = result.isBlackjack ? "BJ +$\(profit)" : "Win +$\(profit)"
                chipAnimator.animateWinnings(for: hand.betControl, winAmount: profit, onBalanceUpdate: { _ in })
            } else if result.isPush {
                pushes += 1
                sessionManager.recordPush()
                status = "Push"
                if !result.isBlackjack { hand.broadcastAction("Push") }
            } else {
                losses += 1
                sessionManager.recordLoss()
                status = "Lose $\(bet)"
                chipAnimator.animateChipsAway(from: hand.betControl)
            }
            sessionManager.incrementHandCount()
            hand.configureTableSpot(title: handLabel(at: index), status: status)
            hand.setActive(false)
        }
        let parts = [(wins, "win"), (losses, "lose"), (pushes, "push")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }
        instructionLabel.showMessage(parts.joined(separator: " · ") + (netProfit == 0 ? "" : " · \(netProfit > 0 ? "+" : "−")$\(abs(netProfit))"), shouldFade: false)
        if netProfit != 0 { showBetResult(amount: abs(netProfit), isWin: netProfit > 0) }
        checkBusterBets(dealerCards: dealerCards)
        // Side bets belong only to starting hand 1, including its split descendants.
        checkLucky7Bets()
        sessionManager.updateSession()
        updateControls()
        // Wagers settle synchronously; chip animations are presentation only.
        isSettlingRound = false
        recordBalanceSnapshot()
        sessionManager.updateSession()
        updateControls()
        if shouldShuffleAfterHand { createAndShuffleDeck() }
    }

    private func discardHandsToTopLeft(completion: (() -> Void)? = nil) {
        // Animate cards further off-screen (beyond the top-left corner)
        let topLeftPoint = CGPoint(
            x: -100, // Well off-screen to the left
            y: -100  // Well off-screen above
        )
        
        let hands = allCompactPlayerHandViews.filter { !$0.currentCards.isEmpty }
        var remaining = hands.count + (dealerHandView.currentCards.isEmpty ? 0 : 1)
        guard remaining > 0 else { completion?(); return }
        func finished() {
            remaining -= 1
            if remaining == 0 { completion?() }
        }
        if !dealerHandView.currentCards.isEmpty {
            dealerHandView.discardCards(to: topLeftPoint, in: view, completion: finished)
        }
        for hand in hands { hand.discardCards(to: topLeftPoint, in: view, completion: finished) }
    }

    @objc private func dealerHitTapped() {
        if dealerHandView.revealHoleCard() {
            return
        }
        let deckCenter = view.convert(deckView.deckCenter, from: deckView)
        // Note: randomHandCard() already calls drawCard() internally, so deck count updates automatically
        dealerHandView.dealCard(randomHandCard(), from: deckCenter, in: view)
    }
    
    private func updateControls() {
        // Prevent recursive calls that could cause infinite loops
        guard !isUpdatingControls else { return }
        isUpdatingControls = true
        defer { isUpdatingControls = false }
        
        // Update button states based on game phase
        updateActionButtonsVisibility()
        updateStandButtonState()
        updateDoubleButtonState()
        updateSplitButtonVisibility()
        updateInsuranceButtonVisibility()

        // Lock bet once hand begins (prevent addition/removal)
        // Only allow changes in waitingForBet or readyToDeal
        let betLocked = (gamePhase != .waitingForBet && gamePhase != .readyToDeal) || isPerformingAction
        newHandButton.isEnabled = !isSettlingRound && !isPerformingAction
        updateBonusStackVisibility()
        let mainBetLocked = betLocked && !(gamePhase == .gameOver && !isSettlingRound)
        playerHandView.betControl.setBetRemovalDisabled(mainBetLocked)
        playerHandView.betControl.isEnabled = !mainBetLocked
        
        // Also disable every additional split hand's bet control if any exist
        for handView in startingHandViews + splitHandViews {
            handView.betControl.setBetRemovalDisabled(mainBetLocked)
            handView.betControl.isEnabled = !mainBetLocked
        }
        
        bonusBetControls.forEach { control in
            control.setBetRemovalDisabled(betLocked)
            control.isEnabled = !betLocked
        }
        
        // Update Ready button
        // Show "Continue" when insurance is available, "Ready?" when readyToDeal
        // Insurance is only available if it hasn't been checked yet
        let insuranceAvailable = isInsuranceAvailable

        // Determine if we should show the button
        let shouldShowReadyButton: Bool
        let shouldReadyBeEnabled: Bool
        let buttonTitle: String

        if insuranceAvailable {
            // Show continue button for insurance
            shouldShowReadyButton = true
            shouldReadyBeEnabled = true
            buttonTitle = "Continue"
        } else if gamePhase == .readyToDeal {
            // Show ready button when ready to deal
            shouldShowReadyButton = true
            shouldReadyBeEnabled = startingHandViews.contains { $0.betControl.betAmount > 0 }
            buttonTitle = "Ready?"
        } else {
            // Hide button in all other cases
            shouldShowReadyButton = false
            shouldReadyBeEnabled = false
            buttonTitle = "Ready?"
        }

        readyButton.setTitle(buttonTitle, for: .normal)
        
        // Update insurance status label
        updateInsuranceStatusLabel()
        
        if shouldShowReadyButton && readyButton.isHidden {
            // Show button with animation
            readyButton.isHidden = false
            readyButton.isEnabled = shouldReadyBeEnabled
            
            // Update insurance status label
            updateInsuranceStatusLabel()
            
            readyButton.setGameButtonStyle(enabled: shouldReadyBeEnabled)
            readyButton.fadeIn()
        } else if !shouldShowReadyButton && !readyButton.isHidden {
            // Hide button with animation
            readyButton.fadeOut()
        } else if shouldShowReadyButton && !readyButton.isHidden {
            // Button is already visible, just update styling and title if needed
            readyButton.isEnabled = shouldReadyBeEnabled
            // Use the computed buttonTitle (already set above)
            readyButton.setTitle(buttonTitle, for: .normal)
            
            // Update insurance status label
            updateInsuranceStatusLabel()
            
            readyButton.setGameButtonStyle(enabled: shouldReadyBeEnabled)
        }

        // Show tips based on game phase (called after ready button visibility is updated)
        showTips()

        // Update New Hand button visibility
        let shouldShowNewHandButton = gamePhase == .gameOver

        if shouldShowNewHandButton && newHandButton.isHidden {
            // Show button with animation
            newHandButton.isHidden = false
            newHandButton.fadeIn()
        } else if !shouldShowNewHandButton && !newHandButton.isHidden {
            // Hide button with animation
            newHandButton.fadeOut()
        }
        
        // Update shimmer based on current state
        updateBetShimmer()
    }

    private func updateActionButtonsVisibility() {
        // Show Stand/Double stack during player turn, but hide when insurance is available
        // Show New Hand button when game is over or ready to deal
        
        let shouldShowActionButtons = gamePhase == .playerTurn && !isInsuranceAvailable
        let shouldShowNewHandButton = gamePhase == .readyToDeal || gamePhase == .gameOver

        // Toggle between action buttons and new hand button
        if shouldShowActionButtons && rightButtonStack.isHidden {
            // Show action buttons
            rightButtonStack.isHidden = false
            rightButtonStack.fadeIn()
        } else if !shouldShowActionButtons && !rightButtonStack.isHidden {
            // Hide action buttons quickly
            rightButtonStack.fadeOut(duration: 0.15, hideOnComplete: true)
        }
    }

    private func updateStandButtonState() {
        // Stand button should be enabled during player's turn, but disabled when insurance is available
        let isEnabled = gamePhase == .playerTurn && !isPerformingAction && activePlayerHand?.isComplete == false && !isInsuranceAvailable
        standButton.isEnabled = isEnabled
        standButton.setDisabled(!isEnabled)
    }

    private func updateDoubleButtonState() {
        let state = activePlayerHand
        let enabled = gamePhase == .playerTurn && !isPerformingAction && !isInsuranceAvailable && state?.isComplete == false && state?.hasHit == false && state?.hasDoubled == false && activeHandView.currentCards.count == 2 && balance >= activeHandView.betControl.betAmount
        doubleButton.isEnabled = enabled
        doubleButton.setDisabled(!enabled)
    }

    private func updateSplitButtonVisibility() {
        let state = activePlayerHand
        let available = gamePhase == .playerTurn && !isInsuranceAvailable && state?.isComplete == false && state?.hasHit == false && state?.hasDoubled == false && gameStateManager.canPlayerSplit(cards: activeHandView.currentCards, balance: balance, betAmount: activeHandView.betControl.betAmount)
        splitButton.alpha = available ? 1 : 0
        splitButton.isHidden = !available
        splitButton.isEnabled = available && !isPerformingAction
    }

    private func updateInsuranceButtonVisibility() {
        // Use the centralized isInsuranceAvailable property to determine visibility
        let shouldShow = isInsuranceAvailable

        if shouldShow && insuranceControl.isHidden {
            insuranceControl.isHidden = false
            // Force layout update to apply constraints
            view.setNeedsLayout()
            view.layoutIfNeeded()

            insuranceControl.fadeIn()
        } else if !shouldShow && !insuranceControl.isHidden {
            insuranceControl.fadeOut()
        }
    }

    private func setupBonusBetControls() {
        bonusBetControls.forEach { $0.removeFromSuperview() }
        bonusControlsBySpot = [[], []]
        bonusSpotByControl.removeAll()
        for spot in 0..<2 {
            for type in settingsManager.currentSettings.selectedSideBets.prefix(2) {
                let control = BonusBetControl(title: type.displayName, description: "Hand \(spot + 1) · \(type.description)")
                bonusSpotByControl[ObjectIdentifier(control)] = spot
                configureBonusBetControl(control)
                control.accessibilityLabel = "Hand \(spot + 1), \(type.displayName)"
                bonusControlsBySpot[spot].append(control)
            }
        }
        showSideBets(for: selectedBettingSpot)
        updateBonusStackVisibility()
    }

    private func showSideBets(for spot: Int) {
        guard bonusControlsBySpot.indices.contains(spot) else { return }
        selectedBettingSpot = spot
        for child in bonusStackView.arrangedSubviews {
            bonusStackView.removeArrangedSubview(child)
            child.removeFromSuperview()
        }
        for control in bonusControlsBySpot[spot] { bonusStackView.addArrangedSubview(control) }
    }

    private func refundSideBets(for spot: Int) {
        for control in bonusControlsBySpot[spot] {
            balance += control.betAmount
            control.betAmount = 0
        }
    }

    private func updateBonusStackVisibility() {
        let betting = gamePhase == .waitingForBet || gamePhase == .readyToDeal
        let playingMultipleSpots = betting
            ? startingHandViews.filter { $0.betControl.betAmount > 0 }.count > 1
            : roundStartingSpots.count > 1
        let showSideBets = !bonusBetControls.isEmpty && !playingMultipleSpots
        bonusStackHeightConstraint.constant = showSideBets ? layoutMetrics.plainControlHeight : 0
        bonusStackView.isHidden = !showSideBets
    }
    
    private func configureBonusBetControl(_ control: BonusBetControl) {
        control.getSelectedChipValue = { [weak self] in
            return self?.selectedChipValue ?? 1
        }
        control.getBalance = { [weak self] in
            return self?.balance ?? 200
        }
        control.onBetPlaced = { [weak self, weak control] amount in
            guard let self = self, let control = control else { return }

            // Check if bonus bet can be placed in current game phase
            let canPlaceBonusBet = self.betManager.canPlaceBonusBet(gamePhase: self.gamePhase)
            let spot = self.bonusSpotByControl[ObjectIdentifier(control)] ?? 0
            let multipleSpotsFunded = self.startingHandViews.filter { $0.betControl.betAmount > 0 }.count > 1
            if !canPlaceBonusBet || multipleSpotsFunded || !self.startingHandViews.indices.contains(spot) || self.startingHandViews[spot].betControl.betAmount == 0 {
                control.betAmount -= amount
                HapticsHelper.lightHaptic()
                self.instructionLabel.showMessage("Place a main bet on hand \(spot + 1) first.", shouldFade: true)
                return
            }

            self.balance -= amount
            self.trackBet(amount: amount, isMainBet: false)

            // Dismiss bonus bets tip once user places their first bonus bet
            NNTipManager.shared.dismissTip(BlackjackTips.bonusBetsTip)
        }
        control.onBetRemoved = { [weak self] amount in
            guard let self = self else { return }
            self.balance += amount
        }
        control.canRemoveBet = { [weak self] in
            guard let self = self else { return true }
            return self.gamePhase == .waitingForBet || self.gamePhase == .readyToDeal
        }
    }
    
    private func checkDealerBlackjackAfterInsurance() {
        guard isInsuranceAvailable, !isPerformingAction else { return }
        NNTipManager.shared.dismissTip(BlackjackTips.insuranceTip)
        isPerformingAction = true
        gameStateManager.setInsuranceChecked()
        let dealerBlackjack = isBlackjack(cards: dealerHandView.currentCards)
        let wager = insuranceBets.values.reduce(0, +)
        insuranceBets.removeAll()
        if wager > 0 {
            if dealerBlackjack {
                balance += wager * 3
                chipAnimator.animateWinnings(for: insuranceControl, winAmount: wager * 2, onBalanceUpdate: { _ in })
                chipAnimator.animateBetCollection(for: insuranceControl, onBalanceUpdate: { _ in })
            } else {
                chipAnimator.animateChipsAway(from: insuranceControl)
            }
        }
        insuranceControl.fadeOut()
        if dealerBlackjack {
            dealerHandView.revealHoleCard(animated: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.endGame() }
        } else {
            revealNoDealerBlackjack()
            isPerformingAction = false
            beginPlayerActions()
        }
    }

    private func revealNoDealerBlackjack() {
        dealerHandView.playSpreadAnimation()
    }
    
    private func configureInsuranceControl() {
        // This control represents the sum of individually selected insurance wagers.
        insuranceControl.isUserInteractionEnabled = true
        insuranceControl.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(showInsuranceChoices)))
        insuranceControl.getSelectedChipValue = { 0 }
        insuranceControl.canRemoveBet = { false }
        insuranceControl.accessibilityLabel = "Choose insurance for each starting hand"
    }

    @objc private func showInsuranceChoices() {
        guard isInsuranceAvailable, !isPerformingAction else { return }
        let alert = UIAlertController(title: "Insurance", message: "Choose a hand to insure for half its starting wager. Pays 2:1 if the dealer has blackjack.", preferredStyle: .actionSheet)
        for (index, hand) in startingHandViews.enumerated() {
            guard roundStartingSpots.contains(index) else { continue }
            let amount = (betManager.startingBets.indices.contains(index) ? betManager.startingBets[index] : hand.betControl.betAmount) / 2
            let selected = insuranceBets[index] != nil
            let action = UIAlertAction(title: "\(selected ? "Remove" : "Insure") hand \(index + 1) · $\(amount)", style: .default) { [weak self] _ in
                guard let self = self, self.isInsuranceAvailable else { return }
                if let prior = self.insuranceBets.removeValue(forKey: index) {
                    self.balance += prior
                    self.roundWagerTotal -= prior
                } else if self.balance >= amount && amount > 0 {
                    self.insuranceBets[index] = amount
                    self.balance -= amount
                    self.roundWagerTotal += amount
                    self.trackBet(amount: amount, isMainBet: false)
                }
                self.insuranceControl.betAmount = self.insuranceBets.values.reduce(0, +)
                self.sessionManager.snapshotBetSize(self.roundWagerTotal)
                self.updateControls()
            }
            action.isEnabled = selected || (amount > 0 && balance >= amount)
            alert.addAction(action)
        }
        alert.addAction(UIAlertAction(title: "Done", style: .cancel))
        alert.popoverPresentationController?.sourceView = insuranceControl
        alert.popoverPresentationController?.sourceRect = insuranceControl.bounds
        present(alert, animated: true)
    }

    private func checkAndPayBonusBets() {
        let dealerCards = dealerHandView.currentCards
        let dealerUpcard = dealerCards.count >= 2 ? dealerCards[1] : nil
        for control in bonusBetControls {
            guard control.betAmount > 0 else { continue }
            let spot = bonusSpotByControl[ObjectIdentifier(control)] ?? 0
            let cards = startingHandViews[spot].currentCards
            guard cards.count >= 2 else { continue }
            let firstCard = cards[0]
            let secondCard = cards[1]

            // Skip Buster and Lucky 7 bets - they're handled separately after hand completes
            guard control.title != "Buster" && control.title != "Lucky 7" else { continue }
            
            // Evaluate the bonus bet
            let result = BlackjackBonusBetEvaluator.evaluate(
                betType: control.title ?? "",
                firstCard: firstCard,
                secondCard: secondCard,
                dealerUpcard: dealerUpcard
            )
            
            // Update metrics if provided
            if let metricsUpdate = result.metricsUpdate {
                sessionManager.updateBonusMetrics(
                    perfectPairs: metricsUpdate.perfectPairsWon,
                    coloredPairs: metricsUpdate.coloredPairsWon,
                    mixedPairs: metricsUpdate.mixedPairsWon,
                    royalMatches: metricsUpdate.royalMatchesWon,
                    suitedMatches: metricsUpdate.suitedMatchesWon
                )
            }
            
            if result.isWin {
                let betAmount = control.betAmount
                let winAmount = Int(Double(betAmount) * result.odds)

                // Track bonus win metrics
                sessionManager.recordBonusWin(amount: winAmount, type: control.title ?? "Unknown")

                // Show bet result container with bonus description
                let resultRoundID = roundID
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                    guard let self = self, self.roundID == resultRoundID, !self.isPerformingAction else { return }
                    self.showBetResult(amount: winAmount, isWin: true, showBonus: true, description: result.bonusDescription)
                }

                // Animate winnings from house to bonus bet control (offset), then both to balance
                animateBonusBetWinnings(for: control, betAmount: betAmount, winAmount: winAmount, odds: result.odds)
            } else {
                // Bonus bet lost - animate chips away
                animateChipsAway(from: control)
            }
        }
    }
    
    private func checkBusterBets(dealerCards: [BlackjackHandView.Card]) {
        // Buster bets: Win if dealer busts, with higher payouts for more cards
        let dealerTotal = calculateHandTotal(cards: dealerCards)
        let cardCount = dealerCards.count

        for control in bonusBetControls {
            guard control.title == "Buster" else { continue }
            guard control.betAmount > 0 else { continue }

            // Evaluate the Buster bet
            let result = BlackjackBonusBetEvaluator.evaluateBuster(
                dealerTotal: dealerTotal,
                dealerCardCount: cardCount
            )

            if result.isWin {
                let betAmount = control.betAmount
                let winAmount = Int(Double(betAmount) * result.odds)

                // Track bonus win metrics
                sessionManager.recordBonusWin(amount: winAmount, type: control.title ?? "Unknown")

                // Show bet result container with bonus description
                let resultRoundID = roundID
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                    guard let self = self, self.roundID == resultRoundID, !self.isPerformingAction else { return }
                    self.showBetResult(amount: winAmount, isWin: true, showBonus: true, description: result.bonusDescription)
                }

                // Animate winnings from house to bonus bet control (offset), then both to balance
                animateBonusBetWinnings(for: control, betAmount: betAmount, winAmount: winAmount, odds: result.odds)
            } else {
                // Buster bet lost - animate chips away
                animateChipsAway(from: control)
            }
        }
    }

    private func checkLucky7Bets() {
        // Lucky 7 bets: Evaluated after hand completes to count all 7s player receives
        for control in bonusBetControls {
            guard control.title == "Lucky 7" else { continue }
            guard control.betAmount > 0 else { continue }

            // Evaluate the Lucky 7 bet with all player cards
            let spot = bonusSpotByControl[ObjectIdentifier(control)] ?? 0
            let cards = allCompactPlayerHandViews.enumerated().filter { playerHands[$0.offset].startingHandIndex == spot }.flatMap { playerHands[$0.offset].completedCards ?? $0.element.currentCards }
            let result = BlackjackBonusBetEvaluator.evaluateLucky7Complete(playerCards: cards)

            if result.isWin {
                let betAmount = control.betAmount
                let winAmount = Int(Double(betAmount) * result.odds)

                // Track bonus win metrics
                sessionManager.recordBonusWin(amount: winAmount, type: control.title ?? "Unknown")

                // Show bet result container with bonus description
                let resultRoundID = roundID
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                    guard let self = self, self.roundID == resultRoundID, !self.isPerformingAction else { return }
                    self.showBetResult(amount: winAmount, isWin: true, showBonus: true, description: result.bonusDescription)
                }

                // Animate winnings from house to bonus bet control (offset), then both to balance
                animateBonusBetWinnings(for: control, betAmount: betAmount, winAmount: winAmount, odds: result.odds)
            } else {
                // Lucky 7 bet lost - animate chips away
                animateChipsAway(from: control)
            }
        }
    }
    
    private func clearBonusBetsIfNeeded() {
        // Note: Winning and losing bonus bets are handled in checkAndPayBonusBets()
        // This method is kept for any edge cases where bets weren't handled
        // (e.g., if playerCards.count < 2)
        for control in bonusBetControls {
            guard control.betAmount > 0 else { continue }
            // Only clear if not already handled by checkAndPayBonusBets
            // The delay ensures bonus bet animations complete first
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                guard let self = self else { return }
                if control.betAmount > 0 {
                    self.animateChipsAway(from: control)
                }
            }
        }
    }
    
    private func updateBetShimmer() {
        for hand in startingHandViews {
            if gamePhase == .waitingForBet && hand.betControl.betAmount == 0 { hand.betControl.shimmerTitleLabel() }
            else { hand.betControl.stopTitleShimmer() }
        }
    }

    private func updateInstructionMessage() {
        let betAmount = playerHandView.betControl.betAmount
        
        switch gamePhase {
        case .waitingForBet:
            if rebetUnavailable {
                instructionLabel.showMessage("Not enough balance to repeat all bets. Adjust your wagers.", shouldFade: false)
            } else if betAmount == 0 {
                instructionLabel.showMessage(startingHandCount > 1 ? "Bet on one or both spots to play." : "Place your bet to begin!", shouldFade: false)
            } else {
                instructionLabel.showMessage("Bet on one or both spots to play.", shouldFade: false)
            }
            
        case .readyToDeal:
            instructionLabel.showMessage("Tap 'Ready?' to deal the cards!", shouldFade: false)
            
        case .dealing:
            instructionLabel.showMessage("Dealing cards...", shouldFade: false)
            
        case .playerTurn:
            if hasMultipleHands, let currentState = activePlayerHand {
                let currentHand = activeHandView
                let cards = currentHand.currentCards
                let playerTotal = calculateHandTotal(cards: cards)
                let handLabel = handLabel(at: activeHandIndex)
                
                if currentState.hasDoubled {
                    instructionLabel.showMessage("\(handLabel): Double down!", shouldFade: false)
                } else if currentState.busted {
                    instructionLabel.showMessage("\(handLabel): Bust!", shouldFade: false)
                } else if playerTotal > 21 {
                    instructionLabel.showMessage("\(handLabel): Bust! You went over 21.", shouldFade: false)
                } else if playerTotal == 21 && !currentState.isFromSplit && cards.count == 2 {
                    instructionLabel.showMessage("\(handLabel): Blackjack!", shouldFade: false)
                } else if playerTotal == 21 {
                    instructionLabel.showMessage("\(handLabel): Perfect 21!", shouldFade: false)
                } else if playerTotal >= 17 && playerTotal <= 20 {
                    instructionLabel.showMessage("\(handLabel): \(playerTotal). Hit or stand?", shouldFade: false)
                } else if playerTotal >= 12 && playerTotal <= 16 {
                    instructionLabel.showMessage("\(handLabel): \(playerTotal). Dealer shows \(getDealerVisibleTotal()).", shouldFade: false)
                } else {
                    instructionLabel.showMessage("\(handLabel): \(playerTotal). Hit to improve!", shouldFade: false)
                }
            } else {
                let cards = roundPrimaryHand.currentCards
                let playerTotal = calculateHandTotal(cards: cards)
                
                if hasPlayerDoubled {
                    instructionLabel.showMessage("Double down! Waiting for dealer...", shouldFade: false)
                } else if playerTotal > 21 {
                    instructionLabel.showMessage("Bust! You went over 21.", shouldFade: false)
                } else if playerTotal == 21 && cards.count == 2 {
                    instructionLabel.showMessage("Blackjack! What a hand!", shouldFade: false)
                } else if playerTotal == 21 {
                    instructionLabel.showMessage("Perfect 21! Consider standing.", shouldFade: false)
                } else if playerTotal >= 17 && playerTotal <= 20 {
                    instructionLabel.showMessage("Strong hand at \(playerTotal). Hit or stand?", shouldFade: false)
                } else if playerTotal >= 12 && playerTotal <= 16 {
                    instructionLabel.showMessage("You have \(playerTotal). Dealer shows \(getDealerVisibleTotal()).", shouldFade: false)
                } else {
                    instructionLabel.showMessage("You have \(playerTotal). Hit to improve your hand!", shouldFade: false)
                }
            }
            
        case .dealerTurn:
            instructionLabel.showMessage("Dealer's turn...", shouldFade: false)
            
        case .gameOver:
            // Will be set when game ends
            break
        }
    }
    
    private func calculateHandTotal(cards: [BlackjackHandView.Card]) -> Int {
        return gameStateManager.calculateHandTotal(cards: cards)
    }
    
    private func getDealerVisibleTotal() -> Int {
        let dealerCards = dealerHandView.currentCards
        // Only count the visible card (second card, index 1)
        if dealerCards.count >= 2 {
            return calculateHandTotal(cards: [dealerCards[1]])
        } else if dealerCards.count == 1 {
            // Only one card visible (shouldn't happen, but handle it)
            return calculateHandTotal(cards: dealerCards)
        }
        return 0
    }
    
    // MARK: - Helper Methods
    
    /// Checks if a rank has a value of 10 (10, J, Q, K)
    private func isTenValueRank(_ rank: PlayingCardView.Rank) -> Bool {
        return rank == .ten || rank == .king || rank == .queen || rank == .jack
    }
    
    /// Checks if a hand is a blackjack (21 with exactly 2 cards: one Ace and one 10-value card)
    private func isBlackjack(cards: [BlackjackHandView.Card]) -> Bool {
        return gameStateManager.isBlackjack(cards: cards)
    }
    
    /// Peek for dealer blackjack when dealer's upcard is a 10-value card
    /// If dealer has blackjack, reveal hole card and end game immediately
    /// If not, play spread animation and continue with normal flow
    private func peekForDealerBlackjack(dealerCard1: BlackjackHandView.Card, dealerCard2: BlackjackHandView.Card) {
        // Check if dealer's upcard (second card) is a 10-value card
        guard isTenValueRank(dealerCard2.rank) else {
            // Not a 10-value card, continue with normal flow
            continueAfterDealing()
            return
        }
        
        // Upcard is a 10-value card, check if hole card is an Ace
        let hasDealerBlackjack = dealerCard1.rank == .ace
        
        if hasDealerBlackjack {
            // Dealer has blackjack - reveal hole card and end game
            dealerHandView.revealHoleCard(animated: true)
            
            // Reset dealing flags
            isDealingCards = false
            isStartingDealingSequence = false
            
            // Wait for hole card reveal animation, then end game
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                guard let self = self else { return }
                // Evaluate bonus bets before ending
                let playerCards = self.roundPrimaryHand.currentCards
                self.checkAndPayBonusBets()
                
                // End the game immediately
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                    guard let self = self else { return }
                    self.gameStateManager.setGamePhase(.gameOver)
                    self.endGame()
                }
            }
        } else {
            // No blackjack - play spread animation and continue with normal flow
            dealerHandView.playSpreadAnimation()
            continueAfterDealing()
        }
    }
    
    /// Continue with normal flow after dealing cards (bonus bets check and transition to player turn)
    private func continueAfterDealing() {
        isDealingCards = false
        isStartingDealingSequence = false
        checkAndPayBonusBets()
        gameStateManager.setGamePhase(.playerTurn)
        if isInsuranceAvailable {
            updateControls()
            instructionLabel.showMessage("Dealer shows an Ace. Choose insurance or continue.", shouldFade: false)
        } else { beginPlayerActions() }
    }

    private func announceBlackjack(for hand: CompactPlayerHandView, state: BlackjackGameStateManager.PlayerHand) {
        if blackjackAnnouncements.insert(state.id).inserted { hand.broadcastAction("Blackjack!") }
    }

    private func beginPlayerActions() {
        for (index, hand) in allCompactPlayerHandViews.enumerated() {
            if !playerHands[index].isFromSplit && isBlackjack(cards: hand.currentCards) {
                announceBlackjack(for: hand, state: playerHands[index])
                gameStateManager.updatePlayerHand(at: index) { $0.hasStood = true }
            }
        }
        if let spot = activePlayerHand?.startingHandIndex { showSideBets(for: spot) }
        updateHandCaptions()
        advanceToNextHandOrDealer()
        updateControls()
        updateInstructionMessage()
    }

    private var isInsuranceAvailable: Bool {
        !hasInsuranceBeenChecked && gamePhase == .playerTurn &&
        dealerHandView.currentCards.count >= 2 && dealerHandView.currentCards[1].rank == .ace &&
        dealerHandView.isHoleCardHidden()
    }

    /// Updates the insurance status label on the ready button
    private func updateInsuranceStatusLabel() {
        guard let insuranceStatusLabel = readyButton.viewWithTag(999) as? UILabel else { return }
        
        if isInsuranceAvailable {
            let hasInsuranceBet = insuranceControl.betAmount > 0
            insuranceStatusLabel.text = hasInsuranceBet ? "\(insuranceBets.count) insured" : "Insurance optional"
            insuranceStatusLabel.textColor = hasInsuranceBet ? 
                HardwayColors.label.withAlphaComponent(0.9) : 
                HardwayColors.label.withAlphaComponent(0.5)
        } else {
            insuranceStatusLabel.text = ""
        }
    }
    
    /// Evaluates the result of a hand against the dealer
    private func evaluateHandResult(playerCards: [BlackjackHandView.Card], 
                                   dealerCards: [BlackjackHandView.Card],
                                   playerBusted: Bool = false, isFromSplit: Bool = false) -> HandResult {
        let outcome = gameStateManager.evaluate(playerCards: playerCards, dealerCards: dealerCards, isFromSplit: isFromSplit, busted: playerBusted)
        return HandResult(isWin: outcome.isWin, isPush: outcome.isPush, isBlackjack: outcome.isBlackjack, playerTotal: outcome.playerTotal, dealerTotal: outcome.dealerTotal)
    }

    // MARK: - Deck Management
    
    private func createAndShuffleDeck() {
        // Animate cut card away
        UIView.animate(withDuration: 0.2) {
            self.cutCardView?.transform = CGAffineTransform(translationX: -200, y: 0).scaledBy(x: 0.5, y: 0.5)
        } completion: { _ in
            // Remove the cut card view when shuffling
            self.cutCardView?.removeFromSuperview()
            self.cutCardView = nil
        }

        // Delegate to deck manager
        deckManager.createAndShuffleDeck()
        // UI updates handled in deckWasShuffled delegate method
    }

    private func drawCard() -> BlackjackHandView.Card {
        return deckManager.drawCard()
        // Delegate callbacks will handle UI updates
    }

    private func animateCutCardOffScreen() {
        // Remove any existing cut card
        cutCardView?.removeFromSuperview()

        // Get deck center in view coordinates
        let deckCenter = view.convert(deckView.deckCenter, from: deckView)

        // Create the cut card view
        let newCutCardView = PlayingCardView()
        newCutCardView.configureCutCard()
        newCutCardView.translatesAutoresizingMaskIntoConstraints = false

        // Apply shadow
        newCutCardView.layer.masksToBounds = false
        newCutCardView.layer.shadowColor = UIColor.black.cgColor
        newCutCardView.layer.shadowOpacity = 0.25
        newCutCardView.layer.shadowRadius = 4
        newCutCardView.layer.shadowOffset = CGSize(width: 0, height: 2)

        // Add to view
        view.addSubview(newCutCardView)
        cutCardView = newCutCardView

        // Set up constraints - positioned to the left of dealer hand
        let cardHeight: CGFloat = 60
        let cardAspectRatio: CGFloat = 60.0 / 88.0
        NSLayoutConstraint.activate([
            newCutCardView.leadingAnchor.constraint(equalTo: instructionLabel.leadingAnchor),
            newCutCardView.topAnchor.constraint(equalTo: instructionLabel.bottomAnchor, constant: 16),
            newCutCardView.heightAnchor.constraint(equalToConstant: cardHeight),
            newCutCardView.widthAnchor.constraint(equalTo: newCutCardView.heightAnchor, multiplier: cardAspectRatio)
        ])

        // Force layout to get final position
        view.layoutIfNeeded()
        let finalCenter = newCutCardView.center

        // Calculate offset from deck to final position
        let offsetX = finalCenter.x - deckCenter.x
        let offsetY = finalCenter.y - deckCenter.y

        // Start with transform that moves it to deck position
        newCutCardView.transform = CGAffineTransform(translationX: -offsetX, y: -offsetY).scaledBy(x: 0.5, y: 0.5)
        newCutCardView.alpha = 0

        // Animate to final position (constraints will handle positioning, we just animate the transform away)
        UIView.animate(withDuration: 0.4, delay: 0.1, options: .curveEaseOut, animations: {
            newCutCardView.transform = .identity
            newCutCardView.alpha = 1.0
        })
    }
    
    private func dealFixedHand(type: FixedHandType) -> (BlackjackHandView.Card, BlackjackHandView.Card, BlackjackHandView.Card, BlackjackHandView.Card) {
        // Delegate to deck manager
        return deckManager.dealFixedHand(type: type)
    }

    private func randomHandCard() -> BlackjackHandView.Card {
        // Use the actual deck instead of random generation
        let card = drawCard()
        // Track that a card has been drawn but not yet visually dealt
        cardsDrawnButNotDealt += 1
        return card
    }
    
    func onCardDealt() {
        // Update deck count when card is visually dealt (not when drawn from deck)
        // This ensures the count decrements smoothly as each card appears
        // Decrement the counter for cards drawn but not yet dealt
        cardsDrawnButNotDealt = max(0, cardsDrawnButNotDealt - 1)
        // Calculate displayed count: actual remaining + cards drawn but not yet visually dealt
        let displayedCount = deckManager.cardsRemaining + cardsDrawnButNotDealt
        deckView.setCardCount(displayedCount, animated: false)
    }

    func onCardAnimationComplete(card: BlackjackHandView.Card) {
        // Update card count when card animation completes
        deckManager.updateCardCount(for: card)
        // UI updates handled in cardCountDidUpdate delegate method
    }
    
    // MARK: - Chip Animations
    
    private func animateBonusBetWinnings(for control: PlainControl, betAmount: Int, winAmount: Int, odds: Double) {
        // Credit and clear now so advancing hands never waits for visual effects.
        balance += betAmount + winAmount
        control.betAmount = 0
        guard control.superview != nil else { return }
        chipAnimator.animateBonusBetWinningsWithOffset(
            for: control,
            betAmount: betAmount,
            winAmount: betAmount + winAmount,
            offset: CGPoint(x: -35, y: 0),
            keepBetOnControl: true,
            onBalanceUpdate: { _ in }
        )
    }

    private func animateChipsAway(from control: PlainControl) {
        if control.superview == nil { control.betAmount = 0; return }
        chipAnimator.animateChipsAway(from: control)
    }

    // MARK: - Rebet Functionality

    private func applyRebetIfNeeded() {
        rebetUnavailable = false
        guard rebetEnabled else { return }
        let current = startingHandViews.map { $0.betControl.betAmount }
        guard let desired = betManager.rebetPlan(currentBets: current, balance: balance, excludedSpots: manuallyClearedSpots) else {
            rebetUnavailable = true
            instructionLabel.showMessage("Not enough balance to repeat all bets. Adjust your wagers.", shouldFade: false)
            return
        }
        balance += current.reduce(0, +) - desired.reduce(0, +)
        for (hand, amount) in zip(startingHandViews, desired) { hand.betControl.setDirectBet(amount) }
    }
}

// MARK: - UIButton Styling Extension

extension UIButton {
    /// Sets the game button style based on enabled state
    func setGameButtonStyle(enabled: Bool) {
        if enabled {
            self.backgroundColor = HardwayColors.surfaceGray
            self.setTitleColor(HardwayColors.primaryText, for: .normal)
            self.layer.borderColor = HardwayColors.label.withAlphaComponent(0.35).cgColor
        } else {
            self.backgroundColor = HardwayColors.surfaceGray.withAlphaComponent(0.5)
            self.setTitleColor(HardwayColors.label.withAlphaComponent(0.5), for: .normal)
            self.layer.borderColor = HardwayColors.label.withAlphaComponent(0.2).cgColor
        }
    }
}

// MARK: - Delegates

extension BlackjackGameplayViewController: ChipSelectorDelegate {
    func chipSelector(_ selector: ChipSelector, didSelectChipWithValue value: Int) {
    }
}

// MARK: - BlackjackSettingsManagerDelegate

extension BlackjackGameplayViewController: BlackjackSettingsManagerDelegate {
    func settingsDidChange(_ settings: BlackjackSettings) {
        let previousDeckCount = deckCount
        // Update local properties from settings
        deckCount = settings.deckCount
        deckPenetration = settings.deckPenetration

        faceUpDoubleDown = settings.faceUpDoubleDown

        // Update deck manager with new settings
        deckManager.deckCount = settings.deckCount
        deckManager.deckPenetration = settings.deckPenetration
        deckManager.setFixedHandType(settings.fixedHandType)

        // Update bet manager with new settings
        betManager.updateRebetSettings(enabled: settings.rebetEnabled, amount: settings.rebetAmount)

        // Update UI based on changed settings
        dealerHandView.setTotalsHidden(!settings.showTotals)
        playerHandView.setTotalsHidden(!settings.showTotals)
        for handView in splitHandViews {
            handView.setTotalsHidden(!settings.showTotals)
        }
        deckView.setCountLabelVisible(settings.showDeckCount)
        deckView.setCardCountLabelVisible(settings.showCardCount)

        // Reshuffle deck if deck count changed
        if previousDeckCount != settings.deckCount && (gamePhase == .waitingForBet || gamePhase == .readyToDeal) {
            createAndShuffleDeck()
        }

        // Changing settings must not drop wagers reserved on old controls.
        if gamePhase == .waitingForBet || gamePhase == .readyToDeal {
            for control in bonusBetControls { balance += control.betAmount; control.betAmount = 0 }
            if startingHandViews.count != startingHandCount {
                rebuildStartingHands(count: startingHandCount)
                selectedBettingSpot = 0
            }
            setupBonusBetControls()
            checkBetStatus()
        }

        configureNavigationBar()
        view.setNeedsLayout()
        updateControls()
    }
}

// MARK: - BlackjackDeckManagerDelegate

extension BlackjackGameplayViewController: BlackjackDeckManagerDelegate {
    func deckWasShuffled(cardCount: Int) {
        // Update deck view with new card count
        deckView.setCardCount(cardCount, animated: true)
        deckView.updateCardCountLabel(runningCount: 0, trueCount: 0)
        instructionLabel.showMessage("Deck reshuffled!", shouldFade: true)
    }

    func cutCardWasReached() {
        // Animate cut card off-screen
        animateCutCardOffScreen()
        instructionLabel.showMessage("Cut card reached.", shouldFade: true)
    }

    func cardCountDidUpdate(running: Int, trueCount: Int) {
        // Update the deck view with new card count
        deckView.updateCardCountLabel(runningCount: running, trueCount: trueCount)
    }

    func deckCountDidChange(remaining: Int) {
        // Update deck view with the actual remaining count from deck manager
        deckView.setCardCount(remaining, animated: false)
    }
}

// MARK: - BlackjackSessionManagerDelegate

extension BlackjackGameplayViewController: BlackjackSessionManagerDelegate {
    func sessionDidStart(id: String) {
        // Session started - no UI update needed
    }

    func sessionWasSaved(session: GameSession) {
        // Session saved - could show a notification if desired
    }

    func metricsDidUpdate(metrics: BlackjackGameplayMetrics) {
        // Metrics updated - could refresh any metrics UI if needed
    }

    func balanceDidChange(from oldBalance: Int, to newBalance: Int) {
        // Balance change is already handled through the balance property setter
        // This callback is available for any additional balance change reactions
    }

    func handCountDidChange(count: Int) {
        // Hand count updated - could update UI if displaying hand count
    }
}

// MARK: - BlackjackGameStateManagerDelegate

extension BlackjackGameplayViewController: BlackjackGameStateManagerDelegate {
    func gamePhaseDidChange(from oldPhase: PlayerControlStack.GamePhase, to newPhase: PlayerControlStack.GamePhase) {
        // Game phase changed - update controls and instruction message
        updateControls()
        updateInstructionMessage()
    }

    func playerActionStateDidChange() {
        // Player action state changed - update controls
        updateControls()
    }

    func splitStateDidChange(isSplit: Bool, activeHandIndex: Int) {
        // Keep the active-hand highlight in sync.
        let views = allCompactPlayerHandViews
        for (i, handView) in views.enumerated() {
            handView.setActive(gamePhase == .playerTurn && i == activeHandIndex, animated: true)
        }
    }
}

// MARK: - BlackjackBetManagerDelegate

extension BlackjackGameplayViewController: BlackjackBetManagerDelegate {
    func rebetAmountDidUpdate(amount: Int) {
        // Save updated rebet amount to UserDefaults
        UserDefaults.standard.set(amount, forKey: BlackjackSettingsKeys.rebetAmount)
    }

    func betWasPlaced(amount: Int, isMainBet: Bool) {
        // Bet placement is handled in individual controls
        // This callback is available for any additional bet tracking
    }

    func betWasRemoved(amount: Int) {
        // Bet removal is handled in individual controls
        // This callback is available for any additional tracking
    }
}
