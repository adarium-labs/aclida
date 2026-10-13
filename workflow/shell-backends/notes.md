# Feature: shell-backends — application-registered completion shell backends (Track 2 A39)

## Why

The R2 re-tagging campaign found that llr_20_shell.32 has no honest test: the extensible
backend architecture it states does not exist. Today `Aclida.CLI.Completion.Shells` has a closed
enumeration `Shell_Kind is (Bash, Zsh, Fish, Powershell)` (`aclida-cli-completion-shells.ads:70`),
`Parse_Shell_Name` maps the four names, and the `completion` subcommand, the generator and the
detection (`aclida-cli-completion-shells-detect.ads`) are built around that enumeration. The
statement's `meta.status: implemented` is therefore wrong. Human decision A39 (2026-10-11): ADD
THE API — a full feature episode (architecture → ADR → human design gate → llr → plan → ads →
test-generation → example → implementation → prove → validate → review → merge).

## Requirement (llr_20_shell.32, verification: test, parent hlr_7_cli_shell.3, priority could)

"The framework shall provide an extensible shell backend architecture allowing developers to add
support for additional shells beyond the four built-in ones, where a shell backend interface
defines the contract for script generation, each backend generates and formats its
shell-specific completion script and output, new shells can be registered at application setup
time, and the `completion` subcommand dynamically lists all registered shells; this enables
community-contributed support for shells such as Elvish, Nushell or custom shell environments."

Related statements to keep consistent: llr_20_shell.34 (completion subcommand: one positional
shell argument, `--install`, XDG paths, detection — amended in R2-T), the llr_20_shell.2x
completion-engine statements, llr_21_command_ir_json_dump (the IR exposes shells?), ADR-0036 /
ADR-0037 (per-root configuration, no process-global mutable state), ADR-0015 (captured handles).

## Constraints

- AoRTE: no run-time error by construction, no exception as control flow, no bounded buffer fed
  by caller data; contracts callers can prove. SPARK where it already is.
- Registration "at application setup time": per root command (ADR-0037 — no global registry),
  before `Run`; the four built-ins stay available by default and behave byte-identically
  (goldens, e2e, `.pot`).
- Five `String_Type` backends (standard, wide_string, wide_wide_string, vss, uxstring).
- Public API changes go through the human design gate (ADR) and the ads interface checkpoint.

## Workflow

tech_spec_path: docs/tech-specs/shell-backends.md
adr: docs/adr/0038-application-registered-shell-backends.md (Proposed)
Sub-agents: codeur-pi (Pi + DeepSeek V4.1 Flash, A42); reviewer Terra.

## LLR (worker-passed)

Human design gate A59 (2026-10-12) approved: the six tech-spec decisions, ADR-0038 and the
nine ★ recommendations. ADR-0038 status flipped to accepted.

`requirements/llr/llr_20_shell.yaml`:

* `llr_20_shell.32` split from the umbrella into the `Shell_Backend` **interface contract**
  (package `Aclida.CLI.Completion.Shells.Backend`, abstract limited tagged type + the
  dispatching primitives; `String_Type` throughout), `meta.status` back to `approved` (Q6).
* New statements, all `parent_req: hlr_7_cli_shell.3`, `verification: test`, `approved`,
  `legacy: [FUNC-SHELL-009]`:
  * `.39` built-ins pre-registered in order Bash, Zsh, Fish, PowerShell (Q1)
  * `.40` no operation removes or replaces a registered backend (Q1; review-verified, A63)
  * `.41` built-ins byte-identical — scripts, formatted output, install paths, listing and
    detection order/results (Q7)
  * `.42` per-root registry + `Register_Shell_Backend`, non-owning handles, registration order,
    `Aclida.Results.Result_Type`
  * `.43` fail-fast name/alias collision in one case-insensitive namespace (Q2)
  * `.44` registration only before the first `Run` (Q9)
  * `.45` `completion` without a positional lists every registered backend (Q1/Q7)
  * `.46` registry-aware selector, aliases case-insensitive, unknown rejected at parse time (Q8)
  * `.47` IR `acceptedValues`/descriptions derived from the registry (Q5)
  * `.48` `--install` via `Resolve_Install_Path`, else the unsupported message (Q3)
  * `.49` detection: built-ins first (Zsh, Bash, Fish, PowerShell) then registration order (Q4)
