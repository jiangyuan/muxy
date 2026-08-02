import Foundation

enum ForegroundProcessInspector {
    private static let scriptInterpreters: Set<String> = [
        "node",
        "bun",
        "deno",
        "python",
        "python3",
        "ruby",
        "perl",
        "sh",
        "bash",
        "zsh",
    ]

    private static let scriptExtensions: Set<String> = [
        "cjs",
        "js",
        "mjs",
        "pl",
        "py",
        "rb",
        "sh",
        "ts",
    ]

    static func executableNameCandidates(pid: UInt64) -> [String] {
        guard let invocation = ProcessArgumentsInspector.invocation(pid: pid) else { return [] }
        return executableNameCandidates(for: invocation)
    }

    static func executableNameCandidates(for invocation: ProcessInvocation) -> [String] {
        var candidates: [String] = []
        let executableName = lastPathComponent(of: invocation.executablePath)
        if let executableName {
            candidates.append(executableName)
        }

        let argumentNames = invocation.arguments.compactMap(lastPathComponent)
        if let firstArgument = argumentNames.first {
            candidates.append(firstArgument)
        }

        if isScriptInterpreter(executableName: executableName, firstArgument: argumentNames.first),
           argumentNames.count > 1
        {
            let scriptName = argumentNames[1]
            candidates.append(scriptName)
            if let normalizedScriptName = normalizedScriptEntryPoint(scriptName) {
                candidates.append(normalizedScriptName)
            }
        }
        return candidates.reduce(into: []) { result, candidate in
            if !result.contains(candidate) {
                result.append(candidate)
            }
        }
    }

    private static func isScriptInterpreter(executableName: String?, firstArgument: String?) -> Bool {
        if let executableName, scriptInterpreters.contains(executableName) {
            return true
        }
        if let firstArgument, scriptInterpreters.contains(firstArgument) {
            return true
        }
        return false
    }

    private static func normalizedScriptEntryPoint(_ scriptName: String) -> String? {
        let extensionName = (scriptName as NSString).pathExtension.lowercased()
        guard scriptExtensions.contains(extensionName) else { return nil }
        let normalized = (scriptName as NSString).deletingPathExtension
        return normalized.isEmpty ? nil : normalized
    }

    private static func lastPathComponent(of path: String) -> String? {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let component = (trimmed as NSString).lastPathComponent
        return component.isEmpty ? nil : component
    }
}
