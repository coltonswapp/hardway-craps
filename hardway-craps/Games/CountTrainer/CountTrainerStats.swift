//
//  CountTrainerStats.swift
//  hardway-craps
//
//  Live scoring for a drill and the saved history of finished drills.
//

import Foundation

/// The drills, in the order a beginner should take them.
enum CountDrill: String, Codable, CaseIterable {
  case cardValues
  case pileDrill
  case countQuiz

  var title: String {
    switch self {
    case .cardValues: return "Card Values"
    case .pileDrill: return "Pile Drill"
    case .countQuiz: return "Count Quiz"
    }
  }

  var level: Int { (Self.allCases.firstIndex(of: self) ?? 0) + 1 }

  var summary: String {
    switch self {
    case .cardValues: return "One card at a time. Tap its value: +1, 0 or −1."
    case .pileDrill: return "Keep a running total as a deck is dealt into three piles."
    case .countQuiz: return "Keep the count while two players and the dealer play blackjack."
    }
  }

  var iconName: String {
    switch self {
    case .cardValues: return "plusminus"
    case .pileDrill: return "square.stack.3d.up.fill"
    case .countQuiz: return "person.2.fill"
    }
  }
}

enum CountQuestionKind: String, Codable {
  case running
  case trueCount
}

struct CountTrainerSessionRecord: Codable, Equatable, Identifiable {
  var id = UUID()
  let drill: CountDrill
  let startedAt: Date
  var endedAt: Date
  var speed: CountTrainerSpeed
  var deckCount: Int
  var timerSeconds: Int
  var runningAsked = 0
  var runningCorrect = 0
  var trueAsked = 0
  var trueCorrect = 0
  var bestStreak = 0
  var totalAnswerTime: TimeInterval = 0

  var asked: Int { runningAsked + trueAsked }
  var correct: Int { runningCorrect + trueCorrect }
  var accuracy: Double { asked == 0 ? 0 : Double(correct) / Double(asked) }
  var averageAnswerTime: TimeInterval { asked == 0 ? 0 : totalAnswerTime / Double(asked) }
}

/// Scores one drill as it is played.
struct CountTrainerScorekeeper {
  private(set) var record: CountTrainerSessionRecord
  private(set) var streak = 0

  init(drill: CountDrill, settings: CountTrainerSettings, deckCount: Int, now: Date = Date()) {
    record = CountTrainerSessionRecord(
      drill: drill, startedAt: now, endedAt: now, speed: settings.speed,
      deckCount: deckCount, timerSeconds: settings.answerTimerSeconds)
  }

  mutating func recordAnswer(kind: CountQuestionKind, correct: Bool, answerTime: TimeInterval, now: Date = Date()) {
    switch kind {
    case .running:
      record.runningAsked += 1
      if correct { record.runningCorrect += 1 }
    case .trueCount:
      record.trueAsked += 1
      if correct { record.trueCorrect += 1 }
    }
    streak = correct ? streak + 1 : 0
    record.bestStreak = max(record.bestStreak, streak)
    record.totalAnswerTime += answerTime
    record.endedAt = now
  }
}

/// Saved drills, newest last, kept in UserDefaults.
final class CountTrainerHistory {
  static let shared = CountTrainerHistory()
  static let maxRecords = 200

  private let defaults: UserDefaults
  private let key = "CountTrainerSessionHistory"

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
  }

  func all() -> [CountTrainerSessionRecord] {
    guard let data = defaults.data(forKey: key),
      let records = try? JSONDecoder().decode([CountTrainerSessionRecord].self, from: data)
    else { return [] }
    return records
  }

  func records(for drill: CountDrill) -> [CountTrainerSessionRecord] {
    all().filter { $0.drill == drill }
  }

  /// Saves a drill if at least one question was answered.
  func save(_ record: CountTrainerSessionRecord) {
    guard record.asked > 0 else { return }
    var records = all()
    records.append(record)
    if records.count > Self.maxRecords { records.removeFirst(records.count - Self.maxRecords) }
    if let data = try? JSONEncoder().encode(records) { defaults.set(data, forKey: key) }
  }

  func clear() {
    defaults.removeObject(forKey: key)
  }
}
