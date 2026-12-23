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
