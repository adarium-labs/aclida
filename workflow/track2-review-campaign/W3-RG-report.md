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

---

## W3-RG2

Follow-up batch (human decision A31, re-review of `4da326c`). Same worktree /
branch, tests only.

### RG-01 (llr_20_shell.15) — CODE DEFECT

**Stopped under rule 2.** A `Root.Run` test whose provider value coerces
successfully (`"12345"` is a valid `Port_Range`) but is rejected by a
registered custom validator does return `Exit_Usage_Error` and runs no
handler, but the diagnostic **omits the provider's `Name`**:

```
error: port 12345 is not allowed
  = note: the value of '--port' comes from a configuration provider
```

The affected argument (`--port`) **is** named; the provider name (`stub- 1`) is
not. `llr_20_shell.15` requires the diagnostic to identify "the value source by
the provider's `Name` **and** the affected argument's long name". The validating
path builds its note through `Point_At_Argument` → `Add_Source_Note`
(`aclida-cli-commands-root_command.adb:3389-3404`), whose
`Configuration_Provider` branch emits only `the value of '{0}' comes from a
configuration provider` — it never carries the provider `Name` (unlike the
conversion-failure `Source_Note` built in `Bind_Source_Elements`,
`aclida-cli-commands-root_command.adb:4744-4758`).

The failing test is withheld from the commit (verbatim):

```ada
   --  llr_20_shell.15: a provider value that coerces successfully but is then
   --  rejected by a registered validator is a usage error, the handler does
   --  not run, and the diagnostic names both the provider and the argument.
   procedure Test_Provider_Value_Validator_Rejection_Named (T : in out Value_Providers_Test) is
      --@covers llr_20_shell.15
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"app", Description => Empty_String, Handler => Port_Handler'Access);
      Opt : constant Args.Argument_Access := Int_Args.Create_Option (Long_Name => +"port", Description => +"A port");
      P   : aliased Stub_Provider :=
        (VP.Value_Provider with Id => 1, Match_Name => +"port", Canned_Value => +"12345", others => <>);
   begin
      Int_Args.Add_Validator (Opt, Reject_Port_12345'Access);
      Port_Handler_Runs := 0;
      Root.Add_Option (R, Opt);
      Root.Register_Value_Provider (R.all, P'Unchecked_Access);
      declare
         Run    : constant Aclida_Integration_Support.Captured_Run := Aclida_Integration_Support.Run_Captured (R, "");
         P_Name : constant String := To_Latin_1 (VP.Value_Provider'Class (P).Name);
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error,
            "a provider value rejected by a registered validator must be a usage error");
         Assert (Port_Handler_Runs = 0, "no handler must run after a provider-value validation failure");
         Assert (Contains (Run.Stderr, P_Name), "the diagnostic must name the provider: " & Run.Stderr);
         Assert (Contains (Run.Stderr, "port"), "the diagnostic must name the affected argument: " & Run.Stderr);
      end;
   end Test_Provider_Value_Validator_Rejection_Named;
```

AUnit output (verbatim):

```
FAIL Test_Provider_Value_Validator_Rejection_Named
    the diagnostic must name the provider: error: port 12345 is not allowed
  = note: the value of '--port' comes from a configuration provider

    at aclida_value_providers_tests.adb:723
```

The **positive counterpart is kept** in the commit:
`Test_Provider_Value_Validator_Acceptance` `--@covers llr_20_shell.15` — a
provider value `"8080"` passes the registered validator, binds
(`Int_Args.Get_Value = 8080`, source `Configuration_Provider`), the run is
`Exit_Success` and the handler runs exactly once. Supporting helpers
`Reject_Port_12345` and `Port_Handler` (spy) are also in the commit.

### RG-02 (llr_11_constrained_enumerations.4) — done

`Test_Alias_Shared_Across_Entity_Categories`
(`libs/cli/tests/src/aclida_env_tests.adb`) now also resolves through the
positional argument: `Args.Add_Value_From_String (Arg.all, "bleu")` then asserts
`Color_Envs.Get_Value (Arg) = Blue`. Together with the existing option,
standalone env-var and Boolean env-var checks, the routine exercises every
entity category; a per-entity (rather than per-instantiation) alias store now
fails it.

### RG-03 — done

`Test_Environment_Value_Beats_Provider`
(`libs/cli/tests/src/aclida_value_providers_tests.adb`) now restores
`ACLIDA_W3RG_TOKEN` on every path: the run and its assertions sit in a block
with `exception when others => Aclida_Integration_Support.Restore_Env; raise;`,
and the normal-path `Restore_Env` after the block is kept. An assertion failure
can no longer leak the variable into later tests.

### Gate

