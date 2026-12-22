import AppKit
import StarkitCore

// Must stay ahead of every line below: a command must not put an item in the menu bar, take an
// activation policy, or start a run loop.
if CommandLine.arguments.count > 1 {
    exit(command(Array(CommandLine.arguments.dropFirst())))
}

let application = NSApplication.shared
// `NSApplication.delegate` is a weak reference, so the delegate has to be kept alive here.
let delegate = MainActor.assumeIsolated { AppDelegate() }
application.delegate = delegate
// Also set by `LSUIElement` in Info.plist; needed here because the executable is also run directly,
// with no bundle.
application.setActivationPolicy(.accessory)
application.run()

/// Exit code 1 for a **Refusal**, 2 for bad usage.
private func command(_ arguments: [String]) -> Int32 {
    var dryRun = false
    var samples: Int?
    var words: [String] = []
    for argument in arguments {
        switch argument {
        case "--dry-run": dryRun = true
        case "--bench": samples = 20
        case let flag where flag.hasPrefix("--bench="):
            guard let count = Int(flag.dropFirst("--bench=".count)), count > 0 else {
                report("--bench takes a count of samples, at least 1.")
                return 2
            }
            samples = count
        default: words.append(argument)
        }
    }

    if words.first == "start-at-login" { return startAtLogin(Array(words.dropFirst())) }
    if words.first == "registry" { return registry() }
    if words.first == "describe" { return describe() }
    if words.first == "seed" { return seed() }
    if words.first == "create" { return create(Array(words.dropFirst())) }
    if words.first == "delete" { return delete(Array(words.dropFirst())) }
    if words.first == "edit" { return edit(Array(words.dropFirst())) }
    if words.first == "icon" { return icon(Array(words.dropFirst())) }

    guard words.count >= 2, words[0] == "run" else {
        report("usage: Starkit run <keyword> [input] [--dry-run] [--bench[=N]]")
        report("       Starkit start-at-login [on|off]")
        report("       Starkit registry")
        report("       Starkit describe")
        report("       Starkit seed")
        report("       Starkit create <keyword>")
        report("       Starkit delete <keyword>")
        report("       Starkit edit <keyword>")
        report("       Starkit icon <directory.iconset>")
        return 2
    }
    let typed = words[1]
    // Rejoined with the spaces the shell ate, so the bar and the terminal hand a **Script** the same
    // string.
    let input = words.dropFirst(2).joined(separator: " ")

    let keyword: String
    switch Keyword.resolve(typed, in: Catalogue(home: Toolchain.home).cached()) {
    case .one(let canonical):
        keyword = canonical
        if canonical != typed { report("→ \(typed) is \(canonical)") }
    case .unknown:
        keyword = typed
    case .several(let candidates):
        report("\"\(typed)\" is a Keyword of \(candidates.joined(separator: " and ")).")
        report("Name the one you mean — a Script's own Keyword is its module name and always unique.")
        return 2
    }

    // Before everything below: `--bench` must reach neither the `--dry-run` print nor the
    // **Effector**.
    if let samples { return bench(keyword: keyword, input: input, samples: samples) }

    do throws(Refusal) {
        let home = Toolchain.home
        let toolchain = try Toolchain.resolve(home: home)
        try Builder(toolchain: toolchain, home: home).ensureCurrent(keyword)

        let runner = Runner(toolchain: toolchain, home: home)
        // An unknown **Keyword** declares nothing and the run goes ahead: `entry.gleam` reports it.
        let needs = try Catalogue(home: home).manifest(for: keyword, using: runner)?.needs ?? []
        let gathered = CFAbsoluteTimeGetCurrent()
        let payload = try ContextGatherer().payload(input: input, keyword: keyword, needs: needs)
        let gathering = (CFAbsoluteTimeGetCurrent() - gathered) * 1000

        let effects = try runner.run(keyword: keyword, payload: payload)

        if dryRun {
            print(payload, terminator: "")
            print(String(format: " in %.2f ms", gathering))
            for effect in effects { print(effect) }
        } else {
            try Effector().perform(effects)
        }
        return 0
    } catch {
        return refused(error)
    }
}

