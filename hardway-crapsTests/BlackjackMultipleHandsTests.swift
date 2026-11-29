import UIKit
import XCTest
@testable import hardway_craps

final class BlackjackMultipleHandsTests: XCTestCase {
    @MainActor
    func testSingleHandDefaultAndModeSwitchRefundsRemovedSpot() throws {
        let defaults = UserDefaults.standard
        let key = BlackjackSettingsKeys.startingHandCount
        let previous = defaults.object(forKey: key)
        defer {
            if let previous { defaults.set(previous, forKey: key) }
            else { defaults.removeObject(forKey: key) }
        }
        defaults.removeObject(forKey: key)
        let controller = BlackjackGameplayViewController()
        controller.loadViewIfNeeded()
        controller.balance = 1000
        XCTAssertEqual(descendants(controller.view, of: CompactPlayerHandView.self).count, 1)
        let manager = try XCTUnwrap(Mirror(reflecting: controller).children.first { $0.label == "settingsManager" }?.value as? BlackjackSettingsManager)
        manager.setStartingHandCount(2)
        let hands = descendants(controller.view, of: CompactPlayerHandView.self)
        XCTAssertEqual(hands.count, 2)
        let second = try XCTUnwrap(hands.last).betControl
        second.setDirectBet(20)
        second.onBetPlaced?(20)
        let reservedBalance = controller.balance
        manager.setStartingHandCount(1)
        XCTAssertEqual(descendants(controller.view, of: CompactPlayerHandView.self).count, 1)
        XCTAssertEqual(controller.balance, reservedBalance + 20)
        XCTAssertEqual(BlackjackSettingsManager().currentSettings.startingHandCount, 1)
        manager.setStartingHandCount(3)
        XCTAssertEqual(BlackjackSettingsManager().currentSettings.startingHandCount, 2)
    }

    @MainActor
    func testSplitButtonVisibleAndWorksWithTwoStartingHands() async throws {
        let (controller, hands, game, _) = try await makePlayableRound(twoHands: true)
        hands[0].handView.setCardsWithoutAnimation(cards([.eight, .eight]))
        game.updatePlayerHand(at: 0) { $0.hasHit = false; $0.hasStood = false; $0.busted = false }
        game.setGamePhase(.playerTurn)
        let split = try XCTUnwrap(descendants(controller.view, of: UIControl.self).first { $0.accessibilityIdentifier == "blackjackSplit" })
        XCTAssertFalse(split.isHidden)
        XCTAssertEqual(split.alpha, 1)
        XCTAssertTrue(split.isEnabled)
        split.sendActions(for: .touchUpInside)
        XCTAssertEqual(game.playerHands.count, 3)
        XCTAssertEqual(game.playerHands.map(\.startingHandIndex), [0, 0, 1])
        XCTAssertEqual(controller.balance, 970)
    }

    @MainActor
    func testCardSizesGrowCardsAndPersist() {
        let defaults = UserDefaults.standard
        let key = BlackjackSettingsKeys.cardSize
        let previous = defaults.object(forKey: key)
        defer {
            if let previous { defaults.set(previous, forKey: key) }
            else { defaults.removeObject(forKey: key) }
        }
        let hand = CompactPlayerHandView()
        hand.frame = CGRect(x: 0, y: 0, width: 360, height: 350)
        hand.handView.setCardsWithoutAnimation(cards([.eight, .eight]))
        hand.layoutIfNeeded()
        hand.handView.layoutIfNeeded()
        let smallHeight = hand.handView.cardContainer.bounds.height
        hand.setDisplaySizeMultiplier(CGFloat(BlackjackCardSize.large.multiplier))
        hand.layoutIfNeeded()
        hand.handView.layoutIfNeeded()
        XCTAssertGreaterThan(hand.handView.cardContainer.bounds.height, smallHeight)
        let manager = BlackjackSettingsManager()
        var settings = manager.currentSettings
        settings.cardSize = .large
        manager.updateSettings(settings)
        XCTAssertEqual(BlackjackSettingsManager().currentSettings.cardSize, .large)
    }

