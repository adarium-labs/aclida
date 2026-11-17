# T3-11 study: the i18n translator under the errors-as-values policy

Status: STUDY ONLY, review round 1. No code, requirement, ADR or test changed. Read-only analysis at base `8011306e`. Nothing was built, run, proved or tested. Behaviour statements are readings of the code (by reading). § 7 lists what was not checked.

Question for the human: does the user-supplied translator follow ADR-0042 § 3 (callback exception becomes a `callback-error` outcome, exit 3, first failure wins, effects rolled back), fall back to the default text, or something else? Then the exact change at the seam.

## 0. Summary

- The translator is user code. It is reached from 320 consultation sites plus 2 calls to `Localized_Message`, in 28 units (Appendix A). It covers parse errors, validation and constraint messages, the diagnostic renderer, help, version, completion, shortcut administration and failure reports.
- It is **not** an ADR-0042 carrier. ADR-0042 never mentions it. `docs/proof/boundaries.md:114` says B-I18N-1 is "not one of the carriers of ADR-0042". Every other user callback that raises is caught today (hooks, middleware, handlers, predicates, providers, validators).
- Today a translator exception escapes `Run`. The seam says so (`libs/cli/src/aclida-cli-i18n.ads:247`, "a callback that raises propagates to the caller"). `docs/tech-specs/i18n.md:691` repeats it and calls it "exactly like a hook". That is stale for hooks.
- The diagnostic renderer translates the severity word of every diagnostic (`libs/cli/src/aclida-cli-diagnostics-rendering.adb:806-807`, `819`, `822`, `825`). A translator that fails for a severity word aborts the report of its own failure (§ 1.4).
- **Where the fallback lives.** All non-propagating options (A2, B, B+) contain the failure in one place: the `Call_Sites` helpers, because only the helpers own the default text (`Default`). `Translate` keeps its contract. The helpers change; the claim "helpers need no changes" is wrong (§ 3.1).
- **Ordering and rollback.** A translator failure is recorded as a numbered failure in the run's existing failure list (`Recording.Record_Reported`), so it is ordered by the same lowest-number rule as the help and version path (`Builtin_Request_Exit`, `root_command.adb:6596`). A slot examined after `Run_Core` cannot do this (§ 3.2, § 3.4).
- **Recommendation (§ 4): Option A2, numbered.** Contain in the helpers, record the failure with a number, print the recorded failures at a final reporting point that uses the identity seam, and decide the exit code by number. Cost **L** (not M), because the exit decision of every run moves to the numbered rule. Options B and B+ share the containment and the reporting; their costs are given in § 3.5.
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

Results by reading. "Escape" means the exception leaves `Run` through `Run_Core`'s handler (`root_command.adb:8421-8426`), which emits `internal-error` and re-raises, then the `Run_With_Argv` handler (`:8523-8553`), which runs the finalizers with `Exit_Internal` and re-raises. Every path ends the same way: the exception reaches the host, and `Run` returns no exit code.

| Phase | Where the exception is raised | Output on the way out |
|---|---|---|
| P1 parse | `Localized_Message` inside `Diag.Error (...)` at `root_command.adb:7204` and `7215`, before the hooks (`7206`, `7217`) and `Emit_Diagnostic` | no parse diagnostic, no `On_Parse_Error` hook |
| P2 validation | the validator or constraint code; some callers are in SPARK-On units (§ 3.1) | the error for that value is lost |
| P3 raised-callback text | built after the B-CB catch: `hooks.adb:359` (after `Invoke_Hook_Entry` returned `Raised`) and `middleware_chain-callbacks.adb:227-229` (in `Frame_Raised`, called from the handler at `:250-263`). The translator's exception replaces the user's. | the user's exception is not reported |
| P4 render | `Render` raises before `Term.Emit` (`diagnostics-rendering.adb:806`); `Emit_Diagnostic` has already set `Current_Run.Last_Error` (`root_command.adb:477`) | this diagnostic is not written; earlier diagnostics are |
| P5 help, in run | `Generate_Help_Core` frees the document and re-raises (`root_command.adb:3052-3055`); in-run `--help` at `7672` and `8351` | no help text (built before `Term.Emit`) |
| P5 help, public API | `Generate_Help` raises to the caller | none |
| P6 completion | `Handle_Completion` | none |
| P7 admin | `Handle_Shortcut_*` | none |
| P8 sink | the sink-failure report (`root_command.adb:8596`, `8622`) | the report is lost |

