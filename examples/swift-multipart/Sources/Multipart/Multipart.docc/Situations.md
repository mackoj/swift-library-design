# Situations

Find the case that looks like yours, and start from its example.

## Upload a photo with URLSession

Turn on the `URLRequest` trait. It sets the body and the matching header together.

```swift
import Foundation
import Multipart

var form = MultipartForm()
form.append("Rex", named: "name")
form.append(photo, named: "photo", filename: "rex.jpg", contentType: .jpeg)

var request = URLRequest(url: url)
request.httpMethod = "POST"
request.setBody(form.finish())
let (reply, _) = try await URLSession.shared.data(for: request)
```

## Send several files in one field

Append each file with the same name. RFC 7578 asks for one part for each file.

```swift
var form = MultipartForm()
for page in pages {
  form.append(page.bytes, named: "pages", filename: page.filename, contentType: .pdf)
}
let body = form.finish()
```

## Accept a content type from outside

A type that comes from a file, a user or a server may not be valid. ``ContentType/init(_:)`` checks it, and the error holds
the text that was refused.

```swift
func contentType(from text: String) -> ContentType {
  do {
    return try ContentType(text)
  } catch {
    log("Not a content type: \(error.rawValue)")
    return .octetStream
  }
}
```

## Use another HTTP client

Without the trait, a ``MultipartBody`` is two plain values. Give both to your client. The server can't read the body
without the boundary in the header.

```swift
let body = form.finish()
client.post("/pets", headers: ["Content-Type": body.contentType], bytes: body.bytes)
```

## Test code that sends a form

The boundary is random, so the bytes change each time. Pass a fixed one, and compare the whole body.

```swift
var form = MultipartForm(boundary: try .init("test"))
form.append("Rex", named: "name")
#expect(form.finish().contentType == "multipart/form-data; boundary=test")
```

## When not to use it

The whole body is built in memory. For a video or anything else that shouldn't be, upload the file on its own with
`URLSession.upload(for:fromFile:)`, if your server accepts that.
