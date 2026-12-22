import AppKit
import ApplicationServices
import Carbon.HIToolbox
import StarkitCore

struct Effector {
    private let previous: NSRunningApplication?

    private let notify: (String) -> Void

    init(
        handingFocusBackTo previous: NSRunningApplication? = nil,
        notifying notify: @escaping (String) -> Void = { report($0) }
    ) {
        self.previous = previous
        self.notify = notify
    }

    func perform(_ effects: [Effect]) throws(Refusal) {
        for effect in effects {
            switch effect {
            case .open(let app): try open(app)
            case .browse(let url): try browse(url)
            case .kill(let app): try kill(app)
            case .copy(let text): copy(text)
            case .paste(let text): try paste(text)
            case .seat(let side): try seat(side)
            case .notify(let message): notify(message)
            }
        }
    }

    /// AppKit is read on the main thread. Inline when already there: a hop would be the thread
    /// waiting on itself. `MainActor.assumeIsolated` is ruled out because its result must be
    /// `Sendable`, and `NSRunningApplication` is not.
    private func onMain<T>(_ read: () -> T) -> T {
        if Thread.isMainThread { return read() }
        return DispatchQueue.main.sync(execute: read)
    }

    /// `fullPath(forApplication:)` is deprecated and kept: its replacement takes a bundle
    /// identifier, and **Open** carries the name shown in the Finder.
    private func open(_ app: String) throws(Refusal) {
        guard let path = onMain({ NSWorkspace.shared.fullPath(forApplication: app) }) else {
            throw Refusal(
                "There is no application called \"\(app)\" on this machine.",
                detail: "Open takes the name you see in the Finder, not a path or a bundle id."
            )
        }
        guard onMain({ NSWorkspace.shared.open(URL(fileURLWithPath: path)) }) else {
            throw Refusal("Starkit could not open \(app).", detail: "It is at \(path).")
        }
    }

    /// A scheme is required: `URL(string:)` accepts a bare `Slack`, which would open in a browser as
    /// a relative path.
    private func browse(_ url: String) throws(Refusal) {
        guard let target = URL(string: url), target.scheme != nil else {
            throw Refusal(
                "\"\(url)\" is not a URL Starkit can open.",
                detail: "Browse takes a whole URL, scheme and all: https://example.com, or a "
                    + "scheme an application registered, like obsidian://. An application by name "
                    + "is an Open."
            )
        }
        guard onMain({ NSWorkspace.shared.open(target) }) else {
            throw Refusal(
                "Starkit could not open \(url).",
                detail: "No application on this machine answers to "
                    + "\(target.scheme.map { "\($0)://" } ?? "that scheme")."
            )
        }
        report("   Browse: \(url)")
    }

    /// `forceTerminate`, because an application can answer `terminate()` with a save dialog or a
    /// refusal. It needs no Accessibility grant.
    ///
    /// Matched by bundle URL as well as by name: `localizedName` is in the machine's language, so
    /// the English name alone may match nothing.
    private func kill(_ app: String) throws(Refusal) {
        let targets = onMain { () -> [NSRunningApplication] in
            let bundle = NSWorkspace.shared.fullPath(forApplication: app)
                .map { URL(fileURLWithPath: $0).standardizedFileURL }
            return NSWorkspace.shared.runningApplications.filter {
                $0.localizedName?.caseInsensitiveCompare(app) == .orderedSame
                    || (bundle != nil && $0.bundleURL?.standardizedFileURL == bundle)
            }
        }

        // Both names Starkit goes by: the bundle's in the menu bar, and the process's on the terminal
        // path, where the binary has no bundle.
        let names = onMain {
            [NSRunningApplication.current.localizedName, ProcessInfo.processInfo.processName]
        }
        guard !names.contains(where: { $0?.caseInsensitiveCompare(app) == .orderedSame }) else {
            throw Refusal(
                "A Script cannot Kill Starkit.",
                detail: "Starkit is what performs the Effects; the run would stop halfway down its "
                    + "own list."
            )
        }

        guard !targets.isEmpty else {
            report("   Kill: nothing called \"\(app)\" is running.")
            return
        }

        for target in targets {
            guard onMain({ target.forceTerminate() }) else {
                throw Refusal(
                    "Starkit could not kill \(app).",
                    detail: "It is process \(target.processIdentifier) and it is still running."
                )
            }
        }
        report("   Kill: \(app)\(targets.count > 1 ? " (\(targets.count) of them)" : "")")
    }

