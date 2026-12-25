//
//  UTHGameplayMetrics.swift
//  hardway-craps
//
//  Persisted per-session statistics for Ultimate Texas Hold'em.
//

import Foundation

/// One settled hand, kept for the session's hand history.
struct UTHHandRecord: Codable, Equatable {
  enum Result: String, Codable {
    case win, loss, push, fold
  }

  var result: Result
  var playerHand: String
  var dealerHand: String
  /// Cards in short notation ("As", "10h"); parse with `UTHCard(_:)`.
  var playerCards: [String]
  var dealerCards: [String]
  var board: [String]
  var raiseMultiple: Int?
  var dealerQualified: Bool
  var ante: Int
  var trips: Int
  var play: Int
  /// Total wagered on the hand, including any Play raise.
  var wagered: Int
  /// Profit or loss for the hand.
  var net: Int
  var date: Date

  init(
    settlement: UTHSettlement, raiseMultiple: Int?, player: UTHHandRank, dealer: UTHHandRank,
    playerCards: [UTHCard], dealerCards: [UTHCard], board: [UTHCard], date: Date = Date()
  ) {
    switch settlement.result {
    case .playerWins: result = .win
    case .dealerWins: result = .loss
    case .tie: result = .push
    case .folded: result = .fold
    }
    playerHand = player.displayName
    dealerHand = dealer.displayName
    self.playerCards = playerCards.map(\.description)
    self.dealerCards = dealerCards.map(\.description)
    self.board = board.map(\.description)
    self.raiseMultiple = raiseMultiple
    dealerQualified = settlement.dealerQualified
    ante = settlement.bets.ante
    trips = settlement.bets.trips
    play = settlement.bets.play
    wagered = settlement.bets.total
    net = settlement.net
    self.date = date
  }
}

struct UTHGameplayMetrics: Codable, Equatable {
  // Outcomes
  var wins: Int = 0
  var losses: Int = 0
  var pushes: Int = 0
  var folds: Int = 0
  var dealerNonQualifying: Int = 0

  // Decisions
  var raises4x: Int = 0
  var raises3x: Int = 0
  var raises2x: Int = 0
  var raises1x: Int = 0

  // Money
  var totalAnteAmount: Int = 0
  var totalBlindAmount: Int = 0
  var totalPlayAmount: Int = 0
  var totalTripsAmount: Int = 0
  var tripsWinnings: Int = 0
  var blindBonusHits: Int = 0
  var biggestWin: Int = 0
  var largestBetAmount: Int = 0
  var largestBetPercent: Double = 0

  var betsAfterLossCount: Int = 0
  var lastBalanceBeforeHand: Int = 0
  var atmVisitsCount: Int = 0
  var totalATMAmount: Int = 0

  /// Every settled hand this session, oldest first.
  var handHistory: [UTHHandRecord] = []

  var totalHandsPlayed: Int { wins + losses + pushes + folds }

  var totalBetAmount: Int {
    totalAnteAmount + totalBlindAmount + totalPlayAmount + totalTripsAmount
  }

  init() {}

  // Tolerant decoding so new fields can be added without breaking saved sessions.
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    func int(_ key: CodingKeys) throws -> Int { try c.decodeIfPresent(Int.self, forKey: key) ?? 0 }
    wins = try int(.wins)
    losses = try int(.losses)
    pushes = try int(.pushes)
    folds = try int(.folds)
    dealerNonQualifying = try int(.dealerNonQualifying)
    raises4x = try int(.raises4x)
    raises3x = try int(.raises3x)
    raises2x = try int(.raises2x)
    raises1x = try int(.raises1x)
    totalAnteAmount = try int(.totalAnteAmount)
    totalBlindAmount = try int(.totalBlindAmount)
    totalPlayAmount = try int(.totalPlayAmount)
    totalTripsAmount = try int(.totalTripsAmount)
    tripsWinnings = try int(.tripsWinnings)
    blindBonusHits = try int(.blindBonusHits)
    biggestWin = try int(.biggestWin)
    largestBetAmount = try int(.largestBetAmount)
    largestBetPercent = try c.decodeIfPresent(Double.self, forKey: .largestBetPercent) ?? 0
    betsAfterLossCount = try int(.betsAfterLossCount)
    lastBalanceBeforeHand = try int(.lastBalanceBeforeHand)
    atmVisitsCount = try int(.atmVisitsCount)
    totalATMAmount = try int(.totalATMAmount)
    handHistory = try c.decodeIfPresent([UTHHandRecord].self, forKey: .handHistory) ?? []
  }

  /// Records a settled round.
  mutating func record(_ settlement: UTHSettlement, raiseMultiple: Int?) {
    let bets = settlement.bets
    totalAnteAmount += bets.ante
    totalBlindAmount += bets.blind
    totalPlayAmount += bets.play
    totalTripsAmount += bets.trips

    switch raiseMultiple {
    case 4: raises4x += 1
    case 3: raises3x += 1
    case 2: raises2x += 1
    case 1: raises1x += 1
    default: break
    }

    switch settlement.result {
    case .playerWins: wins += 1
    case .dealerWins: losses += 1
    case .tie: pushes += 1
    case .folded: folds += 1
    }
    if !settlement.dealerQualified && settlement.result != .folded {
      dealerNonQualifying += 1
    }
    if case .win(let profit) = settlement.trips { tripsWinnings += profit }
    if case .win = settlement.blind { blindBonusHits += 1 }
    biggestWin = max(biggestWin, settlement.net)
  }
}
