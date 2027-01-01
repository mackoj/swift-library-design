---
name: swift-library-design
description: Audit and improve the public API of Swift libraries, packages and SDKs. Shows where users struggle, with real call sites, and proposes APIs that are simple, safe and hard to misuse, up to Swift 6.4. Use whenever the user reviews, designs, names or modernises a public Swift API, asks how a Swift type or function signature should look, creates a Swift package, SDK or framework, wraps or redesigns an SDK that is painful to use, moves a library to Swift 6, removes singletons or completion handlers, fixes Sendable or isolation problems in a public API, or sets up Package.swift, traits, DocC, Swift Package Index, architecture rules or performance budgets for a library, even if they never say "API design". Not for SwiftUI screens, app-only features or internal code that no user sees.
---

# Swift library design

Make the public API of a Swift library a pleasure to use: correct use is obvious, and misuse doesn't compile.

**The public API is the subject.** Look at what users see: types, signatures, errors, defaults, documentation, and the way they start, test and upgrade. What is behind it belongs to the maintainers. Read it to check what a signature really does, but don't review or rewrite it unless the user asks.

**Show, then propose.** Each recommendation comes with the code that a user writes today, what goes wrong for them, and the same job with the better API. A rule is never reason enough.

**Why it matters.** People use what is comfortable. A simple and safe API creates fewer tickets and less friction, so its maintainers get time back, developers ship sooner, and the people who use their apps get something that works. Keep those three in view: whoever calls it, whoever maintains it, and whoever uses the result.

Design for Swift 6 language mode and know every feature up to Swift 6.4, but declare the oldest toolchain and OS the code really needs. If a project pins older ones, keep the design and swap the feature, using `references/evolution.md` for versions.

## The three goals, in priority order

1. **Safety.** Data races, use-after-free and invalid states should be compile errors. Runtime checks come second, documentation last.
2. **Usage.** One obvious way to do each thing. A caller should guess the API from autocomplete.
3. **Performance.** No avoidable copies, allocations or executor hops, and nothing in the signature that prevents fixing them later.

When two goals conflict, take the higher one and tell the user what it cost. Newer is not a goal: use a new feature when it removes a mistake, a concept or a measured cost. A plain `struct` with a `throws` function is often the most modern answer.

## Choose the job

| The user wants | Do this |
|---|---|
| A review, an audit, an opinion on an API | `references/audit.md`. **This is the default** when there is code and the request is open |
| A better API for an SDK that exists | `references/redesign.md`: a new module in front, and the old API keeps working |
| A new library | "Design a new API" below |
| One signature or name | Answer it, with the call site that shows why |

First, in all cases, read the project's own rules (`AGENTS.md`, `CODING_STANDARDS.md`, `CONSTRAINTS.md`) and `Package.swift`. House rules win over this skill, and `references/customize.md` says how to apply and record them.

## Design a new API

1. **Establish the constraints:** who the users are, the platforms, the minimum OS and toolchain, and whether it ships as source or as a binary framework. Support the oldest OS that the design allows. If a feature you want would raise the minimum and nobody has said what it is, ask first: it decides who can adopt the library. State your other assumptions instead of asking.
2. **Write the call sites first.** Write the 3 to 5 snippets a user would put in their README, before any type. If a snippet needs a comment to be understood, the API is wrong.
3. **Derive the smallest surface** that compiles those snippets. Everything else is `internal`, or `package` when sibling modules need it.
4. **Push rules into types** (see below).
5. **Choose isolation, ownership and lifetime** for each public type. Read `references/client.md` when the library talks to the outside world or keeps anything between calls, and `references/safety.md` when it has shared state, async work, resources or buffers.
6. **Choose the dependencies and the manifest** with `references/packaging.md`.
7. **Document it.** This is not optional: an undocumented API isn't finished. Show the situations that users will really be in, with a complete example for each. Read `references/documentation.md`, and prepare a public library for Swift Package Index.
8. **Check it** with the list at the end of this file.

Deliver the public surface: call sites, signatures, documentation, and the reasons. Write the implementation when the user asks for a working library. Then build and test it with the strict settings below, and say plainly if no toolchain was available to compile it.

For a library that will be maintained, offer to turn the rules into tests and to set budgets for time and memory (`references/enforcement.md`, with `templates/Architecture/` ready to copy).

## The interface is a wall

