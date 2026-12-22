import Foundation
import StarkitCore

struct Watcher {
    /// Gleam writes the **Artefacts** under `build/`, so a build cannot re-trigger the stream.
    static func scripts(in home: URL) -> URL { home.appending(path: "src/scripts") }

    static func registry(in home: URL) -> URL { home.appending(path: "src/registry.gleam") }

    /// Returns whether the file changed. Writes only on a difference: the file is inside the watched
    /// tree, so every write starts another rebuild pass.
    @discardableResult
    static func regenerate(home: URL) throws(Refusal) -> Bool {
        let directory = Self.scripts(in: home)
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else {
            throw Refusal(
                "Starkit cannot find your Scripts at \(directory.path).",
                detail: "Run scripts/install.sh, or set STARKIT_HOME to where they are."
            )
        }

        let keywords = names
            .filter { $0.hasSuffix(".gleam") }
            .map { String($0.dropLast(".gleam".count)) }
        let source = Registry.source(for: keywords)

        let file = Self.registry(in: home)
        if let existing = try? String(contentsOf: file, encoding: .utf8), existing == source {
            return false
        }

        do {
            try Data(source.utf8).write(to: file, options: .atomic)
        } catch {
            throw Refusal(
                "Starkit could not write \(file.path).",
                detail: "\(error)"
            )
        }
        return true
    }
}

extension Watcher {
    /// Watches all of `src/`, because an install vendors the shared modules into it, outside
    /// `src/scripts/`.
    final class Stream {
        /// FSEvents' own latency window is unusable: at 100 ms the first save after a pause arrived
        /// up to 509 ms late. `NoDefer` is documented to report the first event of a quiet period
        /// immediately and does not, so the coalescing is done in `coalesce()`.
        private static let latency = 0.0

        /// An editor save is several events: Zed writes a sibling temporary and renames it over the
        /// target. 50 ms is far longer than the gap between them.
        private static let debounce = 0.05

        private var stream: FSEventStreamRef?
        private let queue = DispatchQueue(label: "dev.apoena.starkit.watcher")

        /// Only ever touched on `queue`.
        private var burst = 0

        /// Called on `queue`, because everything it leads to spawns a process, which the main
        /// thread must not wait on.
        private let changed: () -> Void

        init(changed: @escaping () -> Void) {
            self.changed = changed
        }

        /// The last event of a burst wins. A rebuild runs on `queue`, so events arriving during one
        /// wait and start another burst behind it.
        private func coalesce() {
            burst += 1
            let mine = burst
            queue.asyncAfter(deadline: .now() + Self.debounce) { [self] in
                guard mine == burst else { return }
                changed()
            }
        }

        /// The C callback holds an unretained pointer to `self`: invalidating first guarantees no
        /// callback is in flight or to come.
        deinit {
            guard let stream else { return }
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }

        func watch(_ directory: URL) throws(Refusal) {
            var context = FSEventStreamContext(
                version: 0,
                info: Unmanaged.passUnretained(self).toOpaque(),
                retain: nil,
                release: nil,
                copyDescription: nil
            )

            let callback: FSEventStreamCallback = { _, info, _, _, _, _ in
                guard let info else { return }
                Unmanaged<Stream>.fromOpaque(info).takeUnretainedValue().coalesce()
            }

            guard
                let stream = FSEventStreamCreate(
                    nil,
                    callback,
                    &context,
                    [directory.path] as CFArray,
                    FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
                    Self.latency,
                    // `NoDefer` does not deliver what it promises (see `latency`), but stays as the
                    // flag that asks for the event now.
                    UInt32(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagNoDefer)
                )
            else {
                throw Refusal(
                    "Starkit cannot watch \(directory.path), so saving a Script will not rebuild it.",
                    detail: "Scripts already built keep working; run Starkit registry by hand."
                )
            }

            FSEventStreamSetDispatchQueue(stream, queue)
            guard FSEventStreamStart(stream) else {
                FSEventStreamInvalidate(stream)
                FSEventStreamRelease(stream)
                throw Refusal(
                    "Starkit cannot watch \(directory.path), so saving a Script will not rebuild it.",
                    detail: "Scripts already built keep working; run Starkit registry by hand."
                )
            }
            self.stream = stream
        }
    }
}
