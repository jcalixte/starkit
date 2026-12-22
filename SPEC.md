# Starkit: Specification

What to build, in what order, and how to know each part works. The vocabulary is in
[CONTEXT.md](./CONTEXT.md) and the needs, measured targets and trade-offs are in
[DESIGN.md](./DESIGN.md), so this document holds only the build order and the acceptance criteria.

MVP is slices 0-5 plus 7: the five existing **Scripts**, working from the bar, starting at login.

Slice 6 was outside MVP only because those five are seeded at install and need no authoring flow to
exist. It was taken straight after: **Scripts** are always written in Zed, and the Watcher is the only
thing that makes a new one visible, so without it every new **Script** cost a manual
`Starkit registry`. Both have landed: saving is the whole flow, and the bar offers to write the file.

## Objective

Replace the five Script Kit scripts actually in use with a menu-bar app that compiles and runs
Gleam. Success is the whole of Script Kit's ~1.86 GB and 356 injected globals being replaced by
~4 MB and 10 names, without any of the five workflows getting slower or less reliable.

Starkit has one user, and the **Manifest** is the only configuration a **Script** gets: there is no
preferences window and no theme.

## Commands

| Command | Does |
| ------- | ---- |
| `./scripts/setup-signing.sh` | Creates the self-signed certificate, once per machine. Run before anything else: Accessibility grants are bound to the signature, and an ad-hoc signature changes on every build. Asks for the login keychain password once, so that signing never waits on a dialog afterwards. |
| `./scripts/build.sh [debug\|release]` | Compiles and assembles `build/Starkit.app`. |
| `./scripts/install.sh` | Builds, copies to `/Applications`, seeds `$STARKIT_HOME` (default `~/.starkit`) without clobbering edited **Scripts**, runs the first `gleam build`, turns **Start at Login** on, launches. Registering here rather than at first launch is deliberate: an install is when the whole promise was asked for, boot included, where an app that registered itself on every launch would overrule someone who had just turned it off. A **Script** that does not compile still installs and launches, reporting the error and exiting non-zero, because a menu bar app **Refusing** one **Script** is better than no app at all. |
| `Starkit registry` | Regenerates `$STARKIT_HOME/src/registry.gleam` (default `~/.starkit`) from `src/scripts/*.gleam`. Output is sorted and already `gleam format`-clean, and the file is left untouched when unchanged, so the mtime only moves when the contents do, which is what stops every **Script** looking **Stale**. C6 does this on every save; the verb is for `install.sh`, which needs a registry before its first build, and for getting the file back after deleting it. |
| `Starkit describe` | Asks the **Scripts** what they are through the same decoder the bar reads them with, refreshes `manifests.json`, and prints one line per **Script**. The contract between the two halves: `entry.gleam` writes the **Manifests** and nothing generates its spelling from `Manifest`'s, so a field renamed on one side and not the other fails here. It runs in CI and in `just test` for that reason, since every other test in the repo decodes a string a person typed. |
| `Starkit create <keyword>` | C11 from a terminal: writes `src/scripts/<keyword>.gleam` from the template if it is not there, then opens it, exactly what ↩ on the bar's `Create` row does. It exists because its absence shipped a crash. C11 was the one component this CLI could not reach, so its only line that touches a filesystem was never executed until someone pressed ↩, and it trapped on the first try. |
| `Starkit edit <keyword>` | Opens `src/scripts/<keyword>.gleam` in the `editor` named in `starkit.toml`, or in Zed when the file names none, which is what ⌥↩ (or ⌃O) on a selected **Script** does in the bar. **Refuses** when the file is not there instead of writing a template over the question. |
| `Starkit delete <keyword>` | Moves `src/scripts/<keyword>.gleam` and its `test/<keyword>_test.gleam` to the Trash, which is what ⌃D twice in the bar does. Here for the same reason `create` is, and because this is the one path that destroys something you wrote: it should not first execute because somebody pressed a key. |
| `Starkit run <keyword> [input]` | Runs one **Script** from a terminal, printing its **Effects** instead of performing them with `--dry-run`. Takes any **Keyword** a **Script** answers to, canonical or not, and says so on stderr when the two differ, but only spelled in full, where the bar also matches prefixes. This is the debugging path, and it is kept permanently. |
| `Starkit run <keyword> --bench[=N]` | The numbers behind [DESIGN.md](./DESIGN.md) §8, taken N times (default 20) on this machine: F4, F5, F6, and the resolve and `describe` that F9's launch is mostly made of, each reported as its first sample and then the median of the rest. **Performs no Effects**, since twenty iterations of `work` would otherwise open eighty applications. F1, F8 and F9 are not measurable from here and §8 says why. Point it at a scratch `$STARKIT_HOME` holding a **Script** that loops to measure F14's deadline. |
| `Starkit start-at-login [on\|off]` | Starting at login, from a terminal, which is what the menu bar item's **Start at Login** does. Always prints the state macOS reports *afterwards*, which can differ from what was asked for, and exits non-zero when it does. Run through the installed bundle: the registration belongs to the bundle the executable sits in. |
| `Starkit icon <directory.iconset>` | Draws the app icon, the bar's cream fruit on its periwinkle plate, as the ten PNGs `iconutil` packs into `Contents/Resources/Starkit.icns`. `build.sh` calls it on every build, so the icon Finder shows cannot drift from the mark in the bar: both are the same `Carambola` path. The fruit is filled here rather than outlined, because Finder's list view asks for 16 pixels and an outline is illegible at that size. |
| `swift test` | The pure Swift test suites. |
| `cd ~/.starkit && gleam test` | The **Script** test suites. |

