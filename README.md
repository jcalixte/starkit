<!-- Drawn by `Starkit icon`, from the same path the bar's mark uses. Regenerate it rather than edit
it: `Starkit icon <dir>.iconset` writes every size, and this is the 256 px one. -->
<p align="center">
  <img src="./docs/starkit.png" alt="Starkit" width="128" height="128">
</p>

# Starkit

[![CI](https://github.com/jcalixte/starkit/actions/workflows/ci.yml/badge.svg)](https://github.com/jcalixte/starkit/actions/workflows/ci.yml)

I really like [Script Kit](https://www.scriptkit.com), but I wanted faster, with less features and being able to learn [Gleam](https://gleam.run). Introducing **Starkit** a desktop bar for running your own Gleam scripts. ⌃⌘K summons it.

The guide and reference for writing Scripts are on [starkit.app](https://starkit.app).

Scripts live in `~/.starkit`.

## What a Script is

A **Script** is one Gleam module in `~/.starkit/src/scripts/`. It turns an **Input** and a
**Context** into a list of **Effects**.

Six are seeded on install:

| Keyword | Does |
| ------- | ---- |
| `link` | Reads a URL's `h1` and pastes `[Title](url)` |
| `youtube`, `yt` | Turns a YouTube link into the note a video gets written down as |
| `clean` | Kills every running application except the ones on your keep list |
| `monitor`, `mon` | Seats the second screen where it physically stands: `monitor left` |
| `work` | Opens your working day. **Ships empty, so fill it in yourself** |
| `personal` | The same, for everything else |

## Requirements

On macOS:

- macOS 14 or later
- `gleam` and `bun` on your `PATH`
- Xcode Command Line Tools (`xcode-select --install`), only to build it yourself
- `just` and `gh`, only to cut a release

On Linux, a Wayland desktop. Starkit is built for niri, though any compositor that can bind a key to
a command works:

- `gleam`, `bun` and `jq`
- `wl-clipboard`, `wtype`, `libnotify` and `glib2` (for `gio`)

## Install

### macOS

From the tap, which installs a notarized build and needs nothing else run:

```sh
brew install --cask jcalixte/tap/starkit
```

Or [download the zip](https://github.com/jcalixte/starkit/releases/latest) and drag it to
`/Applications`. Either way the app sets `~/.starkit` up the first time it launches: it seeds the
**Scripts**, builds them, and turns on Start at Login.

### Linux

Linux has no bar. Each **Script** gets a key of its own in your compositor, and the **Script** takes
whatever is on the clipboard as its **Input**. Only `link`, `youtube` and `personal` run there for
now, because the Linux **Shelf** performs **Paste**, **Notify** and **Open** but none of the other
**Effects** ([DESIGN.md §12](./DESIGN.md)). On Linux, `Open` names an application by its desktop
entry, `firefox` or `Firefox` alike, and focuses a window niri already has instead of starting a
second one.

```sh
curl -fsSL https://git.apoena.dev/api/v1/repos/julien/starkit/raw/scripts/install-pond.sh | bash
```

It downloads Starkit into a temporary directory, seeds `~/.starkit`, builds the **Scripts** and puts
`starkit` in `~/.local/bin`. It then writes `~/.config/niri/starkit.kdl`, which binds `youtube` to
Super+Alt+Y, `link` to Super+Alt+L and `personal` to Super+Alt+P, and adds one `include` line for it at the top of
`config.kdl`, after saving the old file as `config.kdl.before-starkit`. That needs niri 25.11 or
later. A key you bind yourself in `config.kdl` wins over Starkit's, and the installer says so when
one does. If niri rejects the result, both files are put back. From a clone,
`./scripts/install-pond.sh` does the same without the download.

To update, run `starkit update`. It runs the same installer again, which replaces Starkit's own files,
rewrites `starkit.kdl`, and leaves your **Scripts** and the rest of your niri config as they are.

To use one, copy a URL, put the cursor where the note should go, and press the key. Failures show up
as notifications that expire on their own. To try a **Script** from a terminal first, add
`--dry-run`: it prints the **Effects** instead of performing them.

## First launch on macOS

Starkit lives in the menu bar, and the icon turns red when something is wrong.

Accessibility is needed only to synthesise ⌘V, so it is requested the first time a Script uses
`Paste`. Grant it under System Settings > Privacy & Security > Accessibility > Starkit.

If Starkit is ticked there and asks anyway, the grant belongs to an earlier copy you signed
yourself, whose signature this build no longer has. Ticking the box again writes the answer without
replacing the requirement it is stored against, so reset it instead and grant it at the next prompt:

```sh
tccutil reset Accessibility dev.apoena.starkit
```

Start at Login is turned on once by the app itself on a first launch and can be toggled from the
menu afterwards.

## Using it

⌃⌘K, type a keyword, press ↩.

| Key | Does |
| --- | ---- |
| ↩ | Runs the selected Script, or creates one when nothing matches |
| ⌥↩ or ⌃O | Opens the selected Script in your editor, or writes the one nothing matched. Zed unless `~/.starkit/starkit.toml` says `editor = "Your Editor"` |
| ⌃D, then ⌃D again | Moves a Script and its test to the Trash, naming the files first |
| Escape or ⌃⌘K | Dismisses the bar. A Script already running still finishes and performs its Effects |

From a terminal, where only exact keywords resolve and `Starkit run c` will not reach `clean`:

```sh
Starkit run youtube "https://youtu.be/…"
Starkit run clean --dry-run    # prints the Effects, performs none
```

## By design

Limits, all of them deliberate:

- The chord is ⌃⌘K and cannot be changed. It races Script Kit, Raycast and Alfred, and the loser
  registers nothing without saying so. Quit the other one.
- There is no preferences window, no theming, and no per-Script configuration outside its own
  manifest.
- Effects go out and nothing comes back, so no Script can stop and offer you a list to choose
  from. `clean` kills its whole list or none of it.
- A Script cannot run another Script, use `@external`, or outlive a 5 s deadline.

<!-- docs:start -->
## Documentation

| Document | What it holds |
| -------- | ------------- |
| [seed/SCRIPTING.md](./seed/SCRIPTING.md) | What a **Script** may do and may not, the **Effects**, and the save-to-**Keyword** loop. Vendored to `~/.starkit/SCRIPTING.md`, beside the **Scripts** it describes |
| [tasks/todo.md](./tasks/todo.md) | The ordered task list, with checkpoints |
| [tasks/plan.md](./tasks/plan.md) | Dependency graph, verification per task, and what would change the plan |
| [SPEC.md](./SPEC.md) | Build order, acceptance criteria, commands, and boundaries |
| [DESIGN.md](./DESIGN.md) | Needs, measurable functions, and the trade-offs taken |
| [docs/houses/house-1-needs-functions.md](./docs/houses/house-1-needs-functions.md) | The whole design on one page: what Starkit is for, what it must do to deliver that, and where the engineering weight lands. It is the first of four cascaded houses, each one's weights derived from the one above; the other three carry them down into **Components**, the commands that build them, and the gates that catch a regression |
| [CONTEXT.md](./CONTEXT.md) | The ubiquitous language: **Shelf**, **Script**, **Input**, **Context**, **Effect**, and the closed vocabularies of each |
| [docs/adr/0001-compile-gleam-to-javascript.md](./docs/adr/0001-compile-gleam-to-javascript.md) | Why **Scripts** target JavaScript rather than Erlang |
| [docs/adr/0002-one-project-with-per-script-staleness.md](./docs/adr/0002-one-project-with-per-script-staleness.md) | Why one project, and how a broken **Script** avoids taking the others down |
| [docs/adr/0003-run-artefacts-on-bun.md](./docs/adr/0003-run-artefacts-on-bun.md) | Why **Artefacts** run on bun, and why the node fallback was rejected |
| [docs/adr/0004-borrow-the-bar-on-linux.md](./docs/adr/0004-borrow-the-bar-on-linux.md) | The fuzzel bar once planned for Linux, superseded by the bar-less Pond **Shelf** in `DESIGN.md` §12 |

`SPEC.md`, `DESIGN.md`, `CONTEXT.md` and `tasks/` are the author's own working record, kept current
because the project is built from them. `SCRIPTING.md` is the one written for you.
<!-- docs:end -->

## Licence

MIT. The full text is in [LICENSE](./LICENSE).