    private func cards(_ ranks: [PlayingCardView.Rank]) -> [BlackjackHandView.Card] {
        ranks.map { BlackjackHandView.Card(rank: $0, suit: .spades) }
    }

    func testStartingHandsAreIndependentAndNotSplits() {
        let game = BlackjackGameStateManager()
        game.beginRound(bets: [10, 20, 30])
        XCTAssertTrue(game.hasMultipleHands)
        XCTAssertFalse(game.isSplit)
        XCTAssertEqual(game.playerHands.map(\.bet), [10, 20, 30])
        XCTAssertEqual(game.playerHands.map(\.startingHandIndex), [0, 1, 2])
        XCTAssertEqual(Set(game.playerHands.map(\.id)).count, 3)
    }

    func testMiddleGroupSplitsPreserveIdentityOrderAndIndependentLimits() {
        let game = BlackjackGameStateManager()
        game.beginRound(bets: [10, 20, 30])
        let originalIDs = game.playerHands.map(\.id)
        for _ in 0..<3 { XCTAssertNotNil(game.appendSplitHand(fromHandIndex: 1, bet: 20)) }
        XCTAssertNil(game.appendSplitHand(fromHandIndex: 1, bet: 20))
        XCTAssertEqual(game.playerHands.map(\.startingHandIndex), [0, 1, 1, 1, 1, 2])
        XCTAssertEqual(game.playerHands[1].id, originalIDs[1])
        XCTAssertEqual(game.playerHands.last?.id, originalIDs[2])
        XCTAssertTrue(game.playerHands[1].isFromSplit)
        XCTAssertFalse(game.playerHands[0].isFromSplit)
        XCTAssertTrue(game.canAddSplitHand(at: 0))
        XCTAssertTrue(game.canAddSplitHand(at: 5))
    }

    func testProgressionSkipsCompletedStartingHands() {
        let game = BlackjackGameStateManager()
        game.beginRound(bets: [10, 20, 30])
        game.updatePlayerHand(at: 0) { $0.hasStood = true }
        game.updatePlayerHand(at: 1) { $0.busted = true }
        XCTAssertEqual(game.nextIncompleteHandIndex(after: 0), 2)
        game.updatePlayerHand(at: 2) { $0.hasStood = true }
        XCTAssertNil(game.nextIncompleteHandIndex(after: 0))
        XCTAssertTrue(game.areAllSplitHandsDone())
    }

    func testThreeStartingGroupsCanEachReachFourHands() {
        let game = BlackjackGameStateManager()
        game.beginRound(bets: [10, 20, 30])
        for group in 0..<3 {
            let source = game.playerHands.firstIndex { $0.startingHandIndex == group }!
            for _ in 0..<3 { XCTAssertNotNil(game.appendSplitHand(fromHandIndex: source, bet: (group + 1) * 10)) }
            XCTAssertFalse(game.canAddSplitHand(at: source))
        }
        XCTAssertEqual(game.playerHands.count, 12)
        XCTAssertEqual(Set(game.playerHands.map(\.id)).count, 12)
        XCTAssertEqual(game.playerHands.map(\.startingHandIndex), [0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2])
    }

    func testNewRoundClearsPriorActionsAndInsurance() {
        let game = BlackjackGameStateManager()
        game.beginRound(bets: [10, 20])
        game.setActiveHandIndex(1)
        game.setPlayerDoubled(cardIndex: 2)
        game.setPlayerStood()
        game.setInsuranceChecked()
        let priorIDs = Set(game.playerHands.map(\.id))
        game.beginRound(bets: [30, 40, 50])
        XCTAssertEqual(game.activeHandIndex, 0)
        XCTAssertFalse(game.hasInsuranceBeenChecked)
        XCTAssertTrue(game.playerHands.allSatisfy { !$0.isComplete && !$0.hasDoubled && !$0.isFromSplit })
        XCTAssertTrue(priorIDs.isDisjoint(with: Set(game.playerHands.map(\.id))))
    }

