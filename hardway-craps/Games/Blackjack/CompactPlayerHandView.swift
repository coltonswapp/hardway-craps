//
//  CompactPlayerHandView.swift
//  hardway-craps
//
//  Experimental compact hand layout: smaller cards, left-aligned total, compact bet control.
//

import UIKit

final class CompactPlayerHandView: UIView {

  private static let compactScale: CGFloat = 0.55
  private static let compactHandHeight: CGFloat = 140
  private static let compactHandWidth: CGFloat = 160
  private static let betControlWidth: CGFloat = 110
  private static let betControlHeight: CGFloat = 40

  /// Debug: background colors for layout inspection. Set to non-nil to show.
  private static let debugTotalBackground: UIColor? = nil
  private static let debugCardContainerBackground: UIColor? = nil
  private static let debugContentStackBackground: UIColor? = nil
  private static let debugBetControlBackground: UIColor? = nil

  let betControl: PlainControl
  let handView: BlackjackHandView

  private let totalLabel = UILabel()
  private var hidesCompactTotal = false
  private var tableCaption: UILabel?
  private var tableTitle = ""
  private var tableStatus: String?
  private var activeAtTable = false
  private let activeDot: UIView = {
    let dot = UIView()
    dot.isHidden = true
    dot.isUserInteractionEnabled = false
    dot.layer.cornerRadius = 3
    return dot
  }()
  private let radarRings = [CAShapeLayer(), CAShapeLayer()]