### 1.4 Output per path (what the defect paths print)

The outer handler in `Run_Core` (`root_command.adb:8421-8426`) emits `internal-error` through `Emit_Diagnostic`. `Emit_Diagnostic` renders the diagnostic, and the render translates the severity word (`error`), so the result depends on **which** lookup fails. Results by reading, for the current code (no change):

- **Path L: the failure is specific to one msgid.** The severity lookup succeeds. `internal-error` is printed (its text is the exception identity, not translated). The handler then re-raises the translator's exception, and the host gets it. Output: the earlier diagnostics, then the `internal-error` line.
- **Path S: the failure is on the severity word** (`error`, `warning`, `help` or `note`). The `internal-error` render raises a second exception. No `internal-error` line is written. `Run_With_Argv` (`:8523-8553`) saves **the second** occurrence and re-raises it. Output: the earlier diagnostics only. The host gets the second exception, not the one that started the failure.
- **Path F: the failure is in finalization** (an `On_Finalize` message or the `On_Finalize` failure report). The handler at `:8524-8551` tries the "On_Finalize hook failed" report. If that render raises, the report is dropped (`when others => null`, `:8547-8549`) and the original exception is re-raised.
- **Path H: help.** The help text is built before output, so no partial help is written. The exception reaches the host (or the `Run_Core` handler for in-run `--help`).

In all paths, the earlier output of the run (diagnostics already written, warnings) stays on stderr. "Nothing printed for that message" is therefore true only for the failing message itself.

### 1.5 The first-failure machinery that already exists

- **Numbers.** `Recording.Take_Sequence` (`aclida-cli-recording.ads:49`) hands out numbers. A diagnostic gets its number when it is recorded (`aclida-cli-diagnostics.adb:207-234`, `Item.Recorded_As := Take_Sequence`). A number that is already set is kept (`:219`). The list is `Recording.Reported` (`:53`); `Record_Reported` (`:56`) appends with a new number; `Restore` (`:64`) puts back a saved list and keeps the numbers.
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

- `Contain` sets `Translator_Disabled := True`, calls the run's observer (§ 3.2) if one is installed, and returns `Default`. With no observer (standalone `Generate_Help`, § 3.6) it re-raises, so the standalone case keeps propagation.
- Every helper (`Tr`, `Tr_Template`, `Tr_Template_ST`, `Tr_Plural`, `Tr_Text`, `Tr_Text_Plural`) must pass its `Default` into `Consult`. `Tr` uses `Default = Request.Msgid`. **So the helpers change.** This is what the first draft missed. Without `Default` at the containment point, the msgid of a template would be returned, and `{0}` would show unexpanded. For plurals, the `Default` is the count-driven composition, so `N = 1` and `N > 1` keep their historical text.
- `Translate` is unchanged. It still raises, and only `Call_Sites` calls it.
- **Proof position.** Containment is a reading claim: no exception the callback raises leaves `Consult`. It is test-backed (§ 6). It is not an AoRTE claim. `Call_Sites` and `Consult` are `SPARK_Mode => Off`, so gnatprove does not analyse them. Two things must be shown separately, by test and review and not by proof: (i) that `Contain` itself does not raise (the exception name and message conversions, and the bounded-text truncation, are total by contract); (ii) that a `Storage_Error` while fetching the exception message is out of scope. If `Contain` raises, the exception propagates exactly as in D.
- The SPARK-On callers (`validation.adb`, whose spec declares `SPARK_Mode`, `validation.ads:51`) call the helpers. The "no exception from the callee" assumption they rely on is then true for the callback's exceptions, by containment. It is not an AoRTE result. B, B+ and A2 all have this property.

### 3.2 Recording: the observer and the number

