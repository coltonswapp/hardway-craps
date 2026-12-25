//
//  CountQuizSupport.swift
//  hardway-craps
//
//  Checkpoint scheduling and multiple-choice answers for the counting trainer.
//

import Foundation

/// Decides which checkpoint opportunities become questions: one every `gap` opportunities,
/// with a new random gap after each question.
struct CountCheckpointScheduler {
  let gap: ClosedRange<Int>
  private var generator: SeededGenerator
  private var remaining: Int

  init(gap: ClosedRange<Int>, generator: SeededGenerator = SeededGenerator(seed: UInt64.random(in: 1...UInt64.max))) {
    self.gap = gap
    self.generator = generator
    remaining = 0
    remaining = Int.random(in: gap, using: &self.generator)
  }

  /// Call once per opportunity. Returns true when this one should be a question.
  mutating func shouldAsk() -> Bool {
    remaining -= 1
    guard remaining <= 0 else { return false }
    remaining = Int.random(in: gap, using: &generator)
    return true
  }

  /// Starts a new gap, e.g. after a forced question or a reshuffle.
  mutating func reset() {
    remaining = Int.random(in: gap, using: &generator)
  }
}

enum CountAnswerChoices {
  /// Four distinct choices, sorted ascending, containing `correct`, all within ±3 of it.
  static func make(correct: Int, using generator: inout SeededGenerator) -> [Int] {
    var choices: Set<Int> = [correct]
    if Bool.random(using: &generator) {
      // A run of four consecutive numbers with the answer anywhere in it.
      let start = correct - Int.random(in: 0...3, using: &generator)
      choices = Set(start..<(start + 4))
    } else {
      let offsets = [-3, -2, -1, 1, 2, 3].shuffled(using: &generator)
      for offset in offsets where choices.count < 4 {
        choices.insert(correct + offset)
      }
    }
    return choices.sorted()
  }

  /// Four consecutive choices inside `range` that contain `correct` (fewer if the range is smaller).
  static func make(correct: Int, within range: ClosedRange<Int>) -> [Int] {
    let count = min(4, range.count)
    let lowest = max(range.lowerBound, correct - (count - 1))
    let highest = min(correct, range.upperBound - (count - 1))
    let start = lowest <= highest ? Int.random(in: lowest...highest) : range.lowerBound
    return Array(start..<(start + count))
  }

  static func make(correct: Int) -> [Int] {
    var generator = SeededGenerator(seed: UInt64.random(in: 1...UInt64.max))
    return make(correct: correct, using: &generator)
  }
}

enum PileDrill {
  static let pileCount = 3

  /// Splits a deck into deals of one card per pile; the last deal may be short.
  static func passes(from cards: [CountCard]) -> [[CountCard]] {
    stride(from: 0, to: cards.count, by: pileCount).map {
      Array(cards[$0..<min($0 + pileCount, cards.count)])
    }
  }
}
