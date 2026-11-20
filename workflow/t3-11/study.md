# T3-11 study: the i18n translator under the errors-as-values policy

Status: STUDY, with the lot-2 implementation notes of 2026-11-20 (§ 3.9, § 3.10, § 3.2 and § 3.3 amendments, Appendix C). The body of the study is the read-only analysis at base `8011306e`: its behaviour statements are readings of the code, except where an amendment says otherwise. § 7 lists what was not checked.

Question for the human: does the user-supplied translator follow ADR-0042 § 3 (callback exception becomes a `callback-error` outcome, exit 3, first failure wins, effects rolled back), fall back to the default text, or something else? Then the exact change at the seam.

## 0. Summary

- The translator is user code. It is reached from 320 consultation sites plus 2 calls to `Localized_Message`, in 28 units (Appendix A). It covers parse errors, validation and constraint messages, the diagnostic renderer, help, version, completion, shortcut administration and failure reports.
- It is **not** an ADR-0042 carrier. ADR-0042 never mentions it. `docs/proof/boundaries.md:114` says B-I18N-1 is "not one of the carriers of ADR-0042". Every other user callback that raises is caught today (hooks, middleware, handlers, predicates, providers, validators).
- Today a translator exception leaves `Run` and reaches the host, on every entry point. What is printed on the way out depends on the entry point (§ 1.3): inside `Run_Core` the handler first tries an `internal-error` line; in the tail of `Run_With_Argv` (normal finalization, sink reports) and in standalone `Generate_Help` nothing is added. The seam says so (`libs/cli/src/aclida-cli-i18n.ads:247`, "a callback that raises propagates to the caller"). `docs/tech-specs/i18n.md:691` repeats it and calls it "exactly like a hook". That is stale for hooks.
- The diagnostic renderer translates the severity word of every diagnostic (`libs/cli/src/aclida-cli-diagnostics-rendering.adb:806-807`, `819`, `822`, `825`). The `internal-error` report is an error diagnostic with no help or note, so its first and only lookup is the word `error` (`:806`). Only a translator that fails on `error` aborts the report of its own failure (§ 1.4, path S). A translator that fails on `warning`, `help` or `note` only does not.
- **Where the fallback lives.** All non-propagating options (A2, B, B+) contain the failure in one place: the `Call_Sites` helpers, because only the helpers own the default text (`Default`). `Translate` keeps its contract. The helpers change; the claim "helpers need no changes" is wrong (§ 3.1).
- **Ordering and rollback.** A translator failure is recorded as a numbered failure in the run's existing failure list (`Recording.Record_Reported`), so it is ordered by the same lowest-number rule as the help and version path (`Builtin_Request_Exit`, `root_command.adb:6596`). A slot examined after `Run_Core` cannot do this (§ 3.2, § 3.4).
- **Recommendation (§ 4): Option A2, numbered.** Contain in the helpers, record the failure with a number, print the recorded failures with the identity seam (in emission order: written where the record is drained, at the next drain of the reported list or else at a final reporting point, § 3.3), and decide the exit code by number. The report is not placed at its number on stderr, and it is not always last (output written after a drain follows it); the number decides the exit code only (Q10). Cost **L** (not M), because the exit decision of every run moves to the numbered rule. Options B and B+ share the containment and the reporting; their costs are given in § 3.5.
- Framework evidence (§ 2) is a comparison of selected reporting hooks in seven verified frameworks. It is not a rule for every hook. The missing-entry fallback (gettext, picocli `ResourceBundle`) is a separate case from a translator that throws.

## 1. Inventory

### 1.1 API and registration

- Request record `Translation_Request` (Kind, Msgid, Msgctxt, Msgid_Plural, N, Params up to 8, Param_Count): `aclida-cli-i18n.ads`. Callback type `Translation_Func` at `:161`.
- Registration: `Set_Translation_Function` stores `Root.Translator` (`aclida-cli-commands-root_command.adb:2107-2110`); `Clear_Translation_Function` at `:2113-2116`.
- Activation: `Aclida.CLI.I18n.Activate` (`aclida-cli-i18n.ads:223`) installs the translator and the locale as process-wide package state (not thread-safe). It is called at run entry (`root_command.adb:6939`, after `Start_Run` at `:6930`) and in `Generate_Help_Core` (`root_command.adb:3042`).
- Consultation: `Translate` (`aclida-cli-i18n.ads:255`, body `aclida-cli-i18n.adb:83`) returns the msgid when no callback is active, else the callback's result. It is `SPARK_Mode => Off`. Its spec says "no failure path, no exceptions" (`:247`) and then that a raising callback propagates.
- Call-site helpers (`aclida-cli-i18n-call_sites.ads`): `Tr` (`:79`), `Tr_Template` (`:96`), `Tr_Template_ST` (`:103`), `Tr_Plural` (`:126`), `Tr_Text` (`:146`), `Tr_Text_Plural` (`:151`), `App_Text` (`:159`). The helpers are `SPARK_Mode => Off`. `Translate` is called only from `Call_Sites` (grep; no alias bypasses it).
- Helper behaviour (`aclida-cli-i18n-call_sites.adb`): when no callback is installed, `Tr_Template_ST` and `Tr_Plural` return their `Default`. When one is installed, they build the request and return `Translate (Request)`. **The request does not carry `Default`.** `Tr_Text` and `Tr_Text_Plural` go through `Tr_Template_ST` and `Tr_Plural`.
- Dependency order: `Diagnostics` uses `I18n.Translated_Text` (`aclida-cli-diagnostics.ads:59`), and the renderer calls `Call_Sites` (`aclida-cli-diagnostics-rendering.adb:21`). So `I18n` sits below `Diagnostics` and `Recording`.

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
| P8 run loop / sink | no handler, deprecation warnings, write failures | `execution`, `root_command` (`Run_With_Argv`, sink reports `8596`, `8622`) | 8 |

P4 is small in count but runs for every diagnostic (the severity word), so it is the recursion path.

Note on the audit: `root_command.adb:3999` and `:4925` are `when others => null` case alternatives in the AST and target scans, not exception handlers. They are not part of the handler audit.

### 1.3 Today: where the exception goes

Results by reading. In every case the exception reaches the host and `Run` returns no exit code. What happens on the way out depends on the entry point:

- **E1: raised inside `Run_Core`** (parse, validation, in-run help, version, completion, shortcut administration, an `On_Finalize` fired inline at `:8297`, and the hook and middleware texts built there). `Run_Core`'s handler (`root_command.adb:8421-8426`) emits `internal-error` through `Emit_Diagnostic` and re-raises. The `Run_With_Argv` handler (`:8523-8553`) then runs `Finalize_Run (Exit_Internal)` while holding the original occurrence, and re-raises the original (§ 1.4, paths L, S, F).
- **E2: raised in the tail of `Run_With_Argv`, after `Run_Core` returned**: normal finalization `Finalize_Run (Code)` (`:8554`; the `On_Finalize` message text and `Emit_Hook_Point_Warning`), and the sink-failure reports (`:8596`, `:8622`). These are outside the inner handler. The only handler is the outer one (`:8657-8660`), which clears `Run_In_Progress` and re-raises. No `internal-error` line is written, and finalization is not run again (it was claimed at `:8457`). A normal `Finalize_Run (Code)` is not the same as finalization while an earlier exception is held (E1): in E1 a translator exception from the finalizer is caught (`:8536`), reported best effort, and the original wins; in E2 it escapes directly and nothing else is printed.
- **E3: standalone `Generate_Help`** (no run). The exception goes to the caller. No handler, no output.

| Phase | Where the exception is raised | Output on the way out (E1 unless stated) |
|---|---|---|
| P1 parse | `Localized_Message` inside `Diag.Error (...)` at `root_command.adb:7204` and `7215`, before the hooks (`7206`, `7217`) and `Emit_Diagnostic` | no parse diagnostic, no `On_Parse_Error` hook |
| P2 validation | the validator or constraint code; some callers are in SPARK-On units (§ 3.1) | the error for that value is lost |
| P3 raised-callback text | built after the B-CB catch: `hooks.adb:359` (after `Invoke_Hook_Entry` returned `Raised`) and `middleware_chain-callbacks.adb:227-229` (in `Frame_Raised`, called from the handler at `:250-263`). The translator's exception replaces the user's. | the user's exception is not reported. In E2 (an `On_Finalize` hook that raised, text built at `hooks.adb:359`): no `internal-error` line either |
| P4 render | `Render` raises before `Term.Emit` (`diagnostics-rendering.adb:806`); `Emit_Diagnostic` has already set `Current_Run.Last_Error` (`root_command.adb:477`) | this diagnostic is not written; earlier diagnostics are |
| P5 help, in run | `Generate_Help_Core` frees the document and re-raises (`root_command.adb:3052-3055`); in-run `--help` at `7672` and `8351` | no help text (built before `Term.Emit`) |
| P5 help, public API (E3) | `Generate_Help` raises to the caller | none |
| P6 completion | `Handle_Completion` | none |
| P7 admin | `Handle_Shortcut_*` | none |
| P8 sink (E2) | the sink-failure report (`root_command.adb:8596`, `8622`) | the report is lost; no `internal-error` line (outer handler only); the exit status the sink rule would have set is lost with it |

### 1.4 Output per path (what the defect paths print)

Paths L, S, F and H apply to E1 (§ 1.3): the exception reached `Run_Core`'s handler (`root_command.adb:8421-8426`), which emits `internal-error` through `Emit_Diagnostic`. `Emit_Diagnostic` renders the diagnostic. The `internal-error` diagnostic is an error with no span, help or note (`Completed`, `:223-235`, adds only the argv, the path and redaction marks), so `Render` makes exactly one severity lookup for it, the word `error` (`diagnostics-rendering.adb:806`). The lookups for `warning` (`:807`), `help` (`:819`) and `note` (`:822`, `:825`) are not reached. The result therefore depends on **which** lookup the translator fails on. Results by reading, for the current code (no change):

- **Path L: the failure is not on the `error` lookup** (a failure specific to one msgid, or to `warning`, `help` or `note` only). The `error` lookup succeeds. `internal-error` is printed (its text is the exception identity, not translated). The handler then re-raises the translator's exception, and the host gets it. Output: the earlier diagnostics, then the `internal-error` line.
- **Path S: the failure is on the `error` lookup** (the translator raises for `Msgid = "error"`, `Msgctxt = "severity"`, so every error diagnostic fails to render). The `internal-error` render raises a second exception. No `internal-error` line is written. `Run_With_Argv` (`:8523-8553`) saves **the second** occurrence and re-raises it. Output: the earlier diagnostics only. The host gets the second exception, not the one that started the failure. This is the only severity case that affects the defect report. A translator that fails only on `warning`, `help` or `note` breaks the rendering of those diagnostics (a warning, a help line, a note) when they are rendered in the run, which is path L for the defect report.
- **Path F: the failure is in finalization held under an earlier exception** (the `Finalize_Run (Exit_Internal)` call of the handler at `:8534`; an `On_Finalize` message or the `On_Finalize` failure report). The handler at `:8536-8551` tries the "On_Finalize hook failed" report. If that render raises, the report is dropped (`when others => null`, `:8547-8549`) and the original exception is re-raised. This is not the E2 case (normal `Finalize_Run (Code)`), where nothing is caught and nothing is printed (§ 1.3).
- **Path H: help.** The help text is built before output, so no partial help is written. The exception reaches the host (or the `Run_Core` handler for in-run `--help`). Standalone `Generate_Help` (E3) has no handler.

