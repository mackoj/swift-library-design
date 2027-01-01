#if MULTIPART_URLREQUEST
import Foundation
import Multipart
import Testing

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Keeps the README's URLRequest snippet compiling and truthful.
@Suite("URLRequest trait")
struct URLRequestTests {
  @Test("Sets the body and its header")
  func setBody() throws {
    let url = try #require(URL(string: "https://api.example.com/pets"))
    var form = MultipartForm()
    form.append("Rex", named: "name")
    let body = form.finish()

    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setBody(body)

    #expect(request.value(forHTTPHeaderField: "Content-Type") == body.contentType)
    #expect(request.httpBody == Data(body.bytes))
  }
}
#endif
