import UIKit
import XCTest

@testable import hardway_craps

/// Covers size-class layout selection and the shared width-driven control metrics.
final class LayoutMetricsTests: XCTestCase {

  // MARK: - Width class

  func testWidthClassUsesWidthNotSizeClass() {
    // 674pt Split View pane reports a regular size class but stays compact here.
    XCTAssertEqual(LayoutMetrics.widthClass(forWidth: 674), .compact)
    XCTAssertFalse(LayoutMetrics(availableWidth: 674).usesRegularMetrics)

    // Phone-class widths, whatever the host.
    for width: CGFloat in [320, 375, 393, 402, 430, 440] {
      XCTAssertEqual(LayoutMetrics.widthClass(forWidth: width), .compact, "width \(width)")
    }
    // Wide enough for the regular metrics.
    for width: CGFloat in [700, 744, 768, 820, 834, 1024, 1194, 1366] {
      XCTAssertEqual(LayoutMetrics.widthClass(forWidth: width), .regular, "width \(width)")
    }
  }

  func testWidthClassHysteresisAroundThreshold() {
    // Dragging up: nothing until 700.
    XCTAssertEqual(LayoutMetrics.widthClass(forWidth: 699, current: .compact), .compact)
    XCTAssertEqual(LayoutMetrics.widthClass(forWidth: 700, current: .compact), .regular)
    // Dragging back down: stays regular through the 680–700 band, drops below 680.
    XCTAssertEqual(LayoutMetrics.widthClass(forWidth: 690, current: .regular), .regular)
    XCTAssertEqual(LayoutMetrics.widthClass(forWidth: 680, current: .regular), .regular)
    XCTAssertEqual(LayoutMetrics.widthClass(forWidth: 679, current: .regular), .compact)
    // Without a current value the band resolves compact (enter threshold).
    XCTAssertEqual(LayoutMetrics.widthClass(forWidth: 690), .compact)
  }

  func testWidthClassZeroWidthKeepsCurrent() {
    XCTAssertEqual(LayoutMetrics.widthClass(forWidth: 0, current: .regular), .regular)
    XCTAssertEqual(LayoutMetrics.widthClass(forWidth: 0, current: .compact), .compact)
    XCTAssertEqual(LayoutMetrics.widthClass(forWidth: 0, current: .unspecified), .compact)
    XCTAssertEqual(LayoutMetrics.widthClass(forWidth: 0), .compact)
  }

  // MARK: - Layout mode

  func testPhoneAndNarrowPanesAreCompact() {
    let sizes: [CGSize] = [
      CGSize(width: 393, height: 852),  // iPhone portrait
      CGSize(width: 320, height: 1133),  // iPad Split View 1/3
      CGSize(width: 507, height: 1133),  // iPad Split View 1/2
      CGSize(width: 674, height: 1133),  // iPad Split View 2/3 (regular size class)
      CGSize(width: 744, height: 1133),  // iPad mini portrait: too narrow for 2x2
      CGSize(width: 875, height: 840),  // Stage Manager window: wide enough, too short for the grid
    ]
    for size in sizes {
      XCTAssertEqual(LayoutMode.resolve(size: size), .compact, "\(size)")
    }
  }

  func testShrinkingExpandedLayoutsToHalfScreenUsesPager() {
    let sizes = [
      CGSize(width: 507, height: 768),
      CGSize(width: 590, height: 820),
      CGSize(width: 674, height: 1024),
    ]
    for size in sizes {
      for previous in [LayoutMode.regularWide, .regularTall] {
        XCTAssertEqual(
          LayoutMode.resolve(size: size, horizontal: .regular, current: previous),
          .compact, "\(size), previous \(previous)")
      }
      XCTAssertEqual(LayoutMetrics.widthClass(forWidth: size.width, current: .regular), .compact)
    }
  }

  func testCompactSizeClassKeepsPagerAtExpandedDimensions() {
    let landscape = CGSize(width: 1180, height: 820)
    XCTAssertEqual(LayoutMode.resolve(size: landscape, horizontal: .compact), .compact)
    XCTAssertEqual(LayoutMode.resolve(size: landscape, vertical: .compact), .compact)
    XCTAssertEqual(LayoutMode.resolve(size: landscape, current: .regularWide), .regularWide)
    XCTAssertEqual(
      LayoutMode.resolve(size: landscape, horizontal: .compact, current: .regularWide), .compact)
    XCTAssertEqual(LayoutMode.resolve(size: CGSize(width: 1000, height: 800)), .compact)
  }

  func testWideWindowsSplit() {
    let sizes: [CGSize] = [
      CGSize(width: 1024, height: 768),
      CGSize(width: 1194, height: 834),
      CGSize(width: 1366, height: 1024),
      CGSize(width: 1133, height: 744),  // iPad mini landscape
      CGSize(width: 1180, height: 820),  // Landscape design study
    ]
    for size in sizes {
      XCTAssertEqual(LayoutMode.resolve(size: size), .regularWide, "\(size)")
    }
  }

  func testTallWideWindowsUseGrid() {
    let sizes: [CGSize] = [
      CGSize(width: 768, height: 1024),
      CGSize(width: 820, height: 1180),
      CGSize(width: 834, height: 1194),
      CGSize(width: 1024, height: 1366),
    ]
    for size in sizes {
      XCTAssertEqual(LayoutMode.resolve(size: size), .regularTall, "\(size)")
    }
  }

