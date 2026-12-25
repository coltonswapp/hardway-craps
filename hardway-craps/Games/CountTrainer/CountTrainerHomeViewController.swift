//
//  CountTrainerHomeViewController.swift
//  hardway-craps
//
//  Entry point for the card counting trainer: the intro, three levels of drills in
//  order, beginner helps, and stats.
//

import UIKit

final class CountTrainerHomeViewController: UITableViewController {
  private enum Section: Int, CaseIterable {
    case learn
    case levels
    case helps
    case dealing
    case countQuiz
    case progress
  }

  private enum HelpRow: Int, CaseIterable {
    case cardValues
    case runningCount
  }

  private enum CountQuizRow: Int, CaseIterable {
    case decks
    case trueCount
  }

  private var settings = CountTrainerSettings.load()

  init() {
    super.init(style: .insetGrouped)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "Card Counting"
    navigationItem.leftBarButtonItem = UIBarButtonItem(
      barButtonSystemItem: .close, target: self, action: #selector(close))
    navigationItem.leftBarButtonItem?.accessibilityIdentifier = "countTrainer.close"
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    tableView.reloadData()
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    if !CountTrainerSettings.hasSeenIntro() {
      CountTrainerSettings.markIntroSeen()
      CountTrainerIntroViewController.present(from: self)
    }
  }

  @objc private func close() {
    dismiss(animated: true)
  }

  private func save() {
    settings.save()
  }

  // MARK: - Data source

  override func numberOfSections(in tableView: UITableView) -> Int {
    Section.allCases.count
  }

  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    switch Section(rawValue: section)! {
    case .learn: return 1
    case .levels: return CountDrill.allCases.count
    case .helps: return HelpRow.allCases.count
    case .dealing: return 3
    case .countQuiz: return CountQuizRow.allCases.count
    case .progress: return 1
    }
  }

