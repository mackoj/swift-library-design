# Performance

Measure first, in release mode, with a benchmark that resembles real use (`swift build -c release`, Instruments, or the package-benchmark library). Report numbers before and after. Undo any change that makes the code harder to read and doesn't show up in the numbers.

## Design choices that are hard to change later

Settle these in the first release, because they are in the signature:

- **`some` or a generic rather than `any`.** An existential adds dynamic dispatch and may allocate.
- **Batch operations.** One call that takes a collection avoids one hop or lock per element: `insert(contentsOf:)`.
- **Streaming rather than returning everything** when results can be large.
- **Honest complexity.** A property looks O(1). Make anything slower a function.
- **No implicit hops.** An `actor` costs every caller an `await`. See the isolation table in `safety.md`.
- **Hidden storage.** Keep stored properties private so that you can change their layout later.

## Removing cost, cheapest step first

1. **Algorithm and number of calls.** This is usually most of the gain.
2. **Accidental copies.** Mutating an array or dictionary while something else holds it copies the whole buffer. Change it in place with `inout`, `dict[key, default: []].append(x)` or `reserveCapacity`.
3. **Reference counting.** Prefer structs to classes in hot data. Mark classes `final`. Use `borrowing` and `consuming` parameters for large or reference-heavy values.
4. **Executor hops.** Keep `nonisolated(nonsending)` as the default, and do several steps in one actor method rather than making several awaited calls.
5. **Allocation.** See the next table.
6. **Cross-module generics.** See "Inlining".

| Cost | Replacement | Needs |
|---|---|---|
| Small fixed-size array on the heap | `InlineArray<4, Float>`, or `[4 of Float]` | OS 26 |
| Scratch buffer | `withTemporaryAllocation(of:capacity:)` with `OutputSpan` | 6.4, back-deploys |
| Building an array with repeated growth | Array initializer that fills an `OutputSpan` | 6.2 compiler; check availability |
| Copy-on-write checks in a uniquely owned buffer | `UniqueArray` | OS 27 |
| A class used only as a box | `UniqueBox` | OS 27 |
| Getter that copies a large stored value | `borrow` / `mutate` accessors | 6.4 |
| `for` loop that copies elements | Iterate a `Span` or an `Iterable` type | 6.4, OS 27 |
| Repeated `String` character work | `UTF8Span`, or the `utf8` view | OS 26 for `UTF8Span` |
| Slow `==` on large values that seldom change | Try `isTriviallyIdentical(to:)` first, then `==` | 6.4; check availability |

Keep these inside the implementation where you can. A `UniqueArray` in a public signature makes ownership the caller's concern, so use it there only if the library is about performance.

`InlineArray` is stored in place and copied as a whole. It is a poor choice for large sizes that are passed around.

## Inlining and specialisation

A generic function called from another module may not be specialised for the caller's type. Options, in order:

1. **Nothing.** Correct for anything that does I/O or real work in each call.
2. **`@specialized(where T == Int)`** (6.3). Pre-builds versions for known common types and keeps the body private.
3. **`@inlinable`**, for small generic functions in hot loops. The body becomes part of your interface: in a binary framework, clients may keep the old body after you update it.
4. **`@export(implementation)`** (6.3). Clients always use their own copy, which also allows back-deployment. The body may refer only to public or `@usableFromInline` symbols.
5. **`@inline(always)`** (6.3). Only with a benchmark, since it increases code size.

`@frozen` matters only for libraries built with library evolution. There it gives up the right to change a type's layout, forever.

## Concurrency throughput

- Limit the children in a task group to what the work can use. Thousands of tiny tasks cost more than they save, so split work into chunks.
- Under contention, shorten the critical section before you change the lock. Compute outside, and store inside.
- Never block a thread of the cooperative pool with a semaphore or synchronous I/O. It can deadlock the process.
- Use `Task.immediate` (6.2, OS 26) to start work without an extra scheduling step when ordering or latency matters.
