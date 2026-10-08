# W2-RE report — prerequisite `*_Equals` value in the translated message (T11)

Packet: `workflow/track2-review-campaign/W2-RE-packet.md`
Branch: `track2/w2-re-prereq-i18n` (base `track2/w2-review`, `d241dd8`)
Status: **all five gates green** — commit `fix(i18n): ...` on this branch.

Finding: `opus:F18` / T11 in `workflow/track2-review-campaign/W2-triage.md`.

---

## 1. Root cause (investigated on the unmodified tree)

`libs/cli/src/aclida-cli-prerequisites.adb` `Default_Message` (old lines
~147-160 and ~201-214) routed the two value-comparison prerequisite kinds
through the *presence* msgids and dropped the expected value from the seam
request:

- `Metadata_Key_Equals` sent msgid `"the command '{0}' requires the metadata
  '{1}'"` with two params `[Command_Name, Key]`. The expected value was
  rendered only by the untranslated `Default` tail (`… & "' = '" &
  Metadata_Equals_Value`), so a translator could never see or translate it.
- `Environment_Variable_Equals` sent the byte-identical msgid of
  `Environment_Variable_Present` (`"the command '{0}' requires the
  environment variable '{1}'"`) with two params. This both hid the expected
  value and made the two kinds indistinguishable to a translator (gettext
  keys on `(msgctxt, msgid)`, and the context is `"error"` for both).

FUNC-I18N-004 puts positional substitution on the host, so the value must
travel as a parameter of a *distinct* template.

## 2. Tests first (baseline failure on the unmodified body)