## Project structure

```
starkit/                          # this repo — the Shelf, plus what it seeds
├── Package.swift                 # SwiftPM executable, no Xcode project
├── Resources/Info.plist          # LSUIElement: true — menu bar, no Dock icon; icon file for Finder
├── scripts/                      # the shell commands above
├── seed/                         # vendored into ~/.starkit by install.sh
│   ├── gleam.toml                #   Shelf-owned — always overwritten
│   ├── run.mjs                   #   Shelf-owned — always overwritten
│   ├── src/starkit.gleam         #   Shelf-owned — always overwritten
│   ├── src/entry.gleam           #   Shelf-owned — always overwritten
│   ├── src/scripts/*.gleam       #   yours — seeded once, never overwritten
│   └── test/starkit_test.gleam   #   Shelf-owned — the gleeunit runner; your suites sit beside it
├── Sources/Starkit/
│   ├── main.swift                # GUI, or `run <keyword>` when given arguments
│   ├── AppDelegate.swift         # wiring
│   ├── HotKey.swift              # C3  RegisterEventHotKey
│   ├── SummonPanel.swift         # C1  the NSPanel, built once at launch
│   ├── Bar.swift                 # C1  the SwiftUI view and its key handling
│   ├── Catalogue.swift           # C2  manifests.json, Keyword resolution
│   ├── Runner.swift              # C4  spawn bun per run, 5 s deadline, two pipes
│   ├── Builder.swift             # C5  gleam build, hashing what it built
│   ├── Effector.swift            # C7  perform the Effects
│   ├── ContextGatherer.swift     # C8  Running Apps
│   ├── LoginItem.swift           # C9  SMAppService — lift from cmd-tab verbatim
│   ├── MenuBarStatus.swift       # C10 normal / red
│   ├── Toolchain.swift           # C12 login-shell resolution
│   ├── Watcher.swift             # C6  FSEvents on src/, and the registry
│   └── Scaffolder.swift          # C11 write a Script, open Zed
├── Sources/StarkitCore/          # everything with tests: SwiftPM cannot link an executable
│   ├── Staleness.swift           # C5  the Stale rule — pure          into a test target, so
│   ├── Effect.swift              # C4  the Effect vocabulary and       the split is forced by
│   │                             #     reading a reply — pure          the tooling. It lands
│   ├── Keyword.swift             # C2  parsing — pure                  where it belongs anyway:
│   ├── Registry.swift            # C6  the generated module — pure     this design made the
│   ├── Scaffold.swift            # C11 the template — pure             risky decisions pure
│   ├── Manifest.swift            #     what a Script declares — pure
│   ├── Refusal.swift             #     Starkit declining, in its own
│   │                             #     voice
│   └── TerminalColour.swift      #     stripping ANSI from borrowed output
└── Tests/StarkitTests/
    ├── StalenessTests.swift
    ├── EffectTests.swift
    ├── KeywordTests.swift
    ├── RegistryTests.swift
    ├── ScaffoldTests.swift
    └── TerminalColourTests.swift
```

