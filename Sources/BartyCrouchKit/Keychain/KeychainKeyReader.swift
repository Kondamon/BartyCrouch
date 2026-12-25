import BartyCrouchConfiguration
import BartyCrouchUtility
import Foundation
import HandySwift

/// The real `security` command line tool.
struct SecurityTool {
  var executable: String = "/usr/bin/security"
  /// How long the tool may take. A locked Keychain can wait for a password that nobody types.
  var timeLimit: TimeInterval = .seconds(30)

  /// Returns the output of the tool or `nil` if it failed, throws if it did not answer in time.
  func run(arguments: [String]) throws -> String? {
    let process = Process()
    let outputPipe = Pipe()
    let exited = DispatchSemaphore(value: 0)
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    process.standardOutput = outputPipe
    process.standardError = FileHandle.nullDevice
    process.terminationHandler = { _ in exited.signal() }

    guard (try? process.run()) != nil else { return nil }
    let deadline = DispatchTime.now() + timeLimit
    let readOutput = readInBackground(outputPipe.fileHandleForReading)

    guard exited.wait(timeout: deadline) == .success, let output = readOutput(deadline) else {
      stop(process, exited: exited)
      throw InputError(
        "Keychain locked or not answering: no reply within \(Int(timeLimit)) seconds. "
          + "Unlock the login Keychain and run BartyCrouch again."
      )
    }

    return process.terminationStatus == 0 ? String(data: output, encoding: .utf8) : nil
  }

  /// Drains the pipe on another thread, so that reading can not outlast the time limit.
  /// The returned closure gives the output, or `nil` if the pipe is still open at the deadline.
  private func readInBackground(_ handle: FileHandle) -> (DispatchTime) -> Data? {
    let finished = DispatchSemaphore(value: 0)
    var output = Data()

    DispatchQueue.global(qos: .userInitiated).async {
      output = handle.readDataToEndOfFile()
      finished.signal()
    }

    return { deadline in finished.wait(timeout: deadline) == .success ? output : nil }
  }

  /// Ends a tool that is still running, by force if it ignores the request.
  private func stop(_ process: Process, exited: DispatchSemaphore) {
    guard process.isRunning else { return }
    process.terminate()

    if exited.wait(timeout: .now() + 1) == .timedOut {
      kill(process.processIdentifier, SIGKILL)
      _ = exited.wait(timeout: .now() + 1)
    }
  }
}

/// Reads the API key of a translator from the login Keychain, the only way for a key into BartyCrouch.
struct KeychainKeyReader {
  /// Runs `/usr/bin/security` with the given arguments, returns its output or `nil` if it failed.
  var runSecurity: (_ arguments: [String]) throws -> String? = SecurityTool().run

  func secret(for options: TranslateOptions) throws -> Secret {
    let apiKey = try self.apiKey(service: options.translator.keychainService)

    switch options.translator {
    case .microsoftTranslator:
      return .microsoftTranslator(secret: apiKey)

    case .deepL:
      return .deepL(secret: apiKey, context: options.context)

    case .openAI:
      return .openAI(secret: apiKey, context: options.context)
    }
  }

  private func apiKey(service: String) throws -> String {
    let output = try runSecurity(["find-generic-password", "-a", NSUserName(), "-s", service, "-w"])
    let apiKey = output?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

    guard !apiKey.isEmpty else {
      throw InputError(
        "no key: could not read \(service) from the Keychain. If the entry is missing, "
          + "add it as described in the README section 'API keys'."
      )
    }

    return apiKey
  }
}

extension Translator {
  /// The name of the Keychain entry holding the key.
  var keychainService: String {
    switch self {
    case .microsoftTranslator:
      return "MICROSOFT_TRANSLATOR_SECRET"

    case .deepL:
      return "DEEPL_AUTH_KEY"

    case .openAI:
      return "OPENAI_TRANSLATION_SECRET"
    }
  }
}
