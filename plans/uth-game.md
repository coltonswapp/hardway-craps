# Single-player Ultimate Texas Hold'em (UTH)

## Goal and scope

Add Ultimate Texas Hold'em as a fourth game family: one player against the dealer. Build it in the same visual language as single-player Blackjack and Baccarat, reusing their bars, controls, cards, and animations wherever they fit.

Confirmed requirements:

- **Rules:** standard casino rules.
  - Ante and Blind are equal and required.
  - Play is 3x or 4x Ante before the flop, 2x after the flop, or 1x or fold after the river.
  - The dealer qualifies with a pair or better.
- **Blind pay table:** the common one. Royal flush 500:1, straight flush 50:1, four of a kind 10:1, full house 3:1, flush 3:2, straight 1:1.
- **Trips side bet:** optional. Royal flush 50:1, straight flush 40:1, four of a kind 30:1, full house 8:1, flush 7:1, straight 4:1, three of a kind 3:1.
- **Limits:** none. There is no minimum Ante and no table maximum; chips are limited only by balance, as in Baccarat.
- **Mode:** single-player only. Multiplayer is out of scope.
- **Extras:** session tracking and history, with charts and game detail like the other games, plus a UTH settings screen.
- **Placement:** the tab bar entry, titled "UTH", comes after Baccarat.
- **Bets:** chips placed on the Ante automatically match on the Blind.
- **Cards:** Blackjack's `PlayingCardView`, with its deal and flip animations and a `DeckView` shoe.
- **Hand names:** shown only at showdown, with the five winning cards highlighted.
- **Sizing:** responsive through `LayoutMetrics`, covering iPhone, iPad, and landscape.
- **Not included in v1:** a result history strip (Baccarat-style roadmap), strategy hints, live hand-strength labels, Pocket Bonus or other side bets, multiplayer.

## Settlement rules (reference)

Per round, with `A` the Ante (and Blind) amount:

