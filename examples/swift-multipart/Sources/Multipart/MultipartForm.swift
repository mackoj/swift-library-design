/// Builds a `multipart/form-data` body (RFC 7578).
///
/// Append the parts in order, then call ``finish()`` to get the body. A form can't be copied, and `finish()` ends its
/// life, so a part added after the closing boundary doesn't compile.
///
/// ```swift
/// var form = MultipartForm()
/// form.append("Rex", named: "name")
/// form.append(pngBytes, named: "photo", filename: "rex.png", contentType: .png)
/// let body = form.finish()
/// ```
public struct MultipartForm: ~Copyable, Sendable {
  private let boundary: Boundary
  private var bytes: [UInt8] = []

  /// Creates an empty form.
  ///
  /// - Parameter boundary: The text that separates the parts. The default is random, so it can't be expected to occur in
  ///   a part. Pass a fixed one only to get reproducible bytes, for example in a test.
  public init(boundary: Boundary = .random()) {
    self.boundary = boundary
  }

  /// Adds a text field.
  ///
  /// Quotes and line breaks in `name` are percent-encoded, so a name can't add a header.
  ///
  /// - Complexity: O(*n*) in the length of `value`.
  public mutating func append(_ value: String, named name: String) {
    appendPart(
      headers: [#"Content-Disposition: form-data; name="\#(escaped(name))""#],
      content: value.utf8
    )
  }

  /// Adds a file.
  ///
  /// Quotes and line breaks in `name` and `filename` are percent-encoded, so neither can add a header.
  ///
  /// - Parameters:
  ///   - content: The bytes of the file, such as an `[UInt8]` or a `Data`. They are copied into the form.
  ///   - name: The name of the form field.
  ///   - filename: The name the server sees. It doesn't have to exist on disk.
  ///   - contentType: The type of the bytes.
  /// - Complexity: O(*n*) in the length of `content`.
  public mutating func append(
    _ content: some Collection<UInt8>,
    named name: String,
    filename: String,
    contentType: ContentType = .octetStream
  ) {
    appendPart(
      headers: [
        #"Content-Disposition: form-data; name="\#(escaped(name))"; filename="\#(escaped(filename))""#,
        "Content-Type: \(contentType.rawValue)",
      ],
      content: content
    )
  }

  /// Closes the form and returns its body.
  public consuming func finish() -> MultipartBody {
    bytes += "--\(boundary.rawValue)--\r\n".utf8
    return MultipartBody(contentType: "multipart/form-data; boundary=\(boundary.rawValue)", bytes: bytes)
  }

  private mutating func appendPart(headers: [String], content: some Collection<UInt8>) {
    bytes += "--\(boundary.rawValue)\r\n".utf8
    for header in headers {
      bytes += "\(header)\r\n".utf8
    }
    bytes += "\r\n".utf8
    bytes += content
    bytes += "\r\n".utf8
  }
}

/// A finished `multipart/form-data` body, ready for any HTTP client.
///
/// Only ``MultipartForm/finish()`` creates one, so a body always has its closing boundary and its matching header.
public struct MultipartBody: Hashable, Sendable {
  /// The value for the request's `Content-Type` header. It holds the boundary, so a server can't read the body without it.
  public let contentType: String

  /// The bytes to send.
  public let bytes: [UInt8]

  init(contentType: String, bytes: [UInt8]) {
    self.contentType = contentType
    self.bytes = bytes
  }
}

/// Percent-encodes the characters that would end a quoted header parameter, as browsers do.
///
/// Works on scalars, because Swift reads "\r\n" as a single `Character`.
private func escaped(_ value: String) -> String {
  var result = ""
  for scalar in value.unicodeScalars {
    switch scalar {
    case "\"": result += "%22"
    case "\r": result += "%0D"
    case "\n": result += "%0A"
    default: result.unicodeScalars.append(scalar)
    }
  }
  return result
}
