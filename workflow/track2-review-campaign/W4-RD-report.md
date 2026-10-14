# W4-RD report — C5 + C6 + C8 + C9 scripts

- Worker branch: `track2/w4-rd`, base `0a66e1f` (from `track2/w2-integration`)
- Fix commit: `3048732` — `fix(scripts): make audit gates fail closed on scan errors`
- Files owned/changed: `scripts/check-string-types-text-io.sh`,
  `scripts/check-no-ada-text-io.sh`, `libs/docgen/scripts/check_no_coupling.sh`,
  `tools/format_code.sh`, `tools/loc_report.ts`

Common thread: every gate previously hid the status of the command that
produced its input (`mapfile ... < <(find|grep|awk)`, unquoted command
substitution, `|| true`), so it reported clean on an incomplete or empty scan.
All fixes validate the input set and propagate the scan status; the two Text_IO
gates no longer use `mapfile` at all and are verified under macOS bash 3.2.

---

## C5 — Text_IO gates pass on a failed scan / missing root; `mapfile` missing on bash 3.2

**Change.** `scripts/check-string-types-text-io.sh` and
`scripts/check-no-ada-text-io.sh`:

- Replaced `mapfile` with bash 3.2-compatible `read_lines_into` /
  `collect_find_into` helpers (temp file + `while read`; `find` stdout and
  status both captured; `sort` for determinism). Array values are appended with
  `printf '%q'` so paths with spaces or quotes survive.
- `validate_roots` rejects a missing, non-directory or unreadable root up
  front (exit 2).
- `collect_find_into` turns any `find` error (missing root, unreadable
  directory, I/O failure) into exit 2 instead of a short list.
- `check-string-types-text-io.sh`: `grep -r` runs to a temp file; status `>1`
  (read/enumeration error) aborts with exit 2, `1` (no match) stays clean.
- `check-no-ada-text-io.sh`: per-file `grep` no longer uses `|| true`; status
  `>1` aborts with exit 2.
- Empty `"${arr[@]}"` expansions are guarded (bash 3.2 errors on those under
  `set -u`).

**Negative run — missing root (verbatim, both bashes).**

```
$ /bin/bash scripts/check-string-types-text-io.sh /__missing_root__
error: scan root is not an existing directory: /__missing_root__
exit=2

$ /bin/bash scripts/check-no-ada-text-io.sh /__missing_root__
error: scan root is not an existing directory: /__missing_root__
exit=2

$ /opt/homebrew/bin/bash scripts/check-string-types-text-io.sh /__missing_root__
error: scan root is not an existing directory: /__missing_root__
exit=2

$ /opt/homebrew/bin/bash scripts/check-no-ada-text-io.sh /__missing_root__
error: scan root is not an existing directory: /__missing_root__
exit=2
```

**Negative run — unreadable file inside the root (verbatim, both bashes).**

```
$ /bin/bash scripts/check-string-types-text-io.sh /tmp/rd-neg-textio/root
error: source scan failed (grep exit 2):
   grep: /tmp/rd-neg-textio/root/aclida-neg.ads: Permission denied
exit=2

$ /bin/bash scripts/check-no-ada-text-io.sh /tmp/rd-neg-textio/root
error: cannot scan /tmp/rd-neg-textio/root/aclida-neg.ads (grep exit 2):
   grep: /tmp/rd-neg-textio/root/aclida-neg.ads: Permission denied
exit=2

$ /opt/homebrew/bin/bash scripts/check-string-types-text-io.sh /tmp/rd-neg-textio/root
error: source scan failed (grep exit 2):
   grep: /tmp/rd-neg-textio/root/aclida-neg.ads: Permission denied
exit=2

$ /opt/homebrew/bin/bash scripts/check-no-ada-text-io.sh /tmp/rd-neg-textio/root
error: cannot scan /tmp/rd-neg-textio/root/aclida-neg.ads (grep exit 2):
   grep: /tmp/rd-neg-textio/root/aclida-neg.ads: Permission denied
exit=2
```

**Positive run — real tree (verbatim, both bashes).**

