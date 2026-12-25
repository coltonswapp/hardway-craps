//
//  CountTrainerStatsViewController.swift
//  hardway-craps
//
//  Accuracy, streaks, and a trend of recent sessions for each drill.
//

import UIKit

final class CountTrainerStatsViewController: UIViewController {
  private let history: CountTrainerHistory
  private var drill: CountDrill = .cardValues
  private let segmented = UISegmentedControl(items: CountDrill.allCases.map(\.title))
  private let scrollView = UIScrollView()
  private let contentStack = UIStackView()

  init(history: CountTrainerHistory = .shared) {
    self.history = history
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "Stats"
    view.backgroundColor = .systemGroupedBackground
    navigationItem.rightBarButtonItem = UIBarButtonItem(
      image: UIImage(systemName: "trash"), style: .plain, target: self, action: #selector(confirmClear))
    navigationItem.rightBarButtonItem?.accessibilityLabel = "Clear History"

    segmented.selectedSegmentIndex = 0
    segmented.addTarget(self, action: #selector(drillChanged), for: .valueChanged)

    contentStack.axis = .vertical
    contentStack.spacing = 16
    contentStack.translatesAutoresizingMaskIntoConstraints = false
    scrollView.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(scrollView)
    scrollView.addSubview(contentStack)
    let readable = scrollView.frameLayoutGuide
    NSLayoutConstraint.activate([
      scrollView.topAnchor.constraint(equalTo: view.topAnchor),
      scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
      scrollView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
      scrollView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
      contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 16),
      contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
      contentStack.centerXAnchor.constraint(equalTo: readable.centerXAnchor),
      contentStack.widthAnchor.constraint(lessThanOrEqualToConstant: 640),
      {
        let c = contentStack.widthAnchor.constraint(equalTo: readable.widthAnchor, constant: -32)
        c.priority = .defaultHigh
        return c
      }(),
    ])
    reload()
  }

  @objc private func drillChanged() {
    drill = CountDrill.allCases[segmented.selectedSegmentIndex]
    reload()
  }

  @objc private func confirmClear() {
    let alert = UIAlertController(
      title: "Clear Counting History?", message: "This deletes every saved drill for both modes.",
      preferredStyle: .alert)
    alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
    alert.addAction(
      UIAlertAction(title: "Clear", style: .destructive) { [weak self] _ in
        self?.history.clear()
        self?.reload()
      })
    present(alert, animated: true)
  }

  private func reload() {
    contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
    contentStack.addArrangedSubview(segmented)

    let records = history.records(for: drill)
    guard !records.isEmpty else {
      let empty = UILabel()
      empty.text = "No \(drill.title) sessions yet.\nAnswer a question and it shows up here."
      empty.numberOfLines = 0
      empty.textAlignment = .center
      empty.textColor = .secondaryLabel
      empty.font = .systemFont(ofSize: 15)
      contentStack.addArrangedSubview(spacer(24))
      contentStack.addArrangedSubview(empty)
      return
    }

    let asked = records.reduce(0) { $0 + $1.asked }
    let correct = records.reduce(0) { $0 + $1.correct }
    let best = records.map(\.bestStreak).max() ?? 0
    let totalTime = records.reduce(0) { $0 + $1.totalAnswerTime }

    var tiles = [
      tile("Accuracy", Self.percent(Double(correct) / Double(max(1, asked)))),
      tile("Best Streak", "\(best)"),
      tile("Questions", "\(asked)"),
      tile("Avg Answer", String(format: "%.1fs", totalTime / Double(max(1, asked)))),
    ]
    if drill == .countQuiz, records.contains(where: { $0.trueAsked > 0 }) {
      let rcAsked = records.reduce(0) { $0 + $1.runningAsked }
      let rcCorrect = records.reduce(0) { $0 + $1.runningCorrect }
      let tcAsked = records.reduce(0) { $0 + $1.trueAsked }
      let tcCorrect = records.reduce(0) { $0 + $1.trueCorrect }
      tiles.append(tile("Running Count", Self.percent(Double(rcCorrect) / Double(max(1, rcAsked)))))
      tiles.append(tile("True Count", Self.percent(Double(tcCorrect) / Double(max(1, tcAsked)))))
    }
    contentStack.addArrangedSubview(tileGrid(tiles))

    contentStack.addArrangedSubview(sectionTitle(records.count > 20 ? "Accuracy, last 20 sessions" : "Accuracy by session"))
    contentStack.addArrangedSubview(trendChart(Array(records.suffix(20))))

    contentStack.addArrangedSubview(sectionTitle("Recent Sessions"))
    let list = card()
    let listStack = UIStackView()
    listStack.axis = .vertical
    listStack.spacing = 12
    listStack.translatesAutoresizingMaskIntoConstraints = false
    list.addSubview(listStack)
    pin(listStack, in: list, inset: 14)
    for (index, record) in records.reversed().prefix(15).enumerated() {
      if index > 0 { listStack.addArrangedSubview(divider()) }
      listStack.addArrangedSubview(sessionRow(record))
    }
    contentStack.addArrangedSubview(list)
  }

  // MARK: - Building blocks

  private static func percent(_ value: Double) -> String {
    "\(Int((value * 100).rounded()))%"
  }

  private func card() -> UIView {
    let view = UIView()
    view.backgroundColor = .secondarySystemGroupedBackground
    view.layer.cornerRadius = 14
    view.layer.cornerCurve = .continuous
    return view
  }

  private func pin(_ child: UIView, in parent: UIView, inset: CGFloat) {
    NSLayoutConstraint.activate([
      child.topAnchor.constraint(equalTo: parent.topAnchor, constant: inset),
      child.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -inset),
      child.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: inset),
      child.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -inset),
    ])
  }

  private func spacer(_ height: CGFloat) -> UIView {
    let view = UIView()
    view.heightAnchor.constraint(equalToConstant: height).isActive = true
    return view
  }

  private func divider() -> UIView {
    let view = UIView()
    view.backgroundColor = .separator
    view.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
    return view
  }

  private func sectionTitle(_ text: String) -> UILabel {
    let label = UILabel()
    label.text = text.uppercased()
    label.font = .systemFont(ofSize: 13)
    label.textColor = .secondaryLabel
    return label
  }

  private func tile(_ title: String, _ value: String) -> UIView {
    let view = card()
    let valueLabel = UILabel()
    valueLabel.text = value
    valueLabel.font = .monospacedDigitSystemFont(ofSize: 26, weight: .bold)
    valueLabel.textColor = .label
    let titleLabel = UILabel()
    titleLabel.text = title
    titleLabel.font = .systemFont(ofSize: 13, weight: .medium)
    titleLabel.textColor = .secondaryLabel
    let stack = UIStackView(arrangedSubviews: [valueLabel, titleLabel])
    stack.axis = .vertical
    stack.spacing = 2
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    pin(stack, in: view, inset: 14)
    return view
  }

  private func tileGrid(_ tiles: [UIView]) -> UIView {
    let grid = UIStackView()
    grid.axis = .vertical
    grid.spacing = 10
    stride(from: 0, to: tiles.count, by: 2).forEach { start in
      let row = UIStackView(arrangedSubviews: Array(tiles[start..<min(start + 2, tiles.count)]))
      row.axis = .horizontal
      row.spacing = 10
      row.distribution = .fillEqually
      grid.addArrangedSubview(row)
    }
    return grid
  }

  /// One bar per session, oldest on the left, height = accuracy.
  private func trendChart(_ records: [CountTrainerSessionRecord]) -> UIView {
    let container = card()
    let bars = UIStackView()
    bars.axis = .horizontal
    bars.alignment = .bottom
    bars.spacing = 4
    bars.distribution = .fillEqually
    bars.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(bars)
    pin(bars, in: container, inset: 14)
    let chartHeight: CGFloat = 120
    bars.heightAnchor.constraint(equalToConstant: chartHeight).isActive = true

    for record in records {
      let column = UIView()
      let bar = UIView()
      bar.backgroundColor = record.accuracy >= 0.9 ? .systemGreen : record.accuracy >= 0.7 ? .systemYellow : .systemRed
      bar.layer.cornerRadius = 3
      bar.translatesAutoresizingMaskIntoConstraints = false
      column.addSubview(bar)
      let height = max(3, chartHeight * CGFloat(record.accuracy))
      NSLayoutConstraint.activate([
        column.heightAnchor.constraint(equalToConstant: chartHeight),
        bar.leadingAnchor.constraint(equalTo: column.leadingAnchor),
        bar.trailingAnchor.constraint(equalTo: column.trailingAnchor),
        bar.bottomAnchor.constraint(equalTo: column.bottomAnchor),
        bar.heightAnchor.constraint(equalToConstant: height),
      ])
      column.isAccessibilityElement = true
      column.accessibilityLabel = "\(Self.percent(record.accuracy)) on \(Self.dateFormatter.string(from: record.startedAt))"
      bars.addArrangedSubview(column)
    }
    // Keep a lone bar from stretching across the whole chart.
    for _ in records.count..<max(records.count, 8) {
      bars.addArrangedSubview(UIView())
    }
    return container
  }

  private static let dateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateStyle = .medium
    formatter.timeStyle = .short
    return formatter
  }()

  private func sessionRow(_ record: CountTrainerSessionRecord) -> UIView {
    let title = UILabel()
    title.text = Self.dateFormatter.string(from: record.startedAt)
    title.font = .systemFont(ofSize: 15, weight: .medium)
    let detail = UILabel()
    var parts = ["\(record.correct)/\(record.asked) correct", "best streak \(record.bestStreak)", record.speed.title]
    if record.drill == .countQuiz { parts.append("\(record.deckCount) deck\(record.deckCount == 1 ? "" : "s")") }
    if record.timerSeconds > 0 { parts.append("\(record.timerSeconds)s timer") }
    detail.text = parts.joined(separator: " · ")
    detail.font = .systemFont(ofSize: 13)
    detail.textColor = .secondaryLabel
    detail.numberOfLines = 0
    let left = UIStackView(arrangedSubviews: [title, detail])
    left.axis = .vertical
    left.spacing = 2
    let accuracy = UILabel()
    accuracy.text = Self.percent(record.accuracy)
    accuracy.font = .monospacedDigitSystemFont(ofSize: 17, weight: .bold)
    accuracy.setContentHuggingPriority(.required, for: .horizontal)
    accuracy.setContentCompressionResistancePriority(.required, for: .horizontal)
    let row = UIStackView(arrangedSubviews: [left, accuracy])
    row.axis = .horizontal
    row.alignment = .center
    row.spacing = 12
    return row
  }
}
