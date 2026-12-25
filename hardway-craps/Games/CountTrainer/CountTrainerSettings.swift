//
//  CountTrainerSettings.swift
//  hardway-craps
//
//  Settings for the card counting trainer.
//

import Foundation

enum CountTrainerSpeed: String, CaseIterable, Codable {
  case slow
  case normal
  case fast
  case casino

  var title: String {
    switch self {
    case .slow: return "Slow"
    case .normal: return "Normal"
    case .fast: return "Fast"
    case .casino: return "Casino"
    }
  }

  /// Multiplier applied to every deal animation and pause.
  var durationScale: Double {
    switch self {
    case .slow: return 1.5
    case .normal: return 1.0
    case .fast: return 0.7
    case .casino: return 0.5
    }
  }
}

struct CountTrainerSettings: Equatable {
  static let deckOptions = [1, 2, 6, 8]
  /// 0 means no timer.
  static let timerOptions = [0, 3, 5, 10]

  var quizDeckCount = 6
  var speed: CountTrainerSpeed = .normal
  var answerTimerSeconds = 0
  /// Off: cards wait for a tap on Next. On: cards deal by themselves at `speed`.
  var autoDeal = false
  /// Training wheels: a +1 / 0 / −1 tag on each card as it lands.
  var showCardValues = true
  /// Training wheels: the running count shown on the table while dealing.
  var showRunningCount = true
  /// Count Quiz also asks for the true count after the running count.
  var askTrueCount = false

  private enum Keys {
    static let deckCount = "CountTrainerDeckCount"
    static let speed = "CountTrainerSpeed"
    static let timer = "CountTrainerAnswerTimer"
    static let autoDeal = "CountTrainerAutoDeal"
    static let showCardValues = "CountTrainerShowCardValues"
    static let showRunningCount = "CountTrainerShowRunningCount"
    static let askTrueCount = "CountTrainerAskTrueCount"
  }

  static func load(from defaults: UserDefaults = .standard) -> CountTrainerSettings {
    var settings = CountTrainerSettings()
    func bool(_ key: String, _ fallback: Bool) -> Bool {
      defaults.object(forKey: key) == nil ? fallback : defaults.bool(forKey: key)
    }
    let decks = defaults.integer(forKey: Keys.deckCount)
    if deckOptions.contains(decks) { settings.quizDeckCount = decks }
    if let raw = defaults.string(forKey: Keys.speed), let speed = CountTrainerSpeed(rawValue: raw) {
      settings.speed = speed
    }
    let timer = defaults.integer(forKey: Keys.timer)
    if timerOptions.contains(timer) { settings.answerTimerSeconds = timer }
    settings.autoDeal = bool(Keys.autoDeal, settings.autoDeal)
    settings.showCardValues = bool(Keys.showCardValues, settings.showCardValues)
    settings.showRunningCount = bool(Keys.showRunningCount, settings.showRunningCount)
    settings.askTrueCount = bool(Keys.askTrueCount, settings.askTrueCount)
    return settings
  }

  func save(to defaults: UserDefaults = .standard) {
    defaults.set(quizDeckCount, forKey: Keys.deckCount)
    defaults.set(speed.rawValue, forKey: Keys.speed)
    defaults.set(answerTimerSeconds, forKey: Keys.timer)
    defaults.set(autoDeal, forKey: Keys.autoDeal)
    defaults.set(showCardValues, forKey: Keys.showCardValues)
    defaults.set(showRunningCount, forKey: Keys.showRunningCount)
    defaults.set(askTrueCount, forKey: Keys.askTrueCount)
  }

  /// Whether the intro has been shown once.
  static func hasSeenIntro(_ defaults: UserDefaults = .standard) -> Bool {
    defaults.bool(forKey: "CountTrainerHasSeenIntro")
  }

  static func markIntroSeen(_ defaults: UserDefaults = .standard) {
    defaults.set(true, forKey: "CountTrainerHasSeenIntro")
  }
}
