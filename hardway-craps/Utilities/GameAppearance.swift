import UIKit

/// Applies one saved appearance choice to every app window.
enum GameAppearance {
    enum Choice: String, CaseIterable {
        case system, light, dark

        var title: String { rawValue.capitalized }

        var style: UIUserInterfaceStyle {
            switch self {
            case .system: .unspecified
            case .light: .light
            case .dark: .dark
            }
        }
    }

    static var choice: Choice {
        get { Choice(rawValue: UserDefaults.standard.string(forKey: "GameAppearanceChoice") ?? "") ?? .system }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "GameAppearanceChoice")
            applyToWindows()
        }
    }

    static var style: UIUserInterfaceStyle { choice.style }

    static func applyToWindows() {
        for scene in UIApplication.shared.connectedScenes {
            guard let scene = scene as? UIWindowScene else { continue }
            for window in scene.windows { window.overrideUserInterfaceStyle = style }
        }
    }

    static func makeMenuButton(onChange: @escaping () -> Void = {}) -> UIButton {
        var configuration = UIButton.Configuration.plain()
        configuration.title = choice.title
        configuration.baseForegroundColor = .systemBlue
        let button = UIButton(configuration: configuration)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.accessibilityIdentifier = "appearanceChoice"
        button.menu = UIMenu(options: .singleSelection, children: Choice.allCases.map { choice in
            UIAction(title: choice.title, state: Self.choice == choice ? .on : .off) { _ in
                Self.choice = choice
                onChange()
            }
        })
        button.showsMenuAsPrimaryAction = true
        button.changesSelectionAsPrimaryAction = true
        return button
    }
}

/// Invalidates dynamic colors when the debug editor changes the palette.
final class GameThemeRevision: UITraitDefinition {
    static let defaultValue = 0
    static let affectsColorAppearance = true
}

extension Notification.Name {
    static let gameThemeDidChange = Notification.Name("gameThemeDidChange")
}
