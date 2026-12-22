@testable import BartyCrouchConfiguration
@testable import BartyCrouchKit
import BartyCrouchUtility
import XCTest

/// Stands in for `/usr/bin/security` and records the arguments of every call.
private final class FakeKeychain {
  private(set) var calls: [[String]] = []
  private let entries: [String: String]

  init(entries: [String: String]) {
    self.entries = entries
  }

  func run(arguments: [String]) -> String? {
    calls.append(arguments)
    return arguments.firstIndex(of: "-s").flatMap { entries[arguments[$0 + 1]] }
  }
}

/// Covers how the translation key enters BartyCrouch. All keys in here are fake.
final class KeychainKeyTests: XCTestCase {
  private let fakeDeepLKey: String = "FAKE-deepl-key-for-tests"
  private let fakeOpenAIKey: String = "FAKE-openai-key-for-tests"
  private let fakeFileKey: String = "FAKE-key-left-in-a-file"
  private var previousDirectory: String = ""
  private var workDirectory: URL = URL(fileURLWithPath: "/")

  override func setUpWithError() throws {
    try super.setUpWithError()
    TestHelper.shared.reset()
    TestHelper.shared.isStartedByUnitTests = true
    previousDirectory = FileManager.default.currentDirectoryPath
    workDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
    FileManager.default.changeCurrentDirectoryPath(workDirectory.path)
  }

  override func tearDownWithError() throws {
    FileManager.default.changeCurrentDirectoryPath(previousDirectory)
    try FileManager.default.removeItem(at: workDirectory)
    try super.tearDownWithError()
  }

  // MARK: - Key comes from the Keychain
  func testDeepLKeyComesFromKeychain() throws {
    let keychain = FakeKeychain(entries: ["DEEPL_AUTH_KEY": fakeDeepLKey + "\n"])
    try writeConfig(translator: "deepL")

    let secret = try translateSecret(keychain: keychain)

    XCTAssertTrue(secret == .deepL(secret: fakeDeepLKey, context: "Fake context"))
    XCTAssertEqual(
      keychain.calls,
      [["find-generic-password", "-a", NSUserName(), "-s", "DEEPL_AUTH_KEY", "-w"]]
    )
  }

  func testOpenAIKeyComesFromKeychain() throws {
    let keychain = FakeKeychain(entries: ["OPENAI_TRANSLATION_SECRET": fakeOpenAIKey + "\n"])
    try writeConfig(translator: "openAI")

    let secret = try translateSecret(keychain: keychain)

    XCTAssertTrue(secret == .openAI(secret: fakeOpenAIKey, context: "Fake context"))
    XCTAssertEqual(keychain.calls.map { $0[4] }, ["OPENAI_TRANSLATION_SECRET"])
  }

  func testMicrosoftKeyComesFromKeychain() throws {
    let keychain = FakeKeychain(entries: ["MICROSOFT_TRANSLATOR_SECRET": "FAKE-microsoft-key"])
    try writeConfig(translator: "microsoftTranslator")

    XCTAssertTrue(try translateSecret(keychain: keychain) == .microsoftTranslator(secret: "FAKE-microsoft-key"))
    XCTAssertEqual(keychain.calls.map { $0[4] }, ["MICROSOFT_TRANSLATOR_SECRET"])
  }

  func testEnvironmentIsNoWayIn() throws {
    let names = ["DEEPL_AUTH_KEY", "OPENAI_TRANSLATION_SECRET"]
    names.forEach { setenv($0, fakeDeepLKey, 1) }
    defer { names.forEach { unsetenv($0) } }
    try writeConfig(translator: "deepL")

    XCTAssertThrowsError(try translateSecret(keychain: FakeKeychain(entries: [:])))
  }

  // MARK: - Key in the file
  func testKeyInFileIsRefusedBeforeKeychainAndTasks() throws {
    let keychain = FakeKeychain(entries: ["DEEPL_AUTH_KEY": fakeDeepLKey])
    for translator in ["deepL", "openAI", "microsoftTranslator"] {
      try writeConfig(translator: translator, extraLine: "secret = \"\(fakeFileKey)\"")

      XCTAssertThrowsError(try command(keychain: keychain).execute()) { error in
        assertRefusal(error)
      }
    }
    XCTAssertEqual(keychain.calls, [])
    XCTAssertEqual(TestHelper.shared.printOutputs.count, 0)
  }

