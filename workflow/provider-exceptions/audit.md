# Provider exceptions audit (ADR-0042 layer 7)

Human decisions: 2026-11-06, first (provider exceptions follow the callback policy) and second (errors as values
everywhere, ADR-0041 spirit: the public APIs outside `Run` report a provider exception as a value, and every provider
call goes through the `.Callbacks` dispatch).

Requirements: `llr_20_shell.54` to `llr_20_shell.60` (`llr_20_shell.10` decision) and `llr_21_command_ir_json_dump.26`.
Decision record: ADR-0042, amendment "layer 7, provider exceptions". Boundary: `docs/proof/boundaries.md`, B-CB-1.

## Surfaces

Every place the library calls provider user code, and what it does now.

| Surface | Caller | Reports as | Requirement |
|---|---|---|---|
| Value provider `Lookup` / `Name` during argument binding | `Bind_Config_Providers` (`Run_Core`) | `callback-error`, exit 3, first failure wins | llr_20_shell.54, .56, .57 |
| Shortcut provider `Lookup` / `Name` during the argv expansion | `Bind_Shortcuts` (`Run_Core`, and the public call) | `callback-error` (run), outcome (public) | llr_20_shell.55, .58 |
| Shortcut provider `Name` / `List` at registration | `Register_Shortcut_Provider` (both overloads) | outcome `Callback_Raised`, failure result, provider not registered | llr_20_shell.59 |
| Value and shortcut provider `Name` / `List` in the serializer | `Serialize_To_JSON` (both overloads) | outcome `Callback_Raised`, empty document | llr_21_command_ir_json_dump.26 |
| Serializer on the `__dump-registry` path, handler-only root | `Process_Early_Exit` (direct call) | `callback-error`, exit 3, `On_Finalize` observes | llr_20_shell.60 |
| Serializer on the `__dump-registry` path, root with subcommands | handler frame | handler error, exit 3 | llr_20_shell.60 |
| `shortcut list` handler | `Handle_Shortcut_List` | handler error, exit 3 | (no LLR: handler path, B-CB-1) |

No provider call of the library propagates an exception any more. The propagating `Dispatch_*` procedures were removed
from both `Callbacks` packages; only the `Try_*` procedures remain.

## API changes (pre-release, no shim)

| Declaration | Before | After |
|---|---|---|
| `Serialize_To_JSON (Input : Dump_Input)` | function, `String_Type` | procedure `(Input, Document : out String_Type, Outcome : out Callback_Outcome.Outcome)` |
| `Serialize_To_JSON (Registry, Root_Id)` | function, `String_Type` | procedure `(Registry, Root_Id, Document, Outcome)` |
| `Bind_Shortcuts (...)` | function, 6 parameters | function, adds last `Outcome : out Callback_Outcome.Outcome` |
| `Register_Shortcut_Provider (Self, Provider, Result)` | procedure | adds last `Outcome : out Callback_Outcome.Outcome` |
| `Register_Shortcut_Provider (Root, Provider, Result)` | procedure | adds last `Outcome : out Callback_Outcome.Outcome` |
| `Aclida.CLI.Callback_Outcome` | (new package) | `Status_Type` (`Ok`, `Callback_Raised`), `Outcome` record (`Status`, `Exception_Name`, `Exception_Message`), `Success`, `Is_Ok`, `Raised_Outcome` |
| `Aclida.CLI.Shortcuts.Handle.Callbacks.Try_List` | (new) | `Try_Lookup`, `Try_Name`, `Try_List` for shortcuts; `Try_Lookup`, `Try_Name` for values |

Callers updated: the serialization, shortcut and value-provider tests; the aclida2 test; the env-prefix, help-layout and
occurrence-help-IR tests; `examples/command-shortcuts` (both calls, exits with failure on a raise) and
`examples/showcase_app`. `Dispatch_*` removed: `Value_Providers.Handle.Callbacks` (`Dispatch_Lookup`, `Dispatch_Name`),
`Shortcuts.Handle.Callbacks` (`Dispatch_Lookup`, `Dispatch_Name`, `Dispatch_List`).

## Red / green evidence

* **Dump path (the restored test, `Test_Raising_Name_During_Dump_Exits_3`)**. Red on `e933500a` (the code of
  `d0b14e2`), `alr build` in `libs/cli/tests` then `bin/standard/aclida_cli_tests`: 2396 run, 2395 passed, 1 unexpected
  error: `PROVIDER_FAILURE` ("name boom") escapes `Run` through `Serialize_To_JSON`, called from
  `Handle_Dump_Registry` and `Process_Early_Exit`. Green after the change: the same test passes (2402 run, 2402 passed).
* **New outcome tests.** Written against the new signatures, so no red run on `e933500a` is possible (the signatures
  do not exist there). Each asserts the outcome, not the message alone:
  * `Test_Serialize_Raising_Name_Reports_Outcome`: `Callback_Raised`, exception name, message `name boom`, empty document.
  * `Test_Serialize_Raising_List_Reports_Outcome`: a static shortcut provider whose `List` raises (`list boom`).
  * `Test_Bind_Shortcuts_Raising_Lookup_Reports_Outcome`: raising `Lookup`, argv unexpanded (`shortcut boom`).
  * `Test_Bind_Shortcuts_Raising_Name_Reports_Outcome`: `Name` of the winner raises (`name boom`), argv unexpanded.
  * `Test_Register_Raising_List_Reports_Outcome`: refused, failure result, outcome `list boom`.
  * `Test_Register_Raising_Name_Of_Existing_Reports_Outcome`: the collision walk calls `Name` of an earlier provider,
    which raises: refused with the raised outcome.
  Non-raising behaviour is covered by the existing tests, which now assert `Is_Ok` through the helpers.
