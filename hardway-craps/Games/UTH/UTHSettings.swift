//
//  UTHSettings.swift
//  hardway-craps
//
//  Settings keys, model, and persistence for Ultimate Texas Hold'em.
//

import Foundation

enum UTHSettingsKeys {
  static let showHandNames = "UTHShowHandNames"
  static let showTrips = "UTHShowTrips"
  static let gameSpeed = "UTHGameSpeed"
  static let autoRebet = "UTHAutoRebet"
}

struct UTHSettings: Equatable {
  var showHandNames: Bool = true
  var showTrips: Bool = true
  /// 0.5 (slow) to 2.0 (fast); 1 is normal.
  var gameSpeed: Double = 1.0
  var autoRebet: Bool = true

  static let defaultSettings = UTHSettings()

  static func load(from defaults: UserDefaults = .standard) -> UTHSettings {
    func bool(_ key: String, _ fallback: Bool) -> Bool {
      defaults.object(forKey: key) == nil ? fallback : defaults.bool(forKey: key)
    }
    let d = defaultSettings
    return UTHSettings(
      showHandNames: bool(UTHSettingsKeys.showHandNames, d.showHandNames),
      showTrips: bool(UTHSettingsKeys.showTrips, d.showTrips),
      gameSpeed: defaults.object(forKey: UTHSettingsKeys.gameSpeed) == nil
        ? d.gameSpeed : min(2, max(0.5, defaults.double(forKey: UTHSettingsKeys.gameSpeed))),
      autoRebet: bool(UTHSettingsKeys.autoRebet, d.autoRebet)
    )
  }

  func save(to defaults: UserDefaults = .standard) {
    defaults.set(showHandNames, forKey: UTHSettingsKeys.showHandNames)
    defaults.set(showTrips, forKey: UTHSettingsKeys.showTrips)
    defaults.set(gameSpeed, forKey: UTHSettingsKeys.gameSpeed)
    defaults.set(autoRebet, forKey: UTHSettingsKeys.autoRebet)
  }
}
