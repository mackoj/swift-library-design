# Changelog

All notable changes to this skill. Versions follow [Semantic Versioning](https://semver.org). Before 1.0, a minor version may change what the skill recommends.

## 0.1.0 — 2027-01-01

First release.

### Added

- The `swift-library-design` skill. It audits the public API of a Swift library and proposes improvements, each with the code that users write today and the better version. It also designs new APIs, starting from the call site.
- Its rules: one way to do each thing, types that carry the rules, typed errors, no singletons, no crashes, and a review checklist.
- Guides for your own rules, clients and lifetime, redesigning an existing SDK, working in the caller's isolation, wrapping third-party code, testing, packaging and Swift Package Index, documentation, safety, performance, and rules and budgets.
- A list of Swift features from 5.4 to 6.4, with the OS each one needs and what it replaces.
- `templates/Architecture`: eleven architecture rules as tests, on swift-llm-check.
- An example audit, seven before-and-after examples, and `swift-multipart`, a complete package with no dependencies, tests, rules and budgets. CI builds it on Swift 6.2 and 6.4.
- A website.
