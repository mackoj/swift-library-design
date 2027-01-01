import LLMCheck
import SwiftSyntax

/// The detectors, separate from the rules so that `DetectorTests` can run them on snippets.
enum Detect {
  static let crashingFunctions: Set<String> = ["fatalError", "precondition", "preconditionFailure"]

  static func crashes(in scope: Scope) -> [Match<Syntax>] {
    let calls = scope.calls(named: crashingFunctions).filter { $0.node.receiver == nil }
    return calls.map(\.erased) + scope.forcedTries.map(\.erased) + scope.forcedCasts
      + scope.forceUnwraps.map(\.erased)
  }

  /// A global or static variable that is called `shared` or can change. `@TaskLocal` needs a `static var` and passes.
  static func globalState(in scope: Scope) -> [Declaration] {
    scope.variables.filter { variable in
      let isGlobal = variable.parent == nil || variable.hasModifier("static") || variable.hasModifier("class")
      guard isGlobal, !variable.hasAttribute("TaskLocal") else { return false }
      return variable.name == "shared" || isStoredVar(variable)
    }
  }

  /// A use of someone else's singleton: `URLSession.shared`, `client: Client = .shared`.
  static func usesOfShared(in scope: Scope) -> [Match<MemberAccessExprSyntax>] {
    scope.containing(".shared").nodes(of: MemberAccessExprSyntax.self) { $0.node.declName.baseName.text == "shared" }
  }

  /// `DispatchQueue.main`, `Thread.isMainThread`, `assumeIsolated`, `dispatchPrecondition`.
  static func threadAssumptions(in scope: Scope) -> [Match<Syntax>] {
    let members = scope.nodes(of: MemberAccessExprSyntax.self) { match in
      let name = match.node.declName.baseName.text
      return name == "isMainThread" || (name == "main" && match.node.base?.trimmedDescription == "DispatchQueue")
    }
    return members.map(\.erased) + scope.calls(named: "assumeIsolated", "dispatchPrecondition").map(\.erased)
  }

  /// `.package(…)` with `exact:`, `branch:` or `revision:`.
  static func pinnedDependencies(in scope: Scope) -> [Match<FunctionCallExprSyntax>] {
    scope.calls(named: "package").filter { call in
      ["exact", "branch", "revision"].contains { call.node.argument(labeled: $0) != nil }
    }
  }

  /// Public types that say nothing about `Sendable`, in the type or in an extension of it. An enum without cases is a
  /// namespace, and an `Error` is always `Sendable`.
  static func typesSilentOnSendability(in scope: Scope) -> [Declaration] {
    let extended = Set(scope.extensions.filter { $0.inherits(from: "Sendable") }.map(\.name))
    return (scope.structs + scope.classes + scope.enums).filter { type in
      guard type.isPublic, !(type.kind == .enum && type.cases.isEmpty) else { return false }
      let states = ["Sendable", "~Sendable", "Error", "Swift.Error", "CodingKey"].contains { type.inherits(from: $0) }
      return !states && !extended.contains(type.qualifiedName)
    }
  }

  /// Public functions that return a `Result` or a publisher, or take a completion handler.
  static func secondWaysToFail(in scope: Scope) -> [Declaration] {
    let handlerNames: Set<String> = ["completion", "completionHandler", "callback"]
    return scope.functions.filter { function in
      guard function.isPublic, let signature = function.syntax.as(FunctionDeclSyntax.self)?.signature else {
        return false
      }
      let result = signature.returnClause?.type.trimmedDescription ?? ""
      let returnsWrapper = ["Result<", "Swift.Result<", "AnyPublisher<"].contains { result.hasPrefix($0) }
      let takesHandler = signature.parameterClause.parameters.contains { parameter in
        handlerNames.contains(parameter.firstName.text) || handlerNames.contains(parameter.secondName?.text ?? "")
      }
      return returnsWrapper || takesHandler
    }
  }

  /// Public types, functions and initializers without `///`. Requirements of `Codable`, `Equatable`, `Comparable` and
  /// `Hashable` are documented by their protocol.
  static func undocumented(in scope: Scope) -> [Declaration] {
    let kinds: Set<Declaration.Kind> = [.struct, .class, .enum, .actor, .protocol, .function, .initializer]
    let witnesses: Set<String> = ["encode", "hash", "==", "<"]
    return scope.declarations.filter { declaration in
      guard declaration.isPublic, kinds.contains(declaration.kind), !witnesses.contains(declaration.name),
        !(declaration.kind == .initializer && declaration.contains("any Decoder"))
      else { return false }
      return !declaration.syntax.leadingTrivia.contains { piece in
        switch piece {
        case .docLineComment, .docBlockComment: true
        default: false
        }
      }
    }
  }

  static func importsOverBudget(
    in scope: Scope, allowed: Set<String>, behind: [String: Set<String>]
  ) -> [Match<ImportDeclSyntax>] {
    scope.imports.filter { match in
      let module = match.node.moduleName
      if allowed.contains(module) { return false }
      let conditions = match.node.enclosingIfConfigClauses.compactMap { $0.condition?.trimmedDescription }
      return !conditions.contains { behind[$0]?.contains(module) == true }
    }
  }

  private static func isStoredVar(_ variable: Declaration) -> Bool {
    guard let binding = variable.syntax.as(PatternBindingSyntax.self),
      let declaration = binding.parent?.parent?.as(VariableDeclSyntax.self),
      declaration.bindingSpecifier.tokenKind == .keyword(.var)
    else { return false }
    guard let block = binding.accessorBlock else { return true }
    guard case .accessors(let accessors) = block.accessors else { return false }
    return accessors.allSatisfy { ["willSet", "didSet"].contains($0.accessorSpecifier.text) }
  }
}
