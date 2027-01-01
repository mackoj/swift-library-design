# Documentation

Documentation is part of the API. Write the README's usage section before the code, and change both in the same commit. Wrong documentation is worse than none, so make the compiler check it.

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
- `GettingStarted.md`: from installation to the first useful result.
- One article for each concept that isn't a symbol, such as choosing a dialect, threading or migration.

Build it with warnings as errors in CI. Host it through Swift Package Index (see `packaging.md`).

## Keep it true

- Copy every README snippet into `ReadmeTests.swift`, and assert the output that the README claims.
- Put the snippets that must not compile in the README as comments, with the real diagnostic text copied from the compiler.
- Put longer examples in `Examples/`, as a nested package that CI builds.

## Words

Use one term for one concept in names, documentation and errors. If the domain has a specification, use its terms. For more than about ten terms, keep a `GLOSSARY.md` that also lists the words to avoid.
