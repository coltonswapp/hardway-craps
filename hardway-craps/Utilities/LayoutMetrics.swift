//
//  LayoutMetrics.swift
//  hardway-craps
//
//  Gameplay layout selection and shared control metrics.
//

import UIKit

// MARK: - Layout Mode

enum LayoutMode: Int {
  case compact = 0
  case regularTall = 1
  case regularWide = 2
  case compactWide = 3

  /// The 2×2 bonus grid needs at least this much width. Narrower windows
  /// (including a 674pt Split View pane) fall back to the single-column layout.
  private static let tallGridWidthEnter: CGFloat = 768
  private static let tallGridWidthExit: CGFloat = 740
  /// The grid sits above the full game column, so it also needs iPad-portrait-class
  /// height. A ~840pt Stage Manager window is wide enough but crushes the pass
  /// line row; anything shorter than this stays single-column with paging.
  private static let tallGridHeightEnter: CGFloat = 1000
  private static let tallGridHeightExit: CGFloat = 960
  // The sidebar needs room for four groups and the table needs room for six points.
  private static let splitHeightEnter: CGFloat = 720
  private static let splitHeightExit: CGFloat = 690
  private static let splitWidthEnter: CGFloat = 1024
  private static let splitWidthExit: CGFloat = 1000
  private static let wideAspectEnter: CGFloat = 1.12
  private static let wideAspectExit: CGFloat = 0.90

  /// Size classes select the layout family. Bounds keep expanded layouts usable
  /// when the window resizes without a trait change.
  static func resolve(
    size: CGSize,
    horizontal: UIUserInterfaceSizeClass = .regular,
    vertical: UIUserInterfaceSizeClass = .regular,
    current: LayoutMode? = nil
  ) -> LayoutMode {
    if size.width >= 640, size.height >= 300, size.height < 690,
      size.width / size.height >= 1.4 { return .compactWide }
    guard horizontal == .regular, vertical == .regular else { return .compact }
    guard size.width > 1, size.height > 1 else {
      return current ?? .compact
    }

    let aspect = size.width / size.height

    let wantsSplit: Bool
    switch current {
    case .regularWide:
      wantsSplit =
        size.width >= splitWidthExit && size.height >= splitHeightExit && aspect > wideAspectExit
    default:
      wantsSplit =
        size.width >= splitWidthEnter && size.height >= splitHeightEnter && aspect >= wideAspectEnter
    }
    if wantsSplit {
      return .regularWide
    }

    let wantsGrid: Bool
    switch current {
    case .regularTall:
      wantsGrid =
        size.width >= tallGridWidthExit && size.height >= tallGridHeightExit && aspect < wideAspectEnter
    default:
      wantsGrid =
        size.width >= tallGridWidthEnter && size.height >= tallGridHeightEnter && aspect < wideAspectEnter
    }
    if wantsGrid {
      return .regularTall
    }

    return .compact
  }
}

// MARK: - Width Class

/// Which set of control metrics (fonts, chips, control heights) a window gets.
/// Resolved from width with hysteresis; propagated to every view as a trait.
enum LayoutWidthClass: Int {
  case unspecified = 0
  case compact = 1
  case regular = 2
}

/// Custom trait carrying `LayoutWidthClass` down the view hierarchy. The window
/// sets it from its own bounds in `layoutSubviews`, so every descendant sees the
/// same answer and gets a trait-change callback whenever the window crosses a
/// threshold — including pure bounds resizes that never flip the size class.
struct LayoutWidthClassTrait: UITraitDefinition {
  static let defaultValue: LayoutWidthClass = .unspecified
  static let affectsColorAppearance = false
  static let name = "Layout Width Class"
  static let identifier = "com.hardway.layoutWidthClass"
}

extension UITraitCollection {
  var layoutWidthClass: LayoutWidthClass { self[LayoutWidthClassTrait.self] }
}

extension UIMutableTraits {
  var layoutWidthClass: LayoutWidthClass {
    get { self[LayoutWidthClassTrait.self] }
    set { self[LayoutWidthClassTrait.self] = newValue }
  }
}

