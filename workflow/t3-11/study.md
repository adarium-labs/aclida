# T3-11 study: the i18n translator under the errors-as-values policy

Status: STUDY ONLY. No code, requirement, ADR or test changed. Read-only analysis at base `8011306e`. Nothing was built, run, proved or tested (study rules). Behaviour statements are readings of the code, marked "by reading" where they chain several calls. The list of what was not checked is in § 7.

Question for the human: does the user-supplied translator follow ADR-0042 § 3 (callback exception becomes a `callback-error` outcome, exit 3, first failure wins, effects rolled back), fall back to the default text, or something else? Then, the exact change at the seam.

## 0. Summary

- The translator is user code, reached from 320 consultation sites plus 2 calls to `Localized_Message`, in 28 units (Appendix A). It covers parse errors, validation and constraint messages, the diagnostic renderer, help, version, completion, shortcut administration and failure reports.
- It is **not** an ADR-0042 carrier. ADR-0042 never mentions it. `docs/proof/boundaries.md:114` says B-I18N-1 is "not one of the carriers of ADR-0042". So ADR-0042 § 3 does not cover it today, although every other user callback that raises is caught (hooks, middleware, handlers, predicates, providers, validators).
- Today a translator exception escapes `Run`. Nothing is printed for that message, and no exit code is returned (by reading). The seam says so itself: `libs/cli/src/aclida-cli-i18n.ads:247` "a callback that raises propagates to the caller". `docs/tech-specs/i18n.md:691` repeats it and calls it "exactly like a hook". That is stale: hooks became `callback-error` in ADR-0042.
- Worse: the diagnostic renderer translates the severity word of **every** diagnostic (`libs/cli/src/aclida-cli-diagnostics-rendering.adb:806-807`, `819`, `822`, `825`). A translator that fails on a lookup can abort the report of its own failure. The run-level handler then re-raises the second exception (`aclida-cli-commands-root_command.adb:8421-8426`, `8523-8553`), so the exception that leaves `Run` is the translator's, not the original.
- Framework survey (§ 2): the majority propagates a throwing user hook out of the entry point. picocli is the minority that catches a throwing handler and maps it to an exit code (2 or 1). The only fallback anywhere is the silent default for a **missing** key (picocli), which is a different case.
- Recommendation (§ 4): **Option A2**. Extend ADR-0042 § 3 to the translator. Catch inside `Translate`, record the first failure in the seam, return the default text for that one call, report `callback-error` exit 3 at the run boundary, first failure wins by detection order, and use an identity translator for the rest of the run. Cost **M**. Plus the host-side fallback helper (Option F) so that a missing catalogue entry never reaches the failure path. Final choices are human decisions: § 5.

## 1. Inventory

### 1.1 API and registration

- Request record `Translation_Request` (Kind, Msgid, Msgctxt, Msgid_Plural, N, Params up to 8, Param_Count): `aclida-cli-i18n.ads`. Callback type `Translation_Func` at `:161`.
- Registration: `Set_Translation_Function` stores `Root.Translator` (`aclida-cli-commands-root_command.adb:2107-2110`); `Clear_Translation_Function` at `:2113-2116`.
- Activation (process-wide package state, not thread-safe): `Aclida.CLI.I18n.Activate` (`aclida-cli-i18n.ads:223`) is called at run entry (`root_command.adb:6939`) and in `Generate_Help_Core` (`root_command.adb:3042`).
- Consultation: `Translate` (`aclida-cli-i18n.ads:255`, body `aclida-cli-i18n.adb:83`) returns the msgid when no callback is active, else the callback's result. It is `SPARK_Mode => Off` and its spec comment says "no failure path, no exceptions" (`:247`).
- Call-site helpers (`aclida-cli-i18n-call_sites.ads`): `Tr` (`:79`), `Tr_Template` (`:96`), `Tr_Template_ST` (`:103`), `Tr_Plural` (`:126`), `Tr_Text` (`:146`), `Tr_Text_Plural` (`:151`), `App_Text` (`:159`). The helpers are `SPARK_Mode => Off`. The only call to `Translate` in the library is inside `Call_Sites` (checked by grep, no alias bypasses it).
- Dependency order (matters for § 1.5): `Diagnostics` uses `I18n.Translated_Text` (`aclida-cli-diagnostics.ads:59`), and the renderer calls `Call_Sites` (`aclida-cli-diagnostics-rendering.adb:21`). So `I18n` sits **below** `Diagnostics` and `Recording`.

### 1.2 Call sites by phase

Appendix A lists all 322 lines. Phase rules are in Appendix B.

| Phase | What it translates | Units (main) | Sites |
|---|---|---|---|
| P1 parse | parser diagnostics, unknown command/option, missing value, too many options, unexpected argument | `i18n-parse_messages`, `root_command` (`Run_Core`) | 16 |
| P2 validation / binding | arity, constraints, required options, env values, constrained types, error factories | `arity`, `errors`, `validation*`, `types-constrained-*`, `prerequisites-predicates`, `root_command` | 159 |
| P3 raised-callback text | messages built after a callback raised or rejected | `hooks`, `middleware_chain-callbacks`, `root_command` (`*_Raised_Text`) | 10 |
| P4 diagnostic render | severity words, labels, snippets; every diagnostic | `diagnostics-rendering` | 7 |
| P5 help / version | section titles, annotations, usage, version lines | `help`, `help-builder`, `help-renderer`, `help-list_layout`, `root_command` (`Handle_Help`, `Handle_Version`, `Process_Early_Exit`) | 88 |
| P6 completion | completion scripts and descriptions | `completion-*`, `root_command` (`Handle_Completion`) | 18 |
| P7 shortcut admin | shortcut add/remove/list, root and provider errors | `shortcuts`, `root_command` (`Handle_Shortcut_*`) | 16 |
| P8 run loop / sink | no handler, deprecation warnings, write failures | `execution`, `root_command` (`Run_With_Argv`, sink lines `8599`, `8625`) | 8 |

P4 is small in count but fires for every diagnostic in every run (severity word), so it is the hot path for the recursion problem.

### 1.3 What happens today when the translator raises

Results by reading. Nothing was executed. "Escape" means the exception leaves `Run` through `Run_Core` (`root_command.adb:8421-8426`), which emits `internal-error`, then `Run_With_Argv` (`:8523-8553`) runs `On_Finalize` with `Exit_Internal` and re-raises.

| Phase | Where the exception goes | Output | Exit code |
|---|---|---|---|
| P1 parse | Called inside `Diag.Error (...)` at `root_command.adb:7204` and `7215`, before `Fire_Error_Hooks` (`7206`, `7217`) and `Emit_Diagnostic`. Escapes. | No parse diagnostic; no `On_Parse_Error` hook | None from `Run`; the host gets an exception |
| P2 validation | Escapes from the validator or constraint code. Some callers are in SPARK-On units (see § 1.5). | The error for that value is lost | None from `Run` |
| P3 raised-callback text | Built after the B-CB catch: `hooks.adb:359` (`Raised_Hook_Message`, after `Invoke_Hook_Entry` returned `Raised`) and `middleware_chain-callbacks.adb:227-229` (in `Frame_Raised`, called from the handler at `:250-263`). The translator's exception **replaces** the user's exception. | The user's exception is not reported | None from `Run` |
| P4 render | `Render` raises before `Term.Emit` (`diagnostics-rendering.adb:806`). `Emit_Diagnostic` has already set `Current_Run.Last_Error` (`root_command.adb:474-480`). | This diagnostic is not written. Earlier diagnostics of the run already are. | None from `Run` |
| P5 help, in run | `Generate_Help_Core` frees the document and re-raises (`root_command.adb:3052-3055`). In-run `--help` at `7672` and `8351` reaches the `Run_Core` handler. | No help text (it is built before `Term.Emit`) | None from `Run` |
| P5 help, public API | `Generate_Help` raises to the caller. | none | not applicable |
| P6 completion | Escapes from `Handle_Completion`. | none | None from `Run` |
| P7 admin | Escapes from `Handle_Shortcut_*`. | none | None from `Run` |
| P8 sink | The "cannot write to" report (`root_command.adb:8625`) is built in the sink-failure path; the raise escapes the handler. | The sink-failure report is lost | None from `Run` |

Not audited exhaustively: two `when others => null` handlers at `root_command.adb:3999` and `:4925` sit in the AST/target scan. I did not check whether a translator call is reachable inside them.

### 1.4 The two hard cases

**(a) A raise while rendering another failure's report.**

- Every error diagnostic calls `Tr ("error", "severity")` first (`diagnostics-rendering.adb:806`). So a translator that fails for that lookup makes every error report fail.
- In `Run_Core`, the `when E : others` handler (`root_command.adb:8421-8426`) emits `internal-error`. That emission renders the severity word again, so it raises a second time. The second exception leaves the handler, and `Run_With_Argv` (`:8523-8553`) saves **that** occurrence as `Original` and re-raises it. The original defect is lost.
- The framework has a precedent for this problem, applied to one site only. `Emit_Nested_Run_Rejection` (`root_command.adb:509-521`) prints a fixed, untranslated line and says why: "`Diag_Render.Render` calls `Calls.Tr`, which a host callback could make raise".

**(b) A raise while rendering `--help`.**

