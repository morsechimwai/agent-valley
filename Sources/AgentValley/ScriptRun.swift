import Foundation

/// What one run of a program came to.
struct ScriptRun: Equatable {
    let status: Int32
    /// Standard output, trimmed of whitespace at both ends.
    let out: String
    let err: String
    let timedOut: Bool
}

extension ScriptRun {
    /// Runs one program, nothing on stdin. Waits `timeout` seconds at most, then ends it.
    static func run(_ executable: URL, _ arguments: [String], timeout: TimeInterval, environment: [String: String]? = nil) -> ScriptRun {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        if let environment { process.environment = environment }
        let out = Pipe(), err = Pipe()
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = out
        process.standardError = err
        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }
        do { try process.run() } catch { return ScriptRun(status: -1, out: "", err: "\(error)", timedOut: false) }
        // Read on the side so a full pipe never holds the process back.
        var outData = Data(), errData = Data()
        let lock = NSLock()
        let reads = DispatchGroup()
        for (pipe, keep) in [(out, 0), (err, 1)] {
            DispatchQueue.global().async(group: reads) {
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                lock.lock()
                if keep == 0 { outData = data } else { errData = data }
                lock.unlock()
            }
        }
        let timedOut = exited.wait(timeout: .now() + timeout) == .timedOut
        if timedOut {
            process.terminate()
            // One that ignores that is ended, so the reads below always finish.
            if exited.wait(timeout: .now() + 1) == .timedOut { kill(process.processIdentifier, SIGKILL) }
        }
        // A child it left running can hold the pipes open for as long as it likes: 2 s, then go on without.
        // ponytail: such a run comes back with no output; read in chunks if that output is ever needed.
        _ = reads.wait(timeout: .now() + 2)
        lock.lock()
        let (outBytes, errBytes) = (outData, errData)
        lock.unlock()
        let trimmed = CharacterSet.whitespacesAndNewlines
        return ScriptRun(
            status: timedOut ? -1 : process.terminationStatus,
            out: (String(data: outBytes, encoding: .utf8) ?? "").trimmingCharacters(in: trimmed),
            err: (String(data: errBytes, encoding: .utf8) ?? "").trimmingCharacters(in: trimmed),
            timedOut: timedOut)
    }
}
