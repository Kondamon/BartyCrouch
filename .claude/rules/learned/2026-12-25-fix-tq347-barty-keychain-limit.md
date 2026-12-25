---
paths:
  - "Tests/BartyCrouchTranslatorTests/**"
  - "Package.swift"
---
- `swift test` needs `Tests/BartyCrouchTranslatorTests/Secrets/secrets.json`, which is gitignored. In a fresh checkout create it with the three keys of `secrets.json.sample` plus `openAIApiKey`, all set to empty strings.
  Why: without the file the build fails on `Bundle.module`, and a non-empty placeholder makes the live API tests call the services and fail.