- `I18n` declares an access-to-procedure type `Failure_Observer (Name, Message : String_Type)`, installed by the run, not by `Activate`. The body lives in `Root_Command`, which can name `Recording` and `Diagnostics`, so the dependency order holds.
- The observer builds `Diag.Error ("callback-error", ...)` with `Diag.Set_Exit_Code (D, 3)` and records it with `Record_Reported`. It takes the next number at that moment. Its message is the bounded exception text. It calls **no translator** (identity text only), so it cannot recurse.
- **Reserved numbers for parse and validation.** The number of a parse or validation failure is taken when it is recorded (`diagnostics.adb:207-234`). The parse failure is recorded after its text is built (`root_command.adb:7204`, `7215`). So a translator failure during that build would take a lower number and win. To order the parse failure first, its number is reserved with `Recording.Take_Sequence` before `Localized_Message` is called, and the record keeps it (`diagnostics.adb:219`). This needs a framework-only setter in a private child (`Recording`), since clients cannot set numbers. Q3 asks whether the reservation is wanted.
- Printing. Recorded translator failures are printed at the final reporting point (§ 3.3), not when they happen. Printing at detection cannot be undone when a frame is rolled back, and the diagnostics recorded within a rolled-back frame are removed by `Restore`. Printing at the end keeps that consistent. Runs without a translator failure print exactly as today (byte-identical).

### 3.3 Run lifecycle and the final reporting point

Run-scoped state, reset at run start (`Start_Run`, `root_command.adb:6930`, and `Clear_Reported`, `:6536`):
- `Translator_Disabled` (boolean), `Observer` (access, null by default).
- `Activate` (`:6939`, `:3042`) installs the translator and the locale only. It does **not** reset `Translator_Disabled` or the observer. Otherwise an in-run `--help` (which calls `Generate_Help_Core`, `:3042`) would re-enable a broken translator in the middle of a run.

Final sequence (A2, numbered):

1. `Run_Core` returns, or raises (Paths L, S, F, § 1.4). With `Translator_Disabled` already set by an earlier failure, the defect report is identity-rendered and cannot raise on the translator. The first failure in the run is contained in `Consult`, not here.
2. `Finalize_Run (Code)`: the `On_Finalize` hooks run. A translator failure there is contained, recorded with the next number, and the finalizers continue.
3. Sink checks as today (`root_command.adb:8571-8640`). A sink-failure report is rendered through `Emit_Diagnostic`; if it uses the translator for the first time and it fails, the failure is contained, the report is written with `Default`, and the failure is recorded.
4. **Final reporting point.** Print every recorded translator failure (in number order) to the active stderr. Each is rendered with the identity seam, because a recorded failure exists only once `Translator_Disabled` is set. Under A2 the invariant "a translator record exists iff `Translator_Disabled`" holds (both are set and restored together, § 3.4), so no translator call is made here. If the stderr write fails, the existing write-failure rule applies.
5. **Exit code.** Lowest number among the numbered errors: `Diags` (if numbered), `Reported` (translator records with explicit code 3), `Pending`. Then the sink-failure rule (`llr_39_nfr`) overrides as today. For runs with no translator record, the existing rules apply unchanged.

Ordering with step 5 needs the numbers of parse and validation failures. Today those are not recorded when emitted (`Emit_Diagnostic` does not record). This is the L part: it is not a local change.

### 3.4 Rollback

