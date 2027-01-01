# Before and after

What the skill changes, one idea at a time. [`swift-multipart`](swift-multipart) puts them together in a complete package that CI builds. The snippets on this page are shortened and are not compiled.

## 1. Make the mistake impossible

**Before.** Forget the closing boundary, or put a quote in `name`, and the server gets a broken body. Nothing tells you.

```swift
var body = Data()
body.append("--\(boundary)\r\n".data(using: .utf8)!)
body.append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".data(using: .utf8)!)
body.append(value.data(using: .utf8)!)
body.append("\r\n".data(using: .utf8)!)
body.append("--\(boundary)--\r\n".data(using: .utf8)!)
request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
```

**After.** You only get a body from `finish()`, which closes it and supplies the header.

```swift
var form = MultipartForm()
form.append(value, named: name)
request.setBody(form.finish())
```

## 2. Let the type say what comes next

**Before.** Every method guards against being called at the wrong time, and the caller finds out at run time.

```swift
final class Pairing {
  private var state: State = .idle
  func confirm(code: String) throws {
    guard case .waitingForCode = state else { throw PairingError.invalidState }
    …
  }
}
```

**After.** Each state is a type, and each step consumes the previous one.

```swift
let waiting = try await pairing.start()
let paired = try await waiting.confirm(code: "4821")

try await pairing.confirm(code: "4821")   // does not compile: nothing to confirm yet
try await waiting.confirm(code: "4821")   // does not compile: already consumed
```

## 3. One way to do it

**Before.** Four ways to load a user, with four sets of behaviour to test.

```swift
func loadUser(id: String, completion: @escaping (Result<User, Error>) -> Void)
func loadUser(id: String) -> AnyPublisher<User, Error>
func loadUser(id: String) async throws -> User
func loadUserSync(id: String) -> User?
```

**After.** And an order's ID no longer fits.

```swift
func user(_ id: User.ID) async throws -> User
```

## 4. States that can't contradict each other

**Before.** What does `isLoading == true` with both a `user` and an `error` mean?

```swift
struct ProfileState {
  var isLoading = false
  var user: User?
  var error: Error?
}
```

**After.**

```swift
enum ProfileState {
  case loading
  case loaded(User)
  case failed(ProfileError)
}
```

## 5. Integrations nobody pays for by accident

**Before.** Everyone links everything.

```swift
dependencies: ["Alamofire", "swift-http-types", "SomeLogger"]
```

**After.** The core takes plain values and has no dependencies. Adapters are traits, off by default.

```swift
.package(url: "https://github.com/OWNER/swift-thing.git", from: "1.0.0", traits: ["HTTPRequest"])
```

## 6. The app owns the lifetime

**Before.** It exists before it is configured, never goes away, and tests share it.

```swift
ForecastManager.shared.configure(apiKey: "…")
let week = try await ForecastManager.shared.forecast(city: "Paris")   // notConfigured?
```

**After.** The app creates the client, passes it on, and drops it. Tests get their own.

```swift
let forecasts = try ForecastClient.live(configuration: configuration)
let week = try await forecasts.forecast(for: paris)

let test = ForecastClient.inMemory([paris: .sunny])
```

## 7. Fail early, and say why

**Before.** One path crashes the app, and the other doesn't say what went wrong.

```swift
func track(at index: Int) -> Track {
  guard index < tracks.count else { fatalError("Bad index") }
  return tracks[index]
}
func decode(_ data: Data) -> Playlist? {
  try? JSONDecoder().decode(Playlist.self, from: data)
}
```

**After.** Inputs are checked first, and every failure is a typed error.

```swift
func track(at index: Int) throws(PlaylistError) -> Track {
  guard tracks.indices.contains(index) else { throw .noTrack(at: index) }
  return tracks[index]
}
func decode(_ data: Data) throws(PlaylistError) -> Playlist
```
