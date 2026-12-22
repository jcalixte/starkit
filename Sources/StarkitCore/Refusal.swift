import Foundation

public struct Refusal: Error, Equatable {
    /// One sentence: shown as a single menu-bar item.
    public let reason: String

    public let detail: String?

    public init(_ reason: String, detail: String? = nil) {
        self.reason = reason
        self.detail = detail
    }
}
