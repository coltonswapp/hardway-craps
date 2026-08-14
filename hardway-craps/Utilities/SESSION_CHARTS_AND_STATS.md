# Session Charts & Stats Guide (Craps-focused)

Agent-ready rundown of how Hardway lays out session stats and charts. **Copy this when recreating charts elsewhere.**

**Chart library:** Apple **Swift Charts** (`import Charts`) — not DGCharts.  
**Shell:** UIKit (`GameDetailViewController`) hosts SwiftUI charts via `UIHostingController`.  
**Interaction:** horizontal scrub + tap flash only. **No pinch / pan zoom.**

---

## Architecture

```
Gameplay (CrapsGameplayViewController)
  └─ CrapsSessionManager : BaseSessionManager
       ├─ balanceHistory / betSizeHistory / atmVisitIndices   (base)
       ├─ rollCount, sevensRolled, pointsHit, GameplayMetrics
       └─ diceOutcomeHistogram[11]  → GameSession.crapsDiceOutcomeHistogram
            │
            ▼ persist / snapshot
       GameSession  →  SessionPersistenceManager (game_sessions.json)
            │
            ▼ list tap or in-game “Game Details”
       GameDetailViewController
            ├─ section cards (stats rows)
            ├─ GameDetailChartView          (shared balance/bet line chart)
            └─ DiceOutcomeHistogramChartView (craps-only dice histogram)
```

| File | Owns |
|------|------|
| `Utilities/GameDetailViewController.swift` | UIKit scroll + section cards; embeds charts; game-type branching |
| `Utilities/GameDetailChartView.swift` | Balance / bet-size line chart + ATM markers + scrub tooltip |
| `Games/Craps/DiceOutcomeHistogramChartView.swift` | Dice totals 2…12 bar histogram |
| `Utilities/ChartPlotScrubLayer.swift` | Shared scrub gesture (hysteresis, tap flash, scroll lock) |
| `Utilities/ChartScrub.swift` | Shared constants + tooltip placement |
| `Utilities/GameSession.swift` | Persisted session + computed stats for UI |
| `Base/BaseSessionManager.swift` | Shared history / ATM indices |
| `Games/Craps/CrapsSessionManager.swift` | Craps rolls, metrics, dice histogram |
| `Utilities/HardwayColors.swift` | Chart palette |

**Data ownership:** Session managers write during play. Detail screen reads a **`GameSession` snapshot** (value arrays at init). Charts do **not** observe live managers.

**Entry points:**
1. Home session list → row tap → detail (`canContinueSession` may show CTA)
2. In-game settings → `onShowGameDetails` → `currentSessionSnapshot()` → push detail (no continue CTA)

---

## Layout guide

### Screen shell
- Background: black; title: `"Game Details"`
- Custom `GameDetailScrollView` → `contentView` → vertical `UIStackView`
  - stack spacing **16**, insets **16**
- Scroll extends under nav bar (table-style); automatic content inset adjustment

### Section cards (`makeSectionCard`)
Every block follows the same pattern:
1. Outer vertical stack: section title (**15pt semibold white**) + card
2. Card: `HardwayColors.surfaceGray`, corner radius **12**, padding **14**
3. Inner vertical stack spacing **12**

### Stat rows (`makeStatRow` / `StatColumnView`)
- Horizontal equal-width columns
- Title: **11pt lightGray**; value: **16pt semibold white**

### Section order (`populateContent`)
1. Date header (`session.formattedDate`, 13pt medium lightGray)
2. **Game** — craps: Win Rate, Win Streak, Loss Streak, Points Hit
3. **Balance** — Avg Bet, Swing, High, Low + **line chart (220pt)**
4. **Rolls** — Rolls, Time, Avg / Roll, 7s (+ %) + **dice histogram (220pt, craps only)**
5. **ATM** — only if `totalATMAmount > 0` (Visits, Total ATM, True Net)
6. **Bet Mix** — only if breakdown non-empty (label + % + amount lines)
7. Optional floating **Continue Session** CTA (variable blur, bottom content inset)

### Chart containers
- Fixed height **220**
- Hosting view pinned to container edges; hosting `backgroundColor = .clear`
- Inject scroll lock:

