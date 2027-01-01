// Compiled only with the `URLRequest` trait. It maps to the plain values of `MultipartBody` and holds no logic.
#if MULTIPART_URLREQUEST
#if canImport(FoundationNetworking)
import Foundation
public import FoundationNetworking
#else
public import Foundation
#endif

extension URLRequest {
  /// Sets the body and its `Content-Type` header. The HTTP method stays as it is.
  public mutating func setBody(_ body: MultipartBody) {
    setValue(body.contentType, forHTTPHeaderField: "Content-Type")
    httpBody = Data(body.bytes)
  }
}
#endif
