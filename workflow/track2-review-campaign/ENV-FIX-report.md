# ENV-FIX report — typed env-var code defects A46, A48, A49

Worker: ENV-FIX. Worktree `~/.paseo/worktrees/17iq30tk/track2-env-fix`, branch
`track2/env-fix`, base `085416b` (the config-v2 + R2 integration head).
Packet: `workflow/track2-review-campaign/ENV-FIX-packet.md`. Five human-decided
library fixes only.

Serena: `activate_project` succeeded and the Ada language server initialised
(`Active language servers: ada`); symbols, references and edits used Serena.

## Outcome

All five defects fixed; the five Terra-reviewed tests were added verbatim
(only adapted where a helper is shared package-wide), shown FAILING on
`085416b` and PASSING after. The full gate is green except the two known
`E-TRACE-UNCOVERED` statements (see §Trace below).

## The failing tests (before) and their fixes (after)

Base failure evidence is `/tmp/envfix_before.txt` (run on `085416b` with only
the reviewed tests added): 5 failed assertions, 2137/2142. After:
2142/2142, 0 failed (`/tmp/envfix_after3.txt`).

### A46 / `llr_17_env.21` — env-section left column

* Test: `Test_Env_Section_Left_Column_Placeholder`
  (`libs/cli/tests/src/aclida_typed_env_vars_tests.adb`).
* Before (verbatim from the failure): `ACLIDA_R2T2_REQ  Required var …` — the
  left column is the bare name.
* After: `ACLIDA_R2T2_REQ <ACLIDA_R2T2_REQ>  Required var …` and
  `ACLIDA_R2T2_OPT [INTEGER]  Optional var …`.
