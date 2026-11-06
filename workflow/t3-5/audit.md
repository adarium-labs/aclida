# T3-5 audit: legality D, the `limited with` pair and the twin formal vectors

Scope: `docs/plans/2026-10-31-track3-spark-prep.md` § T3-5, widened by human decision (2026-11-06) to the three
`Root_Command` formal vectors that held nullable access values. Baseline `tools/proof_baseline/cli.txt` (recorded at
`11d8682`). Measured on the layer 5 tree (`3df5b42`) before this change: 110 findings, same as the baseline.

## Measurement

* `limited` lines in the baseline: **2**, both in `aclida-cli-help-renderer.ads`.
* `aclida-cli-prerequisites.ads`: **0** lines. Cleared by T3-3 layer 1 (ADR-0042, layer 1 placement amendment).
* Twin sites in `aclida-cli-commands-root_command.ads`: `Env_Entity_Vectors` (line 2235), `Value_Provider_Vectors`
  (2250), and `Shortcut_Provider_Vectors` (2276). The first two were in the baseline; the third was reported only once
  `Help.Renderer` took the full view of `Root_Command` (first run: 15 NEW, same three messages).

## Changes

1. **Renderer.** `limited with Aclida.CLI.Commands.Root_Command;` becomes `with` (`aclida-cli-help-renderer.ads`). No
   spec in `libs/cli/src` `with`s `Help.Renderer`, so no cycle. The body's `with` of `Root_Command` was redundant
   (`-gnatwr`) and is removed.
2. **Opaque handles for the three vectors** (ADR-0042 layer 6, amendment in the ADR):
   * `Aclida.CLI.Arguments.Handle`: env entity. Pure data: no Callbacks child, no boundary entry.
   * `Aclida.CLI.Value_Providers.Handle` and `Aclida.CLI.Shortcuts.Handle`: providers, which are user code. Each has a
     `.Callbacks` child (procedures `Dispatch_Lookup`, `Dispatch_Name`, and `Dispatch_List` for shortcuts;
     `Global => (In_Out => User_Code.World)`; bodies are boundary B-CB-1).
   * The wrapper records `Env_Entity_Handle`, `Value_Provider_Handle` and `Shortcut_Provider_Handle` keep their names and
     stay private; only their `Ptr` component changed type.
   * Call sites in `root_command.adb` now convert with `To_Handle` / `Target` and dispatch through the Callbacks.
3. **Public type change.** `Value_Providers.Lookup_Result` and `Shortcuts.Lookup_Result` take the default discriminant
   `Status => Absent`. Without it, an `out` parameter cannot change the discriminant of a constrained object, and the
   dispatch failed at run time with `discriminant check failed` (32 unexpected errors in the first test run). Callers
   declare the result without an initial value. CHANGELOG `Changed` entry added. Orchestrator-confirmed route.
4. **Exception policy.** Provider dispatch does **not** catch exceptions. The packet asked for callback-error policy
   where user code is invoked; ADR-0042 § 3 defines that policy for predicates, hooks, middleware and handlers only.
   Catching for providers would change behaviour, so it was not done. Flagged for the owner.
5. **Serializer.** `Aclida.CLI.Command.Serialization` still calls `Name` and `List` on the providers it is given. It is
   outside B-CB-1 and was not changed. Recorded in `docs/proof/boundaries.md`.
6. **Docs.** `docs/proof/boundaries.md` (B-CB-1 extended), `docs/tech-specs/command-shortcuts.md` and
   `pluggable-value-providers.md` (wrapper rationale), `docs/adr/0042` (layer 6), `CHANGELOG.md`.
   No LLR changes: no documented unit or requirement name changed.
7. **POT.** `libs/cli/po/aclida_cli.pot` regenerated; the diff is `#:` location comments only.

## FIXED (32)

Final `prove_diff` (after the change) reports 78 findings: 34 errors, 44 unproved. Removed from the baseline list:

* `cli|aclida-cli-help-renderer.ads|error|error|consider restructuring code to avoid "limited with"`
* `cli|aclida-cli-help-renderer.ads|error|error|limited view of type "Root_Command_Access" coming from limited with is not yet supported`
* 30 messages at `aclida-cli-commands-root_command.ads:2235` (`Env_Entity_Vectors`) and `:2250`
  (`Value_Provider_Vectors`): `"Element" is not allowed in SPARK (due to equality on access types)` (6),
  `delayed type aspect on "Vector" is required to be in SPARK` (6), `instantiation error at
  spark-containers-formal-unbounded_vectors.ads:N` (12), `parameter of Model function must allow for of iteration in
  SPARK` (6).

## NEW (0)

None. `tools/prove_diff.sh cli`: "ok — no new finding in cli". The baseline was not updated.

## Gates

| Gate | Result |
|---|---|
| `libs/cli` `alr build` (debug) | exit 0; only the `shared.gpr` notice |
| `libs/cli` `alr build --release` | exit 0; only the `shared.gpr` notice |
| tests, standard | 2389 run, 0 failed, 0 unexpected errors |
| `run-all-backends.sh uxstring wide_wide_string` | 2389 passed / 2389 passed |
| `tools/format_code.sh` | exit 0; rebuild and standard suite re-run after it, green |
| `tools/run_e2e.sh` | exit 0 |
| `regen_pot.sh` and `--check` | regenerated; check exit 0 |
| `gmake migration-check` | exit 0 |
| `gmake trace-check` | 52 files, 0 errors, 0 warnings |
| `gmake validate-reqs` | 52 files, 0 errors, 0 warnings |
| `tools/prove.sh cli -- -k` | 78 findings (34 errors, 44 unproved); exits 1 (`failed: cli`), as on the baseline |
| `tools/prove_diff.sh cli` | 78 now vs 110 baseline: FIXED 32, NEW 0 |

## Review follow-up: provider call order (P1), wording (P2)

Terra review of `d774054` (DO NOT SHIP). P1: the binding called a value provider's `Name` once, early, on the found
path; the original called it four times (note Params, note Default, source label, run provider name) and twice on the
failed path (diagnostic Params, Default). P2: the handle and callback specs claimed every provider call goes through the
callback child; only the registry path does.

* **Fix.** `Bind_Config_Providers` calls `Name` at the original points, in the original order and count, into
  temporaries (`Name_Param`, `Name_Default`, `Name_Source`, `Name_Run`). The note is now assigned after its `Name`
  arguments are evaluated. Behaviour unchanged.
* **Pin.** `Test_Found_Provider_Name_Call_Order` (trace `LNNNN`) and `Test_Failed_Provider_Name_Call_Order` (trace
  `LNN`), with a counting provider that records each `Lookup` (`L`) and `Name` (`N`). Only the `token` option is traced:
  the built-in shell option is also bound from the providers.
* **Red** on `d774054` (tests built, run): `Test_Found_Provider_Name_Call_Order` FAIL, got `LN`;
  `Test_Failed_Provider_Name_Call_Order` FAIL, got `LN`.
* **Green** on `3df5b42` (the original commit, in a temporary worktree with the same test file): both PASS, so the
  pinned traces are the pre-refactor behaviour.
* **Green** on the fix: 2391 run, 0 failed, 0 unexpected errors; uxstring and wide_wide_string 2391 each.
* **Trace gate.** The two tests carry `--@covers none:` with the reason. The trace gate reported them untraced until then.
* **P2.** The four spec comments now say "on the registry path" and point to `docs/proof/boundaries.md`; the serializer
  is named as the call outside the boundary.
* Exception policy for providers: not changed here. The human decided it will follow in a separate packet.
