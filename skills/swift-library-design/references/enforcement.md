# Rules and budgets

A review catches a problem once. A test catches it every time, including when an agent writes the code. Turn the checks that a machine can do into two things:

- **Architecture rules**: tests that read the source, with [swift-llm-check](https://github.com/mackoj/swift-llm-check).
- **Budgets**: limits on time and memory, with [ordo-one/benchmark](https://github.com/ordo-one/benchmark).

Both live in nested packages, `Architecture/` and `Benchmarks/`. The library's own manifest never mentions them, so users never resolve them.

Contents: [Add the rules](#add-the-rules) · [Write a rule](#write-a-rule) · [Adopt them in an existing library](#adopt-them-in-an-existing-library) · [Add budgets](#add-budgets) · [What to measure](#what-to-measure) · [When a budget fails](#when-a-budget-fails) · [Binary size](#binary-size)

## Add the rules

`templates/Architecture/` in this skill is a ready package. It enforces this skill's main rules: no crashes, no global state, `Sendable` stated, one way to fail, no thread assumptions, documented API, an import budget, open version ranges, and no silenced tests.

1. Copy `templates/Architecture/` to the root of the library.
2. Edit `Budget.swift`: the modules that any file may import, and those allowed behind a trait.
3. Add `.llm-check.yaml` at the root, so that the rules find the code:

   ```yaml
   excludes:
     - Architecture
     - Benchmarks
     - docs
   testSuffixes: [Tests]
   ```

4. Generate the document: `mkdir -p docs`, then `LLM_CHECK_RECORD=1 swift test --package-path Architecture`. The first run records `docs/architecture-rules.md` and fails; the next one passes.
5. Point `AGENTS.md` at `docs/architecture-rules.md`, so that agents read the rules before they write code.
6. Run `swift test --package-path Architecture` in CI, on macOS.

Adapt the rules to the library. They are a starting point, not a standard: see `customize.md`.

## Write a rule

Write one when the same review comment comes up twice, or when a promise in the README could be broken without anyone noticing ("no dependencies", "never reads the clock").

A rule has three parts:

- **The detector** finds the code. Keep it apart from the rule, so that it can run on snippets.
- **The rule** explains itself: a title that says what the code does, why it matters here, how to fix it, and a bad and a good example. The reader is often an agent that sees only this text.
- **The detector's tests**: one snippet with what it must find, and one with what it must leave alone. A rule with false alarms gets switched off.

```swift
extension Rule {
  static let libraryReadsNoClock = Rule(
    id: "library-reads-no-clock",
    title: "The library never reads the current time.",
    category: .safety,
    rationale: "A date the caller never gave makes results impossible to reproduce in a test.",
    howToFix: "Take the date or a `Clock` as a parameter.",
    badExample: "let entry = Entry(date: Date())",
    goodExample: "public init(date: Date)"
  )
}

@Test func libraryReadsNoClock() throws {
  let calls = try Self.sources().calls(named: "Date").filter { $0.node.arguments.isEmpty }
  expectNone(calls, rule: .libraryReadsNoClock)
}
```

Add it to `allRules`, then record the document again. Rules read syntax, not types: they can't know what a name refers to. Leave what the compiler already checks to the compiler, and formatting to swift-format.

## Adopt them in an existing library

Don't fix everything first. Give each failing rule a baseline with today's violations, and fix them over time:

```swift
expectNone(found, rule: .libraryNeverCrashes, baseline: ["LegacyParser.swift", "Session.swift:Session.restore"])
```

`print(Baseline(covering: found).swiftArrayLiteral)` writes the list. New violations fail. An entry that no longer matches fails too, so the list only gets shorter. Never add to a baseline to make new code pass.

## Add budgets

Give each operation that users call often, or with large input, a benchmark and a budget.

```swift
import Benchmark
import Multipart

let benchmarks: @Sendable () -> Void = {
  Benchmark.defaultConfiguration = .init(
    metrics: [.wallClock, .mallocCountTotal, .mallocBytesCount],
    warmupIterations: 5,
    maxDuration: .seconds(3),
    maxIterations: 1_000
  )

  let file = [UInt8](repeating: 0x61, count: 1_000_000)
  Benchmark("File1MB") { _ in
    var form = MultipartForm()
    form.append(file, named: "photo", filename: "rex.png", contentType: .png)
    blackHole(form.finish())
  }
}
```

A budget is a file, `Benchmarks/Thresholds/<Target>.<Benchmark>.p90.json`. Use a range that starts at 0: getting better never fails, and getting worse does.

```json
{
  "mallocBytesCount" : { "max" : 3100000, "min" : 0 },
  "mallocCountTotal" : { "max" : 20, "min" : 0 },
  "wallClock" : { "max" : 2000000, "min" : 0 }
}
```

Times are in nanoseconds and memory is in bytes. From the `Benchmarks` folder:

```bash
swift package benchmark                       # measure
swift package benchmark thresholds check      # compare with the budgets, and fail if one is exceeded
```

This form takes about 0.1 ms and 17 allocations for a 1 MB file. Measure first, then set the limit a little above the result. Write down in `docs/performance.md` why the number is what it is.

## What to measure

| Question | Metric | Budget |
|---|---|---|
| Does it allocate too often? | `mallocCountTotal` | Tight. It hardly moves between runs |
| Does it allocate too much? | `mallocBytesCount` | Tight. Relate it to the input: "at most 3 times the file" |
| Does it keep memory? | `mallocFreeDelta` | 0 for work that returns nothing. Single-threaded benchmarks only |
| Does it copy or share too much? | `retainCount` | Tight |
| Is it slow? | `wallClock`, `cpuTotal` | Loose in shared CI: 10 times the normal result. It catches a quadratic loop, not a 5% change |

- **Measure two sizes** of the same input, such as 1,000 and 10,000 items. If the cost grows much faster than the input, the algorithm is the problem.
- **Compare time on one machine.** For a change of a few percent, run the old and the new code on the same quiet computer: `benchmark baseline update main`, then `benchmark baseline compare main`.
- **Pin the toolchain** for budgets. Allocation counts change between Swift versions, and can't be compared between Swift 6.2 and 6.3, which count them differently.
- Use realistic input. Pass results to `blackHole`, or the optimiser removes the work.

## When a budget fails

1. Check that the benchmark still measures the same thing.
2. Find the cause with `benchmark run --allocation-stacks` or Instruments, and read `performance.md`.
3. If the cost is worth it, raise the budget in the same change, and say in the description what the user gets for it. That sentence is the point of a budget.

## Binary size

App developers also pay in download size. For a library meant for apps, build a small release executable with and without it, compare the two, and state the difference in the README. Generics that are specialised for many types, large `enum`s with synthesised `Codable`, and macros are the usual causes. Foundation costs the most on Linux and WebAssembly, where it is linked into the app.
