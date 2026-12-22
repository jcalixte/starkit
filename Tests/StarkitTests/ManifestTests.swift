import Foundation
import Testing

@testable import StarkitCore

struct ManifestTests {
    private func read(_ json: String) throws -> [Manifest] {
        try Manifest.all(reply: Data(json.utf8), diagnostics: nil, exitStatus: 0)
    }

    @Test("a cache written before asks existed still lists every Script")
    func olderCacheDecodes() throws {
        let scripts = try read(
            """
            [{"keyword":"work","name":"Work","needs":[]},
             {"keyword":"clean","name":"Clean","needs":["running_apps"]}]
            """
        )
        #expect(scripts.map(\.keyword) == ["work", "clean"])
        #expect(scripts.allSatisfy { $0.asks == nil })
    }

    @Test("a Script that Asks carries its question, and one that Decides carries nothing")
    func asksCrossesTheWire() throws {
        let scripts = try read(
            """
            [{"keyword":"youtube","name":"Youtube","needs":[],"asks":"YouTube URL"},
             {"keyword":"work","name":"Work","needs":[],"asks":null}]
            """
        )
        #expect(scripts[0].asks == "YouTube URL")
        #expect(scripts[1].asks == nil)
    }

    @Test("an empty question is a question, not the absence of one")
    func emptyQuestionIsStillAQuestion() throws {
        let scripts = try read(#"[{"keyword":"work","name":"Work","needs":[],"asks":""}]"#)
        #expect(scripts[0].asks == "")
    }

    @Test("a cache written before other Keywords existed decodes with none")
    func olderCacheHasNoOtherKeywords() throws {
        let scripts = try read(#"[{"keyword":"youtube","name":"Youtube","needs":[]}]"#)
        #expect(scripts[0].otherKeywords.isEmpty)
    }

    @Test("other Keywords cross the wire in the order the Script declared them")
    func otherKeywordsCrossTheWire() throws {
        let scripts = try read(
            #"[{"keyword":"youtube","name":"Youtube","needs":[],"other_keywords":["yt","tube"]}]"#
        )
        #expect(scripts[0].otherKeywords == ["yt", "tube"])
    }
}
