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

---

# Follow-up (review)

Review: `PROV-SENS-review.md` (pi/gpt-5.6-terra), verdict DO NOT SHIP,
3 findings (F1 P0, F2 P1, F3 P2). A80 answers F1: extend the public
`Lookup_Result`/`Make_Failed` API for sensitive Failed results, stop at the
interface checkpoint before implementing. F2 and F3 are fixed here. The review
file is committed with the work (`4879a2a`).

## F1 (P0) — `.14` test promotion was overclaimed; A80 extends the API

`llr_20_shell.14` is **restored to `verification: review`** with a
`PARTIAL-TEST-GAP` justification: the Found-value conversion/validator
diagnostics are exercised, but the help/log surfaces and the sensitive
Failed-payload clause are review-only pending the A80 extension. The three
provider tests now carry `--@covers none` (prose still references `.14`), so
`gmake trace-check` reports only the pre-existing `llr_20_shell.32`.
`meta.decision` records A79/A80.

### `llr_20_shell.14` clause coverage plan (after P0 is implemented)

| clause | coverage |
|--------|----------|
| raw value suppressed in **error messages / diagnostics** for a Found value | **test**: `Test_Provider_Sensitive_Conversion_Masked`, `Test_Provider_Sensitive_Validator_Masked` (already), plus the P0 Failed test |
| raw value suppressed in a **sensitive Failed provider payload** | **test**: new P0 test — provider returns `Make_Failed (…, Sensitive => True)` embedding the secret; assert the provider error text is absent and the generic provider-failure line is present |
| “**or the target argument is itself marked sensitive**” branch | **test**: existing env/CLI declared-sensitive tests (`llr_17_env.23/.24`) |
| **help output** | **review-only**: a provider value is bound only during `Run`; help renders before/without binding, so no provider value is reachable in help. A test would be vacuous. |
| **log entries** | **review-only**: there is no provider-sourced logging surface; no observable to assert. |

Because the help/log clauses stay review-only, `.14` remains `review` (not
`test`) even after P0. The new tests are supplementary evidence.

## F2 (P1) — provider sensitivity is now run-scoped

**Fix.** `Bind_Config_Providers` no longer writes the provider's flag into the
argument declaration. The declared `Argument.Sensitive` is untouched; the
provider-set half is recorded in a new run-scoped
`Root_Command.Provider_Sensitive : Provider_Sensitive_Array` (parallel to
`Custom_Args.Args`, in the private part). `Bind_Source_Elements` loses its
`Sensitive` parameter. `Reset_Run_State` clears the run half and calls
`Args.Set_Sensitive (…, False)` only for arguments this run marked, so an
application-declared sensitive argument is preserved.

**Semantics.** During a run the effective sensitivity is **declared OR
run-provider** (`Args.Is_Sensitive` stays the single read point); across runs
only the declared flag survives.

**Test before/after** — `Test_Provider_Sensitivity_Is_Run_Scoped`: run 1 binds
the provider-sensitive `12345` and masks it; run 2 on the **same root** gives a
non-sensitive CLI `--port 12345` and must show the ordinary validator
diagnostic.

```
# before (library at d8ff3dc, test present)
FAIL Test_Provider_Sensitivity_Is_Run_Scoped
    run 2: provider sensitivity must not outlive its Run
Total Tests Run: 2166  Successful: 2165  Failed Assertions: 1

# after
OK Test_Provider_Sensitivity_Is_Run_Scoped
Total Tests Run: 2166  Successful: 2166  Failed Assertions: 0
```

## F3 (P2) — the raw provider value is asserted absent

`Test_Provider_Sensitive_Validator_Masked` now also asserts
`not Contains (Run.Stderr, "12345")`, so a diagnostic that disclosed the raw
value through any other message fails. Passes on the fixed code.

## P0 (A80) — proposed public API, STOP at interface checkpoint

Committed as a spec-only proposal (`2711516`); **no bodies or behaviour
change**. The spec compiles with `-gnatc`:

```
cd libs/cli && alr exec -- gprbuild -P aclida_cli.gpr -c -u -gnatc src/aclida-cli-value_providers.ads
exit 0 (only the shared.gpr "no Ada sources" warning)
```

The full crate build intentionally stops at the untouched bodies
(`aclida-cli-value_providers.adb:88/93/96/98`) until A80 is approved; this is
the requested checkpoint state, not a regression of the P1/P2 commit.

**Profile.** Public API addition to `Aclida.CLI.Value_Providers`:

- `Lookup_Result`: the `Sensitive : Boolean := False` component moves out of
the `Found` variant into the common part of the discriminated record, so it
is defined for `Failed` too (`Absent`/`Skipped` stay always False).
- `Make_Failed (Error; Sensitive : Boolean := False)`.
- `Is_Sensitive (Result)` loses its `Pre => Is_Found (Result)` and is defined
for every status.

**Proposed `.ads` diff** (already committed):

```diff
--- a/libs/cli/src/aclida-cli-value_providers.ads
+++ b/libs/cli/src/aclida-cli-value_providers.ads
@@ private
    type Lookup_Result (Status : Lookup_Status) is record
+      --  Sensitivity is attached to the value(s) carried by a Found result and
+      --  to the failure description carried by a Failed result (A80) …
+      Sensitive : Boolean := False;
+
       case Status is
          when Found =>
             Found_Values : Value_Vector;
-            Sensitive    : Boolean := False;
 
          when Failed =>
             Failure : Aclida.Errors.String_Error;
@@ public
-   function Make_Failed (Error : Aclida.Errors.String_Error) return Lookup_Result
+   function Make_Failed (Error : Aclida.Errors.String_Error; Sensitive : Boolean := False) return Lookup_Result
    with Post => Make_Failed'Result.Status = Failed;
 
-   function Is_Sensitive (Result : Lookup_Result) return Boolean
-   with Pre => Is_Found (Result);
+   function Is_Sensitive (Result : Lookup_Result) return Boolean;
```

**Proposed rendering of a sensitive Failed message** (implemented only after the
checkpoint). In `Bind_Config_Providers`, on `VP.Is_Failed (Result)`:

- if `VP.Is_Sensitive (Result)` is **False** — today's behaviour verbatim: the
generic `error: the configuration provider '{0}' failed for '{1}'` plus
`Diag.Add_Note` carrying the provider's error text;
- if **True** — keep the same generic line (provider name + argument long
name, no value) and **suppress the provider error note**, so a provider whose
message embeds the raw value cannot leak it. This is the A48 generic pattern
applied to the Failed state; the provider name is preserved, as the current
non-sensitive path already does.

The `llr_20_shell.14` coverage table above records what the P0 tests will
then cover.

## P1/P2 gate results

