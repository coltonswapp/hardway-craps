# Single-player blackjack: multiple starting hands

## Goal and scope

Allow one player to wager on several starting hands against one dealer in the same round. Use multiplayer blackjack's visual language so betting, cards, hand progression, and results feel cohesive with the existing game.

This is a plan only. The proposed product defaults below are recommendations for implementation, rather than previously confirmed requirements.

- Support 1–3 starting hands; default to one and remember the selected count.
- Each selected starting hand requires its own positive wager before Deal is enabled.
- Finish each starting hand and its split descendants before moving to the next starting hand.
- Retain the existing split rules, with a maximum of four resulting hands per starting-hand group (up to 12 total).
- Keep side bets on starting hand 1 for the first version, clearly labeled in the UI.
- Offer insurance per eligible starting hand using one compact prompt listing the eligible hands and costs; each selection is optional and subject to available balance. Split descendants cannot buy insurance.
- Rebet restores the original starting wagers, excluding split and double additions. If the full set is unaffordable, leave betting available and explain the shortfall; do not silently reduce the hand count or wagers.
- Multiplayer gameplay and networking are outside the feature scope.

## Existing foundations and constraints

- `BlackjackGameStateManager.PlayerHand` already tracks individual bets and action flags, and supports sequential advancement and re-splitting.
- `isSplit` currently means `playerHands.count > 1`. This must be separated into multiple-hand presentation and actual split origin before introducing additional starting hands.
- `BlackjackGameplayViewController` still has single-primary-hand assumptions in initial dealing, natural detection, side bets, insurance, rebet, and cleanup. Reusing split rendering alone is insufficient.
- `CompactPlayerHandView` provides multiplayer's compact cards, totals, bet control, and card animation access. Its intrinsic width is 160 points; `PlayerSeat` uses 180-point hand widths and 16-point spacing.
- `PlayerSeat` groups split hands, but includes multiplayer name, balance, readiness, and remote-player presentation. Reuse the hand presentation without introducing those concepts into single-player.
- The multiplayer controller provides horizontal scrolling, focus-on-hand behavior, and an animated yellow turn indicator. Reuse these patterns without copying Firebase or remote-turn coordination.
- The previous `sp-blackjack-hand-ux-refactor.md` describes split-hand work that is substantially present already. This feature builds on the current implementation.

## UI design

### Betting

Place a compact `Hands: 1 / 2 / 3` selector near the betting area, available only before dealing. Each starting hand has a labeled spot (`Hand 1`, etc.) and its own bet control using the existing chip styling and chip selector. Retain one shared bankroll display and action bar.

Changing the count preserves wagers on retained spots and refunds wagers from removed spots. Added spots begin empty. Show the combined main wager near Deal so the round's cost is visible. Freeze the selected count and wagers when dealing starts.

### Table layout

Use the multiplayer compact-hand appearance consistently for this single-player screen, including the one-hand case, to avoid switching card styles when hand count changes. Center content when it fits; otherwise use a horizontal scroll container with readable cards rather than shrinking three hands to fit a phone.

Represent each starting hand as a group. Split descendants appear immediately beside their parent within that group, with multiplayer-style grouping lines and labels such as `Hand 2A` and `Hand 2B`. Avoid repeated player names or balances.

Prototype one, two, and three starting hands, then a fully expanded group, on the smallest supported phone and a larger screen before finalizing spacing. Preserve space for the dealer, instructions, side bets, and shared action controls.

### Playing and results

Move the multiplayer-style yellow indicator to the active hand and scroll just enough to reveal it. Keep one action bar tied to that hand. Completed and upcoming hands remain readable; use status text in addition to color.

Allow scrolling to inspect other hands without changing the active hand. Taps on inactive hands must never hit or route actions. On progression, bring the new active hand into view; during an action on the current hand, keep its animation visible. Add accessible labels and announce active-hand changes; respect Reduce Motion.

Display a per-hand result and payout after settlement, plus an accurate aggregate summary. Preserve starting-hand positions and base wagers for the next round as appropriate to the existing rebet setting; remove only split descendants. Animate transitions without rebuilding the table unnecessarily.

