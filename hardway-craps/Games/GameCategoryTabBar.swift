//
//  GameCategoryTabBar.swift
//  hardway-craps
//
//  Created by Colton Swapp on 3/6/26.
//

import UIKit

protocol GameCategoryTabBarDelegate: AnyObject {
  func tabBar(_ tabBar: GameCategoryTabBar, didSelectTabAt index: Int)
  /// Called as the user scrolls the tab bar; progress is the continuous page index (0...count-1).
  func tabBar(_ tabBar: GameCategoryTabBar, didScrollToPageProgress progress: CGFloat)
  /// Called when the user finishes scrolling the tab bar (finger up, deceleration ended).
  func tabBarDidEndScrolling(_ tabBar: GameCategoryTabBar)
}

class GameCategoryTabBar: UIView {

  static let layoutHeight: CGFloat = 44
  private var showsInactiveTabs = true

  private var scrollEdgeInteraction: UIInteraction?

  weak var delegate: GameCategoryTabBarDelegate?

  private(set) var selectedIndex: Int = 0
  private var titles: [String] = []
  /// When true, we're updating contentOffset from setPageProgress; don't report back to delegate.
  private var isProgrammaticScroll = false
  /// When true, `selectedIndex` and pill styling are driven only by explicit selection APIs — not by
  /// `scrollViewDidScroll`. Prevents intermediate scroll positions during `scrollToItem` animations from
  /// briefly selecting the wrong tab (visible flashing).
  private var suspendSelectionSyncFromScroll = false

  /// Continuous page index (0…count−1) driving tab scroll position. Kept in sync with the pager and with
  /// user drags on this bar. `layoutSubviews` restores `contentOffset` from this value instead of snapping
  /// to `selectedIndex`, so mid-swipe fractional positions are preserved and categories keep sliding with
  /// the page view.
  private var pageProgressTracking: CGFloat = 0

