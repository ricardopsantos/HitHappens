//
//  String+Extensions.swift
//  HitHappens
//
//  Created by Ricardo Santos on 16/05/2024.
//

import Foundation

public extension String {
    var localized: String { NSLocalizedString(self, comment: "") }
    /// Same as `localized`: when there is no translation, the (english) key is displayed
    var localizedMissing: String { localized }
    /// For texts with values: "%d days".localizedFormat(3)
    func localizedFormat(_ arguments: CVarArg...) -> String {
        String(format: localized, locale: .current, arguments: arguments)
    }
}