- `Generate_Help_Core` activates the seam (`:3042`), and the builder and renderer then call `Tr` for every section title and annotation (`help-builder` 41 sites, `help-renderer` 19, `help` 16, `help-list_layout` 8).
- The text is built as a value before output, so there is no partial help on stdout. The exception reaches the public caller, or in-run `--help`, the `Run_Core` handler. The result is no help and no exit code.

### 1.5 Interaction with the B-CB dispatch and first-failure-wins

- B-CB catches user exceptions in these places only: hook entry (`hooks.adb:352-361`), middleware and handler frames (`middleware_chain-callbacks.adb:250-263`, `282-292`), predicate evaluation (B-CB-1), providers (`Try_*`), and validators (`Validator_Error`, `root_command.adb:274-283`). **None wraps `Translate`.** Inside those handlers the translator is a second, unprotected callback.
- First-failure-wins exists for hooks and middleware: `Failure_Exit_Code` (`root_command.adb:592-600`) and `Run_With_Argv` (`:8556-8562`). The translator path records nothing, so nothing says whether its failure is "first".
- `Recording.Take_Sequence` (`aclida-cli-recording.ads:49`) orders diagnostics, and `Recording.Restore` (`:64`) rolls back diagnostics at checkpoints (middleware `Frame_Raised` restores at `middleware_chain-callbacks.adb:215-221`). A translator failure kept outside the Recording would survive the rollback of the frame it happened in.
- **Design constraint 1 (dependency cycle).** `Translate` cannot record a `Diagnostic`: `Diagnostics` depends on `I18n`. The failure record must live in the seam (package state, as `Activate` already does), and be copied into `Recording` at a run boundary.
- **Design constraint 2 (frame capture).** An exception raised out of `Translate` would be caught by the nearest B-CB handler on the stack, which is misattributed as that middleware's raise. `Run_Middleware` catches `Error : others` at `middleware_chain-callbacks.adb:253`. `Translate` must not raise into the chain.

### 1.6 Requirements that constrain the behaviour

| ID | Constraint | Consequence |
|---|---|---|
| `hlr_5_cli_diagnostics.5` (FUNC-I18N-001..003) | seam; identity default; byte-identical output with no callback | any failure fallback must be silent when nothing failed |
| `hlr_5_cli_diagnostics.6` (FUNC-I18N-004..006) | parameters as-is; the framework never formats or selects plurals | the fallback text is the default text, unformatted |
| `llr_16_i18n.3` | every framework message is produced by the callback, rendered verbatim | a fallback to the default text is an exception to this, and must be stated |
| `llr_16_i18n.4` | parameters passed as-is in a fixed order | sensitive parameters: see Q5 |
| `llr_16_i18n.7` | `Compose_Identity` is total and SPARK-proved | the host's fallback helper already exists |
| `llr_16_i18n` (all seven) | **no statement covers a translator that raises** | the gap is in the requirement set, not only the code |
| `llr_1_cmd.22` | middleware raise: `callback-error`, exit 3, first failure wins, the raising frame's effects discarded | the model for A2 |
| `llr_1_cmd.24` | handler raise, same rule | |
| `llr_3_hooks.8` | `On_Finalize` raise: `callback-error`, not propagated out of `Run` | |
| `llr_7_exit_codes.17` | validator or hook raise → `callback-error`, exit 3 | |
| `llr_9_val.33` | validator raise fails closed; `callback-error` | |
| `llr_17_env.23` | a sensitive argument's exception message is shown as `<redacted>` | applies to callback messages; not stated for translator parameters |
| `llr_20_shell.54` | provider raise → `callback-error` | |

### 1.7 Known issues and tests

- `docs/known-issues.md`: no entry on translator exceptions. KI-025 and KI-037 are unrelated.
- Tests: none installs a translator that raises. `aclida_i18n_tests.adb` and the four other translator-spy units have zero `raise` in their callbacks. `boundaries.md:112` records "not claimed: that an exception raised by the translator is handled".
- A pre-existing ordering point: `Localized_Message` runs before `Fire_Error_Hooks`, so an `On_Parse_Error` hook never sees a parse error whose translation failed.

## 2. Framework survey

Survey by a read-only agent over the clones in `existing/frameworks/` (static reading; no hook executed; uncaught-exception exit codes are language conventions, not verified). Paths relative to `existing/frameworks/`.

| Framework | Message hook? | Throwing user hook | Exit code | Citations |
|---|---|---|---|---|
| clap (Rust) | No translation hook. Extension point: `ErrorFormatter` trait (compile-time). | **Propagates.** No `catch_unwind`; a panic unwinds out of `Error::print`/`exit`. | Panic: 101 (convention). Usage error: 2 | `clap_builder/src/error/format.rs:21-23`; `error/mod.rs:60, 79, 808-815, 245-248`; `util/mod.rs:30` |
| click (Python) | No translation hook. Messages via stdlib `gettext`. Custom text by overriding `ClickException.format_message`/`show`. | **Propagates.** `main()` catches only `Exit` and `Abort`. | Uncaught: 1 (convention). ClickException 1, UsageError 2 | `exceptions.py:5-6, 26-53, 56-65`; `core.py:1417-1449` |
| cobra (Go) | No i18n. Hooks: `SetFlagErrorFunc`, `SetErrPrefix`, templates. | FlagErrorFunc error is returned and printed. A panic is not recovered. Invalid template panics (`template.Must`). Template execution errors on the help path are printed and **swallowed** (exit 0). | Uncaught panic: 2 (convention). Cobra never exits itself | `command.go:328, 376, 358, 905-922, 1125-1168`; `cobra.go:179-190` (`:185`) |
| cliffy (Deno) | No i18n. Hook: `.error(handler)`. | Handler runs in `throw()` with no try. An exception escapes `parse()` and **bypasses** the ValidationError exit code 2. | Uncaught: 1 (runtime). ValidationError 2 | `command/command.ts:1594-1605, 2247, 2594-2628`; `_errors.ts:24-30` |
| commander.js (JS) | No i18n. Hook: `configureOutput({outputError})`, `exitOverride`. | `error()` has no try. A throwing `outputError` skips `exitOverride` and `process.exit`. | Default error exit 1. Uncaught: 1 | `lib/command.js:63-65, 509-522, 534-539, 596-610, 1952-1969`; `typings/index.d.ts:357` |
| oclif (TS) | **Not verified**: the clone is the generator; `@oclif/core` is not vendored. | Not verified | Not verified | `package.json:5, 16` |
| optparse-applicative (Haskell) | No i18n. Customise by replacing `handleParseResult`/`renderFailure`. | Readers are pure `Except`, so reader failures are values. A Haskell `error` escapes. | Usage failures exit **1** (`infoFailureCode`), not 2 | `Types.hs:220-222, 254-259`; `Extra.hs:124-132, 197-201`; `Builder.hs:473, 509` |
| picocli (Java) | **Yes**: ResourceBundle for usage text and descriptions; `IExecutionExceptionHandler`, `IParameterExceptionHandler`, `IExitCodeExceptionMapper`, `IHelpSectionRenderer`. | Missing **key**: silent fallback to the default value (no diagnostic). Missing **bundle**: `MissingResourceException` at configuration time. Handler **throws**: `execute()` catches it, prints the stack trace, and returns a code. | Parse-handler throw: 2. Execution-handler throw: 1. Both overridable | `CommandLine.java:1173-1175, 1230-1244, 1737-1745, 1773-1785, 2169-2196, 8434-8442, 11650-11667` |

**Majority.** Where a hook exists, a throwing user hook propagates out of the parse or run entry point uncaught. The exit code is whatever the language runtime does, and no default text is substituted (clap, click, cobra, cliffy, commander, optparse).

**Minority.** picocli is the only one that catches a throwing handler and maps it to an exit code, printing the trace. Its substitution (default for a missing key) is not triggered by a throw.

**Surprises (from the survey).**
- picocli's docs say error messages are localisable (`raw_picocli/6.3_Internationalization.md:39`), but group-validation errors are hard-coded English (`CommandLine.java:10866-10879`), and only `usage.*` keys are read. Not resolved by the survey.
- cobra's help-path template error is printed and swallowed, so the process exits 0 (`command.go:1152-1155`). An invalid template panics instead.
- click: a translated template with a placeholder mismatch would raise `KeyError` inside `show()` and escape `main()` (`exceptions.py:49-52`, `core.py:1423`). The same risk as Aclida's P3 path.

**Reading for Aclida.** No framework has a translator-specific rule. The majority applies to every hook: propagate. The one framework that maps a handler throw to an exit code (picocli) is closest to A2. The missing-entry fallback (picocli, and gettext) is a different case: a translation that is absent, not one that raises.

## 3. Options

Every option is evaluated at each phase. Cells: displayed text and exit code. "Recorded" means the run reports `callback-error` (exit 3) unless an earlier failure already decided the exit code.

### Option A (ADR-0042 § 3 literally, via exception): rejected

`Translate` raises a dedicated exception; `Run_Core` catches it and reports `callback-error` exit 3 at once.

- Mechanism conflicts with § 1.5: the exception is caught by the nearest B-CB frame (`middleware_chain-callbacks.adb:253`) and misattributed as a middleware raise.
- It also crosses the SPARK-On callers (`validation.adb`) that call into the seam (§ 1.5).
- Cost **S** on paper, but the misattribution makes it unsound. Rejected.

