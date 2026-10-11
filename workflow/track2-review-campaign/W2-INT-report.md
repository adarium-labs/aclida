# W2-INT report — integration of the closed W2 lines

Branch `track2/w2-integration`, base `3810de6` (`track2/w1-integration`,
W1 closed). Worker: codeur-pi, one attempt. Merges 1–4 in order, then the
session-close gate. All gates green. No test was edited; no `track2/w2-*`
line branch, `main`, lockfile or `config/*_config.*` was touched; nothing
was rebased, squashed or pushed.

`track2/w2-rc-help` is intentionally **not** merged (W2-RH re-review still
running); its expected `.pot`-only conflict is deferred to a follow-up.

## Merge commits (each `git merge --no-ff`)

| # | Line | Commit | Conflict |
|---|------|--------|----------|
| 1 | `track2/w2-rj-validation-fatal` (W2-Q7, W2-RB, W2-RG, W2-RJ/RJ2/RJ3) | `83f96a7` | none (clean) |
| 2 | `track2/w2-ra-hooks` (hook outcome API, C1/C4/C8/C9/C11 + Q11) | `bfdf7f6` | none (clean) |
| 3 | `track2/w2-re-prereq-i18n` (prerequisite `*_Equals` value) | `49f6f1c` | `libs/cli/po/aclida_cli.pot` |
| 4 | `track2/w2-rd-run-core` (finalization, nested Run, middleware) | `d865cd7` | `libs/cli/src/aclida-cli-commands-root_command.adb` |

Each merge was built (`cd libs/cli && alr build`) before the next one
started; merges 1, 2 and 3 compiled clean, merge 4 needed the semantic
resolution below.

## Conflicts and resolutions

### 3. `libs/cli/po/aclida_cli.pot` (W2-RA × W2-RE)

Never hand-merged. Took the `ours` side (the W2-RA catalogue) to unblock,
then regenerated the whole catalogue after the last merge with
`tools/i18n_extract/scripts/regen_pot.sh --no-build`. The extractor is not
buildable in this environment (`tools/i18n_extract` fails linking the cached
`langkit_support` object under `~/.local/share/alire`, outside the
repository), so the already-built binary from the sibling worktree
`/Users/heziode/.paseo/worktrees/17iq30tk/track2-w2-ra/tools/i18n_extract/bin/i18n_extract-main`
was copied into the gitignored `tools/i18n_extract/bin/` (the same workaround
the W2-RA report documents). Regeneration emitted
`212 framework entries, 44 application-catalogue sites`; `--check` confirms
the committed `.pot` is stable.

The regenerated catalogue carries both lines' msgids:
- W2-RA: `"a hook stopped the run at {0}"`, `"a hook at {0} reported an error: {1}"`;
- W2-RE with the expected value: `"the command '{0}' requires the metadata '{1}' = '{2}'"`
  and `"the command '{0}' requires the environment variable '{1}' = '{2}'"`
  (the presence msgids stay, reachable from the present branches).

### 4. `libs/cli/src/aclida-cli-commands-root_command.adb` (W2-RA × W2-RD) — SEMANTIC merge

One overlapping region, in `Run_With_Argv`:
- HEAD (W2-RA) had the pre-W2-RD globals-based body (`Run_Initialized` /
  `Run_Finalized` / `Run_Skip_Finalize` / `Run_Last_Error`) with the new
  `Outcome : Hks.Hook_Outcome` finalization;
- W2-RD replaced that with the nested-Run gate and the `Current_Run` record.

Resolution kept **W2-RD's structure** and applied **W2-RA's outcome API**:

- kept the `Current_Run` record (no `Run_*` globals), the nested-Run gate
  first in every `Run` overload, `Finalize_Run` on the normal path and
  before the loud re-raise, the finalization claim before invoking the hooks
  (exactly once), and the original-exception-wins rule;
- changed `Finalize_Run`'s parameter `Outcome : Exit_Code` to
  `Run_Outcome : Exit_Code` and the local to `Outcome : Hks.Hook_Outcome`;
  `Execute_Hooks_At_Point` now takes `Outcome =>` instead of
  `Aborted =>`, and an `Outcome_Error` is reported with
  `Emit_Hook_Point_Warning (Hks.On_Finalize, Error_Msg)` while the exit code
  is kept — so the warning fires on **both** finalize paths (it lives inside
  `Finalize_Run`, which the re-raise handler also calls);
- W2-RD's handler-path `On_Finalize` call site (inside `Run_Core`, before
  diagnostics) already came through the merge with W2-RA's
  `Outcome = Outcome_Error` → warning handling;
