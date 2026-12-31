---
paths:
  - "Sources/**"
  - "Tests/**"
  - "Package.swift"
---
- Run the SPM tests with swift-core `test.sh --spm` and no `--scheme` or `--only-testing`: a focused run can report failure or "0 tests" although every test passed.
  Why: the script counts only the last test bundle, which holds no test under a filter.
- The compile gate needs `--scheme BartyCrouchTranslator` (or another library scheme): there is no scheme named `BartyCrouch`.
  Why: the local settings file names that scheme and xcodebuild fails before compiling.
