//
//  UTHHandEvaluator.swift
//  hardway-craps
//
//  Best-five-of-seven poker hand evaluation.
//

import Foundation

enum UTHHandCategory: Int, Comparable, CaseIterable {
  case highCard = 0
  case pair
  case twoPair
  case threeOfAKind
  case straight
  case flush
  case fullHouse
  case fourOfAKind
  case straightFlush
  case royalFlush

  static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

  var displayName: String {
    switch self {
    case .highCard: return "High Card"
    case .pair: return "Pair"
    case .twoPair: return "Two Pair"
    case .threeOfAKind: return "Three of a Kind"
    case .straight: return "Straight"
    case .flush: return "Flush"
    case .fullHouse: return "Full House"
    case .fourOfAKind: return "Four of a Kind"
    case .straightFlush: return "Straight Flush"
    case .royalFlush: return "Royal Flush"
    }
  }
}

struct UTHHandRank: Comparable {
  let category: UTHHandCategory
  /// Rank values for tie-breaking, most significant first (e.g. pair rank, then kickers).
  let tiebreakers: [Int]
  /// The five cards that make the hand.
  let cards: [UTHCard]

  static func < (lhs: Self, rhs: Self) -> Bool {
    if lhs.category != rhs.category { return lhs.category < rhs.category }
    return lhs.tiebreakers.lexicographicallyPrecedes(rhs.tiebreakers)
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.category == rhs.category && lhs.tiebreakers == rhs.tiebreakers
  }

  /// Dealer qualifies with a pair or better.
  var qualifiesForDealer: Bool { category >= .pair }

  /// Display name, e.g. "Pair of Kings", "Flush".
  var displayName: String {
    switch category {
    case .pair:
      return "Pair of \(Self.pluralName(tiebreakers[0]))"
    case .threeOfAKind:
      return "Three \(Self.pluralName(tiebreakers[0]))"
    case .highCard:
      return "\(Self.singularName(tiebreakers[0])) High"
    default:
      return category.displayName
    }
  }

  private static func singularName(_ value: Int) -> String {
    switch value {
    case 14: return "Ace"
    case 13: return "King"
    case 12: return "Queen"
    case 11: return "Jack"
    default: return "\(value)"
    }
  }

  private static func pluralName(_ value: Int) -> String {
    switch value {
    case 14: return "Aces"
    case 13: return "Kings"
    case 12: return "Queens"
    case 11: return "Jacks"
    case 6: return "6s"
    default: return "\(value)s"
    }
  }
}

enum UTHHandEvaluator {

  /// Best 5-card hand from 5 to 7 cards.
  static func bestHand(from cards: [UTHCard]) -> UTHHandRank {
    precondition(cards.count >= 5 && cards.count <= 7, "Evaluate 5 to 7 cards")
    var best: UTHHandRank?
    for combo in combinations(cards, choose: 5) {
      let rank = evaluateFive(combo)
      if best == nil || best! < rank { best = rank }
    }
    return best!
  }

  /// Evaluates exactly five cards.
  static func evaluateFive(_ cards: [UTHCard]) -> UTHHandRank {
    precondition(cards.count == 5)
    let values = cards.map(\.value).sorted(by: >)
    let isFlush = Set(cards.map(\.suit)).count == 1
    let straightHigh = straightHighCard(values)

    // Group by rank: sort groups by count desc, then rank desc.
    var counts: [Int: Int] = [:]
    for v in values { counts[v, default: 0] += 1 }
    let groups = counts.sorted { a, b in
      a.value != b.value ? a.value > b.value : a.key > b.key
    }
    let groupRanks = groups.map(\.key)
    let shape = groups.map(\.value)

    // Order the five cards for display: grouped cards first, then by rank.
    let ordered: [UTHCard]
    if let high = straightHigh {
      ordered = orderStraight(cards, high: high)
    } else {
      ordered = cards.sorted { a, b in
        let ca = counts[a.value]!, cb = counts[b.value]!
        return ca != cb ? ca > cb : a.value > b.value
      }
    }

    if let high = straightHigh, isFlush {
      let category: UTHHandCategory = high == 14 ? .royalFlush : .straightFlush
      return UTHHandRank(category: category, tiebreakers: [high], cards: ordered)
    }
    if shape == [4, 1] {
      return UTHHandRank(category: .fourOfAKind, tiebreakers: groupRanks, cards: ordered)
    }
    if shape == [3, 2] {
      return UTHHandRank(category: .fullHouse, tiebreakers: groupRanks, cards: ordered)
    }
    if isFlush {
      return UTHHandRank(category: .flush, tiebreakers: values, cards: ordered)
    }
    if let high = straightHigh {
      return UTHHandRank(category: .straight, tiebreakers: [high], cards: ordered)
    }
    if shape == [3, 1, 1] {
      return UTHHandRank(category: .threeOfAKind, tiebreakers: groupRanks, cards: ordered)
    }
    if shape == [2, 2, 1] {
      return UTHHandRank(category: .twoPair, tiebreakers: groupRanks, cards: ordered)
    }
    if shape == [2, 1, 1, 1] {
      return UTHHandRank(category: .pair, tiebreakers: groupRanks, cards: ordered)
    }
    return UTHHandRank(category: .highCard, tiebreakers: values, cards: ordered)
  }

  // MARK: - Helpers

  /// Returns the straight's high card for 5 descending values, treating A-2-3-4-5 as a 5-high straight.
  private static func straightHighCard(_ descending: [Int]) -> Int? {
    guard Set(descending).count == 5 else { return nil }
    if descending == [14, 5, 4, 3, 2] { return 5 }
    return descending.first! - descending.last! == 4 ? descending.first! : nil
  }

  private static func orderStraight(_ cards: [UTHCard], high: Int) -> [UTHCard] {
    // Wheel: ace plays low, so it goes last.
    func straightValue(_ c: UTHCard) -> Int { high == 5 && c.value == 14 ? 1 : c.value }
    return cards.sorted { straightValue($0) > straightValue($1) }
  }

  static func combinations<T>(_ items: [T], choose k: Int) -> [[T]] {
    guard k > 0 else { return [[]] }
    guard items.count >= k else { return [] }
    if items.count == k { return [items] }
    let head = items[0]
    let tail = Array(items.dropFirst())
    return combinations(tail, choose: k - 1).map { [head] + $0 } + combinations(tail, choose: k)
  }
}