## Implementation sequence

### 1. Establish reusable presentation

Inspect `CompactPlayerHandView`, `PlayerSeat`, `PlayerHandView`, and both animation helpers to define the smallest shared hand presentation API needed by single-player: cards, totals, bet control, card frames, completion/result display, and tap handling.

Prefer `CompactPlayerHandView` reuse with a small single-player group container. Extract a shared container from `PlayerSeat` only if it materially avoids duplication; preserve multiplayer's current public behavior. Do not attempt a broad controller refactor.

Deliverable: betting and playing layout prototypes for all hand counts, including overflow and split grouping, using existing design tokens and controls.

### 2. Separate hand identity, origin, and round state

In `BlackjackGameStateManager`, give each hand a stable ID, a starting-hand group ID, and explicit split origin. Keep a deterministic ordered collection for turn progression; use IDs in asynchronous callbacks and view mappings so insertion cannot redirect a pending action.

Introduce distinct queries for multiple hands, split eligibility within a group, natural eligibility, and round completion. Replace misleading `isSplit` branches and split-only delegate naming as call sites migrate. Initialize all starting hands together at round start.

Represent terminal states explicitly enough to cover stand, bust, natural, double completion, and any currently supported surrender behavior. A split two-card 21 is not a natural blackjack. Audit existing split-ace restrictions and preserve them.

Deliverable: state tests for multiple starting groups, insertion order, four-hand limits per group, and next-playable-hand selection.

### 3. Add per-starting-hand betting and persistence

Extend `BlackjackBetManager` to validate the collection of starting wagers and retain a base-wager snapshot for rebet. Keep the model authoritative for wagers; bet controls render and request changes rather than becoming a competing source of truth.

Persist the hand count through `BlackjackSettings`, its manager, and keys. Default existing installations to one hand. Track bankroll transfers consistently with the current pre-deal chip reservation behavior so Deal does not deduct reserved wagers again.

Deliverable: count changes, wager refunds, all-or-nothing rebet validation, and aggregate wager display.

### 4. Generalize initial dealing and opening decisions

Replace the nested four-card sequence with an ordered, completion-driven deal sequence: one card to each starting hand and one to the dealer, repeated for the second pass. Preserve hole-card/upcard behavior and the game's existing dealer peek ordering.

Calculate initial card requirements from the hand count; preserve shoe penetration rules and audit safe behavior if the shoe runs short during later hits or splits. Adapt deterministic debug deals to specify every starting hand without duplicating or losing cards.

Evaluate opening naturals per hand. Resolve the insurance prompt before the dealer check where required, settle dealer blackjack across every starting hand, and otherwise choose the first playable hand. Evaluate the existing side bets once using starting hand 1; retain existing dealer-dependent timing.

Deliverable: correct dealing, card counting, natural handling, and insurance for 1–3 hands.

### 5. Route play through the active hand

Generalize the existing sequential progression to all hands. Route hit, stand, double, split, card taps, and any supported surrender action through the active hand ID and phase validation.

Lock actions while dealing or animating mutations. Finish a split group before the next starting group, skip terminal hands, and enter the dealer phase exactly once. Reveal and play the dealer according to existing rules, including current dealer-dependent side-bet requirements when no live main hands remain.

Deliverable: complete rounds with mixed splits, doubles, busts, and naturals without action leakage between hands.

### 6. Unify settlement, metrics, and reset

Use one per-hand settlement path for single and multiple hands. Pass explicit natural eligibility and the actual wager into outcome evaluation. Record returned stakes, profits, insurance, and side bets without duplicate credits; guard settlement against repeated callbacks.

Audit `BlackjackSessionManager` so round wager snapshots include all starting wagers and existing split/double tracking remains correct. Count wins/losses/pushes per resolved hand while capturing round-level bankroll changes once.

Reset into the selected starting layout. Cancel or invalidate stale round animation callbacks on reset or navigation. Remove split descendants, clear insurance and outcomes, and apply existing rebet behavior to the full starting-wager snapshot.