In all paths, the earlier output of the run (diagnostics already written, warnings) stays on stderr. "Nothing printed for that message" is therefore true only for the failing message itself.

### 1.5 The first-failure machinery that already exists

- **Numbers.** `Recording.Take_Sequence` (`aclida-cli-recording.ads:49`) hands out numbers. A diagnostic gets its number when it is recorded (`aclida-cli-diagnostics.adb:207-234`, `Item.Recorded_As := Take_Sequence`). A number that is already set is kept (`:219`). The list is `Recording.Reported` (`:53`); `Record_Reported` (`:56`) appends with a new number; `Restore` (`:64`) puts back a saved list and keeps the numbers.
- **Run start and drains.** `Recording.Start_Run` (`aclida-cli-recording.adb`, called at `root_command.adb:6930`) clears the reported list and restarts the numbers. The list is drained, rendered and cleared in two places only: `Builtin_Request_Exit` (for help, version and the built-in help command, `:7674`, `:7696`, `:7716`) and `Emit_Reported_Diagnostics` (after the handler ran, `:8321`), both through `Take_Reported_Diagnostics` (`:6514-6538`, whose `Clear_Reported` at `:6536` empties the list). A run that fails before either point (parse error, validation error, unknown command) never drains it: it returns a code (for example `Usage_Code`, `:7223`) and the reported entries stay in the list.
- **Help and version path.** `Builtin_Request_Exit` (`root_command.adb:6596`) reports every numbered failure in number order and returns the exit code of the lowest-numbered error. Its header says so (`:6581-6595`): "First failure wins everywhere (human decisions 2026-11-13, 2026-11-14)".
- **Other paths.** `Failure_Exit_Code` (`root_command.adb:592-605`), `Late_Failure_Exit_Code` (`:614-627`), and the `Hook_Raised` flag (`:8556-8562`). These do not sort by number.
- **Rollback.** Middleware `Frame_Raised` restores the checkpoint (`middleware_chain-callbacks.adb:215-221`) with `Recording.Restore`. The restored list drops the diagnostics recorded inside the frame.
- **Bounded text.** Recorded failure text is bounded (ADR-0042 amendment 2026-11-09, `docs/adr/0042-*.md:654-675`): `MAX_FAILURE_TEXT_LENGTH = 65 536`, total truncation through `Bounded_Failure_Text` (`Aclida.CLI.Context`).

### 1.6 Interaction with B-CB and the dependency order

- B-CB catches user exceptions only at: hook entry (`hooks.adb:352-361`), middleware and handler frames (`middleware_chain-callbacks.adb:250-263`, `282-292`), predicate evaluation (B-CB-1), providers (`Try_*`), and validators (`Validator_Error`, `root_command.adb:274-283`). **None wraps `Translate`.** Inside those handlers the translator is a second, unprotected callback.
- `Translate` cannot record a `Diagnostic` directly: `Diagnostics` depends on `I18n`. The record must cross the dependency through a callback installed by the run (§ 3.2, the observer).
- An exception raised out of `Translate` would be caught by the nearest B-CB handler on the stack and misattributed as that frame's raise: `Run_Middleware` catches `Error : others` at `middleware_chain-callbacks.adb:253`. This is why no exception may leave the helpers (§ 3.1).

### 1.7 Requirements that constrain the behaviour

| ID | Constraint | Consequence |
|---|---|---|
| `hlr_5_cli_diagnostics.5` (FUNC-I18N-001..003) | seam; identity default; byte-identical output with no callback | with no failure, output does not change |
| `hlr_5_cli_diagnostics.6` (FUNC-I18N-004..006) | parameters as-is; no formatting; no plural selection by the framework | the fallback is the call's `Default`, unformatted |
| `llr_16_i18n.3` | every framework message is produced by the callback, rendered verbatim | a fallback to `Default` is an exception to this; it must be stated |
| `llr_16_i18n.4` | parameters passed as-is in a fixed order | sensitive parameters: Q5 |
| `llr_16_i18n.7` | `Compose_Identity` is total and SPARK-proved | the host's fallback helper exists |
| `llr_16_i18n` (all seven) | **no statement covers a translator that raises** | the gap is in the requirement set |
| `llr_1_cmd.22` | middleware raise: `callback-error`, exit 3, first failure wins, the raising frame's effects discarded | the model for A2 |
| `llr_1_cmd.24` | handler raise, same rule | |
| `llr_3_hooks.8` | `On_Finalize` raise: `callback-error`, not propagated out of `Run` | |
| `llr_7_exit_codes.17` | validator or hook raise → `callback-error`, exit 3 | |
| `llr_9_val.33` | validator raise fails closed; `callback-error` | |
| `llr_17_env.23` | a sensitive argument's exception message is shown as `<redacted>` | applies to callback messages; not stated for translator parameters |
| `llr_20_shell.54` | provider raise → `callback-error` | |

### 1.8 Known issues and tests

- `docs/known-issues.md`: no entry on translator exceptions.
- Tests: no test installs a translator that raises. The translator-spy units have no `raise` in their callbacks. `boundaries.md:112` records "not claimed: that an exception raised by the translator is handled".
- `Localized_Message` runs before `Fire_Error_Hooks` (`root_command.adb:7204` before `7206`), so an `On_Parse_Error` hook never sees a parse error whose translation failed.

## 2. Framework evidence

Scope: a comparison of selected reporting and formatting hooks, from a read-only survey of the clones in `existing/frameworks/` (static reading; no hook executed). It is not a rule for every hook of these frameworks. Uncaught-exception exit codes are language conventions, not verified in the clones.

| Framework | Hook compared | If the user hook throws | Exit code | Citations (in `existing/frameworks/`) |
|---|---|---|---|---|
| clap (Rust) | `ErrorFormatter` trait (compile-time) | no `catch_unwind` on the path; a panic unwinds out of `Error::print`/`exit` | panic: 101 (convention); usage: 2 | `clap_builder/src/error/format.rs:21-23`; `error/mod.rs:60, 79, 808-815, 245-248` |
| click (Python) | `ClickException.format_message` / `show`; messages through stdlib `gettext` | `main()` catches `ClickException` (`core.py:1420`), `OSError` (`:1425`), `Exit` (`:1432`) and `Abort` (`:1445`). An exception from user code that is none of these escapes `main()`. | uncaught: 1 (convention); ClickException 1; UsageError 2 | `click/src/click/core.py:1420-1445` |
| cobra (Go) | `SetFlagErrorFunc`, `SetErrPrefix`, templates | FlagErrorFunc's error is returned and printed; a panic is not recovered; an invalid template panics (`template.Must`); a template execution error on the help path is printed and swallowed | uncaught panic: 2 (convention); cobra itself does not exit | `command.go:328, 376, 358, 905-922, 1125-1168`; `cobra.go:179-190` (`:185`) |
| cliffy (Deno) | `.error(handler)` | the handler runs without a try; an exception escapes `parse()` and bypasses the ValidationError exit code | uncaught: 1 (runtime); ValidationError: 2 | `command/command.ts:1594-1605, 2247, 2594-2628`; `_errors.ts:24-30` |
| commander.js (JS) | `configureOutput({outputError})`, `exitOverride` | `error()` has no try; a throwing `outputError` skips `exitOverride` and `process.exit` | default error exit 1 | `lib/command.js:63-65, 509-522, 534-539, 596-610, 1952-1969` |
| oclif (TS) | **not verified**: the clone is the generator; `@oclif/core` is not vendored | not verified | not verified | `package.json:5, 16` |
| optparse-applicative (Haskell) | `handleParseResult` / `renderFailure` replacement | readers are pure `Except`, so reader failures are values; a Haskell `error` escapes | usage failures: 1 (`infoFailureCode`), not 2 | `Types.hs:220-222, 254-259`; `Extra.hs:124-132, 197-201`; `Builder.hs:473, 509` |
| picocli (Java) | ResourceBundle; `IExecutionExceptionHandler`, `IParameterExceptionHandler`, `IExitCodeExceptionMapper` | a throwing handler is caught: `execute()` prints the trace and returns a code | parse-handler throw: 2; execution-handler throw: 1 (both overridable) | `CommandLine.java:1737-1745, 1773-1785, 2169-2196, 8434-8442` |

Counting over the rows above, and only them: six of the seven verified frameworks let a throwing hook escape or do not catch it on the cited path (clap, click, cobra, cliffy, commander.js, optparse-applicative). picocli catches a throwing handler and maps it to a code. oclif is not verified.

Missing entries are a separate case. picocli returns the default value silently when a bundle key is missing (no diagnostic). gettext returns the msgid when a catalogue has no entry (background knowledge, not checked in the clones). Aclida's FUNC-I18N-001 leaves this to the host, and `Compose_Identity` (`llr_16_i18n.7`) is the helper. A missing entry is therefore not a translator failure and does not enter the options below.

Surprises in the survey, not resolved here:
- picocli's docs say error messages are localisable (`raw_picocli/6.3_Internationalization.md:39`), but group-validation errors are hard-coded English (`CommandLine.java:10866-10879`).
- click: a translated template with a mismatched placeholder raises `KeyError` inside `show()` (`exceptions.py:49-52`), which then escapes `main()`. This is the same risk as Aclida's P3 path.

## 3. Options and shared mechanisms

### 3.1 Containment: where the fallback happens

All options that do not propagate (A2, B, B+) contain the failure in one place: a new internal helper in `Call_Sites`, called by every helper with that helper's own `Default`.

Pseudocode (names other than the existing `Translate`, `Active_Translation_Installed` and the Ada exception attributes are new):

```
function Consult (Request : Translation_Request; Default : String_Type) return String_Type is
begin
   if Translator_Disabled or else not Active_Translation_Installed then
      return Default;                       -- identity after the first failure; Default when no callback
   end if;
   begin
      return Translate (Request);
   exception
      when E : others =>
         return Contain (Ada.Exceptions.Exception_Name (E), Message_Of (E), Default);
   end;
end Consult;
```