| Step | Command | Result |
|---|---|---|
| 1 | `cd libs/cli/tests && alr build` | success, 0 errors; no new warning in the touched files |
| 2 | `gmake test` | exit 0; 6 suites, `Failed Assertions: 0`, `Unexpected Errors: 0` (cli 2061, docgen 311, style 182, reflow 87, layout 90, terminal 28) |
| 3 | `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` | exit 0; `ok uxstring` (2061 tests, 0 failed, 0 errors), `ok wide_wide_string` (2061 tests, 0 failed, 0 errors); help-surface probes ok |
| 4 | `gmake trace-check` | exit 0; `52 file(s): 0 error(s), 0 warning(s)` |

### Commit

`test(shell): exercise provider validation acceptance and harden alias/env tests (W3-RG2)`

---

## W3-RG3

Follow-up (human decision A32, 2026-10-11): fix the RG-01 defect — the
provider source note on the validation-failure path now names the provider.
Library change authorized for this item only.

### Library diff summary

`libs/cli/src/aclida-cli-commands-root_command.adb`, 47 insertions / 13
deletions:

- New run-scoped `Run_Provider_Name : array (1 .. Max_Custom_Args) of
  String_Type` (next to `Run_Conversion_Failed`, ~3341), cleared in
  `Run_With_Argv` (~5475) like the other per-run state.
- `Bind_Config_Providers` records the winning provider's `Name` when a
  `Found` result supplies a value (`Run_Provider_Name (J) := VP.Name
  (Handle.Ptr.all);`, ~4861).
- `Add_Source_Note` gains a `Provider_Name : String_Type := Empty_String`
  parameter (~3385). For `Configuration_Provider`, when a name is known it now
  emits the **same msgid and wording as the conversion-failure path**
  (`"the value of '{0}' comes from the configuration provider '{1}'"`, Params
  `[Display_Name (Arg), Provider_Name]`, ~3408); the old `"…a configuration
  provider"` wording is kept as the no-name fallback.
- `Point_At_Argument` (~3468) and `Point_At_Word` (~3620) pass
  `Run_Provider_Name (J)` to `Add_Source_Note`.

Every other diagnostic is unchanged.

### Red → green

`Test_Provider_Value_Validator_Rejection_Named` (`--@covers llr_20_shell.15`,
registered in the suite) is committed verbatim. With the library fix reverted
the suite reported `Total Tests Run: 2062 / Successful: 2061 / Failed
Assertions: 1`:

```
FAIL Test_Provider_Value_Validator_Rejection_Named
    the diagnostic must name the provider: error: port 12345 is not allowed
  = note: the value of '--port' comes from a configuration provider

    at aclida_value_providers_tests.adb:723
```

With the fix applied the same suite reports `Total Tests Run: 2062 /
Successful: 2062 / Failed Assertions: 0 / Unexpected Errors: 0`, and the
validation-failure diagnostic now reads (provider name + argument name):
`= note: the value of '--port' comes from the configuration provider 'stub- 1'`.

### msgid change

**No msgid added or removed.** The fix reuses the existing
`"the value of '{0}' comes from the configuration provider '{1}'"` msgid; the
old `"the value of '{0}' comes from a configuration provider"` msgid stays as
the no-name fallback. `libs/cli/po/aclida_cli.pot` was regenerated because the
added source lines shift every `#:` reference for
`aclida-cli-commands-root_command.adb`; the diff is **63 lines of `#:`
references only**, with `0` changed `msgid` / `msgctxt` / `msgstr` lines. The
`--check` run is clean.

### Gate

| Step | Command | Result |
|---|---|---|
| 1a | `cd libs/cli && alr build` | success, 0 compiler messages (no warning/error) |
| 1b | `cd libs/cli && alr build --release` | success, 0 compiler messages |
| 2 | `gmake test` | exit 0; 6 suites, `Failed Assertions: 0`, `Unexpected Errors: 0` (cli 2062, docgen 311, style 182, reflow 87, layout 90, terminal 28) |
| 3 | `libs/cli/tests/scripts/run-all-backends.sh` | exit 0; all five `ok` (standard, wide_string, wide_wide_string, vss, uxstring), 2062 tests each, `Failed Assertions: 0`, `Unexpected Errors: 0` |
| 4 | `TERM=dumb tools/run_e2e.sh` | exit 0; 28 scenarios, all `ok`, no failure (goldens unchanged) |
| 5 | `gmake trace-check` | exit 0; `52 file(s): 0 error(s), 0 warning(s)` |
| 6 | `tools/i18n_extract/scripts/regen_pot.sh --check --no-build` | exit 0; `libs/cli/po/aclida_cli.pot is up to date` |
| 7 | `gmake format && git diff --exit-code` | clean (see commit note) |

### Commit

`fix(shell): name the provider in the validation-failure source note (W3-RG3)`

RG-RER-01 (re-review of `d9b28f4`): the rejection test's vacuous `Contains (Run.Stderr, "port")` is replaced by an assertion on the complete source-note fragment `the value of '--port' comes from the configuration provider '<P_Name>'`, so the note itself must name the argument and the provider.
