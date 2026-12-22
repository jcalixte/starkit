import Foundation

public struct Manifest: Equatable, Sendable, Codable {
    public let keyword: String
    public let name: String

    /// Kept as written, because decoding into `Need` would let an unknown word fail the whole
    /// listing. `Need.all` refuses it later.
    public let needs: [String]

    /// The question this **Script** asks; `nil` if it asks none.
    public let asks: String?

    public let otherKeywords: [String]

    public init(
        keyword: String,
        name: String,
        needs: [String] = [],
        asks: String? = nil,
        otherKeywords: [String] = []
    ) {
        self.keyword = keyword
        self.name = name
        self.needs = needs
        self.asks = asks
        self.otherKeywords = otherKeywords
    }

    enum CodingKeys: String, CodingKey {
        case keyword, name, needs, asks
        case otherKeywords = "other_keywords"
    }

    /// Hand-written so that fields added later decode when absent: a `manifests.json` cached by an
    /// older Starkit must still load.
    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        keyword = try fields.decode(String.self, forKey: .keyword)
        name = try fields.decode(String.self, forKey: .name)
        needs = try fields.decodeIfPresent([String].self, forKey: .needs) ?? []
        asks = try fields.decodeIfPresent(String.self, forKey: .asks)
        otherKeywords = try fields.decodeIfPresent([String].self, forKey: .otherKeywords) ?? []
    }
}

extension Manifest {
    public static func all(
        reply: Data,
        diagnostics: String?,
        exitStatus: Int32
    ) throws(Refusal) -> [Manifest] {
        guard !reply.isEmpty else {
            throw Refusal(
                "Starkit could not list your Scripts.",
                detail: diagnostics ?? "bun exited \(exitStatus) without writing an answer."
            )
        }
        do {
            return try JSONDecoder().decode([Manifest].self, from: reply)
        } catch {
            throw Refusal(
                "Starkit could not read the list of your Scripts.",
                detail: "\(error)"
            )
        }
    }
}
