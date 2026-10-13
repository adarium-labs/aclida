# shell-backends: prove report (prove task)

Feature slug `shell-backends`, branch `track2/shell-backends`, base `bbd77b6`.
Prove worker run; oracle `gmake prove` + `gmake trace-check-proof`, plus the KI-039
flow-set guard.

## 1. Oracle

`libs/cli` proof is known red (KI-039), so the binding guard is the
`tools/prove.sh cli -- -k --mode=flow` unique (file, message) **error** set. It
must not grow against the integration baseline computed on `0a66e1f` in a
scratch worktree (`/Users/heziode/.paseo/worktrees/17iq30tk/prove-baseline-scratch`,
removed after use).

| Run | unique (file, message) errors |
|---|---|
| baseline `0a66e1f` | **300** |
| current `track2/shell-backends` | **300** |

NEW = 0, GONE = 0, sets identical. The feature adds no KI-039 error.

The targeted oracle:

```bash
cd libs/cli && alr exec -- gnatprove -P aclida_cli.gpr --no-subprojects --level=2 \
  -u aclida-cli-completion-shells-backend.adb \
     aclida-cli-completion-shells-registry.adb \
     aclida-cli-completion-shells-detect.adb
```

exits 0 with **0 errors**.

## 2. What changed (proof-only, behaviour-identical)

No `pragma Assume`, no `Annotate (GNATprove, False_Positive / Intentional)`, no
suppressed check. The only `SPARK_Mode => Off` additions are stated below.

- `Backend`: body `SPARK_Mode => On`; `Extensions_Visible => True` on the
  convenience totals that dispatch through `Shell_Backend'Class`
  (`Matches_Name`, `Is_Version_Supported`, `Generate_Install_Instructions`);
  `Matches_Name`'s `for ... of` iterator rewritten as an index loop; version
  parser got `Loop_Variant`/`Loop_Invariant` and `Digit_Value` a
  `Pre => Is_Digit (C)` / `Post => Digit_Value'Result <= 9` contract.
- `Nullable_Shell_Backend_Access` is now `access constant Shell_Backend'Class`
  (was `access all`). A mutable access component fails the SPARK formal
  container's `Copy_Element` ownership check; an access-to-constant handle is
  the correct non-owning view anyway (the interface is all functions). Public
  API change, pre-release, behaviour identical (the suite and all five
  backends are green).
- `Registry`: declarations `SPARK_Mode => On`; explicit SPARK-visible
  `"="` for `Shell_Backend_Handle` (makes the formal vector legal over the
  element type); `Element` carries `Pre'Class => Index <= Length (Registry)`
  (plain `Pre` on a dispatching primitive is illegal in SPARK); `Register` and
  `Find` carry `Extensions_Visible => True`; bodies `SPARK_Mode => On` for
  `Register`, `Find`, `Length`, `Element`; `Create_Selector` is
  `SPARK_Mode => Off` (owning tagged argument extension through the Non-SPARK
  argument framework).
- `Detect`: spec and body `SPARK_Mode => Off` — the unit was always documented
  Non-SPARK; without the aspect its new probe vector leaked into the analysed
  set.

## 3. Proved / unproved per unit

### `Aclida.CLI.Completion.Shells.Backend` (`SPARK_Mode => On` bodies)

Proved: `Matches_Name` (1 check), `Is_Version_Supported`, `Version_Meets_Minimum`,
`Parse_Major_Minor` (28 checks), `Digit_Value` (2), `Aliases`, `Reload_Hint`,
`Unsupported_Message`, `Shell_Backend`, plus the abstract declarations.

Unproved (medium):

- `Generate_Install_Instructions` — 0/7 checks. The seven `precondition might
  fail` at `aclida-cli-completion-shells-backend.adb:162-168` are the anystrings
  `&` preconditions inside the default install-instructions convenience. This
  body is generation/formatting text and outside the `proof`-verified LLR
  surface; the named totals are proved above.
- Termination hints (`implicit aspect Always_Terminates ... might be
  nonterminating`) on `Matches_Name`, `Is_Version_Supported`,
  `Generate_Install_Instructions` for the dispatching calls to the abstract
  primitives `Name`, `Aliases`, `Minimum_Version`, `Display_Name`,
  `Usage_Example`. The concrete built-ins are total; the abstract interface has
  no body to inspect, so the obligation is an interface property, not a code
  defect.

### `Aclida.CLI.Completion.Shells.Registry` (`SPARK_Mode => On` declarations)

Proved: `Find` (1 check), `Length`, `Shell_Backend_Handle`,
`Shell_Backend_Registry`, `Registry_Results`, and the formal-vector
instantiation itself.

Unproved (medium):

- `Element` — 0/2. The two checks are the container `Element` precondition
  (`aclida-cli-completion-shells-registry.adb:171:35: medium: precondition might
  fail`) and the handle null-exclusion
  (`:171:70: medium: null exclusion check might fail`) — the formal-vector
  invariant that every stored handle is non-null. Discharging the null
  exclusion needs either a type invariant/predicate that survives
  `Append` (attempted; it only moves the obligation into `Register` and adds a
  runtime predicate, so it was rejected) or a SPARK-legal non-null store, which
  the container's default-initialised element type cannot provide. The `Pre`
  contract itself is declared and callers must satisfy it.
- `Register` — 4/12. The eight unproved are `discriminant check might fail`
  (the variant `Result_Type` `out` parameter), the anystrings `To_Lower`/`&`
  preconditions in the collision message, and the container `Append`
  precondition (`:138:28`).
- `Registry_Results.Get_Error` / `Get_Value` — 0/1 each, from the
  `Aclida.Results` generic instantiation (`aclida-results.adb:18/23`).
- Container equivalence lemmas — `spark-containers-parameter_checks.ads:32/37/42`
  (`postcondition might fail`) because the handle `"="` body is
  `SPARK_Mode => Off`: access equality is not in SPARK, so the
  reflexive/symmetric/transitive lemmas cannot be discharged from the body.
- `Find` termination hint for the dispatching `Matches_Name` call.

### `Aclida.CLI.Completion.Shells.Detect`

Declared `SPARK_Mode => Off` (documented Non-SPARK unit: it reads the process
environment and builds the probe list). Nothing analysed; no obligation.

## 4. Gates (current HEAD, `bbd77b6` + this change)

| Gate | Result |
|---|---|
| `tools/prove.sh cli -- -k --mode=flow` | error set 300 = baseline, 0 new |
| targeted `gnatprove -u` on the three units | exit 0, 0 errors |
| `gmake trace-check-proof` | PASS — 52 file(s): 0 error(s), 0 warning(s) |
| `gmake build` (debug) | PASS |
| `gmake test` | PASS — 2892 assertions (cli 2194, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28), 0 failed / 0 unexpected |
| `run-all-backends.sh` (standard, wide_string, wide_wide_string, vss, uxstring) | PASS — 2194/2194 each |
| `gmake format` | PASS (clean) |

`gmake prove` on `libs/cli` remains red by KI-039 (pre-existing legality errors
in unrelated units), unchanged by this feature.
