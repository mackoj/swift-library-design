/// What this library is allowed to import. The only file to edit when you copy `Architecture/` to another package.
enum Budget {
  /// Modules that any file may import. Empty means the standard library only.
  static let imports: Set<String> = []

  /// Modules that a file may import only inside `#if` with the given condition, which a package trait defines.
  static let importsBehind: [String: Set<String>] = [
    "MULTIPART_URLREQUEST": ["Foundation", "FoundationNetworking"]
  ]
}
