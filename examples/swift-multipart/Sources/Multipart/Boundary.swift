extension MultipartForm {
  /// The text that separates the parts of a form.
  ///
  /// Accepts 1 to 70 letters, digits, `-`, `_` and `.`. This is the part of RFC 2046's grammar that never needs quoting,
  /// which some servers get wrong.
  public struct Boundary: Hashable, Sendable {
    /// The boundary, without the `--` that precedes it in the body.
    public let rawValue: String

    /// Validates a fixed boundary.
    ///
    /// The bytes of a part must not contain it. ``random()`` is the safe choice outside tests.
    public init(_ rawValue: String) throws(BoundaryError) {
      guard !rawValue.isEmpty else { throw .empty }
      for character in rawValue where !Self.isAllowed(character) {
        throw .invalidCharacter(character)
      }
      guard rawValue.count <= 70 else { throw .tooLong(count: rawValue.count) }
      self.rawValue = rawValue
    }

    /// A new boundary with 32 random letters and digits.
    public static func random() -> Self {
      var rawValue = "swift-multipart-"
      for _ in 0..<32 {
        rawValue.append(alphabet[Int.random(in: alphabet.indices)])
      }
      return Self(validated: rawValue)
    }

    private init(validated rawValue: String) {
      self.rawValue = rawValue
    }

    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789")

    private static func isAllowed(_ character: Character) -> Bool {
      switch character {
      case "a"..."z", "A"..."Z", "0"..."9", "-", "_", ".": character.isASCII
      default: false
      }
    }
  }

  /// Why a text can't be a ``Boundary``.
  public enum BoundaryError: Error, Hashable, Sendable {
    case empty
    case tooLong(count: Int)
    case invalidCharacter(Character)
  }
}
