import Foundation

public struct SharedModule: Equatable, Sendable {
    public let name: String
    /// Hash of the file on disk.
    public let source: String
    /// Hash the last successful build recorded; `nil` if it never compiled this file.
    public let asBuilt: String?

    public init(name: String, source: String, asBuilt: String?) {
        self.name = name
        self.source = source
        self.asBuilt = asBuilt
    }

    var changed: Bool { asBuilt != source }
}

/// Compares content, as Gleam's incremental build does. An mtime would mislead: `touch` then
/// `gleam build` recompiles nothing and leaves the **Artefact**'s mtime where it was.
/// See [ADR 0002](../../docs/adr/0002-one-project-with-per-script-staleness.md).
public enum Staleness: Equatable, Sendable {
    case current
    case artefactMissing
    case sourceChanged
    case sharedModuleChanged(String)
}

extension Staleness {
    /// `artefactExists` cannot be derived from the hashes: `gleam clean` leaves a matching hash and
    /// no file.
    public static func of(
        source: String,
        asBuilt: String?,
        artefactExists: Bool,
        shared: [SharedModule] = []
    ) -> Staleness {
        guard artefactExists else { return .artefactMissing }
        guard asBuilt == source else { return .sourceChanged }
        if let changed = shared.first(where: \.changed) {
            return .sharedModuleChanged(changed.name)
        }
        return .current
    }

    public var isStale: Bool { self != .current }
}
