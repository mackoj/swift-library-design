# Putting a better API in front of an existing one

Most libraries don't start from nothing. There is an SDK that works and is painful to use, or a powerful dependency that nobody should have to learn. Don't rewrite it. Put a small, well-designed module in front, and move the users across.

The example here is a label printer: a vendor SDK, `PrintCore`, and a new module in front of it, `Labels`.

Contents: [Measure the pain](#1-measure-the-pain) · [Write the first screen](#2-write-the-first-screen) · [Let nothing leak](#3-let-nothing-leak) · [Reveal detail on demand](#4-reveal-detail-on-demand) · [Own the lifecycle](#5-own-the-lifecycle) · [Type the loose parts](#6-type-the-loose-parts) · [Test the boundary](#7-test-the-boundary) · [Move people across](#8-move-people-across) · [Write it down](#9-write-it-down)

## 1. Measure the pain

List the current public surface before you design anything. Count what a user has to deal with for the two or three most common jobs:

- imports, and types they must know
- lines until the first useful result
- types from other libraries that appear in your signatures
- steps to remember: call this before that, close what you opened, keep a reference alive
- mistakes that appear only at run time: `Any`, strings, `precondition`, silent no-ops

This is the baseline. At the end, the same table shows whether the work was worth it. Without it, "better" is only an opinion.

## 2. Write the first screen

One import, one entry point, the common job in a few lines. Design it as if the old API didn't exist.

```swift
import Labels

let printer = try LabelPrinter.connect(to: .network(host: "10.0.0.12"), paper: .mm(62, 29))

try await printer.print(Label("Fragile", barcode: .code128("4006381333931")))
```

- What the library can't work without is a **required parameter**. A missing one then doesn't compile, and needs no check.
- What it can find out by itself (model, resolution, firmware), it finds out.
- Group a large surface by topic, as in `printer.jobs` and `printer.status`, so that autocomplete leads the way.

## 3. Let nothing leak

**No type from behind the boundary may appear in a public signature**: not as a parameter, a result, a property, an error, a generic constraint or a `typealias`. This is what lets you upgrade or replace the SDK without your users noticing.

Write a table, and fill in every row:

| Leaks today | What you publish |
|---|---|
| `PrintCore.Job`, returned everywhere | `PrintJob`, an opaque handle with the three things users do with it |
| `PrintCore.Status` (an `Int32`) | `PrinterStatus`, a `@nonexhaustive` enum |
| `[String: Any]` options | Typed properties on `Configuration` |
| `PCError` codes | `PrintError`, one case per thing a user can act on |

Traps to know:

- **A `typealias` is a leak.** With `MemberImportVisibility`, an alias to another module's enum doesn't bring its cases, so users still need the import. Declare your own enum, and map it inside.
- **Conformances carry imports too.** If users must pass your type to a framework that they already use, publish a small type of your own that conforms to the framework's protocol and holds the SDK's object privately.
- **Keep the mapping in one place**, `internal`, next to the type it maps.
- `internal import PrintCore` lets the compiler check all this: with `InternalImportsByDefault`, a leak is an error.

If the SDK isn't safe to use concurrently, and few are, put it behind an actor as shown in `third-party.md`.

Types from the user's own world, such as `URLRequest`, are not leaks.

## 4. Reveal detail on demand

Give the basics in the signature and everything else in one trailing closure, which people discover when they type `{`.

```swift
public static func connect(
  to address: PrinterAddress,
  paper: PaperSize,
  configure: (inout Configuration) -> Void = { _ in }
) throws(ConnectionError) -> LabelPrinter

let printer = try LabelPrinter.connect(to: .network(host: "10.0.0.12"), paper: .mm(62, 29)) {
  $0.darkness = .high
  $0.retries = 3
}
```

- Every option has a default that is right for most people.
- A rule that users had to build themselves, such as "don't print without approval", becomes one option.
- Offer this closure **or** a `Configuration` parameter, not both.

## 5. Own the lifecycle

Whatever had to be opened and closed by hand becomes a scope that can't be left open:

```swift
try await printer.batch { batch in
  for label in labels { try await batch.print(label) }
}   // flushed and closed, also when it throws
```

Keep a manual version only for work that can't fit in a scope, such as a job that starts in one callback and ends in another.

Return an **instance**, even if the SDK underneath is global. Say so in the documentation. When the SDK improves, or you replace it, no call site changes.

Publish an instance that does nothing, `LabelPrinter.disabled`, for previews and tests. It holds no state, so it isn't a singleton.

## 6. Type the loose parts

- **Values:** a closed enum that accepts literals reads like a dictionary, and refuses what can't be handled.
- **Known keys:** tie each name to the type of its value, and reach it by key path. Autocomplete then lists the keys.

```swift
public struct FieldKey<Value>: Sendable {
  let name: String
}
public struct FieldKeys: Sendable {
  public var weight: FieldKey<Double> { FieldKey(name: "weight_kg") }
  public var batch: FieldKey<String> { FieldKey(name: "batch_no") }
}

label[\.weight] = 2.5
label[\.weight] = "2.5 kg"   // does not compile
```

If the names come from a specification, generate the keys from it, and keep the generator in the repository.

- **A raw way in**, such as `label["custom"] = "x"`, for what isn't modelled yet. Conversion from `[String: Any]` must report what it couldn't convert, not drop it.

## 7. Test the boundary

- **Use it as a user would.** One test file with only `import Labels` calls every public entry point on the inert instance. If it needs another import, something leaks.
- **Try something you didn't plan for.** Add a real feature that the design never considered. If it takes one option or one method, the shape is right. If it takes a new concept, change the design now, while it is cheap.
- **Check the imports mechanically**, with an architecture rule (`enforcement.md`): `PrintCore` is imported only in the folder that wraps it.
- **Build an `Example/` package** that uses every part as a real app would.

## 8. Move people across

- **Add, don't replace.** The new module lives beside the old API, and both work. A big switch on one day is how redesigns die.
- **Give a way in on day one.** `LabelPrinter(wrapping: existingPrinter)` lets a team use the new API without touching its setup. Mark it as the migration path.
- **Go file by file**, calls first, setup last. Then drop the old imports.
- **Deprecate the old API** once the new one covers what people really use, with a message that names the replacement. Remove it in a major version.

## 9. Write it down

Three short documents, each for a different reader:

| Document | Reader | Content |
|---|---|---|
| `WHY.md` | Whoever decides | The problems, one before/after, the table from step 1 filled in, and the **honest costs** |
| `MIGRATION.md` | Whoever does the work | The way in, a table of old and new for each topic, the surprises, and a checklist that ends with a search for leftover imports |
| `DESIGN.md` | The next maintainer | Each decision with its reason, the leak table, and the known limits |

Costs to be honest about: one more layer to maintain, features of the SDK that aren't exposed yet, and global state that is still there underneath. A redesign that claims no downsides isn't believed.