  /// Stationary pill at the visual center. Its width morphs with the centered tab; labels in the
  /// horizontally scrolling collection view slide over it.
  private let pillBackground: UIView = {
    let v: UIVisualEffectView
    if #available(iOS 26.0, *) {
      let effect = UIGlassEffect(style: .regular)
      effect.isInteractive = true
      v = UIVisualEffectView(effect: effect)
      v.cornerConfiguration = .corners(radius: .fixed(18))
    } else {
      v = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
      v.contentView.backgroundColor = UIColor.systemBackground.withAlphaComponent(0.82)
    }
    v.layer.cornerRadius = 18
    v.layer.cornerCurve = .continuous
    v.layer.borderWidth = 1
    v.layer.borderColor = UIColor.white.withAlphaComponent(0.22).cgColor
    v.clipsToBounds = false
    v.layer.masksToBounds = false
    v.isUserInteractionEnabled = false
    return v
  }()

  private static let pillHeight: CGFloat = 36

  private lazy var collectionView: UICollectionView = {
    let layout = WidthSensitiveFlowLayout()
    layout.scrollDirection = .horizontal
    layout.minimumInteritemSpacing = 8
    layout.minimumLineSpacing = 8
    let cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
    cv.translatesAutoresizingMaskIntoConstraints = false
    cv.backgroundColor = .clear
    cv.showsHorizontalScrollIndicator = false
    cv.isScrollEnabled = true
    cv.contentInsetAdjustmentBehavior = .never
    cv.decelerationRate = UIScrollView.DecelerationRate(rawValue: 0.92)
    cv.delegate = self
    cv.dataSource = self
    cv.register(TabCell.self, forCellWithReuseIdentifier: TabCell.reuseID)
    return cv
  }()

  private var lastLayoutWidth: CGFloat = 0
  private var isRelayoutingForWidth = false

  init(titles: [String]) {
    self.titles = titles
    super.init(frame: .zero)
    translatesAutoresizingMaskIntoConstraints = false
    // Pill goes behind the collection view so labels slide on top of it.
    if #available(iOS 26.0, *) {
      let interaction = UIScrollEdgeElementContainerInteraction()
      interaction.edge = .top
      addInteraction(interaction)
      scrollEdgeInteraction = interaction
    }
    addSubview(pillBackground)
    addSubview(collectionView)
    NSLayoutConstraint.activate([
      collectionView.topAnchor.constraint(equalTo: topAnchor),
      collectionView.bottomAnchor.constraint(equalTo: bottomAnchor),
      collectionView.leadingAnchor.constraint(equalTo: leadingAnchor),
      collectionView.trailingAnchor.constraint(equalTo: trailingAnchor),
      heightAnchor.constraint(equalToConstant: Self.layoutHeight),
    ])
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard !isRelayoutingForWidth else { return }

    // Section insets are half the bar width so the first/last tab can sit on the pill.
    // Flow layout will not recompute those unless we invalidate when width changes.
    if abs(bounds.width - lastLayoutWidth) > 0.5 {
      lastLayoutWidth = bounds.width
      isRelayoutingForWidth = true
      collectionView.collectionViewLayout.invalidateLayout()
      collectionView.layoutIfNeeded()
      isRelayoutingForWidth = false
    }

    guard !collectionView.isTracking, !collectionView.isDecelerating,
      !isProgrammaticScroll else { return }

    // Re-apply horizontal offset from continuous progress. Do not use `scrollToItem(selectedIndex)` here:
    // that snaps to whole tabs and destroys fractional alignment while the pager is mid-swipe.
    if collectionView.numberOfItems(inSection: 0) > 0, titles.count > 0 {
      let p = max(0, min(pageProgressTracking, CGFloat(titles.count - 1)))
      setPageProgress(p, animated: false)
    }
    updatePillAndLabels(progress: pageProgressTracking)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func selectTab(at index: Int, animated: Bool) {
    guard index >= 0, index < titles.count, index != selectedIndex else { return }
    selectedIndex = index
    pageProgressTracking = CGFloat(index)

    HapticsHelper.lightHaptic()

    isProgrammaticScroll = true
    // Scroll to center the selected tab; the scroll itself drives pill width and label color
    // updates via `scrollViewDidScroll`, so no explicit per-cell animation is needed.
    if animated {
      suspendSelectionSyncFromScroll = true
    }
    collectionView.scrollToItem(
      at: IndexPath(item: index, section: 0),
      at: .centeredHorizontally,
      animated: animated
    )
    if !animated {
      isProgrammaticScroll = false
      suspendSelectionSyncFromScroll = false
      updatePillAndLabels(progress: CGFloat(index))
    }
  }

  /// Sync tab bar scroll position to a continuous page progress (0...titles.count-1). Used when the underlying page view is scrolled.
  func setPageProgress(_ progress: CGFloat, animated: Bool) {
    guard titles.count > 0, let range = contentOffsetRangeX() else { return }
    let clamped = max(0, min(progress, CGFloat(titles.count - 1)))
    pageProgressTracking = clamped
    let centerX = centerXInContent(forPageProgress: clamped)
    let cv = collectionView
    let offsetX = centerX - cv.bounds.width / 2
    let clampedOffset = min(max(range.min, offsetX), range.max)
    isProgrammaticScroll = true
    let offsetChanged = abs(cv.contentOffset.x - clampedOffset) > 0.5
    let actuallyAnimate = animated && offsetChanged
    cv.setContentOffset(CGPoint(x: clampedOffset, y: 0), animated: actuallyAnimate)
    if !actuallyAnimate {
      isProgrammaticScroll = false
      suspendSelectionSyncFromScroll = false
      selectedIndex = Int(clamped.rounded())
      updatePillAndLabels(progress: clamped)
    }
  }

  func setScrollEdgeScrollView(_ scrollView: UIScrollView?) {
    if #available(iOS 26.0, *) {
      (scrollEdgeInteraction as? UIScrollEdgeElementContainerInteraction)?.scrollView = scrollView
    }
  }

  func setShowsInactiveTabs(_ shows: Bool) {
    guard showsInactiveTabs != shows else { return }
    showsInactiveTabs = shows
    UIView.animate(withDuration: 0.2, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
      self.updatePillAndLabels(progress: self.pageProgressTracking)
    }
  }

  /// Content-space X coordinate of the center of the given page progress (0...count-1).
  /// Uses same inset as layout: first cell centered at bounds.width/2 when offset=0.
  private func centerXInContent(forPageProgress progress: CGFloat) -> CGFloat {
    let count = titles.count
    guard count > 0 else { return 0 }
    let widths = titles.map { cellWidth(for: $0) }
    let leftInset = collectionView.bounds.width / 2 - widths[0] / 2
    let spacing: CGFloat = 8
    func centerOfItem(_ i: Int) -> CGFloat {
      var x = leftInset
      for j in 0..<i { x += widths[j] + spacing }
      return x + widths[i] / 2
    }
    let idx = min(Int(progress), count - 1)
    let t = progress - CGFloat(idx)
    if idx >= count - 1 || t <= 0 {
      return centerOfItem(idx)
    }
    let c0 = centerOfItem(idx)
    let c1 = centerOfItem(idx + 1)
    return c0 + t * (c1 - c0)
  }

  private func cellWidth(for title: String) -> CGFloat {
    let font = UIFont.systemFont(ofSize: 14, weight: .bold)
    return (title as NSString).size(withAttributes: [.font: font]).width + 32
  }

  /// Content offset X range: with our insets, 0 = first tab centered, max = last tab centered. Bounce happens past 0 and max.
  private func contentOffsetRangeX() -> (min: CGFloat, max: CGFloat)? {
    let cv = collectionView
    guard titles.count > 0, cv.bounds.width > 0 else { return nil }
    let maxOffset = max(0, cv.contentSize.width - cv.bounds.width)
    return (0, maxOffset)
  }

  /// When user stops scrolling the tab bar, snap to the nearest page so we're never between pages.
  private func snapToNearestPage() {
    guard titles.count > 0 else { return }
    let progress = pageProgressFromContentOffset()
    let clampedProgress = max(0, min(progress, CGFloat(titles.count - 1)))
    let index = Int(round(clampedProgress))
    let roundedIndex = max(0, min(index, titles.count - 1))

    selectedIndex = roundedIndex

    isProgrammaticScroll = true
    suspendSelectionSyncFromScroll = true
    setPageProgress(CGFloat(roundedIndex), animated: true)
    delegate?.tabBar(self, didSelectTabAt: roundedIndex)
    if !isProgrammaticScroll { delegate?.tabBarDidEndScrolling(self) }
  }

  /// Sync the stationary pill's width and every visible label's color to the given page progress.
  /// The pill stays centered in the bar; its width interpolates between the current and next tab's
  /// widths so it appears to morph in place as labels slide beneath it.
  private func updatePillAndLabels(progress: CGFloat) {
    guard !titles.isEmpty, bounds.width > 0 else { return }
    let count = titles.count
    let clamped = max(0, min(progress, CGFloat(count - 1)))

    let widths = titles.map { cellWidth(for: $0) }
    let i = min(Int(clamped), count - 1)
    let t = clamped - CGFloat(i)
    let pillWidth: CGFloat
    if i >= count - 1 || t <= 0 {
      pillWidth = widths[i]
    } else {
      pillWidth = widths[i] + t * (widths[i + 1] - widths[i])
    }

    let height = Self.pillHeight
    pillBackground.bounds = CGRect(x: 0, y: 0, width: pillWidth, height: height)
    pillBackground.center = CGPoint(x: bounds.midX, y: bounds.midY)

    for cell in collectionView.visibleCells {
      guard
        let tabCell = cell as? TabCell,
        let indexPath = collectionView.indexPath(for: cell)
      else { continue }
      let amount = selectedness(forItem: indexPath.item, progress: clamped)
      tabCell.setSelectedness(amount)
      tabCell.alpha = showsInactiveTabs ? 1 : amount
    }
  }

  /// 1.0 when this item is fully centered, 0.0 when it's a full tab away.
  private func selectedness(forItem item: Int, progress: CGFloat) -> CGFloat {
    let distance = abs(CGFloat(item) - progress)
    return max(0, min(1, 1 - distance))
  }

  /// From current contentOffset, compute which page progress is at the visible center.
  /// Uses same left inset as layout.
  private func pageProgressFromContentOffset() -> CGFloat {
    let cv = collectionView
    let centerX = cv.contentOffset.x + cv.bounds.width / 2
    let widths = titles.map { cellWidth(for: $0) }
    guard !widths.isEmpty else { return 0 }
    let leftInset = cv.bounds.width / 2 - widths[0] / 2
    let spacing: CGFloat = 8
    func centerOfItem(_ i: Int) -> CGFloat {
      var x = leftInset
      for j in 0..<i { x += widths[j] + spacing }
      return x + widths[i] / 2
    }
    if centerX <= centerOfItem(0) { return 0 }
    for i in 0..<(widths.count - 1) {
      let c0 = centerOfItem(i)
      let c1 = centerOfItem(i + 1)
      if centerX <= c1 {
        let t = (centerX - c0) / (c1 - c0)
        return CGFloat(i) + max(0, min(1, t))
      }
    }
    return CGFloat(widths.count - 1)
  }
}

