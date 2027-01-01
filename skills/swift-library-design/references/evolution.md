# Swift 5.4 to 6.4 for library authors

Checked against the Swift Evolution repository and the swift-6.4.3 release. Proposals about tooling, Objective-C, distributed actors, regex syntax or embedded targets are left out. Swift 6.5 features are excluded on purpose: don't use them before release.

If a proposal number, version or spelling is not here and matters, look it up in the swift-evolution repository instead of guessing.

Contents: [Availability](#availability) · [Replace old with new](#replace-old-with-new) · [Safety](#safety) · [Usage](#usage) · [Performance](#performance) · [Flags](#flags) · [Not ready](#not-ready-for-a-public-api-in-64)

## Availability

A language feature needs only the compiler. A standard library type also needs the OS on Apple platforms, unless it back-deploys.

| Standard library | Apple OS |
|---|---|
| 5.5 | macOS 12, iOS 15 |
| 5.7 | macOS 13, iOS 16 |
| 5.9 | macOS 14, iOS 17 |
| 6.0 | macOS 15, iOS 18, visionOS 2 |
| 6.2 | 26 on all Apple platforms |
| 6.3 | 26.4 on all Apple platforms |
| 6.4 | 27 on all Apple platforms |

`Span` and `withTemporaryAllocation` back-deploy to macOS 10.14.4 / iOS 12.2. In 6.4, write `@available(anyAppleOS 27, *)` for all Apple platforms at once; `anyAppleOS` works from version 26.

If a type is unavailable on the minimum OS, either keep it inside `if #available`, or use the older form internally. Don't publish two APIs for the same job.

## Replace old with new

| Old | New | Since |
|---|---|---|
| Completion handler | `async throws` | 5.5 |
| `.shared` singleton | A client the consumer creates (`client.md`) | any |
| Delegate or callback for repeated values | `AsyncSequence` | 5.5 |
| `NSLock`, serial `DispatchQueue` guarding state | `Mutex` | 6.0, OS 18 |
| Hand-made atomic wrapper | `Atomic` | 6.0, OS 18 |
| `<T: P>(_ x: T)` used once | `_ x: some P` | 5.7 |
| Bare `P` as a type | `any P`, or better `some P` | 5.6 |
| `(any P)?` | `any P?` | 6.4 |
| Hand-written `AnyX` type eraser | `any X<Element>`, or `some X<Element>` | 5.7 |
| `if let x = x` | `if let x` | 5.7 |
| Ternary chains, closures run on the spot | `if` / `switch` expressions | 5.9 |
| `TimeInterval` parameters | `Duration`, `Clock` | 5.7, iOS 16 |
| `ObservableObject` | `@Observable` | 5.9, iOS 17 |
| `_spi`, or `public` with "do not use" | `package` access | 5.9 |
| Overloads for 1, 2, 3... generic arguments | Parameter packs | 5.9 |
| `rethrows` | `throws(E)` | 6.0 |
| `@_implementationOnly import` | `internal import` | 6.0 |
| `Sendable` required for a one-time handover | `sending` | 6.0 |
| `UnsafeBufferPointer` parameter | `Span` | 6.2 |
| `UnsafeMutableBufferPointer` parameter | `MutableSpan`, `OutputSpan` | 6.2 |
| `withUnsafeTemporaryAllocation` | `withTemporaryAllocation` | 6.4 |
| Tuple used as a fixed array | `InlineArray` | 6.2, OS 26 |
| `@unchecked Sendable` because of `weak var` | `weak let` | 6.3 |
| `@_specialize`, `@_cdecl`, `@_alwaysEmitIntoClient` | `@specialized`, `@c`, `@export(implementation)` | 6.3 |
| `@available(*, unavailable) extension X: Sendable` | `~Sendable` | 6.4 |
| `withCheckedContinuation` | `withContinuation(of:)` | 6.4, OS 27 |
| Cleanup in a detached task | Async `defer` with `withTaskCancellationShield` | 6.4, shield OS 27 |
| Final class as a unique heap box | `UniqueBox` | 6.4, OS 27 |

## Safety

Concurrency

- 5.5: async/await (SE-0296), structured concurrency (0304), actors (0306), global actors (0316), task locals (0311)
- 5.7: `Sendable` (0302), `@available(*, noasync)` (0340)
- 5.9: discarding task groups (0381), `makeStream` (0388), custom executors (0392)
- 5.10: isolated default values (0411), strict checks on globals (0412)
- 6.0: region-based isolation (0414), `sending` (0430), `#isolation` (0420), `AsyncSequence` with `Failure` (0421), `@isolated(any)` (0431), `Mutex` (0433), atomics (0410)
- 6.1: `nonisolated` on types and extensions (0449)
- 6.2: run on the caller's actor and `@concurrent` (0461), default isolation (0466), isolated conformances (0470), `isolated deinit` (0371), `Task.immediate` (0472), task names (0469), `Observations` (0475)
- 6.3: `weak let` (0481)
- 6.4: async `defer` (0493), cancellation shields (0504), `~Sendable` (0518), noncopyable `Continuation` (0528), async `Result(catching:)` (0530), discardable rules for throwing tasks (0520)

Memory and ownership

- 5.9: `consume` (0366), `borrowing` / `consuming` (0377), noncopyable types (0390)
- 6.0: noncopyable generics (0427), partial consumption (0429), noncopyable pattern matching (0432), noncopyable `Optional` and `Result` (0437), `BitwiseCopyable` (0426)
- 6.2: `~Escapable` (0446), `Span` (0447, 0456), `MutableSpan` (0467), `OutputSpan` (0485), `UTF8Span` (0464), strict memory safety (0458)
- 6.4: `Ref` / `MutableRef` (0519), noncopyable `Equatable` / `Hashable` / `Comparable` (0499), `~Copyable` associated types (0503), safe `RawSpan` loading (0525)

## Usage

- 5.4: result builders (0289), chained implicit members (0287)
- 5.5: static member lookup in generic contexts (0299), effectful read-only properties (0310), synthesized `Codable` for enums with payloads (0295)
- 5.7: `some` parameters (0341), primary associated types (0346), constrained existentials (0353), implicitly opened existentials (0352), inference from default expressions (0347)
- 5.8: upcoming feature flags (0362), `@backDeployed` (0376)
- 5.9: macros (0382, 0389, 0397), `package` (0386), parameter packs (0393, 0398, 0399), `if` / `switch` expressions (0380)
- 6.0: typed throws (0413), import access levels (0409), warning on retroactive conformances (0364), pack iteration (0408)
- 6.1: package traits (0450), member import visibility (0444), trailing commas (0439)
- 6.2: integer generic parameters (0452), default values in string interpolation (0477), raw identifiers (0451), useful for test names
- 6.2.3: `@nonexhaustive` enums (0487)
- 6.3: module selectors `Module::name` (0491)
- 6.4: `any P?` (0521), trailing closures on array expressions (0508), private defaults left out of the memberwise init (0502), `@diagnose` (0522)

## Performance

- 5.7: `some` in place of `any` at API boundaries (0341)
- 6.2: `InlineArray` (0453) and `[N of T]` (0483), the span family (see Safety), fewer hops with `nonisolated(nonsending)` (0461)
- 6.3: `@specialized` (0460), `@inline(always)` (0496), `@export` (0497)
- 6.4: `borrow` / `mutate` accessors (0507), `Iterable` (0516), `UniqueBox` (0517), `UniqueArray` (0527), `withTemporaryAllocation` (0524), `isTriviallyIdentical(to:)` (0494)

## Flags

Language mode 6 includes the concurrency checks from 5.10 and 6.0. These remain optional in 6.4, and a library should turn them on: `ExistentialAny`, `InternalImportsByDefault`, `MemberImportVisibility`, `InferIsolatedConformances`, `NonisolatedNonsendingByDefault`, `ImmutableWeakCaptures`, and `.strictMemorySafety()`.

`ExistentialAny`, `MemberImportVisibility`, `InferIsolatedConformances`, `NonisolatedNonsendingByDefault` and `StrictMemorySafety` support `swift package migrate`.

`NonisolatedNonsendingByDefault` changes where code runs, so review CPU-heavy async functions for `@concurrent` when you turn it on.

## Not ready for a public API in 6.4

- `@_lifetime` and anything else that starts with an underscore or needs `.enableExperimentalFeature`.
- Proposals that are accepted but have no release version, such as `yielding` accessors (0474) or `Disconnected` (0538).
- Anything marked Swift 6.5.
