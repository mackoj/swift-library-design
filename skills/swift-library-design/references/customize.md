# House rules

This skill has opinions. The library's maintainer has the last word. A rule that the project wrote down always wins over this skill, and the skill's job is then to apply that rule well.

## Find them first

Before you design or review, read what the project already decided, in this order: `AGENTS.md` or `CLAUDE.md`, `CONTRIBUTING.md`, `CODING_STANDARDS.md`, `CONSTRAINTS.md`, `docs/adr/`, `Architecture/` and `Package.swift`. Then look at the code: a pattern used everywhere is a decision, even if nobody wrote it down.

When a house rule and this skill disagree, follow the house rule without arguing in each answer. Say so once if it costs safety.

## What people usually change

| Topic | Default here | Common alternatives |
|---|---|---|
| Isolation | The caller's: `nonisolated(nonsending)` | `@MainActor` for a UI library |
| Shared state | An `actor`. `Mutex` only when access must be synchronous | No locks at all; `Mutex` first, for hot paths |
| Errors | Typed when the library creates them | Always typed; always untyped |
| Error shape | `@nonexhaustive` enum to branch on, struct to report | One shape everywhere |
| Dependencies | None, then Foundation, then `apple` and `swiftlang` | A short list of approved packages; the maintainer's own |
| Dependency injection | A client struct, no framework | Support for the team's injection library, behind a trait |
| Minimum OS and Swift | The oldest that the code allows | A fixed floor, shared by all of a team's packages |
| Dependency versions | Wide ranges, never `exact:` | Narrower ranges for a package that breaks often |
| Crashing on programmer errors | Never | `precondition` allowed in documented places |
| Advanced options | A trailing `configure` closure | A `Configuration` value passed in |
| Documentation | Public API, README, situations, DocC | Internal library: README and doc comments only |
| Rules and budgets | For any library that will be maintained | Rules only; budgets for hot paths only |

## Ask once, for a new library

If nothing is written down, ask only what changes the design, in one message, with the default as the first choice:

1. Who is it for: the public, one team, or only yourself?
2. What is the oldest OS and Swift version that it must support?
3. May it depend on anything besides Foundation?

Take the defaults for the rest, and say which ones you took.

## Write them down

Record the answers where people and agents will find them, so that nobody has to ask again. A short section in `AGENTS.md` is enough:

```markdown
## API rules

This library follows swift-library-design, except:

- **Shared state:** `Mutex` is fine here. The cache is read from synchronous drawing code.
- **Dependencies:** swift-collections is allowed (`OrderedDictionary` in the public API).
- **Errors:** always typed, one per operation.
```

Each exception has its reason. Without one, the next person can't tell a decision from an accident.

Then make the rules that a machine can check match it. In `Architecture/`, edit `Budget.swift` for imports, change the wording of a rule to give your own reason, and delete a rule that doesn't apply, together with its test and its entry in `allRules`. An unused rule teaches people to ignore the others.