    private func copy(_ text: String) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(text, forType: .string)
        report("   Copy: \(text.count) characters to the clipboard")
    }

    /// Focus goes back before the keystroke: the **Shelf** had to activate to be typed into, so ⌘V
    /// would land in the bar. The clipboard is written before the Accessibility check, so the
    /// **Refusal** saying ⌘V pastes it by hand is true.
    private func paste(_ text: String) throws(Refusal) {
        let start = CFAbsoluteTimeGetCurrent()

        let board = NSPasteboard.general
        board.clearContents()
        board.setString(text, forType: .string)

        guard AXIsProcessTrusted() else {
            // The grant reaches a process already running: no relaunch is needed.
            let ask = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
            AXIsProcessTrustedWithOptions(ask as CFDictionary)
            throw Refusal(
                "Starkit needs Accessibility before it can paste.",
                detail: "System Settings > Privacy & Security > Accessibility > Starkit. "
                    + "The text is on the clipboard; ⌘V pastes it by hand in the meantime."
            )
        }

        handFocusBack()

        // `.privateState`, because `.combinedSessionState` carries the modifiers physically held,
        // and ⌃⌘K may still be down, which would post ⌃⌘V.
        let source = CGEventSource(stateID: .privateState)
        guard
            let down = CGEvent(
                keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
            let up = CGEvent(
                keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
        else {
            throw Refusal(
                "Starkit could not synthesise ⌘V.",
                detail: "The text is on the clipboard; ⌘V pastes it by hand."
            )
        }
        down.flags = .maskCommand
        up.flags = .maskCommand
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)

        let into = onMain { NSWorkspace.shared.frontmostApplication?.localizedName }
        report(
            "   Paste: \(text.count) characters into \(into ?? "whatever is in front")"
                + String(format: " in %.1f ms", (CFAbsoluteTimeGetCurrent() - start) * 1000)
        )
    }

    private func seat(_ side: Side) throws(Refusal) {
        switch onMain({ Effector.reseat(side) }) {
        case .success(let where_): report("   Seat: \(where_)")
        case .failure(let refusal): throw refusal
        }
    }

    /// On the main thread: `NSScreen` is AppKit's, and two display reconfigurations must not
    /// interleave.
    private static func reseat(_ side: Side) -> Result<String, Refusal> {
        let main = CGMainDisplayID()
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var found: UInt32 = 0
        guard CGGetActiveDisplayList(16, &ids, &found) == .success else {
            return .failure(Refusal("Starkit could not read the screens attached to this machine."))
        }

        // A mirrored screen holds no place of its own in the arrangement.
        let others = ids.prefix(Int(found)).filter {
            $0 != main && CGDisplayMirrorsDisplay($0) == kCGNullDirectDisplay
        }

        guard let other = others.first else {
            return .failure(
                Refusal(
                    "There is only one screen attached.",
                    detail: "Seat puts the second one beside the main one, and with one screen "
                        + "there is no arrangement to change."
                ))
        }
        guard others.count == 1 else {
            return .failure(
                Refusal(
                    "Seat cannot tell which of \(others.count) screens you meant.",
                    detail: others.map(name(of:)).joined(separator: ", ")
                        + " are all attached beside \(name(of: main)), and Seat carries a side "
                        + "rather than a screen."
                ))
        }

        // The main screen is at (0, 0), so the other one's origin is the whole offset. y grows
        // downward, as in `CGDisplayBounds`. Centres are aligned along the shared edge.
        let its = CGDisplayBounds(other)
        let mains = CGDisplayBounds(main)
        let origin =
            switch side {
            case .left: CGPoint(x: -its.width, y: (mains.height - its.height) / 2)
            case .right: CGPoint(x: mains.width, y: (mains.height - its.height) / 2)
            case .top: CGPoint(x: (mains.width - its.width) / 2, y: -its.height)
            case .bottom: CGPoint(x: (mains.width - its.width) / 2, y: mains.height)
            }

        var configuration: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&configuration) == .success, let configuration else {
            return .failure(Refusal("Starkit could not begin a display configuration."))
        }
        guard
            CGConfigureDisplayOrigin(
                configuration, other, Int32(origin.x.rounded()), Int32(origin.y.rounded())
            ) == .success
        else {
            CGCancelDisplayConfiguration(configuration)
            return .failure(
                Refusal(
                    "Starkit could not move \(name(of: other)).",
                    detail: "The arrangement is as it was."
                ))
        }

        // `.permanently`: macOS remembers the arrangement for this set of screens.
        guard CGCompleteDisplayConfiguration(configuration, .permanently) == .success else {
            return .failure(
                Refusal(
                    "macOS refused the arrangement.",
                    detail: "\(name(of: other)) is still where it was."
                ))
        }

        // Read back instead of taken from the request, because macOS snaps an arrangement to leave
        // no gap between screens.
        let landed = CGDisplayBounds(other)
        return .success(
            "\(name(of: other)) is \(side.said) \(name(of: main)) "
                + "at \(Int(landed.origin.x)), \(Int(landed.origin.y))"
        )
    }

    /// `NSScreen` has the name shown in Displays; CoreGraphics has only the number.
    private static func name(of display: CGDirectDisplayID) -> String {
        let number = NSDeviceDescriptionKey("NSScreenNumber")
        let screen = NSScreen.screens.first {
            ($0.deviceDescription[number] as? NSNumber)?.uint32Value == display
        }
        return screen?.localizedName ?? "screen \(display)"
    }

    /// Blocks, and must never be called on the main thread: the run loop the notification arrives
    /// on has to keep turning.
    private func handFocusBack() {
        guard let previous, !onMain({ previous.isActive }) else { return }

        let arrived = DispatchSemaphore(value: 0)
        let observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { notification in
            guard
                let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
                    as? NSRunningApplication,
                app.processIdentifier == previous.processIdentifier
            else { return }
            arrived.signal()
        }
        defer { NSWorkspace.shared.notificationCenter.removeObserver(observer) }

        onMain { _ = previous.activate() }
        if arrived.wait(timeout: .now() + 0.3) == .timedOut {
            let name = onMain { previous.localizedName }
            report("   \(name ?? "It") did not come back in 300 ms. Pasting anyway.")
        }
    }
}

/// Must be sampled as it happens: by **Paste** time the frontmost application is Starkit.
@MainActor
final class Focus {
    private(set) var previous: NSRunningApplication?

    private var latest: NSRunningApplication?

    init() {
        let mine = ProcessInfo.processInfo.processIdentifier
        if let current = NSWorkspace.shared.frontmostApplication, current.processIdentifier != mine {
            latest = current
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard
                let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
                    as? NSRunningApplication,
                app.processIdentifier != mine
            else { return }
            MainActor.assumeIsolated { self?.latest = app }
        }

        // Starkit becoming active is the bar appearing: **Summon** is the only thing that activates
        // it.
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.previous = self.latest
            }
        }
    }
}
