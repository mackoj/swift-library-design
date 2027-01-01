# Packaging

Contents: [Dependencies](#dependencies) · [Version ranges](#version-ranges) · [Traits for integrations](#traits-for-integrations) · [Platforms and toolchain](#platforms-and-toolchain) · [Products and targets](#products-and-targets) · [Swift Package Index](#swift-package-index) · [Continuous integration](#continuous-integration)

## Dependencies

Every dependency becomes your users' dependency: its version conflicts, its build time, its security history, its abandonment. Take the first row that does the job.

| Level | What | Notes |
|---|---|---|
| 1 | Standard library only | The goal for parsers, models, algorithms. Works everywhere Swift does |
| 2 | `FoundationEssentials`, falling back to Foundation | For `URL`, `Data`, `Date`. Avoids linking full Foundation on Linux |
| 3 | Packages from `apple` or `swiftlang` | For shared vocabulary types, such as swift-http-types. Usually behind a trait |
| 4 | Packages from the maintainer's own GitHub account | Only when the library is specific to them, not meant for the public |
| 5 | Anything else | Ask first. Say what it saves, what writing the needed part would cost, and who maintains it |

Before level 3 or beyond, write the 30 lines you need and compare. Often that is the whole dependency.

```swift
#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
```

**Development tools never go in the root manifest.** Benchmarks, architecture rules, snapshot tools and sample apps each get a nested package (`Benchmarks/Package.swift`) that depends on `..`. Users then never resolve them.

Don't make users adopt your architecture either. Dependency injection frameworks, loggers and UI toolkits belong to the app. Accept a value or a closure. `client.md` shows how a library fits into an app without knowing how the app passes things around.

## Version ranges

One package graph has one version of each dependency. If you hold a package back, you hold back your users and everything else they depend on. They can't fix that; only you can.

```swift
.package(url: "https://github.com/apple/swift-http-types.git", from: "1.5.1"),
```

- **Never use `exact:`, `branch:` or `revision:` in a library.** They block users from a security fix, and a tagged release that depends on a branch can't be resolved at all.
- Use `from:` with the **oldest** version that has what you need, not the newest that exists. Test that version as well, so that the claim is true.
- Avoid `.upToNextMinor`. It locks out the fixes you want.
- When a dependency releases a new major version, check whether your code works with both, and accept both: `"1.5.0"..<"3.0.0"`.
- Don't commit `Package.resolved` in a library. Users resolve their own versions.

**swift-syntax needs a wide range.** It releases a major version with each Swift release, and every macro in an app has to agree on one. Start at the oldest version you test, and end above the latest release:

```swift
// Latest release: 604 (Swift 6.4).
.package(url: "https://github.com/swiftlang/swift-syntax", "509.0.0"..<"605.0.0"),
```

Raise the upper bound as soon as the next version is in beta, before Swift ships. Put `#if canImport(SwiftSyntax600)` around what differs, and build against the oldest and the newest in CI. Not needing swift-syntax at all is better still.

## Traits for integrations

When the library should work with types from another package or a heavy framework, do it in this order:

1. **Give the core a plain-value entry point**, such as `init(method:url:headers:body:)`. It works with any client, on any platform, with no trait.
2. **Add one thin adapter per foreign type**, in a file compiled only with its trait. It maps to the plain-value entry point and holds no logic.
3. **Leave every trait off by default**, and name it after the type it adds: `URLRequest`, `HTTPRequest`.

```swift
traits: [
  .default(enabledTraits: defaultTraits),
  .trait(name: "URLRequest", description: "Convert Foundation URLRequest values."),
  .trait(name: "HTTPRequest", description: "Convert swift-http-types HTTPRequest values."),
],
dependencies: [
  .package(url: "https://github.com/apple/swift-http-types.git", from: "1.5.1")
],
targets: [
  .target(
    name: "Parcel",
    dependencies: [
      .product(name: "HTTPTypes", package: "swift-http-types", condition: .when(traits: ["HTTPRequest"]))
    ],
    swiftSettings: [
      .define("PARCEL_URLREQUEST", .when(traits: ["URLRequest"])),
      .define("PARCEL_HTTPREQUEST", .when(traits: ["HTTPRequest"])),
    ] + strictSettings
  )
]
```

Guard each adapter with its own define. `canImport(HTTPTypes)` is not enough, because it can be true when another package built that module.

```swift
#if PARCEL_HTTPREQUEST
public import HTTPTypes

extension Parcel {
  public init(_ request: HTTPRequest) throws(ConversionError) { … }
}
#endif
```

Traits must only add API. Since SwiftPM unites the traits that all clients ask for, a trait that removes or changes behaviour breaks someone else's build. Removing a trait, or taking it out of the defaults, is a breaking change.

Traits need tools version 6.1. Users enable them with `.package(url: …, from: "1.0.0", traits: ["URLRequest"])`.

## Platforms and toolchain

- **Aim for the oldest OS possible.** If nothing in the code needs a minimum, leave `platforms` out. SwiftPM then uses the oldest the toolchain supports.
- If one API needs a newer OS, mark that API `@available` and keep the package's floor.
- If the core needs it, ask the user. Show the choice: the feature, the floor it forces, and what the older alternative costs.
- Linux comes for free if you stay at level 1 or 2. Treat it as supported, and test it.
- Put platform differences behind `#if canImport(…)`, in as few files as possible. Write `#if os(…)` only when the behaviour really depends on the OS.
- On Linux, `URLRequest` and `URLSession` are in `FoundationNetworking`.
- Set the tools version to the oldest that has what you use: 6.1 for traits, 6.2 for the strict settings, 6.3 or 6.4 for features from those versions. State the reason in a comment next to it.

## Products and targets

- One library product, unless parts are really used separately. Each product is a decision for the user.
- Name the repository `swift-thing` and the module `Thing`. The module must not have the same name as a type in it, or a user can't qualify names. If the natural type name is the module name, use a caseless `enum Thing` as a namespace, or name the module `ThingKit`.
- Split the interface from a live implementation only if something must be linked in one and not the other, such as a system framework.
- Tag semantic versions. Before 1.0, a minor version may break. After it, `swift package diagnose-api-breaking-changes <tag>` is the judge.

## Swift Package Index

The index requires:

- a public repository with `Package.swift` at its root, added by its full URL with `https://` and `.git`
- at least one release tagged with a semantic version
- valid JSON from `swift package dump-package` with the latest toolchain
- a build without errors

To have it build and host the documentation, add `.spi.yml`. The first target is the landing page:

```yaml
version: 1
builder:
  configs:
    - documentation_targets: [Parcel]
```

The index can't pass `--traits`, so adapters would be missing from the documentation. Turn them on for that build only:

```swift
var defaultTraits: Set<String> {
  Context.environment["SPI_GENERATE_DOCS"] == nil ? [] : ["URLRequest", "HTTPRequest"]
}
```

Add the two badges (Swift versions and platforms) to the README. They show users the index's real build results:

```markdown
[![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FOWNER%2FREPO%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/OWNER/REPO)
[![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FOWNER%2FREPO%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/OWNER/REPO)
```

## Continuous integration

The smallest useful matrix:

| Job | Runs |
|---|---|
| Linux, in the `swift:<version>` container, on the floor and the latest version | `swift build`, `swift test`, `swift build -c release` |
| Each trait | `swift build --traits X` for each one, then `swift test --traits X,Y` with all |
| macOS | the same, then `xcodebuild build -destination "generic/platform=iOS"` and the other declared platforms |
| Pull requests | `swift package diagnose-api-breaking-changes origin/main`, `swift-format lint --strict --recursive Sources Tests` |
| Nested packages | `swift build --package-path Benchmarks`, so that they don't rot |

A small `Consumer/` package that depends on the library through a plain `import` catches what `@testable` hides: a missing `public`, a missing initializer, a type that isn't `Sendable`.
