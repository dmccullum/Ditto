//
//  WidgetSync.swift
//  DittoiOS
//
//  Redraws Ditto's widgets and controls after the app saves or imports
//  changes from iCloud, so a renamed, pinned, or deleted snippet shows up
//  there without waiting for WidgetKit.
//

import Foundation
import SwiftData
import WidgetKit

@MainActor
enum WidgetSync {
    private static var observers: [any NSObjectProtocol] = []
    private static var pendingReload: Task<Void, Never>?

    /// Start watching for saves and iCloud imports. Called once by DittoStore.
    static func start() {
        guard observers.isEmpty else { return }
        for name in [ModelContext.didSave, CloudSync.didImportChanges] {
            observers.append(NotificationCenter.default.addObserver(
                forName: name, object: nil, queue: .main
            ) { _ in
                MainActor.assumeIsolated { scheduleReload() }
            })
        }
    }

    /// Typing in the editor saves in bursts; reload once they settle.
    private static func scheduleReload() {
        pendingReload?.cancel()
        pendingReload = Task {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            WidgetCenter.shared.reloadAllTimelines()
            ControlCenter.shared.reloadAllControls()
        }
    }
}
