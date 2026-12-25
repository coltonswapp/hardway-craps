//
//  PlayingCardView.swift
//  hardway-craps
//
//  Created by Colton Swapp on 1/15/26.
//

import UIKit

final class PlayingCardView: UIView {
    
    enum Suit: CaseIterable {
        case clubs
        case hearts
        case diamonds
        case spades
        
        var imageName: String {
            switch self {
            case .clubs:
                return "club-suit"
            case .hearts:
                return "heart-suit"
            case .diamonds:
                return "diamond-suit"
            case .spades:
                return "spade-suit"
            }
        }
        
        var color: UIColor {
            switch self {
            case .hearts, .diamonds:
                return HardwayColors.suitRed
            case .clubs, .spades:
                return HardwayColors.suitBlack
            }
        }
    }
    
    enum Rank: String, CaseIterable {
        case ace = "A"
        case king = "K"
        case queen = "Q"
        case jack = "J"
        case ten = "10"
        case nine = "9"
        case eight = "8"
        case seven = "7"
        case six = "6"
        case five = "5"
        case four = "4"
        case three = "3"
        case two = "2"
    }
    
    /// Face-down layer: a white edge (for drawn designs) around the pattern.
    private let backView = UIView()
    private let backPatternView = UIImageView()
    private let valueLabel = UILabel()
    private let suitImageView = UIImageView()
    
    private var labelTopConstraint: NSLayoutConstraint!
    private var labelLeadingConstraint: NSLayoutConstraint!
    private var imageLeadingConstraint: NSLayoutConstraint!
    private var imageBottomConstraint: NSLayoutConstraint!
    private var suitWidthConstraint: NSLayoutConstraint!
    private var suitHeightConstraint: NSLayoutConstraint!

    private static let baseSuitSize: CGFloat = 24
    private var isFaceDown = false
    
    var isFaceDownCard: Bool {
        return isFaceDown
    }
    
    var padding: CGFloat = 8 {
        didSet {
            labelTopConstraint.constant = padding
            labelLeadingConstraint.constant = padding
            imageLeadingConstraint.constant = padding
            imageBottomConstraint.constant = -padding
        }
    }

    /// Scale factor for the suit image (1.0 = default 24pt). Used for compact layouts.
    var suitScale: CGFloat = 1.0 {
        didSet {
            guard suitScale != oldValue else { return }
            applySuitSize()
        }
    }

    /// Scale factor for the whole card face (value + suit). Used when the card view is sized down (e.g. count-based scaling in compact hand) so the content scales with the card.
    var contentScale: CGFloat = 1.0 {
        didSet {
            guard contentScale != oldValue else { return }
            applyContentScale()
        }
    }

    /// Scale factor for the value label only (1.0 = same as contentScale). Used in compact layouts to make the rank character smaller.
    var valueScale: CGFloat = 1.0 {
        didSet {
            guard valueScale != oldValue else { return }
            applyContentScale()
        }
    }

    private static let baseValueFontSize: CGFloat = 30

    private func applySuitSize() {
        let size = Self.baseSuitSize * suitScale * contentScale
        suitWidthConstraint.constant = size
        suitHeightConstraint.constant = size
    }