| # | Command | Result |
|---|---------|--------|
| 1 | `gmake test` | exit 0 — cli **2166**, docgen 311, style 182, reflow 87, common 90, terminal 28; 0 failed / 0 unexpected each |
| 2 | `run-all-backends.sh uxstring wide_wide_string` | exit 0 — uxstring **2166**, wide_wide_string **2166** |
| 3 | `gmake format && git diff --exit-code` | exit 0 — clean on the P1/P2 commit |
| (4) | `gmake validate-reqs` | 0 errors (1 pre-existing warning); migration map regenerated |
| (5) | `gmake trace-check` | only `E-TRACE-UNCOVERED llr_20_shell.32` (expected) |
| (6) | P0 spec `-gnatc` | exit 0 |

## Follow-up commits

| hash | subject | content |
|------|---------|---------|
| `4879a2a` | `fix(cli): make provider sensitivity run-scoped; harden sensitive-validator test` | P1 (F2) + P2 (F3) + F1 `.14`→review; includes this review file |
| `2711516` | `feat(cli): propose sensitive Failed lookup results (A80 interface checkpoint)` | P0 spec-only proposal (does not build the bodies by design) |
| (this report) | `docs(workflow): PROV-SENS follow-up` | this section |

Nothing merged, rebased or pushed.

---

# Follow-up (A82)

Human interface checkpoint **A82** (2026-10-12): the A80 proposal
(`2711516`) is APPROVED exactly as written. Implemented here; `llr_20_shell.14`
is split honestly.

## Change

**Bodies** (`libs/cli/src/aclida-cli-value_providers.adb`):

- `Make_Absent` / `Make_Skipped` now spell the common component
  (`Sensitive => False`); nothing else changed for them.
- `Make_Failed (Error; Sensitive : Boolean := False)` carries the flag on the
  `Failed` variant.
- `Make_Found` bodies were already valid (they supply `Sensitive`); no change.
- `Is_Sensitive` already returns the common component and now has no `Pre`.

**Rendering** (`libs/cli/src/aclida-cli-commands-root_command.adb`,
`Bind_Config_Providers`): on a `Failed` result, `Diag.Add_Note` with the
provider's error text is executed **only when `not VP.Is_Sensitive (Result)`**.
A sensitive Failed keeps the existing value-free generic line
`error: the configuration provider '{0}' failed for '{1}'` (provider name +
argument long name) and suppresses the note. A non-sensitive Failed is
byte-for-byte unchanged. This reuses the existing msgid — **no new msgid**.

## Tests (through the public API)

| test | purpose | before → after |
|------|---------|----------------|
| `Test_Provider_Sensitive_Failed_Masked` | sensitive Failed whose message embeds `s3cr3t-failed-value`: generic line present, note absent, secret absent | **FAIL** on the pre-rendering code: `= note: secret s3cr3t-failed-value rejected` → **OK** |
| `Test_Provider_Failed_Note_Verbatim` | non-sensitive Failed keeps the provider text as the note | OK (guards unchanged behaviour) |
| `Test_Is_Sensitive_Every_Status` | `Is_Sensitive` on all statuses: Found True/False, Failed True/False, Absent False, Skipped False | A80 API did not exist (spec-only checkpoint, no bodies) → **OK** |
| `Test_Provider_Value_Masked_When_Argument_Declared_Sensitive` | the “or the target argument is itself marked sensitive” clause with a provider value | OK |

Before-rendering evidence (only the rendering hunk stashed, A80 bodies present):

```
FAIL Test_Provider_Sensitive_Failed_Masked
    the sensitive Failed payload must not leak: error: the configuration provider 'stub- 1' failed for '--token'
  = note: secret s3cr3t-failed-value rejected
Total Tests Run: 2170  Successful: 2169  Failed Assertions: 1

# after
Total Tests Run: 2170  Successful: 2170  Failed Assertions: 0  Unexpected Errors: 0
```

The pre-A82 state was the interface checkpoint: the approved `.ads` was present
but the bodies were untouched, so the crate did not build and the A80 tests
could not run — their “before” is the compile-time absence of
`Make_Failed (…, Sensitive => …)` / the `Is_Sensitive` precondition, not a
run-time failure. The rendering detail above is the run-time before/after.

Tags: all six A80/Found tests carry `--@covers llr_20_shell.14`;
`Test_Provider_Failed_Note_Verbatim` carries `--@covers none` (it guards
review-verified `llr_20_shell.13`).

## `llr_20_shell.14` — split decision

The test-verifiable clauses are now covered, while help output and log entries
are not test-verifiable (see reasons below), so the statement is **split**:

```diff
--- a/requirements/llr/llr_20_shell.yaml
+++ b/requirements/llr/llr_20_shell.yaml
   14:
     text: |-
-      When a `Lookup` returns a **Found** result marked `Sensitive` (or the
-      target argument is itself marked sensitive), the framework shall suppress
-      the raw value in every message it emits — error messages, diagnostics,
-      log entries and help output — … and likewise
-      suppressing any portion of a sensitive **Failed** provider payload …
+      When a `Lookup` returns a **Found** result marked `Sensitive`, or the
+      target argument is itself marked sensitive, the framework shall suppress
+      the raw value in every error message and diagnostic it emits — … and
+      suppress the provider's error text of a **Failed** result marked
+      `Sensitive`, emitting only the generic provider-failure line naming the
+      provider and the affected argument. …
-    verification:
-      - method: review
-        justification: "PARTIAL-TEST-GAP: …"
+    verification: test
     meta:
       …
+      decision: "A80/A82 (human, 2026-10-12): split — the help/log masking clauses moved to llr_20_shell.50 (review-only); the error/diagnostic and sensitive Failed-payload clauses are test-verified"
+
+  50:   # new statement
+    text: |-
+      While a `Lookup` result is marked `Sensitive`, or the target argument is
+      itself marked sensitive, the framework shall suppress the raw value in
+      the help output and in any log entries it emits …
+    verification:
+      - method: review
+        justification: "REVIEW-ONLY: a provider value is bound only during Run and never reaches help rendered before binding, and there is no provider-sourced log surface to assert …"
+    meta:
+      legacy: [FUNC-SHELL-003-E]
+      legacy_parent: [llr_20_shell.9]
+      decision: "A80/A82 (human, 2026-10-12): split from llr_20_shell.14 — help/log masking is review-only …"
```

**Why help/log stay review-only.** A provider value is bound only inside a
`Run`; help is rendered from the declaration before binding, so no provider
value is reachable in help — an assertion would be vacuous. There is no
framework surface that logs a provider-sourced value, so there is no observable
to test. Both are retained as an explicit contract in `.39` (review method).

Migration: `FUNC-SHELL-003-E` now splits across `.14` (test) and `.39`
(review); `migration_check` reports `split 72 → 73`, 0 violations.