  /// Opt-in single-player presentation; multiplayer keeps its existing seat chrome.
  func configureTableSpot(title: String, status: String? = nil) {
    tableTitle = title
    tableStatus = status
    if tableCaption == nil {
      let label = UILabel()
      label.translatesAutoresizingMaskIntoConstraints = false
      label.font = .systemFont(ofSize: 11, weight: .regular)
      label.textAlignment = .center
      label.adjustsFontSizeToFitWidth = true
      label.minimumScaleFactor = 0.8
      addSubview(label)
      NSLayoutConstraint.activate([
        label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
        label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
        label.topAnchor.constraint(equalTo: betControl.bottomAnchor, constant: 4),
        label.heightAnchor.constraint(equalToConstant: 18)
      ])
      tableCaption = label
      addSubview(activeDot)
      for ring in radarRings {
        ring.fillColor = UIColor.clear.cgColor
        ring.lineWidth = 1
        ring.opacity = 0
        activeDot.layer.insertSublayer(ring, at: 0)
      }
      NotificationCenter.default.addObserver(self, selector: #selector(updateRadarPulse), name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
      registerForTraitChanges([UITraitUserInterfaceStyle.self, GameThemeRevision.self]) { (hand: CompactPlayerHandView, _: UITraitCollection) in
        hand.updateTableCaption()
      }
      constraints.first { $0.firstItem === betControl && $0.firstAttribute == .bottom }?.constant = -26
      invalidateIntrinsicContentSize()
    }
    updateTableCaption()
  }

  func setActive(_ active: Bool, animated: Bool = true) {
    guard activeAtTable != active else { return }
    activeAtTable = active
    updateTableCaption()
    updateRadarPulse()
    let changes = { self.transform = active ? CGAffineTransform(scaleX: 1.12, y: 1.12) : .identity }
    if animated && !UIAccessibility.isReduceMotionEnabled {
      UIView.animate(withDuration: 0.25, delay: 0, options: [.beginFromCurrentState, .curveEaseInOut], animations: changes)
    } else { changes() }
  }

  private func updateTableCaption() {
    let prefix = ""
    tableCaption?.text = prefix + tableTitle + (tableStatus.map { " · " + $0 } ?? "")
    let text = prefix + tableTitle + (tableStatus.map { " · " + $0 } ?? "")
    let caption = NSMutableAttributedString(string: text, attributes: [.foregroundColor: HardwayColors.primaryText.withAlphaComponent(activeAtTable ? 0.65 : 0.35)])
    tableCaption?.attributedText = caption
    tableCaption?.accessibilityLabel = tableTitle + (activeAtTable ? ", your turn" : "") + (tableStatus.map { ", " + $0 } ?? "")
    activeDot.isHidden = !activeAtTable
    activeDot.backgroundColor = HardwayColors.accent
    for ring in radarRings { ring.strokeColor = HardwayColors.accent.resolvedColor(with: traitCollection).cgColor }
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard let caption = tableCaption else { return }
    let textWidth = min(caption.bounds.width, caption.intrinsicContentSize.width)
    activeDot.bounds = CGRect(x: 0, y: 0, width: 6, height: 6)
    activeDot.center = CGPoint(x: caption.frame.midX - textWidth / 2 - 9, y: caption.frame.midY)
    for ring in radarRings {
      ring.frame = activeDot.bounds
      ring.path = UIBezierPath(ovalIn: activeDot.bounds.insetBy(dx: -1, dy: -1)).cgPath
    }
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    updateRadarPulse()
  }

  @objc private func updateRadarPulse() {
    guard activeAtTable, window != nil, !UIAccessibility.isReduceMotionEnabled else {
      radarRings.forEach { $0.removeAnimation(forKey: "radar") }
      return
    }
    for (index, ring) in radarRings.enumerated() where ring.animation(forKey: "radar") == nil {
      let scale = CABasicAnimation(keyPath: "transform.scale")
      scale.fromValue = 1
      scale.toValue = 3.5
      let opacity = CABasicAnimation(keyPath: "opacity")
      opacity.fromValue = 0.6
      opacity.toValue = 0
      let pulse = CAAnimationGroup()
      pulse.animations = [scale, opacity]
      pulse.duration = 1.8
      pulse.repeatCount = .infinity
      pulse.beginTime = CACurrentMediaTime() + Double(index) * 0.9
      pulse.timingFunction = CAMediaTimingFunction(name: .easeOut)
      ring.add(pulse, forKey: "radar")
    }
  }
  private var betHeightConstraint: NSLayoutConstraint?

  private var contentStackView: UIStackView?

  var onTap: (() -> Void)? {
    didSet { handView.onTap = onTap }
  }

  var canTap: (() -> Bool)? {
    didSet { handView.canTap = canTap }
  }

  var currentCards: [BlackjackHandView.Card] {
    return handView.currentCards
  }

  var cardViewsForAnimation: [PlayingCardView] {
    return handView.cardViewsForAnimation
  }

  func getCardViewFrame(at index: Int, in targetView: UIView) -> CGRect? {
    return handView.getCardViewFrame(at: index, in: targetView)
  }

  /// Suit icon scale for cards (1.0 = full size). Smaller values give a more compact look.
  private static let compactSuitScale: CGFloat = 0.6
  /// Less padding around value and suit on the card face (default elsewhere is 8).
  private static let compactCardPadding: CGFloat = 4

  /// Scale down cards when many are dealt so 5–7+ fit in the compact width. 1.0 for ≤4 cards, then step down.
  private static func countBasedScaleFactor(for cardCount: Int) -> CGFloat {
    switch cardCount {
    case 0...4: return 1.0
    case 5: return 0.88
    case 6: return 0.78
    case 7: return 0.70
    default: return max(0.6, 0.70 - CGFloat(cardCount - 7) * 0.05)
    }
  }

  init(mpChipStyle: MPSmallBetChipStyle? = nil) {
    betControl = PlainControl(title: "Bet", mpChipStyle: mpChipStyle)
    handView = BlackjackHandView(
      stackDirection: .down,
      hidesFirstCard: false,
      scale: Self.compactScale,
      suitScale: Self.compactSuitScale,
      cardPadding: Self.compactCardPadding,
      valueScale: 0.75
    )
    super.init(frame: .zero)
    handView.countBasedScaleFactor = { Self.countBasedScaleFactor(for: $0) }
    handView.showsEmptyPlaceholders = true
    setupView()

    // Configure bet control: centered title that shifts left when bet is placed
    betControl.title = "Bet"
    betControl.shouldAnimateTitleShift = true
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func setDisplaySizeMultiplier(_ multiplier: CGFloat) {
    guard handView.displaySizeMultiplier != multiplier else { return }
    handView.setDisplaySizeMultiplier(multiplier)
    invalidateIntrinsicContentSize()
    setNeedsLayout()
  }

  override var intrinsicContentSize: CGSize {
    CGSize(width: Self.compactHandWidth, height: (handView.displaySizeMultiplier - 1) * 110 + (tableCaption == nil ? Self.compactHandHeight : Self.compactHandHeight + 24) + (layoutMetrics.usesRegularMetrics ? 15 : 0))
  }

  private func setupView() {
    handView.translatesAutoresizingMaskIntoConstraints = false
    handView.isUserInteractionEnabled = true
    isUserInteractionEnabled = true
    handView.setTotalsHidden(true)
    addSubview(handView)

    totalLabel.translatesAutoresizingMaskIntoConstraints = false
    totalLabel.font = .systemFont(ofSize: 18, weight: .semibold)
    totalLabel.textColor = HardwayColors.primaryText
    totalLabel.textAlignment = .center
    totalLabel.text = "0"
    if let bg = Self.debugTotalBackground { totalLabel.backgroundColor = bg }
    totalLabel.layer.cornerRadius = 4
    totalLabel.clipsToBounds = true
    addSubview(totalLabel)

    betControl.translatesAutoresizingMaskIntoConstraints = false
    if let bg = Self.debugBetControlBackground { betControl.backgroundColor = bg }
    betControl.layer.cornerRadius = 18
    addSubview(betControl)

    if let bg = Self.debugCardContainerBackground { handView.cardContainer.backgroundColor = bg }
    handView.cardContainer.layer.cornerRadius = 6

    contentStackView = handView.subviews.compactMap { $0 as? UIStackView }.first
    guard let contentStackView = contentStackView else { return }
    if let bg = Self.debugContentStackBackground { contentStackView.backgroundColor = bg }
    contentStackView.layer.cornerRadius = 6

    for constraint in handView.constraints {
      if constraint.firstItem === contentStackView || constraint.secondItem === contentStackView {
        constraint.isActive = false
      }
    }

    let betHeight = betControl.heightAnchor.constraint(equalToConstant: Self.betControlHeight)
    betHeightConstraint = betHeight
    registerForLayoutMetricsChanges { [weak self] metrics in
      self?.betHeightConstraint?.constant = metrics.usesRegularMetrics ? 55 : Self.betControlHeight
      self?.invalidateIntrinsicContentSize()
    }
    NSLayoutConstraint.activate([
      handView.topAnchor.constraint(equalTo: topAnchor),
      handView.leadingAnchor.constraint(equalTo: leadingAnchor),
      handView.trailingAnchor.constraint(equalTo: trailingAnchor),
      handView.bottomAnchor.constraint(equalTo: bottomAnchor),

      totalLabel.trailingAnchor.constraint(
        equalTo: handView.cardContainer.leadingAnchor, constant: -16),
      totalLabel.centerYAnchor.constraint(equalTo: handView.cardContainer.centerYAnchor),
      totalLabel.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 8),
      totalLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 24),

      betControl.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
      betControl.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
      betControl.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
      betHeight,

      contentStackView.bottomAnchor.constraint(equalTo: betControl.topAnchor, constant: -8),
      contentStackView.topAnchor.constraint(equalTo: handView.topAnchor, constant: 8),
      contentStackView.leadingAnchor.constraint(
        greaterThanOrEqualTo: handView.leadingAnchor, constant: 8),
      contentStackView.trailingAnchor.constraint(
        lessThanOrEqualTo: handView.trailingAnchor, constant: -8),
      handView.cardContainer.centerXAnchor.constraint(equalTo: centerXAnchor),
    ])
    updateTotalLabel()
  }

