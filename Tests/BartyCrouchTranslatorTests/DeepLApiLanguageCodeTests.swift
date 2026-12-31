@testable import BartyCrouchTranslator
import Foundation
import XCTest

/// Checks the DeepL language codes in the request body. Needs no network and no key.
final class DeepLApiLanguageCodeTests: XCTestCase {
  private static let allLanguages: [Language] = [
    .afrikaans, .arabic, .assamese, .bangla, .bosnian, .bulgarian, .cantoneseTraditional, .catalan,
    .chineseSimplified, .chineseTraditional, .traditionalChinese, .simplifiedChinese, .croatian, .czech,
    .dari, .danish, .dutch, .english, .estonian, .fijian, .filipino, .finnish, .french, .frenchCanada,
    .german, .greek, .gujarati, .haitianCreole, .hebrew, .hindi, .hmongDaw, .hungarian, .icelandic,
    .indonesian, .irish, .italian, .japanese, .kannada, .kazakh, .klingon, .klingonPlqad, .korean,
    .kurdishCentral, .kurdishNorthern, .latvian, .lithuanian, .malagasy, .malay, .malayalam, .maltese, .maori,
    .marathi, .norwegian, .odia, .pashto, .persian, .polish, .portugueseBrazil, .portuguesePortugal, .punjabi,
    .queretaroOtomi, .romanian, .russian, .samoan, .serbianCyrillic, .serbianLatin, .slovak, .slovenian,
    .spanish, .swahili, .swedish, .tahitian, .tamil, .telugu, .thai, .tongan, .turkish, .ukrainian, .urdu,
    .vietnamese, .welsh, .yucatecMaya,
  ]

  func testPortugueseBrazilTargetIsBrazilian() throws {
    XCTAssertEqual(try requestValue("target_lang", from: .english, to: .portugueseBrazil), "PT-BR")
  }

  func testPortugueseBrazilSourceStaysRootCode() throws {
    XCTAssertEqual(try requestValue("source_lang", from: .portugueseBrazil, to: .english), "PT")
  }

  func testOtherLanguagesKeepTheirTargetCode() throws {
    for language in Self.allLanguages where language != .portugueseBrazil {
      XCTAssertEqual(try requestValue("target_lang", from: .english, to: language), unchangedCode(language))
    }
  }

  func testAllLanguagesKeepTheirSourceCode() throws {
    for language in Self.allLanguages {
      XCTAssertEqual(try requestValue("source_lang", from: language, to: .english), unchangedCode(language))
    }
  }

  private func unchangedCode(_ language: Language) -> String {
    language == .chineseSimplified ? "ZH" : language.rawValue.uppercased()
  }

  private func requestValue(_ name: String, from source: Language, to target: Language) throws -> String? {
    let endpoint = DeepLApi.translate(texts: ["Love"], from: source, to: target, context: nil, apiKey: "")
    guard case let .post(body) = endpoint.method else {
      XCTFail("Expected a POST request")
      return nil
    }

    var components = URLComponents()
    components.percentEncodedQuery = try XCTUnwrap(String(data: body, encoding: .utf8))
    return components.queryItems?.first { $0.name == name }?.value
  }
}
