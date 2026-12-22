import Foundation

/// Must stay in sync with the **Effect** vocabulary in `starkit.gleam`: nothing generates one from
/// the other.
public enum Effect: Equatable, Sendable {
    case open(app: String)
    case browse(url: String)
    case kill(app: String)
    case copy(text: String)
    case paste(text: String)
    case seat(side: Side)
    case notify(message: String)
}

/// Which side of the main screen a **Seat** puts the other screen on.
public enum Side: String, Equatable, Sendable, Decodable {
    case left, top, right, bottom
}

extension Side {
    public var written: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    public var said: String {
        switch self {
        case .left: "to the left of"
        case .right: "to the right of"
        case .top: "above"
        case .bottom: "below"
        }
    }
}

extension Effect {
    /// `diagnostics` must already have its colour stripped. `exitStatus` is only reported:
    /// `run.mjs` exits 1 after writing a **Refusal**, so the reply is read first.
    public static func all(
        inReplyTo keyword: String,
        reply: Data,
        diagnostics: String?,
        exitStatus: Int32
    ) throws(Refusal) -> [Effect] {
        guard !reply.isEmpty else {
            throw Refusal(
                "The Script \"\(keyword)\" failed while it was running.",
                detail: diagnostics ?? "bun exited \(exitStatus) without writing an answer."
            )
        }

        let keys: Keys
        do {
            keys = try JSONDecoder().decode(Keys.self, from: reply)
        } catch {
            throw Refusal(
                "Starkit could not read what \"\(keyword)\" answered.",
                detail: "\(error)"
            )
        }

        if let refusal = keys.refusal { throw Refusal(refusal) }
        return keys.effects ?? []
    }

    private struct Keys: Decodable {
        let effects: [Effect]?
        let refusal: String?
    }
}

extension Effect: Decodable {
    private enum Key: String, CodingKey {
        case kind, app, url, text, side, message
    }

    /// Must stay in sync with `tagged` in `entry.gleam`.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: Key.self)
        let kind = try container.decode(String.self, forKey: .kind)
        switch kind {
        case "open": self = .open(app: try container.decode(String.self, forKey: .app))
        case "browse": self = .browse(url: try container.decode(String.self, forKey: .url))
        case "kill": self = .kill(app: try container.decode(String.self, forKey: .app))
        case "copy": self = .copy(text: try container.decode(String.self, forKey: .text))
        case "paste": self = .paste(text: try container.decode(String.self, forKey: .text))
        case "seat": self = .seat(side: try container.decode(Side.self, forKey: .side))
        case "notify": self = .notify(message: try container.decode(String.self, forKey: .message))
        default:
            throw DecodingError.dataCorruptedError(
                forKey: .kind,
                in: container,
                debugDescription:
                    "\"\(kind)\" is not an Effect this Starkit knows. The vendored Vocabulary in "
                    + "~/.starkit is ahead of the app; reinstall."
            )
        }
    }
}

extension Effect: CustomStringConvertible {
    public var description: String {
        switch self {
        case .open(let app): "Open(\(String(reflecting: app)))"
        case .browse(let url): "Browse(\(String(reflecting: url)))"
        case .kill(let app): "Kill(\(String(reflecting: app)))"
        case .copy(let text): "Copy(\(String(reflecting: text)))"
        case .paste(let text): "Paste(\(String(reflecting: text)))"
        case .seat(let side): "Seat(\(side.written))"
        case .notify(let message): "Notify(\(String(reflecting: message)))"
        }
    }
}
