//
//  Created by Ricardo Santos on 01/01/2023.
//  Copyright © 2024 - 2019 Ricardo Santos. All rights reserved.
//

import Foundation
import UIKit
//
import Common
import Core
import Domain

public extension UITestingManager {
    enum Options: String {
        case onUITesting
        case shouldDisableAnimations
        case shouldResetAllContent
        case isOnboardingCompleted
        case firebaseDisabled
        case storeScreenshots

        var enabled: Bool {
            switch self {
            case .onUITesting:
                return Common_Utils.onUnitTests || UITestingManager.enabled(option: self)
            case .firebaseDisabled:
                return UITestingManager.enabled(option: self)
            default:
                guard UITestingManager.enabled(option: .onUITesting) else {
                    return false
                }
                return UITestingManager.enabled(option: self)
            }
        }
    }
}

public enum UITestingManager {
    static func enabled(option: UITestingManager.Options) -> Bool {
        CommandLine.arguments.contains(option.rawValue)
    }

    public static func setup() {
        guard enabled(option: .onUITesting) else {
            return
        }

        if enabled(option: .shouldDisableAnimations) {
            UIView.setAnimationsEnabled(false)
        }

        if enabled(option: .shouldResetAllContent) {
            DependenciesManager.Repository.nonSecureAppPreferences.deleteAll()
            DependenciesManager.Repository.secureAppPreferences.deleteAll()
            DependenciesManager.Repository.dataBaseRepository.trackedEntityDeleteAll()
            var defaultEvents = ModelDto.AppConfigResponse.mock?.hitHappens.defaultEvents ?? []
            if enabled(option: .storeScreenshots) {
                defaultEvents = withRecentDates(defaultEvents)
            }
            defaultEvents.forEach { trackedEntity in
                DependenciesManager.Repository.dataBaseRepository.trackedEntityInsert(trackedEntity: trackedEntity)
            }
            Common.cleanAllData()
        }

        if enabled(option: .isOnboardingCompleted) {
            var nonSecureAppPreferences = DependenciesManager.Repository.nonSecureAppPreferences
            nonSecureAppPreferences.isOnboardingCompleted = true
        }
    }

    /// Moves the sample events so that the last one happened yesterday, and their years to the current one
    private static func withRecentDates(_ entities: [Model.TrackedEntity]) -> [Model.TrackedEntity] {
        guard let last = entities.flatMap({ $0.cascadeEvents ?? [] }).map(\.recordDate).max() else {
            return entities
        }
        let days = Int(Date().timeIntervalSince(last) / 86400) - 1
        let year = "\(Calendar.current.component(.year, from: Date()))"
        return entities.map { entity in
            var entity = entity
            entity.name = entity.name.replacingOccurrences(of: "2024", with: year)
            entity.info = entity.info.replacingOccurrences(of: "2024", with: year)
            entity.cascadeEvents = entity.cascadeEvents?.map { event in
                var event = event
                event.recordDate = event.recordDate.add(days: days)
                return event
            }
            return entity
        }
    }
}