```
$ /bin/bash scripts/check-string-types-text-io.sh
OK: String_Types.Text_IO confined to libs/aclida_terminal/src/aclida-terminal.adb
exit=0

$ /bin/bash scripts/check-no-ada-text-io.sh
OK: no Ada.Text_IO references in:
   libs/aclida_terminal/src
   libs/cli/src
   libs/common/src
   libs/docgen/src
   libs/layout/src
   libs/reflow/src
   libs/style/src
exit=0

$ /opt/homebrew/bin/bash scripts/check-string-types-text-io.sh
OK: String_Types.Text_IO confined to libs/aclida_terminal/src/aclida-terminal.adb
exit=0

$ /opt/homebrew/bin/bash scripts/check-no-ada-text-io.sh
OK: no Ada.Text_IO references in:
   libs/aclida_terminal/src
   libs/cli/src
   libs/common/src
   libs/docgen/src
   libs/layout/src
   libs/reflow/src
   libs/style/src
exit=0
```

Detection is unchanged: a planted `with String_Types.Text_IO;` /
`with Ada.Text_IO;` still exits 1 (`FAIL`), and a scan root whose path
contains a space works (`.../x.ads:1:with String_Types.Text_IO;`, exit 1).
`bash -n` passes under both `/bin/bash` (3.2.57) and
`/opt/homebrew/bin/bash` (5.3.20).

---

## C6 — `check_no_coupling.sh --built` passes on empty object dirs

**Change.** `libs/docgen/scripts/check_no_coupling.sh`:

- Added `Collect_Find_Into` / `Collect_Find0_Into` (temp file + status
  capture; NUL-delimited variant for ALI names). Enumeration failures are
  reported and returned non-zero.
- `Check_Ali_Tree` fails when `libs/cli/obj` contains no `*.ali` artifacts.
- `Check_Data_Path_Ali` fails when `libs/docgen/obj` contains no
  `aclida_docgen*.ali` artifacts.
- The project-level `*.gpr` scan now propagates `find` failures too.
- Empty `"${arr[@]}"` expansions are guarded for bash 3.2.

**Negative run — empty obj dirs (verbatim, both bashes).**

```
$ /bin/bash libs/docgen/scripts/check_no_coupling.sh --built
ok (project level): /tmp/rd neg coupling 空间/libs/docgen/aclida_docgen.gpr withs aclida_cli (dogfooding, ADR-0028)
ok (project level): no cli/common/meta gpr withs aclida_docgen
check_no_coupling: no *.ali artifacts under /tmp/rd neg coupling 空间/libs/cli/obj; run alr build in libs/cli first.
check_no_coupling: no aclida_docgen*.ali artifacts under /tmp/rd neg coupling 空间/libs/docgen/obj; run alr build in libs/docgen first.
exit=1

$ /opt/homebrew/bin/bash libs/docgen/scripts/check_no_coupling.sh --built
ok (project level): /tmp/rd neg coupling 空间/libs/docgen/aclida_docgen.gpr withs aclida_cli (dogfooding, ADR-0028)
ok (project level): no cli/common/meta gpr withs aclida_docgen
check_no_coupling: no *.ali artifacts under /tmp/rd neg coupling 空间/libs/cli/obj; run alr build in libs/cli first.
check_no_coupling: no aclida_docgen*.ali artifacts under /tmp/rd neg coupling 空间/libs/docgen/obj; run alr build in libs/docgen first.
exit=1
```

Also fails on a missing `libs/cli/obj` dir:
`check_no_coupling: libs/cli/obj missing - run alr build in libs/cli first.` (exit 1).
The gpr-only mode still passes (`check_no_coupling: PASS ...`, exit 0).

**Positive run — real tree after `alr build` in both crates (verbatim).**

```
$ /bin/bash libs/docgen/scripts/check_no_coupling.sh --built
ok (project level): .../libs/docgen/aclida_docgen.gpr withs aclida_cli (dogfooding, ADR-0028)
ok (project level): no cli/common/meta gpr withs aclida_docgen
ok (ALI level): no aclida_docgen dependency under .../libs/cli/obj
ok (data path): only the CLI surface units with Aclida.CLI under .../libs/docgen/obj
check_no_coupling: PASS (one-way docgen -> cli arrow holds; ADR-0028).
exit=0
```

(133 `*.ali` under `libs/cli/obj`, 20 `aclida_docgen*.ali` under
`libs/docgen/obj`.) A fake tree with spaced obj paths and real-shaped ALI
files also reports PASS under both bashes, exercising the NUL-delimited
collector.

