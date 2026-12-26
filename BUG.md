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

## [x] Bug ZM-HZWT: A glyph that includes itself crashes the program

**Status:** Fixed

**Reviewed:** 2026-12-23 f7400db6 (gaps 5, Philip 0)

**System:** TrueType glyph reading — `src/truetype/glyf.zig` `parseGlyph`, `parseSimpleGlyph`, `buildShape`, `parseCompoundGlyph`

**Description:** A compound glyph is built from other glyphs. `parseCompoundGlyph` reads each part by calling `parseGlyph` again (`src/truetype/glyf.zig:551`), with no limit on how deep that goes or on how many parts are read in all. In a malformed font, a glyph that names itself as a part, directly or through another glyph, recurses until the stack runs out. A chain of glyphs that each name the one before twice doubles the work at every step, and the call hangs.

**Steps to reproduce:**
1. Set `data` to the 20 bytes `{ 0, 0, 0, 8, 0xFF, 0xFF } ++ { 0 } ** 14`: a glyph 0 whose only part is glyph 0.
2. Call `msdf.glyf.parseGlyph(allocator, &data, 0, 4, 0, 1, false)`.
3. For the doubling chain, set `data` to 964 bytes. Bytes 0 to 83 are 42 big-endian 16-bit numbers: the first is 0, and number k + 1 is 11 × k for k = 0 to 40. From byte 84, write glyphs k = 1 to 40, 22 bytes each: `FF FF`, eight zero bytes, `00 22 00 (k-1) 00 00`, `00 02 00 (k-1) 00 00`. Glyph 0 is empty.
4. Call `msdf.glyf.parseGlyph(allocator, &data, 0, 84, 40, 41, false)`.

**Expected:** Both calls return an error, the second one promptly. A compound glyph with a valid set of parts still loads.

**Actual:** The first call: segmentation fault, with `parseGlyph` and `parseCompoundGlyph` calling each other (Zig 0.16.0, debug build). The second call does not return in practical time: the work doubles with every glyph in the chain. Asking for glyph 20 took 11 ms and glyph 22 took 45 ms (Zig 0.16.0, ReleaseFast), so glyph 40 would take hours.

**Scope:** the fix covers both a glyph that includes itself and the doubling chain, by also limiting the total number of parts a glyph may have (Philip, 2026-12-23, `docs/decisions/2026-12-23-limit-compound-glyph-parts.md`). A check for self-inclusion alone, or a depth limit alone, does not stop a few levels with many parts each.

**What counts:** every part read at every level, so a glyph used twice counts twice and an empty part counts (rule: this entry § Description, "how many parts are read in all", and the chain above, which has only 41 distinct glyphs and an empty base).