- W2-RA's helper `Argument_Vector_Text` still referenced the global
  `Run_Argv` that W2-RD removed; repointed it to `Current_Run.Argv` (same
  value, W2-RD populated the record's `Argv`).

A tree-wide grep found no remaining `Aborted`, `Run_Argv`,
`Run_Pre_Hooks`/`Run_Post_Hooks`, `Pre_Hook_Vectors`/`Post_Hook_Vectors`
or `*_Hook_Entry` symbol. The only `Aborted` hits are unrelated exit-code
name strings in serialization/docgen tests.

## Non-conflicting multi-line files reviewed (semantic check)

Clean textual merges can still be semantically wrong; each file changed by
more than one line was diffed against both parents and read:

- `libs/cli/src/aclida-cli-execution.adb` (W2-RA × W2-RD): kept W2-RA's
  `Hook_Outcome` wrapper/`Execute_Hooks_At_Point` signature, legacy-hook
  registration through `Hks.Register_Legacy_*_Hook_In_Vector`, the
  `On_Pre_Handler`/`On_Post_Handler` outcome classification and the
  post-hook phase ordering, **and** W2-RD's sorted middleware registry
  (`Insert_Middleware_Entry`), continuation flags (`Consumed`/`Activation`)
  and save/restore of the nested `Chain_State`. Both sides present, no
  `Run_Pre_Hooks`/`Run_Post_Hooks` residue.
- `libs/cli/src/aclida-cli-commands-root_command.adb` (W2-RJ × W2-RA × W2-RD):
  confirmed the W2-RJ validation/diagnostic additions
  (`Rel_Conversion_Failed`, severity-routed diagnostics,
  `Build_Unexpected_Argument` / `Build_Repeated_Option`), the W2-RA hook
  call sites and the W2-RD `Current_Run` bookkeeping coexist.
- `docs/requirements-migration-map.md` (W2-RA × W2-RD, auto-merged): not
  hand-trusted — regenerated with `gmake validate-reqs` (see gate 5).
- `libs/cli/po/aclida_cli.pot` (W2-RA × W2-RE): regenerated (above).
- `libs/cli/src/aclida-cli-hooks.ads` / `hooks.adb` (W2-RA only) and
  `libs/cli/src/aclida-cli-prerequisites.ads`/`adb` (W2-RE only): single-line
  files, checked against their sole parent.

## Tests touched

None. The merge required no test edit: the W2-RA test assertions
(`Hook_Outcome`) and the W2-RD tests (`aclida_captured_run_tests.adb`,
`aclida_execution_tests.adb`) both build and pass unchanged on all five
backends. No test was deleted, skipped or weakened.

## GATE results

### 1. Builds — zero compiler messages from aclida sources

- `cd libs/cli && alr build -- -f`: `Success`, exit 0. 71 `warning:` lines,
  all from dependency crates (`strings_edit`, `uxstrings`) plus the
  pre-existing `shared.gpr:3:09: warning: there are no sources of language
  "Ada" in this project` project-structure note; **none** matches
  `aclida*.*warning:`/`error:`.
- `cd libs/cli && alr build --release -- -f`: `Success`, same picture.
- Other libraries built clean: `libs/docgen` (W2-RJ touched it), `libs/style`,
  `libs/reflow`, `libs/common`, `libs/aclida_terminal` — all `Success`,
  zero aclida warnings/errors.

### 2. `libs/cli/tests/scripts/run-all-backends.sh` (5 backends)

```
ok: backend standard         — 2030 tests passed
ok: backend wide_string      — 2030 tests passed
ok: backend wide_wide_string — 2030 tests passed
ok: backend vss              — 2030 tests passed
ok: backend uxstring         — 2030 tests passed
```

0 failed assertions, 0 unexpected errors on every backend (exit 0).
Both `alire.toml` manifests were restored by the script (tree clean).

### 3. `tools/run_e2e.sh --all-backends`

- `TERM=dumb`: exit 0 — 136 `ok`, 4 `skip` (scenarios pinned to a backend),
  0 `FAIL`.
- `TERM=xterm-256color`: exit 0 — 136 `ok`, 4 `skip`, 0 `FAIL`.

### 4. Other test suites (`gmake test`, standard backend)

| Crate | Tests | Failed | Errors |
|---|---|---|---|
| `libs/cli/tests` | 2030 | 0 | 0 |
| `libs/docgen/tests` | 311 | 0 | 0 |
| `libs/style/tests` | 182 | 0 | 0 |
| `libs/reflow/tests` | 87 | 0 | 0 |
| `libs/common/tests` | 90 | 0 | 0 |
| `libs/aclida_terminal/tests` | 28 | 0 | 0 |

`gmake test` exit 0.

### 5. Requirements, traceability, workflow

- `gmake validate-reqs`: exit 0 — `57 file(s): 0 error(s), 1 warning(s)`
  then `0 error(s), 0 warning(s)`; `migration-check`: `violations: 0`,
  `statements: 694 (hlr 117, llr 577)`, map regenerated;
  `reqs trace`: `52 file(s): 0 error(s), 0 warning(s)`. The single warning
  is `[W-RS3]` on `requirements/llr/llr_1_cmd.yaml:319` (statement 17 uses
  three "shall"), new requirement text from W2-RD — a warning, not an error;
  left as found per the "do not fix other waves' findings" rule.
- `gmake trace-check`: exit 0 — `code_inventory.json: 107 packages, 0 checks
  from 6 inventories`; `test_inventory.json: 122 packages, 2583 checks from
  4 inventories`; `52 file(s): 0 error(s), 0 warning(s)`.
- `gmake check-workflow`: exit 0 — `12 tasks, thin agents for 3 harnesses,
  /dev twins in step, every cited gmake target resolves`.

## Notes / open points

- `track2/w2-rc-help` not merged by design; when asked, expect the `.pot`
  conflict only and regenerate the catalogue again after that merge.
- The regenerated `.pot` and `docs/requirements-migration-map.md` are
  committed with merge 4 (`d865cd7`), not hand-merged.
- The local, gitignored `tools/i18n_extract/bin/i18n_extract-main` (copied
  from the `track2/w2-ra` worktree) is a build aid only and is not committed.
- `gmake validate-reqs` grows the corpus to 694 statements (W2-RD's
  `llr_1_cmd.yaml` / `llr_7_exit_codes.yaml`).
- No behavior was added beyond a correct merge of the two sides; no SPARK
  proof or coverage run was part of this packet.

---

## Merge 5 — W2-RC/RH

`track2/w2-rc-help` (W2-RC help capacity/arithmetic, W2-RH/W2-RH2 help
layout re-review R1–R5) merged after W2-RH2 shipped at `7340239`. Merge
commit **`4c45651`** (`git merge --no-ff`), plus one forced integration fix
commit **`d842caa`** (see "forced test edit" below).

### Conflict and resolution

- **`libs/cli/po/aclida_cli.pot` (W2-RC/RH × the RA/RE/RD catalogue):** never
  hand-merged. Took the `ours` side to unblock, regenerated the whole
  catalogue with the same pre-built extractor as before
  (`tools/i18n_extract/scripts/regen_pot.sh --no-build`, binary copied from
  the `track2-w2-ra` worktree). Regeneration emitted
  `214 framework entries, 44 application-catalogue sites` (was 212);
  `--check` confirms the committed `.pot` is stable. It carries the W2-RC/RH
  help msgids (`"Other options"`, `"{0} more"`) alongside the earlier
  RA/RE/RD msgids.
- **`docs/requirements-migration-map.md`:** auto-merged then regenerated with
  `gmake validate-reqs` (never hand-merged); committed with the merge.
- No other conflict. `libs/cli/src/aclida-cli-commands-root_command.ads`
  auto-merged (see below).

### Multi-line / cross-line files reviewed

- `libs/cli/src/aclida-cli-commands-root_command.ads` (W2-RA × W2-RC/RH):
  diffed against both parents — W2-RA's `use type Hook_Outcome`, the
  `Register_Hook`/`Register_Global_Hook` capacity `Pre` terms and
  `Total_Hook_Count` are intact, and W2-RC/RH's comment correction
  (uncategorised group is first, not last) is present; no source line lost.
- **`Build_Help_Document` `not null` + full `with Root_Command`
  (`aclida-cli-help-builder.ads`):** verified no elaboration or
  circular dependency in the merged tree. `Root_Command.ads` only `with`s
  `Aclida.CLI.Help` (never `Help.Builder`); the `Aclida.CLI.Help.Builder`
  dependence is body-only in `Root_Command.adb`. Both the library build and
  the binder/link of every back-end test binary succeeded, so the `not null`
  parameter and the former `limited with` removal introduce no spec-level
  cycle.
- `libs/cli/alire.toml` (W2-RC capacity defaults `Max_Entries_Per_Section`
  32→128, `Max_Groups_Per_Section` 8→16): intended by the W2-RC packet; the
  change is merged as-is (no `config/*_config.*` or pin touched).
- The remaining cross-line files are the shared workflow-review artefacts
  (identical content across the lines).

### Forced test edit (reason)

`libs/cli/tests/src/aclida_cli_tests.adb`, committed as `d842caa`: the
pre-existing AUnit task shield (`Storage_Size => 64 MiB`, added by
`c4b65d3`) was raised to `512 MiB`. The W2-RC capacity defaults grow the
legacy `Help_Template` (`Section_Vector(16)` inlining
`Group_List(16)` of `Definition_List(128)`) about 8x; its by-value return in
the legacy formatter path (`Help.Default_Template` → `Make_Config` →
`Formatters.Format_Terminal`) overflowed the 64 MiB task stack on VSS only
(the W2-RC line never ran VSS). No test assertion, fixture or expectation
was changed; the comment records the reason. This is the only test edit.

### GATE results (full re-run after the fix)

1. Builds — `libs/cli` debug `alr build -- -f` and `alr build --release -- -f`:
   both `Success`, **0 aclida compiler messages** (all warnings are
   third-party deps + the pre-existing `shared.gpr` note); `libs/docgen`,
   `libs/style`, `libs/reflow`, `libs/common`, `libs/aclida_terminal`: all
   `Success`, 0 aclida warnings/errors.
2. `run-all-backends.sh`: `ok` on all five — standard / wide_string /
   wide_wide_string / vss / uxstring, **2049 tests each, 0 failed / 0
   errors** (exit 0); both manifests restored.
3. `run_e2e.sh --all-backends`: `TERM=dumb` — 136 `ok`, 4 `skip`, 0 `FAIL`;
   `TERM=xterm-256color` — 136 `ok`, 4 `skip`, 0 `FAIL`; both exit 0.
4. `gmake test`: cli **2049**, docgen 311, style 182, reflow 87, common 90,
   terminal 28 — 0 failures / 0 errors (exit 0).
5. `gmake validate-reqs`: exit 0 — `57 file(s): 0 error(s), 1 warning(s)`
   then `0 error(s), 0 warning(s)`; `violations: 0`, 694 statements, map
   regenerated; `gmake trace-check`: exit 0 — `code_inventory.json: 108
   packages`, `test_inventory.json: 122 packages, 2602 checks`,
   `52 file(s): 0 error(s), 0 warning(s)`; `gmake check-workflow`: exit 0.
   The single validate warning remains the pre-existing `[W-RS3]` on
   W2-RD's `llr_1_cmd.yaml:319`.

### Open points

- All five closed W2 lines are now integrated; no `track2/w2-*` line branch
  remains to merge.
- The production `Help_Template`/`Help_Config` by-value returns stay large
  under the new capacities; only the AUnit harness stack was enlarged. A
  future help redesign could shrink the legacy IR, but that is out of this
  integration's scope.

---

## W2-INT2 — merges RI + RL

Two further W2 lines closed and integrated, both branched from `482a8bd`
(the W2-INT merge-5 report): `track2/w2-ri-outcomes` (W2-RI + W2-RI2:
discriminated `Evaluation_Result` / `Execution_Result`, full-payload vector
equality) and `track2/w2-rl-legacy-help` (W2-RL/RL2/RL3/RL4: legacy help
surface deleted, opaque owning `Help_Document` handle, private help IR,
seams moved to the test project, help-surface probes in the back-end gate).

### Merge commits

| # | Line | Commit | Conflict |
|---|------|--------|----------|
| 1 | `track2/w2-ri-outcomes` | `829d924` | none (clean) |
| 2 | `track2/w2-rl-legacy-help` | `4a69e7f` | none (auto-merged; generated artefacts regenerated in `47c6c6f`) |

`47c6c6f` (`chore(i18n): regenerate aclida_cli.pot after the W2-RI + W2-RL
merge`) folds in the regenerated catalogue; the two merges are one commit
each. Merge 1 was built before merge 2 started; both compiled clean.

### Conflicts and generated artefacts

The packet anticipated conflicts in `docs/features.md`,
`docs/requirements-migration-map.md`, `libs/cli/po/aclida_cli.pot` and
possibly `docs/known-issues.md` / requirement YAML. Git auto-merged all of
them (the edits sit in different regions) with **no conflict marker**; each
was then verified semantically, and the generated artefacts were regenerated
rather than trusted:

- `docs/features.md`: both migration notes survive — the W2-RL "Legacy help
exporter migration" note (line 136) and the W2-RI "Discriminated outcome
migration" note (line 167); neither replaced the other.
- `docs/known-issues.md` (W2-RL only) and the requirement YAMLs: RI added
`llr_1_cmd.19`, `llr_2_cmd_prerequisites.7/.8`, `llr_3_hooks.15`; RL amended
`llr_12_help.2`; every entry is present, none dropped.
- `docs/requirements-migration-map.md`: regenerated with
`gmake validate-reqs` (never hand-merged); the regenerated map matched the
auto-merged file exactly, and now carries both the RI `A7/A21` decision cells
and the RL `A20/A22/A23` cells. `statements: 698 (hlr 117, llr 581)`.
- `libs/cli/po/aclida_cli.pot`: never hand-merged — regenerated with the same
pre-built extractor as before
(`tools/i18n_extract/scripts/regen_pot.sh --no-build`, binary from the
`track2-w2-ra` worktree), `214 framework entries, 44 application-catalogue
sites`; the diff is 7 insertions / 7 deletions, all `#:` source-line
references (no msgid/msgctxt changed, as W2-RL reported);
`regen_pot.sh --check` reports “up to date”.

### Runner-stack value (verified)

`libs/cli/tests/src/aclida_cli_tests.adb` ends at
`Storage_Size => 64 * 1024 * 1024` (the W2-RL revert of `d842caa`), as the
merge took W2-RL's side over the W2-INT 512 MiB bump. The W2-INT comment
block is gone and the new `Aclida_Help_Stack_Probe_Tests` is registered.

### Multi-line / cross-line source files reviewed

Only four files are touched by both lines; all four reviewed, plus the
test files each line changed:

- `libs/cli/src/aclida-cli-commands-root_command.adb` (RI × RL): RI's two
`Run_Core` reads are present (`Exec.Error_Message_Of (Exec_Result)` at
`:6729`, `Exec.Exit_Code_Of (Exec_Result)` at `:6738`); RL's factored
`Generate_Help_Core` (`:2535`) called by all three `Generate_Help` overloads
is present. The two changes are in disjoint regions and do not interact.
- `libs/cli/tests/src/aclida_exit_code_tests.adb` (RI × RL): the RI accessor
migration (`Exec.Exit_Code_Of (Result)`) and the RL seam migration
(`Aclida.CLI.Help.Test_Seam`, `Section_Count` / `Section_Reference`) are both
present; no assertion is duplicated or lost.
- `docs/features.md` and `docs/requirements-migration-map.md`: above.
- `libs/cli/tests/src/aclida_execution_tests.{ads,adb}` (RI) and the help
pipeline / layout / topic / unicode help tests plus
`aclida_help_stack_probe_tests.{ads,adb}` (RL): single-line files, each
checked against its sole parent. The merged test suite builds and passes on
all five back-ends (RI's `Execution_Result` accessors and RL's heap handle /
stack probes coexist; no test needed an interaction edit).

### Gates (full session-close)

1. **Builds** — `libs/cli` debug `alr build -- -f` and `alr build --release --
-f`: both `Success`, **0 aclida compiler messages**; `libs/docgen`,
`libs/style`, `libs/reflow`, `libs/common`, `libs/aclida_terminal`: debug and
release both `Success`, 0 aclida warnings/errors. **All 35 example / example-
aggregate crates build in release** (`alr build --release`, 0 failures); the
examples build in debug on every backend through `run_e2e.sh --all-backends`.
2. `libs/cli/tests/scripts/run-all-backends.sh`: `ok` on all five — standard /
wide_string / wide_wide_string / vss / uxstring, **2022 tests each, 0 failed /
0 errors**, plus the W2-RL4 help-surface probes on every backend
(`rendered_bytes=173`; `Section_Vector is not visible to an application` ok;
`Help.Test_Seam is not shipped in the library` ok). Manifests restored.
3. `run_e2e.sh --all-backends`: `TERM=dumb` — 136 `ok`, 4 `skip`, 0 `FAIL`;
`TERM=xterm-256color` — 136 `ok`, 4 `skip`, 0 `FAIL`; both exit 0. No golden
change.
4. `gmake test`: cli **2022**, docgen 311, style 182, reflow 87, common 90,
terminal 28 — 0 failures / 0 errors, exit 0.
5. `gmake validate-reqs`: exit 0 — `57 file(s): 0 error(s), 1 warning(s)`
then `0 error(s), 0 warning(s)`; `violations: 0`, 698 statements; map
regenerated. `gmake trace-check`: exit 0 — `code_inventory.json: 106
packages` (the two shipped seams left the library), `test_inventory.json:
125 packages, 2575 checks`, `52 file(s): 0 error(s), 0 warning(s)`.
`gmake check-workflow`: exit 0. `.pot --check`: up to date. The single
validate warning is the pre-existing `[W-RS3]` on W2-RD's `llr_1_cmd.yaml:319`.
6. `tools/prove.sh cli` (KI-039 pre-existing red): exit 1 with **exactly the
two pre-existing `E0005` errors** on `aclida-cli-help.ads:416`
(`Get_Arity_Description`) and `:437` (`Get_Option_Arity_Description`) — the
same two the `track2/w2-rl-legacy-help` report records. **No new unproved
check** is introduced by the RI execution/prerequisite changes.

### Open points

- All seven closed W2 lines are now integrated (`W2-RI`, `W2-RL` join the
five of W2-INT); no `track2/w2-*` line branch remains to merge.
- `libs/cli` still does not pass GNATprove (KI-039, pre-existing); this
integration keeps the error set identical.
- KI-040 records the still-public `Help_Section` / `Group_List` by-value
contracts (vss > 1 MiB), deferred to the help-extension v2 design episode.

---

## W2-INT3 — merge help-extension-contract-v2

Closed feature `help-extension-contract-v2` (ADR-0036 pull-facade help
extension contract; review SHIPS, P2 fixes re-reviewed SHIPS, human merge
decision A10 in `workflow/help-extension-contract-v2/questions.md`). Branch
`track2/help-contract-v2`, head `c11e286`, a descendant of `b1a3e88`; merged
after the W2-INT2 report. Content: opaque handle + facade queries,
`Renderer_Func` returning `Terminal_Buffer`, `Render_Section`, private
`Help.List_Layout` child, in-place builder, `Example_Count` / `Example_At`
replacing `Get_Examples`, LLRs `llr_12_help.18` and `.21`–`.29`, the
repository-wide formatter commit `e2ce275`, and the `.pot` regeneration
`dcc9985`.

### Merge commit

| Line | Commit | Conflict |
|------|--------|----------|
| `track2/help-contract-v2` | `6440166` | none (clean descendant merge) |

Plus one forced integration fix, **`464abc7`** (see below).

### Forced integration fix (reason)

`libs/style/src/aclida-style.adb`, committed as `464abc7`: the
repository-wide gnatformat commit `e2ce275` collapsed the protected entry
family `entry Wait (for Stream in ...)` to `Wait(for Stream ...)`. The
`libs/style` debug profile rejects that with
`aclida-style.adb:1129:17: (style) space required [-gnatyt]` (a hard error
under `-gnatwe`), while `gmake format` re-collapses any single-line
`Wait (for ...)` — so formatter-clean and compiler-clean were mutually
exclusive on one line. The family index now sits on its own line with a
trailing comment, a form gnatformat leaves stable and the compiler accepts;
no behaviour change. The feature's own gate never hit this because it ran
`gmake build` (which builds only `libs/cli`) and `gmake test` (which builds
the test crates, whose profile does not apply the library's `-gnatyt`);
the integration gate's root `alr build` of every library crate exposed it.

### Gates (full session-close)

1. **Builds** — every library crate debug **and** release: `libs/cli`
(`alr build` and `alr build --release`), `libs/docgen`, `libs/style`,
`libs/reflow`, `libs/common`, `libs/aclida_terminal` — all `Success`,
**0 aclida compiler messages**. Every example: debug on all five backends
through `run_e2e.sh --all-backends`, and **all 35 example / example-aggregate
crates build in release** (`alr build --release`, 0 failures).
2. `libs/cli/tests/scripts/run-all-backends.sh`: `ok` on all five — standard /
wide_string / wide_wide_string / vss / uxstring, **2055 tests each, 0 failed /
0 errors**, each running `check_help_surface.sh`: positive probe
`rendered_bytes=91` (+ size gate) and the **8 negative probes** all `ok`
(`Section_Vector`, `Help_Section`, `Group_List`, `Definition_List`,
`Example_Vector` not visible; `Help.Test_Seam` not shipped; `Help.List_Layout`
private child; a v1 renderer profile rejected). Manifests restored.
3. `run_e2e.sh --all-backends`: `TERM=dumb` — 136 `ok`, 4 `skip`, 0 `FAIL`;
`TERM=xterm-256color` — 136 `ok`, 4 `skip`, 0 `FAIL`; both exit 0.
4. `gmake format && git diff --exit-code`: **clean** (exit 0 — after
`464abc7`).
5. `gmake test`: cli **2055**, docgen 311, style 182, reflow 87, common 90,
terminal 28 — 0 failures / 0 errors, exit 0.
6. `gmake validate-reqs`: exit 0 — `57 file(s): 0 error(s), 1 warning(s)`
then `0 error(s), 0 warning(s)`; `violations: 0`, **707 statements
(hlr 117, llr 590)**; map regenerated. `gmake trace-check`: exit 0 —
`code_inventory.json: 107 packages`; `test_inventory.json: 126 packages,
2608 checks`; `52 file(s): 0 error(s), 0 warning(s)`. `gmake check-workflow`:
exit 0. `regen_pot.sh --check --no-build`: **up to date** (214 framework
entries). The single validate warning is the pre-existing `[W-RS3]` on
W2-RD's `llr_1_cmd.yaml:319`.
7. `gmake report`: **exit 2 — KNOWN RED (pre-existing, item W2-COV)**, run
once and not fixed: gnatcov's instrumented build of `aclida-cli-execution`
fails with the SPARK early-call-region error
`aclida-cli-execution.ads:128: call must appear within early call region of
subprogram body "Handler_Count"` (the `Handler_Count` call during the
elaboration of `Execution` via `Create_Engine`). Red already at `2d0fe04`
(= `b1a3e88` sources); this feature only reformatted the unit.

### Open points

- All closed W2 lines and `help-extension-contract-v2` are integrated; no
branch remains to merge.
- W2-COV (`gmake report` / gnatcov build of `libs/cli`) is carried forward
as a Track 2 item, to be fixed on `track2/w2-integration` after this merge
and before W3; `gmake report` is not owned by this feature.
- KI-039 (GNATprove red on `libs/cli`) and KI-040 remain as recorded.

---

## W2-INT4 — merge W2-COV (gmake report green)

Closes Track 2 item **W2-COV** (carried from W2-INT3): the gnatcov-instrumented
build of `libs/cli` now compiles. Branch `track2/w2-cov`, head `df1e5ad`, a
descendant of `4757771`; review SHIPS. Content: the four count expression
functions are declared **above** `Create_Engine` in
`libs/cli/src/aclida-cli-execution.ads`, satisfying the SPARK early-call-region
rule (`Handler_Count` is read during the elaboration of `Execution` via
`Create_Engine`), plus `workflow/track2-review-campaign/W2-COV-report.md`.

### Merge commit

| Line | Commit | Conflict |
|------|--------|----------|
| `track2/w2-cov` | `573039b` | none (clean descendant merge) |

No new source change and no fix loop were needed beyond the merge.

### Gates (full session-close; `gmake report` is now part of the gate)

1. `cd libs/cli && alr build` and `alr build --release`: both `Success`,
**0 aclida compiler messages**.
2. `gmake format && git diff --exit-code`: **clean** (exit 0).
3. `gmake test`: cli **2055**, docgen 311, style 182, reflow 87, common 90,
terminal 28 — 0 failures / 0 errors, exit 0.
4. `libs/cli/tests/scripts/run-all-backends.sh`: `ok` on all five — standard /
wide_string / wide_wide_string / vss / uxstring, **2055 tests each, 0 failed /
0 errors**; each runs `check_help_surface.sh` (positive `rendered_bytes=91` +
size gate, and the 8 negative probes all `ok`). Manifests restored.
5. `tools/run_e2e.sh --all-backends`: `TERM=dumb` — 136 `ok`, 4 `skip`,
0 `FAIL`; `TERM=xterm-256color` — 136 `ok`, 4 `skip`, 0 `FAIL`; both exit 0.
6. `gmake validate-reqs`: exit 0 — `57 file(s): 0 error(s), 1 warning(s)`,
violations 0, 707 statements. `gmake trace-check`: exit 0 —
`code_inventory.json: 107 packages`; `test_inventory.json: 126 packages,
2608 checks`; 52 files, 0 errors / 0 warnings. `gmake check-workflow`: exit 0.
`regen_pot.sh --check --no-build`: up to date (214 framework entries).
7. **`gmake report`: exit 0.** Coverage (`stmt+mcdc`, GNATcoverage FSF 26.2):
**fully_covered 20777, partially_covered 1503, not_covered 3603,
undetermined 0** (exempted 0, disabled 0) — ≈80.3% fully covered; the
vreport generation ends with `obligations: 7 of 19 need human review`
(`reports/report/html/index.html`). The instrumented suites ran green:
common 90, style 182, reflow 87, docgen 311, aclida_terminal 28, cli 2055 —
all 0 failed assertions / 0 unexpected errors.

### Open points

- W2-COV is closed; `gmake report` is green and is now part of the
integration gate.
- All `track2/w2-*` line branches and `help-extension-contract-v2` are
integrated; no branch remains to merge.
- KI-039 (GNATprove red on `libs/cli`; this is the `~/.local` proof target,
not the gnatcov build) and KI-040 remain as recorded.

---

## W3-INT — merge the W3 lines

Track 2 **W3 test-quality remediation** (each line re-reviewed SHIPS), all
branched from `f0f3743`, plus the W3 review run state. Eight `--no-ff` merges
in order, one commit each, then two forced integration commits.

### Merge commits

| # | Line | Commit | Content |
|---|------|--------|---------|
| 1 | `track2/w3-review` | `249af92` | W3 census, reviewer packet/reports, triage, remediation packet (workflow docs only) |
| 2 | `track2/w3-ra` | `bd8e95b` | typed relationship outcome tests |
| 3 | `track2/w3-rd` | `25afdfd` | hook tests |
| 4 | `track2/w3-re` | `dee9f27` | config tests |
| 5 | `track2/w3-rg` | `9785208` | provider/env tests + provider named in the validation-failure source note (`Run_Provider_Name`) |
| 6 | `track2/w3-rf` | `22b0665` | help tests + removal of the no-op `With_Help_Hint` / `Show_Help_Hint` API |
| 7 | `track2/w3-rb` | `7124682` | constrained-string evaluation tests + regex negative compile probe (`check_string_regex.sh`) |
| 8 | `track2/w3-rc` | `9fb7e80` | context/parsing tests + result-based dispatching `Validate` (typed overrides) |

Forced integration commits: **`857aa33`** (`style(cli): apply gnatformat to
the merged W3 test sources`) and the report commit.

### Conflicts and resolutions

- **`libs/cli/po/aclida_cli.pot` (W3-RG × W3-RF) at merge 6.** Never
hand-merged: took `ours` (RG) to unblock the merge, then regenerated after
the last merge (merge 8) with the pre-built extractor
(`tools/i18n_extract/scripts/regen_pot.sh --no-build`, binary from the
`track2-w2-ra` worktree). `214 framework entries, 44 application-catalogue
sites`; the RG provider msgid
(`"the value of '{0}' comes from the configuration provider '{1}'"`) is
present and the deleted help-hint msgids are gone; `--check` reports up to
date.
- **`aclida_types_constrained_strings_tests.adb` (W3-RB × W3-RC) at merge
8 — SEMANTIC merge.** One textual conflict, in the `with` clause:
`Aclida.CLI.Validation.Typed_Rules` (RB, needed for the `Rules` rename) vs
`Aclida.Errors` (RC, needed for `Aclida.Errors.Get_Message` on the result's
error). Kept **both** withs. The body then keeps RB's evaluation tests and
helpers (`Condition_True`, `Rule_Succeeds` / `Rule_Fails` on `Rules.Evaluate`)
AND RC's result-based validation helpers (`Validation_Fails`,
`Validation_Error_Message` over `Args.Validate` +
`Validation_Results.Is_Failure` / `Get_Error`). RB's rewrite intentionally
replaced the old compile-only routines with evaluation tests (and the regex
negative probe), so those are absent by design; all 77 of RB's tests and all
of RC's non-compile-only tests are present.
- **`aclida_env_tests.adb` (W3-RG test × W3-RC API) at merge 8 — semantic,
not textual.** W3-RG added `Args.Validate (Opt);` as a procedure call, but
W3-RC changed the dispatching `Validate` to return
`Aclida.CLI.Types.Validation_Result` (the test crate then failed to compile:
`function name found in procedure call`). Migrated the call to capture the
result and assert `not Validation_Results.Is_Failure (...)`, matching the
pattern RC used elsewhere; no assertion weakened.
- **`docs/features.md` (W3-RF × W3-RC).** Auto-merged, no marker; verified
both notes survive — RC's `Validation-result migration (Track 2 A34)`) and
RF's ``Help-hint removal (Track 2 A30)``, alongside all earlier notes.
- **`docs/requirements-migration-map.md`.** Not touched by any W3 line; no
conflict. `gmake validate-reqs` regenerated it with no diff.

### Non-conflicting multi-line files reviewed

- `libs/cli/src/aclida-cli-commands-root_command.adb` (W3-RG × W3-RC):
verified both W3-RG's `Run_Provider_Name` plumbing / provider-named source
note and W3-RC's result-based `Validate` at the Last_Wins steps and the
normal validation step are present; the library builds clean.
- `libs/cli/tests/scripts/run-all-backends.sh` (W3-RB + the pre-existing
help-surface probe): verified both `check_help_surface.sh` and
`check_string_regex.sh` run after each backend's AUnit suite.
- The five W3 test files that were not formatter-clean (RA/RD/RE/RB/RC) were
formatted by `gmake format` and committed as `857aa33` (formatting only).

### Gates (full integration gate, incl. `gmake report`)

1. **Builds** — every library crate debug **and** release (`libs/cli`,
`libs/docgen`, `libs/style`, `libs/reflow`, `libs/common`,
`libs/aclida_terminal`): all `Success`, **0 aclida compiler messages**.
Every example: debug on all five backends through
`run_e2e.sh --all-backends`, and **all 35 example / example-aggregate crates
build in release** (`alr build --release`, 0 failures).
2. `gmake format && git diff --exit-code`: **clean** (after `857aa33`).
3. `gmake test`: cli **2067**, docgen 311, style 182, reflow 87, common 90,
terminal 28 — 0 failures / 0 errors, exit 0.
4. `libs/cli/tests/scripts/run-all-backends.sh`: `ok` on all five — standard /
wide_string / wide_wide_string / vss / uxstring, **2067 tests each, 0 failed /
0 errors**; each backend runs the help-surface probes (positive
`rendered_bytes=91` + size gate + 8 negative probes) and the string-regex
absence probe (`Constraint_Builder has no Matches` and
`no Matches_Regex`). Manifests restored.
5. `tools/run_e2e.sh --all-backends`: `TERM=dumb` — 136 `ok`, 4 `skip`,
0 `FAIL`; `TERM=xterm-256color` — 136 `ok`, 4 `skip`, 0 `FAIL`; both exit 0.
6. `gmake validate-reqs`: exit 0 — `57 file(s): 0 error(s), 1 warning(s)`,
violations 0, 707 statements. `gmake trace-check`: exit 0 —
`code_inventory.json: 107 packages`; `test_inventory.json: 126 packages,
2620 checks`; 52 files, 0 errors / 0 warnings. `gmake check-workflow`: exit 0.
`regen_pot.sh --check --no-build`: up to date.
7. **`gmake report`: exit 0.** Coverage (`stmt+mcdc`, GNATcoverage FSF 26.2):
**fully_covered 20960, partially_covered 1520, not_covered 3424,
undetermined 0** (exempted 0, disabled 0) — **≈80.9 %** fully covered (up from
W2-INT4's ≈80.3 %: 20777 / 25883); the report ends with `obligations: 7 of 19
need human review`.
8. `tools/prove.sh cli -- -k --mode=flow`: exit 1 (the known KI-039 legality
errors), **error set not grown vs `f0f3743`** — 1303 error lines on both the
merged tree and `f0f3743` (run in a temporary detached worktree), and the
normalized error sets are **identical** (300 unique normalized error lines,
`diff` empty). No `pragma Assume`, no suppressed check.

### Open points

- All eight W3 lines and the W3 review run state are integrated; no W3 branch
remains to merge.
- KI-039 remains red at the unchanged error set (SPARK legality, not the
legacy help surface); KI-040 remains as recorded.
- The one `W-RS3` requirements warning on `llr_1_cmd.yaml:319` remains
pre-existing and unfixed.