---

## C8 — `format_code.sh` breaks on paths with spaces

**Change.** `tools/format_code.sh`:

- `lib_srcs` / `test_srcs` / `example_srcs` are no longer built with
  `($(find ... | sort))`; `collect_sources_into` reads one path per line and
  appends it as a single array element (values `printf '%q'`-quoted).
- Added `ACLIDA_FORMAT_TOOLCHAIN` override so an out-of-tree copy (test or a
  checkout without `libs/cli`) can still reach the toolchain via `alr exec`.
  Default unchanged: `$REPO_ROOT/libs/cli`.

**Negative run — pre-fix discovery on the same spaced path (verbatim).**

```
$ /bin/bash /tmp/rd-format-old.sh "$BASE" "$WORKTREE/libs/cli"
old array length=4
Failed to find rd
ERROR: Command ["gnatformat", "--no-project", "-w", "120", "--charset", "utf-8", "/tmp/rd", "fmt", "空间", "tree/libs/demo//src/aclida_demo.adb"] exited with code 1
old-script exit=1
```

**Positive run — fixed script on `/tmp/rd fmt 空间 tree` (verbatim).**

```
$ ACLIDA_FORMAT_TOOLCHAIN="$WORKTREE/libs/cli" /bin/bash "/tmp/rd fmt 空间 tree/tools/format_code.sh"
=== Code Formatter ===
Formatting libs/demo/src...
=== Code formatting complete ===
exit=0
```

Before: `599b8bec…` (deliberately mis-indented body). After:

```
package body Aclida.Demo is

   procedure Run is
   begin
      null;
   end Run;

end Aclida.Demo;
```

The single file was formatted in place (`4005256e…`) — proof the path reached
`gnatformat` as one argument.

---

## C9 — `loc_report.ts` fails on a bare output file name

**Change.** `tools/loc_report.ts`: the output parent directory is derived with
`lastIndexOf("/")` (falling back to `/` for a root path, `.` for a bare name)
instead of `path.replace(/\/[^/]*$/, "")`, which left a bare name intact and
created a directory named after the file.

**Negative run — pre-fix logic (verbatim).**

```
$ deno eval '... await Deno.mkdir(path.replace(/\/[^/]*$/, ""), ...); await Deno.writeTextFile("report.html", ...)'
FAILED as expected: Is a directory (os error 21): writefile 'report.html'
$ ls /tmp/rd-loc-old
report.html/          # a directory, not the HTML file
```

**Positive run — bare `-o report.html` (verbatim).**

```
$ cd /tmp/rd-loc && deno run -A .../tools/loc_report.ts -o report.html
loc_report: wrote report.html
exit=0
$ ls -la report.html
-rw-r--r--@ 1 heziode  wheel  28017 ... report.html
$ file report.html
report.html: HTML document text, Unicode text, UTF-8 text, ...
OK: report.html is a regular file, not a directory
```

Nested relative (`-o out/nested.html`) still works and writes the file.
`deno check tools/loc_report.ts` passes.

---

## Gate results (real tree)

| Gate | Result |
|---|---|
| `alr build` libs/cli (dev) | Success, 0 compiler messages |
| `alr build` libs/docgen (dev) | Success, 0 compiler messages |
| `gmake test` | 6 suites, 2861 tests run, 0 failed, 0 unexpected errors, exit 0 |
| `gmake format && git diff --exit-code` (clean tree) | exit 0 — formatter made no change |
| `gmake validate-reqs` | 0 errors (one pre-existing `W-RS3` warning on `llr_1_cmd.yaml`), exit 0 |
| `gmake trace-check` | exit 2 with exactly the expected baseline error `llr_20_shell.32` (`E-TRACE-UNCOVERED`) |
| Text_IO checks (positive, both bashes) | OK, exit 0 |
| `check_no_coupling.sh --built` (positive) | PASS, exit 0 |

Note on worktree setup: the worktrees started with an empty generated
`libs/cli/alire/alire.lock` (solved, no state), so the first `alr build`
compiled with no dependency search paths (`file "string_types.ads" not
found`). Deleting the gitignored `alire/` + `config/` and re-running `alr
build` re-solved the path pins and built cleanly; no tracked file was touched
by that step.

