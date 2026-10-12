# PROV-SENS report — provider-reported sensitivity is honoured

Worker: PROV-SENS. Worktree `~/.paseo/worktrees/17iq30tk/track2-prov-sens`,
branch `track2/prov-sens`, base `d1372c9` (W4-RE2 integration head).
Human decision **A79** (2026-10-12): fix the library defect now; library
changes authorised for this defect only. Commit: **`3cabcaf`**
(`fix(cli): honour provider-reported sensitivity in every masking path`).

Serena: `activate_project` succeeded and the Ada language server initialised
(`Active language servers: ada`); symbol lookup, reference search and edits used
Serena.

## Outcome

The defect is fixed. `Bind_Config_Providers` now consults
`VP.Is_Sensitive (Result)` and propagates the provider's flag to the bound
argument, so every masking path redacts a provider-marked secret even when the
application did **not** declare the argument sensitive. Two AUnit tests fail on
the base code and pass after; the `.pot`, requirements, trace and proof gates
are as recorded below.

## 1. Requirement — cited, not added

A statement already covers the behaviour, so none was added:

- **`llr_20_shell.14`** (`requirements/llr/llr_20_shell.yaml`, legacy
  `FUNC-SHELL-003-E`): *“When a `Lookup` returns a **Found** result marked
  `Sensitive` (or the target argument is itself marked sensitive), the framework
  shall suppress the raw value in every message it emits …”*.

The statement carried `verification: review` with a `TEST-GAP` justification
(“no test routine cites the statement after the `--@covers` rewrite”). Since the
fix closes that gap, its verification method was changed to `test` and the
stale justification removed, with the A79 provenance recorded in `meta`:

```yaml
    verification: test
    …
    meta:
      …
      decision: "A79 (human, 2026-10-12): provider-reported sensitivity is honoured (W4-RE1 finding); the test-gap note is closed by the provider-sensitive masking tests"
```

`gmake validate-reqs`: **0 errors** (57 files; the single `W-RS3` warning is
pre-existing in `llr_1_cmd.17`). The migration map was regenerated
(`docs/requirements-migration-map.md`, 0 violations) and carries the A79 note
in the `.14` row.

Why not add a new statement: the task said cite the covering statement if one
exists. Citing it mechanically (`--@covers`) while it stayed `review` is a
trace error (`E-TRACE-METHOD`, see §6), so the honest closure was to promote
the verification method the test now satisfies — the same one-field edit the
statement's own `TEST-GAP` note anticipated.

## 2. Test first — before and after

Two tests added to `libs/cli/tests/src/aclida_value_providers_tests.adb`,
through the public API only (`Register_Value_Provider`, `Run_Captured`). In
both, the provider returns `Make_Found (…, Sensitive => True)` and the argument
is **not** declared sensitive (`Create_Option` without `Sensitive`). They reuse
the existing `Stub_Provider`, `Reject_Port_12345` validator and
`Aclida_Integration_Support.Run_Captured`.

- `Test_Provider_Sensitive_Conversion_Masked` — the sensitive value
  `s3cr3t-not-a-number` fails integer coercion.
- `Test_Provider_Sensitive_Validator_Masked` — `12345` coerces, then the
  registered validator rejects it.

**Before** (fix `root_command.adb` stashed, tests kept; standard backend):

```
FAIL Test_Provider_Sensitive_Conversion_Masked
    the raw sensitive value must not leak: error: value 's3cr3t-not-a-number' is not an integer in the range 0 .. 65535
  = note: the value of '--port' comes from the configuration provider 'stub- 1'
FAIL Test_Provider_Sensitive_Validator_Masked
    the validator text must not leak: error: port 12345 is not allowed
  = note: the value of '--port' comes from the configuration provider 'stub- 1'
Failed Assertions: 2   Unexpected Errors: 0
```

**After** (fix restored): the two diagnostics become
`error: the value of '--port' is not valid` and
`error: value of --port rejected by validation`, each with the provider source
note and no raw value; `Args.Is_Sensitive (Opt)` is true. Full CLI suite
**2165/2165**, `Failed Assertions: 0`, `Unexpected Errors: 0`.

## 3. Fix and semantics

**Semantics (chosen and stated):** a `Found` provider result marked
`Sensitive => True` marks the **target argument sensitive for the rest of the
run** — the same persistent `Sensitive` flag an application sets at declaration
time (`Create_Option (Sensitive => True)`) and the same flag the environment
path already uses (`llr_17_env.23/.24`). It is *not* a per-occurrence flag.
This is deliberately consistent with how env sensitivity works today: the flag
lives on the entity, and every masking path already keys off
`Args.Is_Sensitive`. Because provider binding is `Unset`-gated, no CLI/env
value can coexist with the provider's value on the same argument, so marking
when the provider binds is equivalent to marking at declaration time.

**Changes** — all in `libs/cli/src/aclida-cli-commands-root_command.adb`:

1. `Bind_Source_Elements` gained `Sensitive : Boolean := False` (existing env
   callers unchanged) and, before binding, does
   `if Sensitive and then not Args.Is_Sensitive (Entity) then
   Args.Set_Sensitive (Entity.all, True); end if;`.
2. The provider call site passes `Sensitive => VP.Is_Sensitive (Result)`.
3. The coercion-failure branch for provider values (empty `Env_Var`) emits a
   new translatable generic `"the value of '{0}' is not valid"` naming only the
   argument long name (`Display_Name`) and keeps the provider source note;
   non-sensitive provider values keep the rich coercion message verbatim.
4. The option-validation loop's sensitive branch now covers
   `Value_Source.Configuration_Provider` in addition to `Environment`, and
   names the argument (`Display_Name`) for provider values instead of the empty
   env-variable name — the A48 generic `"value of {0} rejected by validation"`
   (same msgid, no new message). The env path keeps naming the variable.