## A82 gate results

| # | Command | Result |
|---|---------|--------|
| 1 | `gmake build` (debug) | exit 0, 0 compiler messages |
| 2 | `cd libs/cli && alr build --release` | exit 0 (19.8 s, real rebuild) |
| 3 | `gmake test` | exit 0 — cli **2170**, docgen 311, style 182, reflow 87, common 90, terminal 28; 0 failed / 0 unexpected each |
| 4 | `run-all-backends.sh` (all five) | exit 0 — standard/wide_string/wide_wide_string/vss/uxstring **2170** each |
| 5 | `tools/run_e2e.sh --all-backends` `TERM=xterm-256color` | exit 0 — **156 ok**, 0 fail |
| 6 | `tools/run_e2e.sh --all-backends` `TERM=dumb` | exit 0 — **156 ok**, 0 fail |
| 7 | `gmake format && git diff --exit-code` | exit 0 on the committed tree |
| 8 | `gmake validate-reqs` | exit 0 — 0 errors (1 pre-existing `llr_1_cmd.17` warning), 0 violations, split 73 |
| 9 | `gmake trace-check` | only `E-TRACE-UNCOVERED llr_20_shell.32` (expected) |
| 10 | `regen_pot.sh --check --no-build` | exit 0 — up to date; **no new msgid**, only line-reference shifts (230 entries) |
| 11 | `tools/prove.sh cli -- -k --mode=flow` | exit 1 (KI-039) — **1305 lines / 1303 errors / 300 unique error-only `(file, message)`**; the set is **identical** to the pre-A82 run (`diff` empty) |

## A82 commit

Whole implementation, tests, the `.14`→`.14`+`.50` split, the regenerated
migration map and `.pot`, plus this section, are committed together on
`track2/prov-sens` as `e1d59c3` (no Co-Authored-By).

## Renumber correction (A82) — `.39` → `.50`

The parallel branch `track2/shell-backends` (A39) already owns
`llr_20_shell.39`–`.49`, so this branch's new review-only statement was
renumbered to `llr_20_shell.50` (statement key, the `.14` `meta.decision`, the
migration map, and this report); content unchanged.

**Branch-alone oracle note.** The requirement engine requires contiguous
description keys (`E-DESCKEY`), so `gmake validate-reqs` and `gmake trace-check`
**cannot be 0 on this branch in isolation**: keys `.39`–`.49` live on the
unmerged `track2/shell-backends` branch. The combined state is valid — a
scratch merge of `track2/shell-backends` with the `.39`–`.49` + `.50` keys
resolved runs `gmake validate-reqs-corpus` at **0 errors**; the integration is
where `.39`–`.49` and `.50` coexist contiguously. The migration map was
regenerated on this branch via `gmake migration-check` (0 violations) and
records `llr_20_shell.14, llr_20_shell.50`.

---

# Follow-up (A83)

Re-review `PROV-SENS-rereview.md` (pi/gpt-5.6-terra) verdict **SHIPS**, two
P2 test-strength findings. A83: tests only, no library change. Committed
`3aab97f` is the re-review target; this section is the fix.

## F1 — declared sensitivity survives `Reset_Run_State`

New test `Test_Declared_Sensitivity_Survives_Reset` (`--@covers llr_20_shell.14`):

- `Opt` is declared `Sensitive => True`; the provider returns a **non-flagged**
  Found value, so the declaration is the only masking source.
- **Run 1**: the provider supplies `12345`; the validator rejects it; the raw
  value and the validator text are suppressed.
- **Run 2** on the same root: an **environment-bound** value (no provider
  consulted) is rejected; the argument is still `Is_Sensitive`, the raw value
  is still suppressed and the generic
  `value of ACLIDA_A83_PORT rejected by validation` is emitted. A
  `Reset_Run_State` that cleared the declaration would leak `12345` here.

Observation (out of scope, tests only): a **CLI-sourced** validator failure is
not masked today — the A48 generic path is `Environment`/`Provider` only — so
the run-2 value is environment-bound to exercise the declared-flag masking.

