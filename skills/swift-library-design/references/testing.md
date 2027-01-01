# Testing a library

Use Swift Testing: `@Suite`, `@Test`, `#expect`, `#require`. Test through the public API with a plain `import`, as a user would.

## Given, when, then

Give each test three phases, and one behaviour. Group the expectations about that behaviour under *Then*, not across the test.

```swift
@Test("A file name can't add a header")
func headerInjection() throws {
  // Given
  var form = MultipartForm(boundary: try .init("b1"))

  // When
  form.append([UInt8](), named: "file", filename: "a\"\r\nX-Evil: 1")
  let text = String(decoding: form.finish().bytes, as: UTF8.self)

  // Then
  #expect(text.contains(#"filename="a%22%0D%0AX-Evil: 1""#))
}
```

Leave the comments out when the test has one or two lines. Name a test after the behaviour, so that a failure reads as a sentence.

## What to cover

- **Each situation in the documentation**, with the same code (see `documentation.md`).
- **Each error**, by the input that causes it: `#expect(throws: BoundaryError.empty) { … }`. Check that a failed call changed nothing.
- **The edges:** empty, one, very large, Unicode, the same value twice.
- **Concurrency:** many calls at once in a task group, a cancelled task, a client released during work. Run with `--sanitize=thread`.
- **Specifications:** the official compliance suite as fixtures, unchanged, with its licence.
- **The client's fake.** Run the same tests on `.inMemory` and, where possible, on `.live`. A fake that behaves differently makes users' tests lie.

## Keep tests honest

- Each test builds its own values. No shared state, so that they pass in any order and in parallel.
- No sleeping. Inject a clock, or wait for the event itself.
- Compare whole values with `==` instead of field by field. Fixed dates and identifiers make that possible.
- Use `arguments:` for the same behaviour with many inputs.
- What must *not* compile can't be tested at run time. Show it in the documentation with the compiler's message.