Good design is what lets two groups of people work without waiting for each other. Users build on one side. Maintainers fix, speed up and replace things on the other, and nobody notices. So, for each thing you make public, ask: **could I rewrite what is behind this without touching a user's code?**

- No type from a dependency appears in a public signature. Otherwise its breaking changes become yours.
- Promise what the user needs, not how it is done: no storage, no wire format, no threading detail that isn't part of the contract.
- Leave room to grow: `@nonexhaustive` enums, opaque results (`some AsyncSequence<Event, Never>`), structs with initializers you control.
- A breaking change costs every user an afternoon. Collect them, ship them rarely, and give each one a migration.

## Simplicity first

Write the least code that solves the stated problem, and not a general version of it.

- No option, parameter, type or protocol that nobody asked for. An abstraction needs two real users.
- Boring code wins. An `if`, a `switch` or a plain struct beats a pattern. Of two correct designs, take the shorter.
- No error handling for what the types already rule out.
- Delete what is no longer used.

Before you hand it over, ask whether a senior Swift engineer would call it overcomplicated. If 200 lines could be 50, rewrite them. Type-safe does not mean elaborate: each type in the sections below has to prevent a mistake that someone would really make.

## One way to do things

Every duplicate path costs the user a decision and costs you two behaviours to maintain. Apply these defaults:

| Question | The one way |
|---|---|
| Optional settings | Default arguments. Beyond about 4, one `Configuration` struct, passed in or edited in a trailing closure: `{ $0.retries = 3 }`. Not overload families, not both forms |
| Async work | `async` functions. No completion-handler twin, no Combine twin |
| Failure | `throws`, with a typed error if possible. No `Result`-returning twin, and never `nil` for a failure |
| Values over time | One `AsyncSequence`. Not a delegate plus a stream plus a callback |
| Getting an instance | The consumer creates it, with `init` or a `live(…)` factory, and keeps it. Never `.shared` |
| Scoped resource | One `withX { }` function, or one `~Copyable` type. Not manual `open()` / `close()` |
| Sync and async versions | Publish the one the work really needs. Never block a thread to fake the sync one |
| Aliases and shortcuts | None. If users need a shortcut, the main path is too long, so fix that |

Before adding any public symbol, ask: can the user already do this in one line with what exists? If yes, leave it out. Adding later is a minor release; removing is a major one.

An escape hatch for advanced use is fine when it is visibly lower level, reached from the main type, and documented as such. It must not look like a second main path.

## The consumer owns the lifetime

Publish no singleton, no global `configure()`, and no default argument that hides one. A `.shared` instance exists before it is configured, can't be released, and can't be replaced in a test.

If something must be kept between calls (a cache, a session, a connection), the library publishes a **client**: a `Sendable` struct of operations. The app creates it, passes it around, and drops it.

```swift
let forecasts = try ForecastClient.live(configuration: configuration)
let week = try await forecasts.forecast(for: paris)

let preview = ForecastClient.inMemory([paris: .sunny])
```

Consumers who expect `.shared` need to be told what to do instead. In the documentation, explain where to create the client, what it holds, and how to end it. If the user asks for a singleton, explain this trade and give them the client. `references/client.md` has the pattern, the wording and the migration.

## Work in the caller's isolation

Isolation is part of the public API. The best one fits into the isolation that the caller already has, and asks for nothing.

- **Users keep their ordinary objects.** A view model or a document that isn't `Sendable` can still do async work with your library. Publish `nonisolated(nonsending)` async functions, and ask for `@Sendable` only when a closure really runs somewhere else.
- **When `await` returns, it has happened.** The effect is visible on the next line, and a test needs no `sleep`.
- **Assume no thread, and choose none for the caller.** No main-thread assumption, unless the library is about UI.
- **Be easy to wrap.** Careful apps put third-party code behind a boundary of their own. What crosses it is `Sendable`, easy to create and easy to compare. You change nothing global.

If a user has to write `assumeIsolated`, `@unchecked Sendable` or `Task { @MainActor in }` to use the library, that is a finding. `references/isolation.md` covers the design, and `references/third-party.md` covers wrapping an SDK and being wrapped.

## Make the type system carry the rules

**Parse at the edge.** Validate once in an initializer, and then accept only the validated type.

```swift
public struct EmailAddress: Hashable, Sendable {
  public let rawValue: String

  public init(_ string: String) throws {
    guard string.contains("@") else { throw ValidationError.invalidEmail(string) }
    rawValue = string
  }
}

public func invite(_ address: EmailAddress) async throws -> Invitation
```

