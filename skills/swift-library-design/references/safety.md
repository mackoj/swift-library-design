# Safety: concurrency and memory

Contents: [Choosing isolation](#choosing-isolation) · [Sendable](#sendable) · [Where async code runs](#where-async-code-runs) · [Cancellation and cleanup](#cancellation-and-cleanup) · [Streams](#streams) · [Bridging callbacks](#bridging-callbacks) · [Ownership](#ownership) · [Buffers](#buffers) · [Unsafe code](#unsafe-code)

## Choosing isolation

Take the first row that fits. Each step down costs the caller more.

| Situation | Use |
|---|---|
| No shared mutable state | `struct`, `Sendable` |
| Mutable state owned by one caller | `struct` with `mutating` methods, or a non-`Sendable` class |
| Shared mutable state | `actor` |
| The same, but callers must use it synchronously, for a very short time | `final class: Sendable` with a `Mutex` |
| A single shared counter or flag, used synchronously | `Atomic` |
| State that belongs to the UI | `@MainActor` type |

Do not make a type an actor just to silence the compiler. Every caller then has to `await`, and every `await` is a point where state can change. Often the better answer is to remove the shared state. Some projects allow no locks at all, and others prefer them: follow the house rule.

When a lock is right, it stays private and small:

```swift
import Synchronization

public final class TokenCache: Sendable {
  private let tokens = Mutex<[String: Token]>([:])

  public init() {}

  public func token(for key: String) -> Token? {
    tokens.withLock { $0[key] }
  }
}
```

`Mutex` needs macOS 15 / iOS 18. Below that floor, first try to remove the shared state, then consider an `actor`. If the access must stay synchronous, keep the lock in one small internal type: `OSAllocatedUnfairLock` on Apple platforms (macOS 13 / iOS 16) and `Mutex` elsewhere. Don't raise the deployment target for a lock.

Never call caller-supplied code while holding a lock.

**Actor reentrancy.** Other calls can run during any `await` inside an actor. Read, decide and write without suspending in between. To avoid doing the same work twice, store the in-flight task:

```swift
public actor ImageLoader {
  private var inFlight: [URL: Task<Image, any Error>] = [:]

  public func image(at url: URL) async throws -> Image {
    if let task = inFlight[url] { return try await task.value }
    let task = Task { try await Self.download(url) }
    inFlight[url] = task
    defer { inFlight[url] = nil }
    return try await task.value
  }
}
```

Here cancelling one caller does not cancel the shared download. That is usually right when callers share work, but document it.

## Sendable

- Write `Sendable` explicitly on public types. The compiler infers it for internal structs and enums, but not for public non-frozen ones, and clients will be stuck without it.
- When a type must not cross isolation, write `~Sendable` (6.4) so that the omission reads as a decision.
- Prefer `sending` parameters and results to a `Sendable` requirement when a value is handed over once. The caller can then pass a non-`Sendable` value that it no longer uses.
- `weak let` (6.3) lets a class with weak references be checked `Sendable`.
- `@unchecked Sendable` is a last resort. Write the invariant that makes it true in a comment next to it. If the invariant is "protected by a lock", use `Mutex` and delete the annotation.
- No data race is harmless, not even on a `Bool` that is "only a flag". The compiler may assume it never happens, and Thread Sanitizer will report it to your users. Use `Atomic` or `Mutex`.
- Mark closures `@Sendable` only if they really run concurrently. A closure that runs inline needs neither `@Sendable` nor `@escaping`.

Global state: none. A `static let` is only for constant values. Anything that holds state belongs to a client that the consumer creates (see `client.md`). For per-request context, use `@TaskLocal`, and only for values such as trace IDs that no one should have to pass.

## Where async code runs

`isolation.md` explains why this matters to users, and how to design for it.

With `NonisolatedNonsendingByDefault`, a `nonisolated async` function runs on the caller's actor. This avoids hops and lets callers use non-`Sendable` values.

- Leave it as the default for functions that mostly await other things.
- Write `@concurrent` on a function that does long CPU work, so that it never blocks the caller's actor. This is a deliberate choice to document.
- A published library should spell out `nonisolated(nonsending)` or `@concurrent` where the behaviour matters, since a reader cannot see your build flags.
- Async closures you accept should be `nonisolated(nonsending)` when they run inline.

```swift
@concurrent
public func decode(_ data: Data) async throws -> Document
```

Use structured concurrency: `async let` for a fixed number of children, `withThrowingTaskGroup` for many, `withDiscardingTaskGroup` for long-running servers. Limit the number of children when the input size is unbounded. An unstructured `Task { }` in a library needs an owner that stores and cancels it.

Let callers inject time: accept `some Clock<Duration>` with a default of `ContinuousClock()`, so that tests don't sleep.

## Cancellation and cleanup

- Long loops call `try Task.checkCancellation()`.
- Throw `CancellationError` rather than a domain error.
- Cleanup that must complete uses an async `defer` and a cancellation shield (both 6.4; the shield needs OS 27).

```swift
public func withConnection<R>(
  to host: Host,
  _ body: nonisolated(nonsending) (borrowing Connection) async throws -> R
) async throws -> R {
  let connection = try await Connection.open(host)
  defer {
    await withTaskCancellationShield { await connection.close() }
  }
  return try await body(connection)
}
```

Choose the shape of a resource by its cleanup. If cleanup is async or can fail, use a `withX` scope, because `deinit` cannot await or throw. If it is synchronous, a `~Copyable` type with a `deinit` is lighter and can be stored.

## Streams

Return `some AsyncSequence<Element, Failure> & Sendable` so that the implementation can change. This spelling needs macOS 15 / iOS 18; before that, return a concrete wrapper type.

If you build it on `AsyncStream`, use `AsyncStream.makeStream(of:bufferingPolicy:)`, choose the buffering policy on purpose (the default is unbounded), and stop the producer in `onTermination`. `AsyncStream` supports one consumer, so document it or return a new stream for each call.

## Bridging callbacks

Wrap a callback API once, at the edge, and keep the callback version internal. In 6.4 use `withContinuation`. Its continuation is `~Copyable`, so resuming twice does not compile. Dropping it without resuming crashes instead of hanging forever, so make sure that every path resumes it, including cancellation and errors.

```swift
func read(_ handle: Handle) async throws -> [UInt8] {
  try await withContinuation(of: [UInt8].self, throwing: (any Error).self) { continuation in
    handle.startReading(into: continuation)   // takes it as `consuming`
  }
}
```

It needs OS 27. Because it is noncopyable, an ordinary escaping closure cannot consume it. If the callback is such a closure, or you deploy lower, use `withCheckedThrowingContinuation`. Never use the unsafe variant without a measurement.

## Ownership

Use `~Copyable` when a copy would be a bug: file descriptors, locks, one-shot tokens, transactions, large unique buffers. Do not use it for ordinary values, since it limits what callers can do with them.

- `borrowing`: reads the value. `consuming`: takes it. `inout`: changes it.
- Add `~Copyable` to your generic parameters and associated types when nothing in the code copies. This costs ordinary callers nothing, because the default remains copyable. Remember to repeat it in extensions: `extension Box where Value: ~Copyable`.
- `deinit` runs when the value is dropped. In a consuming method that already did the cleanup, `discard self` skips it. `discard self` requires trivially destroyed stored properties, such as an `Int32` descriptor.

```swift
public struct FileDescriptor: ~Copyable {
  private let raw: Int32

  public consuming func close() throws {
    let result = systemClose(raw)
    discard self
    guard result == 0 else { throw SystemError.current }
  }

  deinit { _ = systemClose(raw) }
}
```

In 6.4, `Equatable`, `Comparable` and `Hashable` also accept noncopyable types.

## Buffers

| Need | Type |
|---|---|
| Read contiguous memory | `Span<T>`, `RawSpan`, `UTF8Span` |
| Change it in place | `MutableSpan<T>` |
| Fill uninitialised memory | `OutputSpan<T>` |
| Refer to one value | `Ref`, `MutableRef` (OS 27) |

Spans are `~Escapable`: the compiler ensures that they don't outlive their source. Accept `Span<T>` in low-level entry points instead of `UnsafeBufferPointer<T>`. Keep `[T]` or a generic collection on the everyday path if callers would otherwise notice spans.

Returning one:

- A computed property getter that returns a span works with no annotation: `public var bytes: Span<UInt8> { storage.span }`.
- Most functions that return a `~Escapable` value need `@_lifetime(borrow self)` or similar, which is still behind the experimental `Lifetimes` feature in 6.4. Prefer a property or a closure parameter in a published library.

`Span.bytes` is marked `@unsafe` in 6.4, since padding bytes may be uninitialised. It is safe for element types without padding, such as `UInt8` or `Int32`.

## Unsafe code

`.strictMemorySafety()` makes the compiler flag each unsafe use. Then:

1. Look for a safe replacement first (the table above, `withTemporaryAllocation`, safe `RawSpan.load`).
2. If none exists, confine it to one small internal file, with a safe interface.
3. Mark each expression with `unsafe` and write a `// SAFETY:` comment that says why bounds, lifetime, initialisation and exclusivity hold.
4. Mark a wrapper `@safe` only if no caller behaviour can break those conditions. Mark it `@unsafe` if a caller can.

Do not accept the fix-its in bulk. They silence the warning without making the code safe.