```swift
lockParentVerticalScrollWhileDragging: { [weak self] lockScroll in
    self?.scrollView.isScrollEnabled = !lockScroll
}
```

### Nested scroll vs chart
- `GameDetailScrollView` allows simultaneous recognition with embedded gestures
- While scrubbing, charts set `scrollView.isScrollEnabled = false` via the lock callback
- Both simultaneous recognition **and** scroll disable are required

---

## Charts guide

### Shared colors (`HardwayColors`)
| Role | Color |
|------|--------|
| Primary series / selected bar / balance tooltip | `HardwayColors.yellow` |
| Secondary series / scrub rule / bet tooltip | `HardwayColors.label` |
| Cash Infusion points | `.green` |
| Histogram bars (idle) | `HardwayColors.betGray` |
| Dimmed unselected bars | `betGray` @ `ChartScrub.dimmedBarOpacity` (0.22) |
| Tooltip card | `Color.black.opacity(0.8)`, corner radius 8, padding 8 |
| Tooltip type | `.caption2` |

### A. Balance / bet line chart — `GameDetailChartView`

**Inputs:** `balanceHistory`, `betSizeHistory`, `atmVisitIndices`, `isBlackjack`  
(For craps: `isBlackjack = false` → X label `"Roll"`. BJ/baccarat use `"Hand"`.)

**Series**

| Series | Mark | Style |
|--------|------|--------|
| Balance | `LineMark` | Catmull-Rom, yellow |
| Bet Size | `LineMark` | Catmull-Rom, label gray |
| Cash Infusion | `PointMark` at **yDomain.upperBound** | green circle, size 50 — only if any ATM |

**Legend:** `.chartLegend(position: .bottom, alignment: .center)`  
Use `chartForegroundStyleScale` keyed by series name; omit Cash Infusion from the scale when there are no ATM visits.

**Axes**
- X: bottom `AxisMarks`
- Y: leading `AxisMarks`
- Y domain: pad max **+12%** of range, min **−5%** (and can go ≤ 0)

**Selection overlays**
- Yellow point on selected balance; label-colored point on selected bet
- Dashed vertical rule: `HardwayColors.label`, lineWidth 1, dash `[4]`
- Tooltip beside rule (see Gesture / tooltip placement)

**Tooltip copy**
```
Roll {n}          // or Hand {n}
Balance: ${balance}   // yellow
Bet: ${betSize}       // label gray
```

**Point model:** `rollIndex` is **1-based** (`arrayIndex + 1`). Empty histories → single zero placeholder point. ATM flags when `atmVisitIndices` contains the **0-based** array index.

---

### B. Dice histogram — `DiceOutcomeHistogramChartView` (craps only)

**Input:** `counts: [Int]` length 11; index `i` = total `i + 2`.

**Marks:** `BarMark`, categorical X `"2"`…`"12"`.

**Legend:** none.

**Axes / plot**
- X: custom labels (caption2, white 0.9), grid + ticks; domain = category labels
- Y: leading marks; domain `0...max(count, 1)`
- Plot horizontal padding: **4**
- Selection animates bar color with `.easeInOut(0.15)`

**Bar colors**
- No selection: all `betGray`
- Selected: yellow; others dimmed to 0.22 opacity

**Tooltip copy**
```
Total {2…12}
Times rolled: {n}          // yellow
Session: {actual}%         // 1 decimal
Expected: {expected}%      // outcomesForTotal/36 * 100
```

`outcomesForTotal(t) = min(t - 1, 13 - t)` for t in 2…12.

---

## Gesture guide

All interaction lives in **`ChartPlotScrubLayer`** inside `.chartOverlay`. Do not reimplement per chart.

| Behavior | Rule |
|----------|------|
| Gesture | `DragGesture(minimumDistance: 0)` as high-priority on clear plot rectangle |
| Commit to scrub | when `\|dx\| > \|dy\| * 0.42` (`ChartScrub.horizontalDominanceRatio`) |
| Vertical pass-through | if vertical-dominant before commit, return early so parent scroll wins |
| Parent scroll lock | on commit → `lockParentScroll = true`; on end → `false` |
| Value mapping | plot-local X → `proxy.value(atX:)` → roll index or dice total string |
| Rule line | drawn at finger X across full plot height while scrubbing |
| Scrub end | clear selection immediately |
| Tap | movement &lt; **12pt** → select + flash **~0.45s** then clear |
| Pinch / zoom | **not supported** |

