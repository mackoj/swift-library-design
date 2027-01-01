/// The media type of a file, such as `image/png`.
public struct ContentType: Hashable, Sendable {
  public let rawValue: String

  /// Validates a media type, with or without parameters.
  ///
  /// Only printable ASCII is accepted, so a value can't add a header to the part.
  public init(_ rawValue: String) throws(InvalidContentType) {
    let parts = rawValue.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false)
    guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty,
      rawValue.utf8.allSatisfy({ (0x20...0x7E).contains($0) })
    else { throw InvalidContentType(rawValue: rawValue) }
    self.rawValue = rawValue
  }

  private init(validated rawValue: String) {
    self.rawValue = rawValue
  }

  public static let jpeg = Self(validated: "image/jpeg")
  public static let json = Self(validated: "application/json")
  /// Bytes of an unknown type.
  public static let octetStream = Self(validated: "application/octet-stream")
  public static let pdf = Self(validated: "application/pdf")
  public static let png = Self(validated: "image/png")
}

/// The text given to ``ContentType/init(_:)`` is not a media type.
public struct InvalidContentType: Error, Hashable, Sendable {
  public let rawValue: String
}
