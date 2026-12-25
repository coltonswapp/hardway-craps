//
//  UTHResultExplainer.swift
//  hardway-craps
//
//  Plain-language reasons for a settled round: who won the hand, and why each bet
//  won, lost or pushed.
//

import Foundation

struct UTHResultExplanation: Equatable {
  struct Line: Equatable {
    let bet: String
    let outcome: String
    let reason: String
  }

  let headline: String
  /// Best five cards and hand name for each side, shown as cards in the sheet.
  let playerCards: [UTHCard]
  let playerHandName: String
  let dealerCards: [UTHCard]
  let dealerHandName: String
  /// Why one hand beat the other (or tied).
  let handDetail: String
  let lines: [Line]
}

enum UTHResultExplainer {

  static func explain(_ s: UTHSettlement, player: UTHHandRank, dealer: UTHHandRank) -> UTHResultExplanation {
    UTHResultExplanation(
      headline: headline(s, player: player, dealer: dealer),
      playerCards: player.cards,
      playerHandName: player.displayName,
      dealerCards: dealer.cards,
      dealerHandName: dealer.displayName,
      handDetail: handDetail(s, player: player, dealer: dealer),
      lines: betLines(s, player: player))
  }

  // MARK: - Hand comparison

  private static func headline(_ s: UTHSettlement, player: UTHHandRank, dealer: UTHHandRank) -> String {
    switch s.result {
    case .playerWins: return "You win the hand"
    case .dealerWins: return "Dealer wins the hand"
    case .tie: return "The hand is a tie"
    case .folded: return "You folded"
    }
  }

  private static func handDetail(_ s: UTHSettlement, player: UTHHandRank, dealer: UTHHandRank) -> String {
    let comparison: String
    switch s.result {
    case .folded:
      comparison = "Folding gives up the Ante and Blind; Trips still pays on your final hand."
    case .tie:
      comparison = "Both hands use the same ranks, so it's a push. Suits never break ties."
    case .playerWins, .dealerWins:
      let winner = s.result == .playerWins ? player : dealer
      let loser = s.result == .playerWins ? dealer : player
      if winner.category != loser.category {
        comparison = "\(winner.category.displayName) ranks above \(loser.category.displayName)."
      } else {
        comparison = "Same hand type, so the higher cards decide: " + kickerReason(winner, loser)
      }
    }
    return comparison
  }

  /// Names the first rank where the two hands differ, e.g. "Ace beats King (1st kicker)".
  private static func kickerReason(_ winner: UTHHandRank, _ loser: UTHHandRank) -> String {
    let labels = tiebreakLabels(for: winner.category)
    for (index, (w, l)) in zip(winner.tiebreakers, loser.tiebreakers).enumerated() where w != l {
      let label = index < labels.count ? " (\(labels[index]))" : ""
      return "\(rankName(w)) beats \(rankName(l))\(label)."
    }
    return "the hands are equal."
  }

  private static func tiebreakLabels(for category: UTHHandCategory) -> [String] {
    switch category {
    case .pair: return ["pair", "1st kicker", "2nd kicker", "3rd kicker"]
    case .twoPair: return ["top pair", "second pair", "kicker"]
    case .threeOfAKind: return ["trips", "1st kicker", "2nd kicker"]
    case .fourOfAKind: return ["quads", "kicker"]
    case .fullHouse: return ["three of a kind", "pair"]
    case .highCard, .flush: return ["high card", "2nd card", "3rd card", "4th card", "5th card"]
    case .straight, .straightFlush, .royalFlush: return ["top card"]
    }
  }

  // MARK: - Bets

  private static func betLines(_ s: UTHSettlement, player: UTHHandRank) -> [UTHResultExplanation.Line] {
    var lines: [UTHResultExplanation.Line] = []
    let b = s.bets

    // Ante
    let anteReason: String
    switch s.result {
    case .folded: anteReason = "Lost when you folded."
    case .tie: anteReason = "Ties push every main bet."
    case .playerWins:
      anteReason = s.dealerQualified
        ? "Pays 1:1 because you won and the dealer qualified (pair or better)."
        : "Pushes because the dealer didn't qualify. The dealer needs a pair or better to open the Ante."
    case .dealerWins:
      anteReason = s.dealerQualified
        ? "Lost to the dealer's better hand."
        : "Pushes because the dealer didn't qualify, even though the dealer's hand was better."
    }
    lines.append(.init(bet: "Ante", outcome: describe(s.ante, stake: b.ante), reason: anteReason))

    // Blind
    let blindReason: String
    switch s.result {
    case .folded: blindReason = "Lost when you folded."
    case .tie: blindReason = "Ties push every main bet."
    case .dealerWins: blindReason = "The Blind loses whenever the dealer's hand is better, qualified or not."
    case .playerWins:
      if let (num, den) = UTHPayoutCalculator.blindPayout(for: player.category) {
        blindReason = "\(player.category.displayName) pays \(num):\(den) on the Blind."
      } else {
        blindReason = "The Blind only pays on a straight or better. A smaller winning hand pushes it."
      }
    }
    lines.append(.init(bet: "Blind", outcome: describe(s.blind, stake: b.blind), reason: blindReason))

    // Play
    if b.play > 0 {
      let playReason: String
      switch s.result {
      case .playerWins: playReason = "Pays 1:1 when you win, whether or not the dealer qualifies."
      case .dealerWins: playReason = "Lost to the dealer's better hand. Play is settled even if the dealer doesn't qualify."
      case .tie: playReason = "Ties push every main bet."
      case .folded: playReason = ""
      }
      lines.append(.init(bet: "Play", outcome: describe(s.play, stake: b.play), reason: playReason))
    }

    // Trips
    if b.trips > 0 {
      let tripsReason: String
      if let multiple = UTHPayoutCalculator.tripsPayout(for: player.category) {
        tripsReason = "\(player.category.displayName) pays \(multiple):1. Trips pays on your hand alone, even if you lose or fold."
      } else {
        tripsReason = "Trips needs three of a kind or better in your final hand. It ignores the dealer."
      }
      lines.append(.init(bet: "Trips", outcome: describe(s.trips, stake: b.trips), reason: tripsReason))
    }
    return lines
  }

  private static func describe(_ outcome: UTHSpotOutcome, stake: Int) -> String {
    switch outcome {
    case .win(let profit): return "Won $\(profit)"
    case .lose: return "Lost $\(stake)"
    case .push: return "Push"
    case .none: return "No bet"
    }
  }

  // MARK: - Formatting

  static func rankName(_ value: Int) -> String {
    switch value {
    case 14: return "Ace"
    case 13: return "King"
    case 12: return "Queen"
    case 11: return "Jack"
    default: return "\(value)"
    }
  }
}
