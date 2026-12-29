---
status: superseded
---

# Borrow the bar on Linux

Superseded on 2026-12-29, before any of it was built. With only `link` and `youtube` wanted on Pond,
the **Shelf** there borrows no bar at all: niri bindings run a **Keyword** directly and a sh **Shelf**
performs the **Effects**. See `DESIGN.md` §12. Kept as the starting point if a bar is ever wanted.

On Pond, a niri desktop, the **Shelf** draws no window of its own. niri owns the chord and runs
`starkit summon`, which pokes the resident **Shelf**. The **Shelf** then runs fuzzel and talks to it
only through the dmenu contract: **Keywords** go in as lines on stdin, the choice comes back on
stdout, and the key that ended it comes back as the exit code (10 from `custom-1` for ⌥↩,
11 from `custom-2` for ⌃D). On macOS the **Shelf** keeps its own bar. The **Shelf** is still the
boundary with the machine on both, which is how `CONTEXT.md` now defines it.

The reason is N5 and N6 applied to the **Shelf**'s own code: one UI codebase rather than two. Swift
has no GTK bindings worth depending on, so an own bar would mean a second language as well as a
second window.

## Considered options

### An own GTK layer-shell bar

It would match the macOS bar key for key, and was rejected for the second codebase alone.

### walker or anyrun, through a plugin

Either is a richer bar than fuzzel. Rejected because it ties Starkit to one launcher's plugin API,
while the dmenu contract is spoken by fuzzel, tofi, rofi-wayland and bemenu alike. With dmenu,
changing bars is one line of `starkit.toml`, and only the `custom-N` keys are fuzzel's own.

## Consequences

- The bar's ergonomics differ between the two machines, and the **Scripts** do not (`DESIGN.md` §12,
  R4). A **Seed** arrives pre-filled but not selected. F16 needs a confirmation prompt. F18's rule
  that a **Keyword** typed in full always wins depends on fuzzel's ranking.
- **Input**, F11 and **Seed** all rely on fuzzel printing the raw query when ↩ matches nothing.
  That was unverified when this was decided and is budget row 1. If it fails, the fallback is a
  final "run as typed" line, which costs one ↓.
- The **Shelf** cannot see niri's bindings, so an unbound chord fails silently unless P1 checks
  niri's config (R3).
- An own bar is reconsidered under one condition: F1 misses its 50 ms with both fuzzel and tofi
  (R2). Wanting parity with macOS is not that condition.
