//
//  HitHappensShortcuts.swift
//  HitHappens
//

import AppIntents

/// Makes the intent available on Siri, Spotlight and the Shortcuts app without any setup by the user
struct HitHappensShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogOccurrenceIntent(),
            phrases: [
                "Log \(\.$tracker) in \(.applicationName)",
                "Log an event in \(.applicationName)"
            ],
            shortTitle: "Log event",
            systemImageName: "plus.circle"
        )
    }
}