  override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
    switch Section(rawValue: section)! {
    case .learn: return nil
    case .levels: return "Practice"
    case .helps: return "Training Wheels"
    case .dealing: return "Dealing"
    case .countQuiz: return "Count Quiz"
    case .progress: return "Progress"
    }
  }

  override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
    switch Section(rawValue: section)! {
    case .learn: return "Hi-Lo: 2–6 are +1, 7–9 are 0, and 10–A are −1."
    case .levels: return "Go in order. Move up when you're getting most answers right."
    case .helps: return "Count Quiz only. Turn these off once you can keep the count on your own."
    case .dealing:
      return "Pile Drill deals at this speed; pause it anytime. In Count Quiz, cards wait for Next Card unless Deal Automatically is on."
    case .countQuiz: return "The true count divides the running count by the decks left in the shoe."
    case .progress: return nil
    }
  }

  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    switch Section(rawValue: indexPath.section)! {
    case .learn:
      let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
      var content = cell.defaultContentConfiguration()
      content.text = "How Counting Works"
      content.image = UIImage(systemName: "book.fill")
      cell.contentConfiguration = content
      cell.accessoryType = .disclosureIndicator
      cell.accessibilityIdentifier = "countTrainer.intro"
      return cell

    case .levels:
      let drill = CountDrill.allCases[indexPath.row]
      let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
      var content = cell.defaultContentConfiguration()
      content.text = "Level \(drill.level): \(drill.title)"
      content.secondaryText = drill.summary
      content.secondaryTextProperties.color = .secondaryLabel
      content.image = UIImage(systemName: drill.iconName)
      cell.contentConfiguration = content
      cell.accessoryType = .disclosureIndicator
      cell.accessibilityIdentifier = "countTrainer.drill.\(drill.rawValue)"
      return cell

    case .helps:
      switch HelpRow(rawValue: indexPath.row)! {
      case .cardValues:
        return switchCell(
          "Show Card Values", detail: "A +1 / 0 / −1 tag on each card", isOn: settings.showCardValues,
          id: "countTrainer.toggle.cardValues"
        ) { [weak self] in self?.settings.showCardValues = $0 }
      case .runningCount:
        return switchCell(
          "Show Running Count", detail: "Hidden while you answer", isOn: settings.showRunningCount,
          id: "countTrainer.toggle.runningCount"
        ) { [weak self] in self?.settings.showRunningCount = $0 }
      }

    case .dealing:
      switch indexPath.row {
      case 0:
        return switchCell("Deal Automatically", detail: "Count Quiz", isOn: settings.autoDeal, id: "countTrainer.toggle.autoDeal") {
          [weak self] on in
          guard let self else { return }
          self.settings.autoDeal = on
          self.save()
          self.tableView.reloadSections(IndexSet(integer: Section.dealing.rawValue), with: .none)
        }
      case 1:
        return menuCell(
          "Speed", value: settings.speed.title,
          options: CountTrainerSpeed.allCases.map { ($0.title, $0) }, selected: settings.speed
        ) { [weak self] in self?.settings.speed = $0 }
      default:
        return menuCell(
          "Answer Timer", value: Self.timerTitle(settings.answerTimerSeconds),
          options: CountTrainerSettings.timerOptions.map { (Self.timerTitle($0), $0) },
          selected: settings.answerTimerSeconds
        ) { [weak self] in self?.settings.answerTimerSeconds = $0 }
      }

    case .countQuiz:
      switch CountQuizRow(rawValue: indexPath.row)! {
      case .decks:
        return menuCell(
          "Decks in the Shoe", value: "\(settings.quizDeckCount)",
          options: CountTrainerSettings.deckOptions.map { ("\($0) deck\($0 == 1 ? "" : "s")", $0) },
          selected: settings.quizDeckCount
        ) { [weak self] in self?.settings.quizDeckCount = $0 }
      case .trueCount:
        return switchCell(
          "Ask the True Count", detail: "After the running count", isOn: settings.askTrueCount,
          id: "countTrainer.toggle.trueCount"
        ) { [weak self] in self?.settings.askTrueCount = $0 }
      }

    case .progress:
      let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
      var content = cell.defaultContentConfiguration()
      content.text = "Stats & History"
      content.image = UIImage(systemName: "chart.bar.fill")
      cell.contentConfiguration = content
      cell.accessoryType = .disclosureIndicator
      cell.accessibilityIdentifier = "countTrainer.stats"
      return cell
    }
  }

  private static func timerTitle(_ seconds: Int) -> String {
    seconds == 0 ? "Off" : "\(seconds) sec"
  }

  private func switchCell(
    _ title: String, detail: String?, isOn: Bool, id: String, onChange: @escaping (Bool) -> Void
  ) -> UITableViewCell {
    let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
    var content = cell.defaultContentConfiguration()
    content.text = title
    content.secondaryText = detail
    content.secondaryTextProperties.color = .secondaryLabel
    cell.contentConfiguration = content
    cell.selectionStyle = .none
    let toggle = UISwitch()
    toggle.isOn = isOn
    toggle.accessibilityIdentifier = id
    toggle.addAction(
      UIAction { [weak self] action in
        guard let toggle = action.sender as? UISwitch else { return }
        onChange(toggle.isOn)
        self?.save()
      }, for: .valueChanged)
    cell.accessoryView = toggle
    return cell
  }

  private func menuCell<Value: Equatable>(
    _ title: String, value: String, options: [(String, Value)], selected: Value,
    onSelect: @escaping (Value) -> Void
  ) -> UITableViewCell {
    let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
    var content = cell.defaultContentConfiguration()
    content.text = title
    cell.contentConfiguration = content
    cell.selectionStyle = .none
    var configuration = UIButton.Configuration.plain()
    configuration.title = value
    configuration.baseForegroundColor = .systemBlue
    let button = UIButton(configuration: configuration)
    button.menu = UIMenu(
      options: .singleSelection,
      children: options.map { option in
        UIAction(title: option.0, state: option.1 == selected ? .on : .off) { [weak self] _ in
          onSelect(option.1)
          self?.save()
          self?.tableView.reloadData()
        }
      })
    button.showsMenuAsPrimaryAction = true
    button.sizeToFit()
    cell.accessoryView = button
    return cell
  }

  // MARK: - Delegate

  override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    tableView.deselectRow(at: indexPath, animated: true)
    switch Section(rawValue: indexPath.section)! {
    case .learn:
      CountTrainerIntroViewController.present(from: self)
    case .levels:
      let controller: UIViewController
      switch CountDrill.allCases[indexPath.row] {
      case .cardValues: controller = CardValuesDrillViewController()
      case .pileDrill: controller = PileDrillViewController()
      case .countQuiz: controller = CountQuizViewController()
      }
      navigationController?.pushViewController(controller, animated: true)
    case .progress:
      navigationController?.pushViewController(CountTrainerStatsViewController(), animated: true)
    case .helps, .dealing, .countQuiz:
      break
    }
  }
}

/// Hosts the trainer. iPhone stays in portrait (the table needs the height); iPad rotates.
final class CountTrainerNavigationController: UINavigationController {
  init() {
    super.init(rootViewController: CountTrainerHomeViewController())
    modalPresentationStyle = .fullScreen
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
    traitCollection.userInterfaceIdiom == .pad ? .all : .portrait
  }
}
