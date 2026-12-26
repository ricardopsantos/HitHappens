//
//  V.ShareSheet.swift
//  HitHappens
//

import SwiftUI
import UIKit

struct ShareSheet: UIViewControllerRepresentable {
    struct File: Identifiable {
        let url: URL
        var id: URL { url }
    }

    let file: File

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [file.url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
