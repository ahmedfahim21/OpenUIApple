import Foundation
import Testing
@testable import OpenUIApple

@MainActor
struct ToolTests {
    @Test func toolKindRequiresExplicitValue() {
        #expect(AppleTool.Kind(rawValue: "query") == .query)
        #expect(AppleTool.Kind(rawValue: "mutation") == .mutation)
        #expect(AppleTool.Kind(rawValue: "Mutation") == nil)
        #expect(AppleTool.Kind(rawValue: "") == nil)
    }

    struct Args: Codable { let n: Int }
    enum Failure: Error { case offline }

    func settle(_ doc: AppleDocument) async throws {
        for _ in 0..<200 where !doc.pendingTools.isEmpty { try await Task.sleep(for: .milliseconds(2)) }
        try #require(doc.pendingTools.isEmpty)
    }

    @Test func queryAndDependency() async throws {
        var reads: [Int] = []
        let query = AppleTool("double", kind: .query, description: "Double n") { (args: Args) in
            reads.append(args.n)
            return Args(n: args.n * 2)
        }
        let doc = try AppleDocument(components: [], tools: [query])
        doc.push("""
        $n = 2
        a = Query("double", {n: $n}, {n: 0})
        b = Query("double", {n: a.n}, {n: 0})
        root = Metric("Result", b.n)
        """)
        #expect(reads.isEmpty && doc.pendingTools.isEmpty)
        doc.finish()
        #expect(doc.errors.isEmpty)
        try await settle(doc)
        #expect(reads == [2,4])
        #expect(doc.blocks.first?.value.number == 8)
        doc.edit("$unrelated", .bool(true))
        #expect(doc.pendingTools.isEmpty)
        doc.edit("$n", .number(5))
        try await settle(doc)
        #expect(reads == [2,4,5,10])
        #expect(doc.blocks.first?.value.number == 20)
    }

    @Test func mutationRequiresActionAndResumesOnce() async throws {
        var writes: [Int] = []
        let save = AppleTool("save", kind: .mutation, description: "Save n") { (args: Args) in
            writes.append(args.n)
            return args.n + 1
        }
        let doc = try AppleDocument(components: [], tools: [save])
        doc.push("""
        $n = 1
        m = Mutation("save", {n: $n})
        root = Card([Button("Save", Action([@Run(m), @Set($n, m.data)])), Text(m.status)])
        """)
        doc.finish()
        #expect(writes.isEmpty && doc.pendingTools.isEmpty && doc.errors.isEmpty)
        let plan = try #require(doc.blocks.first?.action)
        doc.perform(plan)
        doc.perform(plan)
        #expect(doc.pendingTools == ["m"])
        #expect(doc.blocks.last?.lines == ["loading"])
        try await settle(doc)
        #expect(writes == [1] && doc.state == ["$n":"2"])
        #expect(doc.blocks.last?.lines == ["success"])
    }

    @Test func retryNeverRepeatsMutation() async throws {
        var writes = 0
        let save = AppleTool("save", kind: .mutation, description: "Save") { (args: Args) throws -> Int in
            writes += 1
            throw Failure.offline
        }
        let doc = try AppleDocument(components: [], tools: [save])
        doc.push("""
        $n = 1
        m = Mutation("save", {n: $n})
        root = Card([Button("Save", Action([@Run(m), @Set($n, 2)])), Text(m.status)])
        """)
        doc.finish()
        let initial = doc.state
        doc.perform(try #require(doc.blocks.first?.action))
        try await settle(doc)
        #expect(doc.toolFailures["m"] != nil && doc.blocks.last?.lines == ["error"])
        doc.retryQueries()
        try await settle(doc)
        #expect(writes == 1 && doc.state == initial && doc.toolFailures["m"] != nil)
    }

    @Test func retryQueryAndRejectWrongKind() async throws {
        var calls = 0
        let read = AppleTool("read", kind: .query, description: "Read") { (args: Args) in
            calls += 1
            if calls == 1 { throw Failure.offline }
            return args.n
        }
        let doc = try AppleDocument(components: [], tools: [read])
        doc.push("q = Query(\"read\", {n: 8}, 0)\nroot = Metric(\"Count\", q)")
        doc.finish()
        try await settle(doc)
        #expect(doc.toolFailures["q"] != nil)
        doc.retryQueries()
        try await settle(doc)
        #expect(calls == 2 && doc.toolFailures.isEmpty && doc.blocks.first?.value.number == 8)
        doc.reset()
        doc.push("m = Mutation(\"read\", {n: 1})\nroot = Button(\"Go\", @Run(m))")
        doc.finish()
        #expect(!doc.errors.isEmpty && calls == 2)
    }

    @Test func resetCancelsOldJob() async throws {
        let read = AppleTool("delay", kind: .query, description: "Wait") { (args: Args) in
            try await Task.sleep(for: .seconds(30))
            return args.n
        }
        let doc = try AppleDocument(components: [], tools: [read])
        doc.push("q = Query(\"delay\", {n: 9}, 0)\nroot = Metric(\"Old\", q)")
        doc.finish()
        #expect(doc.pendingTools == ["q"])
        await Task.yield()
        doc.reset()
        doc.push("root = Text(\"New\")")
        doc.finish()
        await Task.yield()
        #expect(doc.blocks.first?.lines == ["New"] && doc.pendingTools.isEmpty && doc.toolFailures.isEmpty)
    }
}

extension ToolTests {
    @Test func refetchKeepsLastResultUntilTheNewOneArrives() async throws {
        let double = AppleTool("double", kind: .query, description: "Double n") { (args: Args) in
            try await Task.sleep(for: .milliseconds(20))
            return args.n * 2
        }
        let doc = try AppleDocument(components: [], tools: [double])
        doc.push("$n = 2\nprice = Query(\"double\", {n: $n}, 0)\nroot = Metric(\"Price\", price)")
        doc.finish()
        try await settle(doc)
        #expect(doc.blocks.first?.value.number == 4)
        doc.edit("$n", .number(3))
        #expect(doc.pendingTools == ["price"])
        #expect(doc.blocks.first?.value.number == 4)
        try await settle(doc)
        #expect(doc.blocks.first?.value.number == 6)
    }

    @Test func failedRefetchFallsBackToDefaultsAndExplainsDecoding() async throws {
        var calls = 0
        let read = AppleTool("read", kind: .query, description: "Read") { (args: Args) in
            calls += 1
            if calls == 2 { throw Failure.offline }
            return args.n
        }
        let doc = try AppleDocument(components: [], tools: [read])
        doc.push("$n = 1\nq = Query(\"read\", {n: $n}, 0)\nbad = Query(\"read\", {wrong: 1}, 0)\nroot = Card([Metric(\"Q\", q), Metric(\"Bad\", bad)])")
        doc.finish()
        try await settle(doc)
        #expect(doc.blocks.first?.value.number == 1)
        #expect(doc.toolFailures["bad"]?.contains("keyNotFound") == true)
        doc.edit("$n", .number(5))
        try await settle(doc)
        #expect(doc.toolFailures["q"] != nil && doc.blocks.first?.value.number == 0)
    }
}
