//
//  CrapsGameplayViewController+Layout.swift
//  hardway-craps
//
//  Created for iPad layout adaptation
//

import UIKit

enum CrapsControlOutline {
  static func apply(to view: UIView) {
    view.layer.borderWidth = 1
    view.layer.borderColor = HardwayColors.controlBorder.resolvedColor(with: view.traitCollection).cgColor
    if let control = view as? PlainControl {
      control.usesThemeAppearance = true
      control.refreshThemeAppearance()
    }
    (view as? ComeBetControl)?.refreshThemeAppearance()
    view.registerForTraitChanges([UITraitUserInterfaceStyle.self, GameThemeRevision.self]) { (view: UIView, _: UITraitCollection) in
      view.layer.borderColor = HardwayColors.controlBorder.resolvedColor(with: view.traitCollection).cgColor
      (view as? PlainControl)?.refreshThemeAppearance()
      (view as? ComeBetControl)?.refreshThemeAppearance()
    }
  }
}

// MARK: - Layout Extension

extension CrapsGameplayViewController {

  // MARK: - Layout Mode Detection

  var currentLayoutMode: LayoutMode {
    layoutMode(for: view.bounds.size)
  }

  func layoutMode(for size: CGSize) -> LayoutMode {
    LayoutMode.resolve(
      size: size,
      horizontal: traitCollection.horizontalSizeClass,
      vertical: traitCollection.verticalSizeClass,
      current: previousLayoutMode)
  }