```
~/.starkit/                       # your Scripts, plus the vendored Shelf side
├── gleam.toml                    # name = "starkit", target = "javascript"
├── starkit.toml                  # optional: bun and gleam paths, and the editor ⌥↩ opens; absent by default
├── run.mjs                       # the shim the Shelf executes — see below
├── manifests.json                # generated after each successful build
├── built.json                    # what that build compiled, by hash — ADR 0002's isolation record
├── src/
│   ├── starkit.gleam             # the vendored Vocabulary — `import starkit`
│   ├── text.gleam                # vendored helpers a Script may call — not the Vocabulary
│   ├── entry.gleam               # answers `describe` and `run <name>`
│   ├── registry.gleam            # generated from src/scripts/
│   └── scripts/{work,personal,clean,youtube,link}.gleam
└── build/                        # Gleam's, measured at 2.4 MB
```

Only `src/scripts/` is yours; everything else is vendored from `seed/` and replaced on every
install, so the **Vocabulary** can be upgraded without asking you to merge it by hand.

The **Shelf** runs `bun run.mjs` instead of `gleam run`. Gleam's `entry.mjs` exports `main` without
calling it, and the file that does the calling is named `gleam@@private_main_v<version>.mjs`, which
is private and is renamed by every Gleam upgrade, and N7 rules out depending on that. `run.mjs` is
ours, so the only assumption left is that `entry.mjs` exports a function, and if that stops
being true the failure is an error at import. This is also why `entry.gleam` need not match the package name: nothing
resolves it as a package entry point.

`src/starkit.gleam` holds the **Vocabulary**, so a **Script** reads
`import starkit.{type Effect, Open, Paste}`. The entry point is `entry.gleam`, which the **Shelf**
invokes as a built `.mjs` directly, so its module name is free and need not match the package.

## Code style

Match `cmd-tab`, which is the house style for this kind of app:

- SwiftPM executable, `swiftLanguageMode(.v5)`, no Xcode project, no third-party dependencies.
- Doc comments explain **why**. `cmd-tab`'s `Config.swift` is the reference: every
  non-obvious default carries the reasoning that produced it. A comment that restates the code is
  not worth writing.
- One component per file, named after the component in [DESIGN.md](./DESIGN.md) §7.
- The **Vocabulary** appears verbatim in type and function names: a `Script`, an `Effect`, a
  `Keyword`. If code needs a word that `CONTEXT.md` does not define, either the word is wrong or
  the glossary is incomplete. Fix whichever it is instead of inventing a synonym locally.
- Gleam: standard `gleam format`. **Scripts** contain no `@external`, since zero FFI is a measured
  property of the design (N5).

## Testing strategy

Tests are concentrated where a bug is silent or irreversible, and there are none anywhere else. `cmd-tab` ships 1342
lines with no tests and that is the right call for framework-facing code; the difference here is
that this design made the risky decisions pure.

**Tested in Gleam, via `gleeunit`:**

- `clean`, for which apps it **Kills**, given a **Running Apps** list. This is the only destructive
  path in the system, and **Kill** never asks, so the tests are written before Clean runs for real.
- `youtube`, for ID extraction across all six URL shapes, plus a bare 11-character ID.
- `link`, for `h1` extraction, including the pages where the scan standing in for a DOM selector
  gives the wrong answer. Those cases are recorded as the known limit and left unfixed. It is a
  scan because Gleam's stdlib has no regexp, and a regexp would give the same wrong answers
  (T6.1).
- `text`, for the normalisation every note shares, tested once for both **Scripts** that paste one.

**Tested in Swift, via `swift test`:**