**Limit:** 256 parts for one glyph; part 257 is refused (builder's choice, which the decision record leaves open). The largest total in 917,195 compound glyphs in the fonts on this Mac is 52, and the deepest nesting is 4 levels (scanned 2026-12-23). A limit taken from the font's own `maxp` table was not used, since a crafted font can misstate it.

**Size of each part:** not limited here; the fix limits the number of parts only (rule: `docs/decisions/2026-12-23-limit-compound-glyph-parts.md` § What we decided, and why).

**Error returned:** `InvalidFontData`, as for out-of-order end points in the same file (builder's choice).

**Nesting limit:** parts may be nested 16 levels deep; level 17 is refused with the same error (builder's choice, 2026-12-25; it replaces "one check, not two"). The total alone does not end the crash on a small stack: with it, a glyph that includes itself still recurses 256 levels, which overflowed a 768 KB stack in a debug build and a 128 KB stack in ReleaseSafe and ReleaseFast (Zig 0.16.0, aarch64 macOS). macOS gives a thread 512 KB by default. There is still no separate check for self-inclusion.

**Verified by:** the steps to reproduce above — answer key: **Expected**

**Found by:** /qa-review on fix/bug-zm-3ddj-zig-0-16, 2026-12-23 — security-checker; reproduced with a probe. Older than that branch. Philip asked for it to be filed.

**Fix:** `parseCompoundGlyph` (`src/truetype/glyf.zig:496`) returns `InvalidFontData` before it reads part 257 of one glyph, counted at every level, or a part nested 17 levels deep. `parseGlyph` starts both counts, and `parseGlyphPart` carries them down.

**Test:** `tests/integration_test.zig`, "parseGlyph refuses a glyph that includes itself", "… includes itself through another glyph", "… includes itself on a small thread stack", "parseGlyph refuses a chain of glyphs that doubles past the part limit", "parseGlyph refuses a glyph with one part more than the limit" and "parseGlyph refuses parts nested one level deeper than the limit"; "parseGlyph loads a glyph with as many parts as the limit", "parseGlyph loads parts nested as deep as the limit" and "parseGlyph loads a glyph built from other built glyphs" for what must still load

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

---

## [ ] Bug ZM-4ZR8: Glyph coordinates too large to add up crash the program

**Status:** Open

**System:** TrueType coordinate arithmetic — `src/truetype/glyf.zig` `parseSimpleGlyph`, `buildContour`

**Description:** A simple glyph stores each point as a distance from the one before. `parseSimpleGlyph` adds those distances up as 16-bit numbers with no check (`src/truetype/glyf.zig:234` for x, and the same for y). `buildContour` also adds two points' coordinates as 16-bit numbers to find a midpoint, when an outline has no on-curve point (`src/truetype/glyf.zig:348`). In a malformed font, either sum overflows. The midpoint can overflow even when both points are in range.

**Steps to reproduce:**
1. Set `data` to the 24 bytes `{ 0, 0, 0, 10, 0, 1 } ++ { 0 } ** 8 ++ { 0, 1, 0, 0, 0x21, 0x21, 0x7F, 0xFF, 0, 1 }`: two points whose x distances are 32767 and 1.
2. Call `msdf.glyf.parseGlyph(allocator, &data, 0, 4, 0, 1, false)`.
3. Do the same with the 22 bytes `{ 0, 0, 0, 9, 0, 1 } ++ { 0 } ** 8 ++ { 0, 1, 0, 0, 0x20, 0x30, 0x7F, 0xFF }`: two off-curve points, both at x 32767.

**Expected:** The first call returns an error. The second loads the glyph, since both of its points are in range.

**Actual:** `panic: integer overflow` at `src/truetype/glyf.zig:234` for the first and at `src/truetype/glyf.zig:348` for the second (Zig 0.16.0, debug build).

**Verified by:** the steps to reproduce above — answer key: **Expected**

**Found by:** the build of Bug ZM-VBBC, 2026-12-23; reproduced with a probe. Older than that branch.

---

## [ ] Bug ZM-TMMN: Running out of memory while building a glyph crashes the program

**Status:** Open

**System:** TrueType shape building — `src/truetype/glyf.zig` `buildShape`

**Description:** `buildShape` allocates its list of outlines, then fills it one outline at a time. When building one of them fails, the cleanup frees every entry in the list, including those not filled in yet (`src/truetype/glyf.zig:293`).

**Steps to reproduce:**
1. Set `data` to the 22 bytes `{ 0, 0, 0, 9, 0, 2 } ++ { 0 } ** 8 ++ { 0, 0, 0, 1, 0, 0, 0x31, 0x31 }`: a valid glyph with two outlines of one point each.
2. Call `msdf.glyf.parseGlyph(allocator, &data, 0, 4, 0, 1, false)` with a `std.testing.FailingAllocator` whose `fail_index` is 6.

**Expected:** The call returns `error.OutOfMemory` and leaks nothing.

**Actual:** Segmentation fault in `buildShape`'s cleanup (Zig 0.16.0, debug build).

**Verified by:** the steps to reproduce above — answer key: **Expected**

**Found by:** the build of Bug ZM-VBBC, 2026-12-23; reproduced with a probe. Older than that branch.

---

## [ ] Bug ZM-TZBU: `zig build test` skips the font reading unit tests

**Status:** Open

**System:** test build steps — `build.zig` `lib_tests`, `src/msdf.zig`

**Description:** `CLAUDE.md` says `zig build test` runs all tests. It never runs the 62 unit tests inside `src/truetype/` and `src/cff/`, so a change that breaks one of them still passes. `lib_tests` starts from `src/msdf.zig`, and no test there refers to those files. The unit tests in `src/generator/` do run.

**Steps to reproduce:**
1. Run `zig test --dep zig_compat -Mroot=src/msdf.zig -Mzig_compat=src/zig_compat.zig`, which is what `lib_tests` runs.
2. Look for a test whose name starts with `truetype` or `cff`.

**Expected:** The unit tests in `src/truetype/` and `src/cff/` are listed and pass.

**Actual:** 80 tests run, all from `src/generator/` and `src/msdf.zig`. The missing ones pass when run from a test file that imports them (Zig 0.16.0).

**Verified by:** the steps to reproduce above — answer key: **Expected**

**Found by:** the build of Bug ZM-HZWT, 2026-12-25. Older than that branch.

---

## [x] Bug ZM-TJ4K: A tiny crafted font makes one glyph use 1.3 GB of memory

**Status:** Fixed

**Reviewed:** 2026-12-25 9052c72f (gaps 4, Philip 0)

**System:** TrueType glyph reading — `src/truetype/glyf.zig` `parseGlyph`, `parseSimpleGlyph`, `buildShape`, `parseCompoundGlyph`

**Description:** A compound glyph is built from other glyphs. `parseCompoundGlyph` allows 256 parts for one glyph, but nothing limits how many outline points those parts add up to. A simple glyph may have 65,536 points, and repeated flags store them in about 500 bytes. In a crafted font, a glyph that names such a glyph 256 times loads 16,777,216 edges.

**Steps to reproduce:**
1. Set `data` to 2,078 zero bytes, then write these big-endian 16-bit numbers and bytes. Glyph offsets: 263 at byte 2 and 1036 at byte 4. Glyph 0, from byte 6: 1 at byte 6, `0xFFFF` at byte 16, and the byte pair `39 FF` 256 times from byte 20. Glyph 1, from byte 532: `0xFFFF` at byte 532, then 256 parts of 6 bytes each from byte 542, each starting with `0x0022`, the last with `0x0002`.
2. Call `msdf.glyf.parseGlyph(allocator, &data, 0, 6, 1, 2, false)`.

**Expected:** The call returns an error without using memory in proportion to all 256 parts. Glyphs in real fonts still load.

**Actual:** The call succeeds with 16,777,216 edges, and the returned shape holds 1,342,185,472 bytes (Zig 0.16.0, ReleaseFast).

**Scope:** the fix limits a glyph's total outline points, counted over all its parts, set well above what real fonts use. A font over the limit gets an error (Philip, 2026-12-25, `docs/decisions/2026-12-25-limit-glyph-outline-points.md`). The value is the builder's choice, from a scan of real fonts.

**Limit:** 65,536 points for one glyph; a part that would take the total past it is refused before its points are read (builder's choice, which the decision record leaves open). The largest total in the 3,639,187 glyphs of 1,908 TrueType font files on this Mac is 5,522 points for a glyph without parts and 4,970 for one built from parts (scanned 2026-12-25).

**A glyph without parts:** the same limit applies and never refuses one, since its last end point is a 16-bit number and so it has at most 65,536 points (code: `src/truetype/glyf.zig` `parseSimpleGlyph`).

**Error returned:** `InvalidFontData`, as for the limits on parts and nesting (builder's choice).

**CFF glyphs:** not covered; the same growth in `.otf` fonts comes from different code and is its own entry (rule: this entry § System).

**Verified by:** the steps to reproduce above — answer key: **Expected**

**Found by:** /qa-review on fix/bug-zm-hzwt-compound-glyph-limits, 2026-12-25 — security-checker; reproduced with a probe. Older than that branch. Philip asked for it to be filed.

**Fix:** `parseSimpleGlyph` (`src/truetype/glyf.zig:218`) returns `InvalidFontData` when a part has more points than the glyph has left, before it sizes any buffer by them. `parseGlyph` starts the count at 65,536, and every level of parts shares it.

**Test:** `tests/integration_test.zig`, "parseGlyph refuses a tiny font that names a huge glyph 256 times", "parseGlyph uses no more memory to refuse 256 huge parts than to refuse two", "parseGlyph refuses parts with one point more in all than the limit" and "parseGlyph counts points at every level of parts"; "parseGlyph loads parts with as many points in all as the limit" and "parseGlyph loads a glyph without parts that has the most points it can" for what must still load

---

## [ ] Bug ZM-QAAJ: A tiny crafted CFF glyph uses 1.3 GB of memory

**Status:** Open

**System:** CFF glyph reading — `src/cff/charstring.zig` `Interpreter.execute`, `executeOperator`, `lineTo`, `curveTo`

**Description:** A CFF glyph (the kind in `.otf` fonts) is a small drawing program that can call shared subroutines. The interpreter allows calls 10 levels deep, but nothing limits how many calls or edges one glyph makes in all. Three subroutines that each repeat their work 64 times turn 591 bytes into 16,777,217 edges. More levels multiply that further, so the call can also run for hours. Bug ZM-TJ4K is the same problem in TrueType glyphs, in different code.

**Steps to reproduce:**
1. Build a subroutine index in `subrs` (459 bytes): `00 03 02`, then the big-endian 16-bit offsets 1, 129, 257 and 449, then the three subroutines. The first is the byte pair `21 0A` 64 times (call the second), the second is `22 0A` 64 times (call the third), and the third is `8C 8C 05` 64 times (draw a line).
2. Set `program` to `8B 8B 15`, then `20 0A` 64 times (call the first), then `0E`.
3. In a test file in `src/`, make an `Interpreter` from `cff/charstring.zig` and call `interpret(&program, null, try Index.parse(&subrs, 0), 0, 0)`.

**Expected:** The call returns an error without using memory in proportion to all the calls. Glyphs in real fonts still load.

**Actual:** The call succeeds with 16,777,217 edges, and 1,342,177,392 bytes are in use when it returns (Zig 0.16.0, ReleaseFast).

**Verified by:** the steps to reproduce above — answer key: **Expected**

**Found by:** the plan review of Bug ZM-TJ4K, 2026-12-25; reproduced with a probe. Older than that branch.

---

## [ ] Bug ZM-SD6U: An outline made only of curve control points closes with the wrong curve

**Status:** Open

**System:** TrueType outline building — `src/truetype/glyf.zig` `buildContour`

**Description:** A TrueType outline may have only off-curve points, which are the control points of its curves. The points on the outline are then the midpoints between them. `buildContour` starts such an outline at the midpoint of points 0 and 1, so its last curve should use point 0 as its control point. The closing step uses the last point instead (`src/truetype/glyf.zig:488`), which the curve before it has already used. The glyph loads with a wrong shape and no error.

**Steps to reproduce:**
1. Set `data` to the 38 bytes `{ 0, 0, 0, 17, 0, 1 } ++ { 0 } ** 8 ++ { 0, 3, 0, 0, 0, 0, 0, 0 } ++ { 0, 100, 0xFF, 0x9C, 0xFF, 0x9C, 0, 100 } ++ { 0, 0, 0, 100, 0xFF, 0x9C, 0xFF, 0x9C }`: one outline of four off-curve points, (100, 0), (0, 100), (-100, 0) and (0, -100).
2. Call `msdf.glyf.parseGlyph(allocator, &data, 0, 4, 0, 1, false)`.
3. Look at the fourth edge of the outline.

**Expected:** A curve from (50, -50) to (50, 50) with control point (100, 0).

**Actual:** A curve from (50, -50) to (50, 50) with control point (0, -100), the same control point as the third edge (Zig 0.16.0, debug build).

**Verified by:** the steps to reproduce above — answer key: **Expected**

**Found by:** /qa-review on fix/bug-zm-tj4k-glyph-point-limit, 2026-12-25 — code-reviewer; reproduced with a probe. Older than that branch.