**Give identifiers their own type**, so that a user ID cannot be passed as an order ID.

```swift
public struct ID<Entity>: Hashable, Sendable {
  public let rawValue: String
  public init(rawValue: String) { self.rawValue = rawValue }
}
```

**Model states as an enum with payloads**, not as several optionals and Booleans that can contradict each other.

**Encode order of operations with ownership.** A `consuming` method on a `~Copyable` type ends the value's life, so "used after finish" does not compile.

```swift
public struct ArchiveWriter: ~Copyable {
  public init(to path: String) throws
  public mutating func append(_ entry: Entry) throws
  public consuming func finish() throws -> Archive
}

var writer = try ArchiveWriter(to: path)
try writer.append(readme)
let archive = try writer.finish()
// writer.append(other)   error: 'writer' used after consume
```

Dropping the value without calling `finish()` still compiles. Decide what that means, implement it in `deinit` if it needs cleanup, and document it.

**When there are several states, use a typestate.** Make the state a generic parameter, and put each transition only on the state that allows it. An illegal transition is then a compile error, not a `guard`.

```swift
public struct Checkout<State>: ~Copyable {
  let amount: Int
}
public enum Cart {}
public enum Paying {}

extension Checkout where State == Cart {
  public consuming func pay() async throws -> Checkout<Paying>
}
extension Checkout where State == Paying {
  public consuming func confirm() async throws -> Receipt
}
```

Write this by hand for a few states. It earns its cost when calling things in the wrong order is a real bug (payments, pairing, sessions). For state that a UI observes or that is stored, an enum with payloads is simpler.

**Name what is not there.** If "none" has a meaning, give it a name, such as `Environment.unspecified`, instead of a `nil` that each reader has to interpret.

**Type-check each element of a list.** When users describe a structure, a result builder checks every part. An array of `Any` checks nothing.

**Offer choices by static member lookup**, so that autocomplete lists them after a dot.

```swift
public protocol RetryPolicy: Sendable {
  func decision(afterAttempt attempt: Int) -> RetryDecision
}
public enum RetryDecision: Sendable {
  case retry(after: Duration)
  case stop
}
extension RetryPolicy where Self == ExponentialBackoff {
  public static func exponential(maxAttempts: Int = 5) -> Self { .init(maxAttempts: maxAttempts) }
}

let client = Client(retry: .exponential())
```

**Use generics in this order:** concrete type, then `some P`, then a named generic parameter, then `any P`. Reach for `any` only when values of different types must be stored together. Give protocols a primary associated type so that callers can write `some Store<User>`.

**Publish a protocol only when users will write conformances.** A protocol that exists for your own tests belongs at `package` or `internal` level. A struct of closures, or an injected concrete dependency, is often enough. A protocol with one conforming type and a mock is not an abstraction.

**Use macros last.** They hide code and add build cost. Use one when a generic, a default argument or a result builder cannot remove real boilerplate, and make the expansion something a user could have written by hand.

## Errors

Ask who creates the failure.

