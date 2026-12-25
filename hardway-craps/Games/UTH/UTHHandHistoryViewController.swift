//
//  UTHHandHistoryViewController.swift
//  hardway-craps
//
//  Per-session list of Ultimate Texas Hold'em hands and how each one settled.
//

import UIKit

// MARK: - Formatting

enum UTHHandHistoryFormat {
  static func resultTitle(_ record: UTHHandRecord) -> String {
    switch record.result {
    case .win: return "Win"
    case .loss: return "Loss"
    case .push: return "Push"
    case .fold: return "Fold"
    }
  }

  static func netText(_ net: Int) -> String {
    if net > 0 { return "+$\(net)" }
    if net < 0 { return "-$\(abs(net))" }
    return "$0"
  }

  static func netColor(_ net: Int) -> UIColor {
    if net > 0 { return HardwayColors.mpChipGreenText }
    if net < 0 { return HardwayColors.mpChipRedText }
    return HardwayColors.label
  }

  /// "Two Pair vs Pair of Kings", plus the raise taken and a non-qualifying dealer.
  static func summary(_ record: UTHHandRecord) -> String {
    var parts = ["\(record.playerHand) vs \(record.dealerHand)"]
    if let multiple = record.raiseMultiple {
      parts.append("Raised \(multiple)x")
    } else {
      parts.append("Folded")
    }
    if !record.dealerQualified && record.result != .fold {
      parts.append("Dealer didn't qualify")
    }
    return parts.joined(separator: " · ")
  }

  /// "You A♠ K♥   Dealer 9♦ 9♣   Board …" with red suits.
  static func cards(_ record: UTHHandRecord, font: UIFont) -> NSAttributedString {
    let result = NSMutableAttributedString()
    let labelAttributes: [NSAttributedString.Key: Any] = [
      .font: font, .foregroundColor: HardwayColors.label,
    ]
    let groups = [("You", record.playerCards), ("Dealer", record.dealerCards), ("Board", record.board)]
    for (index, (title, cards)) in groups.enumerated() {
      if index > 0 { result.append(NSAttributedString(string: "   ", attributes: labelAttributes)) }
      result.append(NSAttributedString(string: "\(title) ", attributes: labelAttributes))
      for (cardIndex, notation) in cards.enumerated() {
        if cardIndex > 0 { result.append(NSAttributedString(string: " ", attributes: labelAttributes)) }
        result.append(card(notation, font: font))
      }
    }
    return result
  }

  private static func card(_ notation: String, font: UIFont) -> NSAttributedString {
    guard let card = UTHCard(notation) else {
      return NSAttributedString(string: notation, attributes: [.font: font])
    }
    let symbol: String
    let isRed: Bool
    switch card.suit {
    case .spades: symbol = "♠"; isRed = false
    case .clubs: symbol = "♣"; isRed = false
    case .hearts: symbol = "♥"; isRed = true
    case .diamonds: symbol = "♦"; isRed = true
    }
    return NSAttributedString(
      string: card.rank.rawValue + symbol,
      attributes: [
        .font: font,
        .foregroundColor: isRed ? HardwayColors.suitRed : HardwayColors.primaryText,
      ])
  }
}

// MARK: - Row

final class UTHHandHistoryRowView: UIView {
  private let titleLabel = UILabel()
  private let netLabel = UILabel()
  private let summaryLabel = UILabel()
  private let cardsLabel = UILabel()

  init() {
    super.init(frame: .zero)
    translatesAutoresizingMaskIntoConstraints = false

    titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
    titleLabel.textColor = HardwayColors.primaryText

    netLabel.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
    netLabel.textAlignment = .right
    netLabel.setContentHuggingPriority(.required, for: .horizontal)
    netLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

    summaryLabel.font = .systemFont(ofSize: 13)
    summaryLabel.textColor = HardwayColors.label
    summaryLabel.numberOfLines = 0

    cardsLabel.numberOfLines = 0

    let topRow = UIStackView(arrangedSubviews: [titleLabel, netLabel])
    topRow.axis = .horizontal
    topRow.spacing = 8

    let stack = UIStackView(arrangedSubviews: [topRow, summaryLabel, cardsLabel])
    stack.axis = .vertical
    stack.spacing = 3
    stack.translatesAutoresizingMaskIntoConstraints = false
    addSubview(stack)
    NSLayoutConstraint.activate([
      stack.topAnchor.constraint(equalTo: topAnchor),
      stack.leadingAnchor.constraint(equalTo: leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: trailingAnchor),
      stack.bottomAnchor.constraint(equalTo: bottomAnchor),
    ])
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func configure(_ record: UTHHandRecord, number: Int) {
    titleLabel.text = "Hand \(number) · \(UTHHandHistoryFormat.resultTitle(record))"
    netLabel.text = UTHHandHistoryFormat.netText(record.net)
    netLabel.textColor = UTHHandHistoryFormat.netColor(record.net)
    summaryLabel.text = UTHHandHistoryFormat.summary(record) + " · Bet $\(record.wagered)"
    cardsLabel.attributedText = UTHHandHistoryFormat.cards(record, font: .systemFont(ofSize: 12, weight: .medium))
    accessibilityLabel = "Hand \(number), \(UTHHandHistoryFormat.resultTitle(record)), "
      + "\(UTHHandHistoryFormat.netText(record.net)). \(UTHHandHistoryFormat.summary(record))"
    isAccessibilityElement = true
  }
}

// MARK: - Full List

final class UTHHandHistoryViewController: UITableViewController {
  private let hands: [UTHHandRecord]

  init(hands: [UTHHandRecord]) {
    self.hands = hands
    super.init(style: .insetGrouped)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "Hand History"
    view.backgroundColor = HardwayColors.canvas
    tableView.backgroundColor = HardwayColors.canvas
    tableView.register(Cell.self, forCellReuseIdentifier: Cell.reuseID)
    tableView.allowsSelection = false
  }

  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    hands.count
  }

  override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
    let wins = hands.filter { $0.result == .win }.count
    let net = hands.reduce(0) { $0 + $1.net }
    return "\(hands.count) hands · \(wins) won · \(UTHHandHistoryFormat.netText(net))"
  }

  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(withIdentifier: Cell.reuseID, for: indexPath) as! Cell
    // Newest first.
    let index = hands.count - 1 - indexPath.row
    cell.row.configure(hands[index], number: index + 1)
    return cell
  }

  private final class Cell: UITableViewCell {
    static let reuseID = "UTHHandHistoryCell"
    let row = UTHHandHistoryRowView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
      super.init(style: style, reuseIdentifier: reuseIdentifier)
      backgroundColor = HardwayColors.surfaceGray
      contentView.addSubview(row)
      NSLayoutConstraint.activate([
        row.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
        row.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
        row.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
        row.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor),
      ])
    }

    required init?(coder: NSCoder) {
      fatalError("init(coder:) has not been implemented")
    }
  }
}