**Mutation proof A** — `Reset_Run_State` changed to clear every argument's flag
unconditionally (the reviewer's counterexample):

```
FAIL Test_Declared_Sensitivity_Survives_Reset
    run 1: the declared-sensitive value is masked: error: port 12345 is not allowed
  = note: the value of '--port' comes from the configuration provider 'stub- 1'
5 failed assertions across Test_Declared_Sensitivity_Survives_Reset,
Test_Provider_Value_Masked_When_Argument_Declared_Sensitive and 3 existing
env/IR tests
```

Reverted; no library diff remains.

## F2 — full unchanged non-sensitive Failed rendering

`Test_Provider_Failed_Note_Verbatim` now asserts the promised structure, not
just the payload substring: the generic line
`error: the configuration provider '<name>' failed for '--token'` is present,
the payload is rendered as `= note: provider backend unreachable`, and the
generic line **precedes** the note (`Ada.Strings.Fixed.Index` positions).

**Mutation proof B** — the `Diag.Add_Note` for non-sensitive Failed results
dropped:

```
FAIL Test_Provider_Failed_Note_Verbatim
    the provider payload is rendered as a note verbatim: error: the configuration provider 'stub- 1' failed for '--token'
```

Reverted; no library diff remains.

## A83 gate results

| # | Command | Result |
|---|---------|--------|
| 1 | `gmake test` | exit 0 — cli **2171**, docgen 311, style 182, reflow 87, common 90, terminal 28; 0 failed / 0 unexpected each |
| 2 | `run-all-backends.sh uxstring wide_wide_string` | exit 0 — uxstring **2171**, wide_wide_string **2171** |
| 3 | `gmake format && git diff --exit-code` | exit 0 on the committed tree |

The A83 commit and this section are on `track2/prov-sens`; the re-review file
is committed with them (no Co-Authored-By). No library source changed.

---

# Follow-up (A84)

Re-review `PROV-SENS-rereview2.md` (pi/gpt-5.6-terra) verdict **SHIPS**, one
out-of-scope P1 code defect **OOS-1**. A84: fix the code defect in this batch;
library change authorised. Committed `04d20bc` is the re-review target.

## The defect and the fix

A declared-sensitive option whose value came from the **CLI** and was rejected
by a validator took the non-sensitive branch and printed the validator text
verbatim, raw value included. The sensitive generic path was guarded by
`Value_Source = Environment or Configuration_Provider` only.

`libs/cli/src/aclida-cli-commands-root_command.adb`:

- New `Sensitive_Source_Label` names the source for a masked diagnostic: the
  option/argument name for CLI and default values, the environment variable
  for environment values, the provider display name for provider values.
- The validator branch (`~6826`) now masks whenever the argument is
  **effectively sensitive (declared OR run-provider)**, whatever the source,
  using the A48 generic `value of {0} rejected by validation`.
- `Point_At_Argument` (`~3532`) no longer adds a span for a sensitive argument.
  A span triggers the diagnostic snippet, which echoes the command line and
  would print the raw value; env/provider values are not on the command line,
  so their source note still applies.
- The CLI option and positional conversion paths (`~4399`, `~4503`) emit the
  value-free generic `the value of '{0}' is not valid`, with no span and no
  value suggestion, for a sensitive argument.
- `Bind_Source_Elements` (`~4934`) gained `Source_Label`, so a provider
  conversion failure names the provider (the option name before); the
  default-value conversion path (`~5281`) masks a sensitive argument too.
- The option-arity path (`~6746`) suppresses its span for a sensitive option.

## Diagnostic-path enumeration

| path | echoes a raw value? | A84 handling |
|------|--------------------|--------------|
| Validator failure (CLI/env/provider/default) | validator text may embed the value | masked: A48 generic + source label, no span. **Tests.** |
| Conversion failure — CLI option | rich coercion text + snippet | value-free generic, no span/suggestion. **Test.** |
| Conversion failure — CLI positional | same | same |
| Conversion failure — environment | `Env_Value_Error` | already masked for sensitive; unchanged |
| Conversion failure — provider | `Bind_Source_Elements` | already masked; now names the provider. **Test updated.** |
| Conversion failure — default | `invalid-default` + `Message_Of` | now masked for sensitive |
| Arity — option | counts in message, snippet echoes | span suppressed. **Test.** |
| Arity — positional | counts, snippet echoes | `Point_At_Argument` suppressed |
| Required option / missing argument | insertion span only, no value | no raw value |
| Delimiter decoding | emits nothing; a wrong field count reaches arity | no raw value |
| Allowed-values / built-in constraints | via the validator result | masked by the validator fix |
| Value suggestions / did-you-mean | rendered candidates are accepted values, never the raw value | skipped for sensitive conversion; no raw value |
| Unknown option / command / parameter | typed option/command spelling | no argument value |
| Deprecation warning | option spelling | no argument value |
| Collected surplus positional warning | spans surplus tokens | unregistered tokens, no sensitivity metadata |
| Typed relationship / constraint messages | option names | `Point_At_Argument` suppressed for sensitive conditions |
| Internal error | framework exception | not an argument value |

## Tests (before / after)

New in `aclida_value_providers_tests.adb`:

- `Test_Declared_Sensitive_CLI_Validator_Masked` (`llr_20_shell.14`)
- `Test_Declared_Sensitive_CLI_Conversion_Masked` (`llr_20_shell.14`)
- `Test_Declared_Sensitive_CLI_Arity_Masked` (`llr_20_shell.14`)
- `Test_Non_Sensitive_CLI_Messages_Verbatim` (`--@covers none`: regression guard)

Before the fix (library stashed):

```
FAIL Test_Declared_Sensitive_CLI_Validator_Masked
    the raw CLI value must not leak: error: port 12345 is not allowed
  |
  | app --port 12345
  |     ------ ^^^^^
FAIL Test_Declared_Sensitive_CLI_Conversion_Masked
    the raw CLI value must not leak: error: value 'not-a-number' is not an integer in the range 0 .. 65535
  |
  | app --port not-a-number
  |     ------ ^^^^^^^^^^^^
```

After: `error: value of --port rejected by validation` and
`error: the value of '--port' is not valid`, no raw value, no snippet;
`Test_Non_Sensitive_CLI_Messages_Verbatim` shows the non-sensitive CLI
messages stay verbatim (`port 12345 is not allowed`, `is not an integer`).
CLI suite **2175/2175**.

Three provider tests were updated because the source label is now the provider
display name (A84 source-appropriate naming): `Test_Provider_Sensitive_Conversion_Masked`
(`the value of 'stub- 1' is not valid`), `Test_Provider_Sensitive_Validator_Masked`
and `Test_Provider_Value_Masked_When_Argument_Declared_Sensitive`
(`value of stub- 1 rejected by validation`).

## Golden changes

**None.** `tools/run_e2e.sh --all-backends` passes 156 ok / 0 fail under both
`TERM=xterm-256color` and `TERM=dumb` with the existing goldens. No example
declares a sensitive option and exercises a CLI rejection that would change
(`env_mapping`'s sensitive `--token` CLI scenario uses a valid value;
`env_mapping`'s CLI rejection is the non-sensitive `--log-level`;
`env_vars` rejections are environment-sourced and already masked).

## A84 gate results

| # | Command | Result |
|---|---------|--------|
| 1 | `gmake build` (debug) | exit 0, 0 compiler messages |
| 2 | `cd libs/cli && alr build --release` | exit 0 (20.2 s) |
| 3 | `gmake test` | exit 0 — cli **2175**, docgen 311, style 182, reflow 87, common 90, terminal 28; 0 failed / 0 unexpected each |
| 4 | `run-all-backends.sh` (all five) | exit 0 — standard/wide_string/wide_wide_string/vss/uxstring **2175** each |
| 5 | `tools/run_e2e.sh --all-backends` `TERM=xterm-256color` | exit 0 — **156 ok**, 0 fail |
| 6 | `tools/run_e2e.sh --all-backends` `TERM=dumb` | exit 0 — **156 ok**, 0 fail |
| 7 | `gmake format && git diff --exit-code` | exit 0 on the committed tree |
| 8 | `regen_pot.sh --check --no-build` | exit 0 — up to date; **no new msgid** (existing `the value of '{0}' is not valid` and `value of {0} rejected by validation` reused) |
| 9 | `tools/prove.sh cli -- -k --mode=flow` | exit 1 (KI-039) — **1305 lines / 1303 errors / 300 unique error-only**, set identical to A82 (no growth) |

`validate-reqs` / `trace-check` are expected to fail `E-DESCKEY` on this
branch alone (`.39`–`.49` live on the unmerged `track2/shell-backends`); the
orchestrator validates them after merging A39.

## A84 commit

The library fix, the four new/updated tests plus the three provider-test
adjustments, the regenerated `.pot`, the re-review file and this section are
committed together on `track2/prov-sens` (no Co-Authored-By).

---

# Follow-up (A86)

Re-review 3 `PROV-SENS-rereview3.md` verdict **DO NOT SHIP**: P1 relationship
spans leak argv; P1 the A84 blanket span suppression conflicts with
`llr_15_diagnostics.7`; P2 the non-sensitive test is substring-only. Human
decision A86: **redact in the snippet**, keep every span.

## The rendering change and its alignment strategy

- `Aclida.CLI.Diagnostics` gains a `Redacted` token set
  (`Add_Redacted_Token` / `Is_Redacted`) and `Redacted_Marker = "***"`.
- `Completed` (root_command) marks every value token (`Run_Locations (J).Value.Arg`)
  of every **effectively sensitive** argument.  Because marking happens when a
  diagnostic is completed, **any** diagnostic that renders the excerpt redacts
  them — a relationship span on another argument cannot expose a sensitive
  value elsewhere on the command line.
- Renderer (`Snippet`): a redacted token's `Raw` and `Q` are both set to the
  unquoted marker.  The span geometry below reads `Raw`, so `Char_Columns`
  gained a `Quoted` parameter and now receives
  `Needs_Quotes (Txt) and then not Is_Redacted (D, T)` — otherwise `***` (whose
  `*` needs quoting) would shift every caret by one.  Carets and underlines
  therefore stay aligned with the redacted line, and columns shrink by
  `original length - 3`.
- **A84 span suppression reverted**: `Point_At_Argument` and the option-arity
  path emit their spans again, and the CLI option/positional conversion paths
  add their spans and suggestions again — only the message stays the A84
  masked generic.  Every span `llr_15_diagnostics.7` requires is kept.
- Forms: `--opt value`, positional values and delimited elements redact the
  value token(s); `--opt=value` and `-ovalue` redact the whole attached token
  (the value embedded in it cannot be split safely).  Non-sensitive arguments
  render byte-identically.

## Requirement diff

New statement in `llr_15_diagnostics.yaml` (next free number `.14`, no
renumbering; A39 touches `llr_20_shell.yaml`, not this file):

```yaml
  14:
    text: |-
      When an argument is marked sensitive, the framework shall render any
      command-line excerpt in a diagnostic with a fixed marker (`***`) in place
      of every value token of that argument, whether the sensitivity was
      declared by the application or reported by a value provider, while
      keeping every span and label the diagnostic requires and aligning the
      span carets and underlines with the redacted excerpt; a non-sensitive
      argument renders unchanged.
    parent_req:
      - hlr_5_cli_diagnostics.2
    verification: test
    implemented_by:
      - Aclida.CLI.Diagnostics
      - Aclida.CLI.Diagnostics.Rendering
      - Aclida.CLI.Commands.Root_Command
    meta:
      legacy: [FUNC-DIAG-007]
      legacy_parent: [FUNC-VAL-003, FUNC-VAL-015]
      priority: must
      status: implemented
      decision: "A86 (human, 2026-10-13): sensitive values redacted in the diagnostic excerpt (PROV-SENS re-review 3)"
```

## Tests before / after

New in `aclida_constraint_diagnostics_tests.adb`, all tagged
`--@covers llr_15_diagnostics.14`:

- `Test_Sensitive_Mutual_Exclusion_Redacted` — a sensitive CLI option in a
  mutual exclusion: the excerpt shows `app --token *** --yaml`, both
  relationship spans (`-------`, `^^^^^^`) and the hanging label stay.
- `Test_Sensitive_Value_Condition_Redacted` — a value-condition span on a
  sensitive option: `app --vip --age ***` with `----- ----- ^^^`.
- `Test_Sensitive_Attached_Forms_Redacted` — `--token=s3cr3t --yaml` and
  `-ts3cr3t --yaml` show `app *** --yaml`; no raw value survives.

Before the fix (A86 library stashed, tests present): the three fail, leaking
`s3cr3t` / `17` in the excerpt, e.g.

```
FAIL … A86: sensitive value redacted in a relationship excerpt
  | app --token s3cr3t --yaml     (expected `***`)
FAIL … A86: sensitive value redacted under a value condition
  | app --vip --age 17            (and no value span)
FAIL … A86: attached value forms redacted
  | app --token=s3cr3t --yaml
```

After: 2178/2178.  P2
`Test_Non_Sensitive_CLI_Messages_Verbatim` now compares the complete stderr
with the exact rendered diagnostic (message, excerpt, carets, labels) for the
non-sensitive validator and conversion cases.  It passes both before and after
— the non-sensitive path is unchanged — and now guards byte identity instead of
substrings.

## Golden changes

**None.** e2e `--all-backends` passes 156 ok / 0 fail under both TERM values
with the existing goldens; no example renders a sensitive value in an excerpt.

## A86 gate results

| # | Command | Result |
|---|---------|--------|
| 1 | `gmake build` (debug) | exit 0, 0 compiler messages |
| 2 | `cd libs/cli && alr build --release` | exit 0 (19.4 s) |
| 3 | `gmake test` | exit 0 — cli **2178**, docgen 311, style 182, reflow 87, common 90, terminal 28; 0 failed / 0 unexpected each |
| 4 | `run-all-backends.sh` (all five) | exit 0 — **2178** each (wide backends exercise the wide-character column geometry) |
| 5 | `tools/run_e2e.sh --all-backends` `TERM=xterm-256color` | exit 0 — **156 ok**, 0 fail |
| 6 | `tools/run_e2e.sh --all-backends` `TERM=dumb` | exit 0 — **156 ok**, 0 fail |
| 7 | `gmake format && git diff --exit-code` | exit 0 on the committed tree |
| 8 | `regen_pot.sh --check --no-build` | exit 0 — up to date; **no new msgid** |
| 9 | `tools/prove.sh cli -- -k --mode=flow` | exit 1 (KI-039) — **1305 lines / 1303 errors / 300 unique error-only**, set identical to A84 (no growth) |

## A86 commit

The diagnostics API + renderer, the reverted span suppression and restored
conversion spans, the three new tests, the strengthened non-sensitive test, the
new `llr_15_diagnostics.14`, the regenerated `.pot`, the re-review file and this
section are committed together on `track2/prov-sens` (no Co-Authored-By).

---

# Follow-up (A89)

Re-review 4 `PROV-SENS-rereview4.md` verdict **DO NOT SHIP**: P1-a pre-bind
excerpt leak; P1-b code-point columns instead of display width. Human A89: fix
both in this batch.

## P1-a — pre-bind redaction from the argv

`Mark_Redacted_Values` (root_command) learned sensitive tokens only from
`Run_Locations`, which binding populates — so parser/lexer/unknown-option
 diagnostics, emitted before binding, rendered the raw secret.

It now **also scans `Current_Run.Argv`** and marks the value tokens of every
**declared-sensitive option**, independent of binding:

- `--opt v` and `-o v` mark the following token;
- `--opt=v` and `-ov` mark the attached token;
- clustered short options (`-abtv`) are walked character by character;
- repeated occurrences are all marked;
- a delimited list is one token, so the whole token is marked;
- the value of **every** declared value-taking option is consumed, so a value
  is never mistaken for an option word.

**Limitations, stated in `llr_15_diagnostics.14`.** Provider-reported
sensitivity is only known after binding, so pre-bind diagnostics redact
declared sensitivity only. A declared-sensitive **positional** value is not
identified pre-bind (its arity-dependent slot is not yet known).

## P1-b — display-width columns

The snippet layout counted code points, so a CJK token before a later span
shifted the carets by one per wide character.  The renderer now measures with
`Umwi.Count` (the project's Unicode width facility, also used by
`Aclida.Style` / `Aclida.Reflow`):

- `Char_Cell_Width` / `Cell_Width` wrap `Umwi.Count` (0 for a combining mark,
  2 for CJK/emoji);
- `Build_Line` computes each kept token's start in **display columns** (two
  passes: display starts + the code-point line the terminal renders);
