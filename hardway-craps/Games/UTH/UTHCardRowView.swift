//
//  UTHCardRowView.swift
//  hardway-craps
//
//  A fixed row of card slots used for the dealer, board, and player hands.
//

import UIKit

final class UTHCardRowView: UIView {

  static let cardAspectRatio: CGFloat = 60.0 / 88.0
  /// PlayingCardView fonts are designed for roughly this height.
  private static let baseCardHeight: CGFloat = 120

  let slotCount: Int
  private let stack = UIStackView()
  private var slotViews: [UIView] = []
  private var slotWidthConstraints: [NSLayoutConstraint] = []
  private(set) var cardViews: [Int: PlayingCardView] = [:]
  private(set) var cards: [Int: UTHCard] = [:]

  var cardWidth: CGFloat = 56 {
    didSet {
      guard cardWidth != oldValue else { return }
      slotWidthConstraints.forEach { $0.constant = cardWidth }
      cardViews.values.forEach(applyScale)
    }
  }

  /// Empty-slot outlines. Each slot's outline stays until its own card is dealt.
  var showsSlotOutlines = true {
    didSet { updateSlotOutlines() }
  }

  var spacing: CGFloat = 8 {
    didSet { stack.spacing = spacing }
  }

  var cardHeight: CGFloat { cardWidth / Self.cardAspectRatio }

  init(slotCount: Int) {
    self.slotCount = slotCount
    super.init(frame: .zero)
    translatesAutoresizingMaskIntoConstraints = false
    setupSlots()
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  private func setupSlots() {
    stack.translatesAutoresizingMaskIntoConstraints = false
    stack.axis = .horizontal
    stack.spacing = spacing
    stack.alignment = .center
    addSubview(stack)
    NSLayoutConstraint.activate([
      stack.topAnchor.constraint(equalTo: topAnchor),
      stack.bottomAnchor.constraint(equalTo: bottomAnchor),
      stack.leadingAnchor.constraint(equalTo: leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: trailingAnchor),
    ])

    for _ in 0..<slotCount {
      let slot = UIView()
      slot.translatesAutoresizingMaskIntoConstraints = false
      slot.layer.cornerRadius = 8
      let width = slot.widthAnchor.constraint(equalToConstant: cardWidth)
      slotWidthConstraints.append(width)
      NSLayoutConstraint.activate([
        width,
        slot.heightAnchor.constraint(equalTo: slot.widthAnchor, multiplier: 1 / Self.cardAspectRatio),
      ])
      stack.addArrangedSubview(slot)
      slotViews.append(slot)
    }
    updateSlotOutlines()
  }

  private func updateSlotOutlines() {
    for (index, slot) in slotViews.enumerated() {
      let visible = showsSlotOutlines && cardViews[index] == nil
      slot.layer.borderWidth = visible ? 1.5 : 0
      slot.layer.borderColor = HardwayColors.label.withAlphaComponent(0.12).cgColor
    }
  }

  override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
    super.traitCollectionDidChange(previousTraitCollection)
    updateSlotOutlines()
  }

  // MARK: - Cards

