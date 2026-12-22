import AppKit
import StarkitCore

/// Nothing here may spawn a process: the budget is ≤ 5 ms (`DESIGN.md` §4).
struct ContextGatherer {
    func payload(input: String, keyword: String, needs: [String]) throws(Refusal) -> Payload {
        let needed = try Need.all(needs, for: keyword)
        return Payload(
            input: input,
            runningApps: needed.contains(.runningApps) ? Self.runningApps() : nil
        )
    }

    /// The first read of `runningApplications` in a process costs 2.8–7.8 ms, every later one
    /// 0.006–0.016 ms.
    static func warm() {
        _ = runningApps()
    }

    /// `.regular` also drops Starkit itself, which is `.accessory`.
    private static func runningApps() -> [String] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap(\.localizedName)
    }
}