---

## Follow-up (A64) — second targeted attempt

Re-review `W4-RD-rereview.md` (committed with this fix) rejected the first
attempt on two findings:

- **W4-RD-R1 (P1)** — `check_no_coupling.sh --built` still passed when an
  enumerated `.ali` could not be read: `find` matched directories named
  `*.ali`, and each `grep` was only an `if` condition, so its status 2
  (`Is a directory`, unreadable file) followed the same false branch as a
  legitimate no-match.
- **W4-RD-R2 (P2)** — `format_code.sh` still hid `find`/`sort` failures inside
  the process substitution and suppressed `find` diagnostics, so a partial or
  empty enumeration could still end with a success message.

### R1 — changes (`libs/docgen/scripts/check_no_coupling.sh`)

- Both ALI enumerations are now `-type f -name ...`, so a directory named
  `*.ali` is not an artifact.
- Every enumerated ALI must be readable (`[[ -r ]]`), else the check fails.
- Every `grep` status is captured: `0` = match, `1` = no-match, `>1` = fatal
  scan error with a diagnostic. Applied to both ALI loops, the project-level
  GPR loop, and the positive twin.

### R1 — negative runs (verbatim, both bashes)

```
################ BASH=/bin/bash ################
---- NEGATIVE A: bad.ali/ directory under libs/cli/obj ----
ok (project level): /tmp/rd a64 coupling 空间/libs/docgen/aclida_docgen.gpr withs aclida_cli (dogfooding, ADR-0028)
ok (project level): no cli/common/meta gpr withs aclida_docgen
check_no_coupling: no *.ali artifacts under /tmp/rd a64 coupling 空间/libs/cli/obj; run alr build in libs/cli first.
ok (data path): only the CLI surface units with Aclida.CLI under /tmp/rd a64 coupling 空间/libs/docgen/obj
exit=1
---- NEGATIVE B: unreadable regular .ali ----
ok (project level): /tmp/rd a64 coupling 空间/libs/docgen/aclida_docgen.gpr withs aclida_cli (dogfooding, ADR-0028)
ok (project level): no cli/common/meta gpr withs aclida_docgen
check_no_coupling: ALI artifact is not readable: /tmp/rd a64 coupling 空间/libs/cli/obj/secret.ali
ok (data path): only the CLI surface units with Aclida.CLI under /tmp/rd a64 coupling 空间/libs/docgen/obj
exit=1

################ BASH=/opt/homebrew/bin/bash ################
---- NEGATIVE A: bad.ali/ directory under libs/cli/obj ----
ok (project level): /tmp/rd a64 coupling 空间/libs/docgen/aclida_docgen.gpr withs aclida_cli (dogfooding, ADR-0028)
ok (project level): no cli/common/meta gpr withs aclida_docgen
check_no_coupling: no *.ali artifacts under /tmp/rd a64 coupling 空间/libs/cli/obj; run alr build in libs/cli first.
ok (data path): only the CLI surface units with Aclida.CLI under /tmp/rd a64 coupling 空间/libs/docgen/obj
exit=1
---- NEGATIVE B: unreadable regular .ali ----
ok (project level): /tmp/rd a64 coupling 空间/libs/docgen/aclida_docgen.gpr withs aclida_cli (dogfooding, ADR-0028)
ok (project level): no cli/common/meta gpr withs aclida_docgen
check_no_coupling: ALI artifact is not readable: /tmp/rd a64 coupling 空间/libs/cli/obj/secret.ali
ok (data path): only the CLI surface units with Aclida.CLI under /tmp/rd a64 coupling 空间/libs/docgen/obj
exit=1
```

(The `bad.ali/` directory is no longer enumerated by `-type f`; with no other
ALI file the gate fails the count requirement. A readable file that is later
removed/unreadable is caught by the `[[ -r ]]` check or the `grep` status `>1`
branch.)

### R1 — positive run (real tree, verbatim)

```
$ /bin/bash libs/docgen/scripts/check_no_coupling.sh --built
ok (project level): .../libs/docgen/aclida_docgen.gpr withs aclida_cli (dogfooding, ADR-0028)
ok (project level): no cli/common/meta gpr withs aclida_docgen
ok (ALI level): no aclida_docgen dependency under .../libs/cli/obj
ok (data path): only the CLI surface units with Aclida.CLI under .../libs/docgen/obj
check_no_coupling: PASS (one-way docgen -> cli arrow holds; ADR-0028).
exit=0
```