private func refused(_ refusal: Refusal) -> Int32 {
    report(refusal.reason)
    if let detail = refusal.detail { report(detail) }
    return 1
}

private func create(_ words: [String]) -> Int32 {
    guard let keyword = words.first, words.count == 1 else {
        report("usage: Starkit create <keyword>")
        return 2
    }
    guard Scaffold.isValid(keyword) else {
        report(
            "\"\(keyword)\" cannot be a Keyword: a Script is a Gleam module, so it needs lowercase "
                + "letters, digits and underscores, starting with a letter."
        )
        return 2
    }

    do throws(Refusal) {
        let file = try Scaffolder(home: Toolchain.home).create(keyword)
        print("→ \(file.path)")
        return 0
    } catch {
        return refused(error)
    }
}

private func edit(_ words: [String]) -> Int32 {
    guard let keyword = words.first, words.count == 1 else {
        report("usage: Starkit edit <keyword>")
        return 2
    }

    do throws(Refusal) {
        print("→ \(try Scaffolder(home: Toolchain.home).edit(keyword).path)")
        return 0
    } catch {
        return refused(error)
    }
}

private func delete(_ words: [String]) -> Int32 {
    guard let keyword = words.first, words.count == 1 else {
        report("usage: Starkit delete <keyword>")
        return 2
    }

    do throws(Refusal) {
        let trashed = try Scaffolder(home: Toolchain.home).trash(keyword)
        for file in trashed { print("→ Trash: \(file.path)") }
        return 0
    } catch {
        return refused(error)
    }
}

private func icon(_ words: [String]) -> Int32 {
    guard let directory = words.first, words.count == 1 else {
        report("usage: Starkit icon <directory.iconset>")
        return 2
    }

    do throws(Refusal) {
        print("→ \(try AppIcon.iconset(at: URL(filePath: directory)).path)")
        return 0
    } catch {
        return refused(error)
    }
}

/// For when no Watcher is running, chiefly `install.sh`, which needs a registry before its first
/// `gleam build`.
private func registry() -> Int32 {
    let home = Toolchain.home
    do throws(Refusal) {
        let changed = try Watcher.regenerate(home: home)
        print("\(changed ? "→" : "=") \(Watcher.registry(in: home).path)\(changed ? "" : " unchanged")")
        return 0
    } catch {
        return refused(error)
    }
}

/// CI runs this as the contract check between the two halves: nothing generates `entry.gleam`'s
/// spelling from `Manifest`'s, so a field renamed on one side fails here.
private func describe() -> Int32 {
    let home = Toolchain.home
    do throws(Refusal) {
        let toolchain = try Toolchain.resolve(home: home)
        let runner = Runner(toolchain: toolchain, home: home)
        let manifests = try Catalogue(home: home).refresh(using: runner)
        for manifest in manifests {
            let keywords = (manifest.otherKeywords + [manifest.keyword]).joined(separator: ", ")
            print("\(manifest.keyword)\t\(manifest.name)\t\(keywords)")
        }
        return 0
    } catch {
        return refused(error)
    }
}

private func seed() -> Int32 {
    let home = Toolchain.home
    do throws(Refusal) {
        let summary = try Seeder(home: home).seed(from: try Seeder.vendored())
        print("= \(home.path): \(summary.line)")
        return 0
    } catch {
        return refused(error)
    }
}

/// Prints the state macOS reports after the request, and exits 1 when it differs from what was
/// asked.
private func startAtLogin(_ words: [String]) -> Int32 {
    var wanted: Bool?
    switch words.first {
    case nil: break
    case "on": wanted = true
    case "off": wanted = false
    default:
        report("usage: Starkit start-at-login [on|off]")
        return 2
    }

    if let wanted { LoginItem.set(wanted) }

    let state = LoginItem.state
    let note = state.note.map { " (\($0))" } ?? ""
    print("Start at Login: \(state.isOn ? "on" : "off")\(note)")
    return wanted == nil || wanted == state.isOn ? 0 : 1
}