* `llr_20_shell.34` amended: detection consults the registered backends' descriptors; `--install`
  resolves through the selected backend (still FUNC-SHELL-016, still `implemented`).

Captured by the plan:

* the unit list, the frozen public profiles, the byte-identity strategy, the LLR-to-test map,
  the AoRTE/SPARK contracts and the risks are now in `workflow/shell-backends/implementation.md`
  (plan task, `0647be7`).
* Note: `Remove_Shell_Backend` was dropped from the earlier sketch — llr_20_shell.40 forbids any
  removal or replacement API (A63).

`gmake trace-check` currently reports the twelve new test-verified statements **uncovered**
(`.32`, `.39`-`.49`) and their `implemented_by` targets **dangling** until the `ads`/`test-
generation`/`implementation` tasks land — expected at the LLR stage.


## ADS hand-over (Track 2, worker-passed)

Specs written from `implementation.md` §3.0–§3.9, the approved tech spec
`docs/tech-specs/shell-backends.md`, ADR-0038 and the LLRs `llr_20_shell.32`, `.34`,
`.39`–`.49`.  No `.adb`, test, example, doc or requirement was touched.

### Public interface per unit

- `libs/cli/src/aclida-cli-completion-shells-backend.ads` — **new** (`SPARK_Mode => On`).
  Abstract tagged limited `Shell_Backend`; `Nullable_Shell_Backend_Access` /
  `Shell_Backend_Access`; `Install_Status` (Supported/Unsupported/Undeterminable) and
  `Resolved_Install_Path` (moved from `Completion.Install`); primitives `Name`,
  `Display_Name`, `Description`, `Usage_Example`, `Aliases`, `Matches_Name`,
  `Minimum_Version`, `Is_Version_Supported`, `Version_Meets_Minimum`, `Generate_Script`,
  `Format_Output`, `Generate_Install_Instructions`, `Version_Env_Vars`, `Edition_Env_Vars`,
  `Hint_Env_Vars`, `Shell_Name_Suffixes`, `Detection_Priority`, `Is_Install_Supported`,
  `Resolve_Install_Path`, `Reload_Hint`, `Unsupported_Message`.  `Matches_Name`,
  `Is_Version_Supported` and `Version_Meets_Minimum` carry `Global => null`.
- `libs/cli/src/aclida-cli-completion-shells-registry.ads` — **new** (`SPARK_Mode => On`).
  `Shell_Backend_Registry`, `Shell_Backend_Registry_Access`, `Registry_Results` (Boolean
  success / `Aclida.Errors.String_Error`), `Result_Type`; `Register (…, Result)`,
  `Find` (nullable), `Length` (`Global => null`), `Element` (`Pre => Index <= Length`),
  `Create_Selector` (`not null` registry access → `Arguments.Argument_Access`).  Private
  storage is the `Shell_Backend_Handle` wrapper + `SPARK.Containers.Formal.Unbounded_Vectors`,
  mirroring `Value_Provider_Vectors`.  No removal/replacement operation (llr_20_shell.40).
- `libs/cli/src/aclida-cli-completion-shells-builtins.ads` — **new** (`SPARK_Mode => Off`).
  `Backend (Kind : Shell_Kind) return Shell_Backend_Access`, the four library-level aliased
  built-in instances.
- `libs/cli/src/aclida-cli-completion-shells.ads` — **changed** (header only).  `Shell_Kind`,
  the `Kind_*` catalog, `Parse_Shell_Name`, the `Supported_*` listings and
  `Generate_Usage` are unchanged; the header now records that extension goes through
  `Backend` + `Registry` + `Builtins` (ADR-0038).
- `libs/cli/src/aclida-cli-completion-shells-arguments.ads` — **kept**.  `Shell_Enums` and
  `Register_Catalog_Aliases` unchanged; header note that the framework selection path now
  uses `Shells.Registry.Create_Selector`.
- `libs/cli/src/aclida-cli-completion-shells-detect.ads` — **changed**.
  `Shell_Detection` now carries `Backend : Nullable_Shell_Backend_Access` instead of
  `Kind : Shell_Kind` (plan P7); `Probe_Priority` stays; `Detect_Shell_From_Env
  (Registry, Env, Shell_Var_Name := "SHELL")` and `Detect_Shell (Registry)`.