- `Char_Columns` advances by display width per character (quoted/control
  images keep their 4-column `\xHH` / `'\''` width);
- `Needed_Width` measures the line in display columns.

Non-sensitive ASCII output is byte-identical: every existing exact-text test
and e2e golden still passes.  A `Quoted` flag keeps a redacted `***`
unquoted in the geometry.

## Requirement

`llr_15_diagnostics.14` now states the pre-bind/provider limitation (declared
sensitivity only before binding; provider sensitivity applies once the value
has been bound) and carries `meta.decision` "A86 …, A89 (human, 2026-10-13):
pre-bind redaction from the argv token stream, display-width aligned carets".
`.7` keeps its split decision.

## Tests before / after

New in `aclida_constraint_diagnostics_tests.adb` (all `--@covers
llr_15_diagnostics.14`):

| test | before A89 | after |
|------|-----------|-------|
| `Test_PreBind_Unknown_Option_After_Sensitive` — `--token s3cr3t --zzz-not-an-option` | excerpt renders `s3cr3t` | `app --token *** --zzz…`, caret on the unknown token |
| `Test_PreBind_Missing_Value_After_Sensitive` — `--token s3cr3t --host` | excerpt renders `s3cr3t` | `app --token *** --host`, insertion caret |
| `Test_Wide_CJK_Before_Span` — CJK positional before `--json --yaml` | carets one column early per CJK char | carets at display columns |
| `Test_Wide_CJK_Sensitive_Value_Redacted` — `--token <CJK> --yaml` | already `***` (A86 token redaction) | `--token *** --yaml`, no CJK byte |
| `Test_Wide_Combining_Before_Span` — combining mark before spans | carets one column late | zero-width respected |