  private func updateTotalLabel() {
    let visible = handView.visibleCardsForTotal
    let cards = handView.currentCards
    // Show label only when we have 2+ cards; hide for 1 card or less
    let shouldShow = cards.count >= 2 && !hidesCompactTotal
    totalLabel.isHidden = !shouldShow
    guard shouldShow else { return }

    if visible.isEmpty {
      totalLabel.text = "0"
    } else {
      let totals = Self.calculateBlackjackTotals(for: visible)
      totalLabel.text = "\(totals.primary)"
    }
  }

  private static func calculateBlackjackTotals(for cards: [BlackjackHandView.Card]) -> (
    primary: Int, alternative: Int?
  ) {
    var aceCount = 0
    var nonAceTotal = 0
    for card in cards {
      if card.rank == .ace {
        aceCount += 1
      } else {
        nonAceTotal += cardValue(for: card.rank)
      }
    }
    var total = nonAceTotal + (aceCount * 11)
    var acesAsOne = 0
    while total > 21 && acesAsOne < aceCount {
      total -= 10
      acesAsOne += 1
    }
    let primary = total
    let acesStillAsEleven = aceCount - acesAsOne
    let alternative: Int? = (acesStillAsEleven > 0 && primary <= 21) ? primary - 10 : nil
    return (primary, alternative)
  }

