# Action Broadcast Animations (Multiplayer Blackjack)

Floating labels for **"Stand"**, **"Double!"**, and **"Blackjack!"** — plus related strings like `"Split!"`, `"Bust!"`, `"Push"`.

---

## How to recreate

Use one shared API. Do **not** invent a second animation system.

### 1. Add `broadcastAction` on the hand view

**File:** `CompactPlayerHandView.swift`

```swift
/// Spawns a label that floats upward while fading out, staying attached to this hand view.
func broadcastAction(_ action: String) {
  let cardFrame = handView.cardContainer.frame
  let startCenter = CGPoint(x: cardFrame.midX, y: cardFrame.minY - 10)

  let actionLabel = UILabel()
  actionLabel.text = action
  actionLabel.font = .systemFont(ofSize: 16, weight: .semibold)
  actionLabel.textColor = .white
  actionLabel.textAlignment = .center
  actionLabel.alpha = 1.0
  actionLabel.sizeToFit()

  let randomRotation = Double.random(in: -10...10) * .pi / 180.0

  actionLabel.center = startCenter
  actionLabel.transform = CGAffineTransform(rotationAngle: randomRotation)
    .concatenating(CGAffineTransform(scaleX: 0.8, y: 0.8))
  addSubview(actionLabel)

  UIView.animate(
    withDuration: 1.2, delay: 0, options: [.curveEaseOut],
    animations: {
      actionLabel.transform = CGAffineTransform(rotationAngle: randomRotation)
        .concatenating(CGAffineTransform(translationX: 0, y: -25))
        .concatenating(CGAffineTransform(scaleX: 2.0, y: 2.0))
      actionLabel.alpha = 0.0
    }
  ) { _ in
    actionLabel.removeFromSuperview()
  }
}
```

**Visual recipe (match these numbers):**

| Property | Value |
|---|---|
| Font | system 16 semibold, white |
| Start | above cards (`midX`, `minY - 10`) |
| Start scale | `0.8` |
| Rotation | random −10°…10° |
| Duration | `1.2`s, ease-out |
| Motion | translate Y `−25`, scale to `2.0`, fade to `0` |

### 2. Call it with the exact string

```swift
hand.broadcastAction("Stand")
hand.broadcastAction("Double!")
hand.broadcastAction("Blackjack!")
```

Strings must match exactly (punctuation matters).

### 3. Wire call sites

| Event | When to call | Where (this project) |
|---|---|---|
| **Stand** (local) | On Stand button tap, before Firebase action | `MultiplayerBlackjackViewController.standTapped()` |
| **Stand** (remote) | Snapshot: `stood && !previousStood && !doubled`, `previousCardCount >= 2` | `applyCardsWithoutDealAnimation` |
| **Double!** (local) | On Double tap after validation, before Firebase action | `doubleTapped()` |
| **Double!** (remote) | Snapshot: `doubled && newCards.count == 3` and card count increased | `applyCardsWithoutDealAnimation` |
| **Blackjack!** | When natural BJ is paid / resolved (not a button) | `MPChipAnimationHelper.handleBlackjackPayoutForSeat` / `handlePostDealBlackjacks`; also insurance BJ push paths in `MPInsuranceManager` |

**Local Stand/Double:** optimistic — broadcast on tap.  
**Remote Stand/Double:** from Firebase seat/hand diffs.  
**Blackjack!** from payout helpers after detecting 2 cards totaling 21 that just became stood (and not doubled). Use a set like `bustAnimatedSeatIndices` so you don’t double-fire.

### 4. Related strings (same API)

`"Split!"`, `"Bust!"`, `"Push"` — same `broadcastAction`, different triggers.

---

## Quick checklist for a new screen

1. Implement `broadcastAction` on the hand/seat view (copy the recipe above).
2. Local actions: call it on button tap with `"Stand"` / `"Double!"`.
3. Remote actions: call it when sync state flips (stood / doubled / BJ).
4. Natural BJ: call `"Blackjack!"` from payout logic, then run chip win / discard as needed.
5. Keep exact strings; don’t restyle unless intentionally redesigning.