### R2 — changes (`tools/format_code.sh`)

- `collect_sources_into` writes `find` stdout/stderr to temp files, checks the
  `find` status (diagnostics are printed, not suppressed), then checks `sort`,
  then reads into the array. Any failure returns 1.
- The library `src/` root must yield at least one Ada file (a production
  source root with zero files aborts). `tests/src` is checked the same way when
  it exists. `examples/` may legitimately be an empty placeholder
  (`libs/layout/examples`), so zero files is allowed there, but enumeration
  errors remain fatal.

### R2 — negative runs (verbatim, both bashes)

```
################ BASH=/bin/bash ################
---- NEGATIVE 1: missing source root ----
=== Code Formatter ===
format_code.sh: source enumeration failed (find exit 1):
    find: ‘/tmp/rd a64 fmt missing 空间/libs/demo//src’: No such file or directory
exit=1
---- NEGATIVE 2: unreadable source directory ----
=== Code Formatter ===
format_code.sh: source enumeration failed (find exit 1):
    find: ‘/tmp/rd a64 fmt unreadable 空间/libs/demo//src’: Permission denied
exit=1
---- NEGATIVE 3: production src root with zero Ada files ----
=== Code Formatter ===
format_code.sh: no Ada sources under libs/demo/src; aborting.
exit=1

################ BASH=/opt/homebrew/bin/bash ################
---- NEGATIVE 1: missing source root ----
=== Code Formatter ===
format_code.sh: source enumeration failed (find exit 1):
    find: ‘/tmp/rd a64 fmt missing 空间/libs/demo//src’: No such file or directory
exit=1
---- NEGATIVE 2: unreadable source directory ----
=== Code Formatter ===
format_code.sh: source enumeration failed (find exit 1):
    find: ‘/tmp/rd a64 fmt unreadable 空间/libs/demo//src’: Permission denied
exit=1
---- NEGATIVE 3: production src root with zero Ada files ----
=== Code Formatter ===
format_code.sh: no Ada sources under libs/demo/src; aborting.
exit=1
```

### R2 — positive runs (verbatim)

```
---- POSITIVE: placeholder examples + real src (no abort) ----
=== Code Formatter ===
Formatting libs/demo/src...
=== Code formatting complete ===
exit=0

$ gmake format
...
=== Code formatting complete ===
exit=0
$ git diff --exit-code   # after committing the fix
exit=0
```

### A64 gate summary

| Gate | Result |
|---|---|
| `bash -n` (both bashes) on the two changed scripts | pass |
| coupling `--built`, real tree | PASS, exit 0 |
| `gmake format && git diff --exit-code` | exit 0 |
| `gmake test` | 6 suites, 2861 tests, 0 failed, 0 errors |
| Text_IO gates, real tree (both bashes) | OK, exit 0 (unchanged) |
| `loc_report.ts` bare output | writes `report.html` (unchanged) |

---

## Follow-up (A66) — third attempt, two lines

Second re-review `W4-RD-rereview2.md` (committed with this fix) accepted the
A64 behaviour but asked for two consistency/cleanup items:

- **W4-RD-R3 (P1)** — the project-level GPR `find` lacked `-type f`, so
  directories named `*.gpr` were enumerated. Since a later `grep` error is now
  fatal this did not recreate a false PASS, but the regular-files-only
  invariant must match the ALI loops.
- **W4-RD-R4 (P2)** — `format_code.sh` removed its `mktemp` files only on the
  explicit normal/`find`-error/`sort`-error paths; an interrupt, termination or
  intermediate shell error after creation could leave them behind.

### R3 — change (`libs/docgen/scripts/check_no_coupling.sh`)

One line: `Collect_Find_Into Gprs ... -type f -name '*.gpr'`.

### R3 — negative run (verbatim, both bashes)

A directory named `x.gpr` (containing a file that names `aclida_docgen`) under
a scanned root is no longer enumerated and the gate stays correct:

