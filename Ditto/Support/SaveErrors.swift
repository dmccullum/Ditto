//
//  SaveErrors.swift
//  Ditto
//
//  Saves the library and tells the user when that fails, instead of the
//  change quietly not sticking.
//

import AppKit
import SwiftData
import os

extension ModelContext {
    /// Saves; on failure logs the error and shows one alert (further failures
    /// while it's open are only logged). Returns whether the save succeeded.
    @discardableResult
    func saveReportingErrors() -> Bool {
        do {
            try save()
            return true
        } catch {
            SaveErrorAlert.report(error)
            return false
        }
    }
}

@MainActor
private enum SaveErrorAlert {
    nonisolated static let log = Logger(subsystem: "com.danielmccullum.ditto", category: "Save")
    static var isShowing = false

    nonisolated static func report(_ error: Error) {
        let message = error.localizedDescription
        log.error("Couldn't save: \(message, privacy: .public)")
        // Defer so the alert never runs modally inside a SwiftUI update.
        DispatchQueue.main.async {
            MainActor.assumeIsolated { show(message) }
        }
    }

    static func show(_ message: String) {
        guard !isShowing else { return }
        isShowing = true
        defer { isShowing = false }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Ditto couldn't save your changes"
        alert.informativeText = "\(message)\n\nYour last change may be lost when Ditto quits."
        alert.runModal()
    }
}