// MARK: - UICollectionViewDataSource

extension GameCategoryTabBar: UICollectionViewDataSource {
  func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int)
    -> Int
  {
    titles.count
  }

  func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath)
    -> UICollectionViewCell
  {
    let cell =
      collectionView.dequeueReusableCell(withReuseIdentifier: TabCell.reuseID, for: indexPath)
      as! TabCell
    cell.configure(title: titles[indexPath.item])
    let progress = pageProgressFromContentOffset()
    let amount = selectedness(forItem: indexPath.item, progress: progress)
    cell.setSelectedness(amount)
    cell.alpha = showsInactiveTabs ? 1 : amount
    return cell
  }
}

// MARK: - UICollectionViewDelegate (and UIScrollViewDelegate for the collection view)

extension GameCategoryTabBar: UICollectionViewDelegate {
  func scrollViewDidScroll(_ scrollView: UIScrollView) {
    guard scrollView === collectionView else { return }
    let progress = pageProgressFromContentOffset()
    let clampedProgress = max(0, min(progress, CGFloat(titles.count - 1)))
    pageProgressTracking = clampedProgress

    // Continuously drive pill width and label colors so the pill appears stationary at center
    // while text labels slide horizontally beneath it.
    updatePillAndLabels(progress: clampedProgress)

    let newIndex = Int(round(clampedProgress))
    let clamped = max(0, min(newIndex, titles.count - 1))
    if !suspendSelectionSyncFromScroll, clamped != selectedIndex {
      selectedIndex = clamped
    }
    if !isProgrammaticScroll {
      delegate?.tabBar(self, didScrollToPageProgress: clampedProgress)
    }
  }

