import BartyCrouchUtility
import Foundation

/// Refuses configuration files that hold an API key. Keys come from the Keychain only.
///
/// Works on the raw text, so that keys in comments or in a file with broken TOML are found, too.
struct FileKeyGuard {
  let contents: String

  /// Values the config templates use in place of a key.
  private let placeholders: Set<String> = ["SECRET_PLACEHOLDER-FROM-RUNBARTYCROUCH", "<#Subscription Key#>"]

  /// An option named like a key, then one alternative per TOML string notation and one for a value without quotes.
  private let namedKeyPattern: String = #"""
    (?i)(?<![\w-])[\w-]*(?:secret|(?:api|auth|subscription)[_-]?key)["']?[ \t]*=[ \t]*\#
    (?:"""([\s\S]*?)(?:"""|\z)|'''([\s\S]*?)(?:'''|\z)|"([^"\n]*)|'([^'\n]*)|([^\s"'#]+))
    """#

  /// Text that looks like an OpenAI key or a DeepL key, wherever it is.
  private let keyShapePattern: String =
    #"(?i)\bsk-[\w-]{20,}|\b[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\b"#

  func check() throws {
    let hasKeyShape = contents.range(of: keyShapePattern, options: .regularExpression) != nil
    guard try !hasKeyShape && !namedValues().contains(where: isKey) else {
      throw InputError(
        "\(Configuration.fileName) holds an API key: remove the key from this file. "
          + "BartyCrouch reads it from the Keychain."
      )
    }
  }

  private func namedValues() throws -> [String] {
    let regex = try NSRegularExpression(pattern: namedKeyPattern)
    let fullRange = NSRange(contents.startIndex..., in: contents)
    return regex.matches(in: contents, range: fullRange).flatMap { match in
      (1..<match.numberOfRanges).compactMap { group in
        Range(match.range(at: group), in: contents).map { String(contents[$0]) }
      }
    }
  }

  private func isKey(_ value: String) -> Bool {
    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
    return !trimmed.isEmpty && !placeholders.contains(trimmed)
  }
}
