import Foundation

/// Raw values are the payload keys `entry.gleam` reads.
public enum Need: String, Sendable, CaseIterable {
    case runningApps = "running_apps"
}

extension Need {
    public static func all(_ declared: [String], for keyword: String) throws(Refusal) -> Set<Need> {
        var needs: Set<Need> = []
        for word in declared {
            guard let need = Need(rawValue: word) else {
                throw Refusal(
                    "The Script \"\(keyword)\" needs \"\(word)\", which this Starkit cannot gather.",
                    detail: "The vendored Vocabulary in ~/.starkit is ahead of the app; reinstall."
                )
            }
            needs.insert(need)
        }
        return needs
    }
}

/// Must stay in sync with `payload_decoder` in `entry.gleam`. A slice the **Script** did not declare
/// must be absent (`nil`), not empty.
public struct Payload: Equatable, Sendable, Codable {
    public let input: String
    public let runningApps: [String]?

    private enum CodingKeys: String, CodingKey {
        case input
        case runningApps = "running_apps"
    }

    public init(input: String, runningApps: [String]? = nil) {
        self.input = input
        self.runningApps = runningApps
    }
}

extension Payload: CustomStringConvertible {
    public var description: String {
        guard let runningApps else { return "Context()" }
        return "Context(running_apps: \(runningApps.count) — \(runningApps.joined(separator: ", ")))"
    }
}
