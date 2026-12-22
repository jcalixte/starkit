import AppKit
import StarkitCore

struct Scaffolder {
    let home: URL

    private func file(for keyword: String) -> URL {
        Watcher.scripts(in: home).appending(path: "\(keyword).gleam")
    }

    /// Never overwrites: a **Script** that has never compiled is absent from `manifests.json`, so a
    /// **Keyword** matching nothing in the bar may still have a file.
    func create(_ keyword: String) throws(Refusal) -> URL {
        let destination = file(for: keyword)

        if !FileManager.default.fileExists(atPath: destination.path) {
            do {
                // `.withoutOverwriting` without `.atomic`, because Foundation traps when the two
                // are combined.
                // It also covers a file created between the check above and this write.
                try Data(Scaffold.source(for: keyword).utf8)
                    .write(to: destination, options: .withoutOverwriting)
            } catch {
                throw Refusal(
                    "Starkit could not write \(destination.path).",
                    detail: "\(error)"
                )
            }
        }

        open(destination)
        return destination
    }

    func edit(_ keyword: String) throws(Refusal) -> URL {
        let source = file(for: keyword)
        guard FileManager.default.fileExists(atPath: source.path) else {
            throw Refusal(
                "There is no Script at \(source.path).",
                detail: "Nothing was opened."
            )
        }
        open(source)
        return source
    }

    /// The test counts: `gleam build` typechecks `test/`, so a suite left behind its deleted source
    /// breaks the whole project.
    func files(of keyword: String) -> [URL] {
        [file(for: keyword), home.appending(path: "test/\(keyword)_test.gleam")]
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Moved to the Trash instead of `unlink`ed, because `~/.starkit` is not a repository and a
    /// **Script** may exist only there. The **Artefact** under `build/` and the entry in
    /// `built.json` are left behind.
    func trash(_ keyword: String) throws(Refusal) -> [URL] {
        guard FileManager.default.fileExists(atPath: file(for: keyword).path) else {
            throw Refusal(
                "There is no Script at \(file(for: keyword).path).",
                detail: "Nothing was deleted."
            )
        }

        var trashed: [URL] = []
        for source in files(of: keyword) {
            var moved: NSURL?
            do {
                try FileManager.default.trashItem(at: source, resultingItemURL: &moved)
            } catch {
                throw Refusal(
                    "Starkit could not move \(source.lastPathComponent) to the Trash.",
                    detail: trashed.isEmpty
                        ? "\(error)"
                        : "\(error)\nAlready in the Trash: "
                            + trashed.map(\.lastPathComponent).joined(separator: ", ")
                )
            }
            trashed.append(moved as URL? ?? source)
        }
        return trashed
    }

    private func open(_ url: URL) {
        let configuration = NSWorkspace.OpenConfiguration()

        if let named = Toolchain.editor(in: home) {
            if let editor = NSWorkspace.shared.fullPath(forApplication: named) {
                NSWorkspace.shared.open(
                    [url],
                    withApplicationAt: URL(fileURLWithPath: editor),
                    configuration: configuration
                )
                return
            }
            report("starkit.toml asks for \(named), which is not an application on this machine.")
        }

        if let zed = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "dev.zed.Zed") {
            NSWorkspace.shared.open([url], withApplicationAt: zed, configuration: configuration)
            return
        }
        report("Zed is not installed, so \(url.lastPathComponent) opened in whatever is.")
        NSWorkspace.shared.open(url)
    }
}
