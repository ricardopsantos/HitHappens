//
//  TrackerInsights+Extensions.swift
//  HitHappens
//

import Foundation
//
import Common
import Domain

enum InsightsText {
    static func duration(days: Int) -> String {
        switch days {
        case 1: "1 day".localizedMissing
        case ..<14: "%d days".localizedFormat(days)
        case ..<60: "%d weeks".localizedFormat(Int((Double(days) / 7).rounded()))
        case 730...: "%d years".localizedFormat(Int((Double(days) / 365.25).rounded()))
        default: "%d months".localizedFormat(Int((Double(days) / 30.44).rounded()))
        }
    }

    static func ago(days: Int) -> String {
        switch days {
        case ...0: "Today".localizedMissing
        case 1: "Yesterday".localizedMissing
        default: "%@ ago".localizedFormat(duration(days: days))
        }
    }

    static func every(days: Int) -> String {
        days == 1 ? "Every day".localizedMissing : "Every %@".localizedFormat(duration(days: days))
    }
}

extension Model.TrackerInsights {
    var lastText: String? {
        daysSinceLast.map(InsightsText.ago)
    }

    var usualText: String? {
        usualIntervalDays.map(InsightsText.every)
    }

    var thisMonthText: String {
        let previous = countPreviousMonthSamePeriod
        guard previous > 0 else { return "\(countThisMonth)" }
        if countThisMonth == previous {
            return "%d (same as last month by this day)".localizedFormat(countThisMonth)
        }
        return "%d (%d last month by this day)".localizedFormat(countThisMonth, previous)
    }
}
