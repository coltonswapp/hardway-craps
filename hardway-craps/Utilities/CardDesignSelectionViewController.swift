//
//  CardDesignSelectionViewController.swift
//  hardway-craps
//
//  Picker for the card-back design used across all card games.
//

import UIKit

final class CardDesignSelectionViewController: UITableViewController {

  init() {
    super.init(style: .insetGrouped)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "Card Design"
    applySheetStyle()
    tableView.register(CardDesignCell.self, forCellReuseIdentifier: "CardDesignCell")
    tableView.rowHeight = 96
  }

  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    CardBackDesign.allCases.count
  }

  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(withIdentifier: "CardDesignCell", for: indexPath) as! CardDesignCell
    let design = CardBackDesign.allCases[indexPath.row]
    cell.configure(design: design, isSelected: design == CardBackDesign.current)
    return cell
  }

  override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    tableView.deselectRow(at: indexPath, animated: true)
    CardBackDesign.current = CardBackDesign.allCases[indexPath.row]
    tableView.reloadData()
    HapticsHelper.lightHaptic()
  }
}

// MARK: - Cell

final class CardDesignCell: UITableViewCell {

  private let fanView = UIView()
  private var cardViews: [UIView] = []
  private var patternViews: [UIImageView] = []
  private static let previewCornerRadius: CGFloat = 5
  private let nameLabel = UILabel()
  private let checkmarkImageView = UIImageView(image: UIImage(systemName: "checkmark"))

  override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
    super.init(style: style, reuseIdentifier: reuseIdentifier)
    backgroundColor = .secondarySystemGroupedBackground

    fanView.translatesAutoresizingMaskIntoConstraints = false
    contentView.addSubview(fanView)

    // Three fanned card backs, like the overlapping chips in the chip picker.
    let size = CGSize(width: 44, height: 44 / (60.0 / 88.0))
    let angles: [CGFloat] = [-0.18, 0, 0.18]
    for (index, angle) in angles.enumerated() {
      // Same structure as an in-game card back: white edge around the pattern.
      let card = UIView()
      card.layer.cornerRadius = Self.previewCornerRadius
      card.layer.masksToBounds = true
      card.frame = CGRect(x: CGFloat(index) * 18, y: 6, width: size.width, height: size.height)
      let pattern = UIImageView()
      pattern.contentMode = .scaleToFill
      pattern.layer.masksToBounds = true
      card.addSubview(pattern)
      card.transform = CGAffineTransform(rotationAngle: angle)
      fanView.addSubview(card)
      cardViews.append(card)
      patternViews.append(pattern)
    }

    nameLabel.translatesAutoresizingMaskIntoConstraints = false
    nameLabel.font = .systemFont(ofSize: 17)
    nameLabel.textColor = HardwayColors.primaryText
    contentView.addSubview(nameLabel)

    checkmarkImageView.translatesAutoresizingMaskIntoConstraints = false
    checkmarkImageView.tintColor = .systemBlue
    checkmarkImageView.contentMode = .scaleAspectFit
    contentView.addSubview(checkmarkImageView)

    NSLayoutConstraint.activate([
      fanView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
      fanView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
      fanView.widthAnchor.constraint(equalToConstant: 44 + 36),
      fanView.heightAnchor.constraint(equalToConstant: size.height + 12),

      nameLabel.leadingAnchor.constraint(equalTo: fanView.trailingAnchor, constant: 20),
      nameLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

      checkmarkImageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
      checkmarkImageView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
      checkmarkImageView.widthAnchor.constraint(equalToConstant: 24),
      checkmarkImageView.heightAnchor.constraint(equalToConstant: 24),
    ])
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func configure(design: CardBackDesign, isSelected: Bool) {
    let image = design.image
    for (card, pattern) in zip(cardViews, patternViews) {
      let bounds = card.bounds
      let edge = design.edgeWidth(forCardWidth: bounds.width)
      card.backgroundColor = design.hasEdge ? .white : .clear
      pattern.image = image
      pattern.frame = bounds.insetBy(dx: edge, dy: edge)
      pattern.layer.cornerRadius = max(0, Self.previewCornerRadius - edge)
    }
    nameLabel.text = design.displayName
    checkmarkImageView.isHidden = !isSelected
    accessibilityLabel = design.displayName
    accessibilityTraits = isSelected ? [.button, .selected] : .button
  }
}
