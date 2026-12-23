//
//  L10n.swift
//  lego-morts-one-3d
//
//  Looks up player-facing text in Localizable.strings (English + French).
//

import Foundation

enum L10n {
    static func tr(_ key: String) -> String {
        NSLocalizedString(key, comment: "")
    }

    static func tr(_ key: String, _ args: CVarArg...) -> String {
        String(format: NSLocalizedString(key, comment: ""), locale: .current, arguments: args)
    }
}