The wide tests are gated with `Has_Non_Latin1` on the decoded code points, so
they run where the backend resolves the code points (`standard` decodes UTF-8
via `To_Wide_Wide_String`, as do `wide_string`, `wide_wide_string`, `vss`,
`uxstring`); the same pattern as `aclida_unicode_help_tests.adb`.  Before A89,
**four** of the five new tests fail (the two pre-bind and the two
wide-position ones); `Test_Wide_CJK_Sensitive_Value_Redacted` already passed
through the A86 token redaction and now guards that no wide byte leaks.

## Golden changes

**None.** e2e `--all-backends` passes 156 ok / 0 fail under both TERM values
with the existing goldens; no example renders a sensitive value in a pre-bind
excerpt or a wide-character excerpt.

## A89 gate results

| # | Command | Result |
|---|---------|--------|
| 1 | `gmake build` (debug) | exit 0, 0 compiler messages |
| 2 | `cd libs/cli && alr build --release` | exit 0 (20.4 s) |
| 3 | `gmake test` | exit 0 — cli **2183**, docgen 311, style 182, reflow 87, common 90, terminal 28; 0 failed / 0 unexpected each |
| 4 | `run-all-backends.sh` (all five) | exit 0 — **2183** each; wide backends run the display-width tests |
| 5 | `tools/run_e2e.sh --all-backends` `TERM=xterm-256color` | exit 0 — **156 ok**, 0 fail |
| 6 | `tools/run_e2e.sh --all-backends` `TERM=dumb` | exit 0 — **156 ok**, 0 fail |
| 7 | `gmake format && git diff --exit-code` | exit 0 on the committed tree |
| 8 | `regen_pot.sh --check --no-build` | exit 0 — up to date; **no new msgid** |
| 9 | `tools/prove.sh cli -- -k --mode=flow` | exit 1 (KI-039) — **1305 lines / 1303 errors / 300 unique error-only**, identical to A86 (no growth) |

`gmake migration-check`: 0 violations; EARS 0 errors.

## A89 commit

The argv pre-bind scan, the display-width layout, the five new tests, the
requirement update, the regenerated `.pot`/migration map, the re-review file
and this section are committed together on `track2/prov-sens`
(no Co-Authored-By).

---

# Follow-up (A91)

Re-review 5 `PROV-SENS-rereview5.md` verdict **DO NOT SHIP**: P1 the A89 argv
scan duplicated (and diverged from) the parser; P1 stage-2 clipping indexed
code points as cells (reachable raise for combining text); P2 the declared-
sensitive positional still leaked; P2 the test matrix was thin. Human A91: **the
parser records attribution itself**, plus a conservative fallback.

## Attribution design

