# An example audit

What the skill gives you when you ask for a review of a public API. The library, `PhotoUploader`, is invented.

> **Verdict.** Uploading one photo takes three lines, which is good. But a failure can't be told from a success, and nothing can be tested without a server. Fix the errors first: every app meets them.
>
> **Read:** the 14 public declarations, the README and `Package.swift`. **Not reviewed:** how uploading works inside.
>
> **Already good:** `Photo` is a `Sendable` value, and its initializer checks the format. The rest can copy it.

## 1. An upload that fails looks like an upload that worked

Every user, each time the network is bad. The fix breaks source, but can arrive beside the old function first.

**Today**

```swift
let id = await uploader.upload(photo)   // String?
show(id ?? "Uploaded")
```

**What goes wrong.** `nil` means no network, file too large or signed out. The app can't tell its user which, so they try again, and then write to support.

**Better**

```swift
do {
  let id = try await uploader.upload(photo)
  show("Uploaded as \(id)")
} catch .tooLarge(let limit) {
  show("Choose a photo under \(limit) MB")
} catch {
  show("Not uploaded. Try again when you are online.")
}
```

```swift
public func upload(_ photo: Photo) async throws(UploadError) -> Photo.ID
```

**Who gains.** Developers write one clear message for each case. Their users know what to do. You stop getting "upload doesn't work" tickets that contain no information.

## 2. Signing in as someone else keeps the first person's uploads

Apps with accounts, at each sign-out. The fix breaks source.

**Today**

```swift
PhotoUploader.shared.configure(token: ada.token)
// Ada signs out, and Grace signs in.
PhotoUploader.shared.configure(token: grace.token)
```

**What goes wrong.** There is one uploader for the whole life of the app. Ada's queue is still in it, and goes out with Grace's token.

**Better**

```swift
let uploader = try UploadClient.live(configuration: .init(token: grace.token))
```

**Who gains.** The app keeps one client for each account, and drops it at sign-out. You never have to write a `reset()` that forgets something.

## 3. Nobody can test their upload screen

Every team with tests.

**Today.** The screen calls `PhotoUploader.shared`, so a test needs a server.

**Better**

```swift
let model = UploadModel(uploader: .inMemory(failingWith: .tooLarge(limit: 10)))
```

**Who gains.** Developers test the error screen that finding 1 made possible. You can change the network code, and their tests still pass.

## Small things

| Today | Better | Why |
|---|---|---|
| `upload(photo, true)` | `upload(photo, quality: .original)` | The call says what `true` meant |
| `.package(…, exact: "4.2.0")` in the manifest | `from: "4.2.0"` | Users can take a fix without waiting for you |
| `public var queue: [URLRequest]` | Remove it | It is how you work, not what you offer |

## Order of work

**Now, without breaking anyone:** add the throwing `upload`, and deprecate the one that returns an optional. Add `UploadClient` beside `.shared`. Open the version range.

**In the next major version:** remove `.shared`, the old `upload` and `queue`.
