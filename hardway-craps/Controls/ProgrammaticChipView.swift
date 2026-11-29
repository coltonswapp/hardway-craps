//
//  ProgrammaticChipView.swift
//  hardway-craps
//
//  Created by Colton Swapp on 2/5/26.
//

import UIKit

class ProgrammaticChipView: UIControl {
    
    // MARK: - Properties
    
    let value: Int
    
    private let valueLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.textAlignment = .center
        return label
    }()
    
    // Chip styling properties
    var chipBackgroundColor: UIColor = UIColor(red: 78/255, green: 78/255, blue: 41/255, alpha: 1.0) {
        didSet {
            setNeedsDisplay()
        }
    }
    
    var ring1Color: UIColor = UIColor(red: 133/255, green: 133/255, blue: 0/255, alpha: 1.0) {
        didSet {
            setNeedsDisplay()
        }
    }
    
    var ring2Color: UIColor = UIColor(red: 255/255, green: 255/255, blue: 55/255, alpha: 1.0) {
        didSet {
            setNeedsDisplay()
        }
    }
    
    var textColor: UIColor = UIColor(red: 255/255, green: 255/255, blue: 73/255, alpha: 1.0) {
        didSet {
            valueLabel.textColor = textColor
        }
    }
    
    // MARK: - Color Set Management
    
    /// Apply a color set to this chip view
    func apply(colorSet: ChipColorSet) {
        colorSet.apply(to: self)
    }
    
    // MARK: - Initialization
    
    init(value: Int, size: CGFloat = 40, colorSet: ChipColorSet = .yellowGreen) {
        self.value = value
        super.init(frame: .zero)
        setupView(size: size)
        colorSet.apply(to: self)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        // Update corner radius to maintain circular shape
        let size = min(bounds.width, bounds.height)
        layer.cornerRadius = size / 2
    }
    
    private func setupView(size: CGFloat) {
        backgroundColor = .clear
        contentMode = .redraw

        let fontSize = layoutMetrics.chipLabelFontSize(forChipSize: size)
        valueLabel.font = .systemFont(ofSize: fontSize, weight: .bold)
        valueLabel.text = "\(value)"
        valueLabel.textColor = textColor
        addSubview(valueLabel)
        
        NSLayoutConstraint.activate([
            valueLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            valueLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            widthAnchor.constraint(equalToConstant: size),
            heightAnchor.constraint(equalToConstant: size),
            // Ensure chips maintain square aspect ratio
            widthAnchor.constraint(equalTo: heightAnchor)
        ])
        
        // Make it circular
        layer.cornerRadius = size / 2
        clipsToBounds = false
        
        // Add shadow for overlapping effect (like ChipControl)
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOffset = CGSize(width: 2, height: 2)
        layer.shadowRadius = 4
        layer.shadowOpacity = 0.3
        layer.masksToBounds = false
        
        setupGestures()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (chip: ProgrammaticChipView, _: UITraitCollection) in
            chip.setNeedsDisplay()
        }

        registerForLayoutMetricsChanges { [weak self] metrics in
            guard let self else { return }
            let renderedSize = min(self.bounds.width, self.bounds.height)
            let fontSize = renderedSize > 0 ? renderedSize : size
            self.valueLabel.font = .systemFont(
                ofSize: metrics.chipLabelFontSize(forChipSize: fontSize), weight: .bold)
            self.setNeedsDisplay()
        }
    }
    
    private func setupGestures() {
        addTarget(self, action: #selector(touchDown), for: [.touchDown, .touchDragEnter])
        addTarget(self, action: #selector(touchUp), for: [.touchUpInside, .touchDragExit, .touchCancel])
        
        // Add pan gesture for dragging
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        addGestureRecognizer(pan)
        
        // Add tap gesture for selection. Tap only fires when pan fails (no drag),
        // which fixes tap-to-select not working on iPad where the pan gesture
        // was consuming touches before touchUpInside could fire.
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTapForSelection(_:)))
        tap.require(toFail: pan)
        addGestureRecognizer(tap)
    }
    
    @objc private func handleTapForSelection(_ gesture: UITapGestureRecognizer) {
        guard gesture.state == .ended else { return }
        sendActions(for: .touchUpInside)
    }
    
    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        // Find the root view (view controller's view) by traversing up the hierarchy
        var rootView: UIView? = self
        while let parent = rootView?.superview {
            rootView = parent
        }
        
        guard let containerView = rootView else { return }
        
        let location = gesture.location(in: containerView)
        
        switch gesture.state {
        case .began:
            // Cancel the scale animation
            layer.removeAllAnimations()
            BetDragManager.shared.startDragging(value: value, from: location, in: containerView)
        case .changed:
            BetDragManager.shared.updateDrag(to: location)
        case .ended:
            BetDragManager.shared.endDrag(at: location, in: containerView)
            // Reset chip appearance
            UIView.animate(withDuration: 0.2) {
                self.transform = .identity
            }
        case .cancelled, .failed:
            BetDragManager.shared.cancelDrag()
            UIView.animate(withDuration: 0.2) {
                self.transform = .identity
            }
        default:
            break
        }
    }
    
    @objc private func touchDown() {
        UIView.animate(withDuration: 0.1, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
            self.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)
        }
    }
    
    @objc private func touchUp() {
        UIView.animate(withDuration: 0.2, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.5, options: [.curveEaseInOut, .allowUserInteraction]) {
            self.transform = .identity
        }
    }
    
    // MARK: - Drawing
    
    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        
        // Always draw in a square rect, centered in the actual rect
        // This prevents stretching of the background circle
        let size = min(bounds.width, bounds.height)
        guard size > 0 else { return }
        let squareRect = CGRect(
            x: bounds.midX - size / 2,
            y: bounds.midY - size / 2,
            width: size,
            height: size
        )
        
        let center = CGPoint(x: squareRect.midX, y: squareRect.midY)
        let radius = size / 2
        let metrics = layoutMetrics
        let lineWidth = metrics.chipStrokeWidth * size / metrics.chipSize
        let strokeRadius = radius - lineWidth / 2

        context.setFillColor(chipBackgroundColor.cgColor)
        context.fillEllipse(in: squareRect)

        // Fit a whole number of alternating pairs around the rim. Fixed dash
        // lengths leave a partial cycle at the seam, especially after resizing.
        let referenceRadius = (metrics.chipSize - metrics.chipStrokeWidth) / 2
        let pairCount = max(1, Int((2 * .pi * referenceRadius / (2 * metrics.chipDashLength)).rounded()))
        let segmentAngle = .pi / CGFloat(pairCount)

        context.saveGState()
        defer { context.restoreGState() }
        context.setLineWidth(lineWidth)
        context.setLineCap(.butt)
        context.setLineDash(phase: 0, lengths: [])

        // A continuous base keeps antialiased segment edges from exposing the
        // chip background. The second color occupies exactly every other arc.
        context.setStrokeColor(ring1Color.cgColor)
        context.addArc(center: center, radius: strokeRadius,
                       startAngle: 0, endAngle: 2 * .pi, clockwise: false)
        context.strokePath()

        context.setStrokeColor(ring2Color.cgColor)
        for index in 0..<pairCount {
            let startAngle = CGFloat(index * 2 + 1) * segmentAngle
            context.addArc(center: center, radius: strokeRadius,
                           startAngle: startAngle, endAngle: startAngle + segmentAngle,
                           clockwise: false)
            context.strokePath()
        }
    }
}
