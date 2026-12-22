import Foundation
import StarkitCore

/// Read off the thread that waits for the child, so a child that never closes its stdout cannot
/// outlast the deadline; and every pipe concurrently, so one cannot deadlock another by filling its
/// 64 KB buffer.
final class Drain {
    /// Written by the queue `drain` starts and read only after `DispatchGroup.wait` has returned,
    /// which is all the synchronisation it has.
    private(set) var data = Data()

    var text: String? {
        let text = String(decoding: data, as: UTF8.self)
            .withoutTerminalColour
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    func drain(_ pipe: Pipe, in group: DispatchGroup) {
        DispatchQueue.global().async(group: group) {
            self.data = pipe.fileHandleForReading.readDataToEndOfFile()
        }
    }
}
