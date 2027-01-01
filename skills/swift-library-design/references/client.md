# Clients and lifetime

A library never decides how long something lives. The app creates a client, keeps it as long as it needs it, and drops it.

Contents: [Why no singleton](#why-no-singleton) · [The client](#the-client) · [State and lifetime](#state-and-lifetime) · [Explain it to the consumer](#explain-it-to-the-consumer) · [With swift-dependencies](#with-swift-dependencies) · [Replacing a singleton](#replacing-a-singleton)

## Why no singleton

A `.shared` instance takes four decisions away from the app:

- **When it starts.** It must exist before it is configured, so every call needs a "not configured yet" failure.
- **When it ends.** Nothing can release its cache, connections or session, for example at logout.
- **How many there are.** Two accounts, two environments or two tests at once share one state.
- **What it is.** A test can't replace it, so the library grows protocols and hooks only for mocks.

This covers everything that acts like one: `static var` or `static let` holding a live object, a global `configure(…)` function, a registry of instances, and a default argument such as `client: Client = .shared`. Constant values, such as `ContentType.png`, are fine because they have no state.

## The client

Use a client when the library talks to the outside world: network, disk, keychain, sensors, clock. A pure library needs no client, only values and functions.

Make it a `Sendable` struct that holds its operations as closures. Each factory builds a new one.

```swift
public struct ForecastClient: Sendable {
  package var fetch: @Sendable (_ city: City) async throws(ForecastError) -> Forecast

  package init(fetch: @escaping @Sendable (_ city: City) async throws(ForecastError) -> Forecast) {
    self.fetch = fetch
  }
}

// What callers use: labels, documentation, typed errors.
extension ForecastClient {
  /// The forecast for the next 7 days.
  public func forecast(for city: City) async throws(ForecastError) -> Forecast {
    try await fetch(city)
  }
}

extension ForecastClient {
  /// Talks to the real service. Each call creates an independent client with its own cache.
  public static func live(configuration: Configuration) throws(ConfigurationError) -> Self {
    let store = try ForecastStore(configuration)   // an internal actor
    return Self { city throws(ForecastError) in try await store.forecast(for: city) }
  }

  /// Answers from the given values, for tests and previews. Throws `notFound` for any other city.
  public static func inMemory(_ forecasts: [City: Forecast]) -> Self {
    Self { city throws(ForecastError) in
      guard let forecast = forecasts[city] else { throw .notFound(city) }
      return forecast
    }
  }
}
```

- The closures are `package`, so there is one public way to call each operation: the method with labels.
- Everything the client needs comes in through `live(…)`. It reads no global, no `Bundle.main`, no environment, and validates the configuration once, by throwing.
- `inMemory` has the same behaviour as the real one, including its errors. Ship it with the library, so that no consumer writes a mock.
- No protocol is needed. If users must supply their own implementation, make the initializer public.

Use a plain `init` when there is only one sensible implementation and tests don't need to replace it. For something that must have exactly one owner, such as an open file, use a `~Copyable` type instead.

## State and lifetime

The struct is a handle. The state lives in an actor or a `Mutex`-protected class that the closures capture.

- Copies of a client share that state. Calling `live(…)` again makes a separate one.
- When the last copy goes, the state goes, so `deinit` of the internal store is where synchronous cleanup happens.
- No task may keep the store alive behind the consumer's back. Capture it weakly in long-running tasks, and cancel them in `deinit`.
- If cleanup must be awaited, offer a scope, `withForecastClient(configuration:) { client in … }`, because `deinit` can't await.
- A subscription lives as long as its consumer iterates the stream. Stop the producer in `onTermination`.

## Explain it to the consumer

Someone used to `.shared` will look for it. Say what to do instead, in the type's documentation and in the README, next to the first snippet:

````markdown
### Keep the client

Create one client where your app starts, and pass it to what needs it. The library keeps no global state: the cache lives
as long as your client does, and two clients have two caches.

```swift
@main
struct WeatherApp: App {
  private let forecasts: ForecastClient

  init() { … }   // create it once, with `ForecastClient.live(configuration:)`

  var body: some Scene {
    WindowGroup { ForecastView(forecasts: forecasts) }
  }
}
```

At logout, drop it and create a new one.
````

Cover four points: where to create it, what it holds while it is alive, what happens when two exist, and how to end it.

## With swift-dependencies

The client has the shape that [swift-dependencies](https://github.com/pointfreeco/swift-dependencies) expects, so an app that uses it can register the client in a few lines. The library doesn't depend on it. Put the snippet in the documentation:

```swift
import Dependencies
import Forecasts

private enum ForecastClientKey: TestDependencyKey {
  static var testValue: ForecastClient { .inMemory([:]) }
}

extension DependencyValues {
  var forecasts: ForecastClient {
    get { self[ForecastClientKey.self] }
    set { self[ForecastClientKey.self] = newValue }
  }
}

// At launch, the app decides which one is live:
prepareDependencies { $0.forecasts = liveClient }
```

If the library is only for the maintainer's own apps and those all use swift-dependencies, ask whether to build it in, behind a trait.

## Replacing a singleton

To move an existing library without breaking everyone at once:

1. Move the singleton's state and logic into an internal store that takes its configuration in `init`.
2. Add the client on top of it, with `live(…)` and `inMemory(…)`.
3. Keep `.shared` for one major version, deprecated, and forwarding to one client. Its message names the replacement.
4. Remove it, together with every "not configured" error.