New test `Test_Prerequisite_Equals_Callback_Params_Include_Expected_Value`
added to `libs/cli/tests/src/aclida_i18n_tests.{ads,adb}` (it reuses the
suite's `Substituting_Translate` / recording seam and `Make_Prereq_Context`),
tagged `--@covers llr_2_cmd_prerequisites.4 llr_16_i18n.4` and
`@relation(FUNC-I18N-004)`. It drives both `*_Equals` builders with a
mismatched value and asserts, per kind: the value-bearing msgid, that the
msgid differs from the matching presence msgid, `Param_Count = 3`, and
`Params (1..3) = (command, requirement, expected value)`, plus that the
rendered failure names the expected value.

Run against the restored base body (before any source fix):

```
FAIL Test_Prerequisite_Equals_Callback_Params_Include_Expected_Value
    The metadata-equals msgid shall be the value-bearing template, got 'the command '{0}' requires the metadata '{1}''
    at aclida_i18n_tests.adb:1411

Total Tests Run:   1981
Successful Tests:  1980
Failed Assertions: 1
Unexpected Errors: 0
```

(The AUnit fixture stops the procedure at the first failed assertion; the
environment-equals assertions are the next lines and fail for the same
reason on the base.)

## 3. Fix

`libs/cli/src/aclida-cli-prerequisites.adb`, the two `*_Equals` branches of
`Default_Message`:

```ada
when Metadata_Key_Equals =>
   I18n_Calls.Tr_Template
     (Msgid   => "the command '{0}' requires the metadata '{1}' = '{2}'",
      Ctxt    => "error",
      Params  => [Command_Name, Item.Metadata_Equals_Key, Item.Metadata_Equals_Value],
      Default => …  --  unchanged

when Environment_Variable_Equals =>
   I18n_Calls.Tr_Template
     (Msgid   => "the command '{0}' requires the environment variable '{1}' = '{2}'",
      Ctxt    => "error",
      Params  => [Command_Name, Item.Environment_Equals_Name, Item.Environment_Equals_Value],
      Default => …  --  unchanged
```

`Default` (the no-callback identity composition) is byte-identical to before;
the seam comment was updated to say the value is now a third slot. The
environment-*present* branch is untouched and keeps its own msgid.

### Files changed

| File | Change |
|---|---|
| `libs/cli/src/aclida-cli-prerequisites.adb` | two `*_Equals` msgids gain `= '{2}'`; params gain the expected value; comment |
| `libs/cli/tests/src/aclida_i18n_tests.ads` | new test declaration |
| `libs/cli/tests/src/aclida_i18n_tests.adb` | new test body + suite registration |
| `libs/cli/po/aclida_cli.pot` | regenerated (state below) |

### Requirement id

`llr_2_cmd_prerequisites.4` (FUNC-CMD-019, "default informative message based
on the prerequisite type") — the statement text already requires an
informative default per kind, so no LLR/HLR edit was needed;
`requirements/conops.md` untouched. `llr_16_i18n.4` (FUNC-I18N-004, params
AS-IS) is the seam contract the test also covers.

## 4. GATE 4 — `.pot` regeneration and state of the diff

Regenerated with `tools/i18n_extract/scripts/regen_pot.sh` (the extractor
spawned from the prebuilt tool; see the environment note in §5), then linted.

The regenerated catalogue diff is:

- **Changed (the fix):** `"the command '{0}' requires the metadata '{1}'"`
  → `"the command '{0}' requires the metadata '{1}' = '{2}'"`, and
  `"the command '{0}' requires the environment variable '{1}'"`
  → `"… = '{2}'"`; the `*_Equals` call-site refs move to
  `src/aclida-cli-prerequisites.adb:206` and `:152`.
- **Removed:** the old metadata msgid (replaced by its `= '{2}'` form). No
  other msgid is removed; the environment-*present* msgid stays (it is now
  reachable only from the present branch).
- **Unrelated drift (pre-existing, not introduced by this change):** the
  committed catalogue was stale relative to the base branch sources — one
  new msgid `"option '{0}' does not take a value"`
  (`src/aclida-cli-parsing-parser.adb:59`) and line-reference refreshes across
  `aclida-cli-commands-root_command.adb`, `aclida-cli-help.adb` and
  `aclida-cli-parsing-parser.adb`. These are emitted by the extractor from the
  current sources and are included so the committed `.pot` is in sync
  (FUNC-I18N-006).

`tools/lint_messages.sh` exits 0 with one **pre-existing** SimpleEnglish
warning (present identically on the committed base `.pot`):

```
warning: [error] 'only one of the options {0} may be given': banned_modal: may
1 SimpleEnglish warning(s) in .../libs/cli/po/aclida_cli.pot
```

No new lint finding is attributable to this change.

## 5. Gate tails

### G1 — `cd libs/cli && alr build`

```
   [gprlib]       aclida_cli.lexch
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 17.35 seconds.
```

Zero Ada compiler messages. The only diagnostics in the full log are the
pre-existing `shared.gpr:3:09: warning: there are no sources of language "Ada"
in this project` project warning and the `[Ada] aclida-cli-errors.adb` echo
line (matched by an `error`-substring grep); neither is a compiler message on
a unit. `aclida-cli-prerequisites.adb` compiled clean.

### G2 — `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`

```
Total Tests Run:   1981
Successful Tests:  1981
Failed Assertions: 0
Unexpected Errors: 0
```

### G3 — `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`

```
Successful Tests:  1981
Failed Assertions: 0
Unexpected Errors: 0
ok: backend wide_wide_string — 1981 tests passed

=== summary ===
ok  uxstring
ok  wide_wide_string
```

### G4 — `tools/i18n_extract/scripts/regen_pot.sh` + `tools/lint_messages.sh`

```
i18n_extract:  210 framework entries,  44 application-catalogue sites
regen_pot.sh: wrote libs/cli/po/aclida_cli.pot
```

```
warning: [error] 'only one of the options {0} may be given': banned_modal: may
1 SimpleEnglish warning(s) in .../libs/cli/po/aclida_cli.pot
exit=0 (pre-existing, see §4)
```

### G5a — `gmake validate-reqs`

```
status undetermined (meta.status_note): 0
violations: 0
map written: .../docs/requirements-migration-map.md
uv run ... reqs trace --complete --layers CONOPS,HLR,LLR --chain .../requirements/trace_chain.yaml
52 file(s): 0 error(s), 0 warning(s)
```

### G5b — `gmake trace-check`

```
.../obj/analysis/test_inventory.json: 122 packages, 2533 checks from 4 inventories
uv run ... reqs trace --complete --chain .../requirements/trace_chain.yaml
52 file(s): 0 error(s), 0 warning(s)
```

## 6. Environment note (extractor / tracer builds, no repo pins touched)

`regen_pot.sh` builds the `i18n_extract` tool from source on first use. On
this host (macOS 27 / Xcode 27), that build is red for a pre-existing reason
unrelated to this change: its `alire.lock` resolves `gnat_native=15.1.2`,
whose gcc emits `-mmacosx-version-min=18.0`, and Apple clang 21 rejects
`18.0`. `gprbuild` then leaves missing/corrupt objects in the shared
`libadalang` / `langkit_support` / `libgpr2` build caches, which also broke
`gmake trace-check`'s `ada_tracer` build.

Workarounds used (environment only; no `alire.toml`, lockfile or dependency
pin was edited):

- Ran `regen_pot.sh --no-build` with the already-built extractor binary from
  the main checkout copied into the gitignored `tools/i18n_extract/bin/`.
- Ran the tracer build with `MACOSX_DEPLOYMENT_TARGET=26.0`, which makes the
  15.1.2 gcc emit a deployment target the Xcode-27 assembler accepts and
  matches the prebuilt `langkit_support` objects; a second invocation linked
  the recovered objects and `trace-check` passed.

These are host toolchain issues on the base tree, not regressions from this
change; the base branch would fail identically without the env var.

## 7. DO NOT compliance

- No hooks, execution, validation, help, `Run_Core` or prerequisite-outcome
  record shape touched; the change is confined to `Default_Message`'s two
  `*_Equals` seam calls.
- No merge/rebase/push, `main` untouched, `requirements/conops.md` untouched,
  no `config/*_config.*`, no `alire.toml` or lockfile edits.
- No `pragma Assume`, `Annotate … Assume`, suppressed checks,
  `Warnings (Off)`, exception handlers, or `Ada.Text_IO`.
- No test deleted, skipped or weakened; the new test is a strict addition and
  was shown red on the unmodified body before the fix.
