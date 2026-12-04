//
//  SettingsView.swift
//  Ditto
//
//  The Settings (⌘,) window.
//

import SwiftUI
import SwiftData
import DMKit

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Query private var snippets: [Snippet]
    @Query private var categories: [Category]
    @State private var launchAtLogin = LoginItem.isEnabled

    private var totalCopies: Int { snippets.reduce(0) { $0 + $1.copyCount } }

    /// Open a fresh copy of Ditto, then quit this one, so the store reopens
    /// with the new iCloud setting.
    private func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, _ in
            Task { @MainActor in NSApp.terminate(nil) }
        }
    }

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section("Library") {
                LabeledContent("Snippets", value: snippets.count.formatted())
                LabeledContent("Categories", value: categories.count.formatted())
                LabeledContent("Copies", value: totalCopies.formatted())
            }

            Section {
                @Bindable var cloudSync = CloudSync.shared
                Toggle("Sync with iCloud", isOn: $cloudSync.isEnabled)
                if cloudSync.needsRelaunch {
                    LabeledContent(cloudSync.isEnabled ? "Turns on when Ditto relaunches." : "Turns off when Ditto relaunches.") {
                        Button("Relaunch Now") { relaunch() }
                    }
                } else if cloudSync.isEnabled {
                    LabeledContent("Status", value: cloudSync.summary)
                }
            } header: {
                Text("iCloud")
            } footer: {
                Text(CloudSync.shared.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("General") {
                Toggle("Open at Login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        LoginItem.setEnabled(enabled)
                    }
            }

            Section("Shared Links") {
                Picker("Imported snippets", selection: $settings.linkCategoryBehavior) {
                    ForEach(LinkCategoryBehavior.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
                Text("When you open a ditto:// link, choose whether to keep the snippet's original category or add it as uncategorized.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: DMLayout.settingsWidth)
        .fixedSize(horizontal: false, vertical: true)
    }
}

#Preview {
    SettingsView()
        .environment(AppSettings())
        .modelContainer(for: [Snippet.self, Category.self], inMemory: true)
}
