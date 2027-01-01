//
//  L10n.swift
//  lego-morts-one-3d
//
//  Looks up player-facing text in Localizable.strings (English + French).
//  The language comes from Settings, not only from the device.
//

import Foundation

enum L10n {
    static func tr(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: nil, table: nil)
    }

    static func tr(_ key: String, _ args: CVarArg...) -> String {
        String(format: tr(key), locale: Locale(identifier: GameSettings.language), arguments: args)
    }

    private static var bundle: Bundle {
        if let path = Bundle.main.path(forResource: GameSettings.language, ofType: "lproj"),
           let langBundle = Bundle(path: path) {
            return langBundle
        }
        return .main
    }
}
