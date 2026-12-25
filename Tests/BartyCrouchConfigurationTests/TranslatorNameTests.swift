@testable import BartyCrouchConfiguration
import Toml
import XCTest

/// Covers the `translator` name in `[update.translate]`.
final class TranslatorNameTests: XCTestCase {
    func testUnknownNameStopsWithValueAndAllowedNames() throws {
        try assertRefused(translatorLine: "translator = \"deepl\"", named: "\"deepl\"")
    }

    func testUnknownNameStopsWhenTasksLeaveTranslateOut() throws {
        try assertRefused(
            translatorLine: "translator = \"google\"",
            named: "\"google\"",
            header: "[update]\ntasks = [\"normalize\"]\n"
        )
    }

    func testNameThatIsNoStringStops() throws {
        try assertRefused(translatorLine: "translator = 5", named: "5")
    }

    func testMissingOrEmptyNameMeansMicrosoft() throws {
        for translatorLine in ["", "translator = \"\""] {
            let configuration = try load("[update.translate]\n\(translatorLine)\n")

            XCTAssertEqual(configuration.updateOptions.translate?.translator, .microsoftTranslator)
            XCTAssertTrue(configuration.updateOptions.tasks.contains(.translate))
        }
    }

    func testNoTranslateSectionLoadsWithoutTranslate() throws {
        let configuration = try load("")

        XCTAssertNil(configuration.updateOptions.translate)
        XCTAssertFalse(configuration.updateOptions.tasks.contains(.translate))
    }

    private func load(_ contents: String) throws -> Configuration {
        return try Configuration.make(toml: try Toml(withString: contents))
    }

    private func assertRefused(translatorLine: String, named value: String, header: String = "") throws {
        XCTAssertThrowsError(try load("\(header)[update.translate]\n\(translatorLine)\n")) { error in
            let message = error.localizedDescription
            for expected in [value, "microsoftTranslator", "deepL", "openAI"] {
                XCTAssertTrue(message.contains(expected), "\(expected) is missing in: \(message)")
            }
        }
    }
}
