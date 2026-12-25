//
//  CountTrainerControls.swift
//  hardway-craps
//
//  The trainer's bottom bar, laid out like the card games: stats where the balance and
//  chips sit, and grey action buttons in the bottom-right corner (UTH's 98pt area).
//

import UIKit

final class CountTrainerControls: UIView {
  struct Action {
    let title: String
    let id: String
    let handler: () -> Void
  }

  static let height: CGFloat = 98

  private let scoreLabel = UILabel()
  private let detailLabel = UILabel()
  private let actionArea = UIView()
  private let timerBar = UIProgressView(progressViewStyle: .bar)
  private var actionWidth: NSLayoutConstraint!
  private var buttons: [ActionButton] = []
  private var actionButtons: [ActionButton] = []
  private var choices: [Int] = []
  private var onAnswer: ((Int?, TimeInterval) -> Void)?
  private var actions: [Action] = []
  private var askedAt = Date()
  private var timer: Timer?

  override init(frame: CGRect) {
    super.init(frame: frame)
    translatesAutoresizingMaskIntoConstraints = false
    setup()
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  deinit {
    timer?.invalidate()
  }

  /// Pins to the bottom of `parent` like GameplayBottomBar.
  func install(in parent: UIView) {
    parent.addSubview(self)
    let safe = parent.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
      trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
      bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -8),
      heightAnchor.constraint(equalToConstant: Self.height),
    ])
  }

  private func setup() {
    // Same type as the balance ($195) and the hand labels under the cards.
    scoreLabel.font = .systemFont(ofSize: 18, weight: .regular)
    scoreLabel.textColor = HardwayColors.primaryText
    scoreLabel.accessibilityIdentifier = "countTrainer.score"
    detailLabel.font = .systemFont(ofSize: 14, weight: .medium)
    detailLabel.textColor = HardwayColors.label
    detailLabel.numberOfLines = 2
    let left = UIStackView(arrangedSubviews: [scoreLabel, detailLabel])
    left.axis = .vertical
    left.spacing = 4
    left.alignment = .leading
    left.translatesAutoresizingMaskIntoConstraints = false

    actionArea.translatesAutoresizingMaskIntoConstraints = false
    timerBar.translatesAutoresizingMaskIntoConstraints = false
    timerBar.progressTintColor = HardwayColors.yellow
    timerBar.trackTintColor = HardwayColors.label.withAlphaComponent(0.2)
    timerBar.layer.cornerRadius = 2
    timerBar.clipsToBounds = true
    timerBar.isHidden = true

    for v in [left, actionArea, timerBar] as [UIView] { addSubview(v) }
    actionWidth = actionArea.widthAnchor.constraint(equalToConstant: 120)
    NSLayoutConstraint.activate([
      left.leadingAnchor.constraint(equalTo: leadingAnchor),
      left.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
      left.trailingAnchor.constraint(lessThanOrEqualTo: actionArea.leadingAnchor, constant: -12),

      actionArea.trailingAnchor.constraint(equalTo: trailingAnchor),
      actionArea.topAnchor.constraint(equalTo: topAnchor),
      actionArea.bottomAnchor.constraint(equalTo: bottomAnchor),
      actionWidth,

      timerBar.leadingAnchor.constraint(equalTo: actionArea.leadingAnchor),
      timerBar.trailingAnchor.constraint(equalTo: actionArea.trailingAnchor),
      timerBar.bottomAnchor.constraint(equalTo: actionArea.topAnchor, constant: -6),
      timerBar.heightAnchor.constraint(equalToConstant: 4),
    ])
  }

  // MARK: - Stats

  func setScore(correct: Int, asked: Int, streak: Int) {
    scoreLabel.text = asked == 0 ? "0 / 0" : "\(correct) / \(asked)"
    detailLabel.text = "Streak \(streak)"
  }

  func setScoreText(_ score: String, detail: String) {
    scoreLabel.text = score
    detailLabel.text = detail
  }

  // MARK: - Buttons

  private func makeButton(_ title: String) -> ActionButton {
    let button = ActionButton(title: title)
    button.titleLabel?.numberOfLines = 2
    button.titleLabel?.textAlignment = .center
    // ActionButton pins itself to 45pt for Blackjack's stack; the layout here sets heights.
    button.constraints
      .filter { $0.firstAttribute == .height && $0.secondItem == nil }
      .forEach { $0.isActive = false }
    return button
  }

  private func clear() {
    timer?.invalidate()
    timerBar.isHidden = true
    onAnswer = nil
    actionArea.subviews.forEach { $0.removeFromSuperview() }
    buttons = []
    actionButtons = []
  }

  private func layout(_ views: [UIView], columns: Int, width: CGFloat) {
    actionWidth.constant = width
    let rows = Int(ceil(Double(views.count) / Double(columns)))
    let outer = UIStackView()
    outer.axis = .vertical
    outer.spacing = 8
    outer.distribution = .fillEqually
    outer.translatesAutoresizingMaskIntoConstraints = false
    for r in 0..<rows {
      let row = UIStackView(arrangedSubviews: Array(views[(r * columns)..<min(views.count, (r + 1) * columns)]))
      row.axis = .horizontal
      row.spacing = 8
      row.distribution = .fillEqually
      outer.addArrangedSubview(row)
    }
    actionArea.addSubview(outer)
    NSLayoutConstraint.activate([
      outer.topAnchor.constraint(equalTo: actionArea.topAnchor),
      outer.bottomAnchor.constraint(equalTo: actionArea.bottomAnchor),
      outer.leadingAnchor.constraint(equalTo: actionArea.leadingAnchor),
      outer.trailingAnchor.constraint(equalTo: actionArea.trailingAnchor),
    ])
    for view in views {
      view.alpha = 0
    }
    UIView.animate(withDuration: 0.2) { views.forEach { $0.alpha = 1 } }
  }

  /// One button (120 wide, like Deal / New Hand) or two side by side (196, like Play / Check).
  func show(_ actions: [Action]) {
    clear()
    self.actions = actions
    let views = actions.enumerated().map { index, action -> ActionButton in
      let button = makeButton(action.title)
      button.tag = index
      button.accessibilityIdentifier = action.id
      button.addTarget(self, action: #selector(actionTapped(_:)), for: .touchUpInside)
      return button
    }
    actionButtons = views
    layout(views, columns: views.count, width: views.count == 1 ? 120 : 196)
  }

  /// Retitles a button shown by `show(_:)` (e.g. Pause ↔ Resume).
  func setTitle(_ title: String, forActionAt index: Int) {
    guard actionButtons.indices.contains(index) else { return }
    actionButtons[index].setTitle(title, for: .normal)
  }

  func hideActions() {
    clear()
  }

  /// Whether a single action (Deal / Next) is waiting, so a tap on the table can press it.
  var hasSingleAction: Bool { actions.count == 1 && onAnswer == nil && !actionArea.subviews.isEmpty }

  func triggerSingleAction() {
    guard hasSingleAction, let action = actions.first else { return }
    HapticsHelper.lightHaptic()
    clear()
    actions = []
    action.handler()
  }

  @objc private func actionTapped(_ sender: UIButton) {
    guard actions.indices.contains(sender.tag) else { return }
    let action = actions[sender.tag]
    if actions.count == 1 {
      clear()
      actions = []
    }
    action.handler()
  }

  // MARK: - Choices

  /// Three choices sit side by side like UTH's Play / Check; four stack 2×2 like
  /// Blackjack's Stand / Double.
  func showChoices(
    _ values: [Int], timerSeconds: Int, onAnswer: @escaping (_ choice: Int?, _ answerTime: TimeInterval) -> Void
  ) {
    clear()
    actions = []
    choices = values
    self.onAnswer = onAnswer
    buttons = values.enumerated().map { index, value in
      let button = makeButton(HiLo.format(value))
      button.titleLabel?.font = .monospacedDigitSystemFont(ofSize: 20, weight: .semibold)
      button.tag = index
      button.accessibilityIdentifier = "countTrainer.choice.\(index)"
      button.accessibilityValue = String(value)
      button.addTarget(self, action: #selector(choiceTapped(_:)), for: .touchUpInside)
      return button
    }
    let columns = values.count <= 3 ? values.count : 2
    layout(buttons, columns: columns, width: values.count <= 3 ? CGFloat(values.count) * 76 + CGFloat(values.count - 1) * 8 : 236)
    askedAt = Date()
    startTimer(seconds: TimeInterval(timerSeconds))
  }

  private func startTimer(seconds: TimeInterval) {
    guard seconds > 0 else { return }
    timerBar.isHidden = false
    timerBar.progress = 1
    timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] timer in
      guard let self else {
        timer.invalidate()
        return
      }
      let elapsed = Date().timeIntervalSince(self.askedAt)
      self.timerBar.progress = Float(max(0, 1 - elapsed / seconds))
      self.timerBar.progressTintColor = elapsed > seconds * 0.7 ? .systemRed : HardwayColors.yellow
      if elapsed >= seconds {
        timer.invalidate()
        self.submit(nil)
      }
    }
  }

  @objc private func choiceTapped(_ sender: UIButton) {
    guard choices.indices.contains(sender.tag) else { return }
    submit(choices[sender.tag])
  }

  private func submit(_ choice: Int?) {
    guard let onAnswer else { return }
    self.onAnswer = nil
    timer?.invalidate()
    timerBar.isHidden = true
    buttons.forEach { $0.isEnabled = false }
    onAnswer(choice, Date().timeIntervalSince(askedAt))
  }

  /// Colors the answer: green for the right one, red for a wrong pick, the rest fade.
  func markResult(chosen: Int?, correct: Int) {
    for (button, value) in zip(buttons, choices) {
      UIView.animate(withDuration: 0.2) {
        if value == correct {
          button.backgroundColor = .systemGreen
          button.layer.borderColor = UIColor.systemGreen.cgColor
          button.setTitleColor(.white, for: .disabled)
        } else if value == chosen {
          button.backgroundColor = .systemRed
          button.layer.borderColor = UIColor.systemRed.cgColor
          button.setTitleColor(.white, for: .disabled)
        } else {
          button.alpha = 0.35
        }
      }
    }
    if chosen == correct { HapticsHelper.successHaptic() } else { HapticsHelper.failureHaptic() }
  }
}

