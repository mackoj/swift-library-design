import Multipart
import Testing

@Suite("Multipart form")
struct MultipartFormTests {
  @Test("Writes each part, then the closing boundary")
  func wellFormed() throws {
    // Given
    var form = MultipartForm(boundary: try .init("b1"))

    // When
    form.append("Rex", named: "name")
    form.append(Array("hi".utf8), named: "photo", filename: "rex.png", contentType: .png)
    let body = form.finish()

    // Then
    let expected = [
      "--b1",
      #"Content-Disposition: form-data; name="name""#,
      "",
      "Rex",
      "--b1",
      #"Content-Disposition: form-data; name="photo"; filename="rex.png""#,
      "Content-Type: image/png",
      "",
      "hi",
      "--b1--",
      "",
    ].joined(separator: "\r\n")
    #expect(String(decoding: body.bytes, as: UTF8.self) == expected)
    #expect(body.contentType == "multipart/form-data; boundary=b1")
  }

  @Test("A file name can't add a header")
  func headerInjection() throws {
    // Given
    var form = MultipartForm(boundary: try .init("b1"))

    // When
    form.append([UInt8](), named: "file", filename: "a\"\r\nX-Evil: 1")
    let text = String(decoding: form.finish().bytes, as: UTF8.self)

    // Then
    #expect(text.contains(#"filename="a%22%0D%0AX-Evil: 1""#))
  }

  @Test("Two forms don't share a boundary")
  func randomBoundary() {
    #expect(MultipartForm.Boundary.random() != MultipartForm.Boundary.random())
  }
}

@Suite("Validation")
struct ValidationTests {
  @Test("Says why a boundary is rejected")
  func boundary() {
    #expect(throws: MultipartForm.BoundaryError.empty) { try MultipartForm.Boundary("") }
    #expect(throws: MultipartForm.BoundaryError.invalidCharacter(" ")) { try MultipartForm.Boundary("a b") }
    #expect(throws: MultipartForm.BoundaryError.tooLong(count: 71)) {
      try MultipartForm.Boundary(String(repeating: "a", count: 71))
    }
  }

  @Test("Rejects what isn't a media type", arguments: ["", "png", "/png", "image/", "image/png\r\nX-Evil: 1"])
  func contentType(_ text: String) {
    #expect(throws: InvalidContentType.self) { try ContentType(text) }
  }
}