- `libs/cli/src/aclida-cli-completion-install.ads` — **changed**.
  `Install_Status` / `Resolved_Install_Path` re-exported as subtypes of the `Backend`
  types; the four `Shells.Shell_Kind` helpers stay (plan P12); new
  `Resolve_Install_Path_From_Environment (Backend'Class, App_Name)`.
- `libs/cli/src/aclida-cli-commands-root_command.ads` — **changed**.  New public block
  (`@relation(FUNC-SHELL-009)`): `Register_Shell_Backend` (in-out procedure + access
  function, `Result : out Registry.Result_Type`), `Shell_Backend_Count`,
  `Shell_Backend_At` (`Pre => Root /= null and then Index <= Shell_Backend_Count (Root)`).
  Private `Shell_Backends : Shell_Backend_Registry` and `Shell_Backends_Sealed : Boolean`.
  `New_Root_Command` and `Run` docs record pre-registration (.39) and sealing (.44).

### Deviations from the blueprint, and why

1. **`Shell_Name_Array` stays declared in `Aclida.CLI.Completion.Shells`** (the blueprint
   §3.1/§3.4 moves it to `Backend` and makes `Shells` a subtype of `Backend.Shell_Name_Array`).
   `Backend` is a child of `Shells`; a parent package cannot `with` its own child — GNAT
   rejects it with `circular unit dependency` (verified).  Keeping one shared type in the
   catalog (inherited by `Backend`, `Registry`, `Builtins` and `Detect`) preserves type
   identity and the existing `Shells.Shell_Name_Array` name.  No LLR `implemented_by` names
   the type, so traceability is unaffected.  Third parties implementing `Backend` name the
   array through the catalog package.
2. **Removed the unused `with Aclida.Results;` from `Backend` and the unused
   `private with Aclida.CLI.Completion.Install;` from `Builtins`.**  The project compiles
   with `-gnatwe`: unused-with warnings are errors.  `Backend` does not use `Results`, and
   the implementation body of `Builtins` will `with Aclida.CLI.Completion.Install;` itself
   (a spec `private with` is not visible to the body).
3. **Removed redundant explicit with/use of `String_Types` and of ancestors** in the new
   units: they are already use-visible through the catalog's context (`-gnatwr`/`-gnatwu`
   errors otherwise).  Profiles unchanged.

### Oracle (re-run by the ads worker)

```bash
cd libs/cli && alr build --stop-after=generation          # exit 0
# -gnatc over the 8 changed/new specs                     # all 8 clean (no warning)
cd ../.. && gmake trace-check-code                        # 52 file(s): 0 error(s), 0 warning(s)
```

Bodies are stale and expected to fail to build/link until `implementation`; the specs
compile.

## A68 rejection path

Human decision A68 overrules blueprint P6 for the selector: the registry-aware selector
must reject an unknown shell WITHOUT raising.  The rest of the typed-conversion channel
keeps `Constraint_Error` until X3 (Track 3).

### Chosen design (one new primitive)

`Aclida.CLI.Arguments.Rejection_Message (Argument_Instance : Abstract_Argument; Value : String_Type) return String_Type`
— declared in `aclida-cli-arguments.ads` as an expression function `is (Empty_String)`, so
the base accepts every value and no `arguments.adb` default body is needed.

- Contract: `Rejection_Message (Arg, Value) = Empty_String` exactly when
  `Add_Value_From_String (Arg, Value)` accepts `Value`; the parser guard relies on the
  empty result.
- The registry-aware selector overrides it (registry body): the registry-derived
  invalid-value message for an unknown name, `Empty_String` otherwise; its
  `Add_Value_From_String` is total and never raises.
- Parser (`root_command.adb` ~4362 positional, ~4449 option): query `Rejection_Message`
  first; non-empty → the existing `invalid-value` diagnostic + `for the argument '<name>'`
  span + `Add_Value_Suggestion`; empty → the existing `Add_Value_From_String` /
  `Set_Value_Source` block (whose `Constraint_Error` handler still covers every other
  argument type).
- The message is owned by the selector and uses the same i18n template and quoted registry
  listing as `Format_Invalid_Value_Error`, so the diagnostic bytes and the did-you-mean
  stay identical to the enum channel (`completion_demo.md` golden).

