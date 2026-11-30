//
//  TextSharePicker.swift
//  Ditto
//
//  Shows the system share picker for a snippet's text. Used by the card
//  context menu and the Snippet menu, neither of which has a view to anchor
//  a ShareLink to.
//

import AppKit

@MainActor
final class TextSharePicker: NSObject, NSSharingServicePickerDelegate {
    /// Holds the picker (and this delegate) until the user picks a service
    /// or dismisses it.
    private static var current: TextSharePicker?

    private let picker: NSSharingServicePicker

    private init(text: String) {
        picker = NSSharingServicePicker(items: [text])
        super.init()
        picker.delegate = self
    }

    /// Shows the picker over the key window: at the pointer when it is inside
    /// the window (a context menu click), otherwise below the top edge.
    static func show(_ text: String) {
        guard !text.isEmpty,
              let window = NSApp.keyWindow ?? NSApp.mainWindow,
              let view = window.contentView else { return }
        let presenter = TextSharePicker(text: text)
        current = presenter
        let pointer = view.convert(window.mouseLocationOutsideOfEventStream, from: nil)
        let anchor = view.bounds.contains(pointer)
            ? pointer
            : CGPoint(x: view.bounds.midX, y: view.bounds.maxY - 40)
        let rect = NSRect(x: anchor.x, y: anchor.y, width: 1, height: 1)
        presenter.picker.show(relativeTo: rect, of: view, preferredEdge: .minY)
    }

    nonisolated func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker,
                                          didChoose service: NSSharingService?) {
        Task { @MainActor in TextSharePicker.current = nil }
    }
}