  private var isApplyingLayout: Bool {
    get { objc_getAssociatedObject(self, &AssociatedKeys.isApplyingLayout) as? Bool ?? false }
    set {
      objc_setAssociatedObject(
        self, &AssociatedKeys.isApplyingLayout, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
  }

  /// Switch at layout breakpoints during live resizing as well as rotation.
  func applyLayoutIfModeChanged() {
    guard !isApplyingLayout else { return }
    let mode = currentLayoutMode
    guard mode != previousLayoutMode else { return }
    applyLayout(for: mode)
  }

  // MARK: - Persistent Container Views (created once, reused across rotations)

  /// Left container for iPad landscape (holds gameContainerView)
  private var landscapeLeftContainer: UIView {
    if let existing = objc_getAssociatedObject(self, &AssociatedKeys.landscapeLeftContainer)
      as? UIView
    {
      return existing
    }
    let container = UIView()
    container.translatesAutoresizingMaskIntoConstraints = false
    objc_setAssociatedObject(
      self, &AssociatedKeys.landscapeLeftContainer, container, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    return container
  }

  /// Right container for iPad landscape (bonus bets)
  private var landscapeRightContainer: UIView {
    if let existing = objc_getAssociatedObject(self, &AssociatedKeys.landscapeRightContainer)
      as? UIView
    {
      return existing
    }
    let container = UIView()
    container.translatesAutoresizingMaskIntoConstraints = false
    objc_setAssociatedObject(
      self, &AssociatedKeys.landscapeRightContainer, container, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    return container
  }

  // MARK: - Constraint Storage (cached safely since containers persist)

  private var compactConstraints: [NSLayoutConstraint] {
    get {
      objc_getAssociatedObject(self, &AssociatedKeys.compactConstraints) as? [NSLayoutConstraint]
        ?? []
    }
    set {
      objc_setAssociatedObject(
        self, &AssociatedKeys.compactConstraints, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
  }

  private var regularTallConstraints: [NSLayoutConstraint] {
    get {
      objc_getAssociatedObject(self, &AssociatedKeys.regularTallConstraints)
        as? [NSLayoutConstraint] ?? []
    }
    set {
      objc_setAssociatedObject(
        self, &AssociatedKeys.regularTallConstraints, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
  }

  private var regularWideConstraints: [NSLayoutConstraint] {
    get {
      objc_getAssociatedObject(self, &AssociatedKeys.regularWideConstraints)
        as? [NSLayoutConstraint] ?? []
    }
    set {
      objc_setAssociatedObject(
        self, &AssociatedKeys.regularWideConstraints, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC
      )
    }
  }

  private var currentActiveConstraints: [NSLayoutConstraint] {
    get {
      objc_getAssociatedObject(self, &AssociatedKeys.currentActiveConstraints)
        as? [NSLayoutConstraint] ?? []
    }
    set {
      objc_setAssociatedObject(
        self, &AssociatedKeys.currentActiveConstraints, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC
      )
    }
  }

  private var previousLayoutMode: LayoutMode? {
    get {
      if let rawValue = objc_getAssociatedObject(self, &AssociatedKeys.previousLayoutMode) as? Int {
        return LayoutMode(rawValue: rawValue)
      }
      return nil
    }
    set {
      objc_setAssociatedObject(
        self, &AssociatedKeys.previousLayoutMode, newValue?.rawValue,
        .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
  }

  private var splitContainersCreated: Bool {
    get { objc_getAssociatedObject(self, &AssociatedKeys.splitContainersCreated) as? Bool ?? false }
    set {
      objc_setAssociatedObject(
        self, &AssociatedKeys.splitContainersCreated, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
  }

  // MARK: - One-time Split Container Setup

  /// Creates persistent left/right containers for regular-wide layout. Called once.
  private func ensureSplitContainersExist() {
    guard !splitContainersCreated else { return }
    splitContainersCreated = true

    view.addSubview(landscapeLeftContainer)
    view.addSubview(landscapeRightContainer)

    let divider = GameTableDivider(darkColor: .separator, axis: .vertical)
    landscapeRightContainer.addSubview(divider)
    NSLayoutConstraint.activate([
      divider.leadingAnchor.constraint(equalTo: landscapeRightContainer.leadingAnchor),
      divider.topAnchor.constraint(equalTo: landscapeRightContainer.topAnchor),
      divider.bottomAnchor.constraint(equalTo: landscapeRightContainer.bottomAnchor),
    ])

    landscapeLeftContainer.isHidden = true
    landscapeRightContainer.isHidden = true
  }

  // MARK: - Apply Layout

  func applyLayout(for mode: LayoutMode) {
    guard !isApplyingLayout else { return }
    isApplyingLayout = true
    defer { isApplyingLayout = false }

    ensureSplitContainersExist()

    // Deactivate current constraints
    NSLayoutConstraint.deactivate(currentActiveConstraints)
    currentActiveConstraints = []

    // Show/hide containers based on mode BEFORE reparenting and constraining
    landscapeLeftContainer.isHidden = (mode != .regularWide && mode != .compactWide)
    landscapeRightContainer.isHidden = (mode != .regularWide && mode != .compactWide)

    if mode == .compactWide {
      view.traitOverrides.layoutWidthClass = .compact
    } else {
      view.traitOverrides.remove(LayoutWidthClassTrait.self)
    }

    chipSelector.maximumChipSize = mode == .compactWide ? 44 : nil

    prepareGameControls(for: mode, sidebar: landscapeRightContainer)

    // Move controls to correct parents for the new mode
    reparentControls(for: mode)

    // Configure scroll view direction and page control visibility
    configureScrollViewForMode(mode)

    // Build constraints — compact can be cached since it's stable;
    // regular constraints are rebuilt each time because rebuildBetViews
    // dynamically restructures the view hierarchy.
    var newConstraints: [NSLayoutConstraint] = []

    switch mode {
    case .compact:
      if compactConstraints.isEmpty {
        compactConstraints = buildCompactConstraints()
      }
      newConstraints = compactConstraints

    case .regularTall:
      regularTallConstraints = buildRegularTallConstraints()
      newConstraints = regularTallConstraints

    case .compactWide:
      newConstraints = buildPhoneLandscapeConstraints()

    case .regularWide:
      regularWideConstraints = buildRegularWideConstraints()
      newConstraints = regularWideConstraints
    }

    // Update control heights & spacing inside gameContainerView for this mode
    updateGameContainerHeights(for: mode)

    // Tighter spacing between balance and chip selector on regular-wide (less vertical room)
    let balanceChipSpacing: CGFloat = (mode == .regularWide || mode == .compactWide) ? 2 : 4
    bottomBar.setBalanceChipSpacing(balanceChipSpacing)

    print("🎯 applyLayout(\(mode)): Activating \(newConstraints.count) constraints")
    NSLayoutConstraint.activate(newConstraints)
    currentActiveConstraints = newConstraints

    // Adjust z-order for the layout mode
    updateZOrder(for: mode)

    // Record the mode before layoutIfNeeded so a re-entrant viewDidLayoutSubviews
    // does not start a second applyLayout (that crashes constraint activation).
    let layoutModeChanged = previousLayoutMode != mode
    previousLayoutMode = mode
    view.traitOverrides[CompactBetLabelsTrait.self] = (mode == .compact || mode == .compactWide)

    if layoutModeChanged {
      rebuildBetViews(for: mode)
    }

  }

  // MARK: - Z-Order Management

  /// Adjusts the z-order of views based on layout mode to prevent blocking interactions
  private func updateZOrder(for mode: LayoutMode) {
    switch mode {
    case .compact, .regularTall:
      // Default z-order: dice at back, bottomStack in middle, topStack on top
      view.bringSubviewToFront(flipDiceContainer)
      view.bringSubviewToFront(bottomStackView)
      view.bringSubviewToFront(topStackView)

    case .regularWide, .compactWide:
      // Landscape z-order: dice should be on top of bottomStack to prevent blocking
      view.bringSubviewToFront(bottomStackView)
      view.bringSubviewToFront(flipDiceContainer)
      view.bringSubviewToFront(topStackView)
    }
  }

  // MARK: - Reparent Controls

  /// Moves containers to their correct parent views for the given layout mode.
  /// Individual controls stay inside gameContainerView - only the container moves.
  private func reparentControls(for mode: LayoutMode) {
    switch mode {
    case .compact:
      reparent(gameContainerView, to: view)
      reparent(betsContainerView, to: view)

    case .regularTall:
      reparent(gameContainerView, to: view)
      reparent(betsContainerView, to: view)

    case .regularWide, .compactWide:
      // Left container: game container
      reparent(gameContainerView, to: landscapeLeftContainer)

      // Right container: bonus bets
      reparent(betsContainerView, to: landscapeRightContainer)
    }
  }

  /// Moves a view to a new parent only if needed (avoids unnecessary remove/add cycles).
  private func reparent(_ child: UIView, to parent: UIView, asArranged: Bool = false) {
    if child.superview !== parent {
      child.removeFromSuperview()
      if asArranged, let stack = parent as? UIStackView {
        stack.addArrangedSubview(child)
      } else {
        parent.addSubview(child)
      }
    }
  }

  // MARK: - Scroll View Configuration

  private func configureScrollViewForMode(_ mode: LayoutMode) {
    guard let betsScrollView = betsScrollView else { return }
    betsScrollView.isHidden = (mode != .compact && mode != .compactWide)
    betsScrollView.isPagingEnabled = (mode == .compact || mode == .compactWide)
  }

  // MARK: - Build Compact Constraints

  private func buildCompactConstraints() -> [NSLayoutConstraint] {
    var constraints: [NSLayoutConstraint] = []

    // Top stack view
    constraints.append(contentsOf: [
      topStackView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
      topStackView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
      topStackTopConstraint,
      instructionLabel.heightAnchor.constraint(greaterThanOrEqualToConstant: 60),
      currentBetView.widthAnchor.constraint(equalToConstant: 100),
    ])

    // Bonus bets container - fixed height at top
    constraints.append(contentsOf: [
      betsContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      betsContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      betsContainerView.topAnchor.constraint(equalTo: topStackView.bottomAnchor, constant: 12),
      betsContainerView.heightAnchor.constraint(equalToConstant: 156),

      betsScrollView.leadingAnchor.constraint(equalTo: betsContainerView.leadingAnchor),
      betsScrollView.trailingAnchor.constraint(equalTo: betsContainerView.trailingAnchor),
      betsScrollView.topAnchor.constraint(equalTo: betsContainerView.topAnchor),
      betsScrollView.bottomAnchor.constraint(equalTo: pageControl.topAnchor, constant: -8),

      pageControl.centerXAnchor.constraint(equalTo: betsContainerView.centerXAnchor),
      pageControl.bottomAnchor.constraint(equalTo: betsContainerView.bottomAnchor),
      pageControl.heightAnchor.constraint(equalToConstant: 20),

      scrollContentView.leadingAnchor.constraint(
        equalTo: betsScrollView.contentLayoutGuide.leadingAnchor),
      scrollContentView.trailingAnchor.constraint(
        equalTo: betsScrollView.contentLayoutGuide.trailingAnchor),
      scrollContentView.topAnchor.constraint(equalTo: betsScrollView.contentLayoutGuide.topAnchor),
      scrollContentView.bottomAnchor.constraint(
        equalTo: betsScrollView.contentLayoutGuide.bottomAnchor),
      scrollContentView.heightAnchor.constraint(equalTo: betsScrollView.heightAnchor),
    ])

    // Game container - spans full width below bonus bets, above bottom stack
    let gameContainerConstraints = [
      gameContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      gameContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      gameContainerView.topAnchor.constraint(equalTo: betsContainerView.bottomAnchor, constant: 12),
      gameContainerView.bottomAnchor.constraint(equalTo: bottomStackView.topAnchor, constant: -18),
    ]
    constraints.append(contentsOf: gameContainerConstraints)
    print(
      "📐 compact: gameContainerView constraints - top: betsContainer.bottom+12, bottom: bottomStack.top-24"
    )

    constraints.append(contentsOf: [
      bottomStackView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
      bottomStackView.bottomAnchor.constraint(
        equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
      // No width constraints - let bottomStack size naturally to its content
    ])

    let preferredDiceWidth = flipDiceContainer.widthAnchor.constraint(equalToConstant: 180)
    preferredDiceWidth.priority = .defaultHigh
    constraints.append(contentsOf: [
      flipDiceContainer.leadingAnchor.constraint(
        greaterThanOrEqualTo: bottomStackView.trailingAnchor, constant: 8),
      flipDiceContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
      flipDiceContainer.topAnchor.constraint(equalTo: bottomStackView.topAnchor),
      flipDiceContainer.bottomAnchor.constraint(equalTo: bottomStackView.bottomAnchor, constant: 5),
      preferredDiceWidth,
    ])

    return constraints
  }

  // MARK: - Build Regular-Tall Constraints

  private func buildRegularTallConstraints() -> [NSLayoutConstraint] {
    var constraints: [NSLayoutConstraint] = []

    // Top stack view
    constraints.append(contentsOf: [
      topStackView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
      topStackView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
      topStackTopConstraint,
      instructionLabel.heightAnchor.constraint(greaterThanOrEqualToConstant: 60),
      currentBetView.widthAnchor.constraint(equalToConstant: 100),
    ])

    // Bonus bets container - 2x2 grid, no scrolling (regular-tall)
    // Container will size naturally to fit the grid content
    constraints.append(contentsOf: [
      betsContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      betsContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      betsContainerView.topAnchor.constraint(equalTo: topStackView.bottomAnchor, constant: 12),
      betsContainerView.bottomAnchor.constraint(
        lessThanOrEqualTo: gameContainerView.topAnchor, constant: -24),
    ])

    // Game container - spans full width below bonus bets, above bottom stack
    let gameContainerConstraints = [
      gameContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      gameContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      gameContainerView.topAnchor.constraint(equalTo: betsContainerView.bottomAnchor, constant: 24),
      gameContainerView.bottomAnchor.constraint(equalTo: bottomStackView.topAnchor, constant: -18),
    ]
    constraints.append(contentsOf: gameContainerConstraints)
    print(
      "📐 regularTall: gameContainerView constraints - top: betsContainer.bottom+50, bottom: bottomStack.top-24"
    )

    // Bottom stack view - sized to content
    let chipHeight: CGFloat = chipSelector.chipSize + 13
    constraints.append(contentsOf: [
      bottomStackView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
      bottomStackView.bottomAnchor.constraint(
        equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
      chipSelector.heightAnchor.constraint(equalToConstant: chipHeight),
      // No width constraints - let bottomStack size naturally to its content
    ])

    // Dice container - centered on screen for regular-tall
    let diceWidth: CGFloat = 250
    constraints.append(contentsOf: [
      flipDiceContainer.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
      flipDiceContainer.topAnchor.constraint(equalTo: bottomStackView.topAnchor),
      flipDiceContainer.bottomAnchor.constraint(equalTo: bottomStackView.bottomAnchor, constant: 5),
      flipDiceContainer.widthAnchor.constraint(equalToConstant: diceWidth),
    ])

    return constraints
  }

  /// Keep the point boxes and line bets above the chips and dice on the left.
  /// Stack Come/Any 7, Field/C&E, then paged bonus bets on the right.
  private func buildPhoneLandscapeConstraints() -> [NSLayoutConstraint] {
    let safe = view.safeAreaLayoutGuide
    let left = landscapeLeftContainer
    let right = landscapeRightContainer
    var constraints: [NSLayoutConstraint] = [
      topStackView.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
      topStackView.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
      topStackTopConstraint,
      instructionLabel.heightAnchor.constraint(equalToConstant: 40),
      currentBetView.widthAnchor.constraint(equalToConstant: 100),
      left.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
      left.widthAnchor.constraint(equalTo: safe.widthAnchor, multiplier: 0.60),
      left.topAnchor.constraint(equalTo: topStackView.bottomAnchor, constant: 4),
      left.bottomAnchor.constraint(equalTo: bottomStackView.topAnchor, constant: -4),
      right.leadingAnchor.constraint(equalTo: left.trailingAnchor),
      right.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
      right.topAnchor.constraint(equalTo: left.topAnchor),
      right.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -8),
      gameContainerView.leadingAnchor.constraint(equalTo: left.leadingAnchor),
      gameContainerView.trailingAnchor.constraint(equalTo: left.trailingAnchor),
      gameContainerView.topAnchor.constraint(equalTo: left.topAnchor),
      gameContainerView.bottomAnchor.constraint(equalTo: left.bottomAnchor),
      pointStack.leadingAnchor.constraint(equalTo: left.leadingAnchor, constant: 16),
      pointStack.trailingAnchor.constraint(equalTo: left.trailingAnchor, constant: -16),
      pointStack.topAnchor.constraint(equalTo: left.topAnchor),
      pointStack.heightAnchor.constraint(greaterThanOrEqualToConstant: 70),
      fieldControl.topAnchor.constraint(equalTo: comeBetControl.bottomAnchor, constant: 6),
      fieldControl.leadingAnchor.constraint(equalTo: right.leadingAnchor, constant: 16),
      fieldControl.heightAnchor.constraint(equalToConstant: 40),
      passLineControl.topAnchor.constraint(equalTo: pointStack.bottomAnchor, constant: 6),
      passLineControl.leadingAnchor.constraint(equalTo: left.leadingAnchor, constant: 16),
      passLineControl.heightAnchor.constraint(equalToConstant: 40),
      passLineControl.bottomAnchor.constraint(equalTo: left.bottomAnchor),
      comeBetControl.leadingAnchor.constraint(equalTo: right.leadingAnchor, constant: 16),
      comeBetControl.topAnchor.constraint(equalTo: right.topAnchor),
      comeBetControl.heightAnchor.constraint(equalToConstant: 40),
      betsContainerView.leadingAnchor.constraint(equalTo: right.leadingAnchor),
      betsContainerView.trailingAnchor.constraint(equalTo: right.trailingAnchor),
      betsContainerView.topAnchor.constraint(equalTo: fieldControl.bottomAnchor, constant: 8),
      betsContainerView.bottomAnchor.constraint(equalTo: right.bottomAnchor),
      betsScrollView.leadingAnchor.constraint(equalTo: betsContainerView.leadingAnchor),
      betsScrollView.trailingAnchor.constraint(equalTo: betsContainerView.trailingAnchor),
      betsScrollView.topAnchor.constraint(equalTo: betsContainerView.topAnchor),
      betsScrollView.bottomAnchor.constraint(equalTo: pageControl.topAnchor, constant: -2),
      pageControl.centerXAnchor.constraint(equalTo: betsContainerView.centerXAnchor),
      pageControl.bottomAnchor.constraint(equalTo: betsContainerView.bottomAnchor),
      pageControl.heightAnchor.constraint(equalToConstant: 16),
      scrollContentView.leadingAnchor.constraint(equalTo: betsScrollView.contentLayoutGuide.leadingAnchor),
      scrollContentView.trailingAnchor.constraint(equalTo: betsScrollView.contentLayoutGuide.trailingAnchor),
      scrollContentView.topAnchor.constraint(equalTo: betsScrollView.contentLayoutGuide.topAnchor),
      scrollContentView.bottomAnchor.constraint(equalTo: betsScrollView.contentLayoutGuide.bottomAnchor),
      scrollContentView.heightAnchor.constraint(equalTo: betsScrollView.heightAnchor),
      bottomStackView.leadingAnchor.constraint(equalTo: left.leadingAnchor, constant: 16),
      bottomStackView.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -8),
      chipSelector.heightAnchor.constraint(equalToConstant: chipSelector.chipSize + 13),
      flipDiceContainer.trailingAnchor.constraint(equalTo: left.trailingAnchor, constant: -16),
      flipDiceContainer.widthAnchor.constraint(equalToConstant: 110),
      flipDiceContainer.topAnchor.constraint(equalTo: chipSelector.topAnchor),
      flipDiceContainer.bottomAnchor.constraint(equalTo: bottomStackView.bottomAnchor, constant: 5),
    ]
    if let seven = anySevenControl {
      constraints += [
        comeBetControl.trailingAnchor.constraint(equalTo: seven.leadingAnchor, constant: -6),
        seven.trailingAnchor.constraint(equalTo: right.trailingAnchor, constant: -16),
        seven.widthAnchor.constraint(equalTo: comeBetControl.widthAnchor, multiplier: 0.5),
        seven.topAnchor.constraint(equalTo: comeBetControl.topAnchor),
        seven.bottomAnchor.constraint(equalTo: comeBetControl.bottomAnchor),
      ]
    } else {
      constraints.append(comeBetControl.trailingAnchor.constraint(equalTo: right.trailingAnchor, constant: -16))
    }
    if let cAndE = cAndETriZoneControl {
      constraints += [
        fieldControl.trailingAnchor.constraint(equalTo: cAndE.leadingAnchor, constant: -6),
        cAndE.trailingAnchor.constraint(equalTo: right.trailingAnchor, constant: -16),
        cAndE.widthAnchor.constraint(equalTo: right.widthAnchor, multiplier: 0.28),
        cAndE.topAnchor.constraint(equalTo: fieldControl.topAnchor),
        cAndE.bottomAnchor.constraint(equalTo: fieldControl.bottomAnchor),
      ]
    } else {
      constraints.append(fieldControl.trailingAnchor.constraint(equalTo: right.trailingAnchor, constant: -16))
    }
    if let dontPass = dontPassControl {
      constraints += [
        passLineControl.trailingAnchor.constraint(equalTo: dontPass.leadingAnchor, constant: -6),
        dontPass.trailingAnchor.constraint(equalTo: left.trailingAnchor, constant: -16),
        dontPass.widthAnchor.constraint(equalTo: passLineControl.widthAnchor),
        dontPass.topAnchor.constraint(equalTo: passLineControl.topAnchor),
        dontPass.bottomAnchor.constraint(equalTo: passLineControl.bottomAnchor),
      ]
    } else {
      constraints.append(passLineControl.trailingAnchor.constraint(equalTo: left.trailingAnchor, constant: -16))
    }
    return constraints
  }

  // MARK: - Build Regular-Wide Constraints

  private func buildRegularWideConstraints() -> [NSLayoutConstraint] {
    var constraints: [NSLayoutConstraint] = []

    let leftC = landscapeLeftContainer
    let rightC = landscapeRightContainer

    // Top stack view - constrain height to prevent it from growing too tall in landscape
    constraints.append(contentsOf: [
      topStackView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
      topStackView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
      topStackTopConstraint,
      topStackView.heightAnchor.constraint(lessThanOrEqualToConstant: 60),  // Max height in landscape
      instructionLabel.heightAnchor.constraint(greaterThanOrEqualToConstant: 60),
      instructionLabel.heightAnchor.constraint(lessThanOrEqualToConstant: 60),  // Max height for instruction label
      currentBetView.widthAnchor.constraint(equalToConstant: 100),
    ])

    // Container layout: Both halves independently constrained to topStack and bottomStack
    // This ensures they don't affect each other's sizing
    constraints.append(contentsOf: [
      // The table takes most of the width, with the chip tray below it.
      leftC.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
      leftC.topAnchor.constraint(equalTo: topStackView.bottomAnchor, constant: 12),
      leftC.bottomAnchor.constraint(equalTo: bottomStackView.topAnchor, constant: -8),
      leftC.widthAnchor.constraint(equalTo: view.safeAreaLayoutGuide.widthAnchor, multiplier: 0.64),

      // The sidebar runs down alongside the table and chip tray.
      rightC.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
      rightC.topAnchor.constraint(equalTo: topStackView.bottomAnchor, constant: 12),  // Independent!
      rightC.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
      rightC.leadingAnchor.constraint(equalTo: leftC.trailingAnchor),
    ])

    // Left container: game container fills it completely
    let gameContainerConstraints = [
      gameContainerView.leadingAnchor.constraint(equalTo: leftC.leadingAnchor),
      gameContainerView.trailingAnchor.constraint(equalTo: leftC.trailingAnchor),
      gameContainerView.topAnchor.constraint(equalTo: leftC.topAnchor),
      gameContainerView.bottomAnchor.constraint(equalTo: leftC.bottomAnchor),
    ]
    constraints.append(contentsOf: gameContainerConstraints)
    print(
      "📐 regularWide: gameContainerView constraints - fills landscapeLeftContainer completely")
    print(
      "📐 landscapeRightContainer: top=topStack.bottom+12, bottom=bottomStack.top-8, "
    )

    // The sidebar shows every enabled bonus group and Actions.
    // Add padding to match the left side
    constraints.append(contentsOf: [
      betsContainerView.leadingAnchor.constraint(equalTo: rightC.leadingAnchor, constant: 16),
      betsContainerView.trailingAnchor.constraint(equalTo: rightC.trailingAnchor, constant: -16),
      betsContainerView.topAnchor.constraint(equalTo: rightC.topAnchor),
      betsContainerView.bottomAnchor.constraint(equalTo: rightC.bottomAnchor, constant: 0),
      // Column stack is constrained inside betsContainerView in rebuildBetViews
    ])

    // Align the dice with the table column.
    let diceWidth: CGFloat = 250
    constraints.append(contentsOf: [
      flipDiceContainer.trailingAnchor.constraint(equalTo: leftC.trailingAnchor, constant: -8),
      flipDiceContainer.topAnchor.constraint(equalTo: bottomStackView.topAnchor),
      flipDiceContainer.bottomAnchor.constraint(equalTo: bottomStackView.bottomAnchor, constant: 5),
      flipDiceContainer.widthAnchor.constraint(equalToConstant: diceWidth),
    ])

    // Bottom stack view: bottom-left, compact height in landscape to maximize game area
    let chipHeight: CGFloat = chipSelector.chipSize + 13
    let bottomBarHeight = chipHeight + 30 + 12  // chipSelector + balanceView + spacing
    constraints.append(contentsOf: [
      bottomStackView.leadingAnchor.constraint(equalTo: leftC.leadingAnchor, constant: 12),
      bottomStackView.bottomAnchor.constraint(
        equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
      bottomStackView.heightAnchor.constraint(equalToConstant: bottomBarHeight),
      chipSelector.heightAnchor.constraint(equalToConstant: chipHeight),
    ])

    return constraints
  }

}

// MARK: - Associated Object Keys

private struct AssociatedKeys {
  static var compactConstraints = "compactConstraints"
  static var regularTallConstraints = "regularTallConstraints"
  static var regularWideConstraints = "regularWideConstraints"
  static var currentActiveConstraints = "currentActiveConstraints"
  static var previousLayoutMode = "previousLayoutMode"
  static var landscapeLeftContainer = "landscapeLeftContainer"
  static var landscapeRightContainer = "landscapeRightContainer"
  static var splitContainersCreated = "splitContainersCreated"
  static var isApplyingLayout = "isApplyingLayout"
}

private extension UIStackView {
  func setBalanceChipSpacing(_ spacing: CGFloat) {
    self.spacing = spacing
  }
}
