//
//  MainViewController.swift
//  hardway-craps
//
//  Created by Colton Swapp on 12/22/25.
//

import UIKit

class MainViewController: UIViewController {

  // MARK: - Game Definitions

  private enum GameType {
    case craps
    case craplessCraps
    case blackjack
    case baccarat
    case uth
  }

  private struct GamePage {
    let title: String
    let type: GameType
  }

  private let gamePages: [GamePage] = [
    GamePage(title: "Craps", type: .craps),
    GamePage(title: "Crapless", type: .craplessCraps),
    GamePage(title: "Blackjack", type: .blackjack),
    GamePage(title: "Baccarat", type: .baccarat),
    GamePage(title: "UTH", type: .uth),
  ]

  // MARK: - UI Components

  private lazy var tabBar = GameCategoryTabBar(titles: gamePages.map(\.title))
  private let pagingScrollView = HorizontalPagingScrollView()
  private let pagesContainer = UIStackView()

  private var pageTableViews: [UITableView] = []
  private var pageSessions: [[GameSession]] = []
  private var pageEmptyStateViews: [GameSessionEmptyStateView] = []
  private var pageCtaContainers: [UIView] = []
  private var pageBlurViews: [UIVisualEffectView] = []
  private var lastVerticalOffsets: [Int: CGFloat] = [:]
  private var lastPagerWidth: CGFloat = 0

  private var isUpdatingFromScroll = false
  private var hasSetInitialInsets = false
  /// Nearest page index during user-driven pager scrolling; used for swipe-crossing haptics only.
  private var lastPagerHapticPageIndex: Int = 0

  // MARK: - Lifecycle

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = HardwayColors.canvas
    title = "Game Sessions"

    pageSessions = gamePages.map { _ in [] }

