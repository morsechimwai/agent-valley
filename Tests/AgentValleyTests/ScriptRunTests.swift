import XCTest
@testable import AgentValley

final class ScriptRunTests: XCTestCase {
    // A child left holding the pipes must not hold the caller: the run ends soon after the program does.
    func testAChildHoldingThePipesDoesNotHoldTheRun() {
        let started = Date()
        let run = ScriptRun.run(URL(fileURLWithPath: "/bin/sh"), ["-c", "sleep 6 &"], timeout: 10)
        XCTAssertEqual(run.status, 0)
        XCTAssertFalse(run.timedOut)
        XCTAssertLessThan(Date().timeIntervalSince(started), 4)
    }
    func testARunReadsStdoutTrimmed() {
        let run = ScriptRun.run(URL(fileURLWithPath: "/bin/echo"), ["hi"], timeout: 10)
        XCTAssertEqual(run, ScriptRun(status: 0, out: "hi", err: "", timedOut: false))
    }
}
