//
//  UTHSessionManager.swift
//  hardway-craps
//

import Foundation

protocol UTHSessionManagerDelegate: BaseSessionManagerDelegate {
  func handCountDidChange(count: Int)
}

final class UTHSessionManager: BaseSessionManager {

  weak var delegate: UTHSessionManagerDelegate?

  private(set) var handCount: Int = 0
  private(set) var uthMetrics: UTHGameplayMetrics

  // MARK: - Initialization

  override init(startingBalance: Int = 200, resumingSession: GameSession? = nil) {
    if let resuming = resumingSession {
      handCount = resuming.handCount ?? 0
      uthMetrics = resuming.uthMetrics ?? UTHGameplayMetrics()
      uthMetrics.lastBalanceBeforeHand = resuming.endingBalance
    } else {
      uthMetrics = UTHGameplayMetrics()
      uthMetrics.lastBalanceBeforeHand = startingBalance
    }
    super.init(startingBalance: startingBalance, resumingSession: resumingSession)
  }

  // MARK: - BaseSessionManager Overrides

  override var eventCount: Int { handCount }
  override var hasGameplay: Bool { handCount > 0 || uthMetrics.totalBetAmount > 0 }

  override func buildGameSession(
    id: String, startTime: Date, duration: TimeInterval, endingBalance: Int
  ) -> GameSession {
    GameSession(
      id: id,
      date: startTime,
      duration: duration,
      startingBalance: startingBalance,
      endingBalance: endingBalance,
      rollCount: nil,
      gameplayMetrics: nil,
      sevensRolled: nil,
      pointsHit: nil,
      balanceHistory: balanceHistory,
      betSizeHistory: betSizeHistory,
      atmVisitIndices: atmVisitIndices,
      handCount: handCount,
      blackjackMetrics: nil,
      gameType: .ultimateTexasHoldem,
      baccaratMetrics: nil,
      crapsDiceOutcomeHistogram: nil,
      uthMetrics: uthMetrics
    )
  }

  override func resetGameSpecificState() {
    handCount = 0
    uthMetrics = UTHGameplayMetrics()
  }

  override func onSessionStarted() {
    handCount = 0
    uthMetrics = UTHGameplayMetrics()
    uthMetrics.lastBalanceBeforeHand = startingBalance
  }

  override func balanceDidChange(from oldBalance: Int, to newBalance: Int) {
    delegate?.balanceDidChange(from: oldBalance, to: newBalance)
  }

  override func notifySessionSaved(_ session: GameSession) {
    delegate?.sessionWasSaved(session: session)
  }

  override func notifySessionStarted(id: String) {
    delegate?.sessionDidStart(id: id)
  }

  // MARK: - UTH-Specific

  /// Call when a round is dealt, with the balance after the opening wagers were taken.
  func trackRoundStart(openingWager: Int, balanceAfterWager: Int) {
    if balanceAfterWager + openingWager < uthMetrics.lastBalanceBeforeHand {
      uthMetrics.betsAfterLossCount += 1
    }
    uthMetrics.lastBalanceBeforeHand = balanceAfterWager + openingWager
  }

  /// Records a settled round. `totalWagered` includes any Play raise.
  func recordRound(
    _ settlement: UTHSettlement, raiseMultiple: Int?, balanceBeforeRound: Int, hand: UTHHandRecord? = nil
  ) {
    uthMetrics.record(settlement, raiseMultiple: raiseMultiple)
    if let hand { uthMetrics.handHistory.append(hand) }
    let wagered = settlement.bets.total
    if wagered > uthMetrics.largestBetAmount {
      uthMetrics.largestBetAmount = wagered
      uthMetrics.largestBetPercent = Double(wagered) / Double(max(balanceBeforeRound, 1))
    }
    pendingBetSizeSnapshot = wagered
    handCount += 1
    delegate?.handCountDidChange(count: handCount)
  }

  override func trackATMVisit(amount: Int) {
    uthMetrics.atmVisitsCount += 1
    uthMetrics.totalATMAmount += amount
    super.trackATMVisit(amount: amount)
  }
}
