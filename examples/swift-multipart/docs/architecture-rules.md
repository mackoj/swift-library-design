# Architecture rules

Checked by `swift test --package-path Architecture` with [swift-llm-check](https://github.com/mackoj/swift-llm-check). Generated from the rules; do not edit by hand.

## safety

Crashes, global state and concurrency. Read before you add a type or handle a failure.

### Library code has no `fatalError`, `precondition`, `try!`, `as!` or force unwrap.

`library-never-crashes`: A crash in a library is a crash of the app, and the app's users pay for it. Only the caller can decide what a failure means.

**How to fix:** Check the input at the start of the function and throw a typed error, or accept a type that was validated already.

Bad:

```swift
return tracks.first!
```

Good:

```swift
guard let first = tracks.first else { throw .emptyPlaylist }
return first
```

### The library has no `shared` instance and no global mutable state.

`consumer-owns-the-lifetime`: A singleton exists before it is configured, can't be released and can't be replaced in a test. Two accounts or two tests then share one state.

**How to fix:** Publish a client that the app creates, keeps and drops. Constant values may be `static let`.

Bad:

```swift
public static let shared = ForecastManager()
```

Good:

```swift
public static func live(configuration: Configuration) throws(ConfigurationError) -> ForecastClient
```

### Each `@unchecked Sendable` has a comment that says why it is safe.

`unchecked-sendable-explains-itself`: It turns off the data-race check for the type. The next reader needs the reason in order to keep it true.

**How to fix:** Use a `Mutex` or an actor and drop `@unchecked`. If you can't, write the invariant in a `//` comment just above.

Bad:

```swift
final class Cache: @unchecked Sendable {}
```

Good:

```swift
// Safe: `storage` is only touched while `lock` is held.
final class Cache: @unchecked Sendable {}
```

### The library never checks, assumes or picks the main thread.

`library-assumes-no-thread`: Careful apps call third-party code from an actor of their own. An assumption about the thread crashes there, and a hop to the main thread slows the app down.

**How to fix:** Use `async` functions, which resume where the caller was. If the library is about UI, mark its types `@MainActor` and let the compiler check it.

Bad:

```swift
DispatchQueue.main.async { completion(image) }
```

Good:

```swift
return image
```

## interface

The public API. Read before you make anything public.

### Each public struct, class and enum says whether it is `Sendable`.

`public-types-state-sendability`: The compiler doesn't infer `Sendable` for public types. A missing one blocks every user with Swift 6 mode, and they can't add it themselves.

**How to fix:** Add `Sendable`. If the type must not cross isolation, write `~Sendable` (Swift 6.4), or leave it out on purpose with a baseline entry.

Bad:

```swift
public struct Forecast: Hashable {}
```

Good:

```swift
public struct Forecast: Hashable, Sendable {}
```

### Public functions are `async` and throw. They return no `Result` or publisher, and take no completion handler.

`one-way-to-fail`: A second style for the same job costs each user a decision, and has to be tested and documented twice.

**How to fix:** Make the function `async throws` with a typed error, and delete the other version.

Bad:

```swift
public func load(completion: @escaping (Result<User, any Error>) -> Void)
```

Good:

```swift
public func user(_ id: User.ID) async throws(UserError) -> User
```

### Each public type, function and initializer has a documentation comment.

`public-api-is-documented`: Autocomplete and Swift Package Index show it, and it is often all a user reads. An API that is hard to describe in one line is often the wrong API.

**How to fix:** Write one line that stands alone, then what the signature can't say: errors, units, cancellation, complexity.

Bad:

```swift
public func finish() -> Body
```

Good:

```swift
/// Closes the form and returns its body.
public consuming func finish() -> Body
```

## dependencies

What the library imports. Read before you add an `import` to `Sources`.

### `Sources` imports only what `Budget.swift` allows.

`imports-stay-within-budget`: Each import becomes the user's problem: version conflicts, build time and platforms that stop working.

**How to fix:** Write the small part you need. For an integration, put the import behind a package trait. A new dependency is the maintainer's decision, made in `Budget.swift`.

Bad:

```swift
import Alamofire
```

Good:

```swift
#if MULTIPART_URLREQUEST
public import Foundation
#endif
```

### `Package.swift` pins no dependency to an exact version, a branch or a revision.

`dependencies-accept-new-versions`: An app has one version of each package. A pin stops every user from taking a fix, and only this library can lift it.

**How to fix:** Use `from:` with the oldest version that works, or a range for a package with many major versions.

Bad:

```swift
.package(url: "https://github.com/apple/swift-http-types.git", exact: "1.5.1")
```

Good:

```swift
.package(url: "https://github.com/apple/swift-http-types.git", from: "1.5.1")
```

## testing

Swift Testing, and no silenced tests. Read before you add or skip a test.

### Tests use Swift Testing, not XCTest.

`tests-use-swift-testing`: One framework means one way to write and run a test.

**How to fix:** Use `@Suite`, `@Test`, `#expect` and `#require`.

Bad:

```swift
import XCTest
```

Good:

```swift
import Testing
```

### No test is disabled, and each known issue says what it is.

`tests-are-not-disabled`: A test that doesn't run looks exactly like a test that passes.

**How to fix:** Fix the test or delete it. For a bug that waits for a fix, use `withKnownIssue` with the reason first.

Bad:

```swift
@Test(.disabled()) func upload() {}
```

Good:

```swift
withKnownIssue("Server drops the last part, see issue 12") { … }
```
