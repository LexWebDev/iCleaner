import Foundation

struct CommandResult: Sendable {
    let status: Int32
    let output: String
    let errorText: String
}

/// Runs a system tool without blocking Swift's own threads: Finder may wait for a password for minutes.
enum CommandRunner {
    static func run(_ executable: String, _ arguments: [String]) async -> CommandResult {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: runBlocking(executable, arguments))
            }
        }
    }

    private static func runBlocking(_ executable: String, _ arguments: [String]) -> CommandResult {
        let process = Process()
        let output = Pipe()
        let errors = Pipe()
        process.executableURL = URL(filePath: executable)
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = errors

        do {
            try process.run()
        } catch {
            return CommandResult(status: -1, output: "", errorText: error.localizedDescription)
        }

        let outputData = output.fileHandleForReading.readDataToEndOfFile()
        let errorData = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        return CommandResult(
            status: process.terminationStatus,
            output: String(bytes: outputData, encoding: .utf8) ?? "",
            errorText: String(bytes: errorData, encoding: .utf8) ?? ""
        )
    }
}
