/// What this library is allowed to import. Edit this file; the others work as they are.
enum Budget {
  /// Modules that any file may import. Empty means the standard library only.
  static let imports: Set<String> = []

  /// Modules that a file may import only inside `#if` with the given condition, which a package trait defines, such as
  /// `"PARCEL_URLREQUEST": ["Foundation", "FoundationNetworking"]`.
  static let importsBehind: [String: Set<String>] = [:]
}
