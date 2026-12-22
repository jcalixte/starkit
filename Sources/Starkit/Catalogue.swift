import Foundation
import StarkitCore

/// `manifests.json` is written only after a build that worked, so a **Script** that stops compiling
/// does not empty the bar.
struct Catalogue {
    let home: URL

    private var file: URL { home.appendingPathComponent("manifests.json") }

    func cached() -> [Manifest] {
        guard
            let data = try? Data(contentsOf: file),
            let manifests = try? JSONDecoder().decode([Manifest].self, from: data)
        else { return [] }
        return manifests
    }

    func manifest(for keyword: String, using runner: Runner) throws(Refusal) -> Manifest? {
        if let known = cached().first(where: { $0.keyword == keyword }) { return known }
        return try runner.describe().first { $0.keyword == keyword }
    }

    /// Call only after a build that succeeded.
    @discardableResult
    func refresh(using runner: Runner) throws(Refusal) -> [Manifest] {
        let manifests = try runner.describe()
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(manifests).write(to: file, options: .atomic)
        } catch {
            throw Refusal(
                "Starkit could not write the list of your Scripts to \(file.path).",
                detail: "\(error)"
            )
        }
        return manifests
    }
}
