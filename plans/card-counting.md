# Card Counting Trainer

## Goal and scope

Add a card counting trainer for practicing Hi-Lo. It has two drills: **Count Quiz**, where you watch bots play blackjack, and **Pile Drill**, where cards are dealt into 3 piles. Both reuse Blackjack's card views, deck and deal animations.

Confirmed requirements:

- **System:** Hi-Lo only. 2–6 = +1, 7–9 = 0, 10–A = −1.
- **Placement:** opened from Settings, the same way the Playground entries are (not a game tab).
- **Answers:** multiple choice with 4 options. The wrong options sit close to the correct one (±1 to ±3, no duplicates, shuffled order).
- **Feedback on a miss:** show the correct answer and a breakdown of every card since the last checkpoint, each tagged +1 / 0 / −1.
- **Timer:** optional answer timer, off by default (choices such as 3s / 5s / 10s). Running out of time counts as a miss.
- **Stats:** sessions are saved with accuracy %, best streak, speed setting and drill type, with trends over time.

## Count Quiz

Two computer players and a dealer play blackjack. At checkpoints you are asked the count.

- **Shoe:** deck count is a setting (1 / 2 / 6 / 8). The count carries over from round to round until the reshuffle, which is at a fixed penetration (about 75%). After a reshuffle the count resets to 0, and the app says so.
- **Discard tray:** a visual tray that fills as cards are discarded. You estimate decks remaining from it, as in a casino. The number of decks remaining is never shown as text.
- **Bot play:** both bots use basic strategy (hit, stand, double, split), so the cards appear the way they would at a real table.
- **Checkpoints:** random. Some come after the initial deal, while the dealer's hole card is face down and not counted. Others come at the end of a round, after the dealer reveals and draws.
- **Questions per checkpoint:** the running count first, then the true count.
  - True count = running count ÷ decks remaining, **truncated toward 0** (RC +7 with 2.5 decks left = TC +2; RC −7 with 2.5 left = TC −2).
  - Decks remaining is computed from the actual cards left in the shoe, rounded to the nearest half-deck so that it matches what the tray shows.
- **Speed:** presets of Slow / Normal / Fast / Casino, which scale the deal animation and the pauses between bot actions.

## Pile Drill

One deck is dealt face up into 3 piles, one card onto each pile per deal. The new cards cover the previous ones, so 3 new cards are visible at a time.

- **Answer:** the running count.
- **Checkpoints:** random, every few deals, and always at the end of the deck. A full deck should end at 0, which is a good self-check.
- **Speed:** the same Slow / Normal / Fast / Casino presets.
- The last pass deals 52 mod 3 = 1 card onto pile 1 only.

## Decisions (previously open)

1. **Stats:** a stats screen inside the trainer. Trainer sessions do not appear on Game Sessions.
2. **Count Quiz pacing:** dealing pauses at each checkpoint and resumes after you answer.
3. **Pile Drill deck:** always 1 deck, so the end-of-deck answer is always 0.

## Table rules (Count Quiz)

- The dealer stands on soft 17 and peeks for blackjack when showing an A or 10. A dealer blackjack ends the round.
- Double on any first two cards, and double after splitting. Split up to 4 hands. Split aces get one card each.
- There is no insurance and no surrender.
- The hole card is counted only when it is flipped. If every player busts, the dealer still flips it.
- Reshuffle after the round in which 75% of the shoe has been dealt.

## Build plan

All code lives in `hardway-craps/Games/CountTrainer/`.

Model (pure Swift, unit tested in `hardway-crapsTests/CountTrainerTests.swift`):

- `HiLo.swift`: card values, true count (truncated toward 0) and decks remaining (rounded to the nearest half-deck).
- `CountShoe.swift`: a multi-deck shoe with injectable randomness and the penetration rule.
- `BasicStrategy.swift`: hit / stand / double / split decisions for the bots.
- `CountQuizRound.swift`: simulates a full round as a list of events (deal, flip, split, checkpoint) that the UI then animates.
- `CountCheckpointScheduler.swift`: picks random checkpoints.
- `CountAnswerChoices.swift`: builds the 4 nearby choices.
- `CountTrainerSettings.swift` / `CountTrainerStats.swift`: settings and saved sessions, both stored in UserDefaults.

UI:

- `CountTrainerHomeViewController`: the two drills, stats and settings. Opened from the Settings screen.
- `CountQuizViewController`: dealer, 2 bot seats, shoe, discard tray and the question panel.
- `PileDrillViewController`: 3 face-up piles and the question panel.
- `CountQuestionPanel`: the 4 choices, the optional timer bar, and on a miss the correct answer with a card-by-card breakdown.
- `CountTrainerStatsViewController`: accuracy, best streak, and a trend bar chart of recent sessions.
