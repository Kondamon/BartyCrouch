@testable import BartyCrouchTranslator
import Microya
import XCTest

final class ApiErrorTests: XCTestCase {
  func testRejectedKeyIsNotEchoed() throws {
    // OpenAI answers a rejected key with parts of that key in the error message. Fake key.
    let body = #"{"error": {"message": "Incorrect API key provided: FAKE-key", "type": "invalid_request_error"}}"#
    let decoded = try? JSONDecoder().decode(OpenAITranslateErrorResponse.self, from: Data(body.utf8))
    let clientError = try XCTUnwrap(decoded)

    for statusCode in [401, 403] {
      let error = ApiError<OpenAITranslateErrorResponse>.clientError(statusCode: statusCode, clientError: clientError)
      XCTAssertFalse(error.localizedDescription.contains("FAKE-key"))
      XCTAssertTrue(error.localizedDescription.contains("\(statusCode)"))
    }
  }
}