- `Staleness`, for source changed since the last successful build, source unchanged, a shared module
  changed, **Artefact** missing entirely. Plus the case that caught the mtime version out at T1.4: a
  source *touched* but not changed is **Current**.
- `Keyword`, for the first token splitting from **Input**; no match; a **Keyword** that is a prefix
  of another.
- `Effect`, for reading a reply from `entry.gleam`: every word of the **Effect** **Vocabulary**
  under the field names it gave them, in order; awkward text through the **Paste** path; a **Browse** spelled
  like an **Open**, which must be a **Refusal** rather than a URL called *Slack*; a **Refusal** the
  child wrote itself, including the non-zero exit that accompanies it; a **Script** that crashed,
  with and without stderr; and an **Effect** this Starkit does not know, which must be a loud
  **Refusal** naming the word instead of one the **Effector** silently skips.
- `TerminalColour`, for a real `gleam` diagnostic coming out readable, with its box-drawing kept.
- `Manifest`, for reading `manifests.json`, which is the one file that outlives the version of
  Starkit that wrote it: a cache written before `asks` existed still lists every **Script**, and an
  empty question is a question rather than the absence of one. A decode that throws here is a bar
  with no **Scripts** in it, which looks exactly like the machine F2 exists to keep working.

**Not tested:** HotKey, Effector, SummonPanel, Watcher, LoginItem, ContextGatherer, and C4's process
half: spawning `bun`, the deadline, draining two pipes. Each is a thin call into a framework, and a
mock would pass while the app was broken. Verified by running it: the deadline against a **Script**
that spins, F12 against one that `panic`s.

**Measured instead of tested:** every target in [DESIGN.md](./DESIGN.md) §8, by hand, against a
`--bench` flag on the debug CLI. Latency assertions in CI would be flaky and would not be trusted.
Four of the seven rows are the flag's; the other three are a keypress, a registration and a launch,
and §8 records where their numbers came from instead.

## Boundaries

**Always**

- Perform every **Effect** in the **Shelf**. A **Script** that needs a new capability gets a new
  **Effect**, never an escape hatch.
- Keep the **Vocabulary** in `CONTEXT.md` current in the same change that adds to it.
- Refuse a **Stale** **Script** and say which one and why. Never run source you cannot compile.
- Report a **Toolchain** or build failure in the menu bar the moment it is known, without
  waiting for a **Summon**.

**Ask first**

- Adding a word to the **Effect** or **Context** vocabulary. It is a design decision (N6), and
  two **Scripts** wanting the same one is coincidence; three is a signal.
- Anything requiring a permission beyond Accessibility. One grant is a property worth keeping.
- Adding a dependency to `gleam.toml`, or any Swift dependency at all.
- Anything that puts personal content in this repo. It is public now, and notarized releases go out
  under a Developer ID, so both decisions this line used to guard have been taken. **Scripts** live
  in `~/.starkit`, so this repo carries no personal app lists; keep it that way. Anything
  naming an employer, a client or a private hostname belongs in a **Script**, which is never
  committed to this repo.

**Never**

- Ship a preferences window, a theme, or per-**Script** configuration outside its **Manifest**.
- Add `@external` to a **Script**.
- Let a **Script** run another **Script**, or outlive the 5 s deadline.
- Overwrite a **Script** in `~/.starkit` during install.
- Make `Create "<keyword>"` the default selection in the bar, or put a selection on a list nobody has
  narrowed or arrived on. An empty field selects nothing, whatever sorts first.
- Delete a **Script** with one keystroke, or with `unlink`. It takes two presses and goes to the Trash, so a
  mistake is recoverable without Starkit having to hold an undo of its own.
- Delete a **Script**'s source and leave its test suite behind. `gleam build` typechecks `test/`, so
  that is a broken project 200 ms later (T9.4).

## Slices and acceptance criteria

### Slice 0: it builds, installs, and keeps its signature

- `setup-signing.sh` creates the certificate; running it twice is harmless.
- `install.sh` produces `/Applications/Starkit.app` with no Dock icon and a menu bar item.
- `install.sh` seeds `~/.starkit` on a machine that has never had it, and on a second run leaves
  an edited **Script** byte-identical.
