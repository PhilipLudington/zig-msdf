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
