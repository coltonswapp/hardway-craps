//
//  HardwayColors.swift
//  hardway-craps
//
//  Created by Colton Swapp on 12/22/25.
//

import UIKit.UIColor

struct HardwayColors {
    static func adaptive(_ token: HardwayLightTheme.Token, dark: UIColor) -> UIColor {
        return UIColor { traits in
            _ = traits[GameThemeRevision.self]
            return traits.userInterfaceStyle == .light ? HardwayLightTheme.current.color(token) : dark
        }
    }

    static let canvas = adaptive(.canvas, dark: .black)
    static let primaryButtonSurface = UIColor { traits in
        traits.userInterfaceStyle == .light ? .black : whiteSurface
    }
    static let primaryButtonForeground = UIColor { traits in
        traits.userInterfaceStyle == .light ? .white : suitBlack
    }
    static let primaryText = adaptive(.text, dark: .white)
    static let controlBorder = adaptive(.tileBorder, dark: UIColor(white: 155 / 255, alpha: 0.18))
    static let dicePips = adaptive(.dicePips, dark: .black)
    static let accent = yellow
    static let winResult = adaptive(.betsOnFill, dark: yellow)
    static let diceFace = UIColor { traits in
        traits.userInterfaceStyle == .light ? UIColor(white: 0.98, alpha: 1) : UIColor(white: 0.2, alpha: 1)
    }

    
    static let surfaceGray: UIColor = adaptive(.tileFill, dark: UIColor(red: 37/255, green: 37/255, blue: 37/255, alpha: 1.0))
    static let surfaceDropZone: UIColor = adaptive(.dropFill, dark: UIColor(red: 51/255, green: 51/255, blue: 51/255, alpha: 1.0))
    static let betGray: UIColor = adaptive(.wagerChipFace, dark: UIColor(red: 76/255, green: 76/255, blue: 76/255, alpha: 1.0))
    static let label: UIColor = adaptive(.secondaryText, dark: UIColor(red: 155/255, green: 155/255, blue: 155/255, alpha: 1.0))
    static let yellow = UIColor { traits in
        traits.userInterfaceStyle == .light
            ? UIColor.systemYellow.resolvedColor(with: traits)
            : UIColor(red: 1, green: 1, blue: 73/255, alpha: 1)
    }
    
    static let offBlack: UIColor = adaptive(.tileBorder, dark: UIColor(red: 60/255, green: 60/255, blue: 60/255, alpha: 1.0))
    
    static let suitBlack: UIColor = UIColor(red: 65/255, green: 65/255, blue: 65/255, alpha: 1.0)
    static let suitRed: UIColor = UIColor(red: 211/255, green: 94/255, blue: 94/255, alpha: 1.0)
    static let whiteSurface: UIColor = UIColor(red: 244/255, green: 244/255, blue: 244/255, alpha: 1.0)
    static let surfaceWhite: UIColor = whiteSurface
    
    static let green = adaptive(.betsOnFill, dark: UIColor(red: 30/255, green: 87/255, blue: 54/255, alpha: 1))

    // Multiplayer chip styles (text and stroke per player color)
    static let hardwaysYellow: UIColor = yellow
    static let mpChipYellowStroke: UIColor = UIColor { traits in
        traits.userInterfaceStyle == .light
            ? UIColor(red: 133/255, green: 112/255, blue: 37/255, alpha: 1)
            : UIColor(red: 99/255, green: 99/255, blue: 41/255, alpha: 1.0)
    }
    static let mpChipRedText: UIColor = UIColor { traits in
        traits.userInterfaceStyle == .light
            ? UIColor(red: 165/255, green: 43/255, blue: 43/255, alpha: 1)
            : UIColor(red: 255/255, green: 77/255, blue: 77/255, alpha: 1.0)
    }
    static let mpChipRedStroke: UIColor = UIColor { traits in
        traits.userInterfaceStyle == .light
            ? UIColor(red: 169/255, green: 73/255, blue: 73/255, alpha: 1)
            : UIColor(red: 119/255, green: 66/255, blue: 66/255, alpha: 1.0)
    }
    static let mpChipBlueText: UIColor = UIColor { traits in
        traits.userInterfaceStyle == .light
            ? UIColor(red: 27/255, green: 99/255, blue: 143/255, alpha: 1)
            : UIColor(red: 67/255, green: 183/255, blue: 255/255, alpha: 1.0)
    }
    static let mpChipBlueStroke: UIColor = UIColor { traits in
        traits.userInterfaceStyle == .light
            ? UIColor(red: 61/255, green: 121/255, blue: 155/255, alpha: 1)
            : UIColor(red: 52/255, green: 128/255, blue: 165/255, alpha: 1.0)
    }
    static let mpChipGreenText: UIColor = UIColor { traits in
        traits.userInterfaceStyle == .light
            ? UIColor(red: 28/255, green: 111/255, blue: 72/255, alpha: 1)
            : UIColor(red: 40/255, green: 185/255, blue: 114/255, alpha: 1.0)
    }
    static let mpChipGreenStroke: UIColor = UIColor { traits in
        traits.userInterfaceStyle == .light
            ? UIColor(red: 65/255, green: 123/255, blue: 87/255, alpha: 1)
            : UIColor(red: 65/255, green: 117/255, blue: 65/255, alpha: 1.0)
    }
}