  func testKeyInFileIsRefusedInEveryNotation() throws {
    let notations = [
      "secret = '\(fakeFileKey)'",
      "secret=\"\"\"\n\(fakeFileKey)\"\"\"",
      "secret='''\n\(fakeFileKey)'''",
      "\"secret\" = \"\(fakeFileKey)\"",
      "# secret = \"\(fakeFileKey)\"",
      "secret = \"\(fakeFileKey)",
      "secret = \(fakeFileKey)",
    ]
    for notation in notations {
      try writeConfig(translator: "deepL", extraLine: notation)
      XCTAssertThrowsError(try Configuration.load(), notation) { assertRefusal($0) }
    }
  }

  func testKeyInFileIsRefusedUnderOtherNames() throws {
    let names = [
      "DEEPL_AUTH_KEY", "OPENAI_TRANSLATION_SECRET", "MICROSOFT_TRANSLATOR_SECRET",
      "apiKey", "api_key", "auth-key", "client-secret", "subscriptionKey",
    ]
    for name in names {
      try writeConfig(translator: "deepL", extraLine: "\(name) = \"\(fakeFileKey)\"")
      XCTAssertThrowsError(try Configuration.load(), name) { assertRefusal($0) }
    }
  }

  func testValueShapedLikeKeyIsRefusedAnywhere() throws {
    // Built from parts, so that no scanner mistakes the fake values for real keys.
    let openAIShape = "sk-" + String(repeating: "FAKE", count: 8)
    let deepLShape = UUID().uuidString.lowercased() + ":fx"
    for value in [openAIShape, deepLShape] {
      try writeConfig(translator: "deepL", extraLine: "# my key: \(value)")
      XCTAssertThrowsError(try Configuration.load()) { error in
        assertRefusal(error)
        XCTAssertFalse("\(error)".contains(value))
      }
    }
  }

  func testKeyBetweenPlaceholderMarkersIsRefused() throws {
    try writeConfig(translator: "deepL", extraLine: "secret = \"<#\(fakeFileKey)#>\"")
    XCTAssertThrowsError(try Configuration.load()) { assertRefusal($0) }
  }

  func testProseAboutSecretsIsNoKey() throws {
    try writeConfig(translator: "deepL", extraLine: "# The secret: keep texts short. See the api key docs.")
    XCTAssertNoThrow(try Configuration.load())
  }

  func testKeyInFileIsRefusedInNormalRunsAndLint() throws {
    try writeConfig(translator: "deepL", tasks: ["normalize"], extraLine: "secret = \"\(fakeFileKey)\"")

    XCTAssertThrowsError(try command(keychain: FakeKeychain(entries: [:])).execute()) { assertRefusal($0) }
    XCTAssertThrowsError(try LintCommand().execute()) { assertRefusal($0) }
  }

  func testEmptyAndPlaceholderSecretsAreNoKeys() throws {
    let lines = [
      "secret = \"\" # intentionally empty\ncontext2 = \"text\"",
      "secret = \"SECRET_PLACEHOLDER-FROM-RUNBARTYCROUCH\"",
      "secret = \"<#Subscription Key#>\"",
    ]
    for line in lines {
      let keychain = FakeKeychain(entries: ["DEEPL_AUTH_KEY": fakeDeepLKey])
      try writeConfig(translator: "deepL", extraLine: line)

      XCTAssertTrue(try translateSecret(keychain: keychain) == .deepL(secret: fakeDeepLKey, context: "Fake context"))
    }
  }

  // MARK: - No key
  func testMissingOrEmptyKeychainEntryStopsWithNoKey() throws {
    let stringsFile = workDirectory.appendingPathComponent("en.lproj/Localizable.strings")
    let unsortedContents = "\"b\" = \"B\";\n\"a\" = \"A\";\n"
    try FileManager.default.createDirectory(
      at: stringsFile.deletingLastPathComponent(),
      withIntermediateDirectories: true
    )
    try unsortedContents.write(to: stringsFile, atomically: true, encoding: .utf8)

    for entries in [[:], ["DEEPL_AUTH_KEY": "\n"]] {
      try writeConfig(translator: "deepL", tasks: ["normalize", "translate"])

      XCTAssertThrowsError(try command(keychain: FakeKeychain(entries: entries)).execute()) { error in
        XCTAssertTrue(error.localizedDescription.contains("no key"))
        XCTAssertTrue(error.localizedDescription.contains("DEEPL_AUTH_KEY"))
      }
    }
    XCTAssertEqual(TestHelper.shared.printOutputs.count, 0, "No task may run without a key")
    XCTAssertEqual(try String(contentsOf: stringsFile, encoding: .utf8), unsortedContents)

    // The same file is changed by normalize alone, so the check above can fail.
    try writeConfig(translator: "deepL", tasks: ["normalize"])
    try command(keychain: FakeKeychain(entries: [:])).execute()
    XCTAssertNotEqual(try String(contentsOf: stringsFile, encoding: .utf8), unsortedContents)
  }

