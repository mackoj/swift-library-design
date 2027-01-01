// swift-tools-version: 6.2
import PackageDescription

// A separate package, so the library and its users never resolve the benchmark tool.
// Run from this folder: `swift package benchmark thresholds check`.
let package = Package(
  name: "Benchmarks",
  platforms: [.macOS(.v15)],
  dependencies: [
    .package(name: "swift-multipart", path: ".."),
    .package(url: "https://github.com/ordo-one/benchmark.git", from: "1.47.1"),
  ],
  targets: [
    .executableTarget(
      name: "MultipartBenchmarks",
      dependencies: [
        .product(name: "Benchmark", package: "benchmark"),
        .product(name: "Multipart", package: "swift-multipart"),
      ],
      path: "Benchmarks/MultipartBenchmarks",
      swiftSettings: strictSettings,
      plugins: [.plugin(name: "BenchmarkPlugin", package: "benchmark")]
    )
  ],
  swiftLanguageModes: [.v6]
)

var strictSettings: [SwiftSetting] {
  [
    .strictMemorySafety(),
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .treatAllWarnings(as: .error),
  ]
}