Deliverable: accurate payouts, summaries, statistics, and repeated-round behavior.

## Main files

| File | Planned responsibility |
| --- | --- |
| `BlackjackGameStateManager.swift` | Hand identity/origin, groups, progression, split limits, completion |
| `BlackjackGameplayViewController.swift` | Betting UI, deal sequence, action routing, insurance, settlement orchestration |
| `CompactPlayerHandView.swift` | Shared compact presentation and any minimal missing presentation API |
| `PlayerSeat.swift` | Reference for grouping; modify only if extracting shared presentation is justified |
| `BlackjackBetManager.swift` | Starting-wager validation and rebet snapshots |
| `BlackjackSettingsManager.swift`, `BlackjackSettingsKeys.swift` | Persist selected starting-hand count |
| `BlackjackSessionManager.swift` | Verify hand outcomes and round wager/bankroll accounting |
| `BlackjackDeckManager.swift` | Variable-size deterministic deal support and shoe audit |
| `ChipAnimationHelper.swift` | Adapt animation inputs if needed for compact hand views |

Existing uncommitted work includes shared chip controls, compact hand styling, and animation helpers. Implementation must inspect and preserve those edits.

## Verification and acceptance

Add focused unit coverage for state progression and money accounting, using deterministic cards. Include independent naturals, split 21 versus natural payouts, dealer blackjack, mixed insurance choices, split-group caps, double completion, refunds, unaffordable rebet, and settlement idempotence.

Verify in the simulator:

1. One-hand play remains complete and familiar with the compact presentation.
2. Two and three starting hands deal and play in the correct order against one dealer.
3. Early naturals and busts do not prematurely end remaining hands.
4. Splitting the middle starting hand preserves labels, action targets, and group order.
5. Up to four descendants in each group remain reachable and readable, including the 12-hand upper bound.
6. Scrolling and tapping inactive hands never change the action target.
7. Wagers, payouts, rebet, and session totals reconcile across mixed outcomes.
8. Repeated rounds, navigation during animations, and rapid taps cannot duplicate cards, deductions, or payouts.
9. Small and large screens, supported text sizes, VoiceOver, and Reduce Motion remain usable.
10. Multiplayer retains its layout and interaction behavior after any shared-view changes.

Run the project's build and focused tests after implementation; complete visual simulator review before considering the feature finished.

## Implementation and verification — November 12, 2026

Implemented 1–3 starting hands, shared multiplayer compact hand views, independent starting wagers, sequential turns, per-group splits, per-hand insurance, natural-aware settlement, round cleanup, and base-wager rebet. The hand count is persisted through blackjack settings. Side bets identify their hand-1 ownership, and a swipe hint makes overflow hands discoverable.

Verification completed:

- Signed Debug build for physical iPhone succeeded and its signature verified.
- Eight `BlackjackMultipleHandsTests` passed on the iPhone 17 selected in Device Hub. Coverage includes group ordering and identities, independent split caps including 12 total hands, new-round state reset, natural versus split-21 credits, mixed outcomes, and full-set rebet affordability.
- Reviewed and played in Device Hub rather than the Simulator application. Checked three starting wagers, horizontal browsing, individual insurance selection, sequential stand/double/hit progression, shared dealer settlement, and clean next-round reset. The observed round reconciled from $200 to $188 after $15 in starting bets, $2 insurance, one $5 double, and a $10 returned winning stake plus profit.
- Final UI checked after the swipe hint and visible side-bet ownership labels were added.
- Final signed app installed successfully on the paired physical iPhone. Final app also installed and left open in Device Hub's iPhone 17.

The full split-tree state is covered automatically; exhaustive visual checks of all 12 simultaneous hands and every accessibility configuration were not performed.

## Revised two-spot direction — November 12, 2026

The latest implementation supersedes the earlier starting-hand selector: two betting spots stay available, and only funded spots join a round. Either spot can play alone; the next round can use both without a settings change. Single-player empty-card placeholders are disabled, so opening the table shows no player cards before Ready is tapped. The active hand retains its 12% scale-up and a yellow dot with muted caption text.