- **The library itself does** (parsing, validating, encoding, evaluating): use typed throws, with one error type per operation, nested in the type it concerns: `throws(JSONPath.ParseError)`. Callers get an exhaustive `catch` with no cast.
- **Something below it does** (network, file system, a caller's closure that may throw anything): use untyped `throws`, or wrap the cause in an error type you own if the library can add real context. Never publish a dependency's error type in your signature.
- **Only the caller's closure does:** forward it with `throws(E)`.

A typed error is a promise, so make the type able to grow. Two shapes work:

```swift
// A struct, when callers mostly report it. You can add properties later.
public struct ParseError: Error, Hashable, Sendable, CustomStringConvertible {
  public let message: String
  public let offset: Int
  public var description: String { "\(message) at byte \(offset)" }
}

// An enum, when callers branch on it.
@nonexhaustive
public enum ConversionError: Error, Hashable, Sendable {
  case missingURL
  case invalidHeader(name: String)
}
```

- `@nonexhaustive` needs a Swift 6.2.3 compiler. Use it on any public enum that may gain a case. Adding it later is itself a breaking change, and `@nonexhaustive(warn)` is the staged route. Leave it off when the list is closed by a specification.
- Say what failed and where. Never include secrets or a whole document in the message.
- **Check every input at the start of the function**, with `guard … else { throw … }`, before any work or change of state. A call that fails then leaves everything as it was. Better still, take a type that was validated already.
- **Throw rather than return an optional.** An optional can't say why. Use one sparingly, when absence is a normal answer that needs no explanation: the first element of an empty list, a field the specification calls optional. If `nil` would mean "failed", "stop" or "not ready", use an error or an enum case.
- Do not replace a failure with a plausible default value. A fallback URL, an empty array or a zero moves the bug somewhere harder to find.
- **Never crash the app.** No `fatalError`, `preconditionFailure`, `precondition`, `try!`, `as!` or `!` in library code, not even for programmer mistakes: the app's user pays for them. Throw, or change the types so that the case can't exist. Check the operations that trap on their own too: array subscripts, `dictionary[key]!`, integer overflow, division by zero, narrowing conversions such as `UInt8(x)`. Use `first`, `UInt8(exactly:)` or `addingReportingOverflow` with a `guard`.

```swift
public mutating func move(from source: Int, to destination: Int) throws(PlaylistError) {
  guard tracks.indices.contains(source) else { throw .noTrack(at: source) }
  guard tracks.indices.contains(destination) else { throw .noTrack(at: destination) }

  tracks.insert(tracks.remove(at: source), at: destination)
}
```

The one exception is a protocol whose contract is to trap, such as `Collection`'s subscript. Offer a throwing method next to it when the index comes from outside.

## Naming

Follow the Swift API Design Guidelines. What matters most:

- Judge names at the call site, never at the declaration. Clarity wins over brevity.
- Functions without side effects are nouns (`distance(to:)`), and those with effects are verbs (`append(_:)`). Pairs are `sort()` / `sorted()`.
- Do not repeat type information: `remove(_ member:)`, not `removeElement(_:)`. Use no `Manager`, `Helper` or `Utils`, and no `get` prefix.
- Booleans read as assertions: `isEmpty`, `canRetry`. For a parameter that changes behaviour, prefer a two-case enum to a `Bool`.
- Do not name a type after its module. Do not reuse standard names such as `Task`, `Result` or `Data`. Clients should never need the `Module::Name` selector because of you.
- Extend types you don't own sparingly, and never add a public conformance of someone else's type to someone else's protocol.

Every public symbol gets a doc comment: a one-line summary, then the errors, the cancellation behaviour, the isolation if any, and the complexity if it isn't O(1). If the summary line is hard to write, redesign the symbol.

## Package setup

Start every target, tests included, from these settings:

```swift
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "swift-parcel",
  products: [.library(name: "Parcel", targets: ["Parcel"])],
  targets: [
    .target(name: "Parcel", swiftSettings: strictSettings),
    .testTarget(name: "ParcelTests", dependencies: ["Parcel"], swiftSettings: strictSettings),
  ],
  swiftLanguageModes: [.v6]
)

var strictSettings: [SwiftSetting] {
  [
    .strictMemorySafety(),
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .treatAllWarnings(as: .error),
  ]
}
```

- 6.2 is the oldest tools version that has all of these settings. Raise it only for a feature the code uses.
- For a library with async API, also enable `NonisolatedNonsendingByDefault` and `InferIsolatedConformances`. They change where code runs, so turn them on at the start or as a change of their own.
- `treatAllWarnings` does not reach clients: SwiftPM strips warning settings from remote packages.
- Do not set `.defaultIsolation(MainActor.self)` on a general-purpose library. It suits apps and UI-only packages.
- Write `public import` only where a dependency's types appear in your API.

**Dependencies, in order of preference:** none; then `FoundationEssentials` or Foundation; then packages from `apple` or `swiftlang`. For a library that is only for the maintainer's own use, packages from their own GitHub account are fine too. For anything else, stop and ask, with what it saves and what it costs. Accept a range of versions, as wide as you can test, and never `exact:`. An integration with someone else's types goes behind a package trait that is off by default. `references/packaging.md` has the patterns.

For an existing package, turn the settings on one at a time. `swift package migrate --to-feature <Name>` applies the fix-its for the features that support it.

## Review before finishing

Search for the usual suspects. Each hit needs a written justification or a fix:

```bash
grep -rnE '@unchecked Sendable|nonisolated\(unsafe\)|@preconcurrency|assumeIsolated|Unsafe[A-Z]|\bunsafe |unowned|Task\.detached|Task \{|DispatchQueue|DispatchSemaphore|NSLock|with(Checked|Unsafe)(Throwing)?Continuation|@escaping .*Void|DispatchQueue\.main|isMainThread|try!|as!|fatalError|precondition|assertionFailure|static (let|var) (shared|default|current)|\.shared|\[String: Any\]|public import|@_' Sources
```

Then check:

- [ ] Each common situation has a complete example in the documentation, including what to do when it fails and how to test code that uses the library.
- [ ] A test compiles the README snippets, and nobody could plausibly write them a second way.
- [ ] `grep` for each changed symbol in `docs/`, `README.md` and the DocC catalog finds nothing out of date.
- [ ] Every `public` symbol is used by a snippet or justified in one sentence.
- [ ] Every public type states its sendability: `Sendable`, or `~Sendable` on purpose.
- [ ] No unsafe type, and no type from a dependency, appears in a public signature.
- [ ] The library holds no global state. The documentation says who creates each client, and how long it lives.
- [ ] Nothing in `Sources` can crash the app, and each input is checked before any work.
- [ ] Each optional result means ordinary absence, and nothing else.
- [ ] A `@MainActor` view model with ordinary properties can use every async function and event, and check the result on the next line.
- [ ] The library works from any actor or thread, and a user can wrap it without `@preconcurrency import`.
- [ ] Dependencies accept a range of versions. None is `exact:`, `branch:` or `revision:`.
- [ ] Every async function responds to cancellation, and its docs say how.
- [ ] No unstructured `Task` outlives its owner.
- [ ] Each invalid state you can name is either unrepresentable or rejected at the edge.
- [ ] Tests use the public API through a plain `import`, and show how the library is meant to be used.
- [ ] Availability annotations, `platforms` and the tools version are the lowest the code allows.
- [ ] Every public option has an effect. Trace each configuration value to where it is read.
- [ ] No failure is replaced by a default value, `try?` or an empty result without saying so.
- [ ] No public case, type or stored state is unused.
- [ ] The architecture rules and the budgets pass, if the package has them. No rule was weakened and no budget raised without a stated reason.
- [ ] Each dependency is allowed by the order above, and each trait builds alone, together and off.

## What to give the user

- For a **new API**: the call sites, the public surface, its documentation, and a short list of decisions with what each one rules out. Add the implementation and its tests if asked.
- For an **audit**: the report described in `references/audit.md`. A verdict, what is already good, findings with today's code and the better version, and an order of work that starts with changes that break nobody.
- For a **redesign**: the baseline table, the first screen, the leak table, the new module, and the migration guide with its costs.
- For a **single signature question**: one recommended answer and the reason. Mention an alternative only if a constraint you can't see would change the choice.

Recommend one design. Offering a menu of equal options contradicts the point of this skill.

## References

- `references/packaging.md`: manifest, dependency policy, traits, platforms, Swift Package Index, CI. Read for a new package or any manifest change.
- `references/documentation.md`: README, DocC, examples and keeping them true. Read when publishing or changing public API.
- `references/audit.md`: how to audit a public API, what a finding looks like, and the report. Read for any review.
- `references/customize.md`: the project's own rules, what maintainers usually change, and how to record it. Read at the start of work on a library.
- `references/redesign.md`: a better API in front of an existing SDK or dependency, and how to move users to it. Read for any wrapper, facade or API overhaul.
- `references/client.md`: clients instead of singletons, lifetime, test doubles, migration. Read when anything is kept between calls.
- `references/isolation.md`: fitting into the caller's isolation, closures, events, and what `await` promises. Read for any async or callback API.
- `references/third-party.md`: wrapping an SDK you don't trust, and being a library that is easy to wrap. Read for any wrapper, and before publishing.
- `references/testing.md`: tests as documentation, their structure, and what to cover. Read when writing tests.
- `references/safety.md`: isolation, `Sendable`, locks, cancellation, streams, ownership, spans, unsafe code. Read for any shared state, async, resource or buffer work.
- `references/performance.md`: copies, allocation, generics, inlining, specialisation. Read for hot paths.
- `references/enforcement.md`: architecture rules as tests, budgets for time and memory. Read when setting up or maintaining a library, or when a review finds the same problem twice.
- `templates/Architecture/`: a test package with this skill's rules. Copy it and edit `Budget.swift`.
- `references/evolution.md`: features from Swift 5.4 to 6.4 with versions, OS availability and old-to-new replacements. Read when modernising code, or before using a feature whose version or spelling you are unsure of.