  func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
    if scrollView === collectionView {
      isProgrammaticScroll = false
      suspendSelectionSyncFromScroll = false
      setShowsInactiveTabs(true)
    }
  }

  func scrollViewWillEndDragging(_ scrollView: UIScrollView, withVelocity velocity: CGPoint,
    targetContentOffset: UnsafeMutablePointer<CGPoint>) {
    guard scrollView === collectionView else { return }
    let projectedCenter = targetContentOffset.pointee.x + collectionView.bounds.width / 2
    let nearest = titles.indices.min {
      abs(centerXInContent(forPageProgress: CGFloat($0)) - projectedCenter)
        < abs(centerXInContent(forPageProgress: CGFloat($1)) - projectedCenter)
    }
    if let nearest {
      targetContentOffset.pointee.x = centerXInContent(forPageProgress: CGFloat(nearest)) - collectionView.bounds.width / 2
    }
  }

  func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
    if scrollView === collectionView, !decelerate {
      snapToNearestPage()
    }
  }

  func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
    if scrollView === collectionView {
      snapToNearestPage()
    }
  }

  func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
    if scrollView === collectionView {
      isProgrammaticScroll = false
      suspendSelectionSyncFromScroll = false
      delegate?.tabBarDidEndScrolling(self)
    }
  }

  func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
    guard indexPath.item != selectedIndex else { return }
    setShowsInactiveTabs(true)
    selectedIndex = indexPath.item
    pageProgressTracking = CGFloat(indexPath.item)

    HapticsHelper.lightHaptic()

    // Prevent scrollViewDidScroll from reporting progress during this animation (avoids fight
    // with page view). The animated scroll itself drives pill width and label color updates.
    isProgrammaticScroll = true
    suspendSelectionSyncFromScroll = true
    collectionView.scrollToItem(
      at: indexPath,
      at: .centeredHorizontally,
      animated: true
    )

    delegate?.tabBar(self, didSelectTabAt: indexPath.item)
  }
}

// MARK: - UICollectionViewDelegateFlowLayout

