import BartyCrouchConfiguration
import BartyCrouchUtility
import Foundation
import SwiftCLI

public class UpdateCommand: Command {
  // MARK: - Command
  public let name: String = "update"
  public let shortDescription: String =
    "Update your .strings file contents with the configured tasks (default: interfaces, code, normalize)"

  /// Replaced in tests only.
  var keychain = KeychainKeyReader()

  // MARK: - Initializers
  public init() {}

  // MARK: - Instance Methods
  public func execute() throws {
    GlobalOptions.setup()
    let updateOptions = try Configuration.load().updateOptions

    // Creating all handlers first makes a missing key stop the run before any file is changed.
    for taskHandler in try makeTaskHandlers(options: updateOptions) {
      taskHandler.perform()
    }

    CommandExecution.current.failIfNeeded()
  }

  func makeTaskHandlers(options: UpdateOptions) throws -> [TaskHandler] {
    try options.tasks.map { task in
      switch task {
      case .interfaces:
        return InterfacesTaskHandler(options: options.interfaces)

      case .code:
        return CodeTaskHandler(options: options.code)

      case .transform:
        return TransformTaskHandler(options: options.transform)

      case .translate:
        return try makeTranslateTaskHandler(options: options.translate)

      case .normalize:
        return NormalizeTaskHandler(options: options.normalize)
      }
    }
  }

  private func makeTranslateTaskHandler(options: TranslateOptions?) throws -> TaskHandler {
    guard let options = options else {
      throw InputError(
        "The task 'translate' needs an [update.translate] section in \(Configuration.fileName)."
      )
    }

    return TranslateTaskHandler(options: options, secret: try keychain.secret(for: options))
  }
}