    setupNavigationBar()
    setupPagingScrollView()
    setupTabBar()
    setupPages()
    loadSessions()
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    loadSessions()
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    let width = pagingScrollView.bounds.width
    guard width > 0 else { return }
    let progress = lastPagerWidth > 0
      ? pagingScrollView.contentOffset.x / lastPagerWidth : CGFloat(tabBar.selectedIndex)
    let widthChanged = width != lastPagerWidth
    lastPagerWidth = width
    if widthChanged {
      pagingScrollView.contentOffset.x = progress * width
      tabBar.setPageProgress(progress, animated: false)
    }
    updateTableViewInsets()
    updateActiveScrollEdge()
  }

  // MARK: - Navigation Bar

  private func setupNavigationBar() {
    // The app-wide opaque appearance is useful on gameplay screens. This host
    // overlays full-bleed content, so its navigation chrome must be transparent.
    let appearance = UINavigationBarAppearance()
    appearance.configureWithTransparentBackground()
    appearance.shadowColor = .clear
    appearance.titleTextAttributes = [.foregroundColor: HardwayColors.primaryText]
    navigationItem.standardAppearance = appearance
    navigationItem.scrollEdgeAppearance = appearance
    navigationItem.compactAppearance = appearance
    navigationItem.compactScrollEdgeAppearance = appearance
    navigationItem.largeTitleDisplayMode = .never

    let settingsButton = UIBarButtonItem(
      image: UIImage(systemName: "gearshape"),
      style: .plain,
      target: self,
      action: #selector(showSettings)
    )
    settingsButton.accessibilityIdentifier = "appSettings"
    navigationItem.rightBarButtonItem = settingsButton
  }

  @objc private func showSettings() {
    let settingsVC = AppSettingsViewController()
    let navController = UINavigationController(rootViewController: settingsVC)
    present(navController, animated: true)
  }

  // MARK: - Tab Bar

  private func setupTabBar() {
    tabBar.delegate = self
    view.addSubview(tabBar)
    view.bringSubviewToFront(tabBar)
    NSLayoutConstraint.activate([
      tabBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
      tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
    ])
  }

  private func updateActiveScrollEdge() {
    let width = pagingScrollView.bounds.width
    guard width > 0, !pageTableViews.isEmpty else { return }
    let index = max(0, min(Int((pagingScrollView.contentOffset.x / width).rounded()), pageTableViews.count - 1))
    tabBar.setScrollEdgeScrollView(pageTableViews[index])
  }

  // MARK: - Paging Scroll View

  private func setupPagingScrollView() {
    pagingScrollView.translatesAutoresizingMaskIntoConstraints = false
    pagingScrollView.delaysContentTouches = false
    pagingScrollView.delegate = self
    pagingScrollView.backgroundColor = .clear
    if #available(iOS 26.0, *) {
      pagingScrollView.topEdgeEffect.style = .soft
      pagingScrollView.topEdgeEffect.isHidden = false
    }
    view.addSubview(pagingScrollView)

    pagesContainer.axis = .horizontal
    pagesContainer.alignment = .fill
    pagesContainer.spacing = 0
    pagesContainer.translatesAutoresizingMaskIntoConstraints = false
    pagingScrollView.addSubview(pagesContainer)

    NSLayoutConstraint.activate([
      pagingScrollView.topAnchor.constraint(equalTo: view.topAnchor),
      pagingScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      pagingScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      pagingScrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

      pagesContainer.topAnchor.constraint(equalTo: pagingScrollView.contentLayoutGuide.topAnchor),
      pagesContainer.leadingAnchor.constraint(equalTo: pagingScrollView.contentLayoutGuide.leadingAnchor),
      pagesContainer.trailingAnchor.constraint(equalTo: pagingScrollView.contentLayoutGuide.trailingAnchor),
      pagesContainer.bottomAnchor.constraint(equalTo: pagingScrollView.contentLayoutGuide.bottomAnchor),
      pagesContainer.heightAnchor.constraint(equalTo: pagingScrollView.frameLayoutGuide.heightAnchor),
    ])
  }

  // MARK: - Page Setup

  private func setupPages() {
    for (index, page) in gamePages.enumerated() {
      let pageView = UIView()
      pageView.backgroundColor = .clear
      pageView.translatesAutoresizingMaskIntoConstraints = false
      pagesContainer.addArrangedSubview(pageView)
      pageView.widthAnchor.constraint(equalTo: pagingScrollView.frameLayoutGuide.widthAnchor).isActive = true

      let tableView = createTableView(tag: index)
      pageView.addSubview(tableView)
      pageTableViews.append(tableView)

      NSLayoutConstraint.activate([
        tableView.topAnchor.constraint(equalTo: pageView.topAnchor),
        tableView.leadingAnchor.constraint(equalTo: pageView.leadingAnchor),
        tableView.trailingAnchor.constraint(equalTo: pageView.trailingAnchor),
        tableView.bottomAnchor.constraint(equalTo: pageView.bottomAnchor),
      ])

      let emptyState = GameSessionEmptyStateView(content: emptyStateContent(for: page.type))
      pageView.addSubview(emptyState)
      pageEmptyStateViews.append(emptyState)
      NSLayoutConstraint.activate([
        emptyState.topAnchor.constraint(equalTo: pageView.topAnchor),
        emptyState.leadingAnchor.constraint(equalTo: pageView.leadingAnchor),
        emptyState.trailingAnchor.constraint(equalTo: pageView.trailingAnchor),
        emptyState.bottomAnchor.constraint(equalTo: pageView.bottomAnchor),
      ])

      let (ctaContainer, blurView) = createCtaArea(for: page, in: pageView)
      pageCtaContainers.append(ctaContainer)
      pageBlurViews.append(blurView)
    }
  }

  private func createTableView(tag: Int) -> UITableView {
    let tv = UITableView(frame: .zero, style: .plain)
    tv.translatesAutoresizingMaskIntoConstraints = false
    tv.backgroundColor = HardwayColors.canvas
    tv.separatorColor = UIColor { traits in
      traits.userInterfaceStyle == .light ? UIColor.black.withAlphaComponent(0.08) : .darkGray
    }
    tv.delaysContentTouches = false
    tv.delegate = self
    tv.dataSource = self
    tv.contentInsetAdjustmentBehavior = .never
    if #available(iOS 26.0, *) {
      tv.topEdgeEffect.style = .soft
      tv.topEdgeEffect.isHidden = false
    }
    tv.tag = tag
    tv.register(SessionTableViewCell.self, forCellReuseIdentifier: "SessionCell")
    return tv
  }

  private func emptyStateContent(for type: GameType) -> GameSessionEmptyStateContent {
    switch type {
    case .craps:
      return GameSessionEmptyStateContent(
        iconSystemName: "dice.fill",
        title: "Craps",
        subtitle:
          "Classic table dice—pass line and odds, a point number, and the full bet layout."
      )
    case .craplessCraps:
      return GameSessionEmptyStateContent(
        iconSystemName: "dice",
        title: "Crapless Craps",
        subtitle:
          "Here only 7 wins on the come-out; 2 through 12 can become the point, with special odds."
      )
    case .blackjack:
      return GameSessionEmptyStateContent(
        iconSystemName: "suit.spade.fill",
        title: "Blackjack",
        subtitle: "Get closer to 21 than the dealer without busting—solo or multiplayer."
      )
    case .baccarat:
      return GameSessionEmptyStateContent(
        iconSystemName: "diamond.fill",
        title: "Baccarat",
        subtitle: "Wager on Player, Banker, or a tie—the side nearest nine wins."
      )
    case .uth:
      return GameSessionEmptyStateContent(
        iconSystemName: "suit.club.fill",
        title: "Ultimate Texas Hold'em",
        subtitle: "Raise big on a strong start—beat the dealer with the best five cards."
      )
    }
  }

  /// Centers empty state in the visible list strip between tab bar inset and bottom CTA.
  private func updateEmptyStatesVisibilityAndCentering() {
    for i in gamePages.indices {
      let tv = pageTableViews[i]
      let es = pageEmptyStateViews[i]
      let inset = tv.contentInset
      let offset = (inset.top - inset.bottom) / 2
      es.setVerticalCenterOffset(offset)
      es.isHidden = !pageSessions[i].isEmpty
    }
  }

  private func createCtaArea(for page: GamePage, in pageView: UIView) -> (
    UIView, UIVisualEffectView
  ) {
    let blurView = UIVisualEffectView()
    if let maskImage = UIImage(named: "testBG3") {
      blurView.effect = UIBlurEffect.variableBlurEffect(radius: 16, maskImage: maskImage)
    }
    blurView.translatesAutoresizingMaskIntoConstraints = false
    pageView.addSubview(blurView)

    let container = UIView()
    container.translatesAutoresizingMaskIntoConstraints = false
    container.backgroundColor = .clear
    pageView.addSubview(container)

    let stack = UIStackView()
    stack.translatesAutoresizingMaskIntoConstraints = false
    stack.axis = .vertical
    stack.alignment = .fill
    stack.distribution = .fillEqually
    stack.spacing = 12
    container.addSubview(stack)

    switch page.type {
    case .blackjack:
      let soloButton = NNPrimaryLabeledButton(title: "Solo")
      soloButton.accessibilityIdentifier = "newGame.blackjack"
      soloButton.addTarget(self, action: #selector(blackjackSoloTapped), for: .touchUpInside)

      let multiButton = NNPrimaryLabeledButton(title: "Multiplayer")
      multiButton.addTarget(
        self, action: #selector(blackjackMultiplayerTapped), for: .touchUpInside)

      let horizontalStack = UIStackView(arrangedSubviews: [soloButton, multiButton])
      horizontalStack.axis = .horizontal
      horizontalStack.alignment = .fill
      horizontalStack.distribution = .fillEqually
      horizontalStack.spacing = 12

      stack.addArrangedSubview(horizontalStack)

      horizontalStack.heightAnchor.constraint(equalToConstant: 55).isActive = true

    case .baccarat:
      let newGameButton = NNPrimaryLabeledButton(title: "New Game")
      newGameButton.accessibilityIdentifier = "newGame.\(page.title.lowercased())"
      newGameButton.addTarget(self, action: #selector(baccaratNewGameTapped), for: .touchUpInside)
      stack.addArrangedSubview(newGameButton)
      newGameButton.heightAnchor.constraint(equalToConstant: 55).isActive = true

    case .craps:
      let newGameButton = NNPrimaryLabeledButton(title: "New Game")
      newGameButton.accessibilityIdentifier = "newGame.\(page.title.lowercased())"
      newGameButton.addTarget(self, action: #selector(crapsNewGameTapped), for: .touchUpInside)
      stack.addArrangedSubview(newGameButton)
      newGameButton.heightAnchor.constraint(equalToConstant: 55).isActive = true

    case .craplessCraps:
      let newGameButton = NNPrimaryLabeledButton(title: "New Game")
      newGameButton.accessibilityIdentifier = "newGame.\(page.title.lowercased())"
      newGameButton.addTarget(
        self, action: #selector(craplessCrapsNewGameTapped), for: .touchUpInside)
      stack.addArrangedSubview(newGameButton)
      newGameButton.heightAnchor.constraint(equalToConstant: 55).isActive = true

    case .uth:
      let newGameButton = NNPrimaryLabeledButton(title: "New Game")
      newGameButton.accessibilityIdentifier = "newGame.uth"
      newGameButton.addTarget(self, action: #selector(uthNewGameTapped), for: .touchUpInside)
      stack.addArrangedSubview(newGameButton)
      newGameButton.heightAnchor.constraint(equalToConstant: 55).isActive = true
    }

    NSLayoutConstraint.activate([
      blurView.leadingAnchor.constraint(equalTo: pageView.leadingAnchor),
      blurView.trailingAnchor.constraint(equalTo: pageView.trailingAnchor),
      blurView.topAnchor.constraint(equalTo: container.topAnchor),
      blurView.bottomAnchor.constraint(equalTo: pageView.bottomAnchor),

      container.leadingAnchor.constraint(equalTo: pageView.leadingAnchor),
      container.trailingAnchor.constraint(equalTo: pageView.trailingAnchor),
      container.bottomAnchor.constraint(equalTo: pageView.bottomAnchor),

      stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
      stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
      stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
      stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 16),
    ])

    return (container, blurView)
  }

  private func updateTableViewInsets() {
    let tabBarHeight = view.safeAreaInsets.top + GameCategoryTabBar.layoutHeight
    for (i, container) in pageCtaContainers.enumerated() {
      container.layoutIfNeeded()
      let ctaHeight = container.bounds.height
      guard ctaHeight > 0 else { continue }
      let tableView = pageTableViews[i]
      let wasAtTop = tableView.contentOffset.y <= -tableView.contentInset.top + 1
      pageTableViews[i].contentInset = UIEdgeInsets(
        top: tabBarHeight,
        left: 0,
        bottom: ctaHeight + 20,
        right: 0
      )
      if wasAtTop { tableView.contentOffset.y = -tabBarHeight }
      lastVerticalOffsets[i] = tableView.contentOffset.y
      pageTableViews[i].verticalScrollIndicatorInsets = UIEdgeInsets(
        top: tabBarHeight,
        left: 0,
        bottom: ctaHeight - 20,
        right: 0
      )
    }
    updateEmptyStatesVisibilityAndCentering()
    if !hasSetInitialInsets, tabBarHeight > 0 {
      hasSetInitialInsets = true
      for tv in pageTableViews {
        tv.contentOffset.y = -tabBarHeight
      }
    }
  }

  private func syncPagerHapticPageFromCurrentOffset() {
    let width = pagingScrollView.bounds.width
    guard width > 0 else { return }
    let progress = pagingScrollView.contentOffset.x / width
    let clamped = max(0, min(progress, CGFloat(gamePages.count - 1)))
    lastPagerHapticPageIndex = max(0, min(Int(round(clamped)), gamePages.count - 1))
  }

  // MARK: - Actions

  @objc private func crapsNewGameTapped() {
    let gameplayVC = CrapsGameplayViewController()
    navigationController?.pushViewController(gameplayVC, animated: true)
  }

  @objc private func craplessCrapsNewGameTapped() {
    let gameplayVC = CrapsGameplayViewController(variant: .crapless)
    navigationController?.pushViewController(gameplayVC, animated: true)
  }

  @objc private func blackjackSoloTapped() {
    let vc = BlackjackGameplayViewController()
    navigationController?.pushViewController(vc, animated: true)
  }

  @objc private func blackjackMultiplayerTapped() {
    let vc = MPBlackjackLobbyViewController()
    navigationController?.pushViewController(vc, animated: true)
  }

  @objc private func baccaratNewGameTapped() {
    let gameplayVC = BaccaratGameplayViewController()
    navigationController?.pushViewController(gameplayVC, animated: true)
  }

  @objc private func uthNewGameTapped() {
    navigationController?.pushViewController(UTHGameplayViewController(), animated: true)
  }

  // MARK: - Data Loading

  private func loadSessions() {
    let allSessions = SessionPersistenceManager.shared.loadAllSessions()
    for (i, page) in gamePages.enumerated() {
      switch page.type {
      case .blackjack:
        pageSessions[i] = allSessions.filter { $0.isBlackjackSession }
      case .craps:
        pageSessions[i] = allSessions.filter {
          $0.isCrapsSession
            || (!$0.isHandBasedSession && !$0.isCraplessCrapsSession)
        }
      case .craplessCraps:
        pageSessions[i] = allSessions.filter { $0.isCraplessCrapsSession }
      case .baccarat:
        pageSessions[i] = allSessions.filter { $0.isBaccaratSession }
      case .uth:
        pageSessions[i] = allSessions.filter { $0.isUTHSession }
      }
      pageTableViews[i].reloadData()
    }
    updateEmptyStatesVisibilityAndCentering()
  }
}

// MARK: - GameCategoryTabBarDelegate

extension MainViewController: GameCategoryTabBarDelegate {
  func tabBar(_ tabBar: GameCategoryTabBar, didSelectTabAt index: Int) {
    tabBar.setShowsInactiveTabs(true)
    let offsetX = pagingScrollView.bounds.width * CGFloat(index)
    isUpdatingFromScroll = true
    let changed = abs(pagingScrollView.contentOffset.x - offsetX) > 0.5
    pagingScrollView.setContentOffset(CGPoint(x: offsetX, y: 0), animated: changed)
    if !changed { isUpdatingFromScroll = false }
    updateActiveScrollEdge()
  }

  func tabBar(_ tabBar: GameCategoryTabBar, didScrollToPageProgress progress: CGFloat) {
    let width = pagingScrollView.bounds.width
    guard width > 0 else { return }
    let offsetX = progress * width
    isUpdatingFromScroll = true
    pagingScrollView.contentOffset.x = offsetX
    isUpdatingFromScroll = false
    updateActiveScrollEdge()
  }

  func tabBarDidEndScrolling(_ tabBar: GameCategoryTabBar) {
    isUpdatingFromScroll = false
    syncPagerHapticPageFromCurrentOffset()
  }
}

// MARK: - UIScrollViewDelegate

extension MainViewController: UIScrollViewDelegate {
  func scrollViewDidScroll(_ scrollView: UIScrollView) {
    guard scrollView === pagingScrollView else {
      guard let table = scrollView as? UITableView,
        pageTableViews.indices.contains(table.tag),
        pageTableViews[table.tag] === table else { return }
      let previous = lastVerticalOffsets[table.tag] ?? table.contentOffset.y
      lastVerticalOffsets[table.tag] = table.contentOffset.y
      let width = pagingScrollView.bounds.width
      guard width > 0, Int((pagingScrollView.contentOffset.x / width).rounded()) == table.tag,
        table.isDragging || table.isDecelerating else { return }
      let distanceFromTop = table.contentOffset.y + table.adjustedContentInset.top
      let distanceFromBottom = table.contentSize.height + table.adjustedContentInset.bottom
        - table.bounds.height - table.contentOffset.y
      if distanceFromTop <= 12 || (table.contentOffset.y < previous && distanceFromBottom > 48) {
        tabBar.setShowsInactiveTabs(true)
      } else if table.contentOffset.y > previous {
        tabBar.setShowsInactiveTabs(false)
      }
      return
    }
    updateActiveScrollEdge()
    let width = scrollView.bounds.width
    guard width > 0 else { return }
    let progress = scrollView.contentOffset.x / width
    if !isUpdatingFromScroll {
      let clamped = max(0, min(progress, CGFloat(gamePages.count - 1)))
      let nearestPage = max(0, min(Int(round(clamped)), gamePages.count - 1))
      if nearestPage != lastPagerHapticPageIndex {
        lastPagerHapticPageIndex = nearestPage
        HapticsHelper.superLightHaptic()
      }
      tabBar.setPageProgress(progress, animated: false)
    }
  }

  func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
    if scrollView === pagingScrollView {
      isUpdatingFromScroll = false
      tabBar.setShowsInactiveTabs(true)
    }
  }

  func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
    if scrollView === pagingScrollView, !decelerate {
      syncPagerHapticPageFromCurrentOffset()
    }
  }

  func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
    if scrollView === pagingScrollView {
      isUpdatingFromScroll = false
      syncPagerHapticPageFromCurrentOffset()
    }
  }

  func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
    if scrollView === pagingScrollView {
      isUpdatingFromScroll = false
      syncPagerHapticPageFromCurrentOffset()
    }
  }
}

