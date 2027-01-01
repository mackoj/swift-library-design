# Designing for the caller's isolation

Isolation is part of a public API, just like its types. Every `@Sendable`, `@MainActor`, `actor` and `async` in a signature decides what users can do with their own objects. The best API fits into the isolation that the caller already has. It asks for nothing, and it works the same from the main actor, from another actor, or from none.

Contents: [What users want](#what-users-want) · [Stay with the caller](#stay-with-the-caller) · [Closures](#closures) · [Events](#events) · [When await returns, it has happened](#when-await-returns-it-has-happened) · [Requiring isolation](#requiring-isolation) · [Auditing it](#auditing-it)

## What users want

Most people's objects are not `Sendable`, and shouldn't have to be: a view model, a document, a parser with some state. They live in one place and are safe there. An API that demands `Sendable` forces users to add locks, to copy, or to lie with `@unchecked Sendable`.

So the goal is: **users keep their ordinary objects, still do async work with them, and the compiler still proves that it is safe.**

## Stay with the caller

A `nonisolated(nonsending)` async function runs where its caller runs. Nothing crosses a border, so nothing has to be `Sendable`.

```swift
public struct DraftClient: Sendable {
  nonisolated(nonsending)
  public func save(_ text: String) async throws(DraftError) -> Revision
}

// A user's class: not Sendable, on no particular actor, and it just works.
final class Draft {
  var text = ""
  var revision: Revision?

  nonisolated(nonsending)
  func save(with client: DraftClient) async throws {
    revision = try await client.save(text)
  }
}
```

- Write it out in a published library, even if the `NonisolatedNonsendingByDefault` feature makes it the default. Readers can't see your build settings.
- Mark a function `@concurrent` only if it does long CPU work, and say so in its documentation. Its arguments and results then have to cross.
- Keep your own state in an actor **behind** the function. The caller hops to it and back without noticing.
- Don't make the public type an actor only for your convenience. It pulls every argument over the border.

## Closures

The annotations on a closure parameter say what users may touch inside it. Ask for the least.

| The closure runs | Write | Users can touch |
|---|---|---|
| Now, before the function returns | `(Value) -> R` | Everything they have |
| During an async call, at the caller's place | `nonisolated(nonsending) (Value) async throws -> R` | Everything they have |
| Later, always on the main actor | `@escaping @MainActor (Value) -> Void` | Main-actor state |
| Later, from anywhere, maybe at the same time | `@escaping @Sendable (Value) -> Void` | Only `Sendable` values |

The last row is the most common in Swift APIs, and the worst for users. Inside a `@Sendable` closure they can't change their own view model. They end up writing `MainActor.assumeIsolated`, which is a promise that the compiler can't check, and a crash on the day it stops being true.

```swift
nonisolated(nonsending)
public func withTransaction<R>(
  _ body: nonisolated(nonsending) (borrowing Transaction) async throws -> R
) async throws -> R
```

## Events

For values that arrive over time, an `AsyncSequence` solves this by itself. The body of the loop is the user's code, in the user's isolation:

```swift
@MainActor @Observable
final class Dashboard {
  var latest: Reading?

  func watch(_ sensor: SensorClient) async {
    for await reading in sensor.readings() {
      latest = reading   // main actor: no hop, no assumption, no closure
    }
  }
}
```

Say when a subscription begins: at the call, or at the first iteration. In between, values can be missed. Starting at the call is what people expect.

## When await returns, it has happened

Ask of every async function: **when it returns, what can the caller rely on?** If the answer is "the effect follows a little later", users get race conditions, and tests full of `sleep`.

```swift
await settings.set(.darkMode, to: true)
#expect(screen.isDark)   // always true, or only usually?
```

- Return only after the effect that your name promises is visible. `send` means sent, `save` means saved, and `notify` means that the listeners have run.
- If you start work and don't wait for it, say so in the name or in the result: `startUpload() -> Upload`.
- Never deliver by hopping synchronously to another thread and waiting there. That is a deadlock waiting for the right moment.
- Keep the order. Two calls in a row arrive in that order, at least for listeners in the same place. Document what isn't ordered.

An actor does more than protect state: **it also puts work in order.** If you know where a listener lives, you can wait in line behind it, and then you know that it has finished. This is how a library can promise "all listeners have run" without a sleep or a yield.

The reward is a test that reads like a sentence: do something, then check the result on the next line. If your own tests need to wait "a bit", your users' tests will too. Treat that as a defect of the API, not of the test.

## Requiring isolation

Sometimes an API can keep its promise only if the caller is on some actor, for example to deliver events in order. Then ask for that in the signature:

```swift
public func onChange(
  isolation: isolated any Actor = #isolation,
  _ handler: @escaping (Settings) -> Void
)
```

`#isolation` fills in the caller's actor, so users never write it. Because the parameter isn't optional, a call from a place without isolation doesn't compile. That is much better than a promise that silently doesn't hold there. Use `isolated (any Actor)? = #isolation` if both cases work.

Do this only when it matters. For most functions, `nonisolated(nonsending)` is all you need.

## Auditing it

Write this user, and see what the API makes them do:

> A `@MainActor` view model with a plain, non-`Sendable` property. It calls the library, gets a result or an event, and updates the property. Then a test checks it on the next line.

Each of these in that code is a finding:

- `assumeIsolated`, `@unchecked Sendable`, `nonisolated(unsafe)` or `@preconcurrency import`
- `Task { @MainActor in … }` or `DispatchQueue.main.async` inside a callback
- a type that had to become `Sendable`, or an actor, only to use the library
- a `sleep`, a `yield` or a retry in the test
