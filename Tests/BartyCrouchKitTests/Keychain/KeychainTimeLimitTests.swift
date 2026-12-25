@testable import BartyCrouchConfiguration
@testable import BartyCrouchKit
import XCTest

/// Runs the real process path of the Keychain read, with a shell standing in for `/usr/bin/security`.
final class KeychainTimeLimitTests: XCTestCase {
  private let pidFile: URL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

  override func tearDownWithError() throws {
    try? FileManager.default.removeItem(at: pidFile)
    try super.tearDownWithError()
  }

  func testKeychainThatNeverAnswersStopsAfterTimeLimit() throws {
    try assertStopsAndLeavesNoChild(shellSetup: "")
  }

  func testChildThatIgnoresTerminateIsKilled() throws {
    try assertStopsAndLeavesNoChild(shellSetup: "trap '' TERM; ")
  }

  func testAnswerWithinTimeLimitIsReturned() throws {
    let tool = SecurityTool(executable: "/bin/sh", timeLimit: 20)

    XCTAssertEqual(try tool.run(arguments: ["-c", "echo FAKE-key"]), "FAKE-key\n")
    XCTAssertNil(try tool.run(arguments: ["-c", "echo FAKE-key; exit 44"]))
  }

  func testPipeHeldOpenAfterExitStopsAfterTimeLimit() {
    let tool = SecurityTool(executable: "/bin/sh", timeLimit: 2)
    let startedAt = Date()

    XCTAssertThrowsError(try tool.run(arguments: ["-c", "sleep 10 & echo FAKE-key"])) { error in
      XCTAssertTrue(error.localizedDescription.contains("Keychain locked or not answering"))
    }
    XCTAssertLessThan(Date().timeIntervalSince(startedAt), 8)
  }

  private func assertStopsAndLeavesNoChild(shellSetup: String) throws {
    let tool = SecurityTool(executable: "/bin/sh", timeLimit: 2)
    let script = "\(shellSetup)echo $$ > '\(pidFile.path)'; exec sleep 10"
    let reader = KeychainKeyReader { _ in try tool.run(arguments: ["-c", script]) }
    let startedAt = Date()

    XCTAssertThrowsError(try reader.secret(for: deepLOptions())) { error in
      XCTAssertTrue(
        error.localizedDescription.contains("Keychain locked or not answering"),
        error.localizedDescription
      )
    }
    XCTAssertLessThan(Date().timeIntervalSince(startedAt), 8)

    let contents = try String(contentsOf: pidFile, encoding: .utf8)
    let childId = try XCTUnwrap(pid_t(contents.trimmingCharacters(in: .whitespacesAndNewlines)))
    XCTAssertEqual(kill(childId, 0), -1, "The child process is still there")
  }

  private func deepLOptions() -> TranslateOptions {
    return TranslateOptions(
      paths: ["."],
      subpathsToIgnore: [],
      translator: .deepL,
      context: "",
      sourceLocale: "en",
      separateWithEmptyLine: true
    )
  }
}