- `codesign -dv` reports the same signing identity before and after a rebuild.

### Slice 1: the spine, without any UI

The seeded `work.gleam` opens nothing, because the repo carries no app lists, so the first two
criteria are met by filling in your own `~/.starkit/src/scripts/work.gleam`. The seed cannot meet
them, and that is the boundary on personal content working as intended.

- `Starkit run work` opens ghostty, Slack, Notion and Zen.
- `Starkit run work --dry-run` prints four `Open` **Effects** and opens nothing.
- Breaking `youtube.gleam` and running `Starkit run work` still works; running
  `Starkit run youtube` **Refuses** and prints the compile error. This is [ADR 0002](./docs/adr/0002-one-project-with-per-script-staleness.md) working.
- Deleting `bun` from the shell's `PATH` makes `Starkit run work` fail with a message naming
  the **Toolchain** instead of crashing.

### Slice 2: the bar

- ⌃⌘K **Summons** the bar in ≤ 50 ms; ⌃⌘K again **Dismisses** it, and so does Escape.
- A click outside the bar **Dismisses** it too, including while a **Script** is still running: the
  run finishes and performs its **Effects** either way, because it was asked for before the click.
- ⌘Tab away and the bar is gone when you look back. Leaving the application dismisses it, with or
  without a click. A **Script**'s own **Open** activating another application is *not* a
  **Dismissal**, which is why this is not `hidesOnDeactivate`: the bar stays through a run in
  flight, so the spinner survives an **Open**, and it stays once a run has left a sentence on
  screen, because a cold application reaching the front after the run settled must not take the
  sentence with it.
- Typing `wo` selects Work; ↩ runs it and the bar disappears.
- ⌃⌘K with nothing typed lists the whole **Catalogue** and selects none of it: ↩ there does nothing,
  because the first row is only whichever **Keyword** sorts first, and nobody chose it.
- ⌃N and ⌃P move the selection, as do ↓ and ↑. It stops at the first and last row instead of
  wrapping, and it never leaves the rows on screen: with more matches than the bar lists, the way
  past the last one is to type, so ↩ cannot run a **Script** whose name is not visible.
- With Script Kit running, ⌃⌘K reaches Script Kit and Starkit stays quiet. The chord is never
  taken from whoever else is listening for it. The red icon this criterion also asked for is
  **withdrawn**: measured at T2.1, macOS tells an application nothing about another one claiming
  the same chord, so there is no failure for C10 to report (`DESIGN.md` §4, F8).
- The first ⌃⌘K after launch is no slower than the tenth.

### Slice 3: Clean

- `gleam test` covers the **Kill** list before Clean is ever run for real.
- Clean **Kills** every regular app except the untouchable list, and Starkit survives.
- Clean gathers **Running Apps** in ≤ 5 ms, with no `osascript` process spawned, verifiable by
  watching for one.

### Slice 4: Youtube

- With a YouTube URL on the clipboard, ⌃⌘K, then `yt`, then ↩ twice pastes the markdown into the app that
  was frontmost before the bar appeared.
- The **Input** arrives **Seeded** and selected: typing replaces it without clearing first.
- With an empty clipboard the **Input** stage still arrives, empty, and a URL or a
  bare 11-character ID typed into it works the same way. The **Seed** is what the **Input** starts
  out *holding*, so there is nothing conditional about the stage itself.
- A clipboard holding something that is not a URL **Seeds** anyway, which is intended: it
  arrives selected, so replacing it costs no keystrokes. Deciding what looks like a YouTube URL is
  the **Script**'s job, and it is what **Notify** is for when the answer is no.
- Typing the **Input** on the **Keyword**'s own line (`youtube <url>`) runs on one ↩ and no stage
  appears, which is what ↩ did before the stage existed. The stage exists for the case where
  nothing was typed, which is also the case the **Seed** is for.
- Escape in the **Input** stage goes back to the **Keyword** stage with what was typed still there,
  and only **Dismisses** from the first stage. ↩ on the wrong **Script** costs one keystroke.
