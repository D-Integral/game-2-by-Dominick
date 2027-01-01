//
//  GameSettings.swift
//  lego-morts-one-3d
//
//  Vision, music, and in-app language (English / French).
//

import Foundation

enum GameSettings {

    static let changed = Notification.Name("GameSettings.changed")

    private static let languageKey = "villageDeads.language"
    private static let visionKey = "villageDeads.vision"
    private static let musicKey = "villageDeads.music"
    private static let musicVolumeKey = "villageDeads.musicVolume"

    /// `en` or `fr`. Defaults to the device language.
    static var language: String {
        get {
            if let saved = UserDefaults.standard.string(forKey: languageKey), saved == "en" || saved == "fr" {
                return saved
            }
            return Locale.preferredLanguages.first?.hasPrefix("fr") == true ? "fr" : "en"
        }
        set {
            UserDefaults.standard.set(newValue == "fr" ? "fr" : "en", forKey: languageKey)
            notify()
        }
    }

    /// 0.6 … 1.8, where 1 is the normal look.
    static var vision: Float {
        get {
            let value = UserDefaults.standard.object(forKey: visionKey) as? Float ?? 1
            return min(1.8, max(0.6, value))
        }
        set {
            UserDefaults.standard.set(min(1.8, max(0.6, newValue)), forKey: visionKey)
            notify()
        }
    }

    static var musicOn: Bool {
        get { UserDefaults.standard.object(forKey: musicKey) as? Bool ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: musicKey)
            notify()
        }
    }

    static var musicVolume: Float {
        get {
            let value = UserDefaults.standard.object(forKey: musicVolumeKey) as? Float ?? 0.45
            return min(1, max(0, value))
        }
        set {
            UserDefaults.standard.set(min(1, max(0, newValue)), forKey: musicVolumeKey)
            notify()
        }
    }

    private static func notify() {
        NotificationCenter.default.post(name: changed, object: nil)
    }
}
