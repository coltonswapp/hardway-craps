//
//  UTHInfoViewControllers.swift
//  hardway-craps
//
//  The showdown "?" explanation sheet and the UTH pay tables. Styled like the settings
//  screens (canvas background, gray cells) and showing hands as real cards.
//

import UIKit

// MARK: - Mini cards

/// A row of small face-up cards, built from the same PlayingCardView as the table.
final class UTHMiniCardsView: UIStackView {

  static let cardHeight: CGFloat = 50

  init(cards: [UTHCard], cardHeight: CGFloat = UTHMiniCardsView.cardHeight) {
    super.init(frame: .zero)
    axis = .horizontal
    spacing = 4
    alignment = .center
    let width = cardHeight * UTHCardRowView.cardAspectRatio
    for card in cards {
      let view = PlayingCardView()
      view.translatesAutoresizingMaskIntoConstraints = false
      view.configure(rank: card.rank, suit: card.suit)
      view.contentScale = cardHeight / 120
      view.suitScale = 0.85
      view.padding = 3
      view.cornerRadius = 5
      view.isUserInteractionEnabled = false
      NSLayoutConstraint.activate([
        view.widthAnchor.constraint(equalToConstant: width),
        view.heightAnchor.constraint(equalToConstant: cardHeight),
      ])
      addArrangedSubview(view)
    }
    isAccessibilityElement = true
    accessibilityLabel = cards.map { "\(UTHResultExplainer.rankName($0.value)) of \($0.suit)" }
      .joined(separator: ", ")
  }

  required init(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }
}

/// Cell with a title, optional detail text, optional mini cards and a trailing value.
private final class UTHInfoCell: UITableViewCell {

  private let stack = UIStackView()
  private let titleLabel = UILabel()
  private let detailLabel = UILabel()
  private let valueLabel = UILabel()
  private var cardsView: UIView?

  override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
    super.init(style: style, reuseIdentifier: reuseIdentifier)
    selectionStyle = .none

    titleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
    titleLabel.textColor = .label
    detailLabel.font = .systemFont(ofSize: 14)
    detailLabel.textColor = .secondaryLabel
    detailLabel.numberOfLines = 0
    valueLabel.font = .monospacedDigitSystemFont(ofSize: 16, weight: .bold)
    valueLabel.setContentHuggingPriority(.required, for: .horizontal)
    valueLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

    let titleRow = UIStackView(arrangedSubviews: [titleLabel, valueLabel])
    titleRow.spacing = 12
    stack.addArrangedSubview(titleRow)
    stack.addArrangedSubview(detailLabel)
    stack.axis = .vertical
    stack.spacing = 6
    stack.alignment = .fill
    stack.translatesAutoresizingMaskIntoConstraints = false
    contentView.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
      stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
      stack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
    ])
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func configure(
    title: String, detail: String? = nil, value: String? = nil, valueColor: UIColor = .label,
    cards: [UTHCard]? = nil
  ) {
    titleLabel.text = title
    detailLabel.text = detail
    detailLabel.isHidden = detail == nil
    valueLabel.text = value
    valueLabel.textColor = valueColor
    valueLabel.isHidden = value == nil
    cardsView?.removeFromSuperview()
    cardsView = nil
    if let cards {
      // Left-aligned row of cards under the title.
      let container = UIView()
      let mini = UTHMiniCardsView(cards: cards)
      mini.translatesAutoresizingMaskIntoConstraints = false
      container.addSubview(mini)
      NSLayoutConstraint.activate([
        mini.topAnchor.constraint(equalTo: container.topAnchor),
        mini.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        mini.leadingAnchor.constraint(equalTo: container.leadingAnchor),
      ])
      stack.insertArrangedSubview(container, at: 1)
      cardsView = container
    }
  }
}

// MARK: - Result explanation

final class UTHResultExplanationViewController: UITableViewController {

  private let explanation: UTHResultExplanation

