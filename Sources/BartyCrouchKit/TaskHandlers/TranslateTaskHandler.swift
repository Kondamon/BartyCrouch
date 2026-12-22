import BartyCrouchConfiguration
import BartyCrouchUtility
import Foundation

struct TranslateTaskHandler {
  let options: TranslateOptions
  let secret: Secret
}

extension TranslateTaskHandler: TaskHandler {
  func perform() {
    // TODO: add support for multiple APIs (currently not in the parameter list of actOnTranslate)

    measure(task: "Translate") {
      mungo.do {
        CommandLineActor()
          .actOnTranslate(
            paths: options.paths,
            subpathsToIgnore: options.subpathsToIgnore,
            override: false,
            verbose: GlobalOptions.verbose.value,
            secret: secret,
            locale: options.sourceLocale,
            separateWithEmptyLine: self.options.separateWithEmptyLine
          )
      }
    }
  }
}
