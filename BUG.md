# Project Bugs
<!-- format: bug 1 -->

## [x] Bug ZM-7DEG: README install address does not exist

**Status:** Fixed

**Reviewed:** 2026-12-23 f34edcf7 (gaps 0, Philip 0)

**System:** install instructions — `README.md` § Installation

**Description:** The dependency address in `README.md` line 24 names the GitHub account `mrphil`, which has no `zig-msdf` repository. Anyone who copies it cannot install the library. The address should be `https://github.com/PhilipLudington/zig-msdf/archive/refs/heads/main.tar.gz`. From scratchpad's mail of 2026-12-23, `2026-12-23-111339-scratchpad-readme-download-address`.

**Steps to reproduce:**
1. Copy the `.url` value from `README.md` § Installation.
2. Run `curl -sL -o /dev/null -w "%{http_code}\n" <that address>`.

**Expected:** 200, and the archive downloads. The `PhilipLudington` address returned 200 on 2026-12-23.

**Actual:** 404, checked again when this was filed on 2026-12-23.

**Verified by:** the steps to reproduce above — answer key: **Expected**

**Fix:** The `.url` value in `README.md:24` names the `PhilipLudington` account.

**Test:** none — the defect is an address in a document, and checking it needs the network. The steps to reproduce were run by hand on the new address.

---

## [x] Bug ZM-3DDJ: The library does not compile with Zig 0.16

**Status:** Fixed

**Reviewed:** 2026-12-23 855fac01 (gaps 3, Philip 0)

**System:** Zig version support — `src/truetype/parser.zig` `Font.fromFile`, and the tests, examples and debug tools `build.zig` compiles

**Description:** Zig 0.16 removed `std.fs.cwd` and `std.heap.GeneralPurposeAllocator`. `Font.fromFile` uses the first (`src/truetype/parser.zig:31`), so a project that depends on zig-msdf and calls it does not compile. `tests/reference_test.zig` uses the first too, and the examples and several debug tools use the second. `build.zig.zon` gives 0.14.0 as the minimum version and no upper limit. Found while building Bug ZM-7DEG.

**Steps to reproduce:**
1. With Zig 0.16.0, run `zig build test` in the repo.

**Expected:** The tests compile and pass, as they do with Zig 0.15.2 (checked 2026-12-23).

**Actual:** `src/truetype/parser.zig:31:32: error: root source file struct 'fs' has no member named 'cwd'`; 4 build steps fail.

**Signature:** `Font.fromFile(allocator, path)` keeps its two arguments on every Zig version (rule: DESIGN.md § Core Types).

**Zig versions:** 0.14.0 through 0.16.0, so `minimum_zig_version` stays 0.14.0 (Philip, 2026-12-23). Before the fix the library did not compile with 0.14 either: `src/truetype/glyf.zig` called `std.ArrayList` in the form Zig 0.15 introduced. Tested: 0.14.0, 0.14.1, 0.15.2 and 0.16.0.

**Examples and debug tools:** in scope, as **System** says: every example and debug tool source that is in the repo compiles with each tested version. The 21 missing ones are Bug ZM-3PBQ. That bug also breaks plain `zig build`, so each source is compiled on its own against the `msdf` module (code: build.zig:29).

**Verified by:** the steps to reproduce above, on each tested version, and each existing example and debug tool source compiled on its own with each — answer key: **Expected**, and the Zig compiler for the sources `zig build test` leaves out

**Fix:** File access and program start-up go through `src/zig_compat.zig`, which holds the version checks. `Font.fromFile` (`src/truetype/parser.zig:31`) reads through it, no further than the file's size, and refuses a path that is not a regular file. Lists start from `.empty`, and `SfntVersion.fromU32` no longer uses the removed `std.meta.intToEnum`.

**Test:** `tests/integration_test.zig`, "Font.fromFile loads every byte of the file", "Font.fromFile reports a missing file" and "Font.fromFile refuses a file that never ends"

---

## [ ] Bug ZM-3PBQ: Plain `zig build` fails on 21 missing files

**Status:** Open

**System:** debug tool build steps — `build.zig`

**Description:** `build.zig` builds debug tools from 21 files in `tests/` that are not in the repo or anywhere in its history, `tests/compare_msdf.zig`, `tests/debug_pixel.zig` and `tests/render_msdf.zig` among them. The debug tools that are in the repo live in `tools/`. `CLAUDE.md` § Build Commands gives `zig build` as the way to build the library and examples. `zig build test` and a project that depends on the library are not affected. Found while building Bug ZM-7DEG.

**Steps to reproduce:**
1. With Zig 0.15.2, run `zig build` in a fresh clone.

**Expected:** The build succeeds.

**Actual:** It fails with 21 errors of the form `failed to check cache: 'tests/debug_pixel.zig' file_hash FileNotFound`.

**Verified by:** the steps to reproduce above — answer key: **Expected**

---

## [ ] Bug ZM-HZWT: A glyph that includes itself crashes the program

**Status:** Open

**System:** TrueType glyph reading — `src/truetype/glyf.zig` `parseGlyph`, `parseSimpleGlyph`, `buildShape`, `parseCompoundGlyph`