### Option A2 (recommended): record, fall back for that call, report at the boundary

- `Translate` catches every exception from the callback (`when others`). It records name and message in seam state, and returns the msgid (or the call's default text) for that call. No exception leaves `Translate`.
- After the first failure, the seam is an identity translator for the rest of the run. This prevents recursion (§ 1.4a).
- `Run_With_Argv` checks the slot after `Run_Core` returns and before `Finalize_Run`, so `On_Finalize` sees it. `Run_Core`'s handler checks it too. A recorded failure becomes `callback-error` with exit 3, unless an earlier failure decided the exit code (then the text is appended after `"; "`, as `llr_1_cmd.22` does).
- Ordering: detection order (Q3).
- Standalone `Generate_Help` has no run boundary. It cannot report a failure (Q4).

| Phase | Text | Exit | Notes |
|---|---|---|---|
| P1 parse | default text for that message | usage code (2 or 64) if the parser error was detected first; else 3 | parse error still emitted, hook still fires |
| P2 validation | default text | validation code if detected first; else 3 | |
| P3 raised-callback | user's exception kept; translator's appended | user's code | the user's raise is not replaced |
| P4 render | default severity word | unchanged | recursion gone |
| P5 help, in run | default text for failing calls | **3** (`--help` was 0) | consequence to decide: Q2 |
| P5 help, public API | propagate (Q4) | n/a | |
| P6 completion | default text | **3** | |
| P7 admin | default text | as P1/P2 | |
| P8 sink | default text | unchanged | |

- First-failure-wins: a translator failure never replaces a recorded failure. It can only turn a successful run into exit 3.
- SPARK/AoRTE and B-I18N-1: `Translate` is already `SPARK_Mode => Off`, so the proof is unchanged. The benefit is on the caller side: no exception can leave `Translate`, so the implicit "no exception from the callee" assumption of SPARK-On callers (`validation.adb`, whose spec has `SPARK_Mode`, `validation.ads:51`) becomes true by construction. This still needs checking with gnatprove (not run). B-I18N-1's "not claimed" bullet changes from "not handled" to "handled inside `Translate`". The entry should be rewritten as a B-CB-style entry (Q7).
- Test impact: new AUnit cases with a raising translator per phase (parse, validation, help, render, hook and middleware messages, provider messages, sink). Recursion case: raise on `"error"`. First-failure cases: parse, validation, user raise. Redaction case (Q5). Identity after failure. Reset per run. Run under `standard`, `wide_string`, `uxstring` (AGENTS.md backend rule). Plus one bbt scenario for parse and help.
- Docs: ADR-0042 amendment (translator carrier); ADR-0027 note; `tech-specs/i18n.md` § 7 (stale) and § 1 line 655; `boundaries.md` B-I18N-1; requirements (§ 6).
- Cost: **M**.

### Option B: silent fallback to the default text

- As A2 without the record: default text, exit unchanged, nothing printed.
- No first-failure interaction; no recursion; help keeps exit 0.
- A broken catalogue becomes invisible. It is the only option where a translator defect is not reported, which is inconsistent with every other user callback in the repo (§ 4).
- SPARK: as A2 (no exception leaves `Translate`).
- Cost **S**.

### Option B+: fallback with one warning per run

- As B, plus one `warning` diagnostic per run: `translator failed for msgid '<msgid>'; default text used`, with the exception name. Warnings do not count for exit codes (`root_command.adb:592-600`, "Warnings do not count").
- The warning renders through `Tr("warning")`, so the seam must be identity for that render. The same guard as A2.
- Visible, but the exit code stays 0.
- Cost **S/M**.

### Option C: policy per entry point

- Run-level failure paths (P1-P4, P7, P8): A2.
- Success-path output inside a run (P5 help, version; P6 completion): B+.
- Standalone `Generate_Help` (P5 public): propagate (no channel) or B.
- Cheap because the policy is set when the seam is activated. `Activate` gains a policy argument. Entry points set it: `Run_With_Argv` (`:6939`) and `Generate_Help_Core` (`:3042`) to B+ or propagate.
- Cost **M**.

### Option D: keep propagation (status quo, documented)

- Exception leaves `Run`; nothing printed for the message; no exit code.
- Documented as an explicit choice: a host translator bug crashes the run. Requires correcting `tech-specs/i18n.md:691` (stale for hooks) and rewriting B-I18N-1's "not claimed" bullet.
- Keeps the SPARK-On callers exposed to an exception from a callee (§ 1.5).
- Cost **S** (docs only).

### Option E: eager check at activation

- At `Activate`, call the translator once for each published msgid (the `.pot` inventory) with canonical parameters. Any raise refuses the run before any output, exit 3.
- Complement, not replacement: it cannot see parameter- or count-dependent calls (`N`, `Params`). A2 is still needed.
- Calls the translator N extra times per run, with its side effects.
- Cost **M**.

### Option F: host-side fallback (complement to every option)

- Document, and ship a usage example for, a host wrapper: return the msgid for a missing catalogue entry (gettext semantics), and use `Compose_Identity` (`llr_16_i18n.7`) for the template. The host then never raises for a missing entry.
- Changes no framework behaviour. Does not prevent a host from raising.
- Cost **S**.

### Option summary

| Option | Policy | Exit on translator failure | Recursion safe | First failure wins | Cost | Survey match |
|---|---|---|---|---|---|---|
| A (exception) | fail run | 3 (misattributed) | no | no | S, unsound | no framework does this |
| **A2** | record, fall back, fail at boundary | 3 unless earlier failure | yes | yes | **M** | closest: picocli's exit mapping |
| B | silent fallback | unchanged | yes | n/a | S | matches gettext missing-entry; not raises |
| B+ | fallback + warning | unchanged | yes | n/a | S/M | none exactly |
| C | policy per entry point | 3 in failure paths, 0 in help | yes | yes | M | mixed |
| D | propagate | none | n/a | lost | S (docs) | majority (propagate) |
| E | eager check | 3 before output | n/a | yes | M | none |
| F | host fallback | per host | n/a | n/a | S | gettext semantics |

## 4. Recommendation

**Adopt A2 for the run, plus F for the host, and decide Q2 for help.**

Reasons:

1. **Consistency.** Every other user callback that raises becomes `callback-error` exit 3: hooks (`llr_3_hooks.8`), middleware and handlers (`llr_1_cmd.22`, `.24`), validators (`llr_9_val.33`), providers (`llr_20_shell.54`). The translator is the only one that does not. B makes it the single exception to "raising is a defect" (ADR-0042 § 3).
2. **Framework majority.** The majority propagates (§ 2). A2 is a deliberate departure: it is closest to picocli, the one framework that maps a handler throw to a code, and it keeps the output the majority would have lost. Propagation also loses the user's own exception in P3 (§ 1.3). A2 fixes that. B (silent fallback) matches picocli's missing-key case, which is covered by F.
3. **Proof.** A2 is the only option that makes the SPARK-On callers' assumption true by construction (§ 3). It does not change the proof of any Off unit.
4. **Correctness.** A2 fixes the recursion (§ 1.4a) and the exception-replacement problem (§ 1.4a, § 1.5), with a rule that needs no new dependency.
5. **Cost.** M. No proof change, no new dependency, no ADR outside the seam family.

Caveats: A2 turns a broken catalogue into exit 3 for `--help` (Q2); the ordering rule is a human decision (Q3).

## 5. Open questions

Each is a decision. The recommendation is listed first.

- **Q1. Translator failure policy.** (a) Fail the run: `callback-error`, exit 3, first failure wins (A2) **(recommended)**. (b) Silent fallback to the default text (B). (c) Fallback with one warning, exit unchanged (B+). (d) Keep propagation; a host bug crashes the run (D).
- **Q2. Success-path output in a run** (`--help`, `--version`, completion script, shortcut confirmations). Follow Q1 (exit 3), or degrade with a warning and exit 0 (C)? Recommendation: follow Q1 for consistency, unless you prefer a broken catalogue to leave `--help` working.
- **Q3. First-failure order.** When a translator fails while a parse or validation error is being built: is the parser's error first, by detection (recommended: the translator failure is appended after `"; "`, exit stays 2 or the validation code), or is the translator failure first, by render order (exit 3)?
- **Q4. Standalone `Generate_Help`** (public API, no run, no exit code). Propagate (recommended), or return the default text silently?
- **Q5. Sensitive parameters.** The translator receives `Params` as-is (`llr_16_i18n.4`). Should parameters of a sensitive argument be replaced by `<redacted>` before the call (changes the FUNC-I18N-004 contract), or only masked in the failure report (where `llr_17_env.23` already applies to callback messages)? Not established by this study (§ 7).
- **Q6. Rollback.** A translator failure inside a middleware frame that is later rolled back: should it be rolled back too (the seam slot is saved and restored with the Recording checkpoint, recommended), or survive?
- **Q7. Boundary placement.** Is the translator a B-CB carrier (ADR-0042 amendment, a new B-CB entry) or a seam-level exception (B-I18N-1 amended)? Recommendation: amend ADR-0042, since it is one dispatch policy.
- **Q8. Host guidance.** Accept as part of the change: document that a missing entry returns the msgid, and show `Compose_Identity` (F)? Recommendation: yes.

## 6. Implementation lots (if A2 is chosen)

Human decisions come first. Signing off requirements and ADRs is human-only: agents never write `requirements/signoffs.yaml` or run `gmake signoff`.

**Lot 0. Decisions.** Q1-Q8 answered by the human. Recorded with `meta.decision`.

**Lot 1. Decisions and requirements (docs-only).**
- ADR-0042 amendment: translator as a carrier; the § 3 scope; the record-and-fall-back rule. ADR-0027 note: the exception policy.
- `requirements/llr/llr_16_i18n.yaml`: new statement 8 (translator failure: default text for the call, identity after the first failure, record and report, redaction per Q5), with `meta.decision` naming the human decision. Amend statement 3 ("rendered verbatim" now has the failure exception).
- `requirements/llr/llr_7_exit_codes.yaml`: a statement that a translator failure is `callback-error` exit 3, first failure wins (per Q3).
- `hlr_5_cli_diagnostics.yaml`: no change expected. Check trace.
- `docs/proof/boundaries.md` B-I18N-1: rewrite status and "not claimed". Add the B-CB entry (Q7).
- `docs/tech-specs/i18n.md` § 7 and line 655: correct them.
- Guide how-to (`docs/guide`, Diátaxis how-to): writing a translator, the failure contract, `Compose_Identity`. Mermaid only if a diagram is needed.

**Lot 2. Implementation (`libs/cli`).**
- `aclida-cli-i18n.ads` / `.adb`: `Translate` handler; failure slot (name, message, flag); identity after failure; `Activate` resets it; a query for the boundary. Stay in the `SPARK_Mode => Off` island.
- `aclida-cli-commands-root_command.adb`: check the slot after `Run_Core` and in the `Run_Core` handler; ordering rule (Q3); `callback-error` diagnostic with exit 3; sensitive masking (Q5).
- Recording checkpoint (`aclida-cli-recording.adb`, `middleware_chain-callbacks.adb` `Frame_Raised`): save and restore the slot with the checkpoint (Q6).
- No change in hooks, middleware, or the `Call_Sites` helpers (they already call `Translate`).

**Lot 3. Tests.**
- `libs/cli/tests/src/aclida_i18n_tests.adb`: raising-translator cases (§ 3, A2 list), with `--@covers` for the new requirement statements.
- One bbt e2e scenario (parse error, `--help`).
- Build and run under `standard`, `wide_string`, and `uxstring` (`[environment] STRING_TYPE` local trick, not committed; AGENTS.md).

**Lot 4. Gates (foreground, in order).** `gmake build`; `gmake test`; the wide and uxstring builds; `gmake e2e`; `gmake validate-reqs`; `gmake trace-check`; `tools/i18n_extract/scripts/regen_pot.sh --check` (msgids must not change); `gmake prove` for the I18n units (the pure parts stay provable). Then `gmake check-workflow`.

Size: M overall.

## 7. Not run and not checked

- No build, test, proof or e2e run (study rules). Every behaviour claim is by reading.
- Exit codes of uncaught exceptions in each language: conventions, not measured (survey and this study).
- SPARK status of `validation.adb`'s body (inherits the spec's `SPARK_Mode`, `validation.ads:51`): by SPARK default-inheritance, not confirmed by GNATprove.
- Whether `Params` of sensitive arguments are redacted before reaching a translator: not traced.
- Inner `when others` handlers at `root_command.adb:3999` and `:4925`: not checked for translator reachability.
- oclif: not verified (the clone is the generator).

