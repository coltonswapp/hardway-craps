//
//  CountShoe.swift
//  hardway-craps
//
//  A multi-deck shoe for the counting trainer.
//

import Foundation

struct CountShoe {
  let deckCount: Int
  /// Fraction of the shoe dealt before a reshuffle is due (checked between rounds).
  let penetration: Double

  private(set) var cards: [CountCard] = []
  private(set) var dealtCount = 0

  var totalCards: Int { deckCount * 52 }
  var cardsRemaining: Int { cards.count }
  var decksRemaining: Double { HiLo.decksRemaining(cardsRemaining: cardsRemaining) }
  /// Cards dealt since the last shuffle, in decks (exact, for drawing the discard tray).
  var decksDealt: Double { Double(dealtCount) / 52.0 }
  var needsReshuffle: Bool { Double(dealtCount) >= Double(totalCards) * penetration }

  init<G: RandomNumberGenerator>(deckCount: Int, penetration: Double = 0.75, using generator: inout G) {
    self.deckCount = max(1, deckCount)
    self.penetration = penetration
    shuffle(using: &generator)
  }

  init(deckCount: Int, penetration: Double = 0.75) {
    var generator = SystemRandomNumberGenerator()
    self.init(deckCount: deckCount, penetration: penetration, using: &generator)
  }

  /// A shoe that deals the given cards in order (for tests).
  init(stacked: [CountCard], deckCount: Int = 1, penetration: Double = 0.75) {
    self.deckCount = deckCount
    self.penetration = penetration
    cards = stacked
  }

  static func freshDecks(_ count: Int) -> [CountCard] {
    var result: [CountCard] = []
    result.reserveCapacity(count * 52)
    for _ in 0..<count {
      for suit in PlayingCardView.Suit.allCases {
        for rank in PlayingCardView.Rank.allCases {
          result.append(CountCard(rank: rank, suit: suit))
        }
      }
    }
    return result
  }

  mutating func shuffle<G: RandomNumberGenerator>(using generator: inout G) {
    cards = Self.freshDecks(deckCount).shuffled(using: &generator)
    dealtCount = 0
  }

  mutating func shuffle() {
    var generator = SystemRandomNumberGenerator()
    shuffle(using: &generator)
  }

  /// Deals the top card. A round never runs a shoe dry at 75% penetration, but if it
  /// somehow does, a fresh deck is added so dealing can continue.
  mutating func draw() -> CountCard {
    if cards.isEmpty {
      var generator = SystemRandomNumberGenerator()
      cards = Self.freshDecks(1).shuffled(using: &generator)
    }
    dealtCount += 1
    return cards.removeFirst()
  }
}
