//
//  SmallBetChip.swift
//  hardway-craps
//
//  Created by Colton Swapp on 12/22/25.
//

import UIKit

class SmallBetChip: UIView, BetChipViewProtocol {

    private let amountLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 12, weight: .semibold)
        label.textColor = HardwayColors.yellow
        return label
    }()

    struct Appearance {
        var face: UIColor
        var lockedFace: UIColor
        var text: UIColor
        var stroke: UIColor = .clear

        static let adaptive = Appearance(
            face: HardwayColors.adaptive(.wagerChipFace, dark: UIColor(white: 76 / 255, alpha: 1)),
            lockedFace: HardwayColors.adaptive(
                .wagerChipLockedFace, dark: UIColor(white: 76 / 255, alpha: 1).darker(by: 6.0)),
            text: HardwayColors.adaptive(.wagerChipText, dark: HardwayColors.yellow),
            stroke: HardwayColors.adaptive(.wagerChipStroke, dark: .clear)
        )
    }

    var appearance: Appearance = .adaptive {
        didSet { refreshAppearance() }
    }
    private var isLocked = false

    private func refreshAppearance() {
        backgroundColor = isLocked ? appearance.lockedFace : appearance.face
        amountLabel.textColor = appearance.text
        let stroke = appearance.stroke.resolvedColor(with: traitCollection)
        layer.borderColor = stroke.cgColor
        layer.borderWidth = stroke.cgColor.alpha > 0 ? 1 : 0
        layer.shadowOpacity = traitCollection.userInterfaceStyle == .light ? 0.12 : 0.25
    }

    // MARK: - CADisplayLink animation state
    private var displayLink: CADisplayLink?
    private var animationStartTime: CFTimeInterval = 0
    private var startAmount: Int = 0
    private var targetAmount: Int = 0
    private static let animationDuration: CFTimeInterval = 0.3

    var amount: Int = 0 {
        didSet {
            amountLabel.text = "\(amount)"
            isHidden = amount == 0
            accessibilityValue = "\(amount)"
        }
    }
    
    func setLocked(_ locked: Bool) {
        isLocked = locked
        refreshAppearance()
    }

    init() {
        super.init(frame: .zero)
        setupView()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private var sizeConstraints: [NSLayoutConstraint] = []

    private func setupView() {
        let height = layoutMetrics.smallChipSize

        translatesAutoresizingMaskIntoConstraints = false
        refreshAppearance()

        alpha = 1.0
        isOpaque = true

        layer.shadowColor = UIColor.black.cgColor

        isHidden = true

        addSubview(amountLabel)

        let widthConstraint = widthAnchor.constraint(equalToConstant: height)
        let heightConstraint = heightAnchor.constraint(equalToConstant: height)
        sizeConstraints = [widthConstraint, heightConstraint]

        NSLayoutConstraint.activate([
            widthConstraint,
            heightConstraint,
            amountLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            amountLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        registerForTraitChanges([UITraitUserInterfaceStyle.self, GameThemeRevision.self]) { (chip: SmallBetChip, _: UITraitCollection) in
            chip.refreshAppearance()
        }

        registerForLayoutMetricsChanges { [weak self] metrics in
            self?.applyLayoutMetrics(metrics)
        }
    }

    private func applyLayoutMetrics(_ metrics: LayoutMetrics) {
        for constraint in sizeConstraints {
            constraint.constant = metrics.smallChipSize
        }
        layer.shadowRadius = metrics.smallChipShadowRadius
        layer.shadowOffset = CGSize(width: 0, height: metrics.smallChipShadowOffset)
        amountLabel.font = .systemFont(ofSize: metrics.smallChipFontSize, weight: .semibold)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Update corner radius to always be half the height, ensuring perfect circle
        // This handles both static layout and animated size changes
        layer.cornerRadius = bounds.height / 2
    }

    func addToBet(_ value: Int) {
        amount = max(0, amount + value)
    }

    func clearBet() {
        amount = 0
    }

    func setAmount(_ newAmount: Int, animated: Bool) {
        displayLink?.invalidate()
        displayLink = nil

        guard animated, amount != newAmount, newAmount != 0 else {
            amount = newAmount
            return
        }

        let oldAmount = amount
        isHidden = false

        startAmount = oldAmount
        targetAmount = newAmount
        animationStartTime = CACurrentMediaTime()

        displayLink = CADisplayLink(target: self, selector: #selector(tickAmountAnimation))
        displayLink?.add(to: .main, forMode: .common)

        if newAmount > oldAmount {
            UIView.animate(withDuration: 0.1) {
                self.transform = CGAffineTransform(scaleX: 1.2, y: 1.2)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                UIView.animate(withDuration: 0.2) {
                    self.transform = .identity
                }
            }
        }
    }

    @objc private func tickAmountAnimation() {
        let elapsed = CACurrentMediaTime() - animationStartTime
        if elapsed >= Self.animationDuration {
            amount = targetAmount
            displayLink?.invalidate()
            displayLink = nil
        } else {
            let progress = elapsed / Self.animationDuration
            let eased = progress * (2.0 - progress)
            let current = startAmount + Int(Double(targetAmount - startAmount) * eased)
            amountLabel.text = "\(current)"
        }
    }
}
