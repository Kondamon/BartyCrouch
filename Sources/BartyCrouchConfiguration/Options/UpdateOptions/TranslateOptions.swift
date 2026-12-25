import BartyCrouchUtility
import Foundation
import MungoHealer
import Toml

public enum Translator: String, CaseIterable {
    case microsoftTranslator
    case deepL
    case openAI
}

public struct TranslateOptions {
    public let paths: [String]
    public let subpathsToIgnore: [String]
    public let translator: Translator
    public let context: String
    public let sourceLocale: String
    public let separateWithEmptyLine: Bool
}

extension TranslateOptions: TomlCodable {
    static func make(toml: Toml) throws -> TranslateOptions {
        let update: String = "update"
        let translate: String = "translate"

        guard toml.hasTable(update, translate) else {
            throw MungoError(
                source: .invalidUserInput,
                message: "No [update.translate] options provided."
            )
        }

        return TranslateOptions(
            paths: toml.filePaths(update, translate, singularKey: "path", pluralKey: "paths"),
            subpathsToIgnore: toml.array(update, translate, "subpathsToIgnore") ?? Constants.defaultSubpathsToIgnore,
            translator: try translator(toml: toml),
            context: toml.string(update, translate, "context") ?? "",
            sourceLocale: toml.string(update, translate, "sourceLocale") ?? "en",
            separateWithEmptyLine: toml.bool(update, translate, "separateWithEmptyLine") ?? true
        )
    }

    /// A missing or empty name means Microsoft Translator, any other unknown value stops the run.
    private static func translator(toml: Toml) throws -> Translator {
        let path: [String] = ["update", "translate", "translator"]
        guard toml.hasKey(key: path) else { return .microsoftTranslator }

        let name: String? = toml.string(path)
        if name?.isEmpty == true { return .microsoftTranslator }
        if let translator = name.flatMap(Translator.init(rawValue:)) { return translator }

        let allowedNames = Translator.allCases.map { $0.rawValue }.joined(separator: ", ")
        throw InputError(
            "unknown translator \(toml.valueDescription(path) ?? "value") in [update.translate]. "
                + "Allowed: \(allowedNames)."
        )
    }

    func tomlContents() -> String {
        var lines: [String] = ["[update.translate]"]

        lines.append("paths = \(paths)")
        lines.append("subpathsToIgnore = \(subpathsToIgnore)")
        lines.append(#"translator = "\#(translator.rawValue)""#)
        if translator != .microsoftTranslator {
            lines.append(#"context = "\#(context)""#)
        }

        lines.append(#"sourceLocale = "\#(sourceLocale)""#)
        lines.append("separateWithEmptyLine = \(self.separateWithEmptyLine)")

        return lines.joined(separator: "\n")
    }
}