- After the paste, the clipboard holds the markdown, so ⌘V again repeats it.
- An unreachable network produces a **Notify** in the bar and no paste.
- A hung request is killed at 5 s, with a spinner until then.
- Rebuilding and reinstalling does not re-prompt for Accessibility.

### Slice 5: Link from url

- A URL with an `h1` pastes `[Title](url)` with smart quotes and dashes normalised.
- A non-`https` **Input** produces a **Notify** and no paste.

### Slice 6: authoring _(not MVP, but wanted the day you write a sixth Script)_

- A **Script** declaring `other_keywords: ["yt"]` is found by `yt` as well as by `youtube`, and a
  **Keyword** typed in full is never pushed below a shorthand.
- Typing a **Keyword** that matches nothing offers `Create "<keyword>"` without selecting it, so
  pressing ↩ on a typo does nothing. The row names the keys that take it: ↓ then ↩, or ⌥↩ from the
  field without selecting anything.
- Choosing it writes `src/scripts/<keyword>.gleam` with a compiling `pub fn script()` and opens it
  in Zed. All typing happens in the editor; the bar only scaffolds.
- Saving a **Script** in Zed regenerates the registry, rebuilds, and rewrites `manifests.json`
  within 500 ms, so the new **Keyword** works at the next **Summon** with nothing else run.
- Creating a file in Zed *without* going through the bar registers it identically.
- A save that does not compile turns the menu bar icon red within 500 ms, and the previously built
  **Scripts** keep working.
- ⌘V pastes into the bar's field, and ⌘C, ⌘X, ⌘A and ⌘Z work there too.
- ⌥↩ or ⌃O on a selected **Script** opens it in Zed and the bar goes away. On the offer to write one
  it scaffolds and opens instead, selected or not, which is the only key that acts on a row nothing
  has chosen.
- ⌃D on a selected **Script** asks before doing anything, naming the files it would move; ⌃D again
  moves them to the Trash and the **Keyword** leaves the list without anything else being run.
  Escape, typing, and moving the selection all take the question back down.

### Slice 7: boot

- Starkit is in the menu bar after a reboot with no login, and ⌃⌘K works within 3 s.
- Moving the bundle out of `/Applications` and back does not silently unregister it. The state
  shown in the menu is read from `SMAppService` and not from a cached value.

### Slice 8: a bundle nobody installed

A notarized download and a Homebrew cask both drop the `.app` and run nothing, where `install.sh`
did the seeding, the registry and the first build. So the app has to be able to set up a home it has
never seen, from content carried inside itself.

- `Starkit seed` vendors the **Shelf**-owned half of `$STARKIT_HOME` and seeds the half you write
  only where a file is absent, so an edited **Script** survives it. It is the same rule `install.sh`
  applies, and `install.sh` calls it rather than repeating it.
- A first launch with no `$STARKIT_HOME` at all reaches a working bar: seeded, registry written,
  **Scripts** built, and the menu bar item present while all of that happens.
- A first launch on a machine with no **Toolchain** shows red and names what is missing, and the
  menu bar item is still there.
- **Every** launch applies the rule, as every run of `install.sh` does, so an upgraded
  `starkit.gleam` reaches a home nobody ran a script against. A launch with nothing to do writes
  nothing and says nothing about it.
- A launch that upgrades a home names the files it replaced, leaves your **Scripts** alone, and asks
  `SMAppService` for nothing. Only the launch that found the home empty asks, because registering at
  every launch would overrule someone who had just turned Start at Login off (F9).
- The bundle carries `seed/` in `Contents/Resources`, and `codesign --verify --strict` still passes
  with it there.

## Out of scope

Dynamic pick-lists, a second key chord, notifications outside the bar, running a **Script** on a
schedule, and syncing `~/.starkit` between machines. Each is recorded with its revisit trigger in
[DESIGN.md](./DESIGN.md) §9 where a decision was actually taken.

Notarized distribution has left this list: `release.sh` signs with a Developer ID, submits, and
staples, and Slice 8 covers what that asks of the app.