    private func applyContentScale() {
        valueLabel.font = .systemFont(ofSize: Self.baseValueFontSize * contentScale * valueScale, weight: .semibold)
        applySuitSize()
    }
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
        NotificationCenter.default.addObserver(
            self, selector: #selector(cardBackDesignDidChange),
            name: .cardBackDesignDidChange, object: nil)
    }

    /// Corner radius for the card face and back together. Small cards (like the shoe)
    /// need a smaller radius than the default to look like the same card.
    var cornerRadius: CGFloat = 8 {
        didSet {
            layer.cornerRadius = cornerRadius
            backView.layer.cornerRadius = cornerRadius
            setNeedsLayout()
        }
    }

    @objc private func cardBackDesignDidChange() {
        applyBackDesign()
    }

    private func applyBackDesign() {
        let design = CardBackDesign.current
        backPatternView.image = design.image
        backView.backgroundColor = design.hasEdge ? .white : .clear
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Size the edge from the card's width and step the pattern's corner radius down by it,
        // so the pattern's corners stay concentric with the card's.
        let edge = CardBackDesign.current.edgeWidth(forCardWidth: bounds.width)
        backPatternView.frame = backView.bounds.insetBy(dx: edge, dy: edge)
        backPatternView.layer.cornerRadius = max(0, cornerRadius - edge)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    func configure(rank: Rank, suit: Suit) {
        let text = NSMutableAttributedString(
            string: rank.rawValue,
            attributes: [.foregroundColor: suit.color]
        )
        // Tighten "10" between its digits only: kern on the last character
        // shrinks the label's width and clips the glyph's right edge.
        if text.length > 1 {
            text.addAttribute(.kern, value: -1.5, range: NSRange(location: 0, length: text.length - 1))
        }
        valueLabel.attributedText = text
        suitImageView.image = UIImage(named: suit.imageName)?.withRenderingMode(.alwaysTemplate)
        suitImageView.tintColor = suit.color
    }

    func configureCutCard() {
        // Configure as a pure red cut card
        backgroundColor = UIColor.systemRed
        valueLabel.alpha = 0
        suitImageView.alpha = 0
        backView.alpha = 0
    }
    
    func setFaceDown(_ faceDown: Bool, animated: Bool = false) {
        guard faceDown != isFaceDown else { return }
        isFaceDown = faceDown
        
        let updateAppearance = {
            self.backView.alpha = faceDown ? 1 : 0
            self.valueLabel.alpha = faceDown ? 0 : 1
            self.suitImageView.alpha = faceDown ? 0 : 1
        }
        
        if animated {
            let transition: UIView.AnimationOptions = faceDown ? .transitionFlipFromRight : .transitionFlipFromLeft
            UIView.transition(with: self, duration: 0.35, options: [transition, .showHideTransitionViews], animations: {
                updateAppearance()
            })
        } else {
            updateAppearance()
        }
    }
    
    private func setupView() {
        backgroundColor = HardwayColors.surfaceWhite
        layer.cornerRadius = 8
        layer.masksToBounds = true
        
        backView.translatesAutoresizingMaskIntoConstraints = false
        backView.layer.cornerRadius = 8
        backView.layer.masksToBounds = true
        backView.alpha = 0
        backPatternView.contentMode = .scaleToFill
        backPatternView.layer.masksToBounds = true
        backView.addSubview(backPatternView)
        applyBackDesign()
        
        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        valueLabel.font = .systemFont(ofSize: 30, weight: .semibold)
        valueLabel.textAlignment = .right
        valueLabel.clipsToBounds = false
        
        suitImageView.translatesAutoresizingMaskIntoConstraints = false
        suitImageView.contentMode = .scaleAspectFit
        
        addSubview(backView)
        addSubview(valueLabel)
        addSubview(suitImageView)
        
        labelTopConstraint = valueLabel.topAnchor.constraint(equalTo: topAnchor, constant: padding)
        labelLeadingConstraint = valueLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: padding)
        imageLeadingConstraint = suitImageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: padding)
        imageBottomConstraint = suitImageView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -padding)
        
        NSLayoutConstraint.activate([
            backView.topAnchor.constraint(equalTo: topAnchor),
            backView.leadingAnchor.constraint(equalTo: leadingAnchor),
            backView.trailingAnchor.constraint(equalTo: trailingAnchor),
            backView.bottomAnchor.constraint(equalTo: bottomAnchor),
            
            labelTopConstraint,
            labelLeadingConstraint,
            valueLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -padding),
            
            imageLeadingConstraint,
            imageBottomConstraint
        ])
        suitWidthConstraint = suitImageView.widthAnchor.constraint(equalToConstant: Self.baseSuitSize)
        suitHeightConstraint = suitImageView.heightAnchor.constraint(equalToConstant: Self.baseSuitSize)
        NSLayoutConstraint.activate([suitWidthConstraint, suitHeightConstraint])
    }
}
