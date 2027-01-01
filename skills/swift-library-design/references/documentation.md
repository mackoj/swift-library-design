# Documentation

Contents: [README](#readme) · [Situations](#situations) · [Doc comments](#doc-comments) · [DocC catalog](#docc-catalog) · [Keep it true](#keep-it-true) · [Publish it](#publish-it) · [Words](#words)

Documentation is part of the API. Without it, the library isn't finished. Write the README's usage section before the code, and change both in the same commit. Wrong documentation is worse than none, so make the compiler check it.

## README

A reader decides in about a minute. In this order:

1. **Name and badges:** CI, Swift versions, platforms.
2. **One sentence** saying what it does, in the user's words.
3. **The snippet that sells it.** Under 10 lines, complete, with its output in a comment. If the old way is painful, show it just before.
4. **What you get:** up to 6 bullets with facts that can be checked ("no dependencies", "passes all 715 compliance cases"), not adjectives. Include what the library does not do.
5. **Installation:** the package line, the product line, the traits table, the minimum versions.
6. **Usage by task:** one heading and one snippet each, simplest first.
7. **Who owns what**, if the library has a client: where to create it, what it holds, how to end it (wording in `client.md`).
8. **Errors, limits and choices** where a specification was unclear.
9. **Migration** from the last major version, as a table of old and new.

Snippets use real names and values. `foo` and `bar` teach nothing. Show what the compiler rejects as well: it is the best argument for a type-safe design.

```swift
let body = form.finish()
form.append("late", named: "note")   // error: 'form' used after consume
```

## Situations

People don't look for a method. They look for their own situation. List the ones that most users will be in, and give each one a heading in their words and a complete example that they can paste.

Cover at least these, where they apply:

| Situation | What the example shows |
|---|---|
| The first five minutes | From installation to a visible result |
| The everyday job | What most users do most of the time, with realistic values |
| The same job, harder | Several items, large input, options that matter |
| When it fails | Each error that a user can act on, and what to do about it |
| In an app, a server, a command-line tool | Where to create it, where to keep it, and how to end it |
| With other libraries | Each trait or adapter, and a type that has none |
| In tests and previews | How to test code that uses this library, without a network or a device |
| Coming from something else | The old call and the new call, side by side |
| When not to use it | What it doesn't do, and what to use instead |

- A complete example has its imports, its `try` and `await`, and its result in a comment.
- Say why, when a choice isn't obvious: "Pass a fixed boundary only in tests, so that the bytes can be compared."
- Put the top three in the README, and the rest in DocC articles with a link from the README.
- Each public operation appears in at least one situation. If you can't find one for it, remove it from the API.

## Doc comments

```swift
/// Parses a JSONPath expression.
///
/// Parse once and reuse the value: evaluating does not parse again.
///
/// - Parameters:
///   - expression: The query, starting with `$`.
///   - dialect: The grammar to accept.
/// - Throws: ``ParseError`` with the position of the first invalid character.
/// - Complexity: O(*n*) in the length of `expression`.
public init(_ expression: String, dialect: Dialect = .rfc9535) throws(ParseError)
```

- Start with one line that stands alone. Autocomplete shows only that.
- Then say what the signature can't: units, ordering, defaults and why, what happens with empty input, cancellation, which specification rule applies.
- Don't restate the name. "The timeout" on `timeout` is noise; "Seconds for the whole transfer, retries included" is not.
- Link symbols with double backticks, so that DocC warns when they go stale.

## DocC catalog

Add `Sources/<Module>/<Module>.docc/` once the library has more than one main type:

- `<Module>.md`: the overview, and `## Topics` that group symbols by task, not by kind.
- `Situations.md`: the cases above. Split it when it gets long.
- `GettingStarted.md`: from installation to the first useful result.
- One article for each concept that isn't a symbol, such as choosing a dialect, threading or migration.

Build it with warnings as errors in CI. Host it through Swift Package Index (see `packaging.md`).

## Keep it true

- Change the documentation in the same commit as the code. Search for the old name in `docs/`, `README.md` and the DocC catalog.
- Copy every snippet of the README and the situations into a test, and assert the output that the text claims.
- Put the snippets that must not compile in the README as comments, with the real diagnostic text copied from the compiler.
- Treat the tests as documentation too: they show how the library is meant to be used (see `testing.md`).
- Put longer examples in `Examples/`, as a nested package that CI builds.

## Publish it

A public library belongs on [Swift Package Index](https://swiftpackageindex.com). People find it there, see which platforms really build, and read the documentation without cloning anything. Add `.spi.yml`, tag a release, submit the repository, and link the hosted documentation from the README (see `packaging.md`).

An internal library needs the same README and situations. Build the DocC catalog in CI, and host it where the team can read it.

## Words

Use one term for one concept in names, documentation and errors. If the domain has a specification, use its terms. For more than about ten terms, keep a `GLOSSARY.md` that also lists the words to avoid.