extension GameCategoryTabBar: UICollectionViewDelegateFlowLayout {
  func collectionView(
    _ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
    sizeForItemAt indexPath: IndexPath
  ) -> CGSize {
    let title = titles[indexPath.item]
    let font = UIFont.systemFont(ofSize: 14, weight: .bold)
    let textWidth = (title as NSString).size(withAttributes: [.font: font]).width
    return CGSize(width: textWidth + 32, height: 36)
  }

  func collectionView(
    _ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
    insetForSectionAt section: Int
  ) -> UIEdgeInsets {
    // So that at contentOffset.x = 0 the first tab is centered, and at contentOffset.x = max the last tab is centered.
    // That gives a fixed scroll range with native bounce at both ends.
    guard !titles.isEmpty, collectionView.bounds.width > 0 else {
      return UIEdgeInsets(top: 4, left: 0, bottom: 4, right: 0)
    }
    let w0 = cellWidth(for: titles[0])
    let wLast = cellWidth(for: titles[titles.count - 1])
    let half = collectionView.bounds.width / 2
    let leftInset = half - w0 / 2
    let rightInset = half - wLast / 2
    return UIEdgeInsets(top: 4, left: leftInset, bottom: 4, right: rightInset)
  }
}

// MARK: - Flow layout

/// Insets depend on collection-view width. Invalidate when that width changes so the
/// selected tab stays centered on the stationary pill after a window resize.
private final class WidthSensitiveFlowLayout: UICollectionViewFlowLayout {
  override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
    collectionView?.bounds.width != newBounds.width
  }

  override func invalidationContext(
    forBoundsChange newBounds: CGRect
  ) -> UICollectionViewLayoutInvalidationContext {
    let context = super.invalidationContext(forBoundsChange: newBounds)
    if let flowContext = context as? UICollectionViewFlowLayoutInvalidationContext {
      flowContext.invalidateFlowLayoutDelegateMetrics = true
    }
    return context
  }
}

// MARK: - Tab Cell

private class TabCell: UICollectionViewCell {
  static let reuseID = "GameCategoryTabCell"

  private let titleLabel: UILabel = {
    let label = UILabel()
    label.translatesAutoresizingMaskIntoConstraints = false
    label.font = .systemFont(ofSize: 14, weight: .bold)
    label.textAlignment = .center
    return label
  }()

  override init(frame: CGRect) {
    super.init(frame: frame)
    backgroundColor = .clear
    contentView.backgroundColor = .clear
    contentView.addSubview(titleLabel)
    NSLayoutConstraint.activate([
      titleLabel.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
      titleLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
    ])
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func configure(title: String) {
    titleLabel.text = title
    isAccessibilityElement = true
    accessibilityLabel = title
  }

  /// `amount` is 1.0 when this cell is fully centered (and so sits inside the stationary pill),
  /// fading to 0.0 as the cell scrolls a full tab-width away from center.
  func setSelectedness(_ amount: CGFloat) {
    let clamped = max(0, min(1, amount))
    titleLabel.font = .systemFont(ofSize: 14, weight: UIFont.Weight(
      rawValue: UIFont.Weight.regular.rawValue
        + (UIFont.Weight.bold.rawValue - UIFont.Weight.regular.rawValue) * clamped))
    accessibilityTraits = clamped >= 0.5 ? [.button, .selected] : [.button]
    titleLabel.textColor = TabCell.blend(
      from: .secondaryLabel,
      to: .label,
      t: clamped
    )
  }

  private static func blend(from a: UIColor, to b: UIColor, t: CGFloat) -> UIColor {
    return UIColor { traits in
      var ar: CGFloat = 0, ag: CGFloat = 0, ab: CGFloat = 0, aa: CGFloat = 0
      var br: CGFloat = 0, bg: CGFloat = 0, bb: CGFloat = 0, ba: CGFloat = 0
      a.resolvedColor(with: traits).getRed(&ar, green: &ag, blue: &ab, alpha: &aa)
      b.resolvedColor(with: traits).getRed(&br, green: &bg, blue: &bb, alpha: &ba)
      return UIColor(
        red: ar + (br - ar) * t,
        green: ag + (bg - ag) * t,
        blue: ab + (bb - ab) * t,
        alpha: aa + (ba - aa) * t
      )
    }
  }
}
