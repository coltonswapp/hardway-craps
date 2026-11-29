//
//  UIView+Ext.swift
//  hardway-craps
//
//  Created by Colton Swapp on 1/26/26.
//
import UIKit

extension UIView {
    /// Fades in the view with optional spring animation
    func fadeIn(duration: TimeInterval = 0.3, 
                springDamping: CGFloat = 0.85, 
                velocity: CGFloat = 0.4, 
                completion: ((Bool) -> Void)? = nil) {
        self.isHidden = false
        UIView.animate(
            withDuration: duration, 
            delay: 0, 
            usingSpringWithDamping: springDamping, 
            initialSpringVelocity: velocity, 
            options: [.curveEaseInOut, .allowUserInteraction],
            animations: {
                self.alpha = 1
                self.transform = .identity
            },
            completion: completion
        )
    }
    
    /// Fades out the view and optionally hides it
    func fadeOut(duration: TimeInterval = 0.3, 
                 hideOnComplete: Bool = true,
                 completion: ((Bool) -> Void)? = nil) {
        UIView.animate(
            withDuration: duration, 
            delay: 0, 
            options: [.curveEaseInOut, .allowUserInteraction]
        ) {
            self.alpha = 0
            self.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)
        } completion: { finished in
            if hideOnComplete {
                self.isHidden = true
                self.transform = .identity
            }
            completion?(finished)
        }
    }
    
    func scaleAnimation(scaleTo: CGFloat = 1.3, duration: TimeInterval = 0.3) {
        let scaleAnimation = CAKeyframeAnimation(keyPath: "transform.scale")
        
        scaleAnimation.values = [
            1.0,     // Start normal
            scaleTo, // Scale up
            1.0      // Back to normal
        ]
        
        scaleAnimation.keyTimes = [
            0,    // Start
            0.5,  // Peak scale at middle
            1.0   // End
        ]
        
        scaleAnimation.timingFunctions = [
            CAMediaTimingFunction(name: .easeOut),
            CAMediaTimingFunction(name: .easeIn)
        ]
        
        scaleAnimation.duration = duration
        
        self.layer.add(scaleAnimation, forKey: "scaleAnimation")
    }
    
    func errorShake(angle: CGFloat = 0.1, duration: TimeInterval = 0.4) {
        let rotationAnimation = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        
        // Convert angles to radians
        let angleInRadians = angle * .pi
        
        rotationAnimation.values = [
            0,                  // Start position
            -angleInRadians,    // Rotate counterclockwise
            angleInRadians,     // Rotate clockwise
            -angleInRadians/2,  // Smaller counterclockwise
            angleInRadians/4,   // Smaller clockwise
            0                   // Back to center
        ]
        
        rotationAnimation.keyTimes = [
            0,    // Start
            0.2,  // First rotation
            0.4,  // Second rotation
            0.6,  // Third rotation
            0.8,  // Fourth rotation
            1.0   // End
        ]
        
        rotationAnimation.timingFunctions = [
            CAMediaTimingFunction(name: .easeInEaseOut),
            CAMediaTimingFunction(name: .easeInEaseOut),
            CAMediaTimingFunction(name: .easeInEaseOut),
            CAMediaTimingFunction(name: .easeInEaseOut),
            CAMediaTimingFunction(name: .easeInEaseOut)
        ]
        
        rotationAnimation.duration = duration
        
        self.layer.add(rotationAnimation, forKey: "errorShakeAnimation")
    }
}

extension UIButton {
    /// Creates a styled action button with consistent appearance
    /// - Parameters:
    ///   - title: The button title text
    ///   - target: The target object for the action
    ///   - action: The selector to call when tapped
    ///   - isInitiallyHidden: Whether the button should be hidden initially (default: false)
    ///   - initialAlpha: The initial alpha value (default: 1.0)
    /// - Returns: A configured UIButton with standard styling
    static func createActionButton(
        title: String,
        target: Any?,
        action: Selector,
        isInitiallyHidden: Bool = false,
        initialAlpha: CGFloat = 1.0
    ) -> UIButton {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        button.backgroundColor = HardwayColors.surfaceGray
        button.setTitleColor(HardwayColors.primaryText, for: .normal)
        button.layer.cornerRadius = 16
        button.layer.borderWidth = 1.5
        button.layer.borderColor = HardwayColors.label.withAlphaComponent(0.35).cgColor
        button.isHidden = isInitiallyHidden
        button.alpha = initialAlpha
        button.addTarget(target, action: action, for: .touchUpInside)
        return button
    }
}

/// A subtle table rule, with a physical-pixel stroke on light surfaces.
final class GameTableDivider: UIView {
    private var thicknessConstraint: NSLayoutConstraint!

    init(darkColor: UIColor, axis: NSLayoutConstraint.Axis = .horizontal) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        isUserInteractionEnabled = false
        backgroundColor = HardwayColors.adaptive(.tileBorder, dark: darkColor)
        thicknessConstraint = axis == .horizontal
            ? heightAnchor.constraint(equalToConstant: 1)
            : widthAnchor.constraint(equalToConstant: 1)
        thicknessConstraint.isActive = true
        registerForTraitChanges([UITraitUserInterfaceStyle.self, GameThemeRevision.self]) { (view: GameTableDivider, _: UITraitCollection) in
            view.setNeedsLayout()
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let thickness: CGFloat = traitCollection.userInterfaceStyle == .light
            ? 1 / max(traitCollection.displayScale, 1)
            : 1
        if abs(thicknessConstraint.constant - thickness) > 0.001 {
            thicknessConstraint.constant = thickness
        }
    }
}
