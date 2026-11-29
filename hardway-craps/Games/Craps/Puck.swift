//
//  Puck.swift
//  hardway-craps
//
//  Created by Colton Swapp on 12/22/25.
//

import UIKit

class Puck: UIView {

    private let onLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 12, weight: .bold)
        label.text = "ON"
        return label
    }()

    private let offLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 12, weight: .bold)
        label.text = "OFF"
        return label
    }()

    var isOn: Bool = false {
        didSet {
            updateAppearance()
        }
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
        translatesAutoresizingMaskIntoConstraints = false

        let puckSize = layoutMetrics.puckSize
        layer.cornerRadius = puckSize / 2

        addSubview(onLabel)
        addSubview(offLabel)

        let widthConstraint = widthAnchor.constraint(equalToConstant: puckSize)
        let heightConstraint = heightAnchor.constraint(equalToConstant: puckSize)
        sizeConstraints = [widthConstraint, heightConstraint]

        NSLayoutConstraint.activate([
            widthConstraint,
            heightConstraint,
            onLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            onLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            offLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            offLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        updateAppearance()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (puck: Puck, _: UITraitCollection) in
            puck.updateAppearance()
        }

        registerForLayoutMetricsChanges { [weak self] metrics in
            guard let self else { return }
            for constraint in self.sizeConstraints {
                constraint.constant = metrics.puckSize
            }
            self.layer.cornerRadius = metrics.puckSize / 2
        }
    }

    private func updateAppearance() {
        if isOn {
            backgroundColor = .white
            onLabel.textColor = .black
            offLabel.isHidden = true
            onLabel.isHidden = false
            layer.borderWidth = 4
            layer.borderColor = HardwayColors.offBlack.resolvedColor(with: traitCollection).cgColor
        } else {
            backgroundColor = .black
            offLabel.textColor = .white
            onLabel.isHidden = true
            offLabel.isHidden = false
            layer.borderWidth = 4
            layer.borderColor = HardwayColors.offBlack.resolvedColor(with: traitCollection).cgColor
        }
    }
}
