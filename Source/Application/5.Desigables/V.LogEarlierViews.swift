//
//  V.LogEarlierViews.swift
//  HitHappens
//

import SwiftUI
//
import Common
import DesignSystem

/// Options when pressing and holding a counter, for something that happened earlier
struct LogEarlierMenu: View {
    let onSelect: (Date) -> Void
    let onPickDate: () -> Void

    var body: some View {
        Button {
            onSelect(Date().addingTimeInterval(-60 * 60))
        } label: {
            Label("1 hour ago".localizedMissing, systemImage: "clock.arrow.circlepath")
        }
        Button {
            onSelect(Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date())
        } label: {
            Label("Yesterday".localizedMissing, systemImage: "calendar.badge.clock")
        }
        Button(action: onPickDate) {
            Label("Choose date and time...".localizedMissing, systemImage: "calendar")
        }
    }
}

struct LogEarlierPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()
    let onConfirm: (Date) -> Void

    var body: some View {
        NavigationStack {
            DatePicker("", selection: $date, in: ...Date())
                .datePickerStyle(.graphical)
                .labelsHidden()
                .padding(.horizontal, SizeNames.defaultMargin)
                .navigationTitle("When did it happen?".localizedMissing)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel".localizedMissing) { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Add".localizedMissing) {
                            onConfirm(date)
                            dismiss()
                        }
                    }
                }
        }
        .presentationDetents([.height(560), .large]) // On .medium the time is hidden
    }
}
