# swift-library-design

[![CI](https://github.com/mackoj/swift-library-design/actions/workflows/ci.yml/badge.svg)](https://github.com/mackoj/swift-library-design/actions/workflows/ci.yml)

**[Website](https://mackoj.github.io/swift-library-design/)** · **[Example audit](examples/audit.md)** · **[Before and after](examples/README.md)** · **[Example package](examples/swift-multipart)** · **[Changelog](CHANGELOG.md)**

An agent skill that **audits the public API of your Swift library** and shows you how to make it better: simpler to use, hard to misuse, and free to change behind the scenes.

A comfortable API gets used more. A simple and safe one creates fewer tickets. Developers ship sooner, their users get something that works, and you get your week back. Everybody wins.

```bash
npx skills add mackoj/swift-library-design
```

It works with Claude Code, Cursor, Codex and the other agents that [skills.sh](https://www.skills.sh) supports.

## What you get

Ask for an audit, and each finding shows what your user writes today, what goes wrong for them, and the same job with a better API. Here is [an example audit](examples/audit.md).

It looks at what users see: types, signatures, errors, defaults, documentation. What is behind them stays yours.

It designs new APIs too. Ask for a multipart body, and instead of a `Data` you can forget to close, you get this:

```swift
var form = MultipartForm()
form.append("Rex", named: "name")
form.append(pngBytes, named: "photo", filename: "rex.png", contentType: .png)
let body = form.finish()

form.append("late", named: "note")   // does not compile: `finish()` consumed the form
```

There are [seven before-and-after examples](examples/README.md), and the [complete package](examples/swift-multipart): no dependencies, a `URLRequest` adapter behind a trait, tests, DocC, and ready for Swift Package Index.

## Ask for

- "Audit the public API of this package." → what it is like to use, the changes that matter most, and an order of work
- "Design the API of a small keychain library." → call sites first, then the smallest surface that compiles them
- "Put a better API in front of this SDK." → a new module beside the old one, where nothing leaks, and a migration guide
- "Move this callback SDK to Swift 6." → an order of work that starts with what doesn't break anyone
- "Get rid of our `.shared` managers." → a client your app owns, and a migration that doesn't break everyone at once
- "Should this be an actor?" → one answer, and why

Agents pick the skill up on their own when you work on a Swift package. To call it by name in Claude Code, type `/swift-library-design`.

## What it believes

1. **Safety, then usage, then performance.** When they conflict, the higher one wins, and it tells you the cost.
2. **One way.** No completion-handler twin, no `Result` twin, no convenience that repeats the core.
3. **No singletons.** You create the client, keep it as long as you need it, and drop it. The documentation tells your users how.
4. **At home in the caller's isolation.** Users keep their ordinary objects, no thread is assumed, and when `await` returns, it has happened.
5. **No crashes.** Inputs are checked first, and failures are typed errors. No `fatalError`, and no `nil` that means "it failed".
6. **The type system carries the rules.** Validated types, typestates, `~Copyable` and typed errors before guards and documentation.
7. **No dependencies.** Then Foundation, then `apple` and `swiftlang`. Integrations are traits, off by default, and version ranges stay wide.
8. **The oldest OS the code allows.** It asks before raising the floor.
9. **A wall you can work behind.** Nothing in a public signature stops you from rewriting what is behind it.
10. **Promises are tests.** Architecture rules and budgets for time and memory run in CI.
11. **Documentation is part of the API.** Each common situation has a complete example, the examples are tests, and the tests show how to use the library. Public libraries go on Swift Package Index.

It knows the language from Swift 5.4 to 6.4, with the OS each feature needs.

## Make it yours

These are defaults. What your project wrote down in `AGENTS.md`, `CODING_STANDARDS.md` or `CONSTRAINTS.md` wins. Tell the agent what you want to be different ("locks are fine here", "we support iOS 15"), and it records the exception with its reason. [`customize.md`](skills/swift-library-design/references/customize.md) lists what people usually change.

## What's inside

| File | Read for |
|---|---|
| [`SKILL.md`](skills/swift-library-design/SKILL.md) | The workflow, the rules and the review checklist |
| [`audit.md`](skills/swift-library-design/references/audit.md) | How an audit works, and what a finding looks like |
| [`customize.md`](skills/swift-library-design/references/customize.md) | Your own rules, and how to record them |
| [`redesign.md`](skills/swift-library-design/references/redesign.md) | A better API in front of an existing SDK, and moving people to it |
| [`packaging.md`](skills/swift-library-design/references/packaging.md) | Manifest, dependencies, traits, platforms, Swift Package Index, CI |
| [`documentation.md`](skills/swift-library-design/references/documentation.md) | README, DocC and examples |
| [`client.md`](skills/swift-library-design/references/client.md) | Clients instead of singletons, and who owns the lifetime |
| [`isolation.md`](skills/swift-library-design/references/isolation.md) | Fitting into the caller's isolation |
| [`third-party.md`](skills/swift-library-design/references/third-party.md) | Wrapping an SDK you don't trust, and being easy to wrap |
| [`testing.md`](skills/swift-library-design/references/testing.md) | What to test, and how |
| [`safety.md`](skills/swift-library-design/references/safety.md) | Isolation, `Sendable`, cancellation, ownership, unsafe code |
| [`enforcement.md`](skills/swift-library-design/references/enforcement.md) | Rules as tests, budgets for time and memory |
| [`templates/Architecture`](skills/swift-library-design/templates/Architecture) | Eleven ready rules, on [swift-llm-check](https://github.com/mackoj/swift-llm-check) |
| [`performance.md`](skills/swift-library-design/references/performance.md) | Copies, allocation, generics, inlining |
| [`evolution.md`](skills/swift-library-design/references/evolution.md) | Features by version, and what each one replaces |

## For a team

Run the install command in the project and commit `skills-lock.json` with the installed files. Everyone then gets the same version, and `npx skills update` moves to the latest one. Add `-g` to install it for yourself in every project instead.

## Contributing

The rules in `templates/Architecture` are a copy of the example's `Architecture` package, apart from `Budget.swift`. Change the example first, then copy; CI compares them.

## License

MIT