| Bet | Player folds | Player wins | Player loses | Tie |
|---|---|---|---|---|
| Ante | lose | 1:1 if dealer qualifies; push if not | lose (push if dealer doesn't qualify) | push |
| Blind | lose | 1:1 × Blind pay table (straight+) else push | lose | push |
| Play | — | 1:1 | lose | push |
| Trips | pays on player's 7-card best hand regardless of fold or result (table pays, else lose) |

- Dealer qualification affects **only the Ante**. Play and Blind are always settled against the dealer.
- A tie means the two best 5-card hands are exactly equal, kickers included. Board-only ties are pushes.
- Trips is resolved on the player's best hand even when the player folds.

## Existing foundations and constraints

- **`BaseGameplayViewController`** supplies the top bar, the bottom bar (`BalanceView` and `ChipSelector`), and `InstructionLabel`. `BaccaratGameplayViewController` (~1.2k lines) is the closer template: single hand, `PlainControl` bet spots, `DeckView`. `BlackjackGameplayViewController` (~2.9k lines) is the source for the card deal and flip and the action row. Copy patterns from it, not its scale.
- **`PlainControl`** is the Baccarat bet spot: `betAmount`, `setBetAmount(_:animated:)`, `setLocked`, and drag and drop through `BetDragManager`. `ChipAnimationHelper` already animates to and from a `PlainControl` (`.houseToControl` and similar paths).
- **`ActionButton`** lives in `Controls/PlayerControlStack.swift` and provides the Stand/Double button style.
- **Cards:** `PlayingCardView` has its own `Rank` and `Suit` enums. `BlackjackHandView.Card` is the card value type that `BlackjackDeckManager.drawCard()` returns. The deck manager carries blackjack-only concerns (cut card, running count, fixed hands), so UTH should not reuse it directly. Baccarat has a separate `BaccaratCardView.Rank`. Don't introduce a third rank type: UTH builds on `PlayingCardView.Rank` and `PlayingCardView.Suit`.
- **Sessions:** `GameSession` stores per-game metrics as optional fields (`blackjackMetrics`, `baccaratMetrics`) and a `GameType` enum. Decoding is `Codable` with optional fields, so a new optional field is backward compatible.
- **Craps filter:** `MainViewController.loadSessions()` treats "not blackjack, not baccarat, not crapless" as Craps, for legacy saves. A UTH session must be excluded explicitly there, or UTH history will leak into the Craps tab.
- **Project file:** the Xcode project uses file-system synchronized groups (objectVersion 77), so new files under `hardway-craps/Games/UTH/` and `hardway-crapsTests/` are picked up without editing `project.pbxproj`.

## UI design

### Layout (portrait phone, top to bottom)

```
┌────────────── top bar ──────────────┐
│ Dealer            [🂠][🂠]      [deck] │
│                                      │
│ Board    [ ][ ][ ][ ][ ]             │
│                                      │
│ You               [A♠][K♠]           │
│            instruction label         │
│ [ Trips ]                            │
│ [ Ante ] = [ Blind ]   [ Play ]      │
│       [Check]   [3x]   [4x]          │
├──── balance · chips · Deal ──────────┤
└──────────────────────────────────────┘
```

- **Card rows:** one new view, `UTHCardRowView`, is used three times: dealer (2 slots), board (5 slots), and player (2 slots). Slots are fixed and don't overlap. Each slot shows an empty outline until a card is dealt into it, so the layout doesn't shift during the round. Card size comes from `LayoutMetrics` and stays the same across all three rows.
- **Bet spots:** `PlainControl` for Ante, Blind, Play, and Trips.
  - Blind is locked and only mirrors the Ante. An `=` glyph between the two shows the link.
  - Play is locked during betting and is filled automatically when the player raises.
- **Action row:** reuses `ActionButton`. It appears only during decision points and replaces nothing in the bottom bar. During betting and showdown, the bottom bar's Deal / New Hand drives the flow, as it does in Baccarat.
- **Wider layouts (regular width, iPad, landscape):** use the same vertical order with larger cards from `LayoutMetrics`. If height allows, the bet area and action row can sit beside the player row. Confirm by prototyping in step 4 rather than designing up front.

### Round flow and UI states

| Phase | Board | Actions shown | Instruction |
|---|---|---|---|
| Betting | empty slots | Deal (bottom bar), enabled when Ante > 0 | "Place your Ante" |
| Preflop | player 2 up, dealer 2 down | Check · 3x · 4x | "Raise 3x or 4x, or check" |
| Flop | 3 board up | Check · 2x | "Raise 2x or check" |
| River | 5 board up | Fold · 1x | "Bet 1x or fold" |
| Showdown | dealer flips | none | e.g. "Flush beats Two Pair" / "Dealer doesn't qualify" |
| Settled | results on spots | New Hand / Rebet (bottom bar) | net result |

- After any raise, deal the remaining board cards without further decisions and go straight to showdown.
- If the player can't afford a raise, disable the affected multipliers. Check and Fold remain available.
- **Showdown:**
  - Flip the dealer's cards.
  - Show the hand names under the player and dealer rows.
  - Highlight the five cards each side used and dim the rest.
  - Settle each spot with `ChipAnimationHelper`: pay out or collect per spot, then mark pushes.

## Implementation sequence

### 1. Card model and hand evaluator (pure logic, test-first)

Add these files under `Games/UTH/`:

- `UTHCard`: a value type wrapping `PlayingCardView.Rank` and `.Suit`, with a numeric rank value where ace is high and A-5 straights are handled.
- `UTHDeck`: a single 52-card deck, shuffled fresh each round, with an injectable RNG or card order for tests. It's kept separate from `BlackjackDeckManager`.
- `UTHHandEvaluator`:
  - Finds the best five of seven cards and returns the category (high card through royal flush).
  - Returns tiebreak ranks for exact comparison.
  - Returns the five cards used, which drive the highlight.

**Deliverable:** `hardway-crapsTests/UTHHandEvaluatorTests.swift`, covering:

- every category
- wheel and broadway straights
- flush versus straight within the same seven cards
- two-pair kicker comparisons
- full house selection out of two trips
- board-plays ties
- dealer qualification at pair or better versus high card

### 2. Game state and payouts

- **`UTHGameState`:** a phase machine running betting → preflop → flop → river → showdown → settled. It tracks bet amounts, whether the player has raised, and whether the player folded. It rejects illegal transitions, such as a second raise or a 4x raise after the flop.
- **`UTHPayoutCalculator`:** takes the player's and dealer's evaluated hands, the bets, and the fold flag. It returns a per-spot outcome (win / lose / push and the amount) and the net result, following the settlement table above. The Blind and Trips pay tables are static tables, so a settings toggle can be added later.

**Deliverable:** `UTHPayoutTests.swift`, covering:

- dealer doesn't qualify while the player wins
- dealer doesn't qualify while the player loses
- Blind paying on a straight or better versus pushing on a weaker winning hand
- fold with Trips still paying
- tie
- each raise size

### 3. Settings and session plumbing

- **Settings:** add `UTHSettingsKeys`, `UTHSettingsManager`, and `UTHSettingsViewController`, mirroring Baccarat's. Start with only the settings that are cheap and meaningful:
  - deal animation speed
  - rebet behavior
  - show hand names at showdown (default on)
  - Trips spot visible (default on)
- **Session model:** add `GameType.ultimateTexasHoldem = "Ultimate Texas Hold'em"`, `GameSession.uthMetrics: UTHGameplayMetrics?`, and `isUTHSession`. `UTHGameplayMetrics` covers:
  - hands played, wins, losses, and pushes
  - folds
  - raises by street (4x, 3x, 2x, 1x)
  - dealer non-qualifying hands
  - the Blind payouts that hit
  - Trips total wagered and won
  - the biggest win
- **Session manager:** `UTHSessionManager: BaseSessionManager`, modeled on `BaccaratSessionManager`.
- **Session history:**
  - Wire UTH into `GameDetailViewController`, labeled as "Hands", with a UTH metrics section.
  - Add the session row display in `MainViewController`, in the two places Baccarat branches (around lines 583 and 720).
  - Update the Craps filter in `loadSessions()`.

**Deliverable:** old saved sessions still decode, and a saved UTH session appears only on the UTH tab with correct detail.

### 4. Table UI

- **`UTHCardRowView`:** a fixed number of slots holding `PlayingCardView` instances. Its API covers:
  - `deal(card:toSlot:from:faceDown:)`, animated from the `DeckView` frame
  - `flip(slot:)`
  - `highlight(slots:)`
  - `reset(animated:)`

  Card sizing comes from `LayoutMetrics`. Copy the animation pattern from Blackjack's deal and flip code, not its hand-view classes.
- **`UTHGameplayViewController: BaseGameplayViewController`:**
  - Builds the layout above.
  - Wires drag and drop and taps onto the Ante `PlainControl`, with the Blind mirroring it via `setBetAmount`.
  - Validates the balance so Ante + Blind (+ Trips) is affordable, along with the maximum possible raise. Raises are allowed only if affordable; Deal does not require the 4x reserve.
  - Adds the action row and wires in the instruction label.
- **Prototyping:** prototype on the smallest supported phone, a large phone, iPad portrait, and landscape before polishing spacing.

**Deliverable:** a full round can be played visually with stubbed settlement.

### 5. Round orchestration and animation

- Connect `UTHGameState`, `UTHDeck`, and the evaluator to the view controller.
- **Dealing:** the player gets two cards and the dealer two face down; the board is dealt per street, or in a run-out after a raise. Respect the deal-speed setting and Reduce Motion.
- **Showdown:** flip the dealer's cards, show the hand names, highlight cards, and settle each spot with `ChipAnimationHelper` and balance updates through `BalanceView`. Record session metrics.
- **New Hand and Rebet:** restore the previous Ante and Trips amounts if affordable. Otherwise leave betting open and explain the shortfall.

### 6. App integration

- **`MainViewController`:**
  - Add `GameType.uth` and `GamePage(title: "UTH", …)` after Baccarat.
  - Add a UTH empty state (an SF Symbol such as `suit.club.fill`, plus copy like "Raise big on a strong start—beat the dealer with the best five cards.").
  - Add a "New Game" CTA with the accessibility identifier `newGame.uth`, and the session filter.
- Confirm that `GameCategoryTabBar` handles five tabs on the smallest phone. It is scrollable, so verify that and don't assume.

**Deliverable:** UTH can be reached from the main screen, and sessions save, resume, and appear in history.

### 7. Verification

- Unit tests from steps 1–3 pass alongside the existing suite.
- In the simulator, manually play rounds covering:
  - check to the river and fold
  - a 4x raise before the flop
  - a 2x raise after the flop
  - the dealer not qualifying
  - a Blind straight payout
  - a Trips hit
  - a tie
  - insufficient balance for 4x
  - landscape and iPad layouts
- Optionally, add a lightweight UI test that opens UTH and deals one hand, mirroring `CrapsThemeUITests`.

## Proposed file list

```
hardway-craps/Games/UTH/
  UTHCard.swift
  UTHDeck.swift
  UTHHandEvaluator.swift
  UTHGameState.swift
  UTHPayoutCalculator.swift
  UTHGameplayMetrics.swift
  UTHSessionManager.swift
  UTHSettingsKeys.swift
  UTHSettingsManager.swift
  UTHSettingsViewController.swift
  UTHCardRowView.swift
  UTHGameplayViewController.swift
hardway-crapsTests/
  UTHHandEvaluatorTests.swift
  UTHPayoutTests.swift
```

Modified files: `Utilities/GameSession.swift`, `MainViewController.swift`, and `Utilities/GameDetailViewController.swift`. `GameCategoryTabBar.swift` changes only if five tabs need it.

## Resolved questions

- Trips pay table: 50 / 40 / 30 / 8 / 7 / 4 / 3, confirmed.
- Tab title: "UTH".
- Table limits: none.
