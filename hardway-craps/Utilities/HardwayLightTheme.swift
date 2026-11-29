import UIKit

struct HardwayLightTheme {
    enum Token: String, CaseIterable {
        case canvas, text, secondaryText, dicePips, betsOnFill
        case tileFill, tileBorder, tileText
        case pressedFill, pressedBorder, pressedText
        case wagerFill, wagerBorder, wagerText
        case disabledFill, disabledBorder, disabledText
        case dropFill, dropBorder, dropText
        case chipFace, chipRing1, chipRing2, chipText, chipSelection
        case wagerChipFace, wagerChipLockedFace, wagerChipText, wagerChipStroke

        var label: String {
            switch self {
            case .canvas: "Table background"
            case .text: "Primary text"
            case .secondaryText: "Secondary text"
            case .dicePips: "Dice pips"
            case .betsOnFill: "Bets ON green"
            case .tileFill: "Resting fill"
            case .tileBorder: "Resting border"
            case .tileText: "Resting text"
            case .pressedFill: "Pressed fill"
            case .pressedBorder: "Pressed border"
            case .pressedText: "Pressed text"
            case .wagerFill: "Wager placed fill"
            case .wagerBorder: "Wager placed border"
            case .wagerText: "Wager placed text"
            case .disabledFill: "Disabled fill"
            case .disabledBorder: "Disabled border"
            case .disabledText: "Disabled text"
            case .dropFill: "Drag over fill"
            case .dropBorder: "Drag over border"
            case .dropText: "Drag over text"
            case .chipFace: "Chip face"
            case .chipRing1: "Chip ring 1"
            case .chipRing2: "Chip ring 2"
            case .chipText: "Chip value"
            case .chipSelection: "Chip selection dot"
            case .wagerChipFace: "Wager chip face"
            case .wagerChipLockedFace: "Locked wager chip face"
            case .wagerChipText: "Wager chip value"
            case .wagerChipStroke: "Wager chip stroke"
            }
        }
    }

    // Packed sRGB values in RRGGBBAA order.
    static let light = HardwayLightTheme(colors: [
        .canvas: 0xEAEAEAFF,
        .text: 0x262626FF,
        .secondaryText: 0x5D5D5DFF,
        .dicePips: 0x5C5C5CFF,
        .betsOnFill: 0x287D51FF,
        .tileFill: 0xFAFAFAFF,
        .tileBorder: 0xD9D9D9FF,
        .tileText: 0x262626FF,
        .pressedFill: 0xE3E3E3FF,
        .pressedBorder: 0xA3A3A3FF,
        .pressedText: 0x262626FF,
        .wagerFill: 0xF7F7F7FF,
        .wagerBorder: 0xB8B8B8FF,
        .wagerText: 0x262626FF,
        .disabledFill: 0xF5F5F5FF,
        .disabledBorder: 0xE2E2E2FF,
        .disabledText: 0x7A7A7AFF,
        .dropFill: 0xE4E4E4FF,
        .dropBorder: 0x858585FF,
        .dropText: 0x363636FF,
        .chipFace: 0x2C84B0FF,
        .chipRing1: 0x96D0EDFF,
        .chipRing2: 0x3B97C4FF,
        .chipText: 0x7BD3FFFF,
        .chipSelection: 0xFFCC00FF,
        .wagerChipFace: 0xFAF9F5FF,
        .wagerChipLockedFace: 0xF0EEE8FF,
        .wagerChipText: 0x353535FF,
        .wagerChipStroke: 0xBDBAB3FF,
    ])

    static var current: HardwayLightTheme = {
        var theme = light
        #if DEBUG
        let draft = UserDefaults.standard.dictionary(forKey: "CrapsLightThemeDraft") ?? [:]
        // The neutral palette replaces earlier surface drafts once. Subsequent edits are preserved.
        let neutralTokens: Set<Token> = [
            .canvas, .text, .secondaryText, .dicePips,
            .tileFill, .tileBorder, .tileText,
            .pressedFill, .pressedBorder, .pressedText,
            .wagerFill, .wagerBorder, .wagerText,
            .disabledFill, .disabledBorder, .disabledText,
            .dropFill, .dropBorder, .dropText,
            .wagerChipFace, .wagerChipLockedFace, .wagerChipText,
        ]
        let revision = UserDefaults.standard.integer(forKey: "LightThemePaletteRevision")
        let needsNeutralPalette = revision < 2
        let needsIvoryChips = revision < 3
        let needsSelectorPalette = revision < 4
        let selectorTokens: Set<Token> = [.chipFace, .chipRing1, .chipRing2, .chipText]
        let wagerTokens: Set<Token> = [.wagerChipFace, .wagerChipLockedFace, .wagerChipText, .wagerChipStroke]
        let previousChipDefaults: [Token: Set<UInt32>] = [
            .chipSelection: [0x9A7900FF],
            .chipFace: [0x143C50FF, 0xD4EFF8FF], .chipRing1: [0x0096C8FF, 0x4196B3FF],
            .chipRing2: [0x64DCFFFF, 0xE5F7FFFF], .chipText: [0x96F0FFFF, 0x153E50FF],
            .wagerChipFace: [0x292D33FF, 0xE0EAF4FF], .wagerChipLockedFace: [0xCCD9E8FF],
            .wagerChipText: [0xFFFF49FF, 0x203D57FF],
        ]
        for token in Token.allCases {
            if needsNeutralPalette && neutralTokens.contains(token) { continue }
            if needsIvoryChips && wagerTokens.contains(token) { continue }
            if needsSelectorPalette && selectorTokens.contains(token) { continue }
            if let hex = draft[token.rawValue] as? String, let value = UInt32(hex, radix: 16) {
                if previousChipDefaults[token]?.contains(value) != true {
                    theme.colors[token] = value
                }
            }
        }
        if needsNeutralPalette || needsIvoryChips || needsSelectorPalette {
            if !draft.isEmpty {
                let updatedDraft = Dictionary(uniqueKeysWithValues: theme.colors.map {
                    ($0.key.rawValue, String(format: "%08X", $0.value))
                })
                UserDefaults.standard.set(updatedDraft, forKey: "CrapsLightThemeDraft")
            }
            if needsSelectorPalette {
                UserDefaults.standard.set(false, forKey: "LightThemeChipPaletteOverride")
            }
            UserDefaults.standard.set(4, forKey: "LightThemePaletteRevision")
        }
        #endif
        return theme
    }()

    var colors: [Token: UInt32]

    func color(_ token: Token) -> UIColor {
        let value = colors[token] ?? Self.light.colors[token] ?? 0
        return UIColor(
            red: CGFloat((value >> 24) & 255) / 255,
            green: CGFloat((value >> 16) & 255) / 255,
            blue: CGFloat((value >> 8) & 255) / 255,
            alpha: CGFloat(value & 255) / 255
        )
    }

    var wagerChip: SmallBetChip.Appearance {
        SmallBetChip.Appearance(
            face: color(.wagerChipFace),
            lockedFace: color(.wagerChipLockedFace),
            text: color(.wagerChipText),
            stroke: color(.wagerChipStroke)
        )
    }

    var chips: ChipColorSet {
        ChipColorSet(
            name: "Light Preview",
            backgroundColor: color(.chipFace),
            ring1Color: color(.chipRing1),
            ring2Color: color(.chipRing2),
            textColor: color(.chipText),
            adaptsToAppearance: false
        )
    }
}