- **Policy flag.** `Contain` reads an explicit run-scoped policy, `Failure_Policy`, with two values: `Propagate` (the default, and the value outside any run) and `Fallback` (set by the run at `Recording.Start_Run`, § 3.3). Whether a failure is recorded is a separate, optional piece: the observer (§ 3.2), null or installed.
  - Under `Fallback`, `Contain` sets `Translator_Disabled := True`, calls the observer if one is installed, and returns `Default`. With a null observer the fallback is silent: this is Option B.
  - Under `Propagate` (standalone `Generate_Help`, § 3.6), `Contain` re-raises the original exception and does not set the guard. The standalone case keeps propagation.
  - So the three modes are: A2 = `Fallback` + observer recording an error; B+ = `Fallback` + observer recording a warning; B = `Fallback` + null observer; D = `Propagate` everywhere (no `Consult`).
- Every helper (`Tr`, `Tr_Template`, `Tr_Template_ST`, `Tr_Plural`, `Tr_Text`, `Tr_Text_Plural`) must pass its `Default` into `Consult`. `Tr` uses `Default = Request.Msgid`. **So the helpers change.** This is what the first draft missed. Without `Default` at the containment point, the msgid of a template would be returned, and `{0}` would show unexpanded. For plurals, the `Default` is the count-driven composition, so `N = 1` and `N > 1` keep their historical text.
- `Translate` is unchanged. It still raises, and only `Call_Sites` calls it.
- **Proof position.** Containment is a reading claim: no exception the callback raises leaves `Consult`. It is test-backed (§ 6). It is not an AoRTE claim. `Call_Sites` and `Consult` are `SPARK_Mode => Off`, so gnatprove does not analyse them. Two things must be shown separately, by test and review and not by proof: (i) that `Contain` itself does not raise (the exception name and message conversions, and the bounded-text truncation, are total by contract); (ii) the observer contract (review round 1, P1): `Contain` is **total**. It sets the guard first, bounds the raw exception message before any conversion, makes the conversions only when an observer is installed, and catches any exception of the observer or of the conversions, which it drops. An observer that raises is ignored: the guard stays set and the helper returns its `Default`. A `Storage_Error` while fetching the exception name or message is therefore contained too, not propagated. Tests: `Test_Contain_Empty_Exception_Message`, `Test_Contain_Bounds_Long_Message`, `Test_Observer_That_Raises_Is_Ignored`, `Test_No_Observer_Installed_Contains_Silently` (`aclida_i18n_failure_tests.adb`).
- **Correction (Q-S4, `spark-blocker.md`).** `validation.adb` is `SPARK_Mode => Off`: it has no `SPARK_Mode` of its own, and gnatprove skips every subprogram of its body. So no SPARK-On unit relies on the "no exception from the callee" assumption in it. The SPARK-On function declarations of `validation.ads` that reach the helpers are declared `SPARK_Mode => Off` (boundary B-VAL-2). The containment is a reading claim, not an AoRTE result. B, B+ and A2 all have the containment property.

### 3.2 Recording: the observer and the number

