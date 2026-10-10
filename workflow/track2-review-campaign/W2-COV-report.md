# W2-COV report — `gmake report` green under gnatcov instrumentation (SPARK RM 7.7 early call region)

Branch `track2/w2-cov`, base `4757771` (`track2/w2-integration`). Worker
codeur-pi, ONE attempt, **0 local fix loops** needed (first reorder build was
green). Code commit `0d56998`.

## Root cause

`gmake report` exited 2 because `gnatcov`'s instrumented build of `libs/cli`
rejected `libs/cli/src/aclida-cli-execution.ads`:
`call must appear within early call region of subprogram body "Handler_Count"
(SPARK RM 7.7(3))`. `Handler_Count`'s postcondition-reference target was
**declared after** its only early caller: `Create_Engine`'s `Post` aspect calls
`Handler_Count`, but `Handler_Count` sat below `Create_Engine` in the spec.
The plain build tolerates the order; gnatcov does not, because instrumentation
lowers each expression function `F ... is (E)` into a parameterised body helper
`F_With_State` emitted **immediately above** `F`, and the package body
elaborates `Create_Engine` early (the `Chain_State` initialiser at
`aclida-cli-execution.adb:247`). The post-aspect call then lands outside the
callee's recomputed early call region.

## Fix

Declaration order only, in **one** spec — no signature, contract expression or
body changed. `Package Aclida.CLI.Execution` (`SPARK_Mode`) now declares the
engine count expression functions before `Create_Engine`:

```diff
-   function Create_Engine return Execution_Engine
-   with Post => Handler_Count (Create_Engine'Result) = 0;
-
    function Handler_Count (Engine : Execution_Engine) return Natural
    is (Natural (Handler_Vectors.Length (Engine.Handlers)));
@@
    function Middleware_Count (Engine : Execution_Engine) return Natural
    is (Natural (Middleware_Vectors.Length (Engine.Middleware)));
+
+   function Create_Engine return Execution_Engine
+   with Post => Handler_Count (Create_Engine'Result) = 0;
```

`Handler_Count`, `Pre_Hook_Count`, `Post_Hook_Count` and `Middleware_Count` are
the count expression functions `Create_Engine` depends on; all four moved as a
block. `Pre_Hook_Count` / `Post_Hook_Count` already preceded their callers, and
moving them keeps the count family contiguous. Declaration order inside a
package spec is invisible to clients, so the public surface is identical.

### Same-pattern sweep across every instrumented crate

`gmake report` instruments (`COVERAGE_CRATES`) `libs/{common,style,reflow,docgen,aclida_terminal,cli}`.
A script over each crate's `src/*.ads` collected every expression function
(`function F ... is (E)`) and every `Pre =>` / `Post =>` clause, then flagged
aspects that call a locally-declared expression function below them
(qualified `Pkg.F` matches discarded). Result:

| File | Aspect lines | Function | Declared | Verdict |
|------|--------------|----------|----------|---------|
| `libs/cli/src/aclida-cli-execution.ads` | 161/169/178/187/204/215 | `Total_Hook_Count` | 241 | legal — preconditions of `Register_*` procedures, not early calls; instrumented build is green without moving it |
| `libs/cli/src/aclida-cli-arguments.ads` | 1063 | `Is_Empty` | 1329 | **false positive** — the aspect calls `String_Type_Vectors.Is_Empty`, not the local `Is_Empty` |

No other spec in the six instrumented crates has the failing shape. The
`Total_Hook_Count` occurrences are latent-only (they would matter only if a
`Register_*` call were made during package elaboration) and were deliberately
left to keep the change minimal; the actual failure (`Create_Engine` called
early via `Chain_State`) is fixed.

## GATE

| # | Command | Raw result |
|---|---------|-----------|
| 1 | `gmake report` | **exit 0** (`real 22m30s`). Report engine: `obligations: 8 of 19 need human review`; `evidence.json` written. Coverage (stmt+mcdc, 6 traces): total lines 25883 — fully 20777 (80.27%), partial 1503 (5.81%), not covered 3603 (13.92%), undetermined 0; full+partial 86.08%. By obligation: Stmt 15381/17913 fully (2532 not), Decision 2286/3624 fully (991 partial, 347 not), MCDC 2739/4719 fully (1980 not). Traceability 0 errors / 0 warnings; proof 0 warnings / 0 assumes / 0 skips. |
| 2 | `cd libs/cli && alr build` / `alr build --release` | both **exit 0**. Only message is the dependency project-load warning `shared.gpr:3:09: warning: there are no sources of language "Ada" in this project` (third-party project, not an Aclida source compiler message; also present on the base). `gmake format && git diff --exit-code` → **clean** at `0d56998`. |
| 3 | `gmake test` | **exit 0**. Suites: cli 2055, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28 — all `Failed Assertions: 0`, `Unexpected Errors: 0`. |
| 3 | `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` | **exit 0**; `ok uxstring` and `ok wide_wide_string` (2055 tests each, 0 failures); manifests restored (working tree clean of the pins). |
| 4 | `gmake trace-check` | **exit 0**: `52 file(s): 0 error(s), 0 warning(s)` (code inventory 107 packages; test inventory 126 packages / 2608 checks). |
| 4 | `tools/prove.sh cli -- -k --mode=flow` (base vs head) | both **exit 1** at flow analysis (KI-039); each run emits **943** `error:` lines. Line:col shifts from the reorder account for all diff lines; after stripping `:line:col` the sorted message sets are **identical** (`diff` empty) — the error set did **not** grow. |

`gmake signoff` / `requirements/signoffs.yaml` were not touched (human only).
No `pragma Assume`, suppressed check, `Warnings (Off)` or `SPARK_Mode => Off`
was added; no `config/*_config.*`, lockfile or out-of-repo file was changed.

## Proposed lessons-learned entry (for the orchestrator to add outside the worktree)

**Wrong** — Leaving an expression function declared *below* a subprogram whose
`Pre`/`Post` aspect calls it. It compiles in a normal build, so the ordering
looks harmless, but `gnatcov` instrumentation rewrites the expression function
and the instrumented compile dies with
`error: call must appear within early call region of subprogram body "F"
(SPARK RM 7.7(3))` — here `Create_Engine`'s `Post => Handler_Count (...)`.

**Right** — Declare every expression function *before* the first subprogram (and
before the first declaration elaborated early) that references it from a
`Pre`/`Post` aspect. Reordering declarations within a package spec is
behaviour-preserving and leaves the public signature untouched.

**Why** — `gnatcov instrument` lowers `function F ... is (E)` into a
parameterised helper `F_With_State` emitted immediately above `F`, and turns `F`
into `is (F_With_State (...))`. When a caller declared earlier is itself
elaborated early (the `Chain_State : ... := (Engine => Create_Engine, ...)`
initialiser at `aclida-cli-execution.adb:247`), its post-aspect call to `F`
falls outside the callee's recomputed early call region. Moving the expression
functions above the caller restores the region. Only the `Post` of a function
actually invoked during package-body elaboration triggers this; `Pre` aspects of
ordinary procedures (`Total_Hook_Count` in the `Register_*` procedures) stay
legal.
