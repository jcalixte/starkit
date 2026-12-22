import AppKit

/// The broken state is a different symbol, never a tint: a red tint of the same glyph is invisible
/// at menu bar size and in a light menu bar.
@MainActor
final class MenuBarStatus: NSObject, NSMenuDelegate {
    /// `CaseIterable` so the menu is ordered by declaration.
    enum Concern: CaseIterable {
        case hotKey
        case scripts
        case watcher
        case run
    }

    private let item: NSStatusItem
    private var problems: [Concern: String] = [:]

    /// One menu, refilled and never replaced: a menu cannot be replaced while it is on screen.
    private let menu = NSMenu()

    override init() {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        menu.delegate = self
        item.menu = menu
        apply()
    }

    func set(_ reason: String?, for concern: Concern) {
        problems[concern] = reason
        apply()
    }

    private var reasons: [String] { Concern.allCases.compactMap { problems[$0] } }

    private func apply() {
        let description = reasons.isEmpty ? "Starkit" : "Starkit — " + reasons.joined(separator: " ")
        item.button?.image =
            reasons.isEmpty
            ? Carambola.template(accessibilityDescription: description)
            : NSImage(
                systemSymbolName: "exclamationmark.triangle.fill",
                accessibilityDescription: description
            )
        item.button?.toolTip = description
    }

    /// Built when it opens: Start at Login can be turned off elsewhere without this process being
    /// told.
    func menuNeedsUpdate(_ menu: NSMenu) {
        fill()
    }

    private func fill() {
        menu.removeAllItems()
        for reason in reasons {
            let header = NSMenuItem(title: reason, action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
        }
        if !reasons.isEmpty { menu.addItem(.separator()) }

        let login = LoginItem.state
        let toggle = NSMenuItem(
            title: login.menuTitle,
            action: #selector(toggleLoginItem),
            keyEquivalent: ""
        )
        toggle.target = self
        toggle.state = login.isOn ? .on : .off
        menu.addItem(toggle)

        menu.addItem(.separator())
        menu.addItem(
            withTitle: "Quit Starkit",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
    }

    @objc private func toggleLoginItem() {
        LoginItem.flip()
    }
}
