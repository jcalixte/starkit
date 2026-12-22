import AppKit
import StarkitCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var status: MenuBarStatus!
    private var hotKey: HotKey!
    private var panel: SummonPanel!
    private var toolchain: Toolchain?
    private var builder: Builder?

    /// Held for the life of the process: releasing it stops the stream.
    private var watcher: Watcher.Stream?

    private let focus = Focus()

    /// The chord and the bar before `prepare()`: resolving the **Toolchain** blocks this thread for
    /// about half a second.
    func applicationDidFinishLaunching(_ notification: Notification) {
        status = MenuBarStatus()
        allowEditing()
        listen()
        panel = SummonPanel()
        panel.run = { [weak self] manifest, input, run in
            self?.perform(manifest, input: input, started: run)
        }
        panel.create = { [weak self] keyword in
            self?.scaffold(keyword)
        }
        panel.delete = { [weak self] manifest in
            self?.trash(manifest)
        }
        panel.edit = { [weak self] manifest in
            self?.editScript(manifest)
        }
        panel.deletionQuestion = { manifest in
            let files = Scaffolder(home: Toolchain.home).files(of: manifest.keyword)
            guard !files.isEmpty else {
                return "“\(manifest.name)” has no file left to delete."
            }
            let names = files.map(\.lastPathComponent).joined(separator: " and ")
            return "Delete “\(manifest.name)”? ⌃D again moves \(names) to the Trash. Escape keeps it."
        }
        ContextGatherer.warm()
        prepare()
    }

    /// AppKit dispatches ⌘V, ⌘C, ⌘X, ⌘A and ⌘Z as menu key equivalents, so the bar's field only gets
    /// them if a main menu exists. An `LSUIElement` application never draws it.
    private func allowEditing() {
        let editing = NSMenu()
        editing.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editing.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editing.addItem(.separator())
        editing.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editing.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editing.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editing.addItem(
            withTitle: "Select All",
            action: #selector(NSText.selectAll(_:)),
            keyEquivalent: "a"
        )

        let edit = NSMenuItem()
        edit.submenu = editing
        let main = NSMenu()
        main.addItem(edit)
        NSApp.mainMenu = main
    }

    private func listen() {
        hotKey = HotKey { [weak self] in
            // `panel` is built after this registers, safely: Carbon dispatches on the run loop, which
            // is not turning until `applicationDidFinishLaunching` returns.
            self?.panel.toggle()
        }
        do {
            try hotKey.register()
            report("⌃⌘K is Starkit's.")
        } catch {
            note(error, as: .hotKey)
        }
    }

    private func note(_ refusal: Refusal, as concern: MenuBarStatus.Concern) {
        status.set(refusal.reason, for: concern)
        report(refusal.reason)
        if let detail = refusal.detail { report(detail) }
    }

    private func prepare() {
        let home = Toolchain.home
        // Before the Catalogue is read: on a first launch there is no home to read one from.
        let patient = setUpHome(home)
        let cached = Catalogue(home: home).cached()
        panel.catalogue = cached

        do {
            let toolchain = try Toolchain.resolve(home: home)
            self.toolchain = toolchain
            self.builder = Builder(toolchain: toolchain, home: home)
            report("Toolchain: bun \(toolchain.bun.path), gleam \(toolchain.gleam.path)")

            if patient {
                // Off the main actor: a build behind a seeded or upgraded home may resolve the
                // dependency tree.
                patientBuild(toolchain: toolchain, home: home, listing: cached)
                return
            }

            settle(Self.rebuild(toolchain: toolchain, home: home), listing: cached)
            watch(home: home, using: toolchain)
        } catch {
            note(error, as: .scripts)
            if !cached.isEmpty {
                report("Listing \(cached.count) Scripts from the last build that worked.")
            }
        }
    }

    private static var isInstalled: Bool {
        Bundle.main.bundleURL.standardizedFileURL.path.hasPrefix("/Applications/")
    }

    /// Returns whether the build that follows may be slow. Runs on every launch: a **Cask** has no
    /// install script, so this is what applies an upgraded seed.
    private func setUpHome(_ home: URL) -> Bool {
        let vocabulary = home.appending(path: "src/starkit.gleam")
        let wasEmpty = !FileManager.default.fileExists(atPath: vocabulary.path)

        do throws(Refusal) {
            let summary = try Seeder(home: home).seed(from: try Seeder.vendored())
            if summary.vendored > 0 || summary.seeded > 0 {
                report("\(wasEmpty ? "Set up" : "Upgraded") \(home.path): \(summary.line)")
            }

            // A vendored `gleam.toml` resolves the dependency tree just as a first one does.
            let patient = wasEmpty || summary.vendored > 0

            guard wasEmpty else { return patient }

            // Only on the first launch: asking every time would overrule someone who turned Start at
            // Login off. Only from an installed bundle: `SMAppService` registers the calling bundle
            // by identifier, so a copy in `build/` would take the registration from the installed
            // one.
            if Self.isInstalled {
                LoginItem.set(true)
            } else {
                report("Start at Login: not asked for, because this is not an installed copy.")
            }
            return patient
        } catch {
            note(error, as: .scripts)
            return false
        }
    }

    private func patientBuild(toolchain: Toolchain, home: URL, listing cached: [Manifest]) {
        status.set("Building the Scripts…", for: .scripts)
        report("Building the Scripts. A seeded or upgraded home resolves dependencies, so this is slow.")

        Task.detached { [weak self] in
            let outcome = Self.rebuild(toolchain: toolchain, home: home)
            // Resolved before the hop: a weak `self` captured by the inner closure is a var two
            // closures share, which Swift 6 refuses as a data race.
            guard let self else { return }
            await MainActor.run {
                self.settle(outcome, listing: cached)
                // After the build: watching earlier would fire for every file the first build
                // writes.
                self.watch(home: home, using: toolchain)
            }
        }
    }

    /// `nonisolated` so the watcher's queue can run it without a hop.
    private nonisolated static func rebuild(
        toolchain: Toolchain,
        home: URL
    ) -> Result<[Manifest], Refusal> {
        do throws(Refusal) {
            // The registry first: the build compiles what the registry imports.
            if try Watcher.regenerate(home: home) {
                report("registry.gleam rewritten.")
            }

            let builder = Builder(toolchain: toolchain, home: home)
            try builder.build()
            builder.remember()

            let runner = Runner(toolchain: toolchain, home: home)
            return .success(try Catalogue(home: home).refresh(using: runner))
        } catch {
            return .failure(error)
        }
    }

    private func settle(_ outcome: Result<[Manifest], Refusal>, listing previous: [Manifest]) {
        switch outcome {
        case .success(let scripts):
            status.set(nil, for: .scripts)
            panel.catalogue = scripts
            report("\(scripts.count) Scripts: \(scripts.map(\.keyword).joined(separator: ", "))")
        case .failure(let refusal):
            note(refusal, as: .scripts)
            if !previous.isEmpty {
                report("Listing \(previous.count) Scripts from the last build that worked.")
            }
        }
    }

    private func watch(home: URL, using toolchain: Toolchain) {
        let stream = Watcher.Stream { [weak self] in
            let started = CFAbsoluteTimeGetCurrent()
            // Rewriting `registry.gleam` is itself a change in the watched tree, so adding or removing
            // a **Script** costs a second pass, which finds the file correct and writes nothing.
            let outcome = Self.rebuild(toolchain: toolchain, home: home)
            let elapsed = (CFAbsoluteTimeGetCurrent() - started) * 1000

            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    report(String(format: "Saved, rebuilt in %.1f ms", elapsed))
                    // Read here instead of captured, so it is whatever the bar is listing now.
                    self.settle(outcome, listing: self.panel.catalogue)
                }
            }
        }

        do {
            try stream.watch(home.appending(path: "src"))
            watcher = stream
            report("Watching \(home.appending(path: "src").path).")
        } catch {
            note(error, as: .watcher)
        }
    }

    private func scaffold(_ keyword: String) {
        do throws(Refusal) {
            let file = try Scaffolder(home: Toolchain.home).create(keyword)
            report("Created \(file.path). Zed has it, and C6 will build it.")
        } catch {
            note(error, as: .scripts)
        }
    }

    private func editScript(_ manifest: Manifest) {
        do throws(Refusal) {
            let file = try Scaffolder(home: Toolchain.home).edit(manifest.keyword)
            report("Editing \(file.path).")
        } catch {
            note(error, as: .scripts)
        }
    }

    private func trash(_ manifest: Manifest) {
        do throws(Refusal) {
            let trashed = try Scaffolder(home: Toolchain.home).trash(manifest.keyword)
            report(
                "Deleted \(manifest.keyword), now in the Trash: "
                    + trashed.map(\.lastPathComponent).joined(separator: ", ")
            )
        } catch {
            note(error, as: .scripts)
        }
    }

    /// The work must stay off the main thread: an **Open** blocks until the launch is under way, and
    /// `gleam build` and the `bun` spawn block too. Everything coming back carries `run`, so a bar
    /// **Dismissed** in the meantime ignores it.
    private func perform(_ manifest: Manifest, input: String, started run: Int) {
        guard let toolchain, let builder else {
            let reason = "Cannot run \"\(manifest.keyword)\": the Toolchain never resolved."
            report(reason)
            panel.settled(reason, for: run)
            return
        }

        // Read before the hop: later it no longer describes the bar that was just **Dismissed**.
        let previous = focus.previous

        // On the main actor: `NSWorkspace`'s list is AppKit's.
        let payload: Payload
        do throws(Refusal) {
            payload = try ContextGatherer()
                .payload(input: input, keyword: manifest.keyword, needs: manifest.needs)
        } catch {
            note(error, as: .run)
            panel.settled(error.reason, for: run)
            return
        }

        DispatchQueue.global().async { [weak self] in
            let start = CFAbsoluteTimeGetCurrent()
            let refusal: Refusal?
            do throws(Refusal) {
                try builder.ensureCurrent(manifest.keyword)
                let effects = try Runner(toolchain: toolchain, home: Toolchain.home)
                    .run(keyword: manifest.keyword, payload: payload)
                try Effector(
                    handingFocusBackTo: previous,
                    notifying: { message in
                        DispatchQueue.main.async {
                            MainActor.assumeIsolated { self?.panel.notify(message, for: run) }
                        }
                    }
                ).perform(effects)
                refusal = nil
                report(
                    "↩ \(manifest.keyword): \(effects.count) Effects in "
                        + String(format: "%.1f ms", (CFAbsoluteTimeGetCurrent() - start) * 1000)
                )
            } catch {
                report(error.reason)
                if let detail = error.detail { report(detail) }
                refusal = error
            }

            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self?.status.set(refusal?.reason, for: .run)
                    self?.panel.settled(refusal?.reason, for: run)
                }
            }
        }
    }
}
