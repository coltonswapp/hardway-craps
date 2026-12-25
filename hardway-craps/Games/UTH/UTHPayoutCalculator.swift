//
//  UTHPayoutCalculator.swift
//  hardway-craps
//
//  Settles Ante, Blind, Play and Trips for one round.
//

import Foundation

enum UTHSpotOutcome: Equatable {
  case win(profit: Int)
  case lose
  case push
  /// No money on the spot.
  case none

  /// Net change for this spot relative to the stake (profit, -stake, or 0).
  func net(stake: Int) -> Int {
    switch self {
    case .win(let profit): return profit
    case .lose: return -stake
    case .push, .none: return 0
    }
  }

  /// Total chips returned to the player (stake + profit for a win, stake for a push).
  func returned(stake: Int) -> Int {
    switch self {
    case .win(let profit): return stake + profit
    case .push: return stake
    case .lose, .none: return 0
    }
  }
}

enum UTHRoundResult: Equatable {
  case playerWins
  case dealerWins
  case tie
  case folded
}

struct UTHBets: Equatable {
  var ante: Int
  var trips: Int
  var play: Int
  /// Blind always equals Ante.
  var blind: Int { ante }
  var total: Int { ante + blind + trips + play }
}

struct UTHSettlement: Equatable {
  let bets: UTHBets
  let result: UTHRoundResult
  let dealerQualified: Bool
  let ante: UTHSpotOutcome
  let blind: UTHSpotOutcome
  let play: UTHSpotOutcome
  let trips: UTHSpotOutcome

  /// Net win or loss for the round across all spots.
  var net: Int {
    ante.net(stake: bets.ante) + blind.net(stake: bets.blind)
      + play.net(stake: bets.play) + trips.net(stake: bets.trips)
  }

  /// Total chips returned to the player at settlement.
  var totalReturned: Int {
    ante.returned(stake: bets.ante) + blind.returned(stake: bets.blind)
      + play.returned(stake: bets.play) + trips.returned(stake: bets.trips)
  }
}

enum UTHPayoutCalculator {

  /// Blind pays (numerator, denominator) on a winning hand. Hands below a straight push.
  static func blindPayout(for category: UTHHandCategory) -> (Int, Int)? {
    switch category {
    case .royalFlush: return (500, 1)
    case .straightFlush: return (50, 1)
    case .fourOfAKind: return (10, 1)
    case .fullHouse: return (3, 1)
    case .flush: return (3, 2)
    case .straight: return (1, 1)
    default: return nil
    }
  }

  /// Trips pays on the player's final hand, win or lose (or fold).
  static func tripsPayout(for category: UTHHandCategory) -> Int? {
    switch category {
    case .royalFlush: return 50
    case .straightFlush: return 40
    case .fourOfAKind: return 30
    case .fullHouse: return 8
    case .flush: return 7
    case .straight: return 4
    case .threeOfAKind: return 3
    default: return nil
    }
  }

  /// Settles a round. Fractional payouts (Blind flush at 3:2) round down to whole chips.
  static func settle(
    bets: UTHBets,
    folded: Bool,
    player: UTHHandRank,
    dealer: UTHHandRank
  ) -> UTHSettlement {
    let trips: UTHSpotOutcome
    if bets.trips > 0 {
      if let multiple = tripsPayout(for: player.category) {
        trips = .win(profit: bets.trips * multiple)
      } else {
        trips = .lose
      }
    } else {
      trips = .none
    }

    let qualified = dealer.qualifiesForDealer

    if folded {
      return UTHSettlement(
        bets: bets, result: .folded, dealerQualified: qualified,
        ante: bets.ante > 0 ? .lose : .none,
        blind: bets.blind > 0 ? .lose : .none,
        play: .none,
        trips: trips)
    }

    let playOutcome: (UTHSpotOutcome) -> UTHSpotOutcome = { bets.play > 0 ? $0 : .none }

    if player > dealer {
      let blind: UTHSpotOutcome
      if let (num, den) = blindPayout(for: player.category) {
        blind = .win(profit: bets.blind * num / den)
      } else {
        blind = .push
      }
      return UTHSettlement(
        bets: bets, result: .playerWins, dealerQualified: qualified,
        ante: qualified ? .win(profit: bets.ante) : .push,
        blind: blind,
        play: playOutcome(.win(profit: bets.play)),
        trips: trips)
    }

    if dealer > player {
      return UTHSettlement(
        bets: bets, result: .dealerWins, dealerQualified: qualified,
        ante: qualified ? .lose : .push,
        blind: .lose,
        play: playOutcome(.lose),
        trips: trips)
    }

    return UTHSettlement(
      bets: bets, result: .tie, dealerQualified: qualified,
      ante: .push, blind: .push, play: playOutcome(.push), trips: trips)
  }
}