  private static func cardValue(for rank: PlayingCardView.Rank) -> Int {
    switch rank {
    case .ace: return 11
    case .king, .queen, .jack: return 10
    case .ten: return 10
    case .nine: return 9
    case .eight: return 8
    case .seven: return 7
    case .six: return 6
    case .five: return 5
    case .four: return 4
    case .three: return 3
    case .two: return 2
    }
  }

  // MARK: - Passthrough (update total after each card change)

  func configure(firstCard: BlackjackHandView.Card, secondCard: BlackjackHandView.Card) {
    handView.configure(firstCard: firstCard, secondCard: secondCard)
    updateTotalLabel()
  }

  func clearCards() {
    handView.clearCards()
    updateTotalLabel()
    // Force layout after clearing to ensure placeholder cards get proper frames
    DispatchQueue.main.async {
      self.setNeedsLayout()
      self.layoutIfNeeded()
      self.handView.setNeedsLayout()
      self.handView.layoutIfNeeded()
    }
  }

  func discardCards(
    to endPoint: CGPoint, in containerView: UIView, completion: @escaping () -> Void
  ) {
    // Fade out totalLabel when discarding cards
    UIView.animate(
      withDuration: 0.3,
      animations: {
        self.totalLabel.alpha = 0
      })

    handView.discardCards(to: endPoint, in: containerView) { [weak self] in
      self?.updateTotalLabel()
      // Restore alpha after updating label (will be hidden if no cards)
      self?.totalLabel.alpha = 1.0
      completion()
    }
  }

  func addCard(_ card: BlackjackHandView.Card) {
    handView.addCard(card)
    updateTotalLabel()
  }

  func dealCard(_ card: BlackjackHandView.Card, from startPoint: CGPoint, in containerView: UIView)
  {
    handView.dealCard(card, from: startPoint, in: containerView)
    updateTotalLabel()
  }

  func dealCardFaceDown(
    _ card: BlackjackHandView.Card, from startPoint: CGPoint, in containerView: UIView
  ) {
    handView.dealCardFaceDown(card, from: startPoint, in: containerView)
    updateTotalLabel()
  }

  @discardableResult
  func revealCard(at index: Int, animated: Bool = true) -> Bool {
    let result = handView.revealCard(at: index, animated: animated)
    if result { updateTotalLabel() }
    return result
  }

  func setTotalsHidden(_ hidden: Bool) {
    hidesCompactTotal = hidden
    handView.setTotalsHidden(true)
    updateTotalLabel()
  }

  func setCardsWithoutAnimation(_ cards: [BlackjackHandView.Card]) {
    handView.setCardsWithoutAnimation(cards)
    updateTotalLabel()
  }

  /// Two face-down placeholder cards for empty seat (same as BlackjackHandPlayground style).
  func setPlaceholderCards() {
    handView.setPlaceholderCards()
    updateTotalLabel()
  }

  // MARK: - Action Broadcast Animation

  /// Spawns a label that floats upward while fading out, staying attached to this hand view.
  func broadcastAction(_ action: String) {
    let cardFrame = handView.cardContainer.frame
    let startCenter = CGPoint(x: cardFrame.midX, y: cardFrame.minY - 10)

    FloatingCallout.show(action, in: self, at: startCenter)
  }

  // MARK: - Touch handling (tap-to-hit, same as PlayerHandView)

  /// Deliver taps in the card area to the hand view so tap-to-hit works when inside a scroll view or with overlapping layout.
  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    let pointInHandView = convert(point, to: handView)
    let pointInCardContainer = handView.cardContainer.convert(pointInHandView, from: handView)
    let inCardArea = handView.cardContainer.bounds.contains(pointInCardContainer)

    print(
      "🎯 [CompactPlayerHandView] hitTest point=\(point) inCardArea=\(inCardArea) containerBounds=\(handView.cardContainer.bounds) handView.frame=\(handView.frame) handView.isUserInteractionEnabled=\(handView.isUserInteractionEnabled) self.bounds=\(bounds)"
    )

    if inCardArea {
      let result = handView.hitTest(pointInHandView, with: event) ?? handView
      print(
        "🎯 [CompactPlayerHandView] → forwarding to handView, got: \(type(of: result)) (\(result))")
      return result
    }
    let result = super.hitTest(point, with: event)
    print(
      "🎯 [CompactPlayerHandView] → super.hitTest got: \(String(describing: result.map { type(of: $0) }))"
    )
    return result
  }
}