Side bets use a shared pair of controls with independent wager banks selected by spot. A main wager selects that spot's side bets; the small side-bet selector also allows inspection of either bank during betting. A side wager requires a funded main spot, and removing the main wager refunds its side wagers. Evaluation uses the owning spot's cards, including right-only rounds.

Ten focused tests passed. Device Hub review verified an empty initial table, a right-only round with its own winning side bet, then a two-hand round with different side wagers on each spot and correct focus/indicator transitions. The physical-device signed build succeeded; installation of this revision was blocked by the phone becoming unavailable. The final build is installed on Device Hub's iPhone 17.

### Simplified side bets and layout

Side bets are now available only with one funded starting spot. Adding the second main wager refunds all reserved side wagers and hides the controls; removing that main wager restores empty side controls for the remaining funded spot. The side-bet spot selector is removed. Split descendants of a single starting hand do not change this policy.

Hand captions, including the active yellow dot, sit below their bet controls. Normal two-spot widths and padding adapt to the viewport to prevent unnecessary horizontal scrolling. Scrolling and its indicator are enabled only when the arranged hands genuinely overflow, such as after splitting or on a narrow viewport.

Both builds passed. Eleven focused blackjack tests passed, including a controller-level regression that verifies side-wager refunds, hidden multi-hand controls, restored single-hand controls, and exact bankroll accounting. The updated build is installed on Device Hub's iPhone 17; the physical phone remains unavailable for installation.

### Stake retention, callouts, and card presentation

Winning and pushed main stakes stay reserved on their controls; only profit is credited. The chips remain removable after settlement and survive the next-round transition. Surviving split wagers consolidate onto their original betting spot when split views collapse, without a bankroll credit. Rebet preserves existing chips and does not re-add a spot explicitly cleared after settlement.

Single-player uses the multiplayer `broadcastAction` / `FloatingCallout` presentation for Stand, Double, Split, Blackjack, 21, Push, and Bust. In multi-hand rounds, Bust is announced before that hand's cards clear and focus advances. Completed cards remain in the hand model for accurate settlement and side-bet evaluation.

Light-mode yellow uses `UIColor.systemYellow`. The active-hand dot has an expanding radar pulse that stops for Reduce Motion or when the hand leaves the window. The page control is removed. Deck labels are smaller, unboxed, theme-aware, and identify RC/TC; light-mode deck shadow is reduced to the top card. Playing-card backs now use the generated bold black diagonal stripes on white in `HardwaysCardBack.imageset`.

Fifteen focused tests passed, including full controller tests for retained stake → next round → removal accounting, and bust → cleared cards → second-hand progression.


### Optional multi-hand mode

Game Settings now includes a persisted Multiple Hands switch, off by default. Single-hand mode shows one betting spot; multi-hand mode shows two and still deals only to funded spots. Changes while betting apply immediately and refund a removed spot's reserved wager. Changes during an active or completed round apply when preparing the next round, preserving the current round and its settlement. Stored counts are limited to one or two.

Busted multi-hand cards use the existing dealer-style discard sweep before focus advances. Sixteen focused tests passed, including single-hand defaults, switching modes, persistence, and exact refunds. The signed device build passed; phone installation was blocked because CoreDevice reports Colton’s iPhone unavailable.


### Card sizes and multi-hand Split visibility

Game Settings offers Small, Medium, and Large card sizes. With no saved preference, iPad uses Medium and iPhone uses Small. The saved size applies to dealer and player cards, including split descendants; hand widths and heights expand with the cards, and scrolling is enabled when the chosen size needs it. Active-hand emphasis remains independent of card size.

The Split control started with alpha zero and its availability updater only changed isHidden, leaving eligible pairs without a visible button. Availability now restores alpha. A controller regression deals two funded starting hands, supplies a pair, checks that Split is visible/enabled, activates it, and verifies three resulting hands and exact wager accounting.
