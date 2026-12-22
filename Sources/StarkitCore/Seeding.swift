/// `src/scripts/` is the user's; everything else under `seed/` is the **Shelf**'s to replace.
public enum Seeding {
    public enum Verdict: Equatable, Sendable {
        /// **Shelf**-owned: written whenever it differs.
        case vendor

        /// The user's, not there yet: written once.
        case seed

        /// The user's, already there: left alone.
        case keep

        /// Not seed content.
        case skip
    }

    private static let yours = "src/scripts/"
    private static let generated = "build/"

    /// Generated per home by `Starkit registry`: another machine's copy would name **Scripts** this
    /// home does not have.
    private static let perHome = "src/registry.gleam"

    /// `path` is relative to the seed root, with no leading `./`.
    public static func verdict(for path: String, destinationExists: Bool) -> Verdict {
        if path.hasPrefix(generated) { return .skip }
        if path == perHome { return .skip }
        if path.hasSuffix(".DS_Store") { return .skip }
        guard path.hasPrefix(yours) else { return .vendor }
        return destinationExists ? .keep : .seed
    }
}