// MARK: - UITableViewDataSource

extension MainViewController: UITableViewDataSource {
  func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
    let pageIndex = tableView.tag
    return pageSessions[pageIndex].count
  }

  func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
    let cell =
      tableView.dequeueReusableCell(withIdentifier: "SessionCell", for: indexPath)
      as! SessionTableViewCell
    let pageIndex = tableView.tag
    cell.configure(with: pageSessions[pageIndex][indexPath.row])
    return cell
  }
}

// MARK: - UITableViewDelegate

extension MainViewController: UITableViewDelegate {
  func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
    return 80
  }

  func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    tableView.deselectRow(at: indexPath, animated: true)
    let pageIndex = tableView.tag
    let session = pageSessions[pageIndex][indexPath.row]
    let detailViewController = GameDetailViewController(session: session, canContinueSession: true)

    detailViewController.onContinueSession = { [weak self] in
      guard let self = self,
        let navController = self.navigationController
      else { return }

      let gameplayVC: UIViewController
      if session.isBlackjackSession {
        gameplayVC = BlackjackGameplayViewController(resumingSession: session)
      } else if session.isBaccaratSession {
        gameplayVC = BaccaratGameplayViewController(resumingSession: session)
      } else if session.isUTHSession {
        gameplayVC = UTHGameplayViewController(resumingSession: session)
      } else if session.isCraplessCrapsSession {
        gameplayVC = CrapsGameplayViewController(variant: .crapless, resumingSession: session)
      } else {
        gameplayVC = CrapsGameplayViewController(resumingSession: session)
      }

      navController.popViewController(animated: false)
      navController.pushViewController(gameplayVC, animated: true)
    }

    navigationController?.pushViewController(detailViewController, animated: true)
  }
}

