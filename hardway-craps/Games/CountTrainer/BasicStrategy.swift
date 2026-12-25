//
//  BasicStrategy.swift
//  hardway-craps
//
//  Multi-deck basic strategy (dealer stands on soft 17, double after split allowed,
//  no surrender) used by the Count Quiz bots.
//

import Foundation

enum BlackjackAction: Equatable {
  case hit
  case stand
  case double
  case split
}

struct BlackjackTotal: Equatable {
  let value: Int
  /// True when an ace is still being counted as 11.
  let isSoft: Bool

  init(cards: [CountCard]) {
    var total = cards.reduce(0) { $0 + $1.blackjackValue }
    var softAces = cards.filter { $0.rank == .ace }.count
    while total > 21 && softAces > 0 {
      total -= 10
      softAces -= 1
    }
    value = total
    isSoft = softAces > 0
  }

  var isBust: Bool { value > 21 }
}

enum BasicStrategy {
  /// Dealer upcard value 2...11 (ace = 11).
  static func action(
    for cards: [CountCard], dealerUpcard: CountCard, canDouble: Bool, canSplit: Bool
  ) -> BlackjackAction {
    let up = dealerUpcard.blackjackValue
    let total = BlackjackTotal(cards: cards)

    if canSplit, cards.count == 2, cards[0].blackjackValue == cards[1].blackjackValue,
      shouldSplit(pairValue: cards[0].blackjackValue, upcard: up)
    {
      return .split
    }

    if total.isSoft && cards.count >= 2 {
      return softAction(total: total.value, upcard: up, canDouble: canDouble)
    }
    return hardAction(total: total.value, upcard: up, canDouble: canDouble)
  }

  static func shouldSplit(pairValue: Int, upcard up: Int) -> Bool {
    switch pairValue {
    case 11, 8: return true
    case 10, 5: return false
    case 9: return (2...6).contains(up) || up == 8 || up == 9
    case 7: return (2...7).contains(up)
    case 6: return (2...6).contains(up)
    case 4: return up == 5 || up == 6
    case 2, 3: return (2...7).contains(up)
    default: return false
    }
  }

  private static func hardAction(total: Int, upcard up: Int, canDouble: Bool) -> BlackjackAction {
    let doubleOrHit: BlackjackAction = canDouble ? .double : .hit
    switch total {
    case 17...: return .stand
    case 13...16: return (2...6).contains(up) ? .stand : .hit
    case 12: return (4...6).contains(up) ? .stand : .hit
    case 11: return up == 11 ? .hit : doubleOrHit
    case 10: return (2...9).contains(up) ? doubleOrHit : .hit
    case 9: return (3...6).contains(up) ? doubleOrHit : .hit
    default: return .hit
    }
  }

  private static func softAction(total: Int, upcard up: Int, canDouble: Bool) -> BlackjackAction {
    switch total {
    case 19...: return .stand
    case 18:
      if (3...6).contains(up) { return canDouble ? .double : .stand }
      return (up == 2 || up == 7 || up == 8) ? .stand : .hit
    case 17: return (3...6).contains(up) && canDouble ? .double : .hit
    case 15, 16: return (4...6).contains(up) && canDouble ? .double : .hit
    case 13, 14: return (5...6).contains(up) && canDouble ? .double : .hit
    default: return .hit
    }
  }
}
