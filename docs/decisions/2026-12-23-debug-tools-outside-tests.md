# Debug programs live in tools/, not tests/ (2026-12-23)

**Decided by:** Philip, 2026-12-23 · **Status:** Decided
**Led to:** Bug ZM-3DDJ's branch

## What prompted it

While fixing Bug ZM-3DDJ (the library did not compile with Zig 0.16), the fix also needed a
one-line change in a debug program, `tests/debug_inner_contour.zig`. During a bug fix, files
under `tests/` are locked so that a fix cannot bend the test that proves it. The lock goes by
folder, so it also held a file that proves nothing. Philip was asked to lift the lock early.
He asked instead whether the folders could be reorganized so this does not happen again.

The same fix showed that the library did not compile with Zig 0.14, although `build.zig.zon`
names 0.14.0 as the minimum. Philip asked for that to be fixed or, if it could not be, for
the documents to say so.

## What we weighed

- **Lift the lock each time** — nothing moves, but every fix that touches a debug program
  stops on the same question, and the lock means less each time it is lifted.
- **Move the debug programs out of `tests/`** — one move, and the lock then covers only files
  that check something. Chosen.
- **Raise the minimum to Zig 0.15** — not needed. Zig 0.14 took two changed lines in
  `src/truetype/glyf.zig` and no extra version checks.

## What we decided, and why

A file belongs in `tests/` when it checks a result and can fail. A program that prints or
draws something for a person to look at belongs in `tools/`, even when it is written as a Zig
`test` block. Seventeen files moved. `tests/dejavu_test.zig` stayed: it has its own build step,
but it fails when the quality of a glyph drops below a set level.

The minimum stays Zig 0.14.0. The tests pass with 0.14.0, 0.14.1, 0.15.2 and 0.16.0. Zig 0.14
cannot link programs for macOS 27, so on that system the 0.14 runs were built for macOS 15.

## What it does not settle

`build.zig` still names 21 debug programs that are not in the repo. That is Bug ZM-3PBQ.