- A checkpoint save (middleware `Frame_Raised` and the chain's checkpoint, `middleware_chain-callbacks.adb:215-221`; `Next.Checkpoint_Diag`) must also save `Translator_Disabled`, and its restore must put it back.
- Consequence: a translator failure recorded inside a frame that is rolled back is removed from the list **and** re-enables the translator. A later call is consulted again, and if it fails again it is recorded with a new number, larger than any number used before (numbers only grow: `Successor`, `diagnostics.ads:249`).
- The alternative, a guard that survives the restore, would keep the translator disabled while the record that explains it is gone. The run would then show default texts with no `callback-error`. That is silent, so it is rejected (Q6).

### 3.5 Options

Every non-propagating option uses `Consult` (§ 3.1). They differ in what is recorded.

**Option A (ADR-0042 § 3 literally, by exception): rejected.** `Translate` raises; `Run_Core` reports `callback-error` at once. The exception is caught by the nearest B-CB handler and misattributed as a frame's raise (§ 1.6). It also leaves the SPARK-On callers exposed to an exception from a callee. Cost S, but unsound.

**Option A2, numbered (recommended).** `Consult` contains the failure and sets `Translator_Disabled`. The observer records a numbered `callback-error` with explicit code 3. The final reporting point (§ 3.3) prints it. The exit code is the lowest-numbered error. Rollback follows § 3.4. Cost **L**: numbering of parse and validation failures (§ 3.2), the final reporting point and the exit decision for every run (§ 3.3), the checkpoint guard (§ 3.4), the observer and reserved-number setter, and the helper changes. The exit-code table is in § 3.7.

**Option A2, flag (variant): rejected.** The same containment, but the record is a flag (like `Hook_Raised`), printed at once, and the exit code is decided by the flag. The order against other failures is only approximated, and a printed message cannot be undone when a frame is rolled back. Cost M, and it is incoherent with the rollback rule above.

**Option B: silent fallback.** `Consult` contains the failure and sets `Translator_Disabled`. No record, no observer. The default text is used, exit unchanged. Ordering is not an issue, since nothing is recorded. Rollback: the guard is restored with the checkpoint (§ 3.4) so that later calls consult the translator again. The failure is invisible. Cost M (the helper change and the guard), with no change to the exit decision or the final reporting point.

**Option B+: fallback with one warning.** As B, plus a numbered `warning` record per run through the observer, printed at the final reporting point. Warnings do not decide the exit code (`root_command.adb:592-605`). Cost **L**, because it uses the same numbering and reporting path as A2.

**Option C: policy per entry point.** Run: A2. In-run success-path output (`--help`, `--version`, completion): B+. Standalone `Generate_Help`: propagate (§ 3.6). Cost L, since it contains A2.

**Option D: propagate (status quo, documented).** No containment. Exception leaves `Run`, as in § 1.4. Documented as the explicit choice; `tech-specs/i18n.md:691` and the B-I18N-1 "not claimed" bullet must be corrected. The SPARK-On callers stay exposed to an exception from a callee. Cost S (docs).

**Option E: eager check at activation.** Call the translator once for each published msgid at run start, with canonical parameters; if any raises, refuse the run before any output (exit 3). A complement only: it does not see parameter- or count-dependent calls. Cost M.

**Option F: host fallback.** A host wrapper returns the msgid for a missing entry, and `Compose_Identity` for a template. Changes no framework behaviour and does not stop a host from raising. A complement to every option. Cost S (docs and a helper example).

**Containment and the proof, compared across the non-propagating options.** All three contain the callback's exception in `Consult`, by reading. None of them makes an AoRTE claim, because the helpers are `SPARK_Mode => Off`. A2 and B+ also record, so their `Contain` path is longer; that path is not proved either. The difference between A2, B and B+ is the record, not the containment.

### 3.6 Entry points

| Entry | Observer | `Translator_Disabled` at start | Failure policy |
|---|---|---|---|
| `Run` / `Run_With_Argv` | installed at run start | reset to False | A2 (numbered; Q1) |
| in-run `--help`, `--version`, built-in help command | the run's (inside `Run`) | the run's value | A2 (Q2) |
| `Generate_Help` called inside a run (a handler calling the public API) | the run's | the run's value | as in-run help; detected by `Run_In_Progress` (`root_command.adb:205`) |
| `Generate_Help` outside any run (public API) | none | not applicable | propagate (Q4) |

The standalone case has no failure list and no exit code, so it cannot report a contained failure. It propagates, as D does. A host wanting a graceful standalone help must use F.

### 3.7 Exit-code table (Option A2, numbered)

Lowest number decides. Records are the numbered failures. "Printed" is the order on stderr. Row names describe the scenario; "the parse error" is a binding or parse error that is recorded.

| # | Scenario | Numbers | Printed | Exit |
|---|---|---|---|---|
| 1 | Translator fails in a successful run; no other failure | translator 1 | `callback-error` at the final point | 3 |
| 2 | **Translator first**: fails while building a parse error (parse error reserved after the translator's number) | translator 1, parse 2 | `callback-error`, then the parse error | 3 |
| 3 | **Other failure first**: parse error reserved first, translator fails while its text is built | parse 1, translator 2 | the parse error, then `callback-error` | usage code (2 or 64) |
| 4 | **Other failure first (user raise)**: user callback raises (number 1); the translator fails while its message is built (number 2) | user 1, translator 2 | user's `callback-error`, then the translator's | the user's explicit code (3) |
| 5 | **Rolled-back frame**: translator fails inside a middleware frame that later raises and is rolled back | translator removed by `Restore`; then the frame's own failure | the frame's failure only | the frame's failure, and the translator is consulted again later |
| 6 | Translator fails inside a middleware frame that is not rolled back | translator 1 | as row 1 | 3 |
| 7 | Translator fails in `On_Finalize`; body succeeded | translator after the body's numbers | at the final point | 3 |
| 8 | Translator fails in `On_Finalize`; body failed with a usage error | parse 1, translator 2 | parse error, then `callback-error` | usage code |
| 9 | Translator fails for the sink-failure report (stdout closed) | write-failure report 1, translator 2 | the report (default text), then `callback-error` | the sink failure status (llr_39_nfr) overrides |
| 10 | Translator fails in the final flush itself | not possible: `Translator_Disabled` is set by the first failure, so the flush is identity-only | none extra | as before |
| 11 | In-run `--help` with a translator failure | translator 1 | `callback-error`, then the help text (default text for the failing call) | 3 (`--help` was 0) |
| 12 | In-run `--help` after an earlier failure (translator disabled) | none new | the help text with default texts | unchanged (the earlier failure's code) |

Differences for the other options, same scenarios:
- B: rows 1, 2, 4, 6, 7, 11 exit as they would without the translator (0, or the other failure's code); no `callback-error` is printed.
- B+: as B, plus a `warning` line at the final point; exit unchanged.
- D: no row exits normally; each failing message propagates to the host.

### 3.8 Output per path under A2

- Path L (one msgid fails, severity lookups succeed): contained in `Consult`; the run continues; output is the default text plus the recorded `callback-error` at the end.
- Path S (severity word fails): the first failing lookup is contained; `internal-error` (if the run reaches the defect path) is rendered with the identity seam, so it is written. Only a non-translator defect can still escape.
- Path F, path H: as above, with the contained failure.

## 4. Recommendation

**Adopt A2, numbered (Option A2).** Cost **L**, and say so in the planning. Contain in the helpers; record with a number through the run's observer; print at the final reporting point; decide the exit by number.

Reasons:

1. **Consistency.** Every other user callback that raises becomes `callback-error` exit 3 (`llr_3_hooks.8`, `llr_1_cmd.22`, `llr_1_cmd.24`, `llr_9_val.33`, `llr_20_shell.54`). The translator is the only user callback that does not. B makes it the single exception to "raising is a defect".
2. **Mechanism already in the repo.** Numbered first-failure ordering exists for the help and version path (`Builtin_Request_Exit`), with human decisions behind it. A2 reuses it. A flag (A2 variant) would not order against other failures and would print before rollback is known, so it is rejected.
3. **Framework evidence.** Six of the seven compared frameworks let a throwing hook escape; picocli maps it to a code (§ 2). A2 is closest to picocli on the exit code, and it keeps the user's own exception when a translator fails inside a user callback (P3), which propagation loses (§ 1.3).
4. **Proof.** A2 contains the exception in `Consult`, as B does. It makes no AoRTE claim in either case. The benefit over D is that SPARK-On callers no longer depend on an unmodelled exception from a callee (by containment, test-backed).
5. **Cost.** L, because the exit decision for numbered failures and the numbering of parse and validation failures move. B is M and is the fallback if the human rejects the consistency argument.

Caveats: A2 turns a broken catalogue into exit 3 for `--help` (Q2); the parse-failure reservation is a human decision (Q3); the redaction question is open (Q5).

## 5. Open questions

Each is a decision. The recommendation is listed first.

- **Q1. Policy for a run.** (a) A2 numbered: exit 3, first failure wins by number **(recommended)**. (b) B: silent default text, exit unchanged. (c) B+: default text with a warning. (d) D: propagate, a host bug crashes the run.
- **Q2. Success-path output in a run** (`--help`, `--version`, completion). Follow Q1 (exit 3), or degrade with a warning and exit 0 (C)? Recommendation: follow Q1 for consistency.
- **Q3. Reserved numbers for parse and validation failures.** (a) Reserve the number before the text is built, so a parse or validation failure is ordered before a translator failure that happens while its text is built (row 3 of § 3.7) **(recommended)**. (b) Do not reserve: the translator failure takes the lower number and decides the exit (row 2). Either way, the numbering of parse and validation failures (§ 3.2) is part of the L cost.
- **Q4. Standalone `Generate_Help`** (no run, no exit code). Propagate **(recommended)**, or return the default text silently (B for this entry only)?
- **Q5. Redaction (narrowed).** Redaction is applied before translation at least in the environment-value constructor: `aclida-cli-errors.adb:650` replaces the value with `<redacted>` before `Tr_Template` (`:654`). The sensitive environment diagnostic at `root_command.adb:4172` passes the variable name, not the value (`:4179`). Full coverage is **not established**: this study did not trace every call site for sensitive inputs. Open: must the translator-failure report (exception message) be masked for a sensitive argument, as `llr_17_env.23` requires for callback messages? And should the rule "a translator sees only redacted sensitive values" be stated for all call sites?
- **Q6. Rollback of the guard.** The guard is restored with the checkpoint, so a rolled-back failure re-enables the translator **(recommended)**. The alternative (a guard that survives the restore) is silent and is rejected unless the human wants it.
- **Q7. Boundary placement.** Is the translator a B-CB carrier (ADR-0042 amendment, a new B-CB entry), or a seam-level exception (B-I18N-1 amended)? **Recommendation:** amend ADR-0042, since it is one dispatch policy.
- **Q8. Host guidance.** Accept the change to document the missing-entry rule and show `Compose_Identity` (F)? **Recommendation:** yes.
- **Q9. Scope.** Accept L (the numbered exit decision for every run, and numbering of parse and validation failures), or ship B first (M)? This is a planning decision.

## 6. Implementation lots (if A2 numbered is chosen)

Human decisions come first. Signing off requirements and ADRs is human-only: agents never write `requirements/signoffs.yaml` or run `gmake signoff`.

**Lot 0. Decisions.** Q1-Q9, recorded with `meta.decision`.

**Lot 1. Decisions and requirements (docs).**
- ADR-0042 amendment: the translator as a carrier; the record-and-contain rule; the entry-point table (§ 3.6); the lifecycle rule (§ 3.3).
- ADR-0027 note: the exception policy of the seam.
- `requirements/llr/llr_16_i18n.yaml`: new statement (translator failure: `Default` for the call, identity after the first failure, recorded and printed, redaction per Q5). Amend statement 3 ("rendered verbatim" with the failure exception).
- `requirements/llr/llr_7_exit_codes.yaml`: translator failure is `callback-error`, exit 3, decided by number (per Q1, Q3).
- `docs/proof/boundaries.md` B-I18N-1: rewrite status and "not claimed". Add the B-CB entry (Q7).
- `docs/tech-specs/i18n.md` § 7 and line 655: correct them.
- Guide how-to (`docs/guide`, Diátaxis how-to): writing a translator, the failure contract, `Compose_Identity`.

**Lot 2. Helpers (`libs/cli/src/aclida-cli-i18n-call_sites.adb`, `.ads`).**
- `Consult (Request, Default)` as in § 3.1, with `Contain`. Every helper passes its `Default`: `Tr` (msgid), `Tr_Template`, `Tr_Template_ST`, `Tr_Plural` (count-driven default), `Tr_Text`, `Tr_Text_Plural` through them.
- Test T1 (below) pins the defaults.

**Lot 3. Seam (`aclida-cli-i18n.ads`, `.adb`).** The `Failure_Observer` type; `Translator_Disabled` and the observer are run-scoped, not reset by `Activate`. `Translate` unchanged.

**Lot 4. Run (`aclida-cli-commands-root_command.adb`).**
- `Start_Run` (`:6930`) and `Clear_Reported` (`:6536`): reset the guard and observer; install the observer; remove it at the end of the run.
- Observer body: records `callback-error` (bounded text, explicit code 3) with `Record_Reported`.
- Final sequence (§ 3.3): reporting point after `Finalize_Run` (`:8554`) and the sink checks (`:8571-8640`), and the numbered exit decision (`Builtin_Request_Exit` rule for every run that has records).
- Reserved numbers for parse (`:7204`, `:7215`) and validation failures (framework-only setter in `Recording`).
- Entry-point policy (§ 3.6): standalone `Generate_Help` (`:3042` path with no run) propagates.

**Lot 5. Checkpoints (`aclida-cli-middleware_chain-callbacks.adb` `Frame_Raised`, and the chain's checkpoint in `aclida-cli-execution.adb`).** Save and restore `Translator_Disabled` with `Checkpoint_Diag` (§ 3.4).

**Lot 6. Tests** (AUnit, `libs/cli/tests/src/aclida_i18n_tests.adb` and the run tests; `--@covers` for each new statement):
- T1 defaults per helper: `Tr` returns the msgid; `Tr_Template` returns the expanded `Default` (no `{0}` shown) when the translator fails; `Tr_Template_ST` likewise; `Tr_Plural` returns the count-driven default for `N = 1` and `N = 2`; `Tr_Text` and `Tr_Text_Plural` carry the default text into the diagnostic.
- T2 after the first failure: a spy counts the translator calls; subsequent helper calls return `Default` with no further call (count stays 1).
- T3 ordering, translator-first and other-failure-first: parse failure reserved first (exit usage code); translator first (exit 3); user raise first (exit 3, user's record first); each as in § 3.7 rows 2-4.
- T4 rolled-back frame: a translator failure inside a middleware frame that then raises and is rolled back: the record is gone, the guard is restored, a later call consults the translator again, and a second failure gets a number above the first (§ 3.4, row 5).
- T5 finalization: translator fails in `On_Finalize` with a successful body (exit 3, record printed after the finalizer's output); with a usage-error body (exit usage code, row 8).
- T6 sink: stdout closed with a translator failure in the write-failure report (row 9); stderr closed with a recorded translator failure to flush (the write-failure rule applies; no second translator call; spy count checks it).
- T7 help and entry points: in-run `--help` with a translator failure (exit 3, row 11); in-run help after an earlier failure (no new record, row 12); standalone `Generate_Help` propagates; `Activate` inside `Generate_Help` does not reset the guard during a run.
- T8 output per path (§ 1.4, § 3.8): a lookup-specific failure and a severity-word failure produce the output of § 3.8, with no second exception.
- T9 redaction (Q5): a sensitive environment value; the translator spy records parameters and must see `<redacted>` and never the raw value.
- T10 backends: T1-T9 under `standard`, `wide_string` and `uxstring` (AGENTS.md backend rule; the local `[environment] STRING_TYPE` trick is not committed).
- T11 end-to-end (bbt): one scenario for a parse error and one for `--help`, each with a failing translator.

**Lot 7. Gates (foreground, in order).** `gmake build`; `gmake test` on each backend; `gmake e2e`; `gmake validate-reqs`; `gmake trace-check`; `tools/i18n_extract/scripts/regen_pot.sh --check` (msgids unchanged); `gmake prove` for the I18n units (the pure parts stay provable; `Consult` stays Off); `gmake check-workflow`.

Size: **L** (Lots 3-5 change the exit decision and the output timing of defect paths). Lot 2 alone (with B's guard) is M.

## 7. Not run and not checked

- No build, test, proof or end-to-end run (study rules). Every behaviour statement is by reading.
- Containment (§ 3.1) is a reading claim, to be shown by T1-T10. It is not an AoRTE claim.
- The exit status of an uncaught exception in each language is a convention, not measured.
- SPARK status of `validation.adb`'s body (inherits the spec's `SPARK_Mode`, `validation.ads:51`): by SPARK's default rule, not confirmed by gnatprove.
- Redaction: Q5. Not every call site was traced.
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
