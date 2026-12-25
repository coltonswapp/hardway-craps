//
//  UTHGameState.swift
//  hardway-craps
//
//  Phase machine and card state for one Ultimate Texas Hold'em round.
//

import Foundation

enum UTHPhase: Equatable {
  /// Placing Ante (mirrored to Blind) and Trips.
  case betting
  /// Hole cards dealt; player may check or raise 3x/4x.
  case preflop
  /// Flop dealt; player may check or raise 2x.
  case flop
  /// Turn and river dealt; player must bet 1x or fold.
  case river
  /// Round resolved.
  case settled
}

enum UTHDecision: Equatable {
  case check
  case raise(multiple: Int)
  case fold
}

enum UTHGameStateError: Error, Equatable {
  case invalidPhase
  case invalidDecision
  case noAnte
}

struct UTHGameState {
  private(set) var phase: UTHPhase = .betting
  private(set) var bets = UTHBets(ante: 0, trips: 0, play: 0)
  private(set) var folded = false

  private(set) var playerCards: [UTHCard] = []
  private(set) var dealerCards: [UTHCard] = []
  private(set) var board: [UTHCard] = []
  private(set) var settlement: UTHSettlement?
  private(set) var playerHand: UTHHandRank?
  private(set) var dealerHand: UTHHandRank?

  private var deck: UTHDeck

  init(deck: UTHDeck = UTHDeck()) {
    self.deck = deck
  }

  /// Multiples the player may raise by in the current phase.
  var allowedRaiseMultiples: [Int] {
    switch phase {
    case .preflop: return [3, 4]
    case .flop: return [2]
    case .river: return [1]
    case .betting, .settled: return []
    }
  }

  /// Whether the player may check (preflop and flop) or must choose bet-or-fold (river).
  var canCheck: Bool { phase == .preflop || phase == .flop }
  var canFold: Bool { phase == .river }

  // MARK: - Round flow

  /// Starts a round: locks bets and deals two cards each to player and dealer.
  mutating func deal(ante: Int, trips: Int, deck newDeck: UTHDeck? = nil) throws {
    guard phase == .betting else { throw UTHGameStateError.invalidPhase }
    guard ante > 0 else { throw UTHGameStateError.noAnte }
    if let newDeck { deck = newDeck }
    bets = UTHBets(ante: ante, trips: max(0, trips), play: 0)
    // Deal alternately like a real table: player, dealer, player, dealer.
    for _ in 0..<2 {
      playerCards.append(deck.draw())
      dealerCards.append(deck.draw())
    }
    phase = .preflop
  }

  /// Applies a decision. Returns the board cards revealed as a result (possibly empty).
  @discardableResult
  mutating func apply(_ decision: UTHDecision) throws -> [UTHCard] {
    switch (phase, decision) {
    case (.preflop, .check):
      phase = .flop
      return dealBoard(upTo: 3)

    case (.flop, .check):
      phase = .river
      return dealBoard(upTo: 5)

    case (.river, .fold):
      folded = true
      resolve()
      return []

    case (.preflop, .raise(let m)), (.flop, .raise(let m)), (.river, .raise(let m)):
      guard allowedRaiseMultiples.contains(m) else { throw UTHGameStateError.invalidDecision }
      bets.play = bets.ante * m
      let revealed = dealBoard(upTo: 5)
      resolve()
      return revealed

    case (.betting, _), (.settled, _):
      throw UTHGameStateError.invalidPhase

    default:
      throw UTHGameStateError.invalidDecision
    }
  }

  /// Clears cards and bets for the next round. A fresh deck is used each round.
  mutating func reset(deck newDeck: UTHDeck = UTHDeck()) {
    self = UTHGameState(deck: newDeck)
  }

  // MARK: - Private

  private mutating func dealBoard(upTo count: Int) -> [UTHCard] {
    var revealed: [UTHCard] = []
    while board.count < count {
      let card = deck.draw()
      board.append(card)
      revealed.append(card)
    }
    return revealed
  }

  private mutating func resolve() {
    // Fold at the river still needs the full board for Trips.
    _ = dealBoard(upTo: 5)
    let player = UTHHandEvaluator.bestHand(from: playerCards + board)
    let dealer = UTHHandEvaluator.bestHand(from: dealerCards + board)
    playerHand = player
    dealerHand = dealer
    settlement = UTHPayoutCalculator.settle(bets: bets, folded: folded, player: player, dealer: dealer)
    phase = .settled
  }
}