// MARK: - Horizontal Paging Scroll View

/// A paging scroll view that only claims the gesture when it is clearly
/// horizontal. This prevents the underlying table views from bouncing or
/// scrolling vertically when the user begins a horizontal swipe between pages.
final class HorizontalPagingScrollView: UIScrollView {

  override init(frame: CGRect) {
    super.init(frame: frame)
    commonInit()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    commonInit()
  }

  private func commonInit() {
    isPagingEnabled = true
    showsHorizontalScrollIndicator = false
    showsVerticalScrollIndicator = false
    alwaysBounceVertical = false
    alwaysBounceHorizontal = true
    bounces = true
    contentInsetAdjustmentBehavior = .never
  }

  override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
    guard let pan = gestureRecognizer as? UIPanGestureRecognizer,
      pan === panGestureRecognizer
    else {
      return super.gestureRecognizerShouldBegin(gestureRecognizer)
    }
    let translation = pan.translation(in: self)
    // Require the gesture to be predominantly horizontal before claiming it.
    // Vertical and ambiguous gestures fall through to the table view's pan.
    return abs(translation.x) > abs(translation.y)
  }
}

// MARK: - Session Table View Cell

class SessionTableViewCell: UITableViewCell {

  private let gameTypeLabel = UILabel()
  private let dateLabel = UILabel()
  private let durationLabel = UILabel()
  private let playerTypeLabel = UILabel()
  private let resultLabel = UILabel()
  private let netResultLabel = UILabel()
  private let stackView = UIStackView()
  private let rightStackView = UIStackView()

