import Foundation

extension String {
    /// `gleam` and bun both write colour escapes even into a pipe with `NO_COLOR=1` (ADR 0003).
    public var withoutTerminalColour: String {
        replacingOccurrences(
            of: "\u{1B}\\[[0-9;?]*[ -/]*[@-~]",
            with: "",
            options: .regularExpression
        )
    }
}
