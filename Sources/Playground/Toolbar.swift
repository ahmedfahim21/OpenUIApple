import AppKit
import QuartzCore

extension Studio: NSToolbarDelegate, NSToolbarItemValidation {
    /// Restoring a recorded example means nothing for a fresh answer.
    func validateToolbarItem(_ item: NSToolbarItem) -> Bool {
        switch item.itemIdentifier.rawValue {
        case "reset": return source == .saved && live == nil
        case "destinations": return canExport
        default: return true
        }
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.toggleSidebar, .sidebarTrackingSeparator, .flexibleSpace, .init("destination"), .flexibleSpace, .init("source"), .init("ask"), .init("speed"), .init("play"), .init("reset"), .init("destinations"), .init("inspector")]
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier id: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        if id.rawValue == "destinations" {
            let choices = NSMenuToolbarItem(itemIdentifier: id)
            choices.label = "Use answer"
            choices.toolTip = "Save a PDF, preview widgets, export tables or open places"
            choices.image = NSImage(systemSymbolName: "square.and.arrow.up", accessibilityDescription: "Use answer")
            choices.menu = destinationsMenu()
            choices.showsIndicator = true
            return choices
        }
        let item = NSToolbarItem(itemIdentifier: id)
        switch id.rawValue {
        case "destination": item.view = targets; item.label = "Destination"
        case "source": item.view = sourceControl; item.label = "Answer source"
        case "ask": item.view = askField; item.label = "Ask a model"
        case "speed": item.view = speeds; item.label = "Stream speed"
        case "play": item.view = replay; item.label = "Replay"
        case "reset":
            item.image = NSImage(systemSymbolName: "arrow.counterclockwise", accessibilityDescription: "Reset")
            item.action = #selector(restoreSample)
            item.label = "Reset example"
        case "inspector":
            item.image = NSImage(systemSymbolName: "sidebar.right", accessibilityDescription: "Toggle inspector")
            item.action = #selector(toggleInspector)
            item.label = "Toggle inspector"
        default: return nil
        }
        item.target = self
        item.toolTip = item.label
        return item
    }

    @objc func toggleInspector() {
        let collapse = !inspectorItem.isCollapsed
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || NSApp.currentEvent?.type == .keyDown {
            inspectorItem.isCollapsed = collapse
        } else {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.2
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                inspectorItem.animator().isCollapsed = collapse
            }
        }
    }
}