* **Call-order pins** `Test_Found_Provider_Name_Call_Order` (`LNNNN`) and `Test_Failed_Provider_Name_Call_Order` (`LNN`):
  pass.

## Decisions taken (judgement)

* Shortcut-list handler (`shortcut list`): a provider raise is a handler error with exit 3 (`Ctx.Set_Error`), not the
  `callback-error` diagnostic. The handler frame has no callback-error channel of its own. Recorded in llr_20_shell.60.
* The dump message names no provider kind: the serializer does not know which provider raised. The text is "a provider
  raised the exception '{0}': {1}".
* `Bind_Shortcuts` returns the argv unexpanded on a raise (no partial expansion) and keeps `Validation_Errors` as they
  were.
* The three public surfaces take an `Outcome` out parameter rather than a result record: it matches the existing
  `Result` out parameters of registration, and it keeps the callers' shape.

## Serializer state per call (fix packet, Terra review of ff62e8f)

Review finding: `aclida-cli-command-serialization.adb` kept the provider outcome in package-level variables
(`Provider_Raised`, `Provider_Exc_Name`, `Provider_Exc_Message`). That is package state (ADR-0042 P-CB), and a
serialization nested in a provider's `Name` would share it. The review also pointed at the emitter's own buffers, which
were package state as well.

**Package-level variables before the fix** (`aclida-cli-command-serialization.adb`, body):
`Doc_Buffer`, `Current_First`, `Walk_Input`, `Visited` (emitter state, shared by all calls), and
`Provider_Raised`, `Provider_Exc_Name`, `Provider_Exc_Message` (the provider outcome, added by layer 7).

**After the fix:** none. All of them are declared inside the body of `Serialize_To_JSON` (`Input` overload), together
with every emitter subprogram, `Emit_Document`, and the provider helpers (`Note_Raise`, `Value_Name_Of`,
`Shortcut_Name_Of`, `Shortcut_List_Of`). Each call has its own state; a call nested in a provider's `Name` has
its own too. The only package-level declarations left in the body are the constants `Hex_Digits` and `Quote_Char`
(constants, not variables; `To_Json_String` uses them). The spec declares no variable.

Method: the emitter block was moved, unchanged apart from indentation, by `/tmp/pe-scripts/nest_serializer.py`
(anchored on text, not line numbers). Provider functions stay the same; only their enclosing scope changed.

Tests:

* `Test_Serialize_Reentrant_Name_Keeps_Outer_Document` (new): a value provider whose `Name` runs another dump while
  the outer dump is in progress. The outer document must equal the reference document. **Red on `ff62e8f`**: the outer
  dump is not Ok (`FAIL`, 2404 run, 2403 passed). **Green after the fix.**
* `Test_Serialize_Raising_Then_Ok_Is_Independent` (new, a guard): a raising dump, then a dump with no raising provider:
  the second outcome is Ok with a document. **It passes on `ff62e8f` as well**, because the provider outcome was reset
  at the start of each call; the test stays as a guard against a future shared-state regression.

## Gates

Run on the final tree (after `tools/format_code.sh`).

| Gate | Result |
|---|---|
| `tools/format_code.sh` | exit 0 |
| `libs/cli` `alr build` (debug) | exit 0 |
| `libs/cli` `alr build --release` | exit 0 |
| tests, standard | 2402 run, 2402 passed, 0 failed, 0 unexpected errors |
| `tests/scripts/run-all-backends.sh uxstring wide_wide_string` | uxstring 2402 passed; wide_wide_string 2402 passed |
| `tools/run_e2e.sh` | exit 0 |
| `tools/i18n_extract/scripts/regen_pot.sh` then `--check` | regenerated (new msgid "a provider raised the exception"); check exit 0 |
| `make migration-check` | exit 0 (regenerates `docs/requirements-migration-map.md`) |
| `make trace-check` | 52 files, 0 errors, 0 warnings |
| `make validate-reqs` | 52 files, 0 errors, 0 warnings |
| `tools/prove.sh cli -- -k` | 78 findings (34 errors, 44 unproved); exit 1, as on the baseline |
| `tools/prove_diff.sh cli` | 78 now vs 78 baseline: **NEW 0, FIXED 0**; "ok — no new finding in cli" |

The proof baseline `tools/proof_baseline/cli.txt` was not updated.

### Gates for the per-call serializer fix

| Gate | Result |
|---|---|
| `tools/format_code.sh` | exit 0 |
| `libs/cli` `alr build` (debug) / `--release` | exit 0 / exit 0 |
| tests, standard | 2404 run, 2404 passed, 0 failed, 0 unexpected errors |
| `run-all-backends.sh uxstring wide_wide_string` | 2404 passed / 2404 passed |
| `tools/run_e2e.sh` | exit 0 |
| `regen_pot.sh` then `--check` | up to date; check exit 0 |
| `make migration-check` | exit 0 (regenerates `docs/requirements-migration-map.md`) |
| `make trace-check` / `make validate-reqs` | 52 files, 0 errors, 0 warnings / same |
| `tools/prove.sh cli -- -k` | 78 findings (34 errors, 44 unproved); exit 1, as on the baseline |
| `tools/prove_diff.sh cli` | 78 now vs 78 baseline: **NEW 0, FIXED 0** |

The proof baseline was not updated.

## Not claimed

* That a provider's partial effects on `User_Code.World` before it raised are undone.
* That a non-terminating provider ends the run.
* That the `shortcut list` handler reports as `callback-error` (it reports a handler error with exit 3).
* The proof baseline `tools/proof_baseline/cli.txt` is not updated.