- `I18n` declares an access-to-procedure type `Failure_Observer (Name, Message : String_Type)`, installed by the run, not by `Activate`. It is used by A2 and B+ only. Option B runs under `Fallback` with a null observer (§ 3.1). The body lives in `Root_Command`, which can name `Recording` and `Diagnostics`, so the dependency order holds.
- The observer builds `Diag.Error ("callback-error", ...)` with `Diag.Set_Exit_Code (D, 3)` and records it with `Record_Reported`. It takes the next number at that moment. Its message is the bounded exception text. It calls **no translator** (identity text only), so it cannot recurse.
- **Reserved numbers for parse and validation.** A diagnostic gets its number when it is appended to a list without one (`Append`, `diagnostics.adb:216-223`; `Append_New`, `:209-214`). A parse error is not appended: it is built, then written with `Emit_Diagnostic` (`root_command.adb:7204`, `7215`, `7223`), so today it has no number. A validation failure is numbered when it is appended to the binding list. Under A2 each needs a number, taken when the failure is detected. If it were taken after the text is built, a translator failure during that build would take a lower number and win. To order the failure first, its number is reserved with `Recording.Take_Sequence` before `Localized_Message` (or the text builder) is called, stored as `Decided_By` (§ 3.3), and kept by the diagnostic when it is appended later (`diagnostics.adb:219`). Storing a pre-taken number in a `Diagnostic` needs a framework-only setter, since clients cannot set numbers. Q3 asks whether the reservation is wanted.

  **Design change (lot 2, 2026-11-20).** The setter cannot be a plain operation of `Aclida.CLI.Recording`: `Diagnostic` is a private type of `Aclida.CLI.Diagnostics`, so only that package and its children see the component that holds the number, and `Recording` is a sibling. A private child of `Diagnostics` would see it but cannot be named by `Root_Command` (a private child is visible only inside its parent's hierarchy), and a public operation would let a client choose a number (llr_7_exit_codes.19). The implemented placement keeps the operation in `Recording`, a private child of `Aclida.CLI` that only the framework can name: `Recording.Set_Sequence (D, Number)` calls a setter that the **body of `Diagnostics` installs when it is elaborated** (`Recording.Install_Sequence_Setter (Apply_Sequence'Access)`, with `pragma Elaborate (Recording)` so that the setter is stored in an elaborated body). The setter is the only code outside `Diagnostics` that reaches the component, and nothing in the public API of `Diagnostics` changes. A number is taken with `Recording.Take_Sequence` before the text is built, given to the diagnostic with `Set_Sequence`, and kept by `Diagnostics.Append` (which keeps a non-zero number; `Append_New` would replace it). `Root_Command.Append_Reserved` does both. Every binding failure of the run (positional and option conversion, environment and provider conversion, defaults, validators, arity, required options, typed rules) takes its number before the call that can fail with the translator and appends with it. The decision then reads the numbers back (`Failure_Exit_Code` decides by the lowest error number of the binding list; the help drain `Builtin_Request_Exit` already orders by the numbers of the entries). Test: `Test_Run_Binding_Error_First_Keeps_Usage_Code`, `Test_Run_Binding_Error_First_With_Help_Keeps_Usage_Code`, `Test_Run_Required_Option_Error_First_Keeps_Usage_Code`.
- Printing. Recorded translator failures are not printed when they happen. They stay in the reported list and are printed at the next drain of that list (`Builtin_Request_Exit` or `Emit_Reported_Diagnostics`, § 1.5), else at the final reporting point (§ 3.3). Printing at detection cannot be undone when a frame or a hook is rolled back, and the diagnostics recorded within a rolled-back frame are removed by `Restore`. Printing later keeps that consistent. The consequence is that stderr keeps emission order: the report is written where the record is drained (the next drain, else the final reporting point), so output emitted before that drain precedes it, output emitted after it (tail finalization, sink diagnostics) follows it, and it is not placed at its number on stderr (§ 3.3, "What the user sees"; Q10). Runs without a translator failure print exactly as today (byte-identical).

### 3.3 Run lifecycle and the final reporting point

Run-scoped state:
- `Translator_Disabled` (boolean), `Failure_Policy` (`Propagate` or `Fallback`, § 3.1), `Observer` (access, null by default). They are reset and set at the point where the run's numbers restart (`Recording.Start_Run`, called at `root_command.adb:6930`): guard False, policy `Fallback`, observer installed (A2, B+) or left null (B). All three are cleared on **every exit of `Run_With_Argv`** (guard False, policy `Propagate`, observer null): after the post-report check below on the normal path, and in the exception handler on the defect path. A later standalone `Generate_Help` (E3) or a later run then starts with the guard False and `Propagate`, so a broken translator of a finished run cannot silence the next consultation, and standalone help keeps propagation.
- `Activate` (`:6939`, `:3042`) installs the translator and the locale only. It does **not** reset `Translator_Disabled` or the observer. Otherwise an in-run `--help` (which calls `Generate_Help_Core`, `:3042`) would re-enable a broken translator in the middle of a run.
- `Decided_By` (a recording number, 0 when the run's code is success): the number of the failure that decided the code of the run. Each site of `Run_Core` that returns a failure code takes the number with `Recording.Take_Sequence` when it detects the failure, **before** the failure text is built (this is the reservation of § 3.2, Q3); sites that already number (the binding list, the reported list, `Pending`) keep their numbers. The two drains set it too, from the number of the error that decided their result (`Builtin_Request_Exit` already tracks it as `Result_Number`, `:6627`; `Emit_Reported_Diagnostics` uses the first reported error), so that a translator record created **after** a drain (for example in `On_Finalize`) cannot override an earlier failure's code at step 4. The sites are the failure returns of `Run_Core`; they are enumerated in the plan, not here (§ 7).

Final sequence (A2, numbered). Two exits exist: the defect exit (step 1b) and the normal exit (steps 1a to 7).

1. `Run_Core` returns `Code` (1a) or raises (1b).
   - 1a. A translator failure in `Run_Core` is contained in `Consult` and recorded. On a help, version or built-in help request, `Builtin_Request_Exit` prints the remaining records after the output, in number order, and decides the code by the lowest number (existing rule, § 1.5). After a handler ran, `Emit_Reported_Diagnostics` prints them and returns the code of the first reported error (`:8321`). On the other failing paths (parse error, validation error, unknown command) nothing drains the list yet: the records wait for step 6.
   - 1b. `Run_Core` raised (Paths L, S, F, § 1.4): the exception is a non-translator defect (`Contain` is total, § 3.1, so a translator failure never reaches this handler). The handler (`:8523-8553`) runs `Finalize_Run (Exit_Internal)` as today, then, **before** `Reraise_Occurrence`, prints the remaining records best effort, in its own `begin ... exception when others => null; end` as the finalizer report does (`:8541-8549`), then re-raises the original. No exit code exists on this path, so there is no decision or post-report check. The guard and the observer are cleared here.
2. `Finalize_Run (Code)` (`:8554`): the `On_Finalize` hooks run. A translator failure there is contained and recorded (the next number), and the finalizers continue. If the hook itself raised, `Hook_Raised` is set as today.
3. The `Hook_Raised` rule as today (`:8560-8562`).
4. **Exit decision.** Let `T` be the lowest number among the remaining translator records. If `T` exists and `Code` is success, or `Decided_By > 0` and `T < Decided_By`, `Code` becomes 3. Otherwise `Code` is unchanged. **A non-success code that no numbered failure decided is kept (human decision 2026-11-20, Q-X1):** a handler that ends normally with an exit code it chose itself (`Set_Exit_Code`, no error) is a failed run whose code is its own; a translator failure that comes after the handler (the inline `On_Finalize`, the normal `Finalize_Run`, a sink report) writes its `callback-error` and does not change the code. A code set by a hook before a handler that ends normally counts the same way (`Test_Run_Hook_Set_Exit_Code_Kept_Over_Translator_Failure`). A translator failure recorded before the handler returned has the lower number and still decides (first failure wins). Records already drained at step 1a were decided there. Without a translator record this step does nothing.
5. **Sink checks** as today (`:8571-8653`), on the `Code` of step 4. Their reports go through `Emit_Diagnostic` and may translate. If a sink report is the first translator use and it fails, the failure is contained, the report is written with `Default`, and the record is added. The status rule is the existing one (`llr_39_nfr.8`, `.9`; `:8608`, `:8644`, `:8647`): a write failure or a lost buffer changes the status to `Exit_Failure` **only when `Code` is success**, and a lost reader to `Exit_Lost_Reader` only when `Code` is success. A run that already failed keeps its own status. A record created during a sink report does not change this: the sink failure is the earlier failure.
6. **Final reporting point.** Print every remaining record, in number order, to the active stderr. Each is rendered with the identity seam. The invariant is one-way: **an extant translator record implies `Translator_Disabled`** (the guard is set when the record is made, and saved and restored with the list at the rollback sites, § 3.4). The converse does not hold: a drain (step 1a) clears the list, and the guard stays set until the run exits. So no translator call is made here, because every remaining record implies a disabled guard, and this write cannot add a record. A record already drained at step 1a is not in the list, is not printed again, and was already part of the exit decision.
7. **Post-report sink check (non-recursive).** Run only if step 6 wrote something. Re-evaluate the three facts of step 5 for stderr only (`Term.Write_Failed`, `Term.Broken_Pipe`, `Term.Buffered_Output_Lost` on `Active_Stderr`). If one is **newly** true (it was not true at step 5), apply the existing status rule to `Code` and write nothing: no second report. Reasons: the stream that would carry the report is the failed one, `llr_39_nfr.9` already says that when standard error is itself the failed stream no diagnostic can be printed and the exit status alone reports the failure, and a report here would start a loop of reports and checks. No translator call is made. Under A2, `Code` is non-success whenever a record exists (it is 3 or an earlier failure's code), so the rule leaves it unchanged and the lost final line is not reflected in the status. This is the existing behaviour for a run that already failed. Under B+ (the warning does not decide the exit code) `Code` may be success, and then the rule changes it to `Exit_Failure` (or `Exit_Lost_Reader`).
8. The guard and the observer are cleared; `Run_In_Progress` is cleared as today (`:8655`).

**Amendments of lot 2 (2026-11-20).**
- **Arming the seam (F4).** The policy, the observer and the guard are not set by `Run_With_Argv` before `Run_Core` any more: `Run_Core` arms them (`Enter_Translator_Run`) right after `Recording.Start_Run`. Reason: `Bind_Shortcuts` is the initializer of `Args_Vector` in the declarative part of `Run_Core`, so shortcut providers (user code, which can call the public API, for example `Generate_Help` or the shortcut administration) run **before** `Start_Run`. With the seam armed there, a translator failure inside a provider was contained and recorded, then `Start_Run` cleared the reported list and restarted the numbers: the guard stayed set for the whole run (a translator silenced with no visible record), and the stale number in `Translator_Records` could equal a number of the new run. This is reachable: a provider that consults the seam while the translator of an earlier run is still active (`Activate` is not undone at the end of a run). Before the arming the seam is in the state `Leave_Translator_Run` gives it (`Propagate`, no observer, guard off), so a translator that raises inside a provider reaches the provider's own boundary (B-CB-1, the provider's failure is reported as a provider failure), as it did before T3-11. Test: `Test_Run_Shortcut_Provider_Failure_Leaves_No_Guard`.
- **First failure kept (F3).** The handler of a run can end with a failure that is not a reported diagnostic (`Set_Error`, a prerequisite that raised, no handler). Its number is taken as soon as `Execute_Command` returns (`Handler_Number`, and `Decide`), **before** the inline `On_Finalize` and the reported-list drain of `Run_Core`. When the drain returns a translator record whose number is higher than `Handler_Number`, `Run_Core` does not return the drain's code: the handler's failure line is written and its code returned (rows 7 and 8 of § 3.7 for a failing handler). A translator record with a lower number still decides. Test: `Test_Run_Handler_Error_First_Keeps_Handler_Code`, `Test_Run_Translator_First_Then_Handler_Error_Exits_3`.
- **`Decide` keeps the lowest number** that ended the run (it was "the first call"). `Failure_Exit_Code` calls `Decide (Lowest_Error_Number (Diags))`, so a binding failure decides by the number it was given at detection, not by the moment a site of `Run_Core` returns.
- **Step 1b is not reachable from the public API.** Every user callback is caught at its B-CB boundary and becomes a `callback-error` (exit 3), including a handler that raises `Program_Error` (`Test_Handler_Exception_Is_Exit_3_After_Finalize`). Only a defect of the framework itself reaches the handler of `Run_Core` (`:8554`) and the best-effort write before the re-raise. No test can cause such a defect without a production injection point, so that write is **reviewed, not tested** (open point of the final report).

**What the user sees** (A2, translator fails once, run otherwise fine):
- the run's own output in emission order. The failing lookup shows its default text, and **every later framework text is the English default**, severity words included, because the translator is disabled after the first failure;
- then one `error: ...` line for the `callback-error` (identity text: the exception name and message, bounded). **The rule is emission order**: the line is written where the record is drained, that is at the next drain of the reported list or, when no drain happens, at the final reporting point. It is not placed at its number. So it comes after the diagnostics already written when the drain or the final point is reached, even if they have a higher number. Output written **after** a drain still follows it: after the drain at `:8321` (before `Run_Core` returns) come the normal `Finalize_Run (Code)` output (hook warnings) and the sink diagnostics of the tail (rows 9 and 10 of § 3.7). On a path with no drain, the final point is last. The number decides the exit code only. (On a help or version request the existing drain prints the reported entries in number order, after the help text.) More than one such line only appears after a rollback re-enabled the translator (§ 3.4);
- the exit code of § 3.7.

The alternative, buffering the diagnostics of the run so that the report appears at its number (or always last), is rejected: `Emit_Diagnostic` and `Emit_Diagnostics` write straight to the sink (`:474-507`; 35 lines of `root_command.adb` name them, by grep, plus 24 direct `Term.Emit` lines), so a buffer would change when output appears on every run, including runs without a failure, and a write failure at the end would then lose the whole run's buffered output instead of one line. Q10 asks the human to confirm.

Ordering at step 4 needs the numbers of parse and validation failures. Today those are not recorded when emitted (`Emit_Diagnostic` does not record). This is the L part: it is not a local change.

### 3.4 Rollback

- Every site that saves and restores the reported list must also save and restore `Translator_Disabled`. There are three: the middleware and handler frames (`Run_Middleware` and `Run_Handler` take `Before_Diag`, `middleware_chain-callbacks.adb:243`, `:275`; `Frame_Raised` restores at `:215-221`), the chain's checkpoint (`Next.Checkpoint_Diag`, `:335`, restored from `:217`), and a raising hook (`Invoke_Hook_Entry` takes `Reported_Before` at `hooks.adb:164` and restores it at `:191-193`).
- Consequence: a translator failure recorded inside a frame or hook that is rolled back is removed from the list **and** re-enables the translator.
- The failure text of the rolled-back frame or hook is built after the restore (`Frame_Raised`, `:227-229`; `hooks.adb:359`). If the translator fails again there, that second failure is recorded after the restore and stays, unless an enclosing frame or hook is rolled back later: that restore removes it and puts the guard back to its own saved value (a nested frame has its own `Before_Diag`). A later call is consulted again, and if it fails again it is recorded with a new number, larger than any number used before (numbers only grow, and saturate at the largest number, where later failures tie and the first considered wins: `Successor`, `diagnostics.ads:243-249`).
- **Drained records.** The guard is saved and restored as its own value, not derived from the list, because the list can be emptied by a drain while the guard stays set (one-way invariant, § 3.3: a record implies a disabled guard, not the converse). A restore therefore cannot resurrect a drained record or re-enable the translator after its failure was drained, by reading: the drains (`Builtin_Request_Exit`, `Emit_Reported_Diagnostics`) are called from `Run_Core`'s top level, outside any frame or hook, so no snapshot taken before a drain is restored after it. A hook run in the tail after a drain (`Finalize_Run (Code)`) takes its snapshot after the drain, with the guard already set if an earlier failure was drained. T4 pins this.
- The alternative, a guard that survives the restore, would keep the translator disabled while the record that explains it is gone. The run would then show default texts with no `callback-error`. That is silent, so it is rejected (Q6).

### 3.5 Options

Every non-propagating option uses `Consult` (§ 3.1). They differ in what is recorded.

**Option A (ADR-0042 § 3 literally, by exception): rejected.** `Translate` raises; `Run_Core` reports `callback-error` at once. The exception is caught by the nearest B-CB handler and misattributed as a frame's raise (§ 1.6). It also leaves the SPARK-On callers exposed to an exception from a callee. Cost S, but unsound.

**Option A2, numbered (recommended).** `Consult` runs under `Fallback` (§ 3.1), contains the failure and sets `Translator_Disabled`. The observer records a numbered `callback-error` with explicit code 3. It is written where it is drained: at the next drain of the reported list, else at the final reporting point (§ 3.3), in emission order. The exit code is the lowest-numbered error. Rollback follows § 3.4. Cost **L**: numbering of parse and validation failures and `Decided_By` (§ 3.2, § 3.3), the final reporting point, the post-report sink check and the exit decision for every run (§ 3.3), the guard at the three rollback sites (§ 3.4), the observer and reserved-number setter, and the helper changes. The exit-code table is in § 3.7.

**Option A2, flag (variant): rejected.** The same containment, but the record is a flag (like `Hook_Raised`), printed at once, and the exit code is decided by the flag. The order against other failures is only approximated, and a printed message cannot be undone when a frame is rolled back. Cost M, and it is incoherent with the rollback rule above.

**Option B: silent fallback.** `Consult` runs under `Failure_Policy = Fallback` (§ 3.1) with a null observer: it contains the failure, sets `Translator_Disabled` and returns the default text. No record, nothing printed, exit unchanged. (A standalone `Generate_Help` still propagates: that is the `Propagate` policy outside a run, not an observer question.) Ordering is not an issue, since nothing is recorded. Rollback: the guard is restored at the three rollback sites (§ 3.4) so that later calls consult the translator again. The failure is invisible. Cost M (the helper change and the guard), with no change to the exit decision or the final reporting point.

**Option B+: fallback with one warning.** As B, plus a numbered `warning` record per run through the observer, printed like the A2 record (written where it is drained: at the next drain or at the final reporting point, § 3.3). Warnings do not decide the exit code (`root_command.adb:592-605`). Because `Code` may then be success, the post-report sink check (§ 3.3, step 7) can change it to `Exit_Failure` when the warning itself fails to write. Cost **L**, because it uses the same numbering, reporting path and post-report check as A2.

**Option C: policy per entry point.** Run: A2. In-run success-path output (`--help`, `--version`, completion): B+. Standalone `Generate_Help`: propagate (§ 3.6). Cost L, since it contains A2.

**Option D: propagate (status quo, documented).** No containment. The exception leaves `Run`, as in § 1.3 and § 1.4. Documented as the explicit choice; `tech-specs/i18n.md:691` and the B-I18N-1 "not claimed" bullet must be corrected. The SPARK-On callers stay exposed to an exception from a callee. Cost S (docs).

**Option E: eager check at activation.** Call the translator once for each published msgid at run start, with canonical parameters; if any raises, refuse the run before any output (exit 3). A complement only: it does not see parameter- or count-dependent calls. Cost M.

**Option F: host fallback.** A host wrapper returns the msgid for a missing entry, and `Compose_Identity` for a template. Changes no framework behaviour and does not stop a host from raising. A complement to every option. Cost S (docs and a helper example).

**Containment and the proof, compared across the non-propagating options.** All three contain the callback's exception in `Consult`, by reading. None of them makes an AoRTE claim, because the helpers are `SPARK_Mode => Off`. A2 and B+ also record, so their `Contain` path is longer; that path is not proved either. The difference between A2, B and B+ is the record, not the containment.

### 3.6 Entry points

The columns show the state for the recommended policy (A2). Under B the observer is null and the policy is still `Fallback`; under B+ the observer records a warning.

| Entry | `Failure_Policy` / observer | `Translator_Disabled` at start | Failure behaviour |
|---|---|---|---|
| `Run` / `Run_With_Argv`, `Run_Core` part (E1) | `Fallback`, observer installed at `Recording.Start_Run` (`:6930`); both cleared at every exit of `Run_With_Argv` | reset to False | A2 (numbered; Q1) |
| `Run_With_Argv` tail (E2): `Finalize_Run (Code)`, sink reports, final report | the run's, still set | the run's value | A2: contained and recorded, no `internal-error` line, no escape |
| in-run `--help`, `--version`, built-in help command | the run's (inside `Run`) | the run's value | A2 (Q2) |
| `Generate_Help` called inside a run (a handler calling the public API) | the run's | the run's value | as in-run help; detected by `Run_In_Progress` (`root_command.adb:205`) |
| `Generate_Help` outside any run (public API, E3) | `Propagate`, no observer (cleared at the end of the previous run) | False (cleared at the end of the previous run) | propagate (Q4) |

The standalone case has no failure list and no exit code, so it cannot report a contained failure. Its policy is `Propagate`, as in D, whatever option the run uses. A host wanting a graceful standalone help must use F.

### 3.7 Exit-code table (Option A2, numbered)

Lowest number decides the exit code (steps 1a and 4 of § 3.3). "Printed" is the order of the writes, **not** the number order: the translator's `callback-error` is written where it is drained, at the next drain of the reported list or else at the final point, in emission order (§ 3.3, "What the user sees"). Output written after a drain (tail finalization, sink diagnostics) follows it. Only the help and version drain (`Builtin_Request_Exit`) prints the reported entries in number order, after the help text. Numbers: a parse or validation failure takes its number at detection (Q3 a); a translator record takes its number when the translator fails.

| # | Scenario | Numbers | Printed | Exit |
|---|---|---|---|---|
| 1 | Translator fails in a run that otherwise succeeds | translator 1 | the run's output; then `callback-error` (after the handler: at `:8321`; on a path with no handler: at the final point) | 3 |
| 2 | **Translator first**: an earlier message of the run fails (or, with Q3 b, the parse error's own text), then a parse error is detected | translator 1, parse 2 | the parse error (default text for the failing lookup), **then** `callback-error` at the final point (the parse-error return drains nothing) | 3 |
| 3 | **Other failure first** (Q3 a): the parse error is detected first and its number is reserved; the translator fails while its text is built | parse 1, translator 2 | the parse error (default text), then `callback-error` at the final point | usage code (2 or 64) |
| 4 | **User raise, translator fails building its message**: a user hook raises; the translator fails while the hook's `callback-error` text is built (`hooks.adb:359`) | hook not numbered (`Hook_Raised` flag), translator 1 | the hook's `callback-error` (default text), then the translator's | 3 (both are 3, in either order). The user's exception is reported; propagation loses it |
| 5 | **Rolled-back frame or hook**: the translator fails inside a middleware frame or a hook that then raises | the translator record is removed by `Restore` and the guard is restored; the frame's text is built with the translator enabled | the frame's `callback-error` only. If the translator fails again while that text is built, that second failure is recorded (new, higher number) and printed after | the frame's code (3); the translator is consulted again by later calls |
| 6 | Translator fails inside a middleware frame that is not rolled back | translator 1 | as row 1 | 3 |
| 7 | Translator fails in `On_Finalize`; body succeeded | translator after the body's numbers | at the drain after the handler (`:8321`) when finalization was inline (`:8297`); at the final point when it was the normal `Finalize_Run (Code)` (`:8554`) | 3 |
| 8 | Translator fails in `On_Finalize`; body failed with a usage error | parse 1, translator 2 | the parse error, then `callback-error` at the final point | usage code |
| 9 | **First translator use is in a sink-failure report** (stdout closed; `Code` was success) | the sink failure is not numbered; translator 1 | the sink report (default text), then `callback-error` | `Exit_Failure` (1): the sink rule sets it because `Code` was success (`:8644`; `llr_39_nfr.9`), and the sink failure is the earlier failure |
| 10 | Translator failed earlier (`Code` is 3), then a sink failure is found | translator 1 | the sink report in the identity text (translator disabled). The `callback-error` is written where it is drained: **before** the sink report when a drain happened at `:8321` (handler run), **after** it, at the final point, on a path with no drain | 3: "a run that already failed keeps its own status" (`:8642`, `llr_39_nfr.9`). The sink rule does not override a non-success `Code` |
| 11 | **The final report itself fails to write**: stderr breaks while step 6 writes the record (healthy at step 5) | translator 1 | the line is partly or wholly lost; no second diagnostic (step 7) | 3, unchanged: `Code` is non-success, so the existing status rule does not apply. Under B+ (a warning does not decide the exit, `Code` may be success) the status becomes 1 |
| 12 | Translator fails while the final report is written | not possible: every remaining record implies `Translator_Disabled` (one-way invariant, § 3.3), so step 6 is identity-only | none extra | as before |
| 13 | In-run `--help` with a translator failure | translator 1 | the help text on stdout (default text for the failing call), then `callback-error` on stderr, written by `Builtin_Request_Exit` | 3 (`--help` was 0) |
| 14 | In-run `--help` after an earlier failure (translator disabled) | none new | the help text in default texts; the earlier record is written by `Builtin_Request_Exit` in number order | the lowest-numbered error's code |
| 15 | **A handler ends normally with a non-success exit code it chose** (`Set_Exit_Code (4)`, no error), then the translator fails in `On_Finalize` (Q-X1, 2026-11-20) | handler 1 (the code is numbered when the handler returns), translator 2 | the run's own output, then `callback-error` (at the drain after the handler, `:8321`, or at the final point) | 4: the handler's code is kept, the record is still written. Test: `Test_Run_Handler_Exit_Code_Kept_Over_Translator_Failure` |

Differences for the other options, same scenarios:
- B: no record and no `callback-error` line. The exit is the code the run would have had without the translator problem (0, or the other failure's code) in every row. The default text is used from the failing call on.
- B+: as B, plus one `warning` line, written like the A2 record (where it is drained, in emission order). The exit is unchanged, except in row 11: when the warning is the only thing that failed to write and `Code` was success, step 7 sets `Exit_Failure` (or `Exit_Lost_Reader`).
- D: no row exits normally; each failing message propagates to the host (§ 1.3, E1 to E3).

### 3.8 Output per path under A2

The paths of § 1.4 and the entry points of § 1.3 map as follows. Under A2 no translator exception reaches `Run_Core`'s handler, so paths L and S no longer end in an escape caused by the translator.

- **Path L / E1** (one msgid fails): contained in `Consult`; the run continues; output is the default text for that call plus the recorded `callback-error`, written where it is drained (§ 3.3).
- **Path S** (the `error` lookup fails): the first failing `error` lookup is contained in `Consult`, which disables the translator. Every later lookup, including the `error` word of the report itself, is identity. The record is written like any other. A translator that fails on `warning`, `help` or `note` only is contained the same way, and the run continues. Only a non-translator defect can still reach `Run_Core`'s handler (`Contain` is total, § 3.1). If one does, its `internal-error` line is rendered with the identity seam, so it is written, and the pending records are written best effort before the re-raise (§ 3.3, step 1b).
- **Path F** (finalization under an earlier exception): a translator failure in the finalizer is contained and recorded; the finalizer completes; the pending records are written best effort before the original exception is re-raised (step 1b).
- **E2** (`Finalize_Run (Code)` and the sink reports in the tail): contained and recorded; nothing escapes; the sink report is written with its default text (rows 9 and 10 of § 3.7), and the status rule of step 5 applies as today.
- **Path H / in-run help**: the help text is complete (default text for the failing call); the record is written by `Builtin_Request_Exit` (rows 13 and 14).
- **E3** (standalone `Generate_Help`): propagates, as in D (Q4).

### 3.9 Redaction of sensitive values (H.Q5, implemented in lot 2)

Rule (H.Q5, `llr_16_i18n.11`): a translator sees only redacted sensitive values at every call site; the `callback-error` report masks the exception message of a consultation that carried one.

**Mechanism.** The first implementation redacted only a parameter that was already the marker, so every site had to redact before it called a helper; the audit found 14 sites where the raw value of a sensitive argument reached a translator parameter (typed conversion and validation messages, `completion-shells-registry.adb`, two sites of `root_command.adb`) and about 19 left undecided (provider and hook exception text, surplus-token messages). Redacting site by site cannot be shown complete. The lot now redacts at **two places**, both fed by one run-scoped registry (`Translator_Failure.Add_Sensitive_Value`, cleared when the run starts and on every exit):

1. **The seam, for parameters the framework builds from a value it knows** (`Call_Sites.Consult` → `Translator_Failure.Redact`). A parameter is replaced, whole, by `<redacted>` when it **equals** a registered value, or holds it as a **whole delimited occurrence**: the characters on each side are not an ASCII letter or digit (a quote, a space, a comma, `=`, `-`, the start or the end of the parameter, any non-ASCII character), the edge of a value that is itself not a letter or digit needing no delimiter. The comparison ignores case. A parameter that only has the value inside a word (the secret `a` in `alpha`, `--max-age`, `banana`) is passed as it is. There is no length threshold. The rule can only err on the masking side: every non-ASCII or punctuation character is a delimiter.
2. **The source, for opaque text** (`Call_Sites.Opaque` → `Translator_Failure.Redact_Text`). A text the framework does not format (the message of a user callback, a join of tokens) can hold the value anywhere, so **every occurrence** of every registered value is replaced by the marker, inside words too and whatever the case. The places of all the values are marked on the original text and merged (values that contain or overlap one another, such as `ab` and `abcdef`, or `abc` and `cde`, leave no remnant of either, whatever the order of registration); a value that lies in the truncation marker neither hides the cut remnant of another value nor is rewritten by it (found by the review of 2026-11-20, `Test_Opaque_Text_Handles_Overlapping_And_Marker_Values`). The call is made where the text is taken, before it is cut, quoted or joined by anything else (the sites are the `OP` rows of Appendix C).

The registry is filled where the framework first holds the raw value of an effectively sensitive argument, **before** the call that can build text from it: the value tokens of a sensitive scope (`Register_Sensitive_Tokens`, the set the renderer redacts, A91/A92), each positional and option value before `Rejection_Message` and `Add_Value_From_String`, each standalone environment value, each option-bound environment and provider element and field (`Bind_Source_Elements`), and each declared default (`Apply_Defaults`) (`Note_Sensitive_Value`).

**Transformations between a sensitive value and a translator parameter, and how each is covered** (human decision 2026-11-20):

| Transformation | Where | Coverage |
|---|---|---|
| none: the value is the parameter | typed conversion and validation messages (`Value`, `Input`), `errors.adb` factories, `completion-shells-registry.adb`, unknown command or option tokens | equality at the seam (case-insensitive) |
| quoting, `--name=value`, bracketing | `Quoted (...)`, attached option values, `Format_*` lists | delimited occurrence at the seam: a quote, `=`, a space, a comma are delimiters |
| case folding | the typed layer matches case-insensitively (`To_Lower`) but builds its messages from the raw value; a callback may echo any case | the comparison ignores case; `Redact_Text` replaces whatever the case |
| join of several tokens or values | `Build_Unexpected_Argument` (`List`, `Again`), the surplus tokens (`unexpected argument {0}`) | `Opaque` at the three join sites: every occurrence, any delimiter, inside words |
| truncation | `Bounded_Failure_Text` (a failure text over 65 536 characters ends with `[truncated]`); the 200-character bound of the failure report | `Redact_Text` also masks the end of the kept part when it is the beginning of a value; the report is redacted **before** it is bounded; the renderer redacts a token before it cuts the window |
| exception message of a user callback | hooks, middleware, handlers, providers, predicates, shortcut providers, `On_*` reports | `Opaque` at each site (`OP`); `Shown` (a sensitive argument's validator) is masked before the call and passed through `Opaque` too |
| conversion text | the typed layer's exception text and `Validation_Failure` messages are outcome messages, not translator parameters | not a parameter; the masking of the diagnostic is as before (A84/A86) |
| encoding | `Message_Of` decodes UTF-8; the typed layers build outcome messages with `To_String_Type` (Latin-1 view of UTF-8 bytes) | those are outcome messages, not parameters; the parameters carry the value as it was read, so equality holds |
| completion, suggestions, help | no argument value: the candidates and descriptions are declared by the developer; a sensitive default is hidden by the help builder | nothing to redact |

Consequences, stated: (1) a value that is registered is redacted wherever the rule above finds it, including the call sites that the study did not enumerate by hand; (2) opaque text over-masks by design: a one-letter secret removes every occurrence of that letter from a callback's message (never leaking has priority over the text of a callback); a framework parameter is masked only where the value is the whole parameter or a whole delimited token, so a range text `1 .. 16` is masked when the secret is `1` (the token is whole and delimited: ambiguous, so masked); (3) the value is redacted for the translator only: the text the framework shows when no translator is installed is unchanged, so a run without a sensitive argument is byte-identical to main. A run **with** a translator and a sensitive argument now shows `<redacted>` where main passed the raw value to the translator; (4) a value that never reaches the registry (an unknown command word that no sensitive scope owns, `commands-root_command.adb:2756`, `7588`) is not redacted; the renderer treats those tokens the same way.

**Run-time safety of the redaction** (Terra review round 1, 2026-11-20). `Holds_Delimited`, `Redact` and `Redact_Text` never form a sum of a position and a length before it is tested against its bound: the room left is computed by subtraction (`Text_Length - (Found - 1) - Value_Length`, `Found - 1 > Kept - Value_Len`), the run-merging loop is a `for` loop over `2 .. Whole`, the scan stops at `Found >= Kept` before it increments, and `Register_Sensitive_Tokens` tests `Token < Length` instead of `Token + 1 <= Length`. `Redact` and `Redact_Text` are total: whatever they raise, every parameter (the text) is masked, so an exception during redaction cannot be taken for a translator failure or reach a call site. Tests: `Test_Redaction_Boundaries` (the empty text and parameter, a value as long as or longer than the text, at either end, adjacent, a text that is only the truncation marker, and the bound of the failure report on constrained Strings at the top of the index range).

Not claimed: a value that a user callback transforms before it echoes it (hash, reversal, base64, a different encoding) is not recognised; the framework does not cut an exception message itself, so a runtime limit on the length of an exception message would leave a prefix of an echoed value that the rule cannot see.

Audit: Appendix C (every one of the 322 sites, one status each). Tests: `Test_Sensitive_Value_Is_Redacted_Before_Translator`, `Test_Short_Secret_Masks_Only_Where_It_Is_The_Value`, `Test_Quoted_Folded_And_Joined_Values_Are_Masked`, `Test_Opaque_Text_Loses_Every_Occurrence` (including a real `Bounded_Failure_Text` cut), `Test_Failure_Report_Masks_A_Value_In_The_Message`, `Test_Sensitive_Value_Failure_Report_Is_Masked`, `Test_Sensitive_Registry_Ignores_Empty_And_Clears` (the seam); `Test_Run_Sensitive_Conversion_Value_Is_Redacted`, `Test_Run_Sensitive_Conversion_Failure_Report_Is_Masked`, `Test_Run_Sensitive_Value_In_Hook_Message_Is_Redacted`, `Test_Run_Folded_Echo_In_Hook_Message_Is_Redacted`, `Test_Run_Short_Secret_Masks_Only_The_Value`, `Test_Run_Sensitive_Env_Value_Is_Redacted`, `Test_Run_Without_Sensitive_Value_Passes_Parameters` (a run); on the five backends.

### 3.10 A non-success code that no numbered failure decided (decided: kept)

Step 4 of § 3.3 did not say what happens when the run's code is not success and no numbered failure decided it. The case reachable is a handler that ends normally but chose a non-zero exit code with `Set_Exit_Code` and no error. **Human decision 2026-11-20 (Q-X1): the code is kept**, as the hook rule does (`Test_Raising_Post_Hook_After_Nonzero_Exit_Code`); the `callback-error` is still written. Implemented: the handler's code is numbered when the handler returns (`Handler_Number`, `Decide`), so the drain of the inline finalization (`:8321`) no longer returns the translator's code over it, and step 4 keeps it. § 3.3 step 4 and row 15 of § 3.7 are corrected.

## 4. Recommendation

**Adopt A2, numbered (Option A2).** Cost **L**, and say so in the planning. Contain in the helpers; record with a number through the run's observer; write the record in emission order, where it is drained (next drain of the reported list, else the final reporting point, with a non-recursive post-report sink check); decide the exit by number.

Reasons:

1. **Consistency.** Every other user callback that raises becomes `callback-error` exit 3 (`llr_3_hooks.8`, `llr_1_cmd.22`, `llr_1_cmd.24`, `llr_9_val.33`, `llr_20_shell.54`). The translator is the only user callback that does not. B makes it the single exception to "raising is a defect".
2. **Mechanism already in the repo.** Numbered first-failure ordering exists for the help and version path (`Builtin_Request_Exit`), with human decisions behind it. A2 reuses it. A flag (A2 variant) would not order against other failures and would print before rollback is known, so it is rejected.
3. **Framework evidence.** Six of the seven compared frameworks let a throwing hook escape; picocli maps it to a code (§ 2). A2 is closest to picocli on the exit code, and it keeps the user's own exception when a translator fails inside a user callback (P3), which propagation loses (§ 1.3).
4. **Proof.** A2 contains the exception in `Consult`, as B does. It makes no AoRTE claim in either case. The benefit over D is that SPARK-On callers no longer depend on an unmodelled exception from a callee (by containment, test-backed).
5. **Cost.** L, because the exit decision for numbered failures and the numbering of parse and validation failures move. B is M and is the fallback if the human rejects the consistency argument.

Caveats: A2 turns a broken catalogue into exit 3 for `--help` (Q2); the parse-failure reservation is a human decision (Q3); the redaction question is open (Q5); the report is written in emission order, at its drain or at the final point, not at its number and not always last (Q10).

## 5. Open questions

Each is a decision. The recommendation is listed first.

- **Q1. Policy for a run.** (a) A2 numbered: exit 3, first failure wins by number **(recommended)**. (b) B: silent default text, exit unchanged. (c) B+: default text with a warning. (d) D: propagate, a host bug crashes the run.
- **Q2. Success-path output in a run** (`--help`, `--version`, completion). Follow Q1 (exit 3), or degrade with a warning and exit 0 (C)? Recommendation: follow Q1 for consistency.
- **Q3. Reserved numbers for parse and validation failures.** (a) Reserve the number before the text is built, so a parse or validation failure is ordered before a translator failure that happens while its text is built (row 3 of § 3.7) **(recommended)**. (b) Do not reserve: the translator failure takes the lower number and decides the exit (row 2). Either way, the numbering of parse and validation failures (§ 3.2) is part of the L cost.
- **Q4. Standalone `Generate_Help`** (no run, no exit code). Propagate **(recommended)**, or return the default text silently (B for this entry only)?
- **Q5. Redaction (narrowed).** Redaction is applied before translation at least in the environment-value constructor: `aclida-cli-errors.adb:650` replaces the value with `<redacted>` before `Tr_Template` (`:654`). The sensitive environment diagnostic at `root_command.adb:4172` passes the variable name, not the value (`:4179`). Full coverage is **not established**: this study did not trace every call site for sensitive inputs. Open: must the translator-failure report (exception message) be masked for a sensitive argument, as `llr_17_env.23` requires for callback messages? And should the rule "a translator sees only redacted sensitive values" be stated for all call sites?
- **Q6. Rollback of the guard.** The guard is restored with the reported list at the three rollback sites (§ 3.4), so a rolled-back failure re-enables the translator **(recommended)**. The alternative (a guard that survives the restore) is silent and is rejected unless the human wants it.
- **Q7. Boundary placement.** Is the translator a B-CB carrier (ADR-0042 amendment, a new B-CB entry), or a seam-level exception (B-I18N-1 amended)? **Recommendation:** amend ADR-0042, since it is one dispatch policy.
- **Q8. Host guidance.** Accept the change to document the missing-entry rule and show `Compose_Identity` (F)? **Recommendation:** yes.
- **Q9. Scope.** Accept L (the numbered exit decision for every run, and numbering of parse and validation failures), or ship B first (M)? This is a planning decision.
- **Q10. Position of the report.** The rule is emission order: the `callback-error` is written where the record is drained, at the next drain of the reported list or else at the final point. It can follow a diagnostic with a higher number, and diagnostics written after a drain (tail finalization output, sink diagnostics) can follow it; the number decides only the exit code (§ 3.3, § 3.7). Accept **(recommended)**, or require stderr in number order or the report always last, which means buffering the run's diagnostics and changing when output appears on every run (rejected in § 3.3)?

## 6. Implementation lots (if A2 numbered is chosen)

Human decisions come first. Signing off requirements and ADRs is human-only: agents never write `requirements/signoffs.yaml` or run `gmake signoff`.

**Lot 0. Decisions.** Q1-Q10, recorded with `meta.decision`.

**Lot 1. Decisions and requirements (docs).**
- ADR-0042 amendment: the translator as a carrier; the record-and-contain rule; the entry-point table (§ 3.6); the lifecycle rule (§ 3.3).
- ADR-0027 note: the exception policy of the seam.
- `requirements/llr/llr_16_i18n.yaml`: new statement (translator failure: `Default` for the call, identity after the first failure, recorded and printed, redaction per Q5). Amend statement 3 ("rendered verbatim" with the failure exception).
- `requirements/llr/llr_7_exit_codes.yaml`: translator failure is `callback-error`, exit 3, decided by number (per Q1, Q3).
- `requirements/llr/llr_39_nfr.yaml`: one clause for the post-report sink check (§ 3.3, step 7): a failure to write the translator report applies the status rule of `.8`/`.9` and writes no second diagnostic.
- `docs/proof/boundaries.md` B-I18N-1: rewrite status and "not claimed". Add the B-CB entry (Q7).
- `docs/tech-specs/i18n.md` § 7 and line 655: correct them.
- Guide how-to (`docs/guide`, Diátaxis how-to): writing a translator, the failure contract, `Compose_Identity`.

**Lot 2. Helpers (`libs/cli/src/aclida-cli-i18n-call_sites.adb`, `.ads`).**
- `Consult (Request, Default)` as in § 3.1, with `Contain`. Every helper passes its `Default`: `Tr` (msgid), `Tr_Template`, `Tr_Template_ST`, `Tr_Plural` (count-driven default), `Tr_Text`, `Tr_Text_Plural` through them.
- Test T1 (below) pins the defaults.

**Lot 3. Seam (`aclida-cli-i18n.ads`, `.adb`).** The `Failure_Observer` type; `Failure_Policy` (`Propagate` default, `Fallback` inside a run); `Translator_Disabled` and the observer are run-scoped, not reset by `Activate`. `Translate` unchanged. The guard accessors (set, clear, save, restore) are framework-only, on the `Recording` pattern (a private child of `I18n`, checked by `tests/scripts/check_framework_only.sh`): a client must not be able to clear the guard, and `hooks.adb` and the middleware chain reach it through that child. The exact shape is for the architecture task.

**Lot 4. Run (`aclida-cli-commands-root_command.adb`).**
- At `Recording.Start_Run` (called at `:6930`): reset the guard, set `Failure_Policy := Fallback` and install the observer (A2, B+; null for B). Clear all three on every exit of `Run_With_Argv` (§ 3.3, steps 1b and 8).
- Observer body: records `callback-error` (bounded text, explicit code 3) with `Record_Reported`.
- `Decided_By` (§ 3.3): taken at each failure return of `Run_Core`; the list of those sites is enumerated by the plan task.
- Final sequence (§ 3.3): the defect-exit report in the handler (`:8523-8553`, step 1b); the exit decision after `Finalize_Run` (`:8554`) and the `Hook_Raised` rule (`:8560`) (step 4); the sink checks (`:8571-8653`) unchanged apart from the shared status rule; the final reporting point (step 6); the non-recursive post-report sink check (step 7), which reuses the status rule of the sink checks and writes nothing.
- Reserved numbers for parse (`:7204`, `:7215`) and validation failures (framework-only setter in `Recording`).
- Entry-point policy (§ 3.6): standalone `Generate_Help` (`:3042` path with no run) propagates.

**Lot 5. Rollback sites.** Save and restore the guard together with the reported list at all three sites (§ 3.4): `aclida-cli-middleware_chain-callbacks.adb` (`Run_Middleware` `:243`, `Run_Handler` `:275`, `Frame_Raised` `:215-221`, checkpoint `:335`), the snapshot type of the chain (`aclida-cli-middleware_chain.ads:70`, `:116`, `:146`, which carries the guard next to `Checkpoint_Diag`), and `aclida-cli-hooks.adb` (`Invoke_Hook_Entry`, `:164`, `:191-193`).

**Lot 6. Tests** (AUnit, `libs/cli/tests/src/aclida_i18n_tests.adb` and the run tests; `--@covers` for each new statement):
- T1 defaults per helper: `Tr` returns the msgid; `Tr_Template` returns the expanded `Default` (no `{0}` shown) when the translator fails; `Tr_Template_ST` likewise; `Tr_Plural` returns the count-driven default for `N = 1` and `N = 2`; `Tr_Text` and `Tr_Text_Plural` carry the default text into the diagnostic.
- T2 after the first failure: a spy counts the translator calls; subsequent helper calls return `Default` with no further call (count stays 1).
- T3 ordering, translator-first and other-failure-first: parse failure reserved first (exit usage code, row 3); translator first (exit 3, row 2); a user hook that raises while the translator fails building its text (exit 3, both lines written, the hook's first, row 4). The test checks the order of the writes **and** the exit code: in rows 2 and 3 nothing drains the list, so the `callback-error` line is written at the final point, last on stderr. A handler-run variant checks the drain position: the record is written at `:8321`, before the tail's output (a hook warning from the normal `Finalize_Run (Code)`, a sink report), which follows it (rows 1, 10).
- T4 rolled-back frame and hook: a translator failure inside a middleware frame (and, separately, inside a hook) that then raises and is rolled back: the record is gone, the guard is restored, a later call consults the translator again, and a second failure gets a number above the first (§ 3.4, row 5). A second failure while the frame's own text is built is recorded and printed after it. A nested frame rolled back by an enclosing frame removes it. Drained records: after a drain (help request, or handler run) a translator failure was drained and the guard is still set; an `On_Finalize` hook that then raises does not re-enable the translator or bring the drained record back (§ 3.4).
- T5 finalization: translator fails in `On_Finalize` with a successful body (exit 3, record printed after the finalizer's output; once for the inline finalization of a handler run, drained at `:8321`, once for the normal `Finalize_Run (Code)`, written at the final point); with a usage-error body (exit usage code, row 8).
- T6 sink: stdout closed with a translator failure in the write-failure report (row 9: exit 1, report in default text, `callback-error` after it); translator failure first, then stdout closed (row 10: exit 3, the sink report in the identity text, `Exit_Failure` does not replace 3); **final report fails to write** (row 11): stderr made to fail while the final record is written (a terminal double that fails on that write): no second diagnostic is written, the spy count shows no further translator call, the exit stays 3, and the sink state is left set as the write failure rule requires; a B+ variant where the warning is the only output and its write fails: exit 1.
- T7 help and entry points: in-run `--help` with a translator failure (exit 3, row 13); in-run help after an earlier failure (no new record, row 14); standalone `Generate_Help` propagates; `Activate` inside `Generate_Help` does not reset the guard during a run; after a run that ended with a recorded failure, a standalone `Generate_Help` consults the translator again (the guard is cleared at the end of the run).
- T8 output per path (§ 1.4, § 3.8): a failure on a msgid other than `error`, a failure on `error` (path S), and a failure on `warning` only produce the output of § 3.8, with no second exception; the defect-exit report (step 1b): a non-translator defect raised with a recorded translator failure pending writes the record before the original exception is re-raised, and the original is what the host gets; E2: a translator failure in the normal `Finalize_Run (Code)` and in a sink report does not escape.
- T9 redaction (Q5): a sensitive environment value; the translator spy records parameters and must see `<redacted>` and never the raw value.
- T10 backends: T1-T9 under `standard`, `wide_string` and `uxstring` (AGENTS.md backend rule; the local `[environment] STRING_TYPE` trick is not committed).
- T11 end-to-end (bbt): one scenario for a parse error and one for `--help`, each with a failing translator, checking stdout, stderr order and the exit code.

**Proof gate of lots 4 to 7 (Q-S3, 2026-11-17).** `tools/prove.sh cli` followed by `tools/prove_diff.sh cli` on the whole `cli` crate, with NEW 0 against the baseline (131 findings), not only `gmake prove` of the I18n units: the SPARK finding of L1 appeared in `Validation`, not in `I18n`. Rule: a function declared in a SPARK On specification must not reach `Call_Sites.Consult`. If it must, it is declared `SPARK_Mode => Off` and registered in `docs/proof/boundaries.md` (B-VAL-2 is the precedent). `Side_Effects` and abstract state are not used (`spark-blocker.md` § 3.C, § 3.E).

**Lot 7. Gates (foreground, in order).** `gmake build`; `gmake test` on each backend; `gmake e2e`; `gmake validate-reqs`; `gmake trace-check`; `tools/i18n_extract/scripts/regen_pot.sh --check` (msgids unchanged); `gmake prove` for the I18n units (the pure parts stay provable; `Consult` stays Off); `gmake check-workflow`.

Size: **L** (Lots 3-5 change the exit decision of every run and where the translator report is written; the defect paths gain a best-effort report). Lot 2 alone (with B's guard at the three rollback sites) is M.

## 7. Not run and not checked

- No build, test, proof or end-to-end run (study rules). Every behaviour statement is by reading.
- Containment (§ 3.1) is a reading claim, to be shown by T1-T10. It is not an AoRTE claim.
- The exit status of an uncaught exception in each language is a convention, not measured.
- **Correction (Q-S4, `spark-blocker.md` § 2.2).** The body of `validation.adb` is `SPARK_Mode => Off` (no `SPARK_Mode` of its own; gnatprove reports every subprogram of the unit as `skipped; body is SPARK_Mode => Off`). Nothing in it is proved, before or after L1. The earlier reading (that the body was On) was wrong.
- Redaction: Q5. Not every call site was traced.
- The failure returns of `Run_Core` that decide the exit code (where `Decided_By` is set, § 3.3) are not enumerated here. That list belongs to the plan task.
- What `Term.Emit` does on a stream already marked failed, and when `Term.Write_Failed`, `Term.Broken_Pipe` and `Term.Buffered_Output_Lost` become true during a write, was not read in `Aclida.Terminal`. Steps 5 and 7 of § 3.3 rely only on the use made of these predicates in `root_command.adb:8571-8653` and on `llr_39_nfr.8` and `.9`.
- The 35 and 24 line counts of § 3.3 are grep counts of lines naming `Emit_Diagnostic`, `Emit_Diagnostics` and `Term.Emit` in `root_command.adb`, not counts of call sites.
- The picocli and cobra survey results are from static reading of the clones; none was executed.
- oclif: not verified (the clone is the generator).

## Appendix A. Call-site inventory (322 sites)

Generated from `libs/cli/src/*.adb` and `*.ads` at `8011306e` by an awk scan (Appendix B). Columns: site, phase, top-level subprogram, kind, msgctxt, msgid. "(composed)" means the msgid is not a literal on the call line or the four lines after it.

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
- Alias check: no bare `Tr(` without a space; `Translate` is called only inside `Call_Sites`; `renames` lists 28 units.
- Phase rules: `i18n-parse_messages` → P1. `diagnostics-rendering` → P4. `help*` → P5. `completion*` → P6. `shortcuts` → P7. `hooks`, `middleware_chain-callbacks` → P3. `execution` → P8. `prerequisites-predicates` → P3 for `Callback_Message`, else P2. `root_command`: `*_Raised_Text` / `*_Raised_Message` → P3; `Handle_Help`, `Handle_Version`, `Process_Early_Exit` → P5; `Handle_Completion` → P6; `Handle_Shortcut_*`, `Shortcut_Usage_Error`, `No_*_Error` → P7; `Emit_Hook_Point_Warning` → P8; `Run_Core` / `Run_With_Argv` by line: parse lines (6811, 6838, 6872, 6884, 7176, 7189, 7204, 7215, 7365, 7385, 7765, 7827, 7842) → P1; 7688 → P5; 7908, 7940, 8365, 8376, 8599, 8625 → P8; the rest → P2. Everything else → P2.
- Totals: P1 16, P2 159, P3 10, P4 7, P5 88, P6 18, P7 16, P8 8 (sum 322).

## Appendix C. Q5 audit of the call sites (lot 2, 2026-11-20)

Scan: `workflow/t3-11/q5-audit.py` over `libs/cli/src/aclida-cli-*.ad[sb]` at the lot-2 tree (a scan of `Tr`, `Tr_Template`, `Tr_Template_ST`, `Tr_Plural`, `Tr_Text`, `Tr_Text_Plural` and `Localized_Message`, `Call_Sites` itself excluded): **322 sites**, the count of Appendix A. The line numbers are those of the lot-2 tree before the `Opaque` calls (they differ from Appendix A, which is at `8011306e`). One status per site; the rules of § 3.9 apply to every site whatever its status, the status says *why* nothing sensitive can still reach the translator.

| Status | Meaning | Sites |
|---|---|---|
| N0 | no parameter: nothing to redact | 115 |
| NAME | parameters are names (option, command, variable, provider, shortcut), counts, ranges, suggestions or text declared by the developer: no argument value | 168 |
| PRE | the site redacts before it calls: a source label, a marker (the translator never saw the value even before lot 2) | 8 |
| REG | the parameter is a value or a token the framework knows: registered before the text is built, equality or delimited occurrence at the seam | 16 |
| OP | opaque text (a callback message, a join of tokens): `Call_Sites.Opaque` at the site, every occurrence masked before any cut or join | 15 |
| total | | 322 |

Per unit (`aclida-cli-` prefix dropped; the numbers are the lines of the sites):

| Unit | N0 | NAME | PRE | REG | OP |
|---|---|---|---|---|---|
| arity.adb | 309, 329, 332, 335 | 138, 154, 173, 184, 203, 212, 221, 239, 259, 272, 293, 301, 312, 321 | - | - | - |
| commands-root_command.adb | 2670, 2679, 2840, 2899, 4808, 4814, 4871, 6622, 6632, 6652, 7425, 7436, 8074, 8626, 9340, 9473 | 376, 974, 983, 992, 1003, 1012, 1021, 2691, 2812, 2864, 2874, 2917, 2927, 3023, 3939, 4238, 4249, 4261, 4273, 4327, 4343, 4367, 4380, 4388, 4471, 4624, 4638, 4652, 4670, 4680, 4692, 4699, 4711, 4718, 4731, 4741, 4758, 4781, 4825, 4831, 5189, 5235, 6121, 6170, 6228, 6356, 6369, 6569, 6608, 6640, 7017, 7044, 7078, 7090, 7397, 7410, 7608, 7918, 7996, 8138, 8170, 8234, 8329, 8343, 8352, 8615, 8876, 8902, 9307, 9315, 9348, 9361, 9372, 9385, 9398, 9433, 9465 | 5172, 5217, 5347, 5382, 5962, 8394 | 2756, 6476, 7588 | 384, 409, 424, 441, 801, 6547, 6559, 8059 |
| completion-engine.adb | 404, 409 | - | - | - | - |
| completion-install.adb | 219, 222, 227 | 241 | - | - | - |
| completion-shells-registry.adb | - | - | - | 337 | - |
| diagnostics-rendering.adb | 817, 840, 841, 855, 858, 861 | - | 820 | - | - |
| errors.adb | 179 | 109, 126, 190, 213, 371, 377, 393, 683, 689, 697 | 654 | 322, 345, 428 | 459 |
| execution.adb | 40 | - | - | - | - |
| help-builder.adb | 139, 682, 710, 713, 735, 737, 747, 791, 873, 897, 919, 942, 993, 1013, 1035, 1062, 1073, 1082, 1153, 1158, 1165, 1167, 1218, 1226, 1250, 1253, 1262, 1270, 1283, 1293, 1357, 1401, 1404, 1411, 1431, 1479, 1486, 1510, 1523 | 152, 1171 | - | - | - |
| help-list_layout.adb | 215, 223, 234, 235, 309 | 268, 275, 284 | - | - | - |
| help-renderer.adb | 242, 307, 309, 311, 323, 326, 353, 372, 437, 446, 457, 458 | 199, 206, 215, 258, 282, 333, 361 | - | - | - |
| help.adb | 486, 489, 492, 498, 513, 530, 545, 549, 595 | 501, 516, 533, 552, 587, 598, 606 | - | - | - |
| hooks.adb | - | 249 | - | - | 270 |
| i18n-parse_messages.adb | - | 23, 31, 39 | - | - | - |
| middleware_chain-callbacks.adb | - | - | - | - | 44, 65 |
| prerequisites-predicates.adb | - | 84, 97, 112, 125, 138, 151, 166 | - | - | 266 |
| shortcuts.adb | 183, 189, 224, 280, 286, 346 | - | - | - | - |
| types-constrained-booleans.adb | - | - | - | 17 | - |
| types-constrained-enumerations.adb | - | - | - | 997 | - |
| types-constrained-fixed_point.adb | - | - | - | 40 | - |
| types-constrained-floats.adb | - | - | - | 604, 614 | - |
| types-constrained-integers.adb | - | - | - | 591 | - |
| types-constrained-modular.adb | - | - | - | 538 | - |
| types-constrained-strings.adb | 315 | 324, 340, 411, 435, 466, 495, 510, 1679, 1689, 1791, 1799, 1807, 1815, 1823, 1926, 1939, 1952 | - | 368, 387 | - |
| validation-concrete_conditions.adb | 286, 316 | 40, 76, 252 | - | - | - |
| validation-concrete_effects.adb | 94, 298 | 76, 99, 109, 155, 171, 231, 250, 258, 599, 612, 631 | - | - | 444 |
| validation-typed_rules.adb | - | 50, 61 | - | - | 273 |
| validation.adb | 222, 231, 254, 304, 321, 337 | 268, 283, 410 | - | - | - |

The 14 sites of the first audit are the `REG` rows of `types-constrained-{booleans,enumerations,fixed_point,floats,integers,modular,strings}.adb`, `completion-shells-registry.adb:337` and `errors.adb:428`, plus the join sites `6547`, `6559` (now `OP`). The ~19 left undecided are the `OP` rows (provider, hook, middleware, handler and predicate exception text, `a hook at {0} reported an error`, the surplus tokens `6476`/`8059`). Limits of the claim: § 3.9, last two paragraphs.

## H. Human decisions (2026-11-17)

Recorded after review round 4 (Terra SHIPS, c754d296). The framework practice of § 2 was cited for each question.

- **Q1.** Option **A2, numbered**: contain in the `Call_Sites` helpers (`Failure_Policy = Fallback`), record a numbered `callback-error` (exit 3) through the run's observer, decide the exit code by number.
- **Q2.** Success-path output in a run (`--help`, `--version`, completion) **follows Q1** (exit 3).
- **Q3.** **Reserve** the number of a parse or validation failure before its text is built (§ 3.2, row 3 of § 3.7).
- **Q4.** Standalone `Generate_Help` **propagates** (`Failure_Policy = Propagate`).
- **Q5.** **Rule and audit** in this work: a translator sees only redacted sensitive values (every call site audited); the `callback-error` report masks the exception message for a sensitive argument (as `llr_17_env.23`).
- **Q6.** The guard is **restored** with the reported list at the three rollback sites.
- **Q7.** **Amend ADR-0042**: the translator becomes a B-CB carrier (new B-CB entry in `docs/proof/boundaries.md`, B-I18N-1 updated).
- **Q8.** **Yes**: document the missing-entry rule for hosts (msgid fallback, `Compose_Identity`).
- **Q9.** Scope **L** accepted (numbered exit decision for every run, numbering of parse and validation failures); no B-first interim.
- **Q10.** **Emission order** accepted: the report is written where its record is drained (next drain, else the final reporting point); the number decides the exit code only. No buffering.
- **Q-S1 (SPARK blocker, `spark-blocker.md`).** Option **D**: the eleven SPARK-On declarations of `libs/cli/src/aclida-cli-validation.ads` that reach the helpers are `SPARK_Mode => Off`; boundary **B-VAL-2**; a note in the ADR-0042 amendment. No hidden effect, no `Global` lie. Not chosen: A (translate at render; changes the text of raw validator results), B (result flag; the record and the guard are not guaranteed), C (`Side_Effects`; kept as the alternative), E (abstract state; hides the effect).
- **Q-S2 (SPARK blocker).** Yes, later, as a separate task: option A, with the rendering contract to be decided by a human. Recorded as a Track 3 item in `docs/plans/2026-10-31-track3-spark-prep.md`; docs only.
- **Q-S3 (SPARK blocker).** A function declared in a SPARK On specification must not reach `Consult`; it is declared Off and registered in `docs/proof/boundaries.md`. `prove_diff` on the whole `cli` crate is a gate of lots 4 to 7 (§ 6).
- **Q-S4 (SPARK blocker).** `validation.adb` is `SPARK_Mode => Off`. § 3.1 (last bullet of the SPARK paragraph) and § 7 (SPARK status bullet) are corrected above.
- **Lot 2 (2026-11-20), H.Q3 and H.Q5 as implemented:** § 3.2 (design change of the setter), § 3.3 (amendments), § 3.9 (redaction), Appendix C (audit).
- **Q-X1 (2026-11-20):** a non-success code chosen by a handler that ends normally is **kept**; the `callback-error` is still written. § 3.3 step 4, § 3.7 row 15, § 3.10.
- **Q5 limits (2026-11-20):** substring masking replaced by equality or whole delimited occurrence at the seam plus source redaction of opaque text; every transformation is listed in § 3.9.
