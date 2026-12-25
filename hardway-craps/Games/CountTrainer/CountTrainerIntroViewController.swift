//
//  CountTrainerIntroViewController.swift
//  hardway-craps
//
//  "How counting works": a short swipeable walkthrough of Hi-Lo for beginners.
//

import UIKit

final class CountTrainerIntroViewController: UIViewController, UIScrollViewDelegate {
  private struct Page {
    let title: String
    let body: String
    let visual: () -> UIView
  }

  private let scrollView = UIScrollView()
  private let pagesStack = UIStackView()
  private let pageControl = UIPageControl()
  private let nextButton = NNPrimaryLabeledButton(title: "Next")
  private var pages: [Page] = []
  /// Called when the last page's button is tapped.
  var onFinish: (() -> Void)?

  static func present(from presenter: UIViewController, onFinish: (() -> Void)? = nil) {
    let intro = CountTrainerIntroViewController()
    intro.onFinish = onFinish
    let nav = UINavigationController(rootViewController: intro)
    nav.sheetPresentationController?.applyAppSheetStyle(detents: [.large()])
    presenter.present(nav, animated: true)
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    title = "How Counting Works"
    view.backgroundColor = .systemGroupedBackground
    navigationItem.applySheetBarAppearance()
    navigationItem.rightBarButtonItem = UIBarButtonItem(
      barButtonSystemItem: .close, target: self, action: #selector(close))
    pages = makePages()
    setupViews()
  }

  @objc private func close() {
    dismiss(animated: true)
  }

  private func setupViews() {
    scrollView.isPagingEnabled = true
    scrollView.showsHorizontalScrollIndicator = false
    scrollView.delegate = self
    scrollView.translatesAutoresizingMaskIntoConstraints = false
    pagesStack.axis = .horizontal
    pagesStack.translatesAutoresizingMaskIntoConstraints = false
    scrollView.addSubview(pagesStack)

    pageControl.numberOfPages = pages.count
    pageControl.currentPageIndicatorTintColor = HardwayColors.primaryText
    pageControl.pageIndicatorTintColor = HardwayColors.label.withAlphaComponent(0.3)
    pageControl.addTarget(self, action: #selector(pageControlChanged), for: .valueChanged)
    pageControl.translatesAutoresizingMaskIntoConstraints = false

    nextButton.translatesAutoresizingMaskIntoConstraints = false
    nextButton.accessibilityIdentifier = "countTrainer.intro.next"
    nextButton.addTarget(self, action: #selector(nextTapped), for: .touchUpInside)

    for view in [scrollView, pageControl, nextButton] as [UIView] { self.view.addSubview(view) }
    let safe = view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      scrollView.topAnchor.constraint(equalTo: safe.topAnchor),
      scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      scrollView.bottomAnchor.constraint(equalTo: pageControl.topAnchor, constant: -8),

      pagesStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
      pagesStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
      pagesStack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
      pagesStack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
      pagesStack.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor),

      pageControl.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      pageControl.bottomAnchor.constraint(equalTo: nextButton.topAnchor, constant: -12),

      nextButton.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 20),
      nextButton.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -20),
      nextButton.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -12),
      nextButton.heightAnchor.constraint(equalToConstant: 50),
    ])

    for page in pages {
      let pageView = makePageView(page)
      pagesStack.addArrangedSubview(pageView)
      pageView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor).isActive = true
    }
    updateButton()
  }

  private func makePageView(_ page: Page) -> UIView {
    let container = UIView()
    let titleLabel = UILabel()
    titleLabel.text = page.title
    titleLabel.font = .systemFont(ofSize: 28, weight: .bold)
    titleLabel.textColor = HardwayColors.primaryText
    titleLabel.numberOfLines = 0
    let bodyLabel = UILabel()
    bodyLabel.text = page.body
    bodyLabel.font = .systemFont(ofSize: 17)
    bodyLabel.textColor = HardwayColors.primaryText
    bodyLabel.numberOfLines = 0
    let visual = page.visual()
    let stack = UIStackView(arrangedSubviews: [titleLabel, bodyLabel, visual])
    stack.axis = .vertical
    stack.spacing = 16
    stack.setCustomSpacing(28, after: bodyLabel)
    stack.alignment = .fill
    stack.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(stack)
    let width = stack.widthAnchor.constraint(equalTo: container.widthAnchor, constant: -48)
    width.priority = .required - 1
    for label in [titleLabel, bodyLabel] {
      label.setContentCompressionResistancePriority(.required, for: .vertical)
    }
    NSLayoutConstraint.activate([
      stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 20),
      stack.centerXAnchor.constraint(equalTo: container.centerXAnchor),
      stack.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
      stack.widthAnchor.constraint(lessThanOrEqualTo: container.widthAnchor, constant: -48),
      width,
      stack.bottomAnchor.constraint(lessThanOrEqualTo: container.bottomAnchor, constant: -12),
    ])
    return container
  }

  // MARK: - Paging

  private var currentPage: Int {
    guard scrollView.bounds.width > 0 else { return 0 }
    return Int((scrollView.contentOffset.x / scrollView.bounds.width).rounded())
  }

  func scrollViewDidScroll(_ scrollView: UIScrollView) {
    pageControl.currentPage = currentPage
    updateButton()
  }

  @objc private func pageControlChanged() {
    go(to: pageControl.currentPage)
  }

  private func go(to page: Int) {
    scrollView.setContentOffset(CGPoint(x: CGFloat(page) * scrollView.bounds.width, y: 0), animated: true)
  }

  private func updateButton() {
    nextButton.setTitle(currentPage == pages.count - 1 ? "Start Practicing" : "Next")
  }

  @objc private func nextTapped() {
    if currentPage < pages.count - 1 {
      go(to: currentPage + 1)
    } else {
      let finish = onFinish
      dismiss(animated: true) { finish?() }
    }
  }

  // MARK: - Content

  private func makePages() -> [Page] {
    [
      Page(
        title: "What is card counting?",
        body: "Blackjack is dealt from a shoe. When the cards left in it are mostly high (10s and aces), the player has the edge. When they're mostly low, the dealer does.\n\nCounting is a simple way to keep track of which kind is left.",
        visual: {
          Self.cardGroup([
            (Self.row([("A", .spades), ("K", .hearts), ("10", .clubs)], tags: false), "High cards: good for you"),
            (Self.row([("2", .diamonds), ("4", .clubs), ("6", .hearts)], tags: false), "Low cards: good for the dealer"),
          ])
        }),
      Page(
        title: "Every card has a value",
        body: "Low cards are +1. Middle cards are 0. High cards are −1.\n\nA low card leaving the shoe means more high cards are left, so the count goes up.",
        visual: {
          let columns = UIStackView(arrangedSubviews: [
            Self.valueColumn(card: ("5", .hearts), value: 1, caption: "2 3 4 5 6"),
            Self.valueColumn(card: ("8", .clubs), value: 0, caption: "7 8 9"),
            Self.valueColumn(card: ("K", .spades), value: -1, caption: "10 J Q K A"),
          ])
          columns.axis = .horizontal
          columns.distribution = .fillEqually
          columns.spacing = 12
          return columns
        }),
      Page(
        title: "Keep a running count",
        body: "Start at 0. Add each card's value as you see it. The total is the running count.",
        visual: {
          let cards = Self.row([("K", .spades), ("5", .hearts), ("3", .clubs), ("8", .diamonds)], tags: true)
          let steps = Self.caption("0 → −1 → 0 → +1 → +1", size: 20, weight: .semibold)
          let result = Self.caption("Running count: +1", size: 17, weight: .bold)
          let stack = UIStackView(arrangedSubviews: [cards, steps, result])
          stack.axis = .vertical
          stack.spacing = 14
          stack.alignment = .center
          return stack
        }),
      Page(
        title: "Tips that make it easier",
        body: "• A low card and a high card together cancel out to 0, so count them in pairs.\n\n• Only count cards you can see. The dealer's face-down card counts when it's flipped.\n\n• A new shoe starts at 0, and a full deck always adds up to 0.\n\n• Go slow. Accuracy first, speed later.",
        visual: { UIView() }),
      Page(
        title: "True count (later)",
        body: "Casinos use several decks, so a +6 means less when lots of cards are left. The true count divides the running count by the decks left in the shoe.\n\nYou can turn this on in Count Quiz once the running count feels easy.",
        visual: {
          let stack = UIStackView(arrangedSubviews: [
            Self.caption("+6 ÷ 3 decks left = +2", size: 24, weight: .bold),
            Self.caption("The higher the true count, the better for you.", size: 15, weight: .regular),
          ])
          stack.axis = .vertical
          stack.spacing = 8
          stack.alignment = .center
          return stack
        }),
      Page(
        title: "Practice in three levels",
        body: "1. Card Values: learn each card's value, then count 2, 3, 4 and 6 cards at a glance.\n\n2. Pile Drill: keep a running count through one deck. Pause or reveal the count anytime.\n\n3. Count Quiz: keep the count during real blackjack hands. Cards wait for you to tap Next Card.",
        visual: { UIView() }),
    ]
  }

  private static func caption(_ text: String, size: CGFloat, weight: UIFont.Weight) -> UILabel {
    let label = UILabel()
    label.text = text
    label.font = .monospacedDigitSystemFont(ofSize: size, weight: weight)
    label.textColor = HardwayColors.primaryText
    label.textAlignment = .center
    label.numberOfLines = 0
    return label
  }

  private static func card(_ rank: String, _ suit: PlayingCardView.Suit, height: CGFloat = 80) -> PlayingCardView {
    let view = CountCardFactory.make(
      CountCard(rank: PlayingCardView.Rank(rawValue: rank) ?? .ace, suit: suit), faceUp: true)
    CountCardFactory.fit(view, height: height)
    view.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      view.heightAnchor.constraint(equalToConstant: height),
      view.widthAnchor.constraint(equalToConstant: height * CountCardFactory.aspect),
    ])
    return view
  }

  private static func tag(_ value: Int) -> UILabel {
    let label = UILabel()
    label.text = HiLo.format(value)
    label.font = .monospacedDigitSystemFont(ofSize: 15, weight: .heavy)
    label.textColor = .white
    label.textAlignment = .center
    label.backgroundColor = CountValueTag.color(for: value)
    label.layer.cornerRadius = 11
    label.layer.masksToBounds = true
    label.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      label.widthAnchor.constraint(equalToConstant: 40),
      label.heightAnchor.constraint(equalToConstant: 22),
    ])
    return label
  }

  /// A row of cards, optionally each with its Hi-Lo tag beneath.
  private static func row(_ cards: [(String, PlayingCardView.Suit)], tags: Bool) -> UIView {
    let stack = UIStackView()
    stack.axis = .horizontal
    stack.spacing = 10
    stack.alignment = .center
    for (rank, suit) in cards {
      let cardView = card(rank, suit)
      if tags {
        let value = HiLo.value(of: PlayingCardView.Rank(rawValue: rank) ?? .ace)
        let column = UIStackView(arrangedSubviews: [cardView, tag(value)])
        column.axis = .vertical
        column.spacing = 6
        column.alignment = .center
        stack.addArrangedSubview(column)
      } else {
        stack.addArrangedSubview(cardView)
      }
    }
    let wrapper = UIStackView(arrangedSubviews: [stack])
    wrapper.axis = .vertical
    wrapper.alignment = .center
    return wrapper
  }

  private static func cardGroup(_ rows: [(UIView, String)]) -> UIView {
    let stack = UIStackView()
    stack.axis = .vertical
    stack.spacing = 8
    stack.alignment = .center
    for (index, (row, text)) in rows.enumerated() {
      stack.addArrangedSubview(row)
      stack.addArrangedSubview(caption(text, size: 15, weight: .semibold))
      if index < rows.count - 1 { stack.setCustomSpacing(24, after: stack.arrangedSubviews.last!) }
    }
    return stack
  }

  private static func valueColumn(card c: (String, PlayingCardView.Suit), value: Int, caption text: String) -> UIView {
    let stack = UIStackView(arrangedSubviews: [card(c.0, c.1), tag(value), caption(text, size: 13, weight: .medium)])
    stack.axis = .vertical
    stack.spacing = 8
    stack.alignment = .center
    return stack
  }
}
