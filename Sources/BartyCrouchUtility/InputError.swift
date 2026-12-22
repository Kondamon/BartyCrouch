import Foundation

/// Stops BartyCrouch with a message for the user. Its text is what the command line prints.
public struct InputError: LocalizedError {
    public let errorDescription: String?

    public init(_ message: String) {
        self.errorDescription = message
    }
}