### Why not the alternatives

- The original P6 `Constraint_Error` channel — forbidden by A68 on this path.
- A Boolean `Accepts_Value` alone — it carries no message, so the parser would have to
  rebuild the quoted registry listing from `Get_Type_Info`, duplicating
  `Format_Invalid_Value_Error` and coupling the parser to enumeration internals.
- Reusing a `Validate` failure — that branch emits `Get_Error` with no span and no
  did-you-mean, breaking the golden.
- A `Pre` on the selector's `Add_Value_From_String` — illegal: an override may not
  strengthen the inherited precondition.  The parser guard plus the documented
  `Rejection_Message = Empty_String ⟺ accepted` equivalence is the contract instead.

### Oracle

`-gnatc` clean on `aclida-cli-arguments.ads`, `aclida-cli-completion-shells-registry.ads`
and the eight previously changed specs; `gmake trace-check-code` reports
`52 file(s): 0 error(s), 0 warning(s)`.

## Example hand-over (worker-passed)

New example `libs/cli/examples/custom_shell/` — the first application-facing use of
the new API, written before any body exists:

- `src/custom_shell_handler.ads/.adb` — `Nu_Backend is new Backend.Shell_Backend`,
the library-level aliased `Nu` object and its non-owning `Nu_Access` handle
(ADR-0015).  Overrides the sixteen contract primitives; the two convenience
totals it changes (`Reload_Hint => "Restart nu"`) or leaves at the default
(`Is_Version_Supported`, `Generate_Install_Instructions`, `Unsupported_Message`)
are used as-is.
- `src/custom_shell.adb` — `New_Root_Command`, then
`Register_Shell_Backend (App, Handler.Nu_Access)` before `Run`, with the
returned `Registry.Result_Type` checked through `Registry_Results.Is_Failure`;
a failure aborts with `Exit_Failure`.
- `tests/custom_shell.md` — six bbt scenarios (root banner; no-positional
listing with `$SHELL` cleared: bash, zsh, fish, powershell, nu; `completion nu`
script; `nushell` alias; `csh` invalid-value diagnostic with the registry
listing and the `zsh` did-you-mean; `completion nu --install` under a scratch
`$HOME`).  Expected bytes derive from llr_20_shell.45/.46/.48 and the
`completion_demo` golden; they pass once the `implementation` bodies land.
- `custom_shell.gpr` carries `-gnatwe`/`-gnatwa`/`-gnatyM120` like the other
examples.  Added to `aclida_cli_examples.gpr` and to `examples/README.md`.

### Oracle

```bash
cd libs/cli/examples/custom_shell && alr exec -- \
  gprbuild -P custom_shell.gpr -c -u -gnatc src/custom_shell.adb src/custom_shell_handler.adb
```

`Compile` + the two `[Ada]` lines, zero compiler messages for the example
sources.  The only line in the transcript is the pre-existing
`shared.gpr:3:09: warning: there are no sources of language "Ada" in this
project`, present for every example (verified against `hello_world`);
`alr build` links only after `implementation` supplies the bodies.

### API usability findings

1. **An extension declared in a package spec must repeat every abstract
   primitive declaration in the spec**, not only complete them in the body:
   the first draft declared `Nu_Backend` in the spec and the `overriding`
   bodies only in the `.adb`, and GNAT rejected the still-abstract type
   (`type must be declared abstract or "Name" overridden`, ...).  The test
   double in `aclida_shell_backend_tests.adb` hides this because its type and
   overrides live together in the package body.  Not a defect of the API, but
   the canonical example should show the split explicitly — the spec now lists
   all sixteen overrides.
2. **Prefixed notation `Result.Item_Count` is rejected**
   (`no selector "Item_Count"`), although the function is a primitive of the
   untagged `Completion_Result` and takes it as its first parameter; the
   example uses `Completion.Item_Count (Result)` instead.  This is existing
   behaviour of `Aclida.CLI.Completion` (not introduced by this feature) and
   only affects how `Format_Output` is written.

## Implementation hand-over (Track 2, in progress)