/// Allows a gameplay layout to retain compact labels at intermediate widths.
struct CompactBetLabelsTrait: UITraitDefinition {
  static let defaultValue = false
}

// MARK: - Layout Metrics

struct LayoutMetrics {
  /// Scale up shared fonts and chips at this width.
  static let regularWidthEnter: CGFloat = 700
  /// Drop back to compact metrics below this width. The gap avoids flapping
  /// while a window is dragged around the threshold.
  static let regularWidthExit: CGFloat = 680

  let usesRegularMetrics: Bool
  var usesCompactBetLabels = false

  /// Width-driven. Pass the window width (or the widest ancestor width you have).
  /// `current` enables hysteresis; a width of zero keeps `current` or falls back
  /// to compact.
  init(availableWidth: CGFloat, current: LayoutWidthClass? = nil) {
    let widthClass = LayoutMetrics.widthClass(forWidth: availableWidth, current: current)
    usesRegularMetrics = widthClass == .regular
  }

  init(widthClass: LayoutWidthClass) {
    usesRegularMetrics = widthClass == .regular
  }

  init(usesRegularMetrics: Bool) {
    self.usesRegularMetrics = usesRegularMetrics
  }

  /// Compact/regular from width, with hysteresis when `current` is known.
  static func widthClass(forWidth width: CGFloat, current: LayoutWidthClass? = nil)
    -> LayoutWidthClass
  {
    guard width > 1 else {
      if let current, current != .unspecified { return current }
      return .compact
    }
    switch current {
    case .regular?:
      return width >= regularWidthExit ? .regular : .compact
    default:
      return width >= regularWidthEnter ? .regular : .compact
    }
  }

  /// Metrics for code with no view in hand (e.g. a factory building a chip before
  /// it is added anywhere). Uses the foreground window's width; never the idiom.
  static var forActiveWindow: LayoutMetrics {
    if let window = UIWindow.activeAppWindow {
      let traitClass = window.traitCollection.layoutWidthClass
      if traitClass != .unspecified {
        return LayoutMetrics(widthClass: traitClass)
      }
      return LayoutMetrics(availableWidth: window.bounds.width)
    }
    return LayoutMetrics(availableWidth: 0)
  }

  // MARK: Fonts

  private var usesRegularBetLabels: Bool { usesRegularMetrics && !usesCompactBetLabels }

  var titleFontSize: CGFloat { usesRegularBetLabels ? 22.5 : 18 }
  var triZoneTitleFontSize: CGFloat { usesRegularBetLabels ? 22.5 : 16 }
  var smallControlFontSize: CGFloat { usesRegularBetLabels ? 15 : 13 }
  var pointNumberFontSize: CGFloat { usesRegularBetLabels ? 34 : 24 }
  var pointOddsFontSize: CGFloat { usesRegularBetLabels ? 18 : 12 }
  var pointZoneLabelFontSize: CGFloat { usesRegularBetLabels ? 13 : 9 }
  var smallChipFontSize: CGFloat { 12 * chipScale }

  // MARK: Control heights

  var plainControlHeight: CGFloat { usesRegularMetrics ? 65 : 55 }
  var stackedControlHeight: CGFloat { usesRegularMetrics ? 78 : 58 }
  var dieSize: CGFloat { usesRegularMetrics ? 35 : 32 }
  var pointNumberTopSpacing: CGFloat { usesRegularMetrics ? 8 : 4 }

  // MARK: Chips

  var chipScale: CGFloat { usesRegularMetrics ? 1.25 : 1.0 }
  var chipSize: CGFloat { usesRegularMetrics ? 66 : 60 }
  var smallChipSize: CGFloat { 30 * chipScale }
  var chipOverlapFraction: CGFloat { usesRegularMetrics ? (14.0 / 66.0) : (22.0 / 60.0) }
  var chipBarHeight: CGFloat { usesRegularMetrics ? chipSize + 13 : 60 }
  var chipStrokeWidth: CGFloat { usesRegularMetrics ? 4.8 : 4.2 }
  var chipDashLength: CGFloat { usesRegularMetrics ? 9 : 8 }
  var smallChipShadowRadius: CGFloat { 5 * chipScale }
  var smallChipShadowOffset: CGFloat { 3 * chipScale }

