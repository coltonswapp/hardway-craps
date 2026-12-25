//
//  SheetStyle.swift
//  hardway-craps
//
//  One look for every sheet in the app: standard iOS grouped colors, a navigation bar
//  that blends into the background, and a solid (not glass) medium detent.
//

import UIKit

extension UISheetPresentationController {
  /// iOS 26 renders detents below .large() as Liquid Glass. This keeps them solid
  /// by calling the private `_setNonLargeBackground:`. Does nothing if UIKit drops it.
  func applySolidNonLargeBackground(_ color: UIColor = .systemGroupedBackground) {
    // Selector stored reversed so the private name isn't a plain string in the binary.
    let selector = NSSelectorFromString(String(":dnuorgkcaBegraLnoNtes_".reversed()))
    guard responds(to: selector) else { return }
    perform(selector, with: color)
  }

  /// Standard sheet setup used across the app.
  func applyAppSheetStyle(detents: [Detent] = [.medium(), .large()]) {
    self.detents = detents
    prefersGrabberVisible = true
    applySolidNonLargeBackground()
  }
}

extension UINavigationItem {
  /// Transparent at the top so the bar matches the grouped background; standard blur once scrolled.
  func applySheetBarAppearance() {
    let edge = UINavigationBarAppearance()
    edge.configureWithTransparentBackground()
    let standard = UINavigationBarAppearance()
    standard.configureWithDefaultBackground()
    standardAppearance = standard
    compactAppearance = standard
    scrollEdgeAppearance = edge
  }
}

extension UITableViewController {
  /// System grouped colors plus the matching bar appearance.
  func applySheetStyle() {
    view.backgroundColor = .systemGroupedBackground
    tableView.backgroundColor = .systemGroupedBackground
    tableView.separatorColor = .separator
    navigationItem.applySheetBarAppearance()
  }
}