**Description:** A compound glyph is built from other glyphs. `parseCompoundGlyph` reads each part by calling `parseGlyph` again (`src/truetype/glyf.zig:548`), with no limit on how deep that goes. In a malformed font, a glyph that names itself as a part, directly or through another glyph, recurses until the stack runs out.

**Steps to reproduce:**
1. Set `data` to the 20 bytes `{ 0, 0, 0, 8, 0xFF, 0xFF } ++ { 0 } ** 14`: a glyph 0 whose only part is glyph 0.
2. Call `msdf.glyf.parseGlyph(allocator, &data, 0, 4, 0, 1, false)`.

**Expected:** The call returns an error. A compound glyph with a valid set of parts still loads.

**Actual:** Segmentation fault, with `parseGlyph` and `parseCompoundGlyph` calling each other (Zig 0.16.0, debug build).

**Verified by:** the steps to reproduce above — answer key: **Expected**

**Found by:** /qa-review on fix/bug-zm-3ddj-zig-0-16, 2026-12-23 — security-checker; reproduced with a probe. Older than that branch. Philip asked for it to be filed.

---

## [x] Bug ZM-VBBC: Outline end points in the wrong order read outside the point list

**Status:** Fixed

**Reviewed:** 2026-12-23 93087807 (gaps 3, Philip 0)

**System:** TrueType glyph reading — `src/truetype/glyf.zig` `parseGlyph`, `parseSimpleGlyph`, `buildShape`, `parseCompoundGlyph`

**Description:** A simple glyph lists the last point of each of its outlines, and each number must be larger than the one before. `parseSimpleGlyph` sizes the point list from the final number only, and `buildShape` slices the list by every number without checking the order (`src/truetype/glyf.zig:298`). In a malformed font, an earlier number larger than the final one slices past the end of the list. Builds without safety checks, such as ReleaseFast, read memory outside it.

**Steps to reproduce:**
1. Set `data` to the 22 bytes `{ 0, 0, 0, 9, 0, 2 } ++ { 0 } ** 8 ++ { 0, 5, 0, 0, 0, 0, 0x31, 0 }`: a glyph with two outlines that end at points 5 and 0.
2. Call `msdf.glyf.parseGlyph(allocator, &data, 0, 4, 0, 1, false)`.

**Expected:** The call returns an error.

**Actual:** `panic: index out of bounds: index 6, len 1` at `src/truetype/glyf.zig:298` (Zig 0.16.0, debug build).

**Equal end points:** two equal numbers in a row are refused too, since each must be larger than the one before (rule: this entry § Description, and the OpenType `glyf` specification, `endPtsOfContours`: "in increasing numeric order"). Today such a glyph loads with an empty outline. None of the 1,032,003 simple glyphs in the TrueType fonts installed on this Mac has equal or decreasing end points (scanned 2026-12-23).

**Error returned:** `InvalidFontData`, as for a bad point count in the same function (builder's choice).

**Where the check goes:** `parseSimpleGlyph`, as it reads the end points and before the point list is sized (builder's choice).

**Verified by:** the steps to reproduce above — answer key: **Expected**

**Found by:** /qa-review on fix/bug-zm-3ddj-zig-0-16, 2026-12-23 — security-checker; reproduced with a probe. The ReleaseFast read is from reading the code, not run. Older than that branch. Philip asked for it to be filed.

**Fix:** `parseSimpleGlyph` (`src/truetype/glyf.zig:169`) returns `InvalidFontData` when an end point is not larger than the one before it. The point list is sized from the final end point, so every accepted end point is inside it.

**Test:** `tests/integration_test.zig`, "parseGlyph refuses an outline end point above the final one", "parseGlyph refuses an outline end point below the one before it", "parseGlyph refuses two equal outline end points" and "parseGlyph loads outlines whose end points each rise by one"

---

## [ ] Bug ZM-DYNY: A table position too large to add up crashes the program

**Status:** Open

**System:** font table lookup — `src/truetype/parser.zig` `Font.getTableData`

**Description:** `Font.getTableData` adds a table's position and length as 32-bit numbers before it checks them against the file's size (`src/truetype/parser.zig:81`). In a malformed font whose position and length add up to more than 32 bits hold, the addition overflows.

**Steps to reproduce:**
1. Load a 28-byte font with `Font.fromMemory`: `{ 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0 } ++ "head" ++ { 0, 0, 0, 0, 0xFF, 0xFF, 0xFF, 0xFF, 0, 0, 1, 0 }`. It has one table, `head`, at position 0xFFFFFFFF with length 256.
2. Call `font.getTableData("head")`.

**Expected:** The call returns null, as it does for any other table that does not fit in the file.

**Actual:** `panic: integer overflow` at `src/truetype/parser.zig:81` (Zig 0.16.0, debug build).

**Verified by:** the steps to reproduce above — answer key: **Expected**

**Found by:** /qa-review on fix/bug-zm-3ddj-zig-0-16, 2026-12-23 — code-reviewer; reproduced with a probe. Older than that branch. Philip asked for it to be filed.