  func chipLabelFontSize(forChipSize size: CGFloat) -> CGFloat {
    usesRegularMetrics ? size * (18 / 66) : size * (14 / 60)
  }

  // MARK: Other

  var puckSize: CGFloat { usesRegularMetrics ? 50 : 40 }
  var tipMaxWidth: CGFloat? { usesRegularMetrics ? 300 : nil }
  var skipsTitleShiftAnimation: Bool { usesRegularMetrics }
  var skipsContentShift: Bool { usesRegularMetrics }
}

// MARK: - Window

/// App window that publishes `LayoutWidthClassTrait` from its own bounds.
/// Any window resize — Split View, Stage Manager, Device Hub free-resize,
/// iPhone Mirroring, a foldable opening or closing — lands here, so descendants
/// re-apply metrics without anyone polling `viewDidLayoutSubviews`.
final class LayoutMetricsWindow: UIWindow {

  override func layoutSubviews() {
    updateLayoutWidthClass()
    super.layoutSubviews()
  }

  private func updateLayoutWidthClass() {
    let current: LayoutWidthClass =
      traitOverrides.contains(LayoutWidthClassTrait.self) ? traitOverrides.layoutWidthClass : .unspecified
    let resolved = LayoutMetrics.widthClass(
      forWidth: bounds.width,
      current: current == .unspecified ? nil : current)
    if resolved != current {
      traitOverrides.layoutWidthClass = resolved
    }
  }
}

extension UIWindow {
  /// The key window of a foreground scene, if any. Used only as a last-resort
  /// width source for views that aren't in a window yet.
  static var activeAppWindow: UIWindow? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let ordered = scenes.sorted { lhs, rhs in
      lhs.activationState.rawValue < rhs.activationState.rawValue
    }
    for scene in ordered {
      if let key = scene.keyWindow { return key }
    }
    return ordered.first?.windows.first
  }
}

// MARK: - View helpers

extension UIView {
  /// Metrics for this view. Prefers the window-published trait (already
  /// hysteresis-filtered); falls back to window width, then the active app window.
  var layoutMetrics: LayoutMetrics {
    let traitClass = traitCollection.layoutWidthClass
    var metrics: LayoutMetrics
    if traitClass != .unspecified {
      metrics = LayoutMetrics(widthClass: traitClass)
    } else if let window {
      metrics = LayoutMetrics(availableWidth: window.bounds.width)
    } else {
      metrics = LayoutMetrics.forActiveWindow
    }
    metrics.usesCompactBetLabels = traitCollection[CompactBetLabelsTrait.self]
    return metrics
  }

  /// Applies metrics immediately and when the width class or label sizing changes.
  func registerForLayoutMetricsChanges(_ handler: @escaping (LayoutMetrics) -> Void) {
    handler(layoutMetrics)
    registerForTraitChanges([LayoutWidthClassTrait.self, CompactBetLabelsTrait.self]) { (view: UIView, _) in
      handler(view.layoutMetrics)
    }
  }

  /// Scale for backing layers. Prefer over `UIScreen.main.scale`, which is
  /// deprecated and wrong for a window on a secondary display or in Mirroring.
  var effectiveDisplayScale: CGFloat {
    let traitScale = traitCollection.displayScale
    if traitScale > 0 { return traitScale }
    if let scale = window?.screen.scale, scale > 0 { return scale }
    return UITraitCollection.current.displayScale > 0 ? UITraitCollection.current.displayScale : 2
  }
}

extension UIViewController {
  var layoutMetrics: LayoutMetrics {
    let traitClass = traitCollection.layoutWidthClass
    if traitClass != .unspecified {
      return LayoutMetrics(widthClass: traitClass)
    }
    let width = view.window?.bounds.width ?? view.bounds.width
    if width > 1 {
      return LayoutMetrics(availableWidth: width)
    }
    return LayoutMetrics.forActiveWindow
  }
}