  func testTranslateTaskWithoutSectionStops() throws {
    let keychain = FakeKeychain(entries: ["DEEPL_AUTH_KEY": fakeDeepLKey])
    try "[update]\ntasks = [\"translate\"]\n".write(toFile: Configuration.fileName, atomically: true, encoding: .utf8)

    XCTAssertThrowsError(try command(keychain: keychain).execute()) { error in
      XCTAssertTrue(error.localizedDescription.contains("[update.translate]"))
    }
    XCTAssertEqual(keychain.calls, [])
  }

  func testTranslateIsDefaultTaskOnlyWithSection() throws {
    XCTAssertFalse(try Configuration.load().updateOptions.tasks.contains(.translate))

    try "[update.translate]\ntranslator = \"deepL\"\n"
      .write(toFile: Configuration.fileName, atomically: true, encoding: .utf8)
    XCTAssertTrue(try Configuration.load().updateOptions.tasks.contains(.translate))
  }

  func testNormalRunNeedsNoKey() throws {
    let keychain = FakeKeychain(entries: [:])
    try writeConfig(translator: "deepL", tasks: ["normalize"])

    XCTAssertNoThrow(try command(keychain: keychain).execute())
    XCTAssertEqual(keychain.calls, [])
  }

  // MARK: - No key in any output
  func testKeyIsInNoOutputOfTranslateRun() throws {
    let keychain = FakeKeychain(entries: ["DEEPL_AUTH_KEY": fakeDeepLKey])
    try writeConfig(translator: "deepL")

    // The folder has no strings files, so the task runs without sending anything.
    try command(keychain: keychain).execute()

    XCTAssertEqual(keychain.calls.count, 1)
    XCTAssertFalse(TestHelper.shared.printOutputs.isEmpty)
    XCTAssertFalse(TestHelper.shared.printOutputs.contains { $0.message.contains(fakeDeepLKey) })
  }

  func testKeyIsNotWrittenBackToConfig() throws {
    try writeConfig(translator: "deepL", extraLine: "secret = \"\"")

    let contents = try Configuration.load().tomlContents()

    XCTAssertFalse(contents.contains("secret"))
    XCTAssertTrue(contents.contains("translator = \"deepL\""))
    XCTAssertTrue(contents.contains("context = \"Fake context\""))
  }
}

// MARK: - Helpers
extension KeychainKeyTests {
  private func command(keychain: FakeKeychain) -> UpdateCommand {
    let command = UpdateCommand()
    command.keychain = KeychainKeyReader(runSecurity: keychain.run)
    return command
  }

  private func translateSecret(keychain: FakeKeychain) throws -> Secret {
    let options = try Configuration.load().updateOptions
    let handlers = try command(keychain: keychain).makeTaskHandlers(options: options)
    return try XCTUnwrap(handlers.compactMap { $0 as? TranslateTaskHandler }.first).secret
  }

  private func writeConfig(
    translator: String,
    tasks: [String] = ["translate"],
    extraLine: String = ""
  ) throws {
    let contents = """
      [update]
      tasks = \(tasks)

      [update.translate]
      paths = ["."]
      translator = "\(translator)"
      context = "Fake context"
      \(extraLine)
      """
    try contents.write(toFile: Configuration.fileName, atomically: true, encoding: .utf8)
  }

  private func assertRefusal(_ error: Error, line: UInt = #line) {
    XCTAssertTrue(error.localizedDescription.contains("remove the key from this file"), line: line)
    XCTAssertFalse("\(error) \(error.localizedDescription)".contains(fakeFileKey), line: line)
  }
}
