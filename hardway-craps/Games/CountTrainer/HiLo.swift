//
//  HiLo.swift
//  hardway-craps
//
//  Hi-Lo card values and count math for the card counting trainer.
//

import Foundation

/// A playing card used by the counting trainer.
struct CountCard: Hashable {
  let rank: PlayingCardView.Rank
  let suit: PlayingCardView.Suit

  /// Hi-Lo tag: 2–6 = +1, 7–9 = 0, 10–A = −1.
  var hiLoValue: Int { HiLo.value(of: rank) }

  /// Blackjack value with an ace counted as 11.
  var blackjackValue: Int {
    switch rank {
    case .ace: return 11
    case .king, .queen, .jack, .ten: return 10
    case .nine: return 9
    case .eight: return 8
    case .seven: return 7
    case .six: return 6
    case .five: return 5
    case .four: return 4
    case .three: return 3
    case .two: return 2
    }
  }

  var isTenValue: Bool { blackjackValue == 10 }
}

extension CountCard: CustomStringConvertible {
  var description: String {
    let suitSymbol: String
    switch suit {
    case .clubs: suitSymbol = "♣"
    case .hearts: suitSymbol = "♥"
    case .diamonds: suitSymbol = "♦"
    case .spades: suitSymbol = "♠"
    }
    return rank.rawValue + suitSymbol
  }
}

enum HiLo {
  static func value(of rank: PlayingCardView.Rank) -> Int {
    switch rank {
    case .two, .three, .four, .five, .six: return 1
    case .seven, .eight, .nine: return 0
    case .ten, .jack, .queen, .king, .ace: return -1
    }
  }

  static func runningCount<S: Sequence>(of cards: S) -> Int where S.Element == CountCard {
    cards.reduce(0) { $0 + $1.hiLoValue }
  }

  /// Decks left in the shoe, rounded to the nearest half-deck (never below half a deck),
  /// which is the precision a player can read off a discard tray.
  static func decksRemaining(cardsRemaining: Int) -> Double {
    let halfDecks = (Double(cardsRemaining) / 26.0).rounded()
    return max(0.5, halfDecks / 2.0)
  }

  /// Running count divided by decks remaining, truncated toward zero.
  static func trueCount(runningCount: Int, decksRemaining: Double) -> Int {
    guard decksRemaining > 0 else { return runningCount }
    return Int(Double(runningCount) / decksRemaining)
  }

  /// Signed display string: "+3", "0", "−2".
  static func format(_ count: Int) -> String {
    if count > 0 { return "+\(count)" }
    if count < 0 { return "−\(-count)" }
    return "0"
  }

  static func formatDecks(_ decks: Double) -> String {
    decks == decks.rounded() ? String(Int(decks)) : String(format: "%.1f", decks)
  }
}

/// A seedable random generator so shuffles and checkpoints are reproducible in tests.
struct SeededGenerator: RandomNumberGenerator {
  private var state: UInt64

  init(seed: UInt64) { state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed }

  mutating func next() -> UInt64 {
    // SplitMix64
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}
