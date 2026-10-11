# W3-RG report — value-provider precedence/pipeline and env-alias evidence (T3-N9 / N10, terra:F2/F4)

Branch `track2/w3-rg`, base `f0f3743` (`track2/w2-integration`).
Worker: codeur-pi, one attempt. Tests only; no library, requirement or doc change.

## What changed

Two test files, four files touched (the two `.adb` + their `.ads`):

- `libs/cli/tests/src/aclida_value_providers_tests.adb` / `.ads` — the
  registration-only `Assert (True)` routine now asserts an observable
  registration effect, and three new binding tests cover the precedence chain
  of `llr_20_shell.3` and the provider-value pipeline of `llr_20_shell.15`.
- `libs/cli/tests/src/aclida_env_tests.adb` / `.ads` — the two alias
  `Assert (True)` routines become observable registration/duplicate tests, and
  two new routines cover alias resolution through the conversion pipeline and
  across every entity category. The registration-only conflict check is
  retagged narrowly.

`rg 'Assert \(True'` over both `.adb` files → no hits.

## N9 (terra:F2) — `aclida_value_providers_tests.adb`

### Rewritten / retagged

| Routine | `--@covers` (after) | What it now asserts | Defect it detects |
|---|---|---|---|
| `Test_Register_Three_Providers` | `llr_20_shell.3` (was blanket `llr_20_shell.15 llr_20_shell.3`) | An option with a declared default and three providers matching its long name: `Run` returns `Exit_Success`, the first registered provider's `Found` value wins (`"first"`), and the source is `VS.Configuration_Provider`. | Registration order reversed/ignored, or the provider phase losing to the declared default (`Bind_Config_Providers`, `aclida-cli-commands-root_command.adb:4767`). |

Note on the retag: `llr_20_shell.11` (the registration requirement) has
`verification: review`, so `gmake trace-check` rejects a test citing it
(`[ERROR E-TRACE-METHOD]`). The routine is therefore tagged to the
test-verified `llr_20_shell.3` and genuinely exercises provider-over-default
precedence rather than only calling the registration API.

### New tests

| Routine | `--@covers` | Setup → assertion | Defect it detects |
|---|---|---|---|
| `Test_CLI_Value_Beats_Provider` | `llr_20_shell.3` | Option + provider; run `--token from-cli`; asserts `Exit_Success`, bound value `"from-cli"`, source `VS.CLI`. | Provider consulted for / overriding an argument already satisfied by the CLI: the `Get_Value_Source = Unset` guard being dropped (`aclida-cli-commands-root_command.adb:4697`). |
| `Test_Environment_Value_Beats_Provider` | `llr_20_shell.3` | Option with `Env_Name`, env var set, provider registered; asserts `Exit_Success`, bound value `"from-env"`, source `VS.Environment`. | Provider phase running before environment binding, or an env mapping ignored once a provider is registered. |
| `Test_Provider_Value_Conversion_Failure_Named` | `llr_20_shell.15` | Integer option, provider `Found` value `"not-a-number"`; asserts `Exit_Usage_Error` and stderr contains `configuration provider '<provider Name>'`. | Provider values bypassing `Bind_Source_Elements`' coercion, or the diagnostic dropping the provider `Source_Note` (`aclida-cli-commands-root_command.adb:4744-4758`). |

## N10 (terra:F4) — `aclida_env_tests.adb`

### Rewritten / retagged

| Routine | `--@covers` (after) | What it now asserts | Defect it detects |
|---|---|---|---|
| `Test_Alias_Registration_Accepted` | `llr_11_constrained_enumerations.1 llr_11_constrained_enumerations.2` (was `.1`–`.4`) | Registers `rouge`/`vert`/`bleu` and resolves each through `Add_Value_From_String`: `Value_Count = 3` and `Get_Value_At` 1/2/3 are `Red`/`Green`/`Blue`. | `Add_Alias_For` not storing, or `Parse_Enum_Value` not consulting the alias map (`aclida-cli-types-constrained-enumerations.adb:159-173`). |
| `Test_Case_Differing_Alias_Same_Value_Is_No_Op` | `llr_11_constrained_enumerations.1 llr_11_constrained_enumerations.2` (was `.1`–`.4`) | Registers `rouge`, then `ROUGE`, `Rouge` for `Red`; resolving `ROUGE` yields `Red`. | A case-folded duplicate rebinding to another value or raising instead of being a no-op (`:1206-1214`). |
| `Test_Alias_Conflict_Different_Value_Violates_Pre` | `llr_11_constrained_enumerations.1` (was `.1`–`.4`) | Unchanged body: the precondition violation is a registration-only behaviour. | — (retag only; the test already asserted the `Assertion_Error`). |

### New tests

| Routine | `--@covers` | Setup → assertion | Defect it detects |
|---|---|---|---|
| `Test_Alias_Conversion_Pipeline_Resolves_Typed_Value` | `llr_11_constrained_enumerations.2 llr_11_constrained_enumerations.3` | Enum option, alias `rouge` → `Red`, validator `Accept_Red_Only`; `Add_Value_From_String` then `Validate`; asserts `Get_Value = Red`. | Alias resolution skipped in the conversion step (`Add_Value_From_String` raises), or the validator receiving the raw alias / a mis-resolved value (`Validate` raises) (`:927-939`, `Validate` at `:953-968`). |
| `Test_Alias_Shared_Across_Entity_Categories` | `llr_11_constrained_enumerations.2 llr_11_constrained_enumerations.4` | Alias registered on a positional argument resolves through an option and a standalone typed env var; a Boolean env var resolves its own alias. | Alias storage becoming per-entity instead of per-instantiation, or one entity category not participating in `Parse_Enum_Value`. |

## CODE DEFECT

None. Every strengthened/new test passes against the current code; no item was
stopped under rule 2 and no library code was touched.

## Gate

| Step | Command | Result |
|---|---|---|
| 1 | `cd libs/cli/tests && alr build` | success, 0 errors; no new warning in the four touched files (only the pre-existing `fixed-point value is not a multiple of Small` on `aclida_env_tests.adb:52`, unchanged) |
| 2 | `gmake test` | exit 0; 6 suites, `Failed Assertions: 0`, `Unexpected Errors: 0` (cli 2060, docgen 311, style 182, reflow 87, layout 90, terminal 28) |
| 3 | `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` | exit 0; `ok uxstring` (2060 tests, 0 failed, 0 errors), `ok wide_wide_string` (2060 tests, 0 failed, 0 errors); help-surface probes ok on both |
| 4 | `gmake trace-check` | exit 0; `52 file(s): 0 error(s), 0 warning(s)` |

## Commit

`test(shell): assert provider precedence/pipeline and env alias resolution (W3-RG)`
