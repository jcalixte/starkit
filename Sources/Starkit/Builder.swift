import CryptoKit
import Foundation
import StarkitCore

struct Builder {
    let toolchain: Toolchain
    let home: URL

    /// A change to the contents of any one of these invalidates every **Artefact**.
    static let sharedModules = ["starkit.gleam", "entry.gleam", "registry.gleam"]

    /// Two minutes: the slowest legitimate build is behind a seeded home, which resolves the
    /// dependency tree over the network.
    static let deadline: DispatchTimeInterval = .seconds(120)

    func build() throws(Refusal) {
        let process = Process()
        process.executableURL = toolchain.gleam
        process.arguments = ["build"]
        process.currentDirectoryURL = home

        // One pipe for both streams, so progress and diagnostics interleave as one message.
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output

        // Not `waitUntilExit()`: it polls, and costs 63–68 ms however quickly the child exits.
        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }

        do {
            try process.run()
        } catch {
            throw Refusal(
                "The Toolchain is unusable: gleam could not be started from "
                    + "\(toolchain.gleam.path)."
            )
        }
        let said = Drain()
        let drained = DispatchGroup()
        said.drain(output, in: drained)

        if exited.wait(timeout: .now() + Self.deadline) == .timedOut {
            kill(process.processIdentifier, SIGKILL)
            // The kill closes the write end, so the drain finishes on its own.
            drained.wait()
            throw Refusal(
                "Building your Scripts was killed after 2 minutes.",
                detail: said.text
                    ?? "gleam printed nothing before it was stopped. It was run in \(home.path)."
            )
        }
        drained.wait()

        guard process.terminationStatus == 0 else {
            throw Refusal("Your Scripts do not compile.", detail: said.text)
        }
    }

    /// Call only after `build()` succeeds. A failed write is not a **Refusal**: the next failed
    /// build over-refuses, and the next successful one repairs it.
    func remember() {
        var built: [String: String] = [:]
        for name in Self.sharedModules {
            if let hash = hash(home.appending(path: "src/\(name)")) { built[name] = hash }
        }
        for keyword in keywords() {
            if let hash = hash(source(of: keyword)) { built["scripts/\(keyword)"] = hash }
        }
        guard let data = try? JSONSerialization.data(withJSONObject: built, options: [.sortedKeys])
        else { return }
        try? data.write(to: record)
    }

    /// **Refuses** only when the failure is this **Script**'s: see
    /// [ADR 0002](../../docs/adr/0002-one-project-with-per-script-staleness.md).
    func ensureCurrent(_ keyword: String) throws(Refusal) {
        // Held, not thrown: a failed build is this **Script**'s problem only if it is **Stale**.
        var failed: Refusal?
        do {
            try build()
            remember()
        } catch {
            failed = error
        }

        let why = switch try staleness(of: keyword) {
        case .current: nil as String?
        case .artefactMissing: "there is no Artefact for it"
        case .sourceChanged: "it has changed since it was last built"
        case .sharedModuleChanged(let module): "\(module) changed since it was last built"
        }
        guard let why else { return }

        throw Refusal(
            "Starkit cannot run \"\(keyword)\": \(why).",
            // No compile error and still no **Artefact**: Gleam moved its build layout
            // (DESIGN.md §9).
            detail: failed?.detail ?? "Expected it at \(artefact(of: keyword).path)."
        )
    }

    func staleness(of keyword: String) throws(Refusal) -> Staleness {
        let source = source(of: keyword)
        guard let sourceHash = hash(source) else {
            throw Refusal("There is no Script at \(source.path).")
        }
        let built = remembered()
        return Staleness.of(
            source: sourceHash,
            asBuilt: built["scripts/\(keyword)"],
            artefactExists: FileManager.default.fileExists(atPath: artefact(of: keyword).path),
            shared: Self.sharedModules.compactMap { name in
                hash(home.appending(path: "src/\(name)")).map { hash in
                    SharedModule(name: name, source: hash, asBuilt: built[name])
                }
            }
        )
    }

    /// Gleam's build layout: not a documented interface.
    func artefact(of keyword: String) -> URL {
        home.appending(path: "build/dev/javascript/starkit/scripts/\(keyword).mjs")
    }

    private func source(of keyword: String) -> URL {
        home.appending(path: "src/scripts/\(keyword).gleam")
    }

    /// Beside `manifests.json`, outside Gleam's `build/`, so `gleam clean` leaves it alone.
    private var record: URL { home.appending(path: "built.json") }

    private func remembered() -> [String: String] {
        guard let data = try? Data(contentsOf: record),
            let built = try? JSONSerialization.jsonObject(with: data) as? [String: String]
        else {
            // Fails closed: every **Script** is then **Stale**.
            return [:]
        }
        return built
    }

    private func keywords() -> [String] {
        let scripts = home.appending(path: "src/scripts")
        let names = try? FileManager.default.contentsOfDirectory(atPath: scripts.path)
        return (names ?? [])
            .filter { $0.hasSuffix(".gleam") }
            .map { String($0.dropLast(".gleam".count)) }
    }

    private func hash(_ url: URL) -> String? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