    func testRightSpotCanPlayAloneAndKeepItsIdentityWhenSplit() {
        let game = BlackjackGameStateManager()
        game.beginRound(bets: [20], startingSpotIndices: [1])
        XCTAssertEqual(game.playerHands.count, 1)
        XCTAssertEqual(game.playerHands[0].startingHandIndex, 1)
        XCTAssertEqual(game.playerHands[0].bet, 20)
        XCTAssertNotNil(game.appendSplitHand(fromHandIndex: 0, bet: 20))
        XCTAssertEqual(game.playerHands.map(\.startingHandIndex), [1, 1])
        game.beginRound(bets: [10, 20], startingSpotIndices: [0, 1])
        XCTAssertEqual(game.playerHands.map(\.startingHandIndex), [0, 1])
        game.beginRound(bets: [10], startingSpotIndices: [0])
        XCTAssertEqual(game.playerHands.map(\.startingHandIndex), [0])
    }

    func testRebetPreservesAnUnfundedSpot() {
        let bets = BlackjackBetManager(rebetEnabled: true)
        bets.snapshotStartingBets([0, 20])
        XCTAssertEqual(bets.rebetPlan(currentBets: [0, 0], balance: 20), [0, 20])
        XCTAssertNil(bets.rebetPlan(currentBets: [0, 0], balance: 19))
    }

    @MainActor
    func testTwoMainWagersRefundSideBetsAndRestoreSingleHandControls() throws {
        let defaults = UserDefaults.standard
        let priorCount = defaults.object(forKey: BlackjackSettingsKeys.startingHandCount)
        defaults.set(2, forKey: BlackjackSettingsKeys.startingHandCount)
        let prior = defaults.object(forKey: BlackjackSettingsKeys.selectedSideBets)
        defaults.set(["Royal Match"], forKey: BlackjackSettingsKeys.selectedSideBets)
        defer {
            if let priorCount = priorCount { defaults.set(priorCount, forKey: BlackjackSettingsKeys.startingHandCount) }
            else { defaults.removeObject(forKey: BlackjackSettingsKeys.startingHandCount) }
            if let prior = prior { defaults.set(prior, forKey: BlackjackSettingsKeys.selectedSideBets) }
            else { defaults.removeObject(forKey: BlackjackSettingsKeys.selectedSideBets) }
        }
        let controller = BlackjackGameplayViewController()
        controller.loadViewIfNeeded()
        controller.balance = 1000
        func descendants<T: UIView>(_ root: UIView, of type: T.Type) -> [T] {
            ((root as? T).map { [$0] } ?? [])
                + root.subviews.flatMap { descendants($0, of: type) }
        }
        let hands = descendants(controller.view, of: CompactPlayerHandView.self)
        XCTAssertEqual(hands.count, 2)
        let left = try XCTUnwrap(hands.first).betControl
        let right = try XCTUnwrap(hands.last).betControl
        left.setDirectBet(10)
        left.onBetPlaced?(10)
        let side = try XCTUnwrap(descendants(controller.view, of: BonusBetControl.self).first)
        let sideContainer = try XCTUnwrap(side.superview)
        side.setDirectBet(5)
        side.onBetPlaced?(5)
        XCTAssertEqual(controller.balance, 985)
        right.setDirectBet(20)
        right.onBetPlaced?(20)
        XCTAssertEqual(side.betAmount, 0)
        XCTAssertEqual(controller.balance, 970)
        XCTAssertTrue(sideContainer.isHidden)
        right.setDirectBet(0)
        right.onBetRemoved?(20)
        XCTAssertEqual(controller.balance, 990)
        XCTAssertFalse(sideContainer.isHidden)
        XCTAssertEqual(side.betAmount, 0)
        XCTAssertTrue(side.superview === sideContainer)
    }

    func testNaturalAndSplitTwentyOneHaveDifferentPayouts() {
        let game = BlackjackGameStateManager()
        let natural = cards([.ace, .king])
        let dealer = cards([.ten, .nine])
        XCTAssertEqual(game.evaluate(playerCards: natural, dealerCards: dealer, isFromSplit: false).credit(for: 20), 50)
        XCTAssertEqual(game.evaluate(playerCards: natural, dealerCards: dealer, isFromSplit: true).credit(for: 20), 40)
        let dealerNatural = cards([.ace, .queen])
        XCTAssertTrue(game.evaluate(playerCards: natural, dealerCards: dealerNatural, isFromSplit: false).isPush)
        XCTAssertEqual(game.evaluate(playerCards: natural, dealerCards: dealerNatural, isFromSplit: true).credit(for: 20), 0)
    }

