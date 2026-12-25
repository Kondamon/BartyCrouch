import BartyCrouchConfiguration
import BartyCrouchUtility
import Foundation

/// The real `security` command line tool.
struct SecurityTool {
  var executable: String = "/usr/bin/security"
  var timeLimit: TimeInterval = 30

  func run(arguments: [String]) throws -> String? {
    let process = Process()
    let outputPipe = Pipe()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    process.standardOutput = outputPipe
    process.standardError = FileHandle.nullDevice

    guard (try? process.run()) != nil else { return nil }
    let output = outputPipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()

    return process.terminationStatus == 0 ? String(data: output, encoding: .utf8) : nil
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
