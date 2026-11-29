import UIKit

@MainActor
enum FloatingCallout {
    static func show(_ text: String, in container: UIView, at center: CGPoint) {
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 16, weight: .semibold)
        label.textColor = HardwayColors.primaryText
        label.textAlignment = .center
        label.isUserInteractionEnabled = false
        label.sizeToFit()
        label.center = center

        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        let angle = CGFloat.random(in: -10...10) * .pi / 180
        let tilt = CGAffineTransform(rotationAngle: angle)
        if !reduceMotion {
            label.transform = tilt.scaledBy(x: 0.8, y: 0.8)
        }
        container.addSubview(label)

        UIView.animate(withDuration: 1.2, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
            if !reduceMotion {
                label.transform = tilt
                    .concatenating(CGAffineTransform(translationX: 0, y: -25))
                    .concatenating(CGAffineTransform(scaleX: 2, y: 2))
            }
            label.alpha = 0
        } completion: { _ in
            label.removeFromSuperview()
        }
    }
}
