import Foundation

/// Not a TOML parser: reads only `key = "value"` on its own line, with `#` starting a comment.
/// Anything else is ignored.
public enum Overrides {
    public static func read(_ text: String, keys: [String]) -> [String: String] {
        var found: [String: String] = [:]
        // `isNewline` instead of `separator: "\n"`, because CRLF is a single Character that is not
        // `"\n"`.
        for line in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.hasPrefix("#"), let equals = trimmed.firstIndex(of: "=") else { continue }
            let key = trimmed[..<equals].trimmingCharacters(in: .whitespaces)
            guard keys.contains(key) else { continue }
            let value = trimmed[trimmed.index(after: equals)...]
                .trimmingCharacters(in: .whitespaces)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            if !value.isEmpty { found[key] = value }
        }
        return found
    }
}
