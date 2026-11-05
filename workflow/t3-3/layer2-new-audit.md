# T3-3 layer 2 (ADR-0042, hooks carried in opaque handles): audit of the NEW findings

Scope: `tools/prove_diff.sh cli` after `tools/prove.sh cli -- -k` on the hook handle
design (`Hook_Handle`, `Legacy_Pre_Hook_Handle`, `Legacy_Post_Hook_Handle`, each with a
`.Callbacks` child whose body is `SPARK_Mode => Off` and whose contract is
`Global => (In_Out => User_Code.World)`). Baseline: `tools/proof_baseline/cli.txt`
at main (b082ac9), **not updated** (the orchestrator decides whether the baseline moves).

## Numbers (both counting methods)

| | errors only | all findings (errors + medium/unproved checks) |
|---|---|---|
| in baseline | 92 | 136 |
| now | 68 | 112 |
| FIXED vs baseline | 24 | 24 |
| NEW vs baseline | 0 | 0 |
| kept from baseline | 68 | 112 |

Consistency: 68 kept + 24 FIXED = 92 baseline; 112 kept + 24 FIXED = 136 baseline.
Unproved checks: 44 before, 44 now (none added, none removed).

`prove_diff.sh cli` reports "no new finding in cli".

## NEW: none

No finding is NEW. Nothing to classify by reachability.

## FIXED (24)

All 24 are in `libs/cli/src/aclida-cli-hooks.ads`:

| Count | Message | Cause that is gone |
|---|---|---|
| 12 | `equality on access types is not allowed in SPARK` (`Hooks_Equal`, the M2 errors of the layer 1 audit) | `Hook_Entry` stored `Hook_Procedure`, `Legacy_Pre_Run_Hook` and `Legacy_Post_Run_Hook` (access values). `Hooks_Equal` now compares the three handle fields, whose type is private (`Hook_Handle.Handle`, `Legacy_Pre_Hook_Handle.Handle`, `Legacy_Post_Hook_Handle.Handle`). The predefined equality of a private type is accepted by GNATprove. |
| 12 | `violation of aspect SPARK_Mode at line N` | Consequential: the same expression function was reported once per access-equality error. |

The layer 1 M2 entry is the twelve `Hooks_Equal` errors at `aclida-cli-hooks.ads:273-275`
(`workflow/t3-3/layer1-new-audit.md`, NEW legality table). They are the 12 of the first
row above, so M2 is closed.

The M3 finding (`Chain_State`, `execution.adb`) and the T3-5 finding (`Evaluate_All`) are
untouched and still reported, as the packet requires.

## Cycles found and how they were broken

1. **Hooks <-> handle (design-time cycle, not hit by the compiler).** `Hook_Entry` (in
   `Aclida.CLI.Hooks`) stores a handle. A handle's full view is a procedure whose profile
   names `Hook_Context` and `Hook_Result`, which were declared in `Aclida.CLI.Hooks`. Moving
   the handle into the registry's spec would have closed the cycle `Hooks -> Hook_Handle -> Hooks`.
   Broken by moving the two types, the entry type `Hook_Context_Entry` and the vector
   instance into a leaf package, `Aclida.CLI.Hook_Types` (depends only on
   `SPARK.Containers.Formal.Vectors` and `String_Types`). `Aclida.CLI.Hooks` renames it as
   `Hook_Types`, and re-exports `Hook_Context` / `Hook_Context_Entry` as subtypes.
   **Public API change:** the result literals are no longer names inside `Hooks`. Clients
   write `Hks.Hook_Types.Hook_Continue` (67 uses in tests, examples and docs were qualified).
2. **Premature use of a private handle type.** Each handle type lives in its own package
   (`Hook_Handle`, `Legacy_Pre_Hook_Handle`, `Legacy_Post_Hook_Handle`), so the vector
   instance in `Hooks` never sees a handle type before its full view (ADR-0042 § 5). Not hit.
3. **Context <-> Hook_Handle.** `Hook_Handle` and its children `with` `Aclida.CLI.Context`.
   That does not close a cycle, because `Context` does not depend on the hook packages (the
   build is clean).

No spec-level cycle was reported by GNAT (`alr build`, `alr build --release`: zero messages
besides the `shared.gpr` notice that layer 1 also records).

## Decision needed: exception policy of hooks (STOP, not changed)

The packet says: *a hook raising: same policy as predicates ... If hooks already have a
documented different exception behaviour, STOP and report before changing it.*

Hooks do have one. `llr_3_hooks.8` and `llr_7_exit_codes.17` require a raising hook to
propagate out of `Run`, and `Test_Failing_Finalizer_Normal_Path`
(`libs/cli/tests/src/aclida_captured_run_tests.adb`) asserts it. Predicates do not
(ADR-0042 § 3).

I implemented the callback-error catch first, which produced a failing test. I then reverted
it: the handle dispatches (`Invoke`, `Run`) propagate, the root command does not map a raised
hook to `callback-error`, and the `Hook_Outcome` value for a raised hook was removed. The
documented contract stands. The LLR text (`llr_3_hooks.18`) and `boundaries.md` (B-CB-1
extension) say so, and list the policy as a decision for the maintainer.

## Gate

| Gate | Result |
|---|---|
| `alr build` (libs/cli) | exit 0, zero messages (one `shared.gpr` notice, as in layer 1) |
| `alr build --release` (libs/cli) | exit 0, zero messages (same notice) |
| Tests, standard | 2341 run, 2341 successful, 0 failed assertions, 0 unexpected errors |
| `run-all-backends.sh uxstring wide_wide_string` | uxstring 2341/2341, wide_wide_string 2341/2341, exit 0 |
| `tools/run_e2e.sh` | exit 0, 33 scenarios ok |
| `tools/format_code.sh` | exit 0 |
| `regen_pot.sh --check` | up to date after one reference line regenerated (`libs/cli/po/aclida_cli.pot`); no msgid changed |
| `make migration-check` | exit 0, violations 0, lost 0; map regenerated for the two new LLRs (`llr_3_hooks.17`, `.18`); a second run leaves the same diff |
| `tools/prove.sh cli -- -k` | exit 1 (expected: `libs/cli` does not pass GNATprove yet, KI-039) |
| `tools/prove_diff.sh cli` | baseline 136 (92 errors, 44 unproved); now 112 (68 errors, 44 unproved); FIXED 24; NEW 0 |

## Behaviour change to review

A hook registration no longer takes a `null` value (`Hook_Procedure` and the legacy types
are `not null`). `Foo'Access` compiles unchanged. Passing `null` no longer compiles.
