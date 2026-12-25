//
//  CountTrainerViews.swift
//  hardway-craps
//
//  Shared pieces for the counting trainer: card sizing and the discard tray.
//

import UIKit

enum CountCardFactory {
  static let aspect: CGFloat = 60.0 / 88.0
  /// PlayingCardView's face is designed for a card this tall.
  static let designHeight: CGFloat = 120

  static func make(_ card: CountCard?, faceUp: Bool) -> PlayingCardView {
    let view = PlayingCardView()
    if let card { view.configure(rank: card.rank, suit: card.suit) }
    view.layer.borderWidth = 0.5
    view.layer.borderColor = UIColor.black.withAlphaComponent(0.18).cgColor
    view.setFaceDown(!faceUp)
    return view
  }

  /// Scales a card's face, padding, and corners to its height.
  static func fit(_ view: PlayingCardView, height: CGFloat) {
    let scale = height / designHeight
    view.contentScale = scale
    view.padding = max(3, 8 * scale)
    view.cornerRadius = max(4, 8 * scale)
  }
}

/// A discard tray that fills from the bottom as cards are collected. Faint lines mark
/// every half-deck and stronger lines every deck; there are no numbers, so reading it
/// is part of the drill.
final class DiscardTrayView: UIView {
  var deckCount: Int = 6 {
    didSet { setNeedsLayout() }
  }
  private(set) var cardsInTray = 0
  private let trayView = UIView()
  private let fillView = UIView()
  private let tickLayer = CAShapeLayer()
  private let majorTickLayer = CAShapeLayer()
  private let titleLabel = UILabel()

  override init(frame: CGRect) {
    super.init(frame: frame)
    trayView.layer.borderWidth = 1.5
    trayView.layer.borderColor = HardwayColors.label.withAlphaComponent(0.6).cgColor
    trayView.layer.cornerRadius = 4
    trayView.clipsToBounds = true
    trayView.backgroundColor = HardwayColors.surfaceGray
    addSubview(trayView)

    fillView.backgroundColor = UIColor(patternImage: Self.edgePattern)
    trayView.addSubview(fillView)

    tickLayer.strokeColor = HardwayColors.label.withAlphaComponent(0.35).cgColor
    tickLayer.lineWidth = 1
    majorTickLayer.strokeColor = HardwayColors.label.withAlphaComponent(0.8).cgColor
    majorTickLayer.lineWidth = 1.5
    trayView.layer.addSublayer(tickLayer)
    trayView.layer.addSublayer(majorTickLayer)

    titleLabel.text = "Discards"
    titleLabel.font = .systemFont(ofSize: 11, weight: .semibold)
    titleLabel.textColor = HardwayColors.label
    titleLabel.textAlignment = .center
    addSubview(titleLabel)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  /// White card edges separated by thin gray lines.
  private static let edgePattern: UIImage = {
    UIGraphicsImageRenderer(size: CGSize(width: 4, height: 3)).image { context in
      UIColor(white: 0.97, alpha: 1).setFill()
      context.fill(CGRect(x: 0, y: 0, width: 4, height: 2))
      UIColor(white: 0.72, alpha: 1).setFill()
      context.fill(CGRect(x: 0, y: 2, width: 4, height: 1))
    }
  }()

  override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
    super.traitCollectionDidChange(previousTraitCollection)
    trayView.layer.borderColor = HardwayColors.label.withAlphaComponent(0.6).cgColor
    tickLayer.strokeColor = HardwayColors.label.withAlphaComponent(0.35).cgColor
    majorTickLayer.strokeColor = HardwayColors.label.withAlphaComponent(0.8).cgColor
  }

  /// Where collected cards should fly to (this view's coordinates).
  var dropFrame: CGRect {
    let inner = trayView.frame
    let fillTop = inner.maxY - fillHeight
    return CGRect(x: inner.minX + 4, y: max(inner.minY, fillTop - 20), width: inner.width - 8, height: 20)
  }

  private var fillHeight: CGFloat {
    let capacity = CGFloat(max(1, deckCount) * 52)
    return trayView.bounds.height * min(1, CGFloat(cardsInTray) / capacity)
  }

  func setCards(_ count: Int, animated: Bool) {
    cardsInTray = count
    if animated {
      UIView.animate(withDuration: 0.35) { self.layoutFill() }
    } else {
      layoutFill()
    }
  }

  private func layoutFill() {
    let h = fillHeight
    fillView.frame = CGRect(x: 0, y: trayView.bounds.height - h, width: trayView.bounds.width, height: h)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    trayView.frame = CGRect(x: 0, y: 0, width: bounds.width, height: max(0, bounds.height - 18))
    titleLabel.frame = CGRect(x: -10, y: bounds.height - 14, width: bounds.width + 20, height: 14)
    layoutFill()

    let halfDecks = max(1, deckCount) * 2
    let minor = UIBezierPath()
    let major = UIBezierPath()
    let height = trayView.bounds.height
    let width = trayView.bounds.width
    for i in 1..<halfDecks {
      let y = height - height * CGFloat(i) / CGFloat(halfDecks)
      let path = i % 2 == 0 ? major : minor
      let inset: CGFloat = i % 2 == 0 ? 0 : width * 0.55
      path.move(to: CGPoint(x: inset, y: y))
      path.addLine(to: CGPoint(x: width, y: y))
    }
    tickLayer.path = minor.cgPath
    majorTickLayer.path = major.cgPath
    tickLayer.frame = trayView.bounds
    majorTickLayer.frame = trayView.bounds
  }
}

/// Training wheels: a colored "+1" / "0" / "−1" tag that pops onto a card and fades away.
enum CountValueTag {
  static func color(for value: Int) -> UIColor {
    value > 0 ? .systemGreen : value < 0 ? .systemRed : .systemGray
  }

  /// Shows the tag centered on the bottom edge of `cardFrame` (in `container`'s coordinates).
  static func show(_ value: Int, over cardFrame: CGRect, in container: UIView, duration: TimeInterval = 1.4) {
    let label = UILabel()
    label.text = HiLo.format(value)
    label.font = .monospacedDigitSystemFont(ofSize: 15, weight: .heavy)
    label.textColor = .white
    label.textAlignment = .center
    label.backgroundColor = color(for: value)
    label.layer.cornerRadius = 12
    label.layer.masksToBounds = true
    label.isUserInteractionEnabled = false
    label.isAccessibilityElement = false
    let width = max(36, label.intrinsicContentSize.width + 16)
    label.frame = CGRect(x: cardFrame.midX - width / 2, y: cardFrame.maxY - 14, width: width, height: 24)
    container.addSubview(label)
    label.transform = CGAffineTransform(scaleX: 0.3, y: 0.3)
    label.alpha = 0
    UIView.animate(withDuration: 0.25, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0) {
      label.transform = .identity
      label.alpha = 1
    } completion: { _ in
      UIView.animate(withDuration: 0.3, delay: duration) {
        label.alpha = 0
      } completion: { _ in
        label.removeFromSuperview()
      }
    }
  }
}
