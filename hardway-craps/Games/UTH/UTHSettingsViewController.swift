//
//  UTHSettingsViewController.swift
//  hardway-craps
//

import UIKit

final class UTHSettingsViewController: BaseSettingsViewController {

  private var settings = UTHSettings.load()

  private enum Row {
    case gameDetails, payTables, atm
    case showHandNames, showTrips, gameSpeed, autoRebet
  }

  private let sections: [(title: String?, rows: [Row])] = [
    (nil, [.gameDetails, .payTables, .atm]),
    ("Table", [.showTrips, .autoRebet]),
    ("Display", [.gameSpeed, .showHandNames]),
  ]

  override func setupViewController() {
    super.setupViewController()
    title = "UTH Settings"
  }

  private func update(_ change: (inout UTHSettings) -> Void) {
    change(&settings)
    settings.save()
    onSettingsChanged?()
  }

  // MARK: - Table View Data Source

  override func numberOfSections(in tableView: UITableView) -> Int {
    sections.count
  }

  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    sections[section].rows.count
  }

  override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
    sections[section].title
  }

  override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell = tableView.dequeueReusableCell(withIdentifier: "SettingsCell", for: indexPath)
    cell.textLabel?.textColor = HardwayColors.primaryText
    cell.selectionStyle = .none
    cell.accessoryType = .none
    cell.contentView.subviews.forEach { $0.removeFromSuperview() }

    switch sections[indexPath.section].rows[indexPath.row] {
    case .payTables:
      configureActionCell(cell, title: "Pay Tables", icon: "list.bullet.rectangle") {}
    case .gameDetails:
      configureActionCell(cell, title: "Game Details", icon: "chart.line.uptrend.xyaxis") {}
    case .atm:
      configureATMCell(cell) { [weak self] amount in
        self?.onHitATM?(amount)
      }
    case .showTrips:
      configureSwitchCell(cell, title: "Trips Side Bet", isOn: settings.showTrips) { [weak self] isOn in
        self?.update { $0.showTrips = isOn }
      }
    case .autoRebet:
      configureSwitchCell(cell, title: "Repeat Last Bet", isOn: settings.autoRebet) { [weak self] isOn in
        self?.update { $0.autoRebet = isOn }
      }
    case .showHandNames:
      configureSwitchCell(cell, title: "Show Hand Names", isOn: settings.showHandNames) { [weak self] isOn in
        self?.update { $0.showHandNames = isOn }
      }
    case .gameSpeed:
      configureSpeedCell(cell)
    }
    return cell
  }

  // MARK: - Game Speed

  private static let speedSteps: [Double] = [0.5, 0.75, 1, 1.25, 1.5, 2]

  private func speedText(_ speed: Double) -> String {
    speed == 1 ? "Normal" : String(format: "%gx", speed)
  }

  /// Slider that snaps to the speed steps; slower gives more time to read hands before payouts.
  private func configureSpeedCell(_ cell: UITableViewCell) {
    let title = createStandardLabel(text: "Game Speed")
    let value = createSecondaryLabel(text: speedText(settings.gameSpeed))
    value.textAlignment = .right
    let slider = UISlider()
    slider.minimumValue = 0
    slider.maximumValue = Float(Self.speedSteps.count - 1)
    slider.value = Float(Self.speedSteps.firstIndex(of: settings.gameSpeed) ?? 2)
    slider.minimumValueImage = UIImage(systemName: "tortoise.fill")
    slider.maximumValueImage = UIImage(systemName: "hare.fill")
    slider.tintColor = .systemBlue
    slider.accessibilityLabel = "Game speed"
    slider.addAction(UIAction { [weak self, weak slider, weak value] _ in
      guard let self, let slider else { return }
      let index = Int(slider.value.rounded())
      slider.value = Float(index)
      let speed = Self.speedSteps[index]
      value?.text = self.speedText(speed)
      if speed != self.settings.gameSpeed {
        HapticsHelper.lightHaptic()
        self.update { $0.gameSpeed = speed }
      }
    }, for: .valueChanged)

    for view in [title, value, slider] as [UIView] {
      view.translatesAutoresizingMaskIntoConstraints = false
      cell.contentView.addSubview(view)
    }
    NSLayoutConstraint.activate([
      title.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 12),
      title.leadingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.leadingAnchor),
      value.centerYAnchor.constraint(equalTo: title.centerYAnchor),
      value.trailingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.trailingAnchor),
      slider.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 8),
      slider.leadingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.leadingAnchor),
      slider.trailingAnchor.constraint(equalTo: cell.contentView.layoutMarginsGuide.trailingAnchor),
      slider.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -12),
    ])
  }

  // MARK: - Table View Delegate

  override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    tableView.deselectRow(at: indexPath, animated: true)
    if sections[indexPath.section].rows[indexPath.row] == .payTables {
      navigationController?.pushViewController(UTHPayTableViewController(), animated: true)
    }
    if sections[indexPath.section].rows[indexPath.row] == .gameDetails {
      onShowGameDetails?()
    }
  }
}