No exceptions as control flow; `String_Type` only; `-gnatwe` clean (the fix was
built with the crate's `-gnata -gnatwe -gnatyM120` switches). `gmake format`
is a no-op on the committed tree.

The new msgid is in the catalogue: `libs/cli/po/aclida_cli.pot` regenerated
(line-reference refresh plus `"the value of '{0}' is not valid"`);
`regen_pot.sh --check --no-build` reports up to date. `lint_messages.sh` keeps
only its pre-existing `banned_modal: may` warning (different msgid).

## 4. Example — dotenv

`libs/cli/examples/value-provider-dotenv/src/dotenv_app.ads` and
`libs/cli/examples/value-provider-dotenv/tests/value_provider_dotenv.md`.

The provider already marks `DB_PASS` `Sensitive => True`
(`dotenv_provider.adb:106-110`). The `.ads` comment now states that the
provider's flag is propagated to the bound argument.

**Deviation, with reason.** The instruction was to remove the app-side
`Sensitive => True` on `Db_Pass_Opt` if the README teaches provider
sensitivity. I kept the declaration, because removing it regresses the merged
tree: W4-RE1's accepted C11 golden adds `--db-pass hunter2` →
`db-pass = <redacted> (source: CLI)` (`W4-RE1-report.md:126-135`), and W4-RE1's
own revert proof records that with `Sensitive => False` on `Db_Pass_Opt`
*“the run prints the value and the golden fails”* (`W4-RE1-report.md:147-154`).
A command-line `--db-pass` never consults the provider, so the provider flag
cannot mask it — only the argument's own `Sensitive` flag can. Dropping the
declaration would therefore break both the base CLI-override golden scenario
and W4-RE1's new one on merge. Keeping it (plus this fix) makes both surfaces
correct: CLI values are masked by the declaration, provider values are masked
by the provider flag. That the provider flag *alone* is honoured is isolated
by the two AUnit tests, where the application never declares the option
sensitive. The `.adb` `Report` (W4-RE1's file) was not touched, so the branches
merge textually and behaviourally.

The dotenv golden passes (standard, xterm and dumb): `db-pass` `<redacted>`,
no secret.

## 5. Gate results

| # | Command | Result |
|---|---------|--------|
| 1 | `gmake build` (debug) | exit 0, 0 compiler messages |
| 2 | `cd libs/cli && alr build --release` | exit 0, 0 compiler messages (18.6 s, real rebuild) |
| 3 | `gmake test` | exit 0 — cli **2165**, docgen 311, style 182, reflow 87, common 90, terminal 28; 0 failed / 0 unexpected each |
| 4 | `run-all-backends.sh` | exit 0 — standard, wide_string, wide_wide_string, vss, uxstring: **2165/2165** each + surface/regex/context probes |
| 5 | `tools/run_e2e.sh --all-backends` `TERM=xterm-256color` | exit 0 — **156 ok**, 0 fail |
| 6 | `tools/run_e2e.sh --all-backends` `TERM=dumb` | exit 0 — **156 ok**, 0 fail |
| 7 | `gmake format && git diff --exit-code` | exit 0 — no drift on the committed tree |
| 8 | `gmake validate-reqs` | exit 0 — 57 files, 0 errors, 1 pre-existing warning; migration 0 violations |
| 9 | `gmake trace-check` | exit 1 — exactly `E-TRACE-UNCOVERED llr_20_shell.32` (the expected pre-existing gap) |
| 10 | `regen_pot.sh --check --no-build` | exit 0 — `aclida_cli.pot is up to date` (230 framework entries) |
| 11 | `tools/prove.sh cli -- -k --mode=flow` | exit 1 (KI-039) — **1305 diagnostic lines / 1303 errors / 300 unique error-only `(file, message)`** (baseline 300; 302 unique all-kind) |

### Proof detail

The 300 error-only unique `(file, message)` count equals the recorded
`448ca2f` baseline; the all-kind count is 302 (1 `medium`, 1 `warning`, both
pre-existing). The touched unit `aclida-cli-commands-root_command.adb` is
`SPARK_Mode => Off`, and its only flow diagnostics are the pre-existing
`instantiation error at spark-containers-formal-unbounded_vectors.ads:70/1016`
rows (stable messages). No new unique error.

## 6. Trace note

`gmake trace-check` initially produced two `E-TRACE-METHOD` errors because the
new tests cited `llr_20_shell.14`, whose verification was `review`. Promoting
the statement to `verification: test` (the change its own `TEST-GAP` note
described) removed them; the gate now reports only the baseline
`llr_20_shell.32` (`E-TRACE-UNCOVERED`, a `could`-priority shell-backend
requirement unrelated to this fix).

## 7. Files and commit

| File | Change |
|------|--------|
| `libs/cli/src/aclida-cli-commands-root_command.adb` | `Bind_Source_Elements` `Sensitive` parameter + `Set_Sensitive`; provider call site; masked coercion diagnostic; provider source in the validator mask |
| `libs/cli/tests/src/aclida_value_providers_tests.adb` | two `--@covers llr_20_shell.14` tests + suite registration |
| `requirements/llr/llr_20_shell.yaml` | `.14` verification `review` → `test`, A79 `meta.decision` |
| `docs/requirements-migration-map.md` | regenerated (A79 note) |
| `libs/cli/po/aclida_cli.pot` | new msgid + line-reference refresh |
| `libs/cli/examples/value-provider-dotenv/src/dotenv_app.ads` | comment: provider flag now propagated |

Commit **`3cabcaf`** on `track2/prov-sens`; nothing merged, rebased or pushed.
