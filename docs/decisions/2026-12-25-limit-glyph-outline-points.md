# A glyph has a limit on its total outline points (2026-12-25)

**Decided by:** Philip, 2026-12-25 · **Status:** Decided
**Follows:** 2026-12-23-limit-compound-glyph-parts.md
**Led to:** Bug ZM-TJ4K

## What prompted it

A compound glyph is a glyph built from other glyphs. The fix for Bug ZM-HZWT limits how many
parts one may have, but not how big each part is. The review of that fix found that a
deliberately crafted font of 2,078 bytes can name one very large glyph 256 times. Loading
that glyph took 1.34 GB of memory. The problem is older than that fix.

## What we weighed

- **Leave it** — fine for a program that only loads fonts it trusts. The finding would have
  stayed in the review's report.
- **Limit a glyph's total outline points** — a font over the limit gets an error. Chosen.

## What we decided, and why

Philip was asked whether the library should guard against it, and answered "Yes, file and fix
it". The recommendation he accepted was a limit on a glyph's total outline points, set well
above what real fonts use, with an error for a font over the limit.

## What it does not settle

The limit's value. It must be well above what glyphs in real fonts use.
