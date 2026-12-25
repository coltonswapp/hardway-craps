//
//  CountBreakdownViewController.swift
//  hardway-craps
//
//  A sheet listing every card since the last question: where it went, its Hi-Lo value,
//  and the running count after it.
//

import UIKit

struct CountBreakdownEntry {
  let card: CountCard
  /// Where the card went: "Player 1", "Dealer (hole card)", "Pile 2"…
  let place: String
}

final class CountBreakdownViewController: UITableViewController {
  private let entries: [CountBreakdownEntry]
  private let startCount: Int

  /// Presents the breakdown as a standard app sheet.
  static func present(from presenter: UIViewController, entries: [CountBreakdownEntry], startCount: Int) {
    let controller = CountBreakdownViewController(entries: entries, startCount: startCount)
    let nav = UINavigationController(rootViewController: controller)
    nav.sheetPresentationController?.applyAppSheetStyle()
    presenter.present(nav, animated: true)
  }

  init(entries: [CountBreakdownEntry], startCount: Int) {
    self.entries = entries
    self.startCount = startCount
    super.init(style: .insetGrouped)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  private var endCount: Int { startCount + HiLo.runningCount(of: entries.map(\.card)) }

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "Breakdown"
    applySheetStyle()
    navigationItem.rightBarButtonItem = UIBarButtonItem(
      barButtonSystemItem: .done, target: self, action: #selector(done))
    tableView.allowsSelection = false
  }

  @objc private func done() {
    dismiss(animated: true)
  }

  override func numberOfSections(in tableView: UITableView) -> Int { 2 }

  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    section == 0 ? 1 : entries.count
  }

  override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
    section == 0 ? nil : "Cards since the last question"
  }

  override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
    section == 1 ? "Hi-Lo: 2–6 are +1, 7–9 are 0, and 10–A are −1." : nil
  }

  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
    var content = UIListContentConfiguration.valueCell()

    if indexPath.section == 0 {
      content.text = "\(HiLo.format(startCount)) → \(HiLo.format(endCount))"
      content.textProperties.font = .monospacedDigitSystemFont(ofSize: 22, weight: .bold)
      content.secondaryText = "\(entries.count) card\(entries.count == 1 ? "" : "s")"
      cell.contentConfiguration = content
      return cell
    }

    let entry = entries[indexPath.row]
    let runningAfter = startCount + HiLo.runningCount(of: entries.prefix(indexPath.row + 1).map(\.card))
    content = UIListContentConfiguration.subtitleCell()
    let cardText = NSMutableAttributedString(
      string: entry.card.description,
      attributes: [
        .foregroundColor: entry.card.suit.color,
        .font: UIFont.systemFont(ofSize: 17, weight: .semibold),
      ])
    let value = entry.card.hiLoValue
    let valueColor: UIColor = value > 0 ? .systemGreen : value < 0 ? .systemRed : .secondaryLabel
    cardText.append(
      NSAttributedString(
        string: "   \(HiLo.format(value))",
        attributes: [.foregroundColor: valueColor, .font: UIFont.monospacedDigitSystemFont(ofSize: 17, weight: .semibold)]))
    content.attributedText = cardText
    content.secondaryText = entry.place
    content.secondaryTextProperties.color = .secondaryLabel
    cell.contentConfiguration = content

    let running = UILabel()
    running.text = HiLo.format(runningAfter)
    running.font = .monospacedDigitSystemFont(ofSize: 17, weight: .regular)
    running.textColor = .secondaryLabel
    running.sizeToFit()
    cell.accessoryView = running
    return cell
  }
}