  init(explanation: UTHResultExplanation) {
    self.explanation = explanation
    super.init(style: .insetGrouped)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    title = explanation.headline
    applySheetStyle()
    tableView.rowHeight = UITableView.automaticDimension
    tableView.estimatedRowHeight = 80
    tableView.register(UTHInfoCell.self, forCellReuseIdentifier: "Info")
    tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Link")
    navigationItem.rightBarButtonItem = UIBarButtonItem(
      systemItem: .done, primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) })
  }

  override func numberOfSections(in tableView: UITableView) -> Int { 3 }

  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    switch section {
    case 0: return 3
    case 1: return explanation.lines.count
    default: return 1
    }
  }

  override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
    switch section {
    case 0: return "The hands"
    case 1: return "Your bets"
    default: return nil
    }
  }

  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    if indexPath.section == 2 {
      let cell = tableView.dequeueReusableCell(withIdentifier: "Link", for: indexPath)
      var content = UIListContentConfiguration.cell()
      content.text = "See Pay Tables"
      content.textProperties.color = .systemBlue
      content.image = UIImage(systemName: "list.bullet.rectangle")
      cell.contentConfiguration = content
      cell.accessoryType = .disclosureIndicator
      return cell
    }

    let cell = tableView.dequeueReusableCell(withIdentifier: "Info", for: indexPath) as! UTHInfoCell
    if indexPath.section == 0 {
      switch indexPath.row {
      case 0:
        cell.configure(title: "You", value: explanation.playerHandName, cards: explanation.playerCards)
      case 1:
        cell.configure(title: "Dealer", value: explanation.dealerHandName, cards: explanation.dealerCards)
      default:
        cell.configure(title: explanation.headline, detail: explanation.handDetail)
      }
    } else {
      let line = explanation.lines[indexPath.row]
      let color: UIColor = line.outcome.hasPrefix("Won") ? .systemGreen
        : line.outcome.hasPrefix("Lost") ? .systemRed : .secondaryLabel
      cell.configure(title: line.bet, detail: line.reason, value: line.outcome, valueColor: color)
    }
    return cell
  }

  override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    tableView.deselectRow(at: indexPath, animated: true)
    if indexPath.section == 2 {
      navigationController?.pushViewController(UTHPayTableViewController(), animated: true)
    }
  }
}

// MARK: - Pay tables

final class UTHPayTableViewController: UITableViewController {

  private struct Row {
    let hand: String
    let cards: [UTHCard]?
    let pays: String
    var note: String? = nil
  }

  private static func hand(_ notation: String) -> [UTHCard] {
    notation.split(separator: " ").compactMap { UTHCard(String($0)) }
  }

  private let blindRows: [Row] = [
    Row(hand: "Royal Flush", cards: hand("As Ks Qs Js Ts"), pays: "500:1"),
    Row(hand: "Straight Flush", cards: hand("9h 8h 7h 6h 5h"), pays: "50:1"),
    Row(hand: "Four of a Kind", cards: hand("Qc Qd Qh Qs 3d"), pays: "10:1"),
    Row(hand: "Full House", cards: hand("8s 8d 8c Kh Ks"), pays: "3:1"),
    Row(hand: "Flush", cards: hand("Ad Jd 8d 6d 2d"), pays: "3:2"),
    Row(hand: "Straight", cards: hand("Tc 9d 8s 7h 6c"), pays: "1:1"),
    Row(hand: "Anything less", cards: nil, pays: "Push", note: "A smaller winning hand pushes the Blind."),
  ]

  private let tripsRows: [Row] = [
    Row(hand: "Royal Flush", cards: hand("As Ks Qs Js Ts"), pays: "50:1"),
    Row(hand: "Straight Flush", cards: hand("9h 8h 7h 6h 5h"), pays: "40:1"),
    Row(hand: "Four of a Kind", cards: hand("Qc Qd Qh Qs 3d"), pays: "30:1"),
    Row(hand: "Full House", cards: hand("8s 8d 8c Kh Ks"), pays: "8:1"),
    Row(hand: "Flush", cards: hand("Ad Jd 8d 6d 2d"), pays: "7:1"),
    Row(hand: "Straight", cards: hand("Tc 9d 8s 7h 6c"), pays: "4:1"),
    Row(hand: "Three of a Kind", cards: hand("7s 7d 7c Kh 2s"), pays: "3:1"),
  ]

  private let rules: [(String, String)] = [
    ("Ante", "Pays 1:1 when you win, but only if the dealer qualifies with a pair or better. Otherwise it pushes."),
    ("Blind", "Pays the table above when you win with a straight or better; a smaller winning hand pushes. Loses whenever the dealer wins."),
    ("Play", "Pays 1:1 when you win and loses when the dealer wins, whether or not the dealer qualifies."),
    ("Trips", "Pays on your final five cards alone, even if you lose or fold."),
    ("Raising", "Play 3x or 4x before the flop, 2x after the flop, or 1x after the river. You can raise only once; at the river you must play 1x or fold."),
    ("Ties", "Ante, Blind and Play push. Suits never break a tie."),
  ]

  init() {
    super.init(style: .insetGrouped)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "Pay Tables"
    applySheetStyle()
    tableView.rowHeight = UITableView.automaticDimension
    tableView.estimatedRowHeight = 80
    tableView.register(UTHInfoCell.self, forCellReuseIdentifier: "Info")
  }

  override func numberOfSections(in tableView: UITableView) -> Int { 3 }

  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    [blindRows.count, tripsRows.count, rules.count][section]
  }

  override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
    ["Blind (when you win)", "Trips (your hand only)", "How each bet works"][section]
  }

  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(withIdentifier: "Info", for: indexPath) as! UTHInfoCell
    if indexPath.section < 2 {
      let row = (indexPath.section == 0 ? blindRows : tripsRows)[indexPath.row]
      cell.configure(
        title: row.hand, detail: row.note, value: row.pays,
        valueColor: row.pays == "Push" ? .secondaryLabel : .label,
        cards: row.cards)
    } else {
      let (title, detail) = rules[indexPath.row]
      cell.configure(title: title, detail: detail)
    }
    return cell
  }
}
