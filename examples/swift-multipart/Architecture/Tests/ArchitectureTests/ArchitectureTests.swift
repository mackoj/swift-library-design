import LLMCheck
import Testing

/// The rules, run on the library. A failure prints the rule, why it exists and how to fix it.
@Suite("Architecture rules")
struct ArchitectureTests {
  static func sources() throws -> Scope { try Codebase().productionCode.in("/Sources") }
  static func tests() throws -> Scope { try Codebase().testCode.in("/Tests") }

  /// A wrong path would make every rule pass on nothing.
  @Test func rulesReadSomething() throws {
    #expect(!(try Self.sources().relativePaths.isEmpty))
    #expect(!(try Self.tests().relativePaths.isEmpty))
  }

  @Test func libraryNeverCrashes() throws {
    expectNone(Detect.crashes(in: try Self.sources()), rule: .libraryNeverCrashes)
  }

  @Test func consumerOwnsTheLifetime() throws {
    expectNone(Detect.globalState(in: try Self.sources()), rule: .consumerOwnsTheLifetime)
    expectNone(Detect.usesOfShared(in: try Self.sources()), rule: .consumerOwnsTheLifetime)
  }

  @Test func uncheckedSendableExplainsItself() throws {
    expectNone(try Self.sources().uncommentedUncheckedSendable, rule: .uncheckedSendableExplainsItself)
  }

  @Test func libraryAssumesNoThread() throws {
    expectNone(Detect.threadAssumptions(in: try Self.sources()), rule: .libraryAssumesNoThread)
  }

  @Test func publicTypesStateSendability() throws {
    expectNone(Detect.typesSilentOnSendability(in: try Self.sources()), rule: .publicTypesStateSendability)
  }

  @Test func oneWayToFail() throws {
    expectNone(Detect.secondWaysToFail(in: try Self.sources()), rule: .oneWayToFail)
  }

  @Test func publicAPIIsDocumented() throws {
    expectNone(Detect.undocumented(in: try Self.sources()), rule: .publicAPIIsDocumented)
  }

  @Test func importsStayWithinBudget() throws {
    let found = Detect.importsOverBudget(
      in: try Self.sources(), allowed: Budget.imports, behind: Budget.importsBehind)
    expectNone(found, rule: .importsStayWithinBudget)
  }

  @Test func dependenciesAcceptNewVersions() throws {
    let manifest = try Codebase().productionCode.in("/Package.swift")
    #expect(!manifest.relativePaths.isEmpty)
    expectNone(Detect.pinnedDependencies(in: manifest), rule: .dependenciesAcceptNewVersions)
  }

  @Test func testsUseSwiftTesting() throws {
    expectNone(try Self.tests().xcTestImports, rule: .testsUseSwiftTesting)
  }

  @Test func testsAreNotDisabled() throws {
    expectNone(try Self.tests().disabledTests, rule: .testsAreNotDisabled)
    expectNone(try Self.tests().unexplainedKnownIssues, rule: .testsAreNotDisabled)
  }

  /// Keeps `docs/architecture-rules.md` in step with the rules, so that agents can read them before they write code.
  /// Regenerate it with `LLM_CHECK_RECORD=1 swift test --package-path Architecture`.
  @Test func rulesDocumentIsUpToDate() throws {
    let catalog = RuleCatalog(allRules)
    #expect(catalog.duplicateIDs.isEmpty)
    try expectFile(
      "docs/architecture-rules.md", in: Codebase(),
      matches: catalog.markdown(
        title: "Architecture rules",
        introduction: """
          Checked by `swift test --package-path Architecture` with \
          [swift-llm-check](https://github.com/mackoj/swift-llm-check). Generated from the rules; do not edit by hand.
          """))
  }
}
