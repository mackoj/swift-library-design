# swift-multipart

Build `multipart/form-data` bodies that are always well formed.

> An example for the [swift-library-design](../../README.md) skill: small, complete, and laid out as a package you would publish.

```swift
import Multipart

var form = MultipartForm()
form.append("Rex", named: "name")
form.append(pngBytes, named: "photo", filename: "rex.png", contentType: .png)
let body = form.finish()

body.contentType   // "multipart/form-data; boundary=swift-multipart-…"
body.bytes         // ready for any HTTP client

form.append("late", named: "note")   // does not compile: `finish()` consumed the form
```

- **Can't be malformed.** Only `finish()` gives you a body, so the closing boundary and the matching header are always there.
- **Can't be injected.** Quotes and line breaks in names are encoded, and content types are validated.
- **No dependencies.** Standard library only. No minimum OS beyond the toolchain's own.
- **Not a streaming upload.** The whole body is in memory.

## Installation

```swift
.package(url: "https://github.com/OWNER/swift-multipart.git", from: "1.0.0", traits: ["URLRequest"]),
```

| Trait | Adds | Also links |
|---|---|---|
| none | The whole form builder | Nothing |
| `URLRequest` | `URLRequest.setBody(_:)` | Foundation (FoundationNetworking on Linux) |

Requires Swift 6.2 or later.

## With URLRequest

```swift
var request = URLRequest(url: url)
request.httpMethod = "POST"
request.setBody(body)
```

## Checks

- `swift test --package-path Architecture` enforces the [architecture rules](docs/architecture-rules.md) (macOS).
- `cd Benchmarks && swift package benchmark thresholds check` enforces the budgets for time and memory in `Benchmarks/Thresholds`. For a 1 MB file: at most 20 allocations and 3.1 MB.

Both are separate packages, so users of the library never resolve their dependencies.

## Situations

Complete examples for a photo upload, several files in one field, types from outside, other HTTP clients and tests are in [Situations](Sources/Multipart/Multipart.docc/Situations.md).

## Errors

Building a form never fails. Only text you validate can: `try ContentType("image/heic")` throws `InvalidContentType`, and `try MultipartForm.Boundary("b1")` throws a `BoundaryError` that says why.