  /// Deals a card into a slot, flying in from `origin` (in `container` coordinates).
  func deal(
    _ card: UTHCard,
    toSlot index: Int,
    from origin: CGPoint,
    in container: UIView,
    faceDown: Bool,
    duration: TimeInterval = 0.35,
    completion: (() -> Void)? = nil
  ) {
    guard slotViews.indices.contains(index) else { return }
    cardViews[index]?.removeFromSuperview()

    let slot = slotViews[index]
    let cardView = PlayingCardView()
    cardView.translatesAutoresizingMaskIntoConstraints = false
    cardView.configure(rank: card.rank, suit: card.suit)
    cardView.setFaceDown(faceDown)
    applyScale(cardView)
    applyShadow(cardView)
    slot.addSubview(cardView)
    NSLayoutConstraint.activate([
      cardView.topAnchor.constraint(equalTo: slot.topAnchor),
      cardView.bottomAnchor.constraint(equalTo: slot.bottomAnchor),
      cardView.leadingAnchor.constraint(equalTo: slot.leadingAnchor),
      cardView.trailingAnchor.constraint(equalTo: slot.trailingAnchor),
    ])
    cardViews[index] = cardView
    cards[index] = card
    updateSlotOutlines()
    bringSubviewToFront(stack)
    container.layoutIfNeeded()

    let originInSlot = slot.convert(origin, from: container)
    let dx = originInSlot.x - slot.bounds.midX
    let dy = originInSlot.y - slot.bounds.midY
    cardView.transform = CGAffineTransform(translationX: dx, y: dy)
      .scaledBy(x: 0.6, y: 0.6)
      .rotated(by: .pi / 10)

    if UIAccessibility.isReduceMotionEnabled {
      cardView.transform = .identity
      cardView.alpha = 0
      UIView.animate(withDuration: 0.2, animations: { cardView.alpha = 1 }) { _ in completion?() }
      return
    }

    UIView.animate(
      withDuration: duration, delay: 0, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.4,
      options: [.curveEaseOut]
    ) {
      cardView.transform = .identity
    } completion: { _ in
      completion?()
    }
  }

  func flip(slot index: Int, faceDown: Bool = false) {
    cardViews[index]?.setFaceDown(faceDown, animated: true)
  }

  /// Marks the cards that make a hand: they grow and lift slightly while the rest
  /// shrink and fade. Pass nil to clear.
  func highlight(_ winning: Set<UTHCard>?, animated: Bool = true) {
    let lift = -max(4, cardHeight * 0.06)
    let changes = {
      for (index, view) in self.cardViews {
        guard let winning, let card = self.cards[index] else {
          view.alpha = 1
          view.transform = .identity
          continue
        }
        if winning.contains(card) {
          view.alpha = 1
          view.transform = CGAffineTransform(translationX: 0, y: lift).scaledBy(x: 1.08, y: 1.08)
        } else {
          view.alpha = 0.35
          view.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
        }
      }
    }
    if animated {
      UIView.animate(
        withDuration: 0.45, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.5,
        options: [], animations: changes)
    } else {
      changes()
    }
  }

  /// Removes all cards, optionally sliding them toward `point` (in `container` coordinates).
  func clear(toward point: CGPoint? = nil, in container: UIView? = nil, completion: (() -> Void)? = nil) {
    let views = cardViews
    cardViews = [:]
    cards = [:]
    guard !views.isEmpty else {
      completion?()
      return
    }
    UIView.animate(withDuration: 0.3, delay: 0, options: [.curveEaseIn]) {
      for (index, view) in views {
        if let point, let container, self.slotViews.indices.contains(index) {
          let slot = self.slotViews[index]
          let target = slot.convert(point, from: container)
          view.transform = CGAffineTransform(
            translationX: target.x - slot.bounds.midX, y: target.y - slot.bounds.midY
          ).scaledBy(x: 0.6, y: 0.6)
        }
        view.alpha = 0
      }
    } completion: { _ in
      views.values.forEach { $0.removeFromSuperview() }
      self.updateSlotOutlines()
      completion?()
    }
  }

  // MARK: - Styling

  private func applyScale(_ cardView: PlayingCardView) {
    let scale = cardHeight / Self.baseCardHeight
    cardView.contentScale = scale
    cardView.suitScale = 0.85
    cardView.padding = max(4, 8 * scale)
  }

  private func applyShadow(_ cardView: PlayingCardView) {
    cardView.layer.masksToBounds = false
    cardView.layer.shadowColor = UIColor.black.cgColor
    cardView.layer.shadowOpacity = 0.12
    cardView.layer.shadowRadius = 4
    cardView.layer.shadowOffset = CGSize(width: 0, height: 2)
  }
}
