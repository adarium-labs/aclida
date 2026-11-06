# Provider exceptions audit (ADR-0042 layer 7)

Human decision (2026-11-06): providers get the same exception policy as every other callback.
A provider that raises (`Lookup`, `Name`, `List`, any operation the library invokes) is caught
at the Off dispatch boundary and reported as the `callback-error` internal error, exit code 3,
under first failure wins. This audit covers what was changed and what was not, and why.

Base: `05706a3` (T3-5 baseline). Requirements: `llr_20_shell.54` to `llr_20_shell.57`;
`llr_20_shell.10` (decision). Decision record: ADR-0042 amendment "layer 7, provider exceptions".

## Surfaces

Every place the library calls provider user code, and what each does after this change.

| Surface | Caller | Outside `Run`? | Behaviour after this change |
|---|---|---|---|
| Value provider `Lookup` / `Name` during argument binding | `Bind_Config_Providers` (`Run_Core`) | no | caught (`Try_Lookup`, `Try_Name`): `callback-error`, exit 3 |
| Shortcut provider `Lookup` / `Name` during the argv expansion | `Expand_Shortcuts` with `Catch => True` (`Run_Core`) | no | caught (`Try_Lookup`, `Try_Name`): `callback-error`, exit 3 |
| Shortcut provider `List` in the `shortcut list` handler | `Handle_Shortcut_List` (handler) | no | unchanged; the handler frame already catches it (callback-error) |
| Public `Bind_Shortcuts` | user code, before `Run` (`examples/command-shortcuts`) | **yes** | unchanged: `Dispatch_*`, propagates. **Decision pending** |
| `Register_Shortcut_Provider` (`List`, `Name` of existing providers) | user code, at setup | **yes** | unchanged: `Dispatch_*`, propagates. **Decision pending** |
| `Serialize_To_JSON` (both overloads, public) | user code and tests, outside `Run` | **yes** | unchanged: `Name` and `List` called directly, propagate. **Decision pending** |
| `__dump-registry` on a handler-only root | `Run_With_Argv` early-exit scan (direct call, not the handler frame) | no (inside `Run`) | **not caught**: a `Name` that raises escapes `Run`. Same decision as `Serialize_To_JSON` |
| `__dump-registry` on a multi-command root | hidden-child handler | no | handler frame catches (callback-error); unchanged |

## Decision needed (STOP)

The packet asked to stop when the serializer runs outside `Run`. It does: `Serialize_To_JSON` is a
public function that tests and user code call directly, and the handler-only dump path reaches it
inside `Run` without the handler frame. The same question applies to the public `Bind_Shortcuts` and
`Register_Shortcut_Provider`. Nothing was chosen for these surfaces. The open question is how a
function that returns a document (or a registration, or a shortcut expansion) reports a provider
exception to its caller: a `Result` value, a raised outcome visible through the existing diagnostics
channel, or propagation as before. Until decided, those surfaces propagate, and the `__dump-registry`
path on a handler-only root lets the exception escape `Run`.

## Red / green evidence

Red on `05706a3` (the unchanged code, new tests added, `alr build` in `libs/cli/tests`, standard backend):
2396 run, 2391 passed, 5 unexpected errors, all the new tests:

* `Test_Raising_Lookup_Exits_3`: `PROVIDER_FAILURE` escapes `Run` from `Lookup`.
* `Test_Raising_Name_On_Found_Path_Exits_3`: escapes `Run` from `Name` on the found path.
* `Test_Raising_Shortcut_Provider_Exits_3`: escapes `Run` from the shortcut `Lookup`.
* `Test_Earlier_Failure_Kept_On_Raising_Provider`: escapes `Run` after the `Failed` provider.
* `Test_Raising_Name_During_Dump_Exits_3` (removed from the suite, see the decision above): the
  `Name` exception escapes `Run` through `Emit_Info` on the early `__dump-registry` path.

Green on the change: 2395 run, 2395 passed (the four new tests pass; the dump test is out of scope).

Call-order pins unchanged: `Test_Found_Provider_Name_Call_Order` (`LNNNN`) and
`Test_Failed_Provider_Name_Call_Order` (`LNN`) pass.

## Changes

* `Aclida.CLI.Value_Providers.Handle.Callbacks`: `Try_Lookup`, `Try_Name` (B-CB-1; `Dispatch_*` kept).
* `Aclida.CLI.Shortcuts.Handle.Callbacks`: `Try_Lookup`, `Try_Name` (B-CB-1; `Dispatch_*` kept).
* `Aclida.CLI.Commands.Root_Command`: `Bind_Config_Providers` (raise flags, `Read_Name`, exits at
  the first raise); `Expand_Shortcuts` (new, `Catch` selects `Try_*` or `Dispatch_*`); `Bind_Shortcuts`
  is now a wrapper with `Catch => False` (public behaviour unchanged); `Run_Core` checks the raise
  before the argv is classified (shortcut) and after `Bind_Config_Providers` (value provider).
* Messages: `the value provider raised the exception '{0}': {1}`, `the shortcut provider raised the
  exception '{0}': {1}` (new msgids, `.pot` regenerated).
* Specs: the provider and shortcut `Lookup` contracts no longer say "MUST NOT raise"; they state the
  run-time policy.
* Docs: `llr_20_shell.10` (decision), `llr_20_shell.54` to `.57`, ADR-0042 amendment (layer 7),
  `docs/proof/boundaries.md` (B-CB-1 layer 7 and the still-propagating surfaces),
  `docs/tech-specs/pluggable-value-providers.md`, `docs/tech-specs/command-shortcuts.md`, CHANGELOG
  `Changed` entry (no `!`, no `BREAKING CHANGE`).

## Gates

Run on the final tree (after `tools/format_code.sh`, with the test build rebuilt after the format).

| Gate | Result |
|---|---|
| `libs/cli` `alr build` (debug) | exit 0; only the `shared.gpr` notice |
| `libs/cli` `alr build --release` | exit 0; only the `shared.gpr` notice |
| tests, standard | 2395 run, 2395 passed, 0 failed, 0 unexpected errors |
| `tests/scripts/run-all-backends.sh uxstring wide_wide_string` | uxstring 2395 passed; wide_wide_string 2395 passed |
| `tools/format_code.sh` | exit 0; rebuild and standard suite re-run after it, green |
| `tools/run_e2e.sh` | exit 0 |
| `tools/i18n_extract/scripts/regen_pot.sh` then `--check` | regenerated (`libs/cli/po/aclida_cli.pot`, new msgids); check exit 0 |
| `make migration-check` | exit 0 (regenerates `docs/requirements-migration-map.md`) |
| `make trace-check` | 52 files, 0 errors, 0 warnings |
| `make validate-reqs` | 52 files, 0 errors, 0 warnings |
| `tools/prove.sh cli -- -k` | 78 findings (34 errors, 44 unproved); exit 1, as on the baseline |
| `tools/prove_diff.sh cli` | 78 now vs 78 baseline: NEW 0, FIXED 0; "ok — no new finding in cli" |

The proof baseline `tools/proof_baseline/cli.txt` was not updated.

## Not claimed

* That a provider's partial effects on `User_Code.World` before it raised are undone.
* That a non-terminating provider ends the run.
* Any behaviour of the public surfaces listed above on a provider exception.
* `Baseline`: `tools/proof_baseline/cli.txt` is not updated.