* Change `libs/cli/src/aclida-cli-help-builder.adb`: new
  `Env_Type_Label (Kind)` (upper-case `Value_Type_Kind` image, the same
  vocabulary as the registry dump's `Kind_Image`) and
  `Build_Env_Left_Column (Arg, Name)` — `NAME <NAME>` for a required entity,
  `NAME [TYPE]` otherwise. Both pass 1 (option-bound, using the resolved
  effective name) and pass 2 (standalone) build their left column through it.
* Golden update: `libs/cli/examples/env_vars/tests/env_vars.md` — the five
  `output contains` rows now include the placeholder
  (`PORT [INTEGER]  HTTP server port`, `LOG_LEVEL [ENUMERATION]  …`,
  `ENABLE_CACHE [BOOLEAN]  …`, `FORCE_COLOR [BOOLEAN]  …`,
  `API_TOKEN [STRING]  …`). Reason: the statement changes the rendered left
  column, so the previous bare-`PORT  HTTP` substring no longer matches.

### A46 / `llr_17_env.22` — reserved category order

* Test: `Test_Option_Bound_Reserved_Category_First`.
* Before: the opt-in `Options` group renders **last** (after the standalone
  uncategorised group: `Sort_Groups_In_Place` forces Title="" to index 1 and
  then sorts titled groups by `(Display_Priority, Title)`).
* After: the reserved group is pinned at index 1, so `ACLIDA_R2T2_TOK` precedes
  `ACLIDA_R2T2_STAND`.
* Change `libs/cli/src/aclida-cli-help-builder.adb`:
  `Sort_Groups_In_Place` gained `Pin_First : Boolean := False` (default
  behaviour byte-identical: `Base = 1`); the env-section pass records
  `Has_Reserved := <pass 1 created a group>` and calls
  `Sort_Groups_In_Place (…, Pin_First => Has_Reserved)`.
* No golden/e2e update needed (the other env-section probes match by
  `contains` and do not depend on the reserved group's position).

### A46 / `llr_17_env.24` — sensitive entity help default

* Test: `Test_Sensitive_Help_Masks_Default_And_Hides`.
* Before: the rendered entry ends `Secret help var  (optional)  [default:
  42424]  Allowed: [1 .. 65535]  [sensitive]` — the clear-text default leaks.
* After: no `[default: 42424]`, no `9999`, name/description/`(optional)`/
  `[sensitive]` retained, hidden entity omitted.
* Change `libs/cli/src/aclida-cli-help-builder.adb`: `Build_Annotations`
  skips the `Annot_Default_Value` step when `Args.Is_Sensitive (Arg) and then
  Arg.all in Args.Environment_Variable'Class`. Scoped to the standalone env
  entity exactly as the statement is.
* Scope note (report only): a sensitive **option** still renders its declared
  default in the Options section — `llr_17_env.24` is about
  environment-variable entities, and no statement was found that forbids a
  sensitive option's own default; changing it would be outside this packet.
* No golden/e2e update needed (the e2e env vars only check `[sensitive]` and
  the absence of the secret value, both still hold).

### A48 / `llr_17_env.23` — validator text leak (sensitive option-bound env)

* Test: `Test_Sensitive_Option_Env_Validator_Masks_Value`.
* Before: `error: REJECT-MARKER value 'ACLIDA_R2T2_SECRET_BAD' is rejected`
  (validator text + raw value) with only a source note.
* After: `error: value of ACLIDA_R2T2_SENS_VAL rejected by validation` (plus
  the source note naming the variable); no raw value, no `REJECT-MARKER`.
* Change `libs/cli/src/aclida-cli-commands-root_command.adb` (option
  validation loop): when `Args.Is_Sensitive (Reg_Arg)` and the value's source
  is `Value_Source.Environment`, emit the new translatable message
  `value of {0} rejected by validation` instead of
  `Errors.Get_Message (Get_Error (V_Result))`. Non-sensitive sources keep
  today's behaviour verbatim.
* Catalogue update: `libs/cli/po/aclida_cli.pot` regenerated (new msgid with
  both call sites). Reason: the packet requires the new wording to be a
  translatable message like its neighbours.

### A49 / `llr_17_env.26` — standalone validators never run

* Test: `Test_Standalone_Env_Validator_Runs_In_Binding` (the A51 version,
  superseding the Follow-up-2 text).
* Before: `llr_17_env.26: a failing standalone validator SHALL be a usage
  error, got 0` — the run succeeded, the validator never ran.
* After: plain half is a usage error, spy count = 1, `REJECT-MARKER` reaches
  stderr and the variable name is an exact `'…'` token; the same value is
  accepted without a validator; sensitive half shows the exact A48 generic
  line, no raw value and no validator text.
* Change `libs/cli/src/aclida-cli-commands-root_command.adb`:
  `Bind_Env_Entities` tracks `Bound` (set after a successful conversion +
  `Set_Value_Source`) and, when set, calls `Args.Validate (Entity)` and
  appends `Env_Validation_Error` on failure. That helper emits the validator's
  message + the environment source note for a non-sensitive entity, and the
  A48 generic message for a sensitive one.
* Additional root cause found and fixed inside A49's scope:
  `Add_Validator` in every constrained family silently dropped the validator
  for an `*_Environment_Variable` (it only matched `*_Argument'Class` and
  `*_Option'Class`), so nothing was registered to run. All six families
  (`strings`, `integers`, `enumerations`, `floats`, `fixed_point`, `modular`)
  now also record it on `*_Environment_Variable'Class`. Without this the
  reviewed test could not pass; it is part of "validators attached to a
  standalone Environment_Variable" and adds no public API.
* No golden/e2e update needed (no example attaches a validator to an env
  entity).

## `.22` PART B — proposed public reposition / hide API (STOP POINT, not implemented)

PART A (render first by default) is implemented. PART B is intentionally left
unimplemented pending the human API checkpoint. Proposed addition to
`libs/cli/src/aclida-cli-commands-root_command.ads`, immediately after
`Get_Show_Option_Env_In_Env_Section`, mirroring
`Set_Option_Category_Display_Priority` (FUNC-HELP-009) and the section
visibility API:

```diff
--- a/libs/cli/src/aclida-cli-commands-root_command.ads
+++ b/libs/cli/src/aclida-cli-commands-root_command.ads
@@
    --  @param Root The root command
    function Get_Show_Option_Env_In_Env_Section (Root : Root_Command_Access) return Boolean;
+
+   --  Set the display priority of the reserved option-bound category in the
+   --  Environment variables section (llr_17_env.22).  The category is pinned
+   --  first by default; a caller repositions it by setting a priority and
+   --  clearing the pin (Set_Option_Env_Category_Pinned_First (False)), after
+   --  which the normal (Display_Priority, Title) ordering applies, sharing
+   --  the option-category priority map.
+   --
+   --  @param Root     The root command
+   --  @param Priority Lower sorts earlier
+   procedure Set_Option_Env_Category_Display_Priority
+     (Root : Root_Command_Access; Priority : Integer);
+
+   --  Return the reserved category's display priority (0 by default, while it
+   --  is pinned first).
+   --  @param Root The root command
+   function Get_Option_Env_Category_Display_Priority
+     (Root : Root_Command_Access) return Integer;
+
+   --  Set whether the reserved option-bound category is pinned before the
+   --  uncategorised group.  True by default (llr_17_env.22's "renders first
+   --  by default"); setting False hands ordering back to
+   --  Set_Option_Env_Category_Display_Priority.
+   --
+   --  @param Root   The root command
+   --  @param Pinned True to pin the reserved category first
+   procedure Set_Option_Env_Category_Pinned_First
+     (Root : Root_Command_Access; Pinned : Boolean := True);
+
+   --  Return whether the reserved category is pinned first.  True by default.
+   --  @param Root The root command
+   function Is_Option_Env_Category_Pinned_First (Root : Root_Command_Access) return Boolean;
+
+   --  Hide the reserved option-bound category and its entries while leaving
+   --  Set_Show_Option_Env_In_Env_Section on (the inline [env: NAME]
+   --  annotation is unaffected).  Disabled by default.
+   --
+   --  @param Root   The root command
+   --  @param Hidden True to omit the reserved category from the section
+   procedure Set_Option_Env_Category_Hidden
+     (Root : Root_Command_Access; Hidden : Boolean := True);
+
+   --  Return whether the reserved category is hidden.  False by default.
+   --  @param Root The root command
+   function Is_Option_Env_Category_Hidden (Root : Root_Command_Access) return Boolean;
```

Implementation sketch (Builder, not in this diff): pass the root's priority /
pin / hidden state through `Build_Section`, replace the hardcoded `0` priority
of the pass-1 `Append_Group_Entry`, skip pass 1 entirely when hidden, and pass
`Pin_First => (not Hidden) and then Is_Option_Env_Category_Pinned_First`. Per
ADR-0037 these tunables belong in the per-root config record, not a global;
the `.ads` surface above is the frozen root-owned facade.

## Golden / e2e updates (all reasons)

| file | change | reason |
|---|---|---|
| `libs/cli/examples/env_vars/tests/env_vars.md` | 5 `output contains` rows gained the left-column placeholder | llr_17_env.21 changes the rendered left column |
| `libs/cli/po/aclida_cli.pot` | new msgid `value of {0} rejected by validation` (+ line-reference refresh) | A48 makes the diagnostic translatable; references re-emitted after `gmake format` shifted lines |

No other unit-test golden, example test, docgen golden or e2e expectation was
touched.

## Trace

`gmake trace-check` → `52 file(s): 2 error(s), 0 warning(s)`:

* `llr_17_env.15` — still uncovered. The packet expected only
  `llr_20_shell.32` (plus `.22` if PART B were pending), but `.15` was already
  uncovered on the base and its retag belongs to the config-v2 pass
  (`workflow/track2-review-campaign/R2-T2-report.md` records it as a
  deliberate config-v2 retag, not one of the five defects). I did not tag it —
  outside this packet's authorised scope.
* `llr_20_shell.32` — A39, expected.

The five defect statements `.21`, `.22`, `.24`, `.23` (validator surface) and
`.26` are now covered; the kept-aside tests no longer appear as uncovered.

## Raw gate counts

| # | gate | result |
|---|---|---|
| 1 | `libs/cli` + `libs/cli/tests` `alr build` (debug) | exit 0, 0 errors; only pre-existing warnings in unrelated test files |
| 2 | release build (`ACLIDA_BUILD_MODE=release`, libs/cli + tests) | exit 0, 0 errors |
| 3 | `gmake test` | exit 0 — cli **2142/2142**, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28; 0 failed / 0 errors each |
| 4 | `libs/cli/tests/scripts/run-all-backends.sh` (all five) | exit 0 — `ok standard`, `ok wide_string`, `ok wide_wide_string`, `ok vss`, `ok uxstring`; 2142/2142 each + help-surface / string-regex / execution-context probes |
| 5 | `tools/run_e2e.sh --all-backends` TERM=dumb | exit 0 — **136 ok**, 0 fail |
| 6 | `tools/run_e2e.sh --all-backends` TERM=xterm-256color | exit 0 — **136 ok**, 0 fail |
| 7 | `gmake format && git diff --exit-code` | exit 0 (no drift) |
| 8 | `gmake validate-reqs` | exit 0 — 57 files, 0 errors, 1 pre-existing warning (`llr_1_cmd.17`); migration map 0 violations |
| 9 | `gmake trace-check` | exit **2** — 52 files, 2 `E-TRACE-UNCOVERED` (`llr_17_env.15`, `llr_20_shell.32`), see §Trace |
| 10 | `gmake check-workflow` | exit 0 — 12 tasks, thin agents for 3 harnesses, `/dev` twins in step |
| 11 | `regen_pot.sh --check --no-build` | exit 0 — up to date (after the follow-up refresh) |
| 12 | `gmake report` | exit 0 — evidence + report; 8 of 19 obligations need human review |
| 13 | `tools/prove.sh cli -- -k --mode=flow` | exit 1 (KI-039, unchanged) — **1303 error lines / 300 unique normalized (file, message)**, identical to the recorded `448ca2f` baseline (300 unique); no new unique error |

## Commits (branch `track2/env-fix`, base `085416b`)

| hash | subject | content |
|---|---|---|
| `c2135b0` | `fix(cli): environment-section help placeholder, reserved-category order, sensitive default mask (llr_17_env.21/.22/.24)` | help-builder only |
| `c05c311` | `fix(cli): mask sensitive option-bound env value in a validator failure (llr_17_env.23)` | root_command option-validation hunk only |
| `88bb7f0` | `fix(cli): run standalone env-var validators in the binding phase (llr_17_env.26)` | root_command `Bind_Env_Entities` + `Env_Validation_Error`, and the six constrained-family `Add_Validator` fixes |
| `341c700` | `test(cli): kept-aside coverage for A46/A48/A49 env defects` | the five reviewed tests, `env_vars.md`, `.pot` |
| `3237d2b` | `chore(i18n): refresh pot source references after formatting` | `.pot` line-reference refresh only |

Per-defect commits were kept for the library changes; the five reviewed tests
share one contiguous block of a single test file, so they ship in one test
commit. No merge, rebase or push; `requirements/` untouched.

---

## Follow-up (review P0)

`workflow/track2-review-campaign/ENV-FIX-review.md` (pi/gpt-5.6-terra) returned
DO NOT SHIP with 2 P0. Both are fixed; the reviewed test files are extended.

### P0-1 — `llr_17_env.24`: only identity annotations for a sensitive entity

`Build_Annotations` now computes `Identity_Only` = `Is_Sensitive (Arg)` **and**
the entity is either an `Environment_Variable'Class` or has a resolved
effective environment name (an option bound to an env var). When it holds, the
delimiter, default, allowed-values/details and deprecation steps are skipped;
the arity/status annotation and the `[sensitive]` env marker stay. The full
statement list ("display only the variable name, description, type placeholder
and required/optional status") is now met.

New test `Test_Sensitive_Help_Masks_Non_Identity_Annotations`
(`--@covers llr_17_env.24`): a sensitive enum env entity (allowed values), a
sensitive deprecated env entity, and a sensitive option declaring delimiters.

* Before (`/tmp/p0_before.txt`, run against the pre-fix library):
  **2142/2144**, 2 failed. The sensitive enum rendered
  `Allowed: trace, debug, info, warn, err, fatal` and the deprecated entity
  rendered `(DEPRECATED: SECRET-DEPRECATION-TEXT)`; the delimiter option
  rendered `(values separated by ',' or ';')`.
* After: 2148/2148, 0 failed — no `Allowed`, no `DEPRECATED`, no deprecation
  message, no `values separated by` for any sensitive env-bound entity.

Note: a standalone `Environment_Variable` has no public delimiter surface
(`Set_Delimiters` is `Option'Class`-only), so the delimiter clause is only
reachable through an option bound to an environment variable; the mask covers
that shape too.

### P0-2 — `llr_17_env.26`: validators run on the declared default

`Apply_Defaults` now, after it stamps `Value_Source.Default` on a standalone
env entity, calls `Args.Validate` exactly once and reports through
`Env_Validation_Error`. That helper is now source-aware: a default-sourced
non-sensitive failure carries the "the value is the default of '{0}'" note (the
environment path keeps its env note); a sensitive failure keeps the A48 generic
message. The environment-present path in `Bind_Env_Entities` is unchanged, so
each resolved value is validated exactly once.

New test `Test_Standalone_Env_Validator_Runs_On_Default`
(`--@covers llr_17_env.26`): an unset variable with a validator-rejected default
is a usage error, the spy validator ran once, and the sensitive default yields
the A48 generic line without the raw value or validator text; the same default
is accepted without a validator.

* Before: `llr_17_env.26 (default): a rejected default SHALL be a usage error,
  got 0` (the run succeeded — the default bypassed the validator).
* After: usage error; `Validator_Calls = 1` on both the plain and sensitive
  halves.

Statement check (report only): `llr_17_env.26` requires "selecting the raw
string — the present value or the declared default … invoking
`Add_Value_From_String` to convert and validate the value … custom validators",
so defaults must be validated. Options already did: `Apply_Defaults` applies the
option default and the general validation loop (`Custom_Args`) then calls
`Args.Validate`; standalone env entities were the only missing branch.

## PART B (A54) — per-root option-bound env category presentation

The human approved the API exactly as proposed. Added to
`Aclida.CLI.Commands.Root_Command` (after
`Get_Show_Option_Env_In_Env_Section`), stored per root (ADR-0037, three new
`Root_Command` record fields):

* `Set/Get_Option_Env_Category_Display_Priority`
* `Set/Is_Option_Env_Category_Pinned_First` (default True)
* `Set/Is_Option_Env_Category_Hidden` (default False)

Builder wiring in `aclida-cli-help-builder.adb`: pass 1 is skipped when hidden;
the reserved group takes the configured priority; `Sort_Groups_In_Place` pins it
first only while pinned. Documented in the `.ads` doc comments and in
`docs/features.md` (the neighbouring section-API row). `libs/cli/examples/env_vars`
does not exercise the option-bound opt-in, so no example change was required.

Four new tests, each `--@covers llr_17_env.22` (all pass on the implemented API;
none existed before, so there is no red-before state to show for PART B):

* `Test_Option_Env_Category_Pinned_First_Default` — pinned-first, priority 0
  and hidden False by default; the reserved entry renders before the standalone
  one.
* `Test_Option_Env_Category_Unpinned_Priority` — pin cleared + priority 10,
  a category with priority 1 renders first.
* `Test_Option_Env_Category_Hidden` — the reserved category and its entries are
  absent while the inline `[env: NAME]` annotation and standalone entities stay.
* `Test_Option_Env_Category_Getters` — defaults and round-trip of all three
  setters.

The `.22` statement is now fully implemented (PART A + PART B); only
`llr_17_env.15` and `llr_20_shell.32` remain `E-TRACE-UNCOVERED`.

### Gate after both tasks

| gate | result |
|---|---|
| `alr build` debug (libs/cli + tests) | exit 0, 0 errors |
| release build (`ACLIDA_BUILD_MODE=release`) | exit 0, 0 errors |
| `gmake test` | exit 0 — cli **2148/2148**, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28; 0 failed |
| `run-all-backends.sh` (all five) | exit 0 — `ok standard/wide_string/wide_wide_string/vss/uxstring`, 2148 each + probes |
| `tools/run_e2e.sh --all-backends` TERM=dumb / xterm-256color | exit 0 — 136 ok / 0 fail each |
| `gmake format && git diff --exit-code` | clean |
| `gmake validate-reqs` | exit 0 (57 files, 0 errors, 1 pre-existing warning) |
| `gmake trace-check` | exit 2 — 2 `E-TRACE-UNCOVERED` (`llr_17_env.15`, `llr_20_shell.32`) |
| `gmake check-workflow` | exit 0 |
| `regen_pot.sh --check --no-build` | exit 0 |
| `gmake report` | exit 0 |
| `tools/prove.sh cli -- -k --mode=flow` | exit 1 (KI-039), unique normalized error set unchanged |

---

## Follow-up (A55)

`workflow/track2-review-campaign/ENV-FIX-rereview.md` (pi/gpt-5.6-terra) returned
SHIPS with one P2: the `Identity_Only` mask changed help for sensitive options
bound to an environment variable although `llr_17_env.24`'s scope was
environment-variable entities, and the mask was incomplete there (the
repeatable annotation stayed). The human decision A55 extends the requirement to
those options and asks for a complete, consistent mask.

### Requirement (authorised, this item only)

`requirements/llr/llr_17_env.yaml` — `llr_17_env.24` keeps its existing
env-entity text **verbatim** and gains a second paragraph:

> While an option or flag bound to an environment variable is marked sensitive,
> the framework shall likewise display only its name(s), description, value
> placeholder and required/optional status in the help entry -- in the Options
> section and in the reserved category when that is shown -- never a clear-text
> default value, allowed values, delimiter, deprecation or any other annotation
> that could reveal the secret, though a `[sensitive]` marker may be added.

`meta.decision` gains the exact A55 note; `docs/requirements-migration-map.md`
is regenerated. `gmake validate-reqs`: **0 errors** (2 warnings: the pre-existing
`llr_1_cmd.17` and a new `W-RS3` on `.24`, which now deliberately carries two
subject-specific "shall" clauses).

### Code

One predicate, `Identity_Only` in `Build_Annotations`, documented with the
statement citation (`llr_17_env.24 (A55)`), now covers both shapes (standalone
`Environment_Variable'Class`, or any sensitive argument with a resolved
effective environment name). The mask was already complete for delimiters,
default, allowed values/details and deprecation; the repeatable annotation step
now also checks `not Identity_Only`.

* **Arity annotation — kept.** The amended text explicitly allows
  "required/optional status", and the arity annotation is that status (its
  value-count enrichment is part of the same field). The repeatable annotation
  is a separate occurrence-policy marker and is hidden.

### Tests (all `--@covers llr_17_env.24`)

* `Test_Sensitive_Option_Help_Masks_All_Annotations` — one sensitive env-bound
  option declaring default + allowed values + delimiter + deprecation, and one
  sensitive env-bound repeatable option.
  * Before (pre-A55 library, `/tmp/a55_before2.txt`): **2150/2151**, 1 failed —
    `(repeatable)` still rendered
    (`--rotate <ROTATE...>  Rotating secret  (repeatable)  [env: ...]`).
  * After: 2151/2151 — name, description, placeholder and the `[env: ...,
    sensitive]` marker stay; `Allowed`, `[default:`, `values separated by`,
    `DEPRECATED`, the deprecation message and `(repeatable)` are absent.
* `Test_Non_Sensitive_Option_Help_Unchanged` — the same option not sensitive
  keeps allowed values, default, delimiter, deprecation and `(repeatable)`; the
  predicate begins with `Is_Sensitive`, so non-sensitive output is unchanged by
  construction.
* `Test_Sensitive_Option_Without_Env_Unchanged` — the amended text covers
  "bound to an environment variable"; a sensitive option with no env binding
  keeps its allowed values, default and deprecation and has no
  `, sensitive]` marker.

### Gate after A55

| gate | result |
|---|---|
| debug + release `alr build` | exit 0, 0 errors |
| `gmake test` | exit 0 — cli **2151/2151**, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28; 0 failed |
| `run-all-backends.sh` (all five) | exit 0 — `ok standard/wide_string/wide_wide_string/vss/uxstring`, 2151 each + probes |
| e2e `--all-backends` TERM=dumb / xterm-256color | exit 0 — 136 ok / 0 fail each |
| `gmake format && git diff --exit-code` | clean |
| `gmake validate-reqs` | exit 0 (57 files, 0 errors, 2 warnings) |
| `gmake trace-check` | exit 2 — 2 `E-TRACE-UNCOVERED` (`llr_17_env.15`, `llr_20_shell.32`) |
| `gmake check-workflow` | exit 0 |
| `regen_pot.sh --check --no-build` | exit 0 |
| `gmake report` | exit 0 |
| `tools/prove.sh cli -- -k --mode=flow` | exit 1 (KI-039), 1303 lines / 300 unique normalized — unchanged |

---

## Follow-up (A56)

`workflow/track2-review-campaign/ENV-FIX-rereview2.md` (pi/gpt-5.6-terra)
returned SHIPS with two P2: the A55 extension added a second "shall" to
`llr_17_env.24` (new W-RS3), and the amended flag branch had no direct test.
Human decision A56 splits the statement and adds the flag regression test.

### Requirement

`requirements/llr/llr_17_env.yaml`:

* `llr_17_env.24` is restored **exactly** to its pre-A55 form
  (`git show 7cf5c59:requirements/llr/llr_17_env.yaml`): one "shall", original
  decision string, A55 note removed.
* New **`llr_17_env.34`**: the option/flag paragraph moved verbatim, with
  `parent_req: hlr_6_cli_env_config.1`, `verification: test`,
  `implemented_by: Aclida.CLI.Help.Builder`, `legacy: [FUNC-ENV-011]` and
  `meta.decision: "A55/A56 (human, 2026-10-12): sensitive option/flag-bound env
  values masked in help; split from .24 per RS.3"`.
* `docs/requirements-migration-map.md` regenerated; `gmake validate-reqs`:
  **0 errors, 1 warning** (only the pre-existing `llr_1_cmd.17`; no W-RS3 on
  `.24` or `.34`).

The code comment in `Build_Annotations` now cites both statements
(`llr_17_env.24` for the standalone entity, `llr_17_env.34` for an option or
flag bound to an environment variable).

### Tests

* The three A55 option tests are retagged `--@covers llr_17_env.34`
  (`Test_Sensitive_Option_Help_Masks_All_Annotations`,
  `Test_Non_Sensitive_Option_Help_Unchanged`,
  `Test_Sensitive_Option_Without_Env_Unchanged`); the P0-1
  `Test_Sensitive_Help_Masks_Non_Identity_Annotations` now carries
  `llr_17_env.24 llr_17_env.34` (it exercises both an env entity and an
  option-bound delimiter).
* New `Test_Sensitive_Flag_Help_Masks_Non_Identity_Annotations`
  (`--@covers llr_17_env.34`): a sensitive `New_Flag` bound to an env variable
  (with `Default_Value => True`, deprecation) and a sensitive repeatable flag.
  * A flag is a valid env-bound sensitive entity: `Set_Env_Name` /
    `Set_Sensitive` take `Abstract_Argument'Class`, and `Flag` is a descendant.
  * After (no red-before exists: the A55 `Identity_Only` already covers flags):
    **2152/2152** — `--[no-]force` and the description show, no `<FORCE>`
    placeholder (a flag has no value placeholder), `[env: ..., sensitive]` shows,
    and `DEPRECATED`, the message, `[default:` and `(repeatable)` are absent.
    The flag renderer emits no explicit required/optional annotation (an
    optional `--[no-]` switch), which the test documents in place.

### Gate after A56

| gate | result |
|---|---|
| `alr build` | exit 0, 0 errors |
| `gmake test` | exit 0 — cli **2152/2152**, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28; 0 failed |
| `run-all-backends.sh uxstring wide_wide_string` | exit 0 — `ok uxstring`, `ok wide_wide_string`, 2152 each + probes |
| `gmake validate-reqs` | exit 0 (57 files, 0 errors, 1 warning) |
| `gmake trace-check` | exit 2 — 2 `E-TRACE-UNCOVERED` (`llr_17_env.15`, `llr_20_shell.32`); `.24` and `.34` covered |
| `gmake format && git diff --exit-code` | clean |
| `regen_pot.sh --check --no-build` | exit 0 |