  func testGridBreakpointIsAboutWidthNotDevice() {
    // Same height, only width changes: 767 is a column, 768 is a grid.
    XCTAssertEqual(LayoutMode.resolve(size: CGSize(width: 767, height: 1024)), .compact)
    XCTAssertEqual(LayoutMode.resolve(size: CGSize(width: 768, height: 1024)), .regularTall)
    // Height matters as much as width: same width, shorter window, single column.
    XCTAssertEqual(LayoutMode.resolve(size: CGSize(width: 834, height: 999)), .compact)
    XCTAssertEqual(LayoutMode.resolve(size: CGSize(width: 834, height: 1000)), .regularTall)
    XCTAssertEqual(
      LayoutMode.resolve(size: CGSize(width: 834, height: 970), current: .regularTall),
      .regularTall)
    XCTAssertEqual(
      LayoutMode.resolve(size: CGSize(width: 834, height: 950), current: .regularTall),
      .compact)
    // Leaving the grid has slack down to 740.
    XCTAssertEqual(
      LayoutMode.resolve(size: CGSize(width: 745, height: 1024), current: .regularTall),
      .regularTall)
    XCTAssertEqual(
      LayoutMode.resolve(size: CGSize(width: 739, height: 1024), current: .regularTall),
      .compact)
  }

  func testSplitHysteresisAcrossAspect() {
    // Near-square windows need aspect >= 1.12 to enter the split; tall enough ones take the grid.
    let square = CGSize(width: 1020, height: 1010)
    XCTAssertEqual(LayoutMode.resolve(size: square), .regularTall)
    // ...but once split, they stay split until aspect drops under 0.90.
    XCTAssertEqual(LayoutMode.resolve(size: square, current: .regularWide), .regularWide)
    XCTAssertEqual(
      LayoutMode.resolve(size: CGSize(width: 850, height: 1000), current: .regularWide),
      .regularTall)
    // A window that never reached the 768 grid threshold drops straight to compact.
    XCTAssertEqual(
      LayoutMode.resolve(size: CGSize(width: 760, height: 900), current: .regularWide),
      .compact)
  }

  func testFoldableWidths() {
    // Outer display: phone-like.
    XCTAssertEqual(LayoutMode.resolve(size: CGSize(width: 402, height: 874)), .compact)
    XCTAssertEqual(LayoutMetrics.widthClass(forWidth: 402), .compact)
    // Inner display: wide enough for regular metrics, but too short for the grid and
    // too square for the split, so it keeps the single column.
    XCTAssertEqual(LayoutMode.resolve(size: CGSize(width: 780, height: 840)), .compact)
    XCTAssertEqual(LayoutMetrics.widthClass(forWidth: 780), .regular)
    // Half-fold: the top half of the inner display is too short for either multi-column mode.
    XCTAssertEqual(LayoutMode.resolve(size: CGSize(width: 780, height: 420)), .compactWide)
    XCTAssertEqual(LayoutMode.resolve(size: CGSize(width: 1100, height: 620)), .compactWide)
  }

  func testShortLandscapeWindowsUsePagedSidebar() {
    for size in [CGSize(width: 667, height: 375), CGSize(width: 852, height: 393),
                 CGSize(width: 956, height: 440)] {
      XCTAssertEqual(LayoutMode.resolve(size: size, horizontal: .compact, vertical: .compact), .compactWide)
      XCTAssertEqual(LayoutMode.resolve(size: size, current: .compact), .compactWide)
      XCTAssertEqual(LayoutMode.resolve(size: CGSize(width: size.height, height: size.width), current: .compactWide), .compact)
    }
    XCTAssertEqual(LayoutMode.resolve(size: CGSize(width: 600, height: 375)), .compact)
  }

  func testZeroSizeKeepsCurrentMode() {
    XCTAssertEqual(LayoutMode.resolve(size: .zero, current: .regularWide), .regularWide)
    XCTAssertEqual(LayoutMode.resolve(size: .zero), .compact)
  }

  // MARK: - Trait propagation

  @MainActor
  func testWindowPublishesWidthClassTraitAndUpdatesOnResize() {
    let window = LayoutMetricsWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
    let child = UIView()
    window.addSubview(child)
    window.layoutIfNeeded()

    XCTAssertEqual(window.traitCollection.layoutWidthClass, .compact)
    XCTAssertEqual(child.traitCollection.layoutWidthClass, .compact)
    XCTAssertFalse(child.layoutMetrics.usesRegularMetrics)

    // Pure bounds resize: no size-class change is involved, the trait still flips.
    window.frame = CGRect(x: 0, y: 0, width: 1024, height: 768)
    window.layoutIfNeeded()
    XCTAssertEqual(child.traitCollection.layoutWidthClass, .regular)
    XCTAssertTrue(child.layoutMetrics.usesRegularMetrics)

    // Hysteresis holds through the band on the way back down.
    window.frame = CGRect(x: 0, y: 0, width: 690, height: 768)
    window.layoutIfNeeded()
    XCTAssertEqual(child.traitCollection.layoutWidthClass, .regular)

    window.frame = CGRect(x: 0, y: 0, width: 674, height: 768)
    window.layoutIfNeeded()
    XCTAssertEqual(child.traitCollection.layoutWidthClass, .compact)
  }

  @MainActor
  func testRegisterForLayoutMetricsChangesFiresOnBoundsResize() {
    let window = LayoutMetricsWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
    let child = UIView()
    window.addSubview(child)
    window.layoutIfNeeded()

    var seen: [Bool] = []
    child.registerForLayoutMetricsChanges { seen.append($0.usesRegularMetrics) }
    XCTAssertEqual(seen, [false])

    window.frame = CGRect(x: 0, y: 0, width: 834, height: 1194)
    window.layoutIfNeeded()
    XCTAssertEqual(seen.last, true)
    XCTAssertEqual(seen.count, 2)
  }
}