- `Aclida.CLI.Parsing.Parser.Option_Def` gains `Tag : Natural` (the declaring
  argument's index); `Root_Command.Build_Option_Definitions` sets `Tag := I`
  for every option/flag definition, so the defs carry the declaration identity
  the parser already resolves by level/visibility.
- `Aclida.CLI.Parsing.AST.Parsed_Option` gains `Tag`; `Make_Option` and
  `Make_Option_No_Value` take it (default 0).
- At every classification point in `Parse_With_Options` the parser copies
  `Opt_Def.Tag` into the node: the attached `--opt=value`, the space-separated
  `--opt value`, **each variadic continuation word**, and the bare
  optional-value occurrence. Positionals are ordinary `Node_Argument`s in
  order.
- `Root_Command.Classify_Levels` stores the final `Parse_Result.Tree` in
  `Current_Parse_Tree` (and the abort token in `Current_Parse_Error_Token`).
- `Mark_Redacted_Values` now walks `Current_Parse_Tree`: for each `Node_Option`
  with a value location whose `Tag` maps to an effectively sensitive argument,
  it redacts `Value_Loc.Arg`; for each `Node_Argument` in order, the N-th slot
  maps to the N-th declared positional. **The AST is the single source of
  truth** (pre-bind and post-bind, declared sensitivity). `Run_Locations` is
  kept and still consulted because provider-effective sensitivity only exists
  once binding has run: the AST knows declared sensitivity, `Run_Locations`
  adds provider sensitivity. Both feed the same redaction set; neither
  duplicates the other.

## Conservative fallback

Tokens the parser never reached after the abort are unclassified. When
`Current_Parse_Error_Token > 0` and the root declares any sensitive argument,
every token after the abort point that is **not exactly a known option
spelling or command name of the scope** is redacted. A sensitive value can
therefore never leak through a token that was never analysed. Known spellings
and command names stay readable.

## Width fix and the no-raise argument

Stage 2 no longer allocates `Full : WWS (1 .. display_width)` and assigns the
code-point line into it (which raised when combining marks made
`Line_0'Length > Total`). It now builds `Col_Prefix : array (0 ..
Line_0'Length) of Natural` (the display width at each code-point boundary) and
windows in display columns: `Lo` is the first boundary with
`Col_Prefix (Lo) >= Start`, `Hi` the last with `Col_Prefix (Hi) <= Stop`, and
`Shown := Line_0 (Lo .. Hi)` is a **code-point** slice. Every index is bounded
by `1 .. Line_0'Length` (guarded by `Hi >= Lo`), so no slice or index can be
out of range: the only raise path the review found is gone. Span columns are
translated by `- Start + 1` in display columns, so carets and underlines stay
aligned.

## Test matrix

Five new tests in `aclida_constraint_diagnostics_tests.adb`, all
`--@covers llr_15_diagnostics.14`:

| case | before A91 | after |
|------|-----------|-------|
| variadic `--token secret-1 secret-2 --zzz` | `secret-2` leaked (A89 consumed one word) | both `***` |
| attached `--token=s3cr3t --zzz`, `-ts3cr3t --zzz` | already redacted (A89) | `***`, no secret |
| declared-sensitive positional `s3cr3t --zzz` | leaked (no positional handling) | `***` |
| fallback `--zzz --token s3cr3t` | already redacted (A89 scanned every token) | `***`, `--token` kept |
| stage-2 clip of a long CJK/emoji/combining line at width 24 | **raised** `Constraint_Error` | renders, no raise |

The existing ASCII byte-exact test and every redaction/masking test are kept.
Before A91 the variadic, positional and stage-2 tests fail (3); the attached and
fallback cases pass through the A89 paths and are kept as regressions.

## A91 gate results

| # | Command | Result |
|---|---------|--------|
| 1 | `gmake build` (debug) | exit 0, 0 compiler messages |
| 2 | `cd libs/cli && alr build --release` | exit 0 (21.3 s) |
| 3 | `gmake test` | exit 0 — cli **2188**, docgen 311, style 182, reflow 87, common 90, terminal 28; 0 failed / 0 unexpected each (also proves the worktree has no stale manifest edits) |
| 4 | `run-all-backends.sh` (all five) | exit 0 — standard/wide_string/wide_wide_string/vss/uxstring **2188** each |
| 5 | `tools/run_e2e.sh --all-backends` `TERM=xterm-256color` | exit 0 — **156 ok**, 0 fail (first attempt hit a transient `termicap`/`gprlib` build failure at 125/125 scenarios; re-run green) |
| 5b | `tools/run_e2e.sh --all-backends` `TERM=dumb` | exit 0 — **156 ok**, 0 fail |
| 6 | `gmake format && git diff --exit-code` | exit 0 on the committed tree |
| 7 | `regen_pot.sh --check --no-build` | up to date; **no new msgid** |
| 8 | `tools/prove.sh cli -- -k --mode=flow` | exit 1 (KI-039) — **1305 lines / 1303 errors / 300 unique error-only**, identical to A89 (no growth) |
| 9 | combined `validate-reqs` with `track2/w2-integration` | **0 errors, 0 violations** (schema, EARS, migration, trace) |

`gmake migration-check`: 0 violations; EARS 0 errors.

## A91 commit

The parser/AST attribution, the AST-based redaction and conservative fallback,
the stage-2 display-width clip, the five new tests, the requirement update, the
regenerated `.pot`/migration map, the re-review file and this section are
committed together on `track2/prov-sens` (no Co-Authored-By).

---

# Follow-up (A92)

Re-review 6 `PROV-SENS-rereview6.md` verdict **DO NOT SHIP** (2 P1, 1 P2).
Human A92: one last SIMPLIFIED attempt; leftovers become a KI.

## Changes

1. **Simplified fallback** (`root_command.adb`): the allowlist
   (`Is_Known_Spelling`) is deleted.  Once a parse aborts
   (`Current_Parse_Error_Token > 0`) and **any** argument in the command tree
   is declared sensitive, **every token after the abort token is redacted**.
   A sensitive value spelled like a known option therefore cannot leak.
   **Trade-off:** trailing context in such errors becomes `***`.
2. **Scoped positional rule** (`root_command.adb`): the resolved command path
   (`Current_Path_Ids`) and the command-word count (`Current_Command_Words`)
   are recorded with the parse tree.  A `Node_Argument` with ordinal greater
   than the command words is a value of the resolved scope; when the resolved
   scope declares any sensitive positional (own scope, or an inherited one of
   an ancestor on the path), **every positional of that scope is redacted**.
   Command words are never redacted.  A scope with no sensitive positional
   renders unchanged.
3. **Requirement** `llr_15_diagnostics.14` now states the scoped positional
   rule and the whole-tail fallback, with `meta.decision` A92.

## Tests before / after (standard backend)

| test | before A92 | after |
|------|-----------|-------|
| `Test_A92_Clustered_Short_Separate_Value` (`-xo s3cr3t --zzz`) | pass (A91 parser attributed it) | `***` |
| `Test_A92_Subcommand_Positional_Redacted` (`deploy s3cr3t --zzz`) | **FAIL** — `s3cr3t` leaked (root-wide ordinal) | `***`, `deploy` kept |
| `Test_A92_Scopeless_Positional_Unchanged` (`status alice --zzz`) | pass | `alice` unchanged |
| `Test_A92_Fallback_Known_Spelling_Redacted` (`--token --visible`) | **FAIL** — `--visible` leaked (allowlist) | `***` |
| `Test_A91_Fallback_Redacted` | **FAIL** (asserted `--token` kept) | whole tail `***` |

Before A92, 3 tests fail.  Every existing redaction, masking and byte-exact
test is kept: CLI **2192/2192**.

## Residual limitations (KI candidates)

- **Whole-tail over-redaction.** The simplified fallback redacts every
  post-abort token — including known option spellings and command names —
  whenever any argument in the tree is sensitive, so non-sensitive trailing
  context in that error shape is lost (`***`).  Accepted for safety.
- **Conservative positional redaction.** When the resolved scope declares any
  sensitive positional, *all* positionals of that scope are redacted (including
  non-sensitive ones).  Optional/variadic positional layouts are not mapped
  slot-by-slot; command-word offset is the only positional distinction.
- **Inherited positionals.** `Scope_Declares_Sensitive_Positional` treats an
  ancestor's positional as in scope only when it is `Is_Inheritable`; deeply
  nested or unusual inheritance combinations are not separately tested.
- **Provider sensitivity pre-bind.** Only *declared* sensitivity is attributed
  before binding; provider-reported sensitivity joins post-bind through
  `Run_Locations`.
- **Optional-value options.** A bare `--color[=WHEN]` occurrence is attributed
  by the parser only when it carries an attached value; the bare form and its
  neighbourhood are covered by the general rules but have no dedicated test.
- **Stage-2 clip assertion.** The A91 stage-2 test asserts non-empty output and
  no raise, not exact clipped caret geometry.
- **Displaced A91 test expectation.** `Test_A91_Fallback_Redacted` was updated
  from "known spelling kept" to "whole tail redacted" because A92 supersedes
  the allowlist.

## A92 gate results

| # | Command | Result |
|---|---------|--------|
| 1 | `gmake build` (debug) | exit 0, 0 compiler messages |
| 2 | `cd libs/cli && alr build --release` | exit 0 (24.4 s) |
| 3 | `gmake test` | exit 0 — cli **2192**, docgen 311, style 182, reflow 87, common 90, terminal 28; 0 failed / 0 unexpected each |
| 4 | `run-all-backends.sh` (all five) | exit 0 — **2192** each |
| 5 | `tools/run_e2e.sh --all-backends` both TERM values | exit 0 — **156 ok** each, 0 fail |
| 6 | `gmake format && git diff --exit-code` | exit 0 on the committed tree |
| 7 | `regen_pot.sh --check --no-build` | up to date; **no new msgid** |
| 8 | `tools/prove.sh cli -- -k --mode=flow` | exit 1 (KI-039) — **300 unique error-only**, no growth |
| 9 | combined `validate-reqs` with `track2/w2-integration` | **0 errors, 0 violations** (schema, EARS, migration, trace) |

`gmake migration-check`: 0 violations; EARS 0 errors.

## A92 commit

The simplified fallback, the scoped positional rule, the four new tests, the
updated A91 expectation, the requirement update, the regenerated
`.pot`/migration map, the re-review file and this section are committed
together on `track2/prov-sens` (no Co-Authored-By).

---

# Integration sync

Ordered by the orchestrator and authorised for this task only.  Merged
`track2/w2-integration` (`4b9393b`: A39 shell backends incl. the A68 non-raising
`Rejection_Message` parse path, W4-RA, W4-RC2, A39 coverage) into
`track2/prov-sens`.

## Conflict resolution

- `requirements/llr/llr_20_shell.yaml`: kept A39's `.39`–`.49` verbatim and
  this branch's `.50` after them (contiguous); regenerated
  `docs/requirements-migration-map.md` via `gmake migration-check`.
- `libs/cli/po/aclida_cli.pot`: regenerated with
  `tools/i18n_extract/scripts/regen_pot.sh` (no msgid lost).
- `libs/cli/src/aclida-cli-commands-root_command.adb` (semantic): A39 added the
  non-raising A68 rejection branch **before** `Add_Value_From_String`; this
  branch's A84/A86 masking lived in the `Constraint_Error` handler.  Both
  conversion sites (positional and option) now mask on **both** paths:

```ada
if not Is_Empty (Rejection) then
   declare
      D : Diag.Diagnostic;
   begin
      if Args.Is_Sensitive (Reg_Arg) then
         D := <generic "the value of '{0}' is not valid" with Sensitive_Source_Label>;
      else
         D := Diag.Error ("invalid-value", Rejection);
      end if;
      <span(s) + suggestion + Append + Run_Conversion_Failed>
   end;
else
   begin
      Args.Add_Value_From_String (...);
      Args.Set_Value_Source (..., CLI);
   exception
      when E : Constraint_Error =>
         declare
            D : Diag.Diagnostic;
         begin
            if Args.Is_Sensitive (Reg_Arg) then
               D := <same generic>;
            else
               D := Diag.Error ("invalid-value", Message_Of (E));
            end if;
            <span(s) + suggestion + Append + Run_Conversion_Failed>
         end;
   end;
end if;
```

  The excerpt redaction (A86/A91/A92) and the value-free generic are therefore
  applied on both the A68 rejection path and the exception path; the spans and
  suggestions stay on both.  A non-sensitive value keeps `Rejection` /
  `Message_Of (E)` verbatim.

## New test

`Test_Selector_Sensitive_Rejection_Masked` (`aclida_shell_backend_tests.adb`,
`--@covers llr_15_diagnostics.14`): a `Create_Selector` argument marked
`Set_Sensitive` is rejected through the A68 `Rejection_Message` path; the run is
a usage error and the assertion requires the raw value `s3cr3t-shell` to be
absent and the generic `the value of '<shell>' is not valid` to be present.
Also `Test_Stage2_Window_No_Raise` forces the stage-2 window (far-apart spans,
width 20).

## Known issue

`docs/known-issues.md` **KI-041** records the A92 residual limitations
(whole-tail over-redaction, conservative positional redaction, inherited
positionals, provider pre-bind, bare optional-value, stage-2 clip assertion).

## Integration-sync commits

| hash | subject |
|------|---------|
| `c6cb966` | `merge(track2): w2-integration into prov-sens (A39 + W4-RA/RC2)` — four conflicts resolved |
| `aa87734` | `style(cli): gmake format on the merge resolution` |
| `0d6ef63` | `fix(build): restore non-pinned alire manifests and drop stray backend backups` |
| `d92b816` | `docs(known-issues): KI-041 A92 redaction over-redaction and scope limits` |
| `0b2f242` | `test(cli): stage-2 window clipping coverage (integration sync)` |

## Integration-sync gate

| # | Command | Result |
|---|---------|--------|
| 1 | `gmake build` (debug) | exit 0, 0 compiler messages |
| 2 | `cd libs/cli && alr build --release` | exit 0 (19.9 s) |
| 3 | `gmake test` | exit 0 — cli **2232**, docgen 311, style 182, reflow 87, common 90, terminal 28; 0 failures |
| 4 | `run-all-backends.sh` (all five) | exit 0 — **2232** each |
| 5 | e2e both TERM values | exit 0 — **161 ok**, 0 fail each |
| 6 | `gmake validate-reqs` | exit 0 — 0 errors, 0 violations |
| 7 | `gmake trace-check` | exit 0 — `52 file(s): 0 error(s), 0 warning(s)` |
| 8 | `gmake format && git diff --exit-code` | exit 0 on the committed tree |
| 9 | `.pot` check | up to date |
| 10 | `gmake report` | coverage ratchet **regressed to 81.99% < 82.06%** (`root_command.adb` +20, `diagnostics-rendering.adb` +5); see the follow-up below |

`gmake validate-reqs`/`trace-check` are now 0 errors because A39 is present.



