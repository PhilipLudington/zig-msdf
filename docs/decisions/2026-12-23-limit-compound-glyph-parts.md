# A glyph built from other glyphs has a limit on its total parts (2026-12-23)

**Decided by:** Philip, 2026-12-23 · **Status:** Decided
**Led to:** Bug ZM-HZWT

## What prompted it

A compound glyph is a glyph built from other glyphs. Bug ZM-HZWT covers one that includes
itself, which crashes the program. The review of Bug ZM-VBBC found a related problem the
entry did not cover. A deliberately crafted font under 1 KB can chain glyphs so that each one
includes the one before it twice. No glyph includes itself, but the work doubles at every
step. It took 45 ms at 22 steps, so 40 steps would take hours.

## What we weighed

- **Fix only self-inclusion** — a smaller change, but a crafted font could still hang the
  program.
- **Fix both together** — both faults come from the same unlimited reading of parts, so one
  fix covers them. Chosen.

## What we decided, and why

Philip was asked whether the fix should cover both, and answered "Cover both". The fix for
Bug ZM-HZWT also limits the total number of parts a glyph may have. A font over the limit
gets an error. A check for self-inclusion alone would not stop the chain.

## What it does not settle

The limit's value. It must be high enough that glyphs in real fonts still load.
