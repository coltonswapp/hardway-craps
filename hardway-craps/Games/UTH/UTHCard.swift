//
//  UTHCard.swift
//  hardway-craps
//
//  Card and deck model for Ultimate Texas Hold'em.
//

import Foundation

struct UTHCard: Hashable, CustomStringConvertible {
  let rank: PlayingCardView.Rank
  let suit: PlayingCardView.Suit

  /// Poker rank value: 2...14, ace high.
  var value: Int { Self.value(of: rank) }

  static func value(of rank: PlayingCardView.Rank) -> Int {
    switch rank {
    case .two: return 2
    case .three: return 3
    case .four: return 4
    case .five: return 5
    case .six: return 6
    case .seven: return 7
    case .eight: return 8
    case .nine: return 9
    case .ten: return 10
    case .jack: return 11
    case .queen: return 12
    case .king: return 13
    case .ace: return 14
    }
  }

  var description: String {
    let suitChar: String
    switch suit {
    case .clubs: suitChar = "c"
    case .diamonds: suitChar = "d"
    case .hearts: suitChar = "h"
    case .spades: suitChar = "s"
    }
    return rank.rawValue + suitChar
  }
}

extension UTHCard {
  /// Parses short notation such as "As", "10h", "Td", "2c". Intended for tests and debugging.
  init?(_ notation: String) {
    guard notation.count >= 2, let suitChar = notation.last else { return nil }
    var rankText = String(notation.dropLast()).uppercased()
    if rankText == "T" { rankText = "10" }
    guard let rank = PlayingCardView.Rank(rawValue: rankText) else { return nil }
    let suit: PlayingCardView.Suit
    switch suitChar.lowercased() {
    case "c": suit = .clubs
    case "d": suit = .diamonds
    case "h": suit = .hearts
    case "s": suit = .spades
    default: return nil
    }
    self.init(rank: rank, suit: suit)
  }
}

/// A single 52-card deck, freshly shuffled each round.
struct UTHDeck {
  private(set) var cards: [UTHCard]

  static var fullDeck: [UTHCard] {
    PlayingCardView.Suit.allCases.flatMap { suit in
      PlayingCardView.Rank.allCases.map { UTHCard(rank: $0, suit: suit) }
    }
  }

  init<G: RandomNumberGenerator>(using generator: inout G) {
    cards = Self.fullDeck.shuffled(using: &generator)
  }

  init() {
    var generator = SystemRandomNumberGenerator()
    self.init(using: &generator)
  }

  /// A deck that deals the given cards first, in order. Intended for tests.
  init(stacked top: [UTHCard]) {
    let rest = Self.fullDeck.filter { !top.contains($0) }
    cards = top + rest
  }

  var remaining: Int { cards.count }

  mutating func draw() -> UTHCard {
    precondition(!cards.isEmpty, "UTH deck exhausted")
    return cards.removeFirst()
  }
}
