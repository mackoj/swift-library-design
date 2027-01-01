import Multipart
import Testing

/// Keeps the examples in `Situations.md` compiling and truthful. The URLSession one is in `URLRequestTests`.
@Suite("Situations")
struct SituationsTests {
  @Test("Several files in one field")
  func severalFiles() {
    let pages = [(filename: "1.pdf", bytes: Array("one".utf8)), (filename: "2.pdf", bytes: Array("two".utf8))]

    var form = MultipartForm()
    for page in pages {
      form.append(page.bytes, named: "pages", filename: page.filename, contentType: .pdf)
    }
    let text = String(decoding: form.finish().bytes, as: UTF8.self)

    #expect(text.contains(#"name="pages"; filename="1.pdf""#))
    #expect(text.contains(#"name="pages"; filename="2.pdf""#))
  }

  @Test("A content type from outside")
  func contentTypeFromOutside() {
    var logged: [String] = []
    func contentType(from text: String) -> ContentType {
      do {
        return try ContentType(text)
      } catch {
        logged.append("Not a content type: \(error.rawValue)")
        return .octetStream
      }
    }

    #expect(contentType(from: "image/heic").rawValue == "image/heic")
    #expect(contentType(from: "heic") == .octetStream)
    #expect(logged == ["Not a content type: heic"])
  }

  @Test("A fixed boundary in tests")
  func fixedBoundary() throws {
    var form = MultipartForm(boundary: try .init("test"))
    form.append("Rex", named: "name")
    #expect(form.finish().contentType == "multipart/form-data; boundary=test")
  }
}