Bodies written so the spec contracts hold; the debug build of `libs/cli` is
clean under `-gnatwe` (release pending).  With the one pre-existing test warning
locally relaxed (see Q2a), `bin/standard/aclida_cli_tests` reports 2191/2194
passing, the only 3 failures being Q2b's fresh-root IR dumps.

Units:
- `aclida-cli-completion-shells-backend.adb` — CREATE: convenience totals,
  `Matches_Name`, shared `Version_Meets_Minimum` / `Is_Version_Supported`,
  default install instructions.
- `aclida-cli-completion-shells-registry.adb` — CREATE: formal-vector storage,
  fail-fast case-insensitive `Register`, `Find`/`Length`/`Element`, and the
  registry-aware `Shell_Selector_Argument` overriding `Rejection_Message`
  (A68, non-raising), `Add_Value_From_String` (total), `Get_Type_Info`,
  `Get_Allowed_Values_Description`/`Detailed`, `Get_Completion_Values`,
  `Get_Accepted_Values`.
- `aclida-cli-completion-shells-builtins.adb` — CREATE: four library-level
  `Builtin_Backend` instances delegating to the unchanged catalog/install
  helpers.
- `aclida-cli-completion-shells-detect.adb` — REWRITE: registry-driven ordered
  detection, unbounded probe collection (no `Max_Probe_Names`).
- `aclida-cli-completion-install.adb` — ADD backend-agnostic
  `Resolve_Install_Path_From_Environment`.
- `aclida-cli-commands-root_command.adb` — register built-ins at
  `New_Root_Command`, seal at `Run_Core` entry, registry-aware selector,
  A68 guard at the positional and option conversion sites, backend-based
  `Handle_Completion` / `Handle_Complete`, registry-derived no-positional
  selector listing.
- `aclida-cli-completion-shells.adb` — **unchanged** (the catalog keeps its own
  `Parse_Major_Minor`; the shared copy in `Backend` is byte-equivalent).

String handling changed: YES (case-insensitive registry keys, listing joins,
detection iteration).  Validate must run all five backends.

Deviation from the frozen spec (private part only): added `aliased` to
`Root_Command.Shell_Backends` in `aclida-cli-commands-root_command.ads:2309`.
The blueprint §6.7 requires `Root.Shell_Backends'Access`; GNAT rejects `'Access`
on a non-`aliased` component (verified with a minimal repro).  The public
profile, all preconditions and every `implemented_by` target are unchanged, so
traceability is unaffected.  The `ads` task should formally ratify this
one-word private addition.

Open blocker: Q2 in `questions.md` (test-side; Q2a and Q2b).

## Implementation gate (HEAD `1a612ea`, A81 test fixes; re-run by the implementation task)

| Gate | Result |
|---|---|
| `libs/cli` debug build | PASS (exit 0, `-gnatwe`) |
| `libs/cli` release build (`ACLIDA_BUILD_MODE=release`) | PASS (exit 0, `-gnatwe`) |
| `gmake test` | PASS — cli 2194/2194, docgen 311/311, style 182/182, reflow 87/87, common 90/90, aclida_terminal 28/28; 0 failed assertions, 0 unexpected errors (2892 total) |
| `run-all-backends.sh` (all five) | PASS — `standard`, `uxstring`, `vss`, `wide_string`, `wide_wide_string` each 2194/2194, 0 failed assertions / 0 unexpected errors, probes pass (Q3 fixed by `c3abc42`) |
| `run_e2e.sh --all-backends` `TERM=dumb` | PASS — 141/141 scenarios, 0 FAIL (custom_shell + completion_demo goldens pass) |
| `run_e2e.sh --all-backends` `TERM=xterm-256color` | PASS — 141/141 scenarios, 0 FAIL |
| `gmake format && git diff --exit-code` | PASS (clean) |
| `gmake validate-reqs` | PASS — 0 violations |
| `gmake trace-check` | PASS — 52 file(s): 0 error(s), 0 warning(s) |
| `gmake trace-check-code` | PASS — 52 file(s): 0 error(s), 0 warning(s) |
| `regen_pot.sh --check --no-build` | PASS — `aclida_cli.pot` is up to date (0 new msgids) |

Byte-identity: `completion_demo` and every other golden unchanged; `custom_shell`
golden passes on all five backends under both `TERM`s.

`plan.md` implementation line set to `worker-passed` (Q3 fixed by `c3abc42`).