### Tooltip placement (`ChartScrub.chartTooltipCenter`)
- Max width **118**, estimated height **76**
- Prefer **trailing** side of rule (gap 6); flip leading if clipped
- Clamp into plot with edge inset 2
- Vertically near **top** of plot
- While dragging, anchor X = rule X; after tap flash (no rule), use snapped category center via `proxy.position(forX:)`

### Constants (`ChartScrub`)
```swift
horizontalDominanceRatio = 0.42
tapDistanceThreshold     = 12
tooltipMaxWidth          = 118
tooltipEstimatedHeight   = 76
dimmedBarOpacity         = 0.22
```

---

## Data pipeline (craps)

### Persist / feed charts
- `balanceHistory`, `betSizeHistory`, `atmVisitIndices` — parallel arrays
- `crapsDiceOutcomeHistogram` — 11 bins
- `GameplayMetrics` — bet mix, ATM totals, streaks inputs, player type

### Write timing
1. **Roll start:** `incrementRollCount()`, `recordDiceOutcome(total)`, capture pending bet-size sum of active bets
2. **Roll end (after animations):** `recordBalanceSnapshot()` appends balance + pending bet size → `updateSession()`
3. **ATM:** bump balance + `trackATMVisit` (stores next history index = `balanceHistory.count`)

### Accessors on `GameSession` (keep VC thin)
`balanceHistoryValue`, `betSizeHistoryValue`, `crapsDiceHistogramBins`, `winRate`, `biggestSwing`, `betMixBreakdown`, etc.

---

## Patterns to copy

1. **UIKit shell + SwiftUI charts** — cards own layout; charts are fixed-height hosted views.
2. **Shared scrub layer** — inject `lockParentVerticalScrollWhileDragging`; don’t fork gesture code.
3. **Pass value arrays at init** — chart maps to `Identifiable` points; no live bindings.
4. **Series via `foregroundStyle(by:)` + `chartForegroundStyleScale`** — conditional ATM series.
5. **Brand colors from `HardwayColors`** — don’t invent a new palette for session charts.
6. **Tooltip UX** — black 0.8 card, caption2, beside scrub rule, clear on release / after tap flash.
7. **Game-specific chart as sibling section** (histogram under Rolls) — don’t fork the balance chart.
8. **Computed accessors on the session model** so the detail VC stays a layout orchestrator.
9. **Snapshot for live session** (`currentSessionSnapshot()`) when opening details mid-hand.
10. **Simultaneous gestures + scroll disable** — both required for chart-in-scroll.

---

## Recreation checklist

```
[ ] Persist parallel arrays: balanceHistory, betSizeHistory, atmVisitIndices
[ ] Craps: 11-bin dice histogram updated each roll (total 2…12 → index total-2)
[ ] Persist GameplayMetrics for bet mix / streaks
[ ] GameDetail-style UIKit stack of section cards
[ ] Host line chart at 220pt with ChartPlotScrubLayer + parent scroll lock
[ ] Host histogram under Rolls (craps only)
[ ] Apple Charts LineMark/BarMark + chartOverlay (not DGCharts)
[ ] No zoom — scrub + tap only
[ ] Legend bottom-center on line chart; no legend on histogram
[ ] Dashed scrub rule + black tooltip card with HardwayColors accents
[ ] HardwayColors (or equivalent) for series / bars / tooltips
```

---

## Craps non-chart stats (for parity)

| Section | Fields |
|---------|--------|
| Game | Win Rate, Win Streak, Loss Streak, Points Hit |
| Balance | Avg Bet, Swing, High, Low (+ chart) |
| Rolls | Rolls, Time, Avg / Roll, 7s count + % (+ histogram) |
| ATM | Visits, Total ATM, True Net |
| Bet Mix | Pass Line / Odds / Place / Hardway / Horn / Field / etc. as % + $ |
