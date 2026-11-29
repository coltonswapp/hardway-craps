//
//  SmallControl.swift
//  hardway-craps
//
//  Created by Colton Swapp on 12/23/25.
//

import UIKit

class SmallControl: PlainControl {

    /// Hardways / horn use their own layout; skip `PlainControl`’s empty title label.
    override var usesCustomTitleLayout: Bool { true }

    private let dieImageView1: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFit
        return imageView
    }()
    
    private let dieImageView2: UIImageView = {
        let imageView = UIImageView()
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFit
        return imageView
    }()
    
    private let oddsLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 13, weight: .regular)
        label.textColor = HardwayColors.adaptive(.secondaryText, dark: HardwayColors.label.withAlphaComponent(0.6))
        return label
    }()
    
    private let diceStackView: UIStackView = {
        let stackView = UIStackView()
        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .horizontal
        stackView.alignment = .center
        stackView.distribution = .fillEqually
        stackView.isUserInteractionEnabled = false
        return stackView
    }()
    
    private let contentStackView: UIStackView = {
        let stackView = UIStackView()
        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .horizontal
        stackView.alignment = .center
        stackView.distribution = .fill
        stackView.isUserInteractionEnabled = false
        return stackView
    }()
    
    let dieValue1: Int
    let dieValue2: Int
    let odds: String

    /// Horn cells are very narrow; hiding the payout while a bet is active frees space for the chip.
    let hidesOddsWhileBetting: Bool

    private var contentStackCenterXConstraint: NSLayoutConstraint?
    private var dieSizeConstraints: [NSLayoutConstraint] = []

    init(dieValue1: Int, dieValue2: Int, odds: String, hidesOddsWhileBetting: Bool = false) {
        self.dieValue1 = dieValue1
        self.dieValue2 = dieValue2
        self.odds = odds
        self.hidesOddsWhileBetting = hidesOddsWhileBetting
        super.init(title: nil)
        setupSmallControlView()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func updateDiceImages() {
        let light = traitCollection.userInterfaceStyle == .light
        for imageView in [dieImageView1, dieImageView2] {
            imageView.layer.borderWidth = light ? 0.5 : 0
            imageView.layer.borderColor = HardwayColors.controlBorder.resolvedColor(with: traitCollection).cgColor
            imageView.layer.cornerRadius = light ? 4 : 0
            imageView.clipsToBounds = light
        }
        dieImageView1.image = light ? FlipDiceScene.faceImage(number: dieValue1, face: HardwayColors.diceFace.resolvedColor(with: traitCollection), pips: HardwayColors.dicePips.resolvedColor(with: traitCollection))
            : UIImage(named: "hardway-die-\(dieValue1)")
        dieImageView2.image = light ? FlipDiceScene.faceImage(number: dieValue2, face: HardwayColors.diceFace.resolvedColor(with: traitCollection), pips: HardwayColors.dicePips.resolvedColor(with: traitCollection))
            : UIImage(named: "hardway-die-\(dieValue2)")
    }

    private func setupSmallControlView() {
        let dieSize = layoutMetrics.dieSize

        // Set spacing
        diceStackView.spacing = 4
        contentStackView.spacing = 12

        // Set die images
        updateDiceImages()
        registerForTraitChanges([UITraitUserInterfaceStyle.self, GameThemeRevision.self]) { (control: SmallControl, _: UITraitCollection) in
            control.updateDiceImages()
        }
        oddsLabel.text = odds

        // Style the control to match action buttons
        backgroundColor = HardwayColors.surfaceGray
        layer.cornerRadius = 18
        clipsToBounds = true

        // Add dice to dice stack view
        diceStackView.addArrangedSubview(dieImageView1)
        diceStackView.addArrangedSubview(dieImageView2)

        // Add dice stack and odds label to content stack view
        contentStackView.addArrangedSubview(diceStackView)
        contentStackView.addArrangedSubview(oddsLabel)

        addSubview(contentStackView)

        let cx = contentStackView.centerXAnchor.constraint(equalTo: centerXAnchor)
        contentStackCenterXConstraint = cx

        dieSizeConstraints = [
            dieImageView1.widthAnchor.constraint(equalToConstant: dieSize),
            dieImageView1.heightAnchor.constraint(equalToConstant: dieSize),
            dieImageView2.widthAnchor.constraint(equalToConstant: dieSize),
            dieImageView2.heightAnchor.constraint(equalToConstant: dieSize),
        ]

        NSLayoutConstraint.activate(dieSizeConstraints + [
            cx,
            contentStackView.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        bringSubviewToFront(betView)
        applyLayoutMetrics(layoutMetrics)
    }

    override func applyLayoutMetrics(_ metrics: LayoutMetrics) {
        super.applyLayoutMetrics(metrics)
        oddsLabel.font = .systemFont(ofSize: metrics.smallControlFontSize, weight: .regular)
        for constraint in dieSizeConstraints {
            constraint.constant = metrics.dieSize
        }
    }

    override func configureBetViewConstraints() {
        NSLayoutConstraint.activate([
            betView.centerYAnchor.constraint(equalTo: centerYAnchor),
            betView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8)
        ])
    }

    // MARK: - Content shift / Horn odds visibility

    /// Hardways: slide dice + odds toward the leading edge on iPhone when a bet is present.
    /// Horn: hide payout text while a bet is active (cells are too narrow for the slide).
    override func betAmountDidChange() {
        let hasBet = betAmount > 0

        let targetOddsHidden = hidesOddsWhileBetting && hasBet
        let oddsNeedsUpdate = hidesOddsWhileBetting && oddsLabel.isHidden != targetOddsHidden

        let targetCenterX = targetContentCenterXOffset(hasBet: hasBet)
        let centerNeedsUpdate = contentStackCenterXConstraint?.constant != targetCenterX

        guard oddsNeedsUpdate || centerNeedsUpdate else { return }

        UIView.animate(
            withDuration: 0.2, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 1.0,
            options: [.curveEaseInOut, .allowUserInteraction]
        ) {
            if oddsNeedsUpdate {
                self.oddsLabel.isHidden = targetOddsHidden
            }
            if centerNeedsUpdate {
                self.contentStackCenterXConstraint?.constant = targetCenterX
            }
            self.layoutIfNeeded()
        }
    }

    /// Horizontal offset for `contentStackView` so dice don’t drift when the odds column hides (Horn).
    /// Full row centered: dice leading edge at `centerX - W/2`. After odds collapse, same leading edge
    /// requires shifting the narrower stack by `-(W - wDice)/2 = -(odds + spacing)/2`.
    private func targetContentCenterXOffset(hasBet: Bool) -> CGFloat {
        if layoutMetrics.skipsContentShift { return 0 }

        if hidesOddsWhileBetting {
            guard hasBet else { return 0 }
            let oddsWidth: CGFloat =
                oddsLabel.bounds.width > 1
                ? oddsLabel.bounds.width
                : oddsLabel.intrinsicContentSize.width
            return -(oddsWidth + contentStackView.spacing) / 2
        }

        return hasBet ? -14 : 0
    }
}

