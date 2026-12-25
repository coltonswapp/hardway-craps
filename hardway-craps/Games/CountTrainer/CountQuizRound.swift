//
//  CountQuizRound.swift
//  hardway-craps
//
//  Simulates one blackjack round (two basic-strategy bots and a dealer) as a script of
//  events. The Count Quiz screen plays the script back with animations and counts the
//  cards as they turn face up.
//

import Foundation

enum CountQuizTarget: Equatable {
  case dealer
  case player(seat: Int, hand: Int)
}

enum CountCheckpointKind: Equatable {
  /// Every player has two cards and the dealer shows one (hole card not counted).
  case afterInitialDeal
  /// The dealer has flipped the hole card and finished drawing.
  case endOfRound
}

enum CountHandOutcome: Equatable {
  case blackjack
  case win
  case lose
  case push
  case bust
}

enum CountQuizEvent: Equatable {
  /// A card leaves the shoe. Face-down cards (the hole card) are not counted yet.
  case deal(CountCard, to: CountQuizTarget, faceUp: Bool)
  /// A bot's decision, shown on the table before its card is dealt.
  case action(BlackjackAction, seat: Int, hand: Int)
  /// The hand splits: its second card becomes a new hand at `hand + 1`.
  case split(seat: Int, hand: Int)
  /// The dealer flips the hole card; it is counted now.
  case revealHole(CountCard)
  /// A point where the player may be quizzed. `cardsRemaining` is the shoe size at that moment.
  case checkpoint(CountCheckpointKind, cardsRemaining: Int)
  case outcomes([[CountHandOutcome]])
}

struct CountQuizRound {
  static let maxHandsPerSeat = 4

  let events: [CountQuizEvent]

  /// Every card dealt this round, hole card included.
  var cards: [CountCard] {
    events.compactMap {
      if case .deal(let card, _, _) = $0 { return card }
      return nil
    }
  }

  /// Plays a full round from `shoe`.
  static func play(seats: Int = 2, shoe: inout CountShoe) -> CountQuizRound {
    var events: [CountQuizEvent] = []
    var hands: [[[CountCard]]] = Array(repeating: [[]], count: seats)
    var splitAces: [[Bool]] = Array(repeating: [false], count: seats)
    var dealer: [CountCard] = []

    func deal(to target: CountQuizTarget, faceUp: Bool = true) -> CountCard {
      let card = shoe.draw()
      events.append(.deal(card, to: target, faceUp: faceUp))
      return card
    }

    // Initial deal: one card to each seat and the dealer's hole card (face down), then a
    // second card to each seat and the dealer's upcard. The hole card comes first to match
    // DealerHandView, which keeps the dealer's first card face down.
    for pass in 0..<2 {
      for seat in 0..<seats {
        hands[seat][0].append(deal(to: .player(seat: seat, hand: 0)))
      }
      dealer.append(deal(to: .dealer, faceUp: pass == 1))
    }
    events.append(.checkpoint(.afterInitialDeal, cardsRemaining: shoe.cardsRemaining))

    let hole = dealer[0]
    let upcard = dealer[1]
    let dealerHasBlackjack = BlackjackTotal(cards: dealer).value == 21

    if dealerHasBlackjack && (upcard.rank == .ace || upcard.isTenValue) {
      // Dealer peeks and turns over a blackjack: the round ends before anyone acts.
      events.append(.revealHole(hole))
    } else {
      for seat in 0..<seats {
        var h = 0
        while h < hands[seat].count {
          // A split hand starts with one card; give it its second card first.
          if hands[seat][h].count == 1 {
            hands[seat][h].append(deal(to: .player(seat: seat, hand: h)))
          }
          let isNatural = hands[seat].count == 1 && hands[seat][h].count == 2
            && BlackjackTotal(cards: hands[seat][h]).value == 21
          if isNatural || splitAces[seat][h] {
            h += 1
            continue
          }

          while true {
            let cards = hands[seat][h]
            let total = BlackjackTotal(cards: cards)
            if total.value >= 21 { break }

            let action = BasicStrategy.action(
              for: cards, dealerUpcard: upcard,
              canDouble: cards.count == 2,
              canSplit: hands[seat].count < maxHandsPerSeat)
            events.append(.action(action, seat: seat, hand: h))

            switch action {
            case .stand:
              break
            case .hit:
              hands[seat][h].append(deal(to: .player(seat: seat, hand: h)))
              continue
            case .double:
              hands[seat][h].append(deal(to: .player(seat: seat, hand: h)))
            case .split:
              let isAces = cards[0].rank == .ace
              let moved = hands[seat][h].removeLast()
              hands[seat].insert([moved], at: h + 1)
              splitAces[seat].insert(isAces, at: h + 1)
              splitAces[seat][h] = isAces
              events.append(.split(seat: seat, hand: h))
              hands[seat][h].append(deal(to: .player(seat: seat, hand: h)))
              if isAces {
                // Split aces get one card each and stand.
                hands[seat][h + 1].append(deal(to: .player(seat: seat, hand: h + 1)))
                break
              }
              continue
            }
            break
          }
          h += 1
        }
      }

      events.append(.revealHole(hole))

      // The dealer draws only if a player hand is still live (not bust, not a natural).
      let needsDealer = hands.contains { seatHands in
        seatHands.contains { hand in
          let total = BlackjackTotal(cards: hand)
          let natural = seatHands.count == 1 && hand.count == 2 && total.value == 21
          return !total.isBust && !natural
        }
      }
      if needsDealer {
        while BlackjackTotal(cards: dealer).value < 17 {
          dealer.append(deal(to: .dealer))
        }
      }
    }

    events.append(.outcomes(outcomes(hands: hands, dealer: dealer)))
    events.append(.checkpoint(.endOfRound, cardsRemaining: shoe.cardsRemaining))
    return CountQuizRound(events: events)
  }

  private static func outcomes(hands: [[[CountCard]]], dealer: [CountCard]) -> [[CountHandOutcome]] {
    let dealerTotal = BlackjackTotal(cards: dealer)
    let dealerNatural = dealer.count == 2 && dealerTotal.value == 21
    return hands.map { seatHands in
      seatHands.map { hand in
        let total = BlackjackTotal(cards: hand)
        let natural = seatHands.count == 1 && hand.count == 2 && total.value == 21
        if natural { return dealerNatural ? .push : .blackjack }
        if total.isBust { return .bust }
        if dealerNatural { return .lose }
        if dealerTotal.isBust || total.value > dealerTotal.value { return .win }
        return total.value == dealerTotal.value ? .push : .lose
      }
    }
  }
}
