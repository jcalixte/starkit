import Foundation
import StarkitCore

/// A fresh `bun` per run: the cold spawn guarantees a fresh module cache, so an edited **Script** is
/// always the one that runs.
struct Runner {
    /// Enforced with `SIGKILL`, because `terminate()` sends `SIGTERM`, which can be ignored.
    static let deadline: DispatchTimeInterval = .seconds(5)

    let toolchain: Toolchain
    let home: URL

    func run(keyword: String, payload: Payload) throws(Refusal) -> [Effect] {
        // One `argv` element with no shell in between, so an **Input** needs no escaping and is only
        // ever data.
        let (reply, diagnostics, status) = try execute(
            ["run.mjs", "run", keyword, try encoded(payload)],
            called: "The Script \"\(keyword)\""
        )
        return try Effect.all(
            inReplyTo: keyword,
            reply: reply,
            diagnostics: diagnostics,
            exitStatus: status
        )
    }

    /// Runs no **Script**: `describe` reads the registry, so a **Script** that would **Refuse** is
    /// still listed.
    func describe() throws(Refusal) -> [Manifest] {
        let (reply, diagnostics, status) = try execute(
            ["run.mjs", "describe"],
            called: "Listing your Scripts"
        )
        return try Manifest.all(reply: reply, diagnostics: diagnostics, exitStatus: status)
    }

    /// `called` names this invocation in a **Refusal**, worded to start a sentence.
    private func execute(
        _ arguments: [String],
        called what: String
    ) throws(Refusal) -> (reply: Data, diagnostics: String?, status: Int32) {
        let process = Process()
        process.executableURL = toolchain.bun
        // `run.mjs` stands in for `gleam run`: see the shim.
        process.arguments = arguments
        process.currentDirectoryURL = home

        // Kept apart: stdout is the protocol, so a warning bun prints must never be parsed as a
        // reply.
        let reply = Pipe()
        let diagnostics = Pipe()
        process.standardOutput = reply
        process.standardError = diagnostics

        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }

        do {
            try process.run()
        } catch {
            throw Refusal(
                "The Toolchain is unusable: bun could not be started from \(toolchain.bun.path)."
            )
        }

        let answered = Drain()
        let said = Drain()
        let drained = DispatchGroup()
        answered.drain(reply, in: drained)
        said.drain(diagnostics, in: drained)

        if exited.wait(timeout: .now() + Self.deadline) == .timedOut {
            kill(process.processIdentifier, SIGKILL)
            // The kill closes both write ends, so the drains finish on their own.
            drained.wait()
            throw Refusal("\(what) was killed after 5 seconds.", detail: said.text)
        }
        drained.wait()

        return (answered.data, said.text, process.terminationStatus)
    }

    /// Unreachable in practice: every field of a `Payload` is a `String` or a list of them.
    private func encoded(_ payload: Payload) throws(Refusal) -> String {
        guard let json = try? JSONEncoder().encode(payload) else {
            throw Refusal("Starkit could not encode the payload it gathered.")
        }
        return String(decoding: json, as: UTF8.self)
    }
}