  override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
    super.init(style: style, reuseIdentifier: reuseIdentifier)
    setupCell()
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  private func setupCell() {
    backgroundColor = HardwayColors.canvas
    contentView.backgroundColor = HardwayColors.canvas
    selectionStyle = .none

    gameTypeLabel.font = .systemFont(ofSize: 11, weight: .semibold)
    gameTypeLabel.textColor = HardwayColors.accent
    gameTypeLabel.numberOfLines = 1

    dateLabel.font = .systemFont(ofSize: 12, weight: .regular)
    dateLabel.textColor = HardwayColors.label
    dateLabel.numberOfLines = 1

    durationLabel.font = .systemFont(ofSize: 16, weight: .medium)
    durationLabel.textColor = HardwayColors.primaryText
    durationLabel.numberOfLines = 1

    resultLabel.font = .systemFont(ofSize: 16, weight: .medium)
    resultLabel.textAlignment = .right

    netResultLabel.font = .systemFont(ofSize: 12, weight: .semibold)
    netResultLabel.textAlignment = .right

    stackView.translatesAutoresizingMaskIntoConstraints = false
    stackView.axis = .vertical
    stackView.distribution = .fill
    stackView.spacing = 4
    stackView.alignment = .leading
    stackView.addArrangedSubview(gameTypeLabel)
    stackView.addArrangedSubview(dateLabel)
    stackView.addArrangedSubview(durationLabel)

    rightStackView.translatesAutoresizingMaskIntoConstraints = false
    rightStackView.axis = .vertical
    rightStackView.distribution = .fill
    rightStackView.spacing = 2
    rightStackView.alignment = .trailing
    rightStackView.addArrangedSubview(resultLabel)
    rightStackView.addArrangedSubview(netResultLabel)

    contentView.addSubview(stackView)
    contentView.addSubview(rightStackView)

    NSLayoutConstraint.activate([
      stackView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
      stackView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
      stackView.trailingAnchor.constraint(
        lessThanOrEqualTo: rightStackView.leadingAnchor, constant: -16),

      rightStackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
      rightStackView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
      rightStackView.widthAnchor.constraint(greaterThanOrEqualToConstant: 70),
    ])
  }