    func testMixedHandCreditsAndBustAgainstDealerBust() {
        let game = BlackjackGameStateManager()
        let dealer = cards([.ten, .eight])
        let win = game.evaluate(playerCards: cards([.ten, .nine]), dealerCards: dealer, isFromSplit: false)
        let push = game.evaluate(playerCards: dealer, dealerCards: dealer, isFromSplit: false)
        let loss = game.evaluate(playerCards: cards([.ten, .seven]), dealerCards: dealer, isFromSplit: false)
        XCTAssertEqual(win.credit(for: 10) + push.credit(for: 20) + loss.credit(for: 30), 40)
        let bust = cards([.ten, .eight, .king])
        XCTAssertEqual(game.evaluate(playerCards: bust, dealerCards: bust, isFromSplit: false).credit(for: 40), 0)
    }

    func testRebetUsesStartingStakesAndRequiresEntireBankroll() {
        let bets = BlackjackBetManager(rebetEnabled: true)
        bets.snapshotStartingBets([10, 20, 30])
        XCTAssertEqual(bets.rebetPlan(currentBets: [0, 0, 0], balance: 60), [10, 20, 30])
        XCTAssertNil(bets.rebetPlan(currentBets: [0, 0, 0], balance: 59))
        XCTAssertEqual(bets.rebetPlan(currentBets: [0, 20, 0], balance: 40), [10, 20, 30])
        bets.setRebetEnabled(false)
        XCTAssertNil(bets.rebetPlan(currentBets: [0, 0, 0], balance: 500))
    }
    func testRetainedWinningStakeCreditsOnlyProfit() {
        let game = BlackjackGameStateManager()
        let dealer = cards([.ten, .eight])
        let win = game.evaluate(playerCards: cards([.ten, .king]), dealerCards: dealer, isFromSplit: false)
        XCTAssertEqual(win.credit(for: 10, retainingStake: true), 10)
        let blackjack = game.evaluate(playerCards: cards([.ace, .king]), dealerCards: dealer, isFromSplit: false)
        XCTAssertEqual(blackjack.credit(for: 20, retainingStake: true), 30)
        let push = game.evaluate(playerCards: dealer, dealerCards: dealer, isFromSplit: false)
        XCTAssertEqual(push.credit(for: 20, retainingStake: true), 0)
    }

    func testRebetNeverReplacesAnExistingChipOrReaddsAClearedSpot() {
        let bets = BlackjackBetManager(rebetEnabled: true)
        bets.snapshotStartingBets([10, 20])
        XCTAssertEqual(bets.rebetPlan(currentBets: [40, 0], balance: 20), [40, 20])
        XCTAssertEqual(bets.rebetPlan(currentBets: [40, 0], balance: 0, excludedSpots: [1]), [40, 0])
        XCTAssertEqual(bets.rebetPlan(currentBets: [0, 0], balance: 0, excludedSpots: [0, 1]), [0, 0])
    }

    @MainActor
    private func descendants<T: UIView>(_ root: UIView, of type: T.Type) -> [T] {
        ((root as? T).map { [$0] } ?? []) + root.subviews.flatMap { descendants($0, of: type) }
    }

