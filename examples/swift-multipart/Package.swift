// swift-tools-version: 6.2
import PackageDescription

// 6.2 is the oldest tools version with `strictMemorySafety()` and `treatAllWarnings(as:)`.
// There is no `platforms`: nothing in the code needs a newer OS than the toolchain's own minimum.
let package = Package(
  name: "swift-multipart",
  products: [
    // Standard library only. Foundation is linked only when the `URLRequest` trait asks for it.
    .library(name: "Multipart", targets: ["Multipart"])
  ],
  traits: [
    .default(enabledTraits: defaultTraits),
    .trait(name: "URLRequest", description: "Set a multipart body on a Foundation URLRequest."),
  ],
  targets: [
    .target(name: "Multipart", swiftSettings: adapterSettings + strictSettings),
    .testTarget(
      name: "MultipartTests",
      dependencies: ["Multipart"],
      swiftSettings: adapterSettings + strictSettings
    ),
  ],
  swiftLanguageModes: [.v6]
)

// Swift Package Index can't pass `--traits`, so its documentation build turns the adapter on here.
var defaultTraits: Set<String> {
  Context.environment["SPI_GENERATE_DOCS"] == nil ? [] : ["URLRequest"]
}

var adapterSettings: [SwiftSetting] {
  [.define("MULTIPART_URLREQUEST", .when(traits: ["URLRequest"]))]
}

var strictSettings: [SwiftSetting] {
  [
    .strictMemorySafety(),
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .treatAllWarnings(as: .error),
  ]
}