  func configure(with session: GameSession) {
    // Distinguish between game types
    if session.isBlackjackSession {
      gameTypeLabel.text = session.isMultiplayerSession ? "MULTIPLAYER BLACKJACK" : "SOLO BLACKJACK"
    } else if session.isBaccaratSession {
      gameTypeLabel.text = "BACCARAT"
    } else if session.isUTHSession {
      gameTypeLabel.text = "ULTIMATE TEXAS HOLD'EM"
    } else {
      if session.isCrapsSession {
        gameTypeLabel.text = "CRAPS"
      } else {
        gameTypeLabel.text = "CRAPLESS"
      }
    }

    dateLabel.text = session.formattedDate
    let durationPart = session.formattedDurationWithRolls
    let playerType = session.playerType

    durationLabel.text = "\(durationPart), \(playerType.rawValue)"

    let startingBalance = session.startingBalance
    let endingBalance = session.endingBalance
    resultLabel.text = "$\(startingBalance) → $\(endingBalance)"

    let net = session.trueNetResult
    if net > 0 {
      resultLabel.textColor = .systemGreen
    } else if net < 0 {
      resultLabel.textColor = .systemRed
    } else {
      resultLabel.textColor = HardwayColors.primaryText
    }
    resultLabel.backgroundColor = .clear

    if session.totalATMAmount > 0 {
      let sign = net >= 0 ? "+" : "-"
      netResultLabel.text = "Net: \(sign)$\(abs(net))"
      netResultLabel.textColor = net > 0 ? .systemGreen : net < 0 ? .systemRed : HardwayColors.primaryText
      netResultLabel.isHidden = false
    } else {
      netResultLabel.text = nil
      netResultLabel.isHidden = true
    }

    gameTypeLabel.isHidden = false
    dateLabel.isHidden = false
    durationLabel.isHidden = false
    resultLabel.isHidden = false
  }
}
