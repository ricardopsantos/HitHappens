//
//  NonSecureAppPreferences.swift
//  HitHappens
//
//  Created by Ricardo Santos on 03/01/24.
//

import Foundation
import Combine
//
import Domain
import Common

// MARK: - NonSecureAppPreferences
public class NonSecureAppPreferences {
    public static let shared = NonSecureAppPreferences()

    fileprivate var output = PassthroughSubject<NonSecureAppPreferencesOutputActions, Never>()

    fileprivate var cachedBundleIdentifier: String?
    fileprivate var targetEnv: String {
        guard let value = (Bundle.main.infoDictionary?["TARGET_ENVIRONMENT"] as? String)?
            .replacingOccurrences(of: "\\", with: "") else {
            return ""
        }
        return value
    }

    fileprivate var defaults: UserDefaults {
        if let appGroup = cachedBundleIdentifier, !appGroup.isEmpty,
           let custom = UserDefaults(suiteName: appGroup) {
            return custom
        } else {
            if let appGroup = Bundle.main.bundleIdentifier {
                let fullIdentifier = appGroup + "_" + targetEnv.lowercased()
                cachedBundleIdentifier = fullIdentifier
                return UserDefaults(suiteName: fullIdentifier) ?? .standard
            } else {
                return .standard
            }
        }
    }

    fileprivate func setBool(_ key: NonSecureAppPreferencesKey, _ value: Bool?) {
        defaults.setValue(value, forKey: key.rawValue)
        defaults.synchronize()
        output.send(.changedKey(key: key))
    }

    fileprivate func setString(_ key: NonSecureAppPreferencesKey, _ value: String?) {
        defaults.setValue(value, forKey: key.rawValue)
        defaults.synchronize()
        output.send(.changedKey(key: key))
    }
}

extension NonSecureAppPreferences: NonSecureAppPreferencesProtocol {
    public func output(_ filter: [NonSecureAppPreferencesOutputActions] = []) -> AnyPublisher<NonSecureAppPreferencesOutputActions, Never> {
        if filter.isEmpty {
            return output.eraseToAnyPublisher()
        } else {
            return output
                .filter { action in
                    filter.contains { $0 == action }
                }
                .eraseToAnyPublisher()
        }
    }

    public var nonSecureUserDefaults: UserDefaults {
        defaults
    }

    public func deleteAll() {
        NonSecureAppPreferencesKey.allCases.forEach { key in
            defaults.removeObject(forKey: key.rawValue)
            output.send(.changedKey(key: key))
        }
        output.send(.deletedAll)
        defaults.synchronize()
    }

    public var isOnboardingCompleted: Bool {
        get { defaults.bool(forKey: NonSecureAppPreferencesKey.isOnboardingCompleted.rawValue) }
        set { setBool(.isOnboardingCompleted, newValue) }
    }

    public var overdueReminderTrackerIds: [String] {
        get { defaults.stringArray(forKey: NonSecureAppPreferencesKey.overdueReminderTrackerIds.rawValue) ?? [] }
        set {
            defaults.setValue(newValue, forKey: NonSecureAppPreferencesKey.overdueReminderTrackerIds.rawValue)
            output.send(.changedKey(key: .overdueReminderTrackerIds))
        }
    }

    public var selectedAppearance: String? {
        get { defaults.string(forKey: NonSecureAppPreferencesKey.selectedAppearance.rawValue) }
        set {
            if let newValue = newValue, Common.InterfaceStyle(rawValue: newValue) == nil {
                fatalError("Invalid value: \(newValue)")
            }
            setString(.selectedAppearance, newValue)
        }
    }
}