## Appendix A. Call-site inventory (322 sites)

Generated from `libs/cli/src/*.adb` and `*.ads` at `8011306e` by an awk scan (Appendix B). Columns: site, phase, top-level subprogram, msgctxt, msgid. "(composed)" means the msgid is not a literal on the call line or the four lines after it.

| Site | Phase | Subprogram | Kind | msgctxt | msgid |
|---|---|---|---|---|---|
| commands-root_command.adb:6811 | P1 parse | Run_Core | Tr_Text | "note" | "the command line comes from the shortcut '{0}' provided by {1}" |
| commands-root_command.adb:6838 | P1 parse | Run_Core | Tr_Text | "error" | "unknown option '{0}'" |
| commands-root_command.adb:6872 | P1 parse | Run_Core | Tr_Text | "help" | "write '{0}' after the command '{1}'" |
| commands-root_command.adb:6884 | P1 parse | Run_Core | Tr_Text | "note" | "option {0} belongs to the command '{1}'" |
| commands-root_command.adb:7176 | P1 parse | Run_Core | Tr_Text | "error" | "option {0} requires a value" |
| commands-root_command.adb:7189 | P1 parse | Run_Core | Tr_Text | "help" | "write a value after '{0}'" |
| commands-root_command.adb:7204 | P1 parse | Run_Core | Localized_Message | - | (composed; see source) |
| commands-root_command.adb:7215 | P1 parse | Run_Core | Localized_Message | - | (composed; see source) |
| commands-root_command.adb:7365 | P1 parse | Run_Core | Tr_Text | "error" | "unknown command '{0}'" |
| commands-root_command.adb:7385 | P1 parse | Run_Core | Tr_Text | "help" | "to list the commands, run '{0} --help'" |
| commands-root_command.adb:7765 | P1 parse | Run_Core | Tr_Text | "error" | "too many options and values at '{0}' (limit {1})" |
| commands-root_command.adb:7827 | P1 parse | Run_Core | Tr_Text_Plural | "warning" | "unexpected argument {0}" |
| commands-root_command.adb:7842 | P1 parse | Run_Core | Tr_Text_Plural | "note" | "the command collects it as an unknown parameter" |
| i18n-parse_messages.adb:23 | P1 parse | Localized_Message | Tr_Template | "error" | "the option '{0}' has no value" |
| i18n-parse_messages.adb:31 | P1 parse | Localized_Message | Tr_Template | "error" | "option '{0}' does not take a value" |
| i18n-parse_messages.adb:39 | P1 parse | Localized_Message | Tr_Template | "error" | "the option '{0}' is not defined" |
| arity.adb:137 | P2 validation | Validate_Arity | Tr_Template | "error" | "expected exactly {0} value, got {1}" |
| arity.adb:153 | P2 validation | Validate_Arity | Tr_Template | "error" | "expected exactly {0} values, got {1}" |
| arity.adb:172 | P2 validation | Validate_Arity | Tr_Template | "error" | "expected at least {0} value, got none" |
| arity.adb:183 | P2 validation | Validate_Arity | Tr_Template | "error" | "expected at least {0} values, got {1}" |
| arity.adb:202 | P2 validation | Validate_Arity | Tr_Template | "error" | "expected no value, got {0}" |
| arity.adb:211 | P2 validation | Validate_Arity | Tr_Template | "error" | "expected at most 1 value, got {0}" |
| arity.adb:220 | P2 validation | Validate_Arity | Tr_Template | "error" | "expected at most {0} values, got {1}" |
| arity.adb:238 | P2 validation | Validate_Arity | Tr_Template | "error" | "expected {0} to {1} values, got {2}" |
| arity.adb:258 | P2 validation | Validate_Arity | Tr_Template | "error" | "expected at most 1 value, got {0}" |
| arity.adb:271 | P2 validation | Validate_Arity | Tr_Template | "error" | "expected at least {0} value, got none" |
| arity.adb:292 | P2 validation | Describe_Arity | Tr_Template | "error" | "exactly {0}" |
| arity.adb:300 | P2 validation | Describe_Arity | Tr_Template | "error" | "at least {0}" |
| arity.adb:308 | P2 validation | Describe_Arity | Tr | - | "at most {0}" |
| arity.adb:311 | P2 validation | Describe_Arity | Tr_Template | "error" | "at most {0}" |
| arity.adb:320 | P2 validation | Describe_Arity | Tr_Template | "error" | "{0} to {1}" |
| arity.adb:328 | P2 validation | Describe_Arity | Tr | - | To_String_Type ("any number"), "error" |
| arity.adb:331 | P2 validation | Describe_Arity | Tr | - | To_String_Type ("1 or more"), "error" |
| arity.adb:334 | P2 validation | Describe_Arity | Tr | - | To_String_Type ("1 or more"), "error" |
| commands-root_command.adb:4087 | P2 validation | Add_Source_Note | Tr_Text | "note" | "the value comes from the environment variable '{0}'" |
| commands-root_command.adb:4098 | P2 validation | Add_Source_Note | Tr_Text | "note" | "the value of '{0}' comes from the configuration provider '{1}'" |
| commands-root_command.adb:4110 | P2 validation | Add_Source_Note | Tr_Text | "note" | "the value of '{0}' comes from a configuration provider" |
| commands-root_command.adb:4122 | P2 validation | Add_Source_Note | Tr_Text | "note" | "the value is the default of '{0}'" |
| commands-root_command.adb:4176 | P2 validation | Env_Value_Error | Tr_Text | "error" | "the value of the environment variable '{0}' is not valid" |
| commands-root_command.adb:4192 | P2 validation | Env_Value_Error | Tr_Text | "note" | "the value comes from the environment variable '{0}'" |
| commands-root_command.adb:4216 | P2 validation | Env_Validation_Error | Tr_Text | "error" | "the value of '{0}' does not pass validation" |
| commands-root_command.adb:4229 | P2 validation | Env_Validation_Error | Tr_Text | "note" | "the value is the default of '{0}'" |
| commands-root_command.adb:4237 | P2 validation | Env_Validation_Error | Tr_Text | "note" | "the value comes from the environment variable '{0}'" |
| commands-root_command.adb:4323 | P2 validation | Arity_Error | Tr_Text | "error" | "wrong number of values for {0}" |
| commands-root_command.adb:4476 | P2 validation | Constraint_Diagnostic | Tr_Text | "error" | "when {0}, {1} cannot be used" |
| commands-root_command.adb:4490 | P2 validation | Constraint_Diagnostic | Tr_Text | "error" | "when {0}, one of {1} is required" |
| commands-root_command.adb:4504 | P2 validation | Constraint_Diagnostic | Tr_Text_Plural | "error" | "when {0}, {1} is required" |
| commands-root_command.adb:4522 | P2 validation | Constraint_Diagnostic | Tr_Text | "error" | "{0} cannot be used with {1}" |
| commands-root_command.adb:4532 | P2 validation | Constraint_Diagnostic | Tr_Text | "error" | "{0} cannot be used here" |
| commands-root_command.adb:4544 | P2 validation | Constraint_Diagnostic | Tr_Text | "error" | "{0} requires one of {1}" |
| commands-root_command.adb:4551 | P2 validation | Constraint_Diagnostic | Tr_Text | "error" | "{0} requires {1}" |
| commands-root_command.adb:4563 | P2 validation | Constraint_Diagnostic | Tr_Text | "error" | "one of {0} is required" |
| commands-root_command.adb:4570 | P2 validation | Constraint_Diagnostic | Tr_Text_Plural | "error" | "{0} is required" |
| commands-root_command.adb:4583 | P2 validation | Constraint_Diagnostic | Tr_Text | "error" | "options {0} cannot be used together" |
| commands-root_command.adb:4593 | P2 validation | Constraint_Diagnostic | Tr_Text | "error" | "the combination of {0} is not allowed" |
| commands-root_command.adb:4610 | P2 validation | Constraint_Diagnostic | Tr_Text | "note" | "condition of the rule: {0}" |
| commands-root_command.adb:4633 | P2 validation | Constraint_Diagnostic | Tr_Text | "help" | "remove {0}" |
| commands-root_command.adb:4660 | P2 validation | Constraint_Diagnostic | Tr_Text | "label" | "add one of them here" |
| commands-root_command.adb:4666 | P2 validation | Constraint_Diagnostic | Tr_Text_Plural | "label" | "add it here" |
| commands-root_command.adb:4677 | P2 validation | Constraint_Diagnostic | Tr_Text | "help" | "add one of {0}" |
| commands-root_command.adb:4683 | P2 validation | Constraint_Diagnostic | Tr_Text | "help" | "add {0}" |
| commands-root_command.adb:4723 | P2 validation | Constraint_Diagnostic | Tr_Text | "label" | "cannot be used with this" |
| commands-root_command.adb:5022 | P2 validation | Sync_AST_To_Handles | Tr_Text | "error" | "the value of '{0}' is not valid" |
| commands-root_command.adb:5039 | P2 validation | Sync_AST_To_Handles | Tr_Text | "label" | "for the argument '{0}'" |
| commands-root_command.adb:5067 | P2 validation | Sync_AST_To_Handles | Tr_Text | "error" | "the value of '{0}' is not valid" |
| commands-root_command.adb:5085 | P2 validation | Sync_AST_To_Handles | Tr_Text | "label" | "for the argument '{0}'" |
| commands-root_command.adb:5195 | P2 validation | Sync_AST_To_Handles | Tr_Text | "error" | "the value of '{0}' is not valid" |
| commands-root_command.adb:5230 | P2 validation | Sync_AST_To_Handles | Tr_Text | "error" | "the value of '{0}' is not valid" |
| commands-root_command.adb:5793 | P2 validation | Bind_Source_Elements | Tr_Text | "error" | "the value of '{0}' is not valid" |
| commands-root_command.adb:5951 | P2 validation | Bind_Config_Providers | Tr_Text | "note" | "the value of '{0}' comes from the configuration provider '{1}'" |
| commands-root_command.adb:5999 | P2 validation | Bind_Config_Providers | Tr_Text | "error" | "the configuration provider '{0}' failed for '{1}'" |
| commands-root_command.adb:6057 | P2 validation | Bind_Option_Env_Bindings | Tr_Text | "note" | "the value comes from the environment variable '{0}'" |
| commands-root_command.adb:6183 | P2 validation | Apply_Defaults | Tr_Text | "error" | "the value of '{0}' is not valid" |
| commands-root_command.adb:6196 | P2 validation | Apply_Defaults | Tr_Text | "note" | "the value is the default of '{0}'" |
| commands-root_command.adb:6301 | P2 validation | Build_Unexpected_Argument | Tr_Text | "error" | "unexpected argument '{0}'" |
| commands-root_command.adb:6371 | P2 validation | Build_Unexpected_Argument | Tr_Text | "help" | "repeat the option or use a list: '{0}'" |
| commands-root_command.adb:6383 | P2 validation | Build_Unexpected_Argument | Tr_Text | "help" | "repeat the option: '{0}'" |
| commands-root_command.adb:6393 | P2 validation | Build_Unexpected_Argument | Tr_Text_Plural | "note" | "option {0} takes one value per occurrence" |
| commands-root_command.adb:6432 | P2 validation | Build_Repeated_Option | Tr_Text | "error" | "option {0} cannot be used more than once" |
| commands-root_command.adb:6446 | P2 validation | Build_Repeated_Option | Tr_Text | "label" | "first occurrence" |
| commands-root_command.adb:6456 | P2 validation | Build_Repeated_Option | Tr_Text | "label" | "second occurrence" |
| commands-root_command.adb:6464 | P2 validation | Build_Repeated_Option | Tr_Text | "note" | "'{0}' and '{1}' set the same option" |
| commands-root_command.adb:6476 | P2 validation | Build_Repeated_Option | Tr_Text | "help" | "remove one of them" |
| commands-root_command.adb:8003 | P2 validation | Run_Core | Tr_Text | "error" | "the argument '{0}' is required" |
| commands-root_command.adb:8096 | P2 validation | Run_Core | Tr_Text | "error" | "the option '{0}' is required" |
| commands-root_command.adb:8110 | P2 validation | Run_Core | Tr_Text | "label" | "add '{0}' here" |
| commands-root_command.adb:8119 | P2 validation | Run_Core | Tr_Text | "help" | "to give the value from the environment, set '{0}'" |
| commands-root_command.adb:8160 | P2 validation | Run_Core | Tr_Text | "error" | "the value of '{0}' does not pass validation" |
| commands-root_command.adb:855 | P2 validation | Add_Suggestions | Tr_Text | "help" | "a similar option exists: '{0}'" |
| commands-root_command.adb:864 | P2 validation | Add_Suggestions | Tr_Text | "help" | "a similar command exists: '{0}'" |
| commands-root_command.adb:873 | P2 validation | Add_Suggestions | Tr_Text | "help" | "a similar value exists: '{0}'" |
| commands-root_command.adb:884 | P2 validation | Add_Suggestions | Tr_Text | "help" | "similar options exist: {0}" |
| commands-root_command.adb:893 | P2 validation | Add_Suggestions | Tr_Text | "help" | "similar commands exist: {0}" |
| commands-root_command.adb:902 | P2 validation | Add_Suggestions | Tr_Text | "help" | "similar values exist: {0}" |
| errors.adb:109 | P2 validation | Build_Suggestions_Buffer | Tr_Template | "suggestion" | "a similar name exists: '{0}'" |
| errors.adb:126 | P2 validation | Build_Suggestions_Buffer | Tr_Template | "suggestion" | "similar names exist: {0}" |
| errors.adb:179 | P2 validation | Build_Error_Buffer | Tr | - | To_String_Type ("error"), "severity" |
| errors.adb:190 | P2 validation | Build_Error_Buffer | Tr_Template | "error" | "in command '{0}': " |
| errors.adb:213 | P2 validation | Build_Error_Buffer | Tr_Template | "error" | "argument '{0}': " |
| errors.adb:322 | P2 validation | Unknown_Command_Error | Tr_Template | "error" | "unknown command '{0}'" |
| errors.adb:345 | P2 validation | Unknown_Option_Error | Tr_Template | "error" | "unknown option '{0}'" |
| errors.adb:371 | P2 validation | Missing_Required_Error | Tr_Template | "error" | "the option '{0}' is required" |
| errors.adb:377 | P2 validation | Missing_Required_Error | Tr_Template | "error" | "the argument '{0}' is required" |
| errors.adb:393 | P2 validation | Arity_Error | Tr_Template | "error" | "the number of values of '{0}' must be {1}, got {2}" |
| errors.adb:428 | P2 validation | Invalid_Value_Error | Tr_Template | "error" | "value '{0}' is not of the type '{1}'" |
| errors.adb:459 | P2 validation | Parsing_Error_Create | Tr_Template | "error" | "{0} (at position {1})" |
| errors.adb:654 | P2 validation | Invalid_Env_Value_Error | Tr_Template | "error" | "option '--{0}': environment variable '{1}' has the value '{2}', which is not of the type '{3}'" |
| errors.adb:683 | P2 validation | Missing_Required_With_Env_Hint_Error | Tr_Template | "error" | "the option '--{0}' is required" |
| errors.adb:689 | P2 validation | Missing_Required_With_Env_Hint_Error | Tr_Template | "error" | "the argument '{0}' is required" |
| errors.adb:697 | P2 validation | Missing_Required_With_Env_Hint_Error | Tr_Template | "error" | " (or set the environment variable '{0}')" |
| prerequisites-predicates.adb:112 | P2 validation | Default_Message | Tr_Template | "error" | "the command '{0}' requires the file '{1}'" |
| prerequisites-predicates.adb:125 | P2 validation | Default_Message | Tr_Template | "error" | "the command '{0}' requires the directory '{1}'" |
| prerequisites-predicates.adb:138 | P2 validation | Default_Message | Tr_Template | "error" | "the command '{0}' requires the environment variable '{1}'" |
| prerequisites-predicates.adb:151 | P2 validation | Default_Message | Tr_Template | "error" | "the command '{0}' requires the environment variable '{1}' = '{2}'" |
| prerequisites-predicates.adb:166 | P2 validation | Default_Message | Tr_Template | "error" | "the command '{0}' failed the prerequisite '{1}'" |
| prerequisites-predicates.adb:84 | P2 validation | Default_Message | Tr_Template | "error" | "the command '{0}' requires the metadata key '{1}'" |
| prerequisites-predicates.adb:97 | P2 validation | Default_Message | Tr_Template | "error" | "the command '{0}' requires the metadata '{1}' = '{2}'" |
| types-constrained-booleans.adb:17 | P2 validation | Invalid_Enum_Message | Tr_Template | "error" | "value '{0}' is not one of the allowed values: {1}" |
| types-constrained-enumerations.adb:997 | P2 validation | Format_Invalid_Value_Error | Tr_Template | "error" | "value '{0}' is not one of the allowed values: {1}" |
| types-constrained-fixed_point.adb:40 | P2 validation | Invalid_Fixed_Message | Tr_Template | "error" | "value '{0}' is not a number in the range {1}" |
| types-constrained-floats.adb:604 | P2 validation | Invalid_Float_Message | Tr_Template | "error" | "value '{0}' is not a number" |
| types-constrained-floats.adb:614 | P2 validation | Float_Out_Of_Range_Message | Tr_Template | "error" | "value '{0}' is not in the range {1}" |
| types-constrained-integers.adb:591 | P2 validation | Invalid_Integer_Message | Tr_Template | "error" | "value '{0}' is not an integer in the range {1}" |
| types-constrained-modular.adb:538 | P2 validation | Invalid_Modular_Message | Tr_Template | "error" | "value '{0}' is not an integer in the range {1}" |
| types-constrained-strings.adb:1681 | P2 validation | To_String | Tr_Template | "error" | "the value of '{0}' is not one of the allowed values" |
| types-constrained-strings.adb:1691 | P2 validation | To_String | Tr_Template | "error" | "the value of '{0}' is one of the allowed values" |
| types-constrained-strings.adb:1792 | P2 validation | To_String | Tr_Template | "error" | "the length of '{0}' is less than {1}" |
| types-constrained-strings.adb:1800 | P2 validation | To_String | Tr_Template | "error" | "the length of '{0}' is at most {1}" |
| types-constrained-strings.adb:1808 | P2 validation | To_String | Tr_Template | "error" | "the length of '{0}' is more than {1}" |
| types-constrained-strings.adb:1816 | P2 validation | To_String | Tr_Template | "error" | "the length of '{0}' is at least {1}" |
| types-constrained-strings.adb:1824 | P2 validation | To_String | Tr_Template | "error" | "the length of '{0}' is in the range {1} .. {2}" |
| types-constrained-strings.adb:1927 | P2 validation | To_String | Tr_Template | "error" | "the value of '{0}' starts with '{1}'" |
| types-constrained-strings.adb:1940 | P2 validation | To_String | Tr_Template | "error" | "the value of '{0}' ends with '{1}'" |
| types-constrained-strings.adb:1953 | P2 validation | To_String | Tr_Template | "error" | "the value of '{0}' contains '{1}'" |
| types-constrained-strings.adb:302 | P2 validation | Check_String_Constraints | Tr | - | To_String_Type ("the value is empty"), "error" |
| types-constrained-strings.adb:311 | P2 validation | Check_String_Constraints | Tr_Template | "error" | "the length of the value is {0}, expected at least {1}" |
| types-constrained-strings.adb:327 | P2 validation | Check_String_Constraints | Tr_Template | "error" | "the length of the value is {0}, expected at most {1}" |
| types-constrained-strings.adb:355 | P2 validation | Check_String_Constraints | Tr_Template | "error" | "value '{0}' is not one of the allowed values: {1}" |
| types-constrained-strings.adb:374 | P2 validation | Check_String_Constraints | Tr_Template | "error" | "value '{0}' is one of the forbidden values: {1}" |
| types-constrained-strings.adb:406 | P2 validation | Check_String_Constraints | Tr_Template | "error" | "the character {0} is not one of the allowed characters: {1}" |
| types-constrained-strings.adb:434 | P2 validation | Check_String_Constraints | Tr_Template | "error" | "the character {0} is one of the forbidden characters: {1}" |
| types-constrained-strings.adb:468 | P2 validation | Check_String_Constraints | Tr_Template | "error" | "the value does not start with '{0}'" |
| types-constrained-strings.adb:497 | P2 validation | Check_String_Constraints | Tr_Template | "error" | "the value does not end with '{0}'" |
| types-constrained-strings.adb:512 | P2 validation | Check_String_Constraints | Tr_Template | "error" | "the value does not contain '{0}'" |
| validation.adb:222 | P2 validation | Not_Empty | Tr | - | To_String_Type ("the value is empty"), "error" |
| validation.adb:231 | P2 validation | Not_Blank | Tr | - | To_String_Type ("the value is empty"), "error" |
| validation.adb:254 | P2 validation | Not_Blank | Tr | - | To_String_Type ("the value contains only whitespace"), "error" |
| validation.adb:267 | P2 validation | Max_Length | Tr_Template | "error" | "the value is longer than {0} characters" |
| validation.adb:282 | P2 validation | Min_Length | Tr_Template | "error" | "the value is shorter than {0} characters" |
| validation.adb:303 | P2 validation | Alphanumeric_Only | Tr | - | To_String_Type ("the value contains characters that are not letters or digits"), "error" |
| validation.adb:320 | P2 validation | Letters_Only | Tr | - | To_String_Type ("the value contains characters that are not letters"), "error" |
| validation.adb:336 | P2 validation | Digits_Only | Tr | - | To_String_Type ("the value contains characters that are not digits"), "error" |
| validation.adb:410 | P2 validation | Matches_Pattern | Tr_Template | "error" | "the value does not match the pattern '{0}'" |
| validation-concrete_conditions.adb:252 | P2 validation | To_String | Tr_Template | "error" | "not ({0})" |
| validation-concrete_conditions.adb:286 | P2 validation | To_String | Tr | - | To_String_Type ("always"), "error" |
| validation-concrete_conditions.adb:316 | P2 validation | To_String | Tr | - | To_String_Type ("never"), "error" |
| validation-concrete_conditions.adb:40 | P2 validation | To_String | Tr_Template | "error" | "'{0}' is present" |
| validation-concrete_conditions.adb:76 | P2 validation | To_String | Tr_Template | "error" | "'{0}' is absent" |
| validation-concrete_effects.adb:109 | P2 validation | To_String | Tr_Template | "error" | "options {0} must be present" |
| validation-concrete_effects.adb:155 | P2 validation | Evaluate | Tr_Template | "error" | "at least one of the options {0} is required" |
| validation-concrete_effects.adb:171 | P2 validation | To_String | Tr_Template | "error" | "at least one of {0} must be present" |
| validation-concrete_effects.adb:231 | P2 validation | Evaluate | Tr_Plural | "error" | "the option {0} is not allowed" |
| validation-concrete_effects.adb:250 | P2 validation | To_String | Tr_Template | "error" | "'{0}' must not be present" |
| validation-concrete_effects.adb:258 | P2 validation | To_String | Tr_Template | "error" | "options {0} must not be present" |
| validation-concrete_effects.adb:298 | P2 validation | Evaluate | Tr | - | To_String_Type ("the command line does not satisfy a constraint"), "error" |
| validation-concrete_effects.adb:444 | P2 validation | Evaluate | Tr_Template | "error" | "at least one of these conditions must be true: ({0}) or ({1})" |
| validation-concrete_effects.adb:599 | P2 validation | Evaluate | Tr_Template | "error" | "at least one of the options {0} is required" |
| validation-concrete_effects.adb:612 | P2 validation | Evaluate | Tr_Template | "error" | "options {0} cannot be used together" |
| validation-concrete_effects.adb:631 | P2 validation | To_String | Tr_Template | "error" | "exactly one of {0} must be present" |
| validation-concrete_effects.adb:76 | P2 validation | Evaluate | Tr_Plural | "error" | "the option {0} is required" |
| validation-concrete_effects.adb:94 | P2 validation | To_String | Tr | - | To_String_Type ("no requirements"), "error" |
| validation-concrete_effects.adb:99 | P2 validation | To_String | Tr_Template | "error" | "'{0}' must be present" |
| validation-typed_rules.adb:273 | P2 validation | Evaluate_With_Blocking | Tr_Template | "error" | "{0} when {1}" |
| validation-typed_rules.adb:50 | P2 validation | Generate_Auto_Message | Tr_Template | "error" | "this combination is not allowed: {0}" |
| validation-typed_rules.adb:61 | P2 validation | Generate_Auto_Message | Tr_Template | "error" | "{0} when {1}" |
| commands-root_command.adb:258 | P3 raised-callback | Validator_Raised_Text | Tr_Template | "error" | "the validator raised the exception '{0}'" |
| commands-root_command.adb:266 | P3 raised-callback | Validator_Raised_Text | Tr_Template | "error" | "the validator raised the exception '{0}': {1}" |
| commands-root_command.adb:291 | P3 raised-callback | Value_Provider_Raised_Message | Tr_Template | "error" | "the value provider raised the exception '{0}': {1}" |
| commands-root_command.adb:306 | P3 raised-callback | Shortcut_Provider_Raised_Message | Tr_Template | "error" | "the shortcut provider raised the exception '{0}': {1}" |
| commands-root_command.adb:323 | P3 raised-callback | Dump_Provider_Raised_Message | Tr_Template | "error" | "a provider raised the exception '{0}': {1}" |
| hooks.adb:245 | P3 raised-callback | Default_Hook_Error_Message | Tr_Template | "error" | "a hook stopped the run at {0}" |
| hooks.adb:266 | P3 raised-callback | Raised_Hook_Message | Tr_Template | "error" | "the hook at {0} raised the exception '{1}': {2}" |
| middleware_chain-callbacks.adb:43 | P3 raised-callback | Middleware_Raised_Text | Tr_Template | "error" | "the middleware of the command '{0}' raised the exception '{1}': {2}" |
| middleware_chain-callbacks.adb:64 | P3 raised-callback | Handler_Raised_Text | Tr_Template | "error" | "the handler of the command '{0}' raised the exception '{1}': {2}" |
| prerequisites-predicates.adb:266 | P3 raised-callback | Callback_Message | Tr_Template | "error" | "the command '{0}' failed the prerequisite '{1}' with the exception '{2}': {3}" |
| diagnostics-rendering.adb:784 | P4 render | Snippet | Tr | - | "{0}: {1}" |
| diagnostics-rendering.adb:787 | P4 render | Snippet | Tr_Text | "note" | "{0}: {1}" |
| diagnostics-rendering.adb:806 | P4 render | Render | Tr | - | To_String_Type ("warning"), "severity" |
| diagnostics-rendering.adb:807 | P4 render | Render | Tr | - | To_String_Type ("warning"), "severity" |
| diagnostics-rendering.adb:819 | P4 render | Render | Tr | - | To_String_Type ("note"), "severity" |
| diagnostics-rendering.adb:822 | P4 render | Render | Tr | - | To_String_Type ("note"), "severity" |
| diagnostics-rendering.adb:825 | P4 render | Render | Tr | - | To_String_Type ("note"), "severity" |
| commands-root_command.adb:2637 | P5 help | Handle_Help | Tr_Text | "error" | "unknown command '{0}'" |
| commands-root_command.adb:2693 | P5 help | Handle_Version | Tr_Template | "info" | "{0} (no version set)" |
| commands-root_command.adb:3820 | P5 help | Process_Early_Exit | Tr_Template | "info" | "{0} (no version set)" |
| commands-root_command.adb:7688 | P5 help | Run_Core | Tr_Template | "info" | "{0} (no version set)" |
| help.adb:486 | P5 help | Arity_Description | Tr | - | To_String_Type ("(optional, multiple values)"), "annotation" |
| help.adb:489 | P5 help | Arity_Description | Tr | - | To_String_Type ("(required, 1 or more values)"), "annotation" |
| help.adb:492 | P5 help | Arity_Description | Tr | - | To_String_Type ("(required, 1 or more values)"), "annotation" |
| help.adb:498 | P5 help | Arity_Description | Tr | - | "(required, exactly {0} values)" |
| help.adb:501 | P5 help | Arity_Description | Tr_Template | "annotation" | "(required, exactly {0} values)" |
| help.adb:513 | P5 help | Arity_Description | Tr | - | "(required, at least {0} values)" |
| help.adb:516 | P5 help | Arity_Description | Tr_Template | "annotation" | "(required, at least {0} values)" |
| help.adb:530 | P5 help | Arity_Description | Tr | - | "(optional, up to {0} values)" |
| help.adb:533 | P5 help | Arity_Description | Tr_Template | "annotation" | "(optional, up to {0} values)" |
| help.adb:545 | P5 help | Arity_Description | Tr | - | To_String_Type ("(required)"), "annotation" |
| help.adb:549 | P5 help | Arity_Description | Tr | - | "(required, {0} to {1} values)" |
| help.adb:552 | P5 help | Arity_Description | Tr_Template | "annotation" | "(required, {0} to {1} values)" |
| help.adb:587 | P5 help | Get_Option_Arity_Description | Tr_Template | "annotation" | "(exactly {0} values)" |
| help.adb:595 | P5 help | Get_Option_Arity_Description | Tr | - | "(at least {0} values)" |
| help.adb:598 | P5 help | Get_Option_Arity_Description | Tr_Template | "annotation" | "(at least {0} values)" |
| help.adb:606 | P5 help | Get_Option_Arity_Description | Tr_Template | "annotation" | "({0} to {1} values)" |
| help-builder.adb:1013 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1035 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1062 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1073 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1082 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1153 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1158 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1165 | P5 help | Fill_Section | Tr | - | To_String_Type ("DEPRECATED"), "annotation" |
| help-builder.adb:1167 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1171 | P5 help | Fill_Section | Tr_Template | "annotation" | "({0})" |
| help-builder.adb:1218 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1226 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1250 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1253 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1262 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1270 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1283 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1293 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1357 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:139 | P5 help | Overflow_Group_Title | Tr | - | To_String_Type ("Other options"), "help" |
| help-builder.adb:1401 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1404 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1411 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1431 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1479 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1486 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:1510 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:152 | P5 help | Overflow_Marker | Tr_Template | "help" | "{0} more" |
| help-builder.adb:1523 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-builder.adb:682 | P5 help | Build_Annotations | Tr | - | (composed; see source) |
| help-builder.adb:710 | P5 help | Fill_Options_Section | Tr | - | (composed; see source) |
| help-builder.adb:713 | P5 help | Fill_Options_Section | Tr | - | (composed; see source) |
| help-builder.adb:735 | P5 help | Fill_Options_Section | Tr | - | (composed; see source) |
| help-builder.adb:737 | P5 help | Fill_Options_Section | Tr | - | (composed; see source) |
| help-builder.adb:747 | P5 help | Fill_Options_Section | Tr | - | (composed; see source) |
| help-builder.adb:791 | P5 help | Fill_Options_Section | Tr | - | (composed; see source) |
| help-builder.adb:873 | P5 help | Fill_Inherited_Options_Section | Tr | - | (composed; see source) |
| help-builder.adb:897 | P5 help | Fill_Inherited_Options_Section | Tr | - | (composed; see source) |
| help-builder.adb:919 | P5 help | Fill_Positional_Arguments_Section | Tr | - | (composed; see source) |
| help-builder.adb:942 | P5 help | Fill_Positional_Arguments_Section | Tr | - | (composed; see source) |
| help-builder.adb:993 | P5 help | Fill_Section | Tr | - | (composed; see source) |
| help-list_layout.adb:214 | P5 help | Render_Allowed_Detailed | Tr | - | To_String_Type ("Allowed:"), "annotation" |
| help-list_layout.adb:222 | P5 help | Render_Allowed_Detailed | Tr | - | (composed; see source) |
| help-list_layout.adb:233 | P5 help | Render_Allowed_Detailed | Tr | - | (composed; see source) |
| help-list_layout.adb:234 | P5 help | Render_Allowed_Detailed | Tr | - | (composed; see source) |
| help-list_layout.adb:267 | P5 help | Delimiters_Annotation | Tr_Template | "annotation" | "{0}, {1}" |
| help-list_layout.adb:274 | P5 help | Delimiters_Annotation | Tr_Template | "annotation" | "{0} or {1}" |
| help-list_layout.adb:283 | P5 help | Delimiters_Annotation | Tr_Template | "annotation" | "values separated by {0}" |
| help-list_layout.adb:308 | P5 help | Render_Annotation | Tr | - | (composed; see source) |
| help-renderer.adb:198 | P5 help | Delimiters_Annotation | Tr_Template | "annotation" | "{0}, {1}" |
| help-renderer.adb:205 | P5 help | Delimiters_Annotation | Tr_Template | "annotation" | "{0} or {1}" |
| help-renderer.adb:214 | P5 help | Delimiters_Annotation | Tr_Template | "annotation" | "values separated by {0}" |
| help-renderer.adb:241 | P5 help | Annotation_Text | Tr | - | (composed; see source) |
| help-renderer.adb:257 | P5 help | Annotation_Text | Tr_Template | "annotation" | (composed; see source) |
| help-renderer.adb:281 | P5 help | Annotation_Text | Tr_Template | "annotation" | (composed; see source) |
| help-renderer.adb:306 | P5 help | Annotation_Text | Tr | - | To_String_Type ("[empty value accepted]"), "annotation" |
| help-renderer.adb:308 | P5 help | Annotation_Text | Tr | - | To_String_Type ("[empty value accepted]"), "annotation" |
| help-renderer.adb:310 | P5 help | Annotation_Text | Tr | - | To_String_Type ("[empty value accepted]"), "annotation" |
| help-renderer.adb:322 | P5 help | Annotation_Text | Tr | - | To_String_Type (", empty value accepted"), "annotation" |
| help-renderer.adb:325 | P5 help | Annotation_Text | Tr | - | To_String_Type (", empty value accepted"), "annotation" |
| help-renderer.adb:332 | P5 help | Annotation_Text | Tr_Template | "annotation" | (composed; see source) |
| help-renderer.adb:352 | P5 help | Annotation_Text | Tr | - | (composed; see source) |
| help-renderer.adb:360 | P5 help | Annotation_Text | Tr_Template | "annotation" | "({0})" |
| help-renderer.adb:371 | P5 help | Annotation_Text | Tr | - | To_String_Type ("[sensitive]"), "annotation" |
| help-renderer.adb:436 | P5 help | Render_Detailed_Block | Tr | - | To_String_Type ("Allowed:"), "annotation" |
| help-renderer.adb:445 | P5 help | Render_Detailed_Block | Tr | - | (composed; see source) |
| help-renderer.adb:456 | P5 help | Render_Detailed_Block | Tr | - | (composed; see source) |
| help-renderer.adb:457 | P5 help | Render_Detailed_Block | Tr | - | (composed; see source) |
| commands-root_command.adb:9011 | P6 completion | Handle_Completion | Tr_Text | "error" | "the option '{0}' requires a shell" |
| commands-root_command.adb:9019 | P6 completion | Handle_Completion | Tr_Text | "help" | "write the name of the shell: '{0}'" |
| commands-root_command.adb:9044 | P6 completion | Handle_Completion | Tr_Text | "error" | "cannot find the current shell" |
| commands-root_command.adb:9052 | P6 completion | Handle_Completion | Tr_Text | "help" | "write the name of the shell: '{0}'" |
| commands-root_command.adb:9065 | P6 completion | Handle_Completion | Tr_Text | "error" | "the current shell '{0}' is not supported" |
| commands-root_command.adb:9076 | P6 completion | Handle_Completion | Tr_Text | "note" | "supported shells: {0}" |
| commands-root_command.adb:9089 | P6 completion | Handle_Completion | Tr_Text | "error" | "version {1} of {0} is not supported" |
| commands-root_command.adb:9102 | P6 completion | Handle_Completion | Tr_Text | "note" | "the minimum version is {0} {1}" |
| commands-root_command.adb:9137 | P6 completion | Handle_Completion | Tr_Text | "error" | "the current shell '{0}' is not supported" |
| commands-root_command.adb:9169 | P6 completion | Handle_Completion | Tr_Text | "error" | "cannot find the installation path for {0}" |
| commands-root_command.adb:9177 | P6 completion | Handle_Completion | Tr_Text | "help" | "set the environment variable 'HOME'" |
| completion-engine.adb:403 | P6 completion | Get_Option_Completions | Tr | - | (composed; see source) |
| completion-engine.adb:408 | P6 completion | Get_Option_Completions | Tr | - | (composed; see source) |
| completion-install.adb:219 | P6 completion | Reload_Hint | Tr | - | To_String_Type ("Add ~/.zfunc to your fpath and run: compinit"), "info" |
| completion-install.adb:222 | P6 completion | Reload_Hint | Tr | - | To_String_Type ("Add ~/.zfunc to your fpath and run: compinit"), "info" |
| completion-install.adb:227 | P6 completion | Reload_Hint | Tr | - | To_String_Type ("Start a new shell (or run: exec fish)"), "info" |
| completion-install.adb:241 | P6 completion | Unsupported_Message | Tr_Template | "error" | "automatic installation is not available for PowerShell: append the script with '{0}'" |
| completion-shells-registry.adb:337 | P6 completion | Rejection_Message | Tr_Template | "error" | "value '{0}' is not one of the allowed values: {1}" |
| commands-root_command.adb:2551 | P7 admin | No_Root_Error | Tr_Text | "error" | "no root command is set" |
| commands-root_command.adb:2560 | P7 admin | No_Provider_Error | Tr_Text | "error" | "no shortcut provider is registered" |
| commands-root_command.adb:2572 | P7 admin | Shortcut_Usage_Error | Tr_Text | "help" | "use the form '{0}'" |
| commands-root_command.adb:2721 | P7 admin | Handle_Shortcut_Add | Tr_Text | "error" | "a token and an expansion are required" |
| commands-root_command.adb:2745 | P7 admin | Handle_Shortcut_Add | Tr_Text | "error" | "cannot add the shortcut '{0}'" |
| commands-root_command.adb:2755 | P7 admin | Handle_Shortcut_Add | Tr_Template | "info" | "Shortcut '{0}' registered." |
| commands-root_command.adb:2780 | P7 admin | Handle_Shortcut_Remove | Tr_Text | "error" | "a token is required" |
| commands-root_command.adb:2798 | P7 admin | Handle_Shortcut_Remove | Tr_Text | "error" | "cannot remove the shortcut '{0}'" |
| commands-root_command.adb:2808 | P7 admin | Handle_Shortcut_Remove | Tr_Template | "info" | "Shortcut '{0}' removed." |
| commands-root_command.adb:2904 | P7 admin | Handle_Shortcut_List | Tr_Template | "info" | "(from {0})" |
| shortcuts.adb:183 | P7 admin | Add | Tr | - | To_String_Type ("the shortcut token is empty"), "error" |
| shortcuts.adb:189 | P7 admin | Add | Tr | - | To_String_Type ("the shortcut expansion is empty"), "error" |
| shortcuts.adb:224 | P7 admin | Remove | Tr | - | To_String_Type ("the shortcut token is not registered"), "error" |
| shortcuts.adb:280 | P7 admin | Add | Tr | - | To_String_Type ("the shortcut token is empty"), "error" |
| shortcuts.adb:286 | P7 admin | Add | Tr | - | To_String_Type ("the shortcut expansion is empty"), "error" |
| shortcuts.adb:346 | P7 admin | Remove | Tr | - | To_String_Type ("the shortcut token is not registered"), "error" |
| commands-root_command.adb:682 | P8 run | Emit_Hook_Point_Warning | Tr_Template | "warning" | "a hook at {0} reported an error: {1}" |
| commands-root_command.adb:7908 | P8 run | Run_Core | Tr_Text | "warning" | "command '{0}' is deprecated" |
| commands-root_command.adb:7940 | P8 run | Run_Core | Tr_Text | "warning" | "option {0} is deprecated" |
| commands-root_command.adb:8365 | P8 run | Run_Core | Tr_Text | "error" | "the command '{0}' has no handler" |
| commands-root_command.adb:8376 | P8 run | Run_Core | Tr_Text | "help" | (composed; see source) |
| commands-root_command.adb:8599 | P8 run | Run_With_Argv | Tr_Text | "error" | "buffered output on '{0}' is lost" |
| commands-root_command.adb:8625 | P8 run | Run_With_Argv | Tr_Text | "error" | "cannot write to '{0}': {1}" |
| execution.adb:40 | P8 run | No_Handler_Message | Tr | - | To_String_Type ("no handler is registered for the command"), "error" |

