# Auditing a public API

An audit answers one question: **what does it feel like to use this, and what would make it better?** It looks at what users see, and proposes changes that they would notice.

Contents: [Scope](#scope) · [Steps](#steps) · [A finding](#a-finding) · [The report](#the-report) · [What is not a finding](#what-is-not-a-finding)

## Scope

**In scope** is everything a user meets: public types and functions, names, errors, defaults, documentation, examples, `Package.swift`, supported versions, and what it takes to start, test and upgrade.

**Out of scope** is how it works inside: architecture, private code, style, test coverage of internals. Read the implementation only to check what a signature really does: whether an option has an effect, when something throws, which thread a callback uses. Report what you learn as a promise that is kept or broken, not as a comment on the code.

Propose signatures, call sites and documentation. Don't rewrite the implementation unless the user asks for that.

One exception: if you come across something that can hurt people, such as leaked credentials or lost data, report it first, even if it is internal.

## Steps

1. **Read the house rules** (`customize.md`) and find out who the users are.
2. **List the public surface.** `swift package dump-symbol-graph` gives all of it. Otherwise, search for `public` and `open`. Leave out generated code, and say so. Count types, functions and protocols: the number is a finding in itself.
3. **Be a new user.** From the README alone, write the three most common jobs. Note each time you had to look something up, guess, import something else, or read the source. Those notes are your best findings.
4. **Be a careless user.** Call things in the wrong order, twice, too early, from another thread, with an empty value. What compiles that shouldn't? What fails without a word?
5. **Be a user who upgrades.** Which likely change inside would break their code? Look for types from dependencies, exposed storage, enums that will grow, and pinned versions.
6. **Be a user with a view model.** It is on the main actor, and has ordinary properties. Can it call the library, receive events and update itself without `assumeIsolated`, a hop or `@unchecked Sendable` (`isolation.md`)?
7. **Be a user who tests.** Can they test their own code without your network, your singleton or your device? Can they check the result on the next line, without a `sleep`? Read the library's own tests as well: they show how it was meant to be used.
8. **Go through the checklist** in `SKILL.md`, and check each suspicion against the code and its callers.
9. **Rank by friction:** how many users meet it, how often, and what it costs them each time. Safety comes first.
10. **Write the better version** of each, and check it against the jobs from step 3.

## A finding

Each finding shows a real situation. A rule alone convinces nobody; a user's ruined afternoon does.

```markdown
### 2. An upload that fails looks like an upload that worked

`PhotoUploader.swift:41` · every user, each time the network is bad · the fix breaks source

**Today**

    let id = await uploader.upload(photo)   // String?
    show(id ?? "Uploaded")

**What goes wrong.** `nil` means no network, file too large or signed out. The app can't tell its user which,
so the user tries again, and then writes to support.

**Better**

    do {
      let id = try await uploader.upload(photo)
    } catch .tooLarge(let limit) {
      show("Choose a photo under \(limit) MB")
    } catch {
      show("Not uploaded. Try again when you are online.")
    }

**Who gains.** App developers write one clear message for each case. Their users know what to do. You stop
getting "upload doesn't work" tickets that contain no information.
```

All the parts matter:

- **The title** says what the user experiences, not which rule was broken.
- **Where, how often, and whether the fix breaks source.** With a path that doesn't break anyone, if there is one: an overload, a deprecation, a new module in front (`redesign.md`).
- **Today** is code that a user would really write with the current API.
- **What goes wrong** is concrete. Say whether you confirmed it, or only read it.
- **Better** is the same job with the new API. It has to compile against the signature you propose, so give that signature too if it isn't obvious.
- **Who gains** keeps the purpose in view.

## The report

1. **Verdict** in two or three sentences: what it is like to use, and the one change that matters most.
2. **What was read, and what wasn't.**
3. **What is already good.** Name it, so that it survives, and so that the rest can copy it.
4. **Findings**, most friction first. Stop at about ten. Put the small ones in a table.
5. **The first screen, before and after:** the most common job in full, side by side.
6. **Order of work:** what can ship now without breaking anyone, and what waits for the next major version.

Write it for the people who made the API. They had reasons, and deadlines. Describe the effect on users, and leave the authors out of it.

**Why it is worth their time.** A comfortable API gets used more. A simple and safe one creates fewer tickets, fewer meetings and fewer urgent fixes. Developers ship sooner, and the people who use their apps get something that works. Everybody wins, and the maintainers get their week back.

## What is not a finding

- A matter of taste, or a name that is merely not your favourite.
- A newer feature that would change nothing for the user.
- A rule of this skill that the project decided against, in writing.
- Something that you can't show in a user's code.
