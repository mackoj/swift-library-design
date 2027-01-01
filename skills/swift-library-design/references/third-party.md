# Third-party code: using it, and being it

Your library sits in the middle. Below it may be an SDK that you can't trust. Above it is an app that, rightly, doesn't trust you.

Contents: [Wrap the SDK below you](#wrap-the-sdk-below-you) · [Expect to be wrapped](#expect-to-be-wrapped) · [Assume no thread](#assume-no-thread)

## Wrap the SDK below you

Assume that every third-party SDK is unsafe to use concurrently, unless its vendor proves otherwise. Callbacks arrive on threads that nobody documented. Singletons change shared state without locks. What is guaranteed, if anything, is in a PDF.

**Put every call behind an actor, and every type behind your own.**

```swift
@preconcurrency internal import ScannerKit   // the vendor's SDK

actor ScannerAdapter {
  private let scanner: SKScanner

  init(license: License) throws(ScannerError) {
    guard let scanner = SKScanner(key: license.rawValue) else { throw .invalidLicense }
    self.scanner = scanner
  }

  func scan() async throws(ScannerError) -> Barcode { … }
}

extension ScannerClient {
  public static func live(license: License) throws(ScannerError) -> Self {
    let adapter = try ScannerAdapter(license: license)
    return Self { () async throws(ScannerError) in try await adapter.scan() }
  }
}
```

- **The actor is load-bearing.** It is the border between Swift's guarantees and code that has none. Don't remove it because a method "looks safe", and don't add locks or queues beside it.
- **`@preconcurrency import`** is fine here. It silences the compiler about the SDK, and the actor is the real protection. Keep it in the files that wrap the SDK.
- **Copy inside the callback.** Turn what the SDK hands you into your own `Sendable` values before you leave its callback. Its objects may change or vanish after that.
- **Resume exactly once.** Vendors call completion handlers twice, or never. Guard against the first, and add a timeout for the second.
- **Honour its thread, if it has one.** An actor serialises calls, but doesn't keep them on one thread. If the SDK demands the main thread, use `@MainActor`. If it demands one queue, give the actor a `DispatchSerialQueue` as its executor.
- **Give it its own target or package**, so that features and tests never link the SDK. Only the app's entry point imports the adapter.

```text
App ──► ScannerLive (adapter) ──► ScannerKit (vendor)
 │            └──► Scanner
 └─ Features ──► Scanner (client, values, errors: no vendor types)
```

If a vendor type shows up in a feature's code, the isolation has failed.

## Expect to be wrapped

To a careful app, *you* are the third party. It will hide you behind a client of its own, call you from an actor, and replace you with a fake in its tests. Make that easy:

- **Every value that crosses your boundary is `Sendable`**: arguments, results, errors, stream elements. Nobody should need `@preconcurrency import` for your module.
- **Plain functions that fit in a closure.** `{ city in try await client.forecast(for: city) }` is how you will be called. No subclassing, no delegate to implement, no object that has to be kept alive without saying so.
- **Your types are easy to make.** Public initializers for the values you return, so that a test can build them. `Equatable`, so that a test can compare them. Leave timestamps and generated identifiers out of the comparison, or let the caller supply them.
- **No global side effects.** You don't swizzle, register handlers, change `URLSession.shared`, write to `UserDefaults.standard`, or start work at import.
- **A small surface.** Each function you publish is one that they have to wrap.

Write in the README how to wrap you. It takes ten lines, and it shows that you expect it.

## Assume no thread

You don't know where you are called from, and you don't decide where the answer is used.

- Never assume the main thread. No `DispatchQueue.main`, `Thread.isMainThread`, `dispatchPrecondition` or `assumeIsolated` in a library that isn't about UI.
- Don't put `@MainActor` on an API to make it simpler for you. It forces every caller there. Keep it for types that touch UI.
- Don't hop to the main actor "as a service" before you return or call back. With `async`, callers resume where they were.
- Run on the caller's actor by default, and mark long CPU work `@concurrent` (see `safety.md`).
- Never block. A semaphore or synchronous I/O inside you can freeze the app's whole thread pool.
- A closure that you store or call later is `@Sendable`, and its documentation says where it runs. Better, return an `AsyncSequence`, and the question disappears.
- Expect to be called twice at the same time, cancelled halfway, and released while work is running. Each has a defined result, and a test.