    @MainActor
    private func makePlayableRound(twoHands: Bool) async throws -> (BlackjackGameplayViewController, [CompactPlayerHandView], BlackjackGameStateManager, DealerHandView) {
        let defaults = UserDefaults.standard
        let fixture: [String: Any] = [BlackjackSettingsKeys.startingHandCount: 2,
                                      BlackjackSettingsKeys.fixedHandType: FixedHandType.aceUp.rawValue,
                                      BlackjackSettingsKeys.rebetEnabled: false,
                                      BlackjackSettingsKeys.selectedSideBets: [String]()]
        let previous = fixture.keys.map { ($0, defaults.object(forKey: $0)) }
        defer {
            for (key, value) in previous {
                if let value = value { defaults.set(value, forKey: key) }
                else { defaults.removeObject(forKey: key) }
            }
        }
        for (key, value) in fixture { defaults.set(value, forKey: key) }
        let controller = BlackjackGameplayViewController()
        controller.loadViewIfNeeded()
        controller.balance = 1000
        let hands = descendants(controller.view, of: CompactPlayerHandView.self)
        XCTAssertEqual(hands.count, 2)
        for hand in twoHands ? hands : Array(hands.prefix(1)) {
            hand.betControl.setDirectBet(10)
            hand.betControl.onBetPlaced?(10)
        }
        let storage = try XCTUnwrap(Mirror(reflecting: controller).children.first { $0.label == "gameStateManager" }?.value)
        let manager = try XCTUnwrap((storage as? BlackjackGameStateManager) ?? (Mirror(reflecting: storage).children.first?.value as? BlackjackGameStateManager))
        let deal = try XCTUnwrap(descendants(controller.view, of: UIControl.self).first { $0.accessibilityIdentifier == "blackjackDeal" })
        deal.sendActions(for: .touchUpInside)
        let playable = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in manager.gamePhase == .playerTurn }, object: nil)
        await fulfillment(of: [playable], timeout: 8)
        manager.setInsuranceChecked()
        manager.updateActiveHand { $0.hasStood = false }
        let dealer = try XCTUnwrap(descendants(controller.view, of: DealerHandView.self).first)
        dealer.setCardsWithoutAnimation(cards([.ten, .eight]))
        return (controller, hands, manager, dealer)
    }

    @MainActor
    func testWinKeepsChipThroughNextRoundAndRemovalReturnsItOnlyOnce() async throws {
        let (controller, hands, manager, _) = try await makePlayableRound(twoHands: false)
        let hand = try XCTUnwrap(hands.first)
        hand.setCardsWithoutAnimation(cards([.ten, .king]))
        let stand = try XCTUnwrap(descendants(controller.view, of: UIControl.self).first { $0.accessibilityIdentifier == "blackjackStand" })
        stand.sendActions(for: .touchUpInside)
        let over = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in manager.gamePhase == .gameOver }, object: nil)
        await fulfillment(of: [over], timeout: 6)
        XCTAssertEqual(hand.betControl.betAmount, 10)
        XCTAssertEqual(controller.balance, 1000, "Only the $10 profit is credited; the stake remains reserved")
        let next = try XCTUnwrap(descendants(controller.view, of: UIControl.self).first { $0.accessibilityIdentifier == "blackjackNewRound" })
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in next.isEnabled }, object: nil)
        await fulfillment(of: [settled], timeout: 6)
        next.sendActions(for: .touchUpInside)
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in manager.gamePhase == .readyToDeal }, object: nil)
        await fulfillment(of: [ready], timeout: 4)
        XCTAssertEqual(hand.betControl.betAmount, 10)
        XCTAssertEqual(controller.balance, 1000)
        hand.betControl.setDirectBet(0)
        hand.betControl.onBetRemoved?(10)
        XCTAssertEqual(controller.balance, 1010)
    }

    @MainActor
    func testBustClearsFirstHandBeforeSecondHandPlays() async throws {
        let (controller, hands, manager, _) = try await makePlayableRound(twoHands: true)
        let first = hands[0]
        first.setCardsWithoutAnimation(cards([.king, .queen, .five]))
        hands[1].setCardsWithoutAnimation(cards([.eight, .eight]))
        manager.updatePlayerHand(at: 1) { $0.hasStood = false; $0.busted = false }
        first.onTap?()
        let advanced = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in manager.activeHandIndex == 1 && first.currentCards.isEmpty }, object: nil)
        await fulfillment(of: [advanced], timeout: 5)
        XCTAssertTrue(manager.playerHands[0].busted)
        XCTAssertEqual(manager.playerHands[0].completedCards?.count, 4)
        XCTAssertEqual(manager.gamePhase, .playerTurn)
        XCTAssertEqual(hands[1].currentCards.count, 2)
        XCTAssertEqual(controller.balance, 980)
    }

}