```
################ BASH=/bin/bash ################
---- FIXED: directory x.gpr is not enumerated; gate stays correct ----
ok (project level): /tmp/rd a66 gpr 空间/libs/docgen/aclida_docgen.gpr withs aclida_cli (dogfooding, ADR-0028)
ok (project level): no cli/common/meta gpr withs aclida_docgen
check_no_coupling: PASS (one-way docgen -> cli arrow holds; ADR-0028).
exit=0
---- control: a real forbidden .gpr FILE is still caught ----
ok (project level): /tmp/rd a66 gpr 空间/libs/docgen/aclida_docgen.gpr withs aclida_cli (dogfooding, ADR-0028)
COUPLING VIOLATION (project level): /tmp/rd a66 gpr 空间/libs/cli/real.gpr withs aclida_docgen.gpr
1:with "aclida_docgen";
check_no_coupling: the cli/common/meta closure withs aclida_docgen.
exit=1

################ BASH=/opt/homebrew/bin/bash ################
---- FIXED: directory x.gpr is not enumerated; gate stays correct ----
check_no_coupling: PASS (one-way docgen -> cli arrow holds; ADR-0028).
exit=0
---- control: a real forbidden .gpr FILE is still caught ----
COUPLING VIOLATION (project level): /tmp/rd a66 gpr 空间/libs/cli/real.gpr withs aclida_docgen.gpr
check_no_coupling: the cli/common/meta closure withs aclida_docgen.
exit=1
```

Pre-fix contrast (the `a522f4b` script in the same tree) enumerated the
directory and died on the grep error:

```
$ /bin/bash libs/docgen/scripts/check_no_coupling_old.sh
ok (project level): ... withs aclida_cli (dogfooding, ADR-0028)
grep: /tmp/rd a66 gpr 空间/libs/cli/x.gpr: Is a directory
check_no_coupling: cannot scan /tmp/rd a66 gpr 空间/libs/cli/x.gpr (grep exit 2).
exit=1
```

### R4 — change (`tools/format_code.sh`)

A `TEMP_FILES` list plus `cleanup_temp_files` and, right after `set -e`:

```
trap 'cleanup_temp_files' EXIT
trap 'cleanup_temp_files; exit 130' INT TERM
```

Each `collect_sources_into` call appends `__raw` immediately after its
`mktemp` (so a failure creating the second file still leaves the first under
the trap), and calls `cleanup_temp_files` on the normal, `find`-error and
`sort`-error paths. The cleanup function guards its array expansion with a
count so it is safe on an empty `TEMP_FILES` under `set -u` on bash 3.2.
(`macOS mktemp` ignores `TMPDIR`, so the observation below shims `mktemp` to
write into a known directory.)

### R4 — interrupt run (verbatim, both bashes)

```
################ BASH=/bin/bash ################
---- INTERRUPT: 'ls' of temp dir before ----
tmp.T6xoAv66
tmp.WSD8XHPw
---- send SIGTERM to pid 50607 ----
script exit=130
---- 'ls' of temp dir after ----
count after: 0
---- INTERMEDIATE FAILURE: find exits 1 ----
=== Code Formatter ===
format_code.sh: source enumeration failed (find exit 1):
script exit=1
count after failure: 0

################ BASH=/opt/homebrew/bin/bash ################
---- INTERRUPT: 'ls' of temp dir before ----
tmp.43d1DxuK
tmp.xYxvX8ad
---- send SIGTERM to pid 50880 ----
script exit=130
---- 'ls' of temp dir after ----
count after: 0
---- INTERMEDIATE FAILURE: find exits 1 ----
=== Code Formatter ===
format_code.sh: source enumeration failed (find exit 1):
script exit=1
count after failure: 0
```

SIGINT after creation also leaves no files (`before: 2 file(s)`, `after: 0
file(s)` under both bashes).

### A66 — positive run (real tree)

```
$ /bin/bash libs/docgen/scripts/check_no_coupling.sh --built   # PASS
$ /bin/bash scripts/check-string-types-text-io.sh              # OK
$ /bin/bash scripts/check-no-ada-text-io.sh                    # OK
$ gmake format                                                 # exit 0
$ git diff --exit-code                                         # exit 0 (after the fix commit)
```

`bash -n` passes for both changed scripts under `/bin/bash` 3.2.57 and
`/opt/homebrew/bin/bash` 5.3.20.