## Appendix B. Method

- Scan: `awk` over each `libs/cli/src/*.adb|*.ads`. Enclosing subprogram: nearest preceding top-level declaration (three-space indent). msgid and msgctxt: the nearest `Msgid => "..."` and `Ctxt => "..."` in the call line plus four lines after it.
- Patterns: `Call_Sites.Tr*`, `I18n_Calls.Tr*`, `Calls.Tr*`, bare `Tr (`, `Tr_Template`, `Tr_Text`, `Tr_Plural`, `Tr_Text_Plural`, `Localized_Message`. Excluded: `call_sites.ads/.adb` (declarations and wrappers).
- Alias check: no bare `Tr(` without a space; `Translate` is called only inside `Call_Sites`; the `renames` list shows 28 units.
- Phase rules: `i18n-parse_messages` → P1. `diagnostics-rendering` → P4. `help*` → P5. `completion*` → P6. `shortcuts` → P7. `hooks`, `middleware_chain-callbacks` → P3. `execution` → P8. `prerequisites-predicates` → P3 for `Callback_Message`, else P2. `root_command`: `*_Raised_Text` / `*_Raised_Message` → P3; `Handle_Help`, `Handle_Version`, `Process_Early_Exit` → P5; `Handle_Completion` → P6; `Handle_Shortcut_*`, `Shortcut_Usage_Error`, `No_*_Error` → P7; `Emit_Hook_Point_Warning` → P8; `Run_Core` / `Run_With_Argv` by line: parse lines (6811, 6838, 6872, 6884, 7176, 7189, 7204, 7215, 7365, 7385, 7765, 7827, 7842) → P1; 7688 → P5; 7908, 7940, 8365, 8376, 8599, 8625 → P8; the rest → P2. Everything else → P2.
- Totals: P1 16, P2 159, P3 10, P4 7, P5 88, P6 18, P7 16, P8 8 (sum 322).
