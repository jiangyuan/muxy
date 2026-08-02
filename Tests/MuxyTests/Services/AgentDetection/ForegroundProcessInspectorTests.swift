import Darwin
import Foundation
import Testing

@testable import Muxy

@Suite("ForegroundProcessInspector")
struct ForegroundProcessInspectorTests {
    @Test("resolves executable name candidates for the current process")
    func resolvesCurrentProcess() {
        let pid = UInt64(getpid())
        let candidates = ForegroundProcessInspector.executableNameCandidates(pid: pid)
        #expect(!candidates.isEmpty)
        #expect(candidates.allSatisfy { !$0.contains("/") })
    }

    @Test("returns no candidates for an invalid pid")
    func returnsEmptyForInvalidPID() {
        #expect(ForegroundProcessInspector.executableNameCandidates(pid: 0).isEmpty)
    }

    @Test("detects an interpreter-launched agent via the script argument")
    func detectsInterpreterLaunchedAgent() {
        let executables = [AIAgentExecutable(providerID: "codex", executableNames: ["codex"])]
        let invocation = ProcessInvocation(
            executablePath: "/opt/homebrew/bin/node",
            arguments: [
                "node",
                "/Users/me/.local/share/pnpm/global/5/.pnpm/@openai+codex@0.146.0/node_modules/@openai/codex/bin/codex.js",
            ]
        )
        let nodeWrapperCandidates = ForegroundProcessInspector.executableNameCandidates(for: invocation)
        #expect(
            AIAgentDetector.providerID(forCandidateNames: nodeWrapperCandidates, executables: executables) == "codex"
        )
    }

    @Test("resolves direct executable names")
    func resolvesDirectExecutableNames() {
        let invocation = ProcessInvocation(
            executablePath: "/Users/me/.local/bin/codex",
            arguments: ["/Users/me/.local/bin/codex"]
        )

        #expect(ForegroundProcessInspector.executableNameCandidates(for: invocation) == ["codex"])
    }

    @Test("normalizes script entry points for known interpreters")
    func normalizesScriptEntryPoints() {
        let invocation = ProcessInvocation(
            executablePath: "/usr/local/bin/node",
            arguments: ["node", "/opt/tools/codex.js"]
        )

        #expect(ForegroundProcessInspector.executableNameCandidates(for: invocation) == [
            "node",
            "codex.js",
            "codex",
        ])
    }

    @Test("detects an agent launched through an executable alias")
    func detectsExecutableAlias() {
        let invocation = ProcessInvocation(
            executablePath: "/Users/me/.local/share/coco/coco",
            arguments: ["/Users/me/.local/bin/traecli"]
        )
        let candidates = ForegroundProcessInspector.executableNameCandidates(for: invocation)
        let executables = [AIAgentExecutable(providerID: "traex", executableNames: ["traex", "traecli"])]

        #expect(candidates == ["coco", "traecli"])
        #expect(AIAgentDetector.providerID(forCandidateNames: candidates, executables: executables) == "traex")
    }

    @Test("does not normalize unrelated arguments after a script entry point")
    func ignoresUnrelatedArguments() {
        let invocation = ProcessInvocation(
            executablePath: "/bin/sh",
            arguments: ["sh", "/tmp/runner.sh", "--output=/tmp/codex"]
        )

        #expect(ForegroundProcessInspector.executableNameCandidates(for: invocation) == [
            "sh",
            "runner.sh",
            "runner",
        ])
    }

    @Test("does not normalize non-script entry points")
    func preservesNonScriptEntryPoints() {
        let invocation = ProcessInvocation(
            executablePath: "/opt/homebrew/bin/node",
            arguments: ["node", "/tmp/codex-report.json"]
        )

        #expect(ForegroundProcessInspector.executableNameCandidates(for: invocation) == [
            "node",
            "codex-report.json",
        ])
    }

    @Test("does not treat arbitrary arguments as entry points")
    func ignoresArbitraryArguments() {
        let invocation = ProcessInvocation(
            executablePath: "/usr/bin/env",
            arguments: ["env", "node", "/tmp/codex.js"]
        )
        let candidates = ForegroundProcessInspector.executableNameCandidates(for: invocation)
        let executables = [AIAgentExecutable(providerID: "codex", executableNames: ["codex"])]

        #expect(candidates == ["env"])
        #expect(AIAgentDetector.providerID(forCandidateNames: candidates, executables: executables) == nil)
    }
}