/// UTH's "?" explain button, used to open the breakdown sheet after a miss.
final class CountExplainButton: UIButton {
  init() {
    super.init(frame: .zero)
    let config = UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
    setImage(UIImage(systemName: "questionmark.circle", withConfiguration: config), for: .normal)
    tintColor = HardwayColors.label
    translatesAutoresizingMaskIntoConstraints = false
    accessibilityLabel = "Show the breakdown"
    accessibilityIdentifier = "countTrainer.breakdown"
    NSLayoutConstraint.activate([
      widthAnchor.constraint(equalToConstant: 32),
      heightAnchor.constraint(equalToConstant: 32),
    ])
    setVisible(false, animated: false)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func setVisible(_ visible: Bool, animated: Bool = true) {
    if visible { isHidden = false }
    let changes = { self.alpha = visible ? 1 : 0 }
    guard animated else {
      changes()
      isHidden = !visible
      return
    }
    UIView.animate(withDuration: 0.2, animations: changes) { _ in
      if !visible { self.isHidden = true }
    }
  }
}

/// UTH's hand-name label style: 14pt medium secondary text under a row of cards.
func makeCountHandLabel() -> UILabel {
  let label = UILabel()
  label.text = " "
  label.font = .systemFont(ofSize: 14, weight: .medium)
  label.textColor = HardwayColors.label
  label.textAlignment = .center
  label.numberOfLines = 2
  return label
}
