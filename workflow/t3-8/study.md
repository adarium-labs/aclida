# T3-8 study: the accessor states and the no-copy registry

- Status: study, docs only. No production code changed. Decisions recorded below; implementation is in the lots of § 8.
- Date: 2026-11-15. Base: `main` at `57f503c9`. Amended after review (see § H and § 9).
- Toolchain: Alire GNAT 15.2.1 (`gnat_native_15.2.1_4640d4b3`). KI-037 was measured on GNAT 15.1.2; the numbers below are re-measured.
- Build flags of the aclida crate: `-O3 -gnatn` (`libs/cli/config/aclida_cli_config.gpr`), default debug mode, `STRING_TYPE=vss`.
- Plan refs: `docs/plans/2026-10-31-track3-spark-prep.md` § T3-8, § T3-10; `docs/known-issues.md` KI-037, KI-047; `workflow/track2-review-campaign/plan.md:98` (FG-1); ADR-0015, ADR-0041.

## H. Human decisions (2026-11-15)

- **D1 (FG-1, handle):** per-occurrence state `Value_State = Absent | Bare | Empty | Given` on `Argument_Access`. It describes the raw occurrence that counts: the LAST occurrence under `Last_Wins`, the FIRST under `Repeatable` (same rule as `Get_Value`). `Bare` = an occurrence without a value token, whether or not implicit values are declared (so `Bare` is possible with `Is_Set = False` when no implicit value exists). `Is_Set` and `Get_Value` are unchanged. Delimiter-split values and multiple implicit values: the state describes the occurrence, not each value. No X3 `Required_Value` in this lot.
- **D2 (Context):** (i) superseded `Last_Wins` entries are removed from `Ctx.Options` so `Get_Option` and `Get_Option_Chain` see the last occurrence; (ii) `Option_Result` carries the same `Value_State`. Public behaviour change, accepted pre-release.
- **D3:** delete `AST.Get_Option_Value`; the 26 test call sites move to tree nodes or handles. No occurrence-index API.
- **D4 (KI-037 / T3-10):** option B2, targeted public queries (`Has_Root (Root)`, `Command_Count (Root)`, `Get_Command (Root, Id)` returning `Command`, existing `Is_Topic_Command`). The registry is never exposed. T3-10: `Root_Command.Internal` STAYS the private copy-out seam of the help builder, documented as the only internal path (not absorbed).
- **D5:** `Root.Get_Registry` is REMOVED (not deprecated). CHANGELOG note without `!` / `BREAKING` markers.
- **D6:** lot L6 is inside T3-8: test `Command_Registry` locals move to the heap or to the queries; then `run-all-backends.sh` and `run_e2e.sh` stop sourcing `stack_limit.sh`, proven with the default 8 MiB stack on the 5 backends. The script stays only for `prove.sh` if GNATprove still needs it (measured in § 3.6: partial, see there).
- **D7:** the 1.94 MB `Section_Group` `Swap` (`help-builder.adb:300,314`) is fixed INSIDE T3-8 (sort by index or on the heap; `.su` check).

Second amendment (2026-11-15), after the framework survey `workflow/t3-8/frameworks-presence.md` (commit `7035cdcd`, cited in § 10):

- **D8 (Q15):** under `Last_Wins`, `--opt a --opt` (bare, no implicit value) resets: `State = Bare`, `Is_Set = False`, `Get_Value = ""`.
- **D9 (Q16):** flags (`Flag_Access`) also expose `State`, restricted to `Given` / `Absent`.
- **D10 (Q13):** a bare occurrence without implicit value is visible in the context as `Found = True`, `Value = ""`, `State = Bare` (`Found ⇔ State /= Absent` for CLI occurrences), matching clap `contains_id`, picocli `hasMatchedOption`, click COMMANDLINE and commander `'cli'`. Callers test `State` to tell `Bare` from `Empty`.
- **D11 (Q14):** two orthogonal accessors, not one merged enum. `State` (`Absent | Bare | Empty | Given`) describes only the command-line occurrence. `Source` tells where the bound value came from; it follows the last occurrence under `Last_Wins` and is carried by `Option_Result` in the context (D2 ii).
  - **Adaptation, stated:** the code already has this axis: `Aclida.CLI.Value_Source.Value_Source = CLI | Environment | Configuration_Provider | Default | Unset`, read by `Get_Value_Source` (`aclida-cli-arguments.ads:687`). No new type or accessor is added. `Unset` is the existing name for "no value bound" (the decision's "None").
  - Flags: `Source` applies too. Flags are bound from the environment (`root_command.adb:6002-6024`, the comment "Flags fall through the same path").
  - Environment, provider and default values keep `State = Absent`.
  - `Found` for them keeps today's behaviour: they never reach `Ctx.Options` (`Mirror` is called only from the CLI binders at `root_command.adb:5233, 5298, 5332`), so `Found = False`. This does not contradict D10, which is stated for CLI occurrences. Whether `Option_Result` can carry their `Source` at all is open (Q19).

Third amendment (2026-11-15):

- **D12 (Q20):** a CLI occurrence, even bare without implicit value, blocks environment, provider and default fill. Result for bare-without-implicit: `State = Bare`, `Is_Set = False`, `Get_Value = ""`, `Source = CLI`. This is a behaviour change. Evidence (`existing/frameworks/`, via the survey): commander `command.js:1978-1998` (environment never overrides `'cli'`); clap `parser.rs:1524-1529` (the bare occurrence is registered with source `CommandLine`); click COMMANDLINE.
  - Which `Source` is right: `CLI`, not `Unset`. `Source` records the source that decided the precedence chain. D12 says the chain stops at a CLI occurrence, and the three fill guards only fill an entity whose source is `Unset` (`root_command.adb:5795-5803` provider, `5965-5974` option environment, `5456` standalone environment skips `CLI`). Keeping `Unset` would let environment fill the occurrence, which D12 rules out. The alternative, keeping `Unset` and making the guards also check `State`, was considered and rejected: it splits "what decided" from "what was bound" for no gain.
  - Two code doc sentences conflict with D12 and are amended in L3: the `Aclida.CLI.Value_Source` package comment ("stops at the first source that yields a value", `aclida-cli-value_source.ads:47`) and the `Unset` literal ("no value has been assigned yet"), which keeps its meaning only for entities with no CLI occurrence.
- **D13 (Q19):** option C plus a private record. The context stays command-line only: environment, provider and default values are never mirrored into `Ctx.Options`; they are read, with their `Source`, from the handle via `Get_Value_Source`. `Option_Result` becomes a PRIVATE type carrying `State`, `Source`, `Value` and a bound-value fact. Public expression functions (completed in the private part, § 4): `On_Command_Line (R) is (State (R) /= Absent)`, `Has_Bound_Value (R)`, `State (R)`, `Source (R)`, `Get_Value (R)` with `Pre => Has_Bound_Value (R)`. The stored `Found` component disappears: `On_Command_Line` is the `Found` of D10. No illegal combination is constructible, since the fields are private and a `Type_Invariant` rejects inconsistent states. `No_Option` stays a constant of the private type. Cross-review record: Terra and GLM (neuralwatt/glm-5.3) both ranked C first, A second; the two-stored-booleans idea (B) was rejected because it duplicates `State`; Gemini could not run (expired key). Level-aware visibility of env values is deferred to LEVEL-AWARE-CAPTURED-OPTIONS (ADR-0015).

Fourth amendment (2026-11-15), human answers to Q21 and to the positional gap:

- **D14 (Q21):** `Record_Occurrence` keeps its `Pre` (`Consistent_Occurrence`); it is not made total. The call from the non-SPARK `Mirror` shim is checked at run time under `-gnata` and is registered as a boundary in `docs/proof/boundaries.md` during L4 (entry per that file's format: ID, unit, status, why Off, contract shape, not claimed, evidence, owner ADR). L4 scope and gate carry it (§ 8).
- **D15:** positional arguments carry `State`: `Given` when supplied, `Empty` when supplied as `""` (an explicit empty argument), `Absent` when not supplied. `Bare` is impossible for a positional (it has no value-less form). A supplied positional is a command-line value, so its source is `CLI`, as the existing stamp already does (`root_command.adb:5084`). Majority practice: clap `value_source = CommandLine`, click `COMMANDLINE` (survey, § 10). For a positional that takes several values, `State` follows the first supplied value, the `Repeatable` rule of D1.

Fifth amendment (2026-11-15), human answers to the L3 review questions Q1–Q3:

- **D16 (Q1):** optional-value options may declare zero implicit values. This is a separate lot, L3b, after L3; the arity API is not changed in L3. Matrix rows 6–8 of § 8 L3 (bare without implicit value) move to L3b. The row-8 replacement (a bare occurrence with an implicit value blocks the default) stays in L3.
- **D17 (Q2):** a flag that is absent and has a declared default reports `State = Absent` and `Source = Default`, with no value bound (clap `SetTrue` default `false` with `DefaultValue`; click `DEFAULT`). A flag without declared default stays `Unset`. Interpretation, for the human to confirm: `New_Flag` always stores a `Default_Value` (`False` unless the caller passes `True`) and keeps no marker of whether it was declared, so every absent flag has a declared default and the `Unset` case does not arise for flags. Distinguishing the two would need a new declaration marker on `Flag` (an API change, not in L3). Implemented in `Apply_Defaults` (`root_command.adb`); row 14d and row 14f assert it; LLR `llr_4_handler_captured_arg_access.7` (ADR-0043 D17).
- **D18 (Q3):** accepted. A provider answer `Found` with no value leaves the source `Unset`, and the declared default applies. The binders already stamp only when a value is stored (L3); the behaviour is recorded in the CHANGELOG (`Changed`), `llr_20_shell.12` (ADR-0043 D18; that statement is provider precedence, not `llr_19_config`, which holds only `Aclida.Defaults`), and tested by row 3b. Note: a `Single` option with no value still reports the arity error of its source (`Validate_Source_Arity`), unchanged by L3, so row 3b uses a `Repeatable` option.
- **D19 (review P2):** the environment source is stamped as soon as one field of a delimiter-split value is stored, even when a later field fails; the run still reports the conversion error and the provider and default do not apply.

Derived consequences of D1–D2 (Q13 and Q15 are now decided by D10 and D8):

- `Found` (context) ⇔ `State /= Absent`. A bare occurrence with no implicit value binds no value, so the context records the occurrence with `Set_Present` and no value (`Found = True`, `Value = ""`, `State = Bare`).
- The state is set once per occurrence, at the occurrence's first node (`Is_Continuation = False`), from that node: no value token → `Bare`; token `""` → `Empty`; otherwise `Given`. Continuation nodes and delimiter-split fields never change it. Under `Repeatable` only the first occurrence sets it (`Occ_Count = 1`); under `Last_Wins` the reset at the new occurrence sets it again; under `Single` the rejected repeat changes nothing.

## 0. Summary

1. **FG-1 is real, but the defect sits in two places.** `Get_Option_Value` lives in `Aclida.CLI.Parsing.AST` (not in the arguments package). It has no production caller; its only callers are 26 test call sites. It returns `""` for absent, empty and bare, and it returns the first occurrence whatever the policy. The production path is the typed handles, where the bare case is bound as the declared implicit value. The public `Context.Get_Option` returns the first occurrence even under `Last_Wins`, so it disagrees with the handle. The data already carries the three states (`Parsed_Option.Has_Value`, `Values`), so no parser change is needed.
2. **KI-037 is fixed on the help path; the registry is still copied for the test suite and for `Get_Registry` callers.** The `Root_Command.Internal` seam brought the help builder frame from 9,108,448 B to 38,592 B. The largest frame on an executed path in `libs/cli` is now the **1.94 MB `Section_Group` `Swap`** (`help-builder.adb:300,314`, in `help.su`); the next is 0.89 MB (`Fire_Error_Hooks`). Both are below 8 MiB, but the Swap is in scope for T3-8 (D7). The 47 sampled example runs under an 8 MiB stack succeed, but they do not cover every shipped path. The public `Get_Registry` has zero production callers; its 6 call sites (4 test files) are tests. A caller that passes the result straight into an argument gets a 9,000,016 B temporary (measured with a spike).
3. **Decision (a) (D1–D3, D8–D13):** a CLI occurrence, bare included, blocks the lower sources (D12); the context result is a private type with `On_Command_Line`, `Has_Bound_Value`, `State`, `Source`, `Get_Value` (D13; the context stays command-line only); `Value_State = Absent | Bare | Empty | Given` on the captured handle, for command-line occurrences (`Flag_Access` too, as `Given | Absent`), set once per occurrence by the binder (last under `Last_Wins`, first under `Repeatable`). `Source` is the existing `Value_Source` axis (CLI, Environment, Configuration_Provider, Default, Unset), made occurrence-exact in L3. `State` is tied to `Get_Value_Source`, not to `Is_Set`: env, provider and default values are bound with `State = Absent` (§ 4). The context entry and `Option_Result` carry the same state and `Last_Wins` superseded entries are removed (D2). `AST.Get_Option_Value` is deleted; its 26 test call sites move to tree nodes or handles (D3). X3 is not the presence type; no `Required_Value` in this lot.
4. **Decision (b) (D4–D5):** targeted public queries `Has_Root (Root)`, `Command_Count (Root)`, `Get_Command (Root, Id)`, and the existing `Is_Topic_Command`; `Get_Registry` removed; `Root_Command.Internal` kept as the private copy-out seam of the help builder (documented as the only internal path). The registry is never exposed.
5. Acceptance: "`tools/stack_limit.sh` no longer needed for the shipped examples" is **met by measurement** (3.3). "No 8.9 MB by-value return in the public API" becomes true with D5. "`stack_limit.sh` no longer sourced by the test scripts" is lot L6 (D6), not yet done.

## 1. Inventory

Method: exhaustive text search (`grep`) over `libs/`, `tools/`, `docs/`, `requirements/`, `.opencode/`, excluding `bin/`, `obj/`, `lib/`. Serena `find_referencing_symbols` returned `{}` for both `Get_Registry` and `AST.Get_Option_Value`, although `find_symbol` resolves them (`root_command.ads:268`); Serena's reference index is therefore not usable for this inventory.

### 1.1 `Get_Option_Value` (parse tree accessor) and its siblings

| file:line | kind | what it does with the value |
|---|---|---|
| `libs/cli/src/aclida-cli-parsing-ast.ads:501` | src (decl) | declaration, no contract |
| `libs/cli/src/aclida-cli-parsing-ast.adb:165-177` | src (body) | first `Node_Option` with the name, else `""` |
| `libs/cli/tests/src/aclida_cli_parsing_parser_tests.adb`: 208, 274, 285, 288, 309, 403, 450, 567, 589, 613, 616, 642, 645, 745, 774, 777, 823, 1195, 1511 (19 call sites; test `Test_Get_Option_Value_Query` at 768-779) | test | assert on the value |
| `libs/cli/tests/src/aclida_posix_compliance_tests.adb`: 220, 240, 251, 511, 520 | test | assert on the value |
| `libs/cli/tests/src/aclida_unknown_parameter_tests.adb`: 222, 305 | test | assert on the value |
| `libs/cli/tests/src/aclida_cli_parsing_parser_tests.ads:169,170`, `aclida_execution_tests.ads:25`, `aclida_execution_context_narrow_tests.ads:16,36` | test (spec) | test declarations / names |
| `libs/cli/examples/env_mapping/README.md:124` | doc | prose names `Get_Option_Values`, which **does not exist** in `libs/cli/src` (doc drift) |
| `docs/tech-specs/validation-callback-arg-ref.md:101,111,368`; `execution-context-narrow.md:55,145,409`; `conflict-resolution-strategy.md:347`; `docs/adr/0018-string-type-for-user-value-getters.md:86`; `docs/requirements/02-functional/cli/validation-callback-arg-ref.sdoc:165`; `docs/plans/2026-10-31-track3-spark-prep.md:628` | doc / req | mentions, no code |

Production callers (`libs/cli/src`, `examples`, other libs, `tools`): **none.**

Sibling accessors:

- `Has_Option` / `Has_Flag` (parse tree): production use at `aclida-cli-commands-root_command.adb:7555-7562` (built-in help/version detection); tests: `posix_compliance` 11 lines, `parser_tests` 31, `unknown_parameter` 2. Presence only, so no state conflation. Kept (D3 deletes only `Get_Option_Value`).
- `Get_Option_Values`: no symbol exists (only the README prose above).
- Context accessors (`Aclida.CLI.Context`): `Get_Option (Ctx, Name, Strategy)`, `Get_Local_Option`, `Get_Parent_Option`, `Get_Root_Option`, `Get_Option_Chain` (`aclida-cli-context.ads:458-493`). Production callers in `src`: none. Examples: none (their headers state "no `Ctx.Get_Option` calls"). Test lines per file: `execution_context_narrow_tests.adb` 44, `conflict_resolution_tests.adb` 33, `command_options_tests.adb` 9, `execution_tests.adb` 8, `occurrence_test_support.adb` 3, `integration_tests.adb` 1, plus the `.ads` specs (2 + 9 + 9 + 2). Guide: `docs/guide/reference/api-command.md:368-370`.
- Handle accessors (production path): `Get_Value (Argument_Access)`, `Get_Values`, `Is_Set` (`aclida-cli-arguments.ads:1254, 1261, 1493, 1575`), `Implicit_Count` (`:1082`), `Has_Value` on the constrained families.

### 1.2 `Get_Registry`, `Root_Command.Internal`, `Command_Registry` by value

| file:line | kind | what it does with the value |
|---|---|---|
| `libs/cli/src/aclida-cli-commands-root_command.ads:269` and `.adb:1398-1401` | src | the public function, returns `Command_Registry` by value (removed by D5) |
| `libs/cli/src/aclida-cli-commands-root_command.ads:271-274` | src doc | says "a Get_Registry copy (about 9 MB under vss) … overflows (KI-037)" |
| `libs/cli/tests/src/aclida_root_command_tests.adb:140, 908, 933` (139 is a comment) | test | `Has_Root (Root.Get_Registry (R))`, `Get_Command (Root.Get_Registry (R), …)` |
| `libs/cli/tests/src/aclida_help_topic_tests.adb:336` | test | `Get_Command (Root.Get_Registry (R), …)` (argument temp) |
| `libs/cli/tests/src/aclida_run_reset_tests.adb:756` | test | `Regist : constant Command_Registry := Root.Get_Registry (App)` |
| `libs/cli/tests/src/aclida_command_serialization_tests.adb:1713` | test | `Regist := Root.Get_Registry (R)` |
| `libs/cli/src/aclida-cli-commands-root_command-internal.ads:50`, `.adb:13-19` | src | `Copy_Registry (Root; Registry : out Command_Registry)`, `Root.Registry` assigned in place; kept (D4) |
| `libs/cli/src/aclida-cli-help-builder.adb:23, 1571-1578` | src | `Internal.Copy_Registry (Root_Cmd, Copies.Registry)`, then `Cmd.Get_Command (Copies.Registry, Id)` |
| `libs/cli/src/aclida-cli-commands-root_command.adb:9202` (`Handle_Dump_Registry`) | src | reads `Current_Root.Registry` in place (no copy) |
| `libs/cli/src/aclida-cli-commands-root_command.adb:1403` (`Is_Topic_Command`) | src | reads in place (frame 35,600 B) |
| `libs/cli/src/aclida-cli-command.adb:355` and `.ads:556` | src | `Create_Registry` returns by value (small in practice: empty vector) |
| `libs/cli/tests/src/**` | test | 125 declarations of `Command_Registry` locals in 15 files; 92 `Create_Registry` lines |
| `libs/cli/examples/**` | examples | none |
| `tools/`, `libs/common`, `libs/style`, `libs/reflow`, `libs/aclida_terminal`, `libs/docgen` | other | none |
| `docs/adr/0013-root-command-entry-point.md:145` | ADR | sample code `Registry : Command_Registry := Get_Registry (Root);` |
| `docs/tech-specs/help-extension-contract-v2.md:613`; `workflow/help-extension-contract-v2/notes.md:241-245`; `workflow/track2-review-campaign/HANDOFF.md:554-557`; `docs/known-issues.md:14, 364-424`; `docs/improvement-backlog.md:1561, 1571`; `STATUS.md:21`; `CHANGELOG.md:261`; `.opencode/ada-lessons-learned.md:234`; `tools/toolchain.expected:30` | doc | history and rule text |

Stale statement to fix: `docs/known-issues.md:424` says `Get_Registry` "has exactly one production call site (the help builder)". The help builder now calls `Copy_Registry`, so the production count is **zero**.

Tool references: `tools/stack_limit.sh` is sourced by `tools/prove.sh:588` (tolerant `aclida_warn_stack`), `tools/run_e2e.sh:50` (strict), `libs/cli/tests/scripts/run-all-backends.sh:44` (strict). No `.github/` workflow references it.

### 1.3 How the parse tree stores occurrences (can it tell bare from empty?)

Yes, the data already carries it, and the accessor ignores it:

- `Parsed_Option.Has_Value` (`aclida-cli-parsing-ast.ads:121-128`): "True if a value token was present, even an empty one (FUNC-PARSE-030); False only for the bare occurrence of an optional-value option (FUNC-PARSE-029)".
- `Make_Option` sets `Has_Value => True` (`aclida-cli-parsing-ast.adb:31`). `Make_Option_No_Value` sets `Value => Empty_String`, `Has_Value => False` (`aclida-cli-parsing-ast.adb:48-53`).
- `Is_Continuation` marks values 2..n of one occurrence (`ast.ads:114-131`), so occurrence boundaries are recoverable.

## 2. Current semantics as implemented

### 2.1 The four states

| state | `AST.Get_Option_Value` (`ast.adb:165-177`) | `Context.Get_Option` (`context.adb:112-126`, `To_Option_Result` 96-107) | Handle (`Argument_Access`, `arguments.adb:294-298, 661-672`) |
|---|---|---|---|
| absent | `""` | `Found => False` (`No_Option`, `context.ads:419`) | `Is_Set = False`, `Get_Value = ""` |
| empty `--opt=` / `--opt ""` | `""` (Has_Value True) | `Found => True`, `Value => ""` (`Mirror` appends `""`, `root_command.adb:5137-5142`, `5412-5417`) | `Is_Set = True` (one empty value), `Get_Value = ""` |
| bare `--opt` (optional-value option) | `""` (Has_Value False) | `Found => True` with the first declared implicit value; **no** `Found` if no implicit value is declared (nothing is bound, `Bind_Implicit_Values` 5271-5278) | `Is_Set = True`, `Get_Value = implicit value`; the handle cannot tell it from `--opt=<implicit>`. With no implicit value: `Is_Set = False` |
| repeated `--opt a --opt b` | first node's first value (`a`): first occurrence, regardless of policy | depends on policy (see 2.2) | Single: second not bound (`root_command.adb:5353-5363`). Repeatable: `Get_Value = a`, `Get_Values = [a,b]`. Last_Wins: `Get_Value = b` (handle reset at `5365-5392`) |

Result: the AST accessor maps **absent, empty and bare to the same `""`**. Under `Last_Wins` the handle returns the last occurrence, the AST accessor the first, and the context mirror the first (see 2.2).

### 2.2 Context mirror and `Last_Wins`

- `Sync_AST_To_Handles` (`root_command.adb:4927`, loop 5307-5431) binds each value to the handle and calls `Mirror` (`5119-5143`) through `Bind_One_Value` (`5148-5240`, `Mirror` at `5233`). Every bound value appends one `Extended_Option` to `Ctx.Options`. Under `Last_Wins` the handle is reset (`Args.Reset`, `5392`) but `Ctx.Options` is **not** trimmed, so both occurrences stay.
- `Find_Option_At_Level` returns the first match (`context.adb:112-126`), so `Get_Option` returns the **first** occurrence under `Last_Wins`.
- `Get_Option_Chain` (`context.adb:282-`) walks every entry, so it returns **superseded** `Last_Wins` values too. The narrower `Options.Get_Option_Chain` (`aclida-cli-command-options.adb:498-517`) copies only the first matching entry.
- `Get_Option (Options package)` = local lookup only (`options.adb:468-477`, "For now, just check local options").
- No test pins the context-level result under `Last_Wins` (grep of `Last_Wins` in `tests/src`: no assertion on `Get_Option`). The behaviour above is from reading the code; the first test that exercises it would confirm it. I did not execute it.

### 2.3 Contracts and proof status

- `AST.Get_Option_Value`, `Has_Option`, `Has_Flag`: no `Pre` / `Post` (`ast.ads:498-504`). Unit is `SPARK_Mode` On. `tools/proof_baseline/cli.txt` has **no** entries for `aclida-cli-parsing-ast.*`. This is baseline evidence, not a fresh GNATprove run of `cli`.
- `Context.Get_Option`, `Get_Local_Option`, `Get_Option_Chain`: no contract on the function; `Get_Value (Option_Result)` has `Pre => Has_Value`. Context units are `SPARK_Mode` On; no baseline entries for `aclida-cli-context.*`.
- `Argument`/`Option`/`Flag` handle accessors: no `SPARK_Mode` (not in SPARK).
- `root_command.ads/.adb`: no `SPARK_Mode` (out of SPARK). `aclida-cli-help-builder.adb`: `SPARK_Mode => Off`. `aclida-cli-command-options.adb` has 6 baseline entries (unrelated to the accessors).
- `Command_Registry`: `aclida-cli-command.ads:550-553` (`Command_Vector (Max_Commands)` + `Root_Id`), `Max_Commands = 256`, `Max_Option_Defs = 100`.

## 3. Stack measurement (vss, GNAT 15.2.1)

### 3.1 Method

- Temporary `-fstack-usage` added to the `Compiler` package of `libs/cli/aclida_cli.gpr` and of the 26 `libs/cli/examples/*/*.gpr` (sed restricted to the `package Compiler` range, so the Binder is untouched). **Reverted with `git checkout`** afterwards; `git status` is clean (only ignored `obj/`, `lib/`, `bin/`, `config/` remain, as build output).
- `STRING_TYPE=vss alr -n build` in `libs/cli` (56 s) and in each example (26 builds, all RC=0).
- Sibling leak check: `grep -rl fstack-usage --include=*.ali` over the six sibling dirs returns nothing. Sibling objects were built with their normal flags (not recompiled with extra flags).
- Sibling working trees were **already dirty before this study** (checked before any build): `anystring` 1 file, `umwi` 4, `vss_text` 1. Not caused here; untouched.

### 3.2 Frames over 1 MiB in `libs/cli` (94 `.su` files)

| bytes | frame | status |
|---|---|---|
| 9,105,536 | `a-coinho.adb:339` `Read` (Indefinite_Holders instance, `aclida-cli-command-serialization.adb`) | qualifier `dynamic,bounded`; the instance is of `Command_Registry` (`serialization.ads:402`); KI-037 says never called |
| 9,105,456 | `a-coinho.adb:323` `Put_Image` (same instance) | never called (KI-037); not on an executed path |
| 1,937,184 | `spark-containers-formal-vectors.adb:1195` `REVERSE_ELEMENTS` (in `aclida-cli-help.adb`) | `Section_Group` vector instance; reached only through `Swap` / sort |
| 1,937,168 | `spark-containers-formal-vectors.adb:1259` `SWAP` (in `aclida-cli-help.adb`) | **executed**: `Group_Vectors.Swap` in `aclida-cli-help-builder.adb:300, 314` (sort of `Section_Group`, large element). In scope for T3-8 (D7) |

Notable below 1 MiB, on the run path: `Fire_Error_Hooks` 888,608 B (`root_command.adb:6663`); `Classify_Levels` 795,920 B (`:3635`); `Run_Core.Constprop` 772,816 B (`:6615`); `Process_Early_Exit` 446,208 B (`:3731`).

Help path: `Build_Help_Document_With_Capabilities` = **38,592 B** (`help-builder.adb:1534`), down from **9,108,448 B** (KI-037). The `Copy_Registry` seam is effective.

### 3.3 Shipped examples (own units, `.su`) and runtime

- Largest own-unit frame per example: `git_like_app` 431,456 B; `showcase_app` 366,816 B; `doc_producer_demo` 288,864 B; `package_manager_app` 215,920 B; all others ≤ 144 KB; `flags_demo` 944 B. **No example has a frame over 1 MiB on its own units.**
- Runtime: `ulimit -S -s 8192` in a subshell, `timeout 60`, `tools/stack_limit.sh` **not** sourced. 47 invocations (each example's `--help` and a typical argv from its header; `--help` only where it exists):

| result | count | note |
|---|---|---|
| overflow / `STORAGE_ERROR` | **0** | |
| rc=0 | 45 | |
| rc=1 | 1 | `prerequisites_example publish` → "you must log in first" (by design) |
| rc=2 | 1 | `relationships_demo --verbose --quiet` → mutually exclusive (by design) |

`help_styles_demo_main` first ran with a wrong directory in my runner; it was re-run and passes.

### 3.4 Spike: how GNAT passes a 9 MB record (`/tmp`, not committed)

Record of 9,000,000 characters, library-level object, `-O3 -gnatn` (the aclida flags), GNAT 15.2.1 only:

| shape | frame |
|---|---|
| `procedure Use_In (X : Big)` (mode `in`) | 8 B (by reference) |
| `Use_Out (X : out Big)`, `Use_In_Out` | 8 B (by reference) |
| `Caller_Ref` (passes a library object) | 8 B |
| `Caller_Temp`: `Use_In (Get_Copy)` where `Get_Copy` is a non-inlined function returning `Big` | **9,000,016 B**: the function result becomes a temporary in the caller's frame |
| `Caller_Object`: `Local : constant Big := Get_Copy;` then `Use_In (Local)` | 8 B (not in the frame; placement not verified) |

At `-O0` the same pattern also shows `Make` with a 9 MB frame. Conclusion: GNAT (this version, these flags) passes `in`-mode records by reference, and the 9 MB cost comes from **a function result used directly as an argument**, which is the `Get_Registry (Root)` pattern in the six test call sites. **By-reference passing is a GNAT implementation choice, not a language guarantee** (Ada leaves the mechanism to the implementation for non-limited types). Decisions that depend on it must be gated by the `.su` check, not argued from the language.

### 3.5 Limits of this measurement

- Static `.su` numbers are per function, not per call path; the 1 MiB list is not a worst-case stack bound.
- **The 47 sampled runs do not cover every shipped path.** They are `--help` and one typical argv per example. A passing sample does not prove every command, error path or nested help under 8 MiB.
- Test binaries (`libs/cli/tests`) were **not** built; their registry locals and `Get_Registry` callers are not measured, only inferred from the spike.
- GNAT 15.2.1 here; KI-037 was on 15.1.2.

### 3.6 GNATprove under 8 MiB (D6 input, partial)

- `ulimit -S -s 8192` in a subshell, then `alr exec -- gnatprove -P aclida_common.gpr --no-subprojects -j1 --mode=prove` in `libs/common` (standard backend). Completed; the log ends with the summary, with no stack, storage or segmentation error (`/tmp/t3-8-measure/prove-common-8mib.log`). Only ordinary `medium` unproved checks.
- Not measured: `libs/cli`, the largest crate and the one the `prove.sh` comment is about (`prove.sh:582-585`). The run was direct GNATprove, not `prove.sh`, because `prove.sh` sources the helper and would raise the limit itself.
- Consequence for D6: `prove.sh` keeps its `source` of `stack_limit.sh` until L6 runs `gnatprove -P aclida_cli.gpr --no-subprojects` under `ulimit -S -s 8192` and passes. If it passes, the source goes; if not, the helper stays for `prove.sh` only.

## 4. Options for (a): accessor states and occurrence policy

Common constraints: `String_Type` only (never `String` / `Unbounded_String`); captured `Argument_Access` / `Flag_Access` handles, no name or index lookup for new public accessors (ADR-0015, FUNC-ECN-010); the `check_execution_context.sh` negative probe requires the name-only `Get_Option (Ctx, Name)` to stay rejected.

### A1: value state on the captured handle (decided, D1)

```ada
type Value_State is (Absent, Bare, Empty, Given);   --  command-line occurrence only (D1, D11)

function State (Argument_Instance : Argument_Access) return Value_State
  with Post =>
    --  a command-line occurrence stamps CLI (D12); nothing else sets State
    (if State'Result /= Absent
     then Get_Value_Source (Argument_Instance) = Aclida.CLI.Value_Source.CLI)
    --  a bound CLI value implies a counted occurrence
    and then (if Is_Set (Argument_Instance)
              and then Get_Value_Source (Argument_Instance) = Aclida.CLI.Value_Source.CLI
              then State'Result /= Absent)
    --  an absent occurrence with a bound value is a lower source (D11)
    and then (if State'Result = Absent and then Is_Set (Argument_Instance)
              then Get_Value_Source (Argument_Instance) in
                     Aclida.CLI.Value_Source.Environment
                   | Aclida.CLI.Value_Source.Configuration_Provider
                   | Aclida.CLI.Value_Source.Default);

function State (Flag_Instance : Flag_Access) return Value_State
  with Post => State'Result in Absent | Given;      --  D9

--  Absent: no counted occurrence.
--  Bare:   the occurrence had no value token (bound from the implicit values,
--          if any; with no implicit value nothing is bound and Is_Set = False).
--  Empty:  the occurrence's value token is "".
--  Given:  the occurrence's value token is non-empty (a flag: present, either
--          spelling --flag or --no-flag).
--  Which occurrence: the last under Last_Wins, the first under Repeatable.
--  Positional argument (D15): Given when supplied, Empty when supplied as "", Absent when not supplied;
--  Bare is impossible. A supplied positional stamps Source = CLI, so the posts above hold for it unchanged
--  (State /= Absent => CLI; Is_Set and CLI => State /= Absent).

--  Source: no new function. Get_Value_Source (aclida-cli-arguments.ads:687)
--  returns Aclida.CLI.Value_Source.Value_Source: CLI | Environment |
--  Configuration_Provider | Default | Unset (Unset = no CLI occurrence and no
--  lower source bound it). Proposed posts, enforced in L3 (D12):
--    Is_Set (A)                          => Get_Value_Source (A) /= Unset
--    Get_Value_Source (A) = Unset        => not Is_Set (A)
--  The converse of the second does not hold: a bare occurrence with no implicit
--  value has Source = CLI and Is_Set = False.

--  Context result (D13), private type; the context is SPARK_Mode On:
type Option_Result is private;
No_Option : constant Option_Result;
function State (R : Option_Result) return Value_State;
function On_Command_Line (R : Option_Result) return Boolean is (State (R) /= Absent);
function Has_Bound_Value (R : Option_Result) return Boolean;
function Source (R : Option_Result) return Aclida.CLI.Value_Source.Value_Source;
function Get_Value (R : Option_Result) return String_Type
  with Pre => Has_Bound_Value (R);
```

The contract ties `State` to `Get_Value_Source`, not to `Is_Set` (review round 2, P1). Three facts hold; `Is_Set` is not used on the Absent side:

- `State /= Absent` ⇒ `Get_Value_Source = CLI` (D12: every counted CLI occurrence stamps `CLI`, bare included).
- `Is_Set` and `Get_Value_Source = CLI` ⇒ `State /= Absent` (a CLI-sourced value comes from a counted occurrence).
- `State = Absent` and `Is_Set` ⇒ `Get_Value_Source` is `Environment`, `Configuration_Provider` or `Default` (D11). The default binder adds its value with `Add_Value_From_String` (`root_command.adb:6060`), so `Is_Set = True` with `State = Absent` is a real, expected case.

Also: `Is_Set` ⇒ `Get_Value_Source /= Unset`, and `Get_Value_Source = Unset` ⇒ `not Is_Set` (§ 4 Source comment). The literals are `Aclida.CLI.Value_Source.{CLI, Environment, Configuration_Provider, Default, Unset}` (`aclida-cli-value_source.ads:56-61`).

A bare occurrence with no implicit value (`State = Bare`, `Get_Value_Source = CLI`, `Is_Set = False`) shows only that `State /= Absent` does not imply `Is_Set`. It is not a counterexample to the second fact: that fact starts from `Is_Set`, and this occurrence is not set.

Maintenance (the state is per occurrence, never per value):

- Storage: a field `Occurrence : Value_State := Absent` on `Argument` (`arguments.ads:1486-1489`), reset to `Absent` by `Reset`.
- Set in `Sync_AST_To_Handles` (`root_command.adb:5307-5431`) at the occurrence start branch (`Node_Option`/`Node_Flag` with `Is_Continuation = False`, `5323-5421`), once, from that node: `not Has_Value` → `Bare`; `Value = ""` → `Empty`; else `Given`.
- Continuation nodes (`Is_Continuation = True`, values 2..n) and delimiter-split fields (`Bind_Option_Value`, `5246-5264`) never change it.
- `Repeatable`: set only when `Occ_Count (Target) = 1` (`5348-5351`). Later occurrences bind values but do not overwrite it.
- `Last_Wins`: `Args.Reset` (`5392`) then set at the new occurrence. The last occurrence wins even when it is bare with no implicit value: the reset also clears the earlier values, so `Is_Set = False` and `State = Bare`.
- `Single`: the rejected repeat (`Bind_It = False`, `5353-5363`) changes nothing.

- Positionals (D15): set where the positional value is bound and the `CLI` stamp is applied (`root_command.adb:~5084`): `Value = ""` → `Empty`, otherwise `Given`; a positional that is not supplied keeps `Absent`. Never `Bare`.
- Migration: additive. No existing call site changes. The field is set in the occurrence branch and in `Reset`.
- SPARK: `arguments.ads` is not in SPARK, so no proof burden; the enum is trivially SPARK-friendly.
- Test that separates the states (L3): `prog` (Absent); `prog --opt=` (Empty); `prog --opt` with an implicit value (Bare, `Is_Set`); `prog --opt` with no implicit value (Bare, not `Is_Set`); `prog --opt v` (Given); `Last_Wins`: `--opt a --opt=` → Empty; `Last_Wins`: `--opt a --opt` (no implicit) → Bare, not `Is_Set`, `Get_Value = ""` (D8); `Repeatable`: `--opt= --opt v` → Empty (first wins); `Repeatable` with a continuation value (`--opt a b`) → Given (one occurrence).
- Flags (L3, D9): `--flag` → Given; `--no-flag` → Given; absent → Absent.
- The full State × Source matrix is in § 8, L3.

### A1b: Source (D11), the existing axis

- Occurrence rule (D12): at each counted CLI occurrence start the source is set to `CLI`, whether or not a value is stored (a bare occurrence with no implicit value included). The stamp moves from `Bind_One_Value` (`root_command.adb:5225-5229`) to the occurrence-start branch (`5323-5421`), so there is one site; `Bind_Flag` (`5297`) and the positional stamp (`5084`) are already `CLI`.
- `Last_Wins` (D8): the reset clears the value and the source (`Args.Reset`, `arguments.adb:309-312`, flag `617-622`), and the new occurrence then stamps `CLI`. Today the source is not reset, so `--opt a --opt` keeps `CLI` from the first occurrence (fixed in L3; with D12 the result is `CLI` again, for the right reason).
- Environment, provider and default binders stamp their source only when a value is stored. Today the environment failure branches stamp `Environment` even when the conversion failed (`root_command.adb:5482, 5514, 5525`); fixed in L3.
- Precedence (D12): CLI occurrence > Environment > Configuration_Provider > Default. The guards already implement it: the standalone environment binder skips a `CLI` entity (`5456`); the provider phase (`5795-5803`) and the option-environment phase (`5965-5974`) act only on `Unset`; `Apply_Defaults` (`6046-6104`, stamp at `6102`) acts only on `Unset`. A bare occurrence stamps `CLI`, so these guards already stop there.

### A2: X3 "require a value" (parked, not in any lot; D1)

```ada
function Required_Value (Argument_Instance : Argument_Access) return Option_Value_Result;
--  Aclida.Results instance (the Parse_Results pattern, types.ads:86-100).
--  Failure: no value bound. A bare occurrence with no implicit value fails;
--  a bare occurrence with an implicit value succeeds with that value.
```

Not built in this round (D1). Recorded because the earlier draft said every bare occurrence fails, which is wrong. It would add a failure for absence only if a caller asks for a required value.

### A3: occurrence-index API (rejected, D3)

Not built. D3 deletes `AST.Get_Option_Value` and moves its 26 test call sites to tree nodes or handles. No occurrence-index API. The earlier AoRTE concern about `Pre`-based indexing is moot for the same reason: there is no new indexed API.

### Context-level fix (decided, D2)

- (i) On a `Last_Wins` replacement, remove the superseded `Ctx.Options` entries of that declaration (`Bind_One_Value`, `root_command.adb:5365-5392`). `Get_Option` and `Get_Option_Chain` then see the last occurrence. Public behaviour change, accepted.
- (ii) `Option_Result` (`context.ads:414-417`, `Found`, `Value`) gains `State : Value_State`. Each `Ctx.Options` entry carries its occurrence state (set on the occurrence's first entry; a bare occurrence with no value is recorded with `Set_Present` only). `On_Command_Line` (the `Found` of D10) ⇔ `State /= Absent`.
- (iii) D11 and D13: `Option_Result` also carries `Source`. Under D12 every context entry is a CLI occurrence, so its `Source` is always `CLI`. The function is kept because D13 asks for it and it keeps the result uniform for the deferred level-aware work (ADR-0015). Environment, provider and default values have no context entry and are read from the handle (Q19, resolved by D13).

### Option_Result: private type (D13), SPARK and tests

Replacing the stored `Found` with a private type. The public surface is expression functions and one constant; the representation is in the private part.

```ada
--  Visible part (package Aclida.CLI.Context, SPARK_Mode On), declared before the
--  expression functions that use them:
type Option_Result is private;
No_Option : constant Option_Result;
function State (R : Option_Result) return Value_State;
function On_Command_Line (R : Option_Result) return Boolean is (State (R) /= Absent);
function Has_Bound_Value (R : Option_Result) return Boolean;
function Source (R : Option_Result) return Aclida.CLI.Value_Source.Value_Source;
function Get_Value (R : Option_Result) return String_Type
  with Pre => Has_Bound_Value (R);

private
type Option_Result is record
   Occ_State  : Value_State := Absent;
   Origin     : Aclida.CLI.Value_Source.Value_Source := Aclida.CLI.Value_Source.Unset;
   Value_Text : String_Type := Empty_String;
   Bound      : Boolean := False;
end record
with Type_Invariant =>
  --  Absent: the entry does not exist; nothing bound, nothing said
  (if Occ_State = Absent
   then not Bound and then Length (Value_Text) = 0 and then Origin = Aclida.CLI.Value_Source.Unset)
  --  every counted CLI occurrence is sourced from the command line (D12, D13)
  and then (if Occ_State /= Absent then Origin = Aclida.CLI.Value_Source.CLI)
  --  Empty and Given always have a mirrored value (a value token was present)
  and then (if Occ_State in Empty | Given then Bound)
  --  an Empty occurrence mirrors the empty token
  and then (if Occ_State = Empty then Length (Value_Text) = 0)
  --  no bound value, no text
  and then (if not Bound then Length (Value_Text) = 0);
--  Length, not "= Empty_String": the clauses then do not depend on how each STRING_TYPE backend defines
--  String_Type equality.
--  Bare: deliberately NO clause on Bound. The entry knows only whether a value
--  was mirrored; Bound = True for Bare means the implicit values were bound
--  (Bind_Implicit_Values, root_command.adb:5271-5278), which the type cannot see.
--  The claim is narrowed to that.

function State (R : Option_Result) return Value_State is (R.Occ_State);
function Has_Bound_Value (R : Option_Result) return Boolean is (R.Bound);
function Source (R : Option_Result) return Aclida.CLI.Value_Source.Value_Source is (R.Origin);
function Get_Value (R : Option_Result) return String_Type is (R.Value_Text);

No_Option : constant Option_Result := (others => <>);
```

- **Proof scheme (review round 3, P1).** The round-2 scheme did not hold and is replaced. Why it failed, then the scheme, the exact declarations, every construction and mutation site, and the spike that checked it.

  **Why the round-2 scheme failed.**
  1. A postcondition of `Record_Occurrence` is a fact about one call. `To_Option_Result` runs later, on `Extended_Option_Vectors.Element (Ctx.Options, I)`, an arbitrary `Extended_Option`. GNATprove has no rule that carries the postcondition of an earlier call to an element read later: the formal-vector contracts relate `Element` only to the container model. `Execution_Context` is a public record (`context.ads:282`, no private part), so any code can append to `Ctx.Options`, and `Extended_Option` is a public record any code can build.
  2. It did not cover `Empty ⇒ Value_Text = ""` (clause 4).
  3. Its postconditions contradicted each other: `(Value_Count >= 1) = Has_Value` against `State in Empty | Given` when called with `Has_Value = False`, because the precondition excluded only `Absent`.
  4. Found while redoing it: `Mirror` records one entry per bound value (a continuation value, a later delimiter field, a later implicit value), each under the occurrence's state. A later entry of an `Empty` occurrence can have non-empty text, so "`Empty ⇒` empty text" cannot hold for every entry.

  **Scheme: the facts are carried by the type of the stored entry, so every element of the container satisfies them by type and no fact about the vector contents is ever proved.** Three declarations, in two SPARK units:

  ```ada
  --  New leaf unit Aclida.CLI.Value_State (SPARK_Mode On, the shape of Aclida.CLI.Value_Source):
  type Value_State is (Absent, Bare, Empty, Given);

  --  aclida-cli-command-options.ads (SPARK_Mode On, existing). Extended_Option gains two runtime
  --  fields; the defaults leave every option definition unchanged:
  --    Occurrence      : Value_State := Absent;   --  state of the occurrence the entry belongs to
  --    Is_Continuation : Boolean := False;        --  not the first entry of its occurrence
  --  (a value 2..n, a later delimiter field, a later implicit value)

  function First_Text (O : Extended_Option) return String_Type            --  total, no Pre
  is (if Value_Count (O) >= 1 then Get_Value_At (O, 1) else Empty_String);

  function Is_Recorded (O : Extended_Option) return Boolean is
    (O.Is_Present
     and then O.Occurrence /= Absent                    --  every context entry is a counted occurrence (D10)
     and then (if Is_Flag (O)
               then O.Occurrence = Given and then Value_Count (O) = 0 and then not O.Is_Continuation   --  D9
               else
                 (if O.Is_Continuation then Value_Count (O) >= 1)
                 and then (if O.Occurrence = Empty
                           then Value_Count (O) >= 1
                                and then (O.Is_Continuation or else Length (First_Text (O)) = 0)
                           elsif O.Occurrence = Given
                           then Value_Count (O) >= 1)));  --  Bare: no clause (entry cannot see implicit values)

  --  The element type of the context vector: the predicate is checked wherever a value converts to it.
  subtype Recorded_Option is Extended_Option with Dynamic_Predicate => Is_Recorded (Recorded_Option);

  package Recorded_Option_Vectors is new SPARK.Containers.Formal.Vectors
    (Index_Type => Positive, Element_Type => Recorded_Option, "=" => Recorded_Options_Equal);
  subtype Recorded_Option_Vector is Recorded_Option_Vectors.Vector;   --  type of Execution_Context.Options

  --  Total classifier: the state is derived from the facts the binder owns, never supplied.
  function Classify_Occurrence (Is_Flag, Has_Token : Boolean; Token : String_Type) return Value_State
    with Post => Consistent_Occurrence (Is_Flag, Classify_Occurrence'Result, Has_Token, Token, False);

  --  Consistent inputs of the one constructor. Every (State, Is_Flag, Has_Value, text, continuation)
  --  combination outside this set is excluded, so the constructor's Pre is the only gate:
  function Consistent_Occurrence
    (Is_Flag : Boolean; State : Value_State; Has_Value : Boolean; Value : String_Type; Is_Continuation : Boolean)
     return Boolean
  is (State /= Absent
      and then (if Is_Flag
                then State = Given and then not Is_Continuation
                else
                  (Has_Value or else State = Bare)
                  and then (if Is_Continuation then Has_Value)
                  and then (if State = Empty then Has_Value and then (Is_Continuation or else Length (Value) = 0))));

  function Make_Occurrence
    (Short : Character_Type; Long : String_Type; Is_Flag : Boolean; State : Value_State;
     Has_Value : Boolean; Value : String_Type; Origin_Command_Id : Command_Id_Extended;
     Is_Continuation : Boolean) return Recorded_Option
    with Pre => Consistent_Occurrence (Is_Flag, State, Has_Value, Value, Is_Continuation);

  --  aclida-cli-context.ads (SPARK_Mode On, existing). Add_Option is REMOVED; this replaces it.
  procedure Record_Occurrence
    (Ctx : in out Execution_Context; Short : Character_Type; Long : String_Type; Origin_Id : Command_Id_Extended;
     Is_Flag : Boolean; State : Value_State; Has_Value : Boolean; Value : String_Type;
     Is_Continuation : Boolean; Added : out Boolean)
    with
      Pre  => Consistent_Occurrence (Is_Flag, State, Has_Value, Value, Is_Continuation),
      Post => Added = (Option_Count (Ctx'Old) < Max_Options)       --  capacity is reported, not a Pre
              and then Option_Count (Ctx) = Option_Count (Ctx'Old) + (if Added then 1 else 0);

  --  Last_Wins (D2 i): drop every entry of one declaration at one level.
  procedure Remove_Option_Entries (Ctx : in out Execution_Context; Name : String_Type; Origin_Id : Command_Id_Extended)
    with Post => Option_Count (Ctx) <= Option_Count (Ctx'Old);
  ```

  - **The retrieval contract is the element type.** Every lookup that builds an `Option_Result` (`Find_Option_At_Level`, `Get_Parent_Option`, the strategy `Get_Option` at `context.adb:179`, `Get_Root_Option`) declares `Opt_Entry : constant Recorded_Option := Recorded_Option_Vectors.Element (Ctx.Options, I)` and skips `Opt_Entry.Is_Continuation` entries. For entries produced by the binder the skip changes no behaviour: `Mirror` records an occurrence's first entry before its continuations, so the first matching entry has always been the first entry of the earliest surviving occurrence, never a continuation (and D2 i removes the superseded ones). The claim is limited to binder-produced entries. `Execution_Context` stays publicly writable and `Record_Occurrence` does not enforce ordering, so a caller can record a valid continuation entry with no preceding first entry; today's lookup (`context.adb:115`) would return it and the skip ignores it. This difference is a consequence of the proof (the `Empty` clause needs `not Is_Continuation`), it is not new designed behaviour, and no ordering rule is added here. `To_Option_Result (E : Recorded_Option)` then needs no contract of its own.
  - **Clause by clause, against `To_Option_Result`** (`Origin := CLI`, `Occ_State := E.Occurrence`, `Bound := Is_Flag (E) or else Value_Count (E) >= 1`, `Value_Text := "true"/"false"` for a flag, `First_Text (E)` for a bound option, `Empty_String` otherwise):
    1. `Occ_State = Absent` ⇒ …: unreachable from an entry (`Is_Recorded` ⇒ `Occurrence /= Absent`); `No_Option` is the default aggregate.
    2. `Occ_State /= Absent` ⇒ `Origin = CLI`: written unconditionally (D12, D13).
    3. `Occ_State in Empty | Given` ⇒ `Bound`: a flag is `Bound`; an option has `Value_Count >= 1` by `Is_Recorded`.
    4. `Occ_State = Empty` ⇒ `Length (Value_Text) = 0`: `Is_Recorded` gives `Is_Continuation or else Length (First_Text (E)) = 0`, the lookup skip gives `not Is_Continuation`, and `Value_Text = First_Text (E)`.
    5. `not Bound` ⇒ `Length (Value_Text) = 0`: `Value_Text` is `Empty_String` on that branch; the flag texts are `Bound`.
    6. Bare: no clause on `Bound` (narrowed claim, above).
  - **Construction and mutation sites. Every one goes through the contracted API.**

    | site | today | after |
    |---|---|---|
    | `Mirror` ← `Bind_One_Value` (`root_command.adb:5233`): CLI value, per field, per continuation, per implicit value | `Mirror` (5119-5143) builds an `Extended_Option`, `Set_Present`, `Add_Value`, sets the origin, `Ctx.Add_Option` | `Ctx.Record_Occurrence`; `State` = the occurrence's state (from the occurrence-start node, `Classify_Occurrence`); `Is_Continuation` = not the first entry of the occurrence |
    | `Bind_Flag` (`5298`) | same | `Record_Occurrence`, `Is_Flag`, `State = Given` |
    | built-in help/version flag (`5332`) | same, `Origin_Command_Id = No_Command` | `Record_Occurrence`, `Is_Flag`, `State = Given`, `Origin_Id = No_Command` |
    | new: bare occurrence with no implicit value (D10) | none | `Record_Occurrence`, `Has_Value = False`, `State = Bare`, `Is_Continuation = False` |
    | `Last_Wins` replacement (`5365-5392`) | no removal | `Ctx.Remove_Option_Entries` (D2 i) |
    | `Context.Add_Option` (`context.ads:554`, `.adb:351`) | public, takes any `Extended_Option` | removed. 29 test call sites in 4 files (`conflict_resolution` 17, `execution_context_narrow` 7, `execution` 3, `integration` 2) move to `Record_Occurrence` |
    | any direct `Append` on `Ctx.Options` | possible (public record) | rejected by the predicate: statically by GNATprove in SPARK code (spike negative test), and by the predicate check at run time under `-gnata` elsewhere. Making `Options` private is not required by the scheme |
    | `Execution_Context` default (`context.adb:42`, `Empty_Vector`) | | no element, the predicate is vacuous |

  - **SPARK units.** On: `aclida-cli-value_state` (new), `aclida-cli-command-options` (existing: `Is_Recorded`, the predicate, `Make_Occurrence`, `Classify_Occurrence`), `aclida-cli-context` (existing: the vector, `Record_Occurrence`, `Remove_Option_Entries`, the lookups, `Option_Result`). Not SPARK and unchanged in that respect: `root_command.adb`, `arguments`.
  - **What moves into SPARK, exactly.** The recording logic of `Mirror` (`root_command.adb:5130-5142`: capacity test, `Make_Option`/`Make_Flag`, `Set_Present`, `Add_Value`, origin, `Add_Option`) moves into `Options.Make_Occurrence` and `Context.Record_Occurrence`, and the state derivation into `Options.Classify_Occurrence`. `Mirror` stays in `root_command.adb` as a thin non-SPARK shim: it receives the occurrence's state, computed once at the occurrence-start node by `Classify_Occurrence` (flag, token presence, token text) and passed to every entry of that occurrence, implicit values included; it calls `Record_Occurrence`, and sets `Context_Overflow := Label` when `Added = False`. The three `Mirror` call sites and the new bare site are the shim's callers.
  - **Residual, stated.** The shim is not SPARK, so its call to `Record_Occurrence` is not proved: the `Pre` is checked at run time (`-gnata` in debug and test builds, `aclida_cli.gpr:49-52`). A wrong state or continuation flag at a shim call site is a bug that the five-backend suite finds, not a proof. The invariant of the stored entries and of `Option_Result` is proved for every input that satisfies the `Pre`. D14: the `Pre` stays (not total), and the boundary is registered in `docs/proof/boundaries.md` in L4.
  - **Provability and the spike (run 2026-11-15).** A throwaway project under `/tmp/spike_inv` (not committed) mirrors the shape (`Extended_Option` with a formal-vector `Values`, `Recorded_Option` predicate subtype, the formal vector of it, public-record context, private `Option_Result` with the `Type_Invariant`, `Record_Occurrence`, `Get_Option`, `Remove_Entries`, a SPARK caller of `Record_Occurrence` through `Classify_Occurrence`). GNATprove 15.1.0 with GNAT 15.2.1, `--level=2 --prover=cvc5,z3,altergo --timeout=30`: **every check in the spike units proved** (the invariant check at both return paths of the lookup, the predicate check at the constructor return and at `Append`, the `Record_Occurrence` precondition at the SPARK caller, the `Remove_Entries` loop invariants). Three negative controls fail as expected: (a) appending a hand-built `Extended_Option` (`Occurrence = Empty`, no value) to `Ctx.Options` gives `predicate check might fail, cannot prove Value_Count (O) >= 1`; (b) the round-2 shape (the vector of plain `Extended_Option`, the facts only in a postcondition) gives `invariant check might fail` in the lookup, which reproduces P1; (c) removing the `Is_Continuation` skip gives `invariant check might fail`, which reproduces point 4. The three remaining unproved checks of the run are in sparklib's own `float_arithmetic` lemmas, not in the spike units. Limits: the spike stands a record with a `Length` in for `String_Type`, and does not model the `Hold`/ownership shape of the vss backend; L4 re-runs the proof on the real units and the gate is "no new unproved checks" on the diff. The invariant check is discharged by GNATprove inlining the body-local `To_Option_Result` and `Find_Option_At_Level` (no contract, no `.ads` declaration): giving either a contract or a visible declaration moves the check to its return and needs a postcondition, so L4 keeps them body-local.
- **Constructors:** none public. The only producer of an `Option_Result` from an entry is `To_Option_Result` in the package body; `No_Option` is the default aggregate.
- **SPARK (answer to the review question):** fine. Expression functions whose body is in the private part are the completion of a visible declaration; GNATprove uses that completion when it proves the package body, and client code proves against the visible contracts only (`Pre => Has_Bound_Value (R)` on `Get_Value`). The repo already relies on the same pattern: `Aclida.Results` (`libs/common/src/aclida-results.ads:53-70`) declares `Success`, `Failure`, `Ok` as expression functions over the discriminant of an instantiated type. `Type_Invariant` is in SPARK. Proof units affected: `aclida-cli-context`, `aclida-cli-command-options` and the new `aclida-cli-value_state` (all SPARK On); the context baseline has no entries (§ 2.3) and the options baseline has 6 unrelated ones, so the gate is "no new unproved checks" on the diff.
- **Tests:** no test builds an `Option_Result` by hand (grep: no aggregate in `libs/cli/tests/src`). Test call sites read results through the package. No test constructor is needed and none is added: a test obtains an `Option_Result` the way production code does, by recording entries with `Record_Occurrence` and reading them with the lookups. (A body-local constructor cannot be called from a child unit; it would have to be declared in the private part of the parent spec, visible to a private child. That is not proposed.)
- **Migration:** 21 `Ctx.Has_Value (Result)` call sites in 5 test files become `On_Command_Line` (presence assertions) or `Has_Bound_Value` (value assertions), decided per assertion; 24 `Ctx.Get_Value (Result)` sites stay (their `Pre` now reads `Has_Bound_Value`). Inside `context.adb`, the six `.Found` tests (lines 145, 162, 184, 210, 228, 274) become `On_Command_Line`. The 29 `Ctx.Add_Option` test sites move to `Record_Occurrence` (table above).
- Flags: `State` is `Given` when the occurrence is present (`--flag` or `--no-flag`) and `Absent` otherwise (D9).
- `options.ads`/`.adb` are SPARK On and `Extended_Option` gains two fields (`Occurrence`, `Is_Continuation`), so L4 runs the proof diff on `aclida-cli-command-options`, and `Clear_State` resets both fields. The unit's own collection operations over `Extended_Option_Vector` (`Get_Option`, `Get_Option_Chain`, `options.ads` / `.adb:468-517`, exercised by `aclida_command_options_tests.adb`) work on plain definition vectors and are not changed by this scheme; L4 lists their callers.
- Tests that pin the old behaviour: `aclida_conflict_resolution_tests.adb` (33 lines) and `aclida_execution_context_narrow_tests.adb` (44 lines) must be updated.

### Option comparison (a)

| | A1 handle state (D1) | A2 X3 require (parked) | A3 occurrence index (rejected, D3) | Context fix (D2) |
|---|---|---|---|---|
| addresses FG-1 in production | yes | no (presence is not an error) | no | yes (public API) |
| honours Last_Wins | yes | n/a | n/a | yes, via (i) |
| distinguishes bare from empty | yes | n/a | n/a | yes, via (ii) |
| changes call sites | 0 | 0 | n/a | 33 + 44 + 9 + 9 + 8 + 3 + 1 (context test lines) |
| SPARK impact | none | none | n/a | `options` proof diff |

## 5. Options for (b): the no-copy registry

Facts used: `in` records are passed by reference by this GNAT (spike 3.4, implementation choice, not a guarantee); `Is_Topic_Command` already reads in place; `Copy_Registry` already assigns in place.

### B2: targeted public queries (decided, D4)

```ada
function Has_Root (Root : Root_Command_Access) return Boolean;
function Command_Count (Root : Root_Command_Access) return Natural;
function Get_Command (Root : Root_Command_Access; Id : Command_Id) return Aclida.CLI.Command.Command;
--  Is_Topic_Command (Root, Command_Id) already exists (root_command.ads:275).
```

- Each query reads `Root.Registry` in place inside the `Root_Command` body. The registry is never returned.
- `Get_Command` returns one `Command`, about 35 KB under vss (`Command` holds 100 `Option_Def`s). That is not a KI-037 frame; the largest frame remains the 256-slot registry.
- Migration: the six test call sites move to the queries (`Has_Root (R)` at 140; `Get_Command (R, Id)` at 908, 933, 336). Two sites need more than the three names: `aclida_run_reset_tests.adb:756` and `aclida_command_serialization_tests.adb:1713` hold a whole registry (`Regist`). L5 reads each test and uses `Command_Count` plus `Get_Command` per id, or adds one more query if that is not enough. Any extra query is a new decision.
- `Root_Command.Internal` (D4) stays. Its `Copy_Registry` is the only copy-out path and the help builder's snapshot (`help-builder.adb:1577`). It stays a public child unit, because a private child is invisible to the help builder (its own header says so), and is documented as framework-internal, not used by applications.
- `Get_Registry`: removed (D5). CHANGELOG note, no `!` / `BREAKING` markers.
- Requirements: no LLR covers the registry queries; `llr_1_cmd.yaml` (command registry) gets one in L5, under `hlr_1_cli_commands.yaml`.
- Gate for the 9 MB frame: no executed-path frame over 1 MiB from `Get_Registry` callers, since none remain (L5 `.su` scan).

### Rejected: B1 generic in-place seam

```ada
generic
   type State is limited private;
   with procedure Visit (Registry : Aclida.CLI.Command.Command_Registry; S : in out State);
procedure Aclida.CLI.Commands.Root_Command.With_Registry (Root : Root_Command_Access; S : in out State);
```

Rejected, with the reason stated: it claimed no escape and no temporary, which exceeded the evidence. The no-copy result depends on GNAT passing `in` records by reference (an implementation choice, 3.4), and the spike measured only this GNAT version. The public seam would also expose the whole registry to every adopter, which D4 rules out. Kept here only as the alternative considered.

### Rejected: B3 access-to-constant view

```ada
function Registry_Ref (Root : Root_Command_Access) return access constant Command_Registry;
```

Rejected: the reference is invalidated by `Add_Command` and dies with `Root`, and the registry is exposed (D4). Not spike-measured.

### Comparison (b)

| | B1 generic seam (rejected) | B2 targeted queries (decided) | B3 access-constant (rejected) |
|---|---|---|---|
| removes the 9 MB result | yes, if GNAT passes by reference | yes (no registry result) | yes |
| registry exposed | yes (to the instance) | no | yes (lifetime) |
| relies on an implementation choice | yes | no | no |
| absorbs `Internal` | would | no (D4: Internal stays) | no |
| `Get_Registry` fate | remove | remove (D5) | remove |
| migration | 6 tests + help builder | 6 tests (2 may need more queries) | 6 tests |

### What happens to the other pieces

- `Root_Command.Internal`: stays, documented as the only internal copy-out path (D4, T3-10 decision). Gate: its header updated (L1), no new callers.
- `tools/stack_limit.sh`: the examples no longer need it (3.3). L6 removes it from `run-all-backends.sh` and `run_e2e.sh` (D6). `prove.sh` keeps its source until the 3.6 check on `libs/cli` decides it (D6).
- The 1.94 MB `Section_Group` `Swap` (`help-builder.adb:300, 314`) is fixed in L7 (D7). The 9.1 MB unused `Indefinite_Holders` instance (`serialization.ads:402`) stays as a known static frame, never called (KI-037); the `.su` gate excludes it by name.

## 6. Recommendation (as decided)

- (a): `Value_State` on the handle (D1, flags D9); `Source` as the existing `Value_Source` axis, made occurrence-exact (D11, L3); context fix (i)+(ii) with `Found` per D10 (D2); delete `AST.Get_Option_Value` and migrate its tests (D3). No X3 in this round.
- (b): `Has_Root`, `Command_Count`, `Get_Command` queries plus `Is_Topic_Command` (D4); remove `Get_Registry` (D5); keep `Root_Command.Internal` documented (D4); remove the test registry locals and the test scripts' stack helper (D6); fix the `Section_Group` swap (D7).

## 7. Open questions for the human

Resolved by § H: Q1–Q8, Q10 (D1–D6); Q13–Q16 (D8–D10; Q14 by D11); Q21 (D14).

Second amendment, orchestrator notes:

- **Q9 (b): out of T3-8.** `Max_Commands` is a configuration lever, not part of this study.
- **Q11 (docs): approved.** KI-037 text is updated in L1.
- **Q12 (ops): out of scope.** The sibling dirt is Alire config regeneration and `.serena`, not this study.
- **Q17 (b): decided inside L5.** The two whole-registry tests use `Command_Count` plus per-id `Get_Command`. Any further public query name goes back to the human.
- **Q18 (c): as written.** The L6 `libs/cli` GNATprove check decides whether `prove.sh` keeps the helper.

Recorded in the second amendment and resolved in the third (Q19 by D13, Q20 by D12; the text is kept as the question record):

- **Q19 (a): `Option_Result.Source` for values with no context entry.** Today environment, provider and default values are never mirrored into `Ctx.Options`, so `Found = False` and `Option_Result` cannot report them. Options: (1) keep it: `Found = False`, the origin is read from the handle with `Get_Value_Source`, and `Option_Result.Source` covers CLI entries only; (2) mirror non-CLI sources into `Ctx.Options`, so `Found = True` with `State = Absent` and `Source = Environment`. (2) changes `Found` for those values and would need D10 restated as `Found ⇔ State /= Absent or Source /= Unset`. Not decided here.
- **Q20 (a): a bare CLI occurrence with no implicit value and the lower sources.** Such an occurrence leaves `Source = Unset`, so environment, provider and default may fill it (today's behaviour): `State = Bare` with `Source = Environment` or `Default`. Options: (1) keep: the bare occurrence does not block lower sources; (2) a bare occurrence counts as command-line supply and blocks them, so `Source = CLI` with no value bound, which conflicts with "where the bound value came from" unless `Source` is redefined as "where the occurrence came from". Not decided here.

Resolved in this amendment (not repeated above): Q14 by D11, Q15 by D8, Q16 by D9.

**Open questions after the fourth amendment: none.** Q21 is resolved by D14 (the text below is kept as the question record).

- **Q21 (a, API shape): `Record_Occurrence` precondition or total.** Options were: keep the `Pre`, or a total procedure with an `out` status. Recorded as decided by D14: keep the `Pre`.

Notes, not questions (decided by the decisions above, listed for the reviewer):

- Under D12 every context entry is a CLI occurrence, so `Option_Result.Source` is always `CLI` (§ 4). It is kept because D13 asks for it; it costs nothing and keeps the result uniform for the level-aware work.
- `Unset` as the source of a bare CLI occurrence was considered and rejected (§ H, D12), because it would let environment fill the occurrence.
- Level-aware visibility of environment and provider values in the context is deferred to LEVEL-AWARE-CAPTURED-OPTIONS (ADR-0015, D13).
- Q18 was decided as written: the L6 `libs/cli` GNATprove run decides whether `prove.sh` keeps the helper (not yet run for `libs/cli`).

Risks:

- Breaking public API (`Get_Registry`, `Option_Result`, `Get_Option_Chain` behaviour) for adopters: accepted pre-release (D2, D5); CHANGELOG note without `!` markers.
- The context mirror change (D2) affects 33 + 44 + 9 + 9 + 8 + 3 + 1 test lines; these pin the first-occurrence behaviour indirectly. Expect rewrites, not just new tests.
- B2 needs no registry return, so the 9 MB frame does not depend on GNAT's by-reference choice. The `Internal` copy-out seam still does (`Copy_Registry` takes `out`): the `.su` gate (L5) guards it.
- The `.su` list cannot tell never-called frames from executed ones; each gate scans executed paths (help, run, example runs), and the holder instances are excluded by name.
- Sampling: 3.5. A passing sample does not prove every shipped path or the test binaries at 8 MiB; L6 runs the full suite at 8 MiB.

## 8. Implementation lots

Every lot runs these gates: `gmake validate-reqs` (requirement corpus, EARS, migration lineage), `gmake trace-check` (the CI traceability gate), `gmake check-workflow`, and the CLI suite on the five backends (`standard`, `wide_string`, `wide_wide_string`, `uxstring`, `vss`, via `libs/cli/tests/scripts/run-all-backends.sh`). A lot that touches requirement files also updates their `@relation` tags in tests (the `--@covers` convention; `tools/relation_to_covers.py`). Lots are small and separate; each lands on its own commit.

### L1: docs, ADR and KI-037 text (size S)

- Scope: an ADR recording D1–D13 (new file under `docs/adr/`, next free number after 0042), including the review-round-2 and round-3 contract fixes (§ 4: the `State` post tied to `Get_Value_Source`, the `Option_Result` invariant, and the proof scheme carried by the `Recorded_Option` predicate subtype with its construction sites and the spike result), the cross-review record of D13 (Terra and GLM, neuralwatt/glm-5.3, ranked C first and A second; B rejected because it duplicates `State`; Gemini could not run, expired key), and the framework alignment of § 10 (source `workflow/t3-8/frameworks-presence.md`, commit `7035cdcd`); `docs/known-issues.md` KI-037 (stale "one production call site", now zero; registry-seam decision); `README.md` in `libs/cli/examples/env_mapping` (`Get_Option_Values` does not exist); the help-builder comments that describe `Get_Registry` (`help-builder.adb:1571-1574`); `root_command.ads:271-274` comment; `docs/guide/reference/api-command.md:368-370` (context accessors, pending L4).
- Requirements: none changed in this lot; the ADR is the decision record. `docs/requirements/` is untouched.
- Gate: common gates; docs review. No code change, so the five-backend suite is a no-op check that must still pass.

### L2: delete `AST.Get_Option_Value`, migrate its 26 test call sites (size S)

- Scope: remove `aclida-cli-parsing-ast.ads:500-501` and `.adb:165-177`; rewrite the 26 call sites (`aclida_cli_parsing_parser_tests.adb` 19, `aclida_posix_compliance_tests.adb` 5, `aclida_unknown_parameter_tests.adb` 2) to read tree nodes (`Parsed_Option.Has_Value`, `Option_Data.Value`) or handles. The `.ads` mentions (5) are test names; rename the ones that name the deleted function.
- Requirements: `requirements/llr/llr_8_parse.yaml` (FUNC-PARSE-029 bare, FUNC-PARSE-030 empty; the tests `@covers` these); no requirement text changes.
- Gate: common gates; `tools/prove.sh cli` shows no new unproved checks in `aclida-cli-parsing-ast` (run `prove-diff` on the unit); the AST unit proof baseline is unchanged or smaller.

### L3: handle `State` and `Source` for every binding path (size L; after L2, before L4)

One lot (review round 3, P2). The contract of `State` (§ 4 A1) says `State /= Absent ⇒ Get_Value_Source = CLI`, and stamping `CLI` on a bare occurrence with no implicit value (D12) is part of the `Source` work. A separate `State` lot could not meet its own contract, so `State` and `Source` land together and share one gate. The `Source` axis itself exists (`Aclida.CLI.Value_Source`, `Get_Value_Source`): this lot makes it occurrence-exact and fixes its stale and false cases; it adds no type. It touches the environment, provider and default binders (`Bind_Source_Elements`, `Apply_Defaults`, `Reset_Run_State`) as well as the CLI binder.

- Scope, `State`: `Value_State` type (the new SPARK leaf unit `Aclida.CLI.Value_State`, § 4 proof scheme) and `State` for `Argument_Access` (A1 contract) and `Flag_Access` (D9, `Given | Absent`); the `Occurrence` field on `Argument` (`arguments.ads:1486-1489`) and on `Flag` (`arguments.ads:1545`); binder set in the occurrence-start branch of `Sync_AST_To_Handles` (`root_command.adb:5323-5421`), `Bind_Flag` (`5285-5305`), and `Reset` (`arguments.adb:309-312`, `617-622`, which clears the state; D8 bare-without-implicit reset is the `Last_Wins` path at `5365-5392`). Tests: the states of § A1 (Absent, Bare with and without implicit, Empty, Given; `Last_Wins` and `Repeatable`, continuation and delimiter cases), and the flag cases of D9.
- Scope, `Source`: binding sites to touch (`libs/cli/src/aclida-cli-commands-root_command.adb` unless noted):
  - `Last_Wins` reset clears the source with the value: `Argument` and `Flag` `Reset` (`arguments.adb:309-312`, `617-622`). Today only `Reset_Run_State` (`6134-6142`) clears it, so `--opt a --opt` keeps `CLI` from the first occurrence (the right result for a wrong reason; D12 makes it explicit).
  - CLI (D12): one stamp at the counted occurrence start (`5323-5421`, after the `Bind_It` decision), for every counted occurrence including bare without implicit value. The `Bind_One_Value` stamp (`5225-5229`) is removed. `Bind_Flag` (`5297`) and the positional stamp (`5084`) already stamp `CLI`; keep them.
  - environment: standalone entity binding (`5476-5486`, `5510-5528`, failure branches stamp `Environment` even when the conversion failed: fix so the source is stamped only when a value is stored) and `Bind_Source_Elements` callers with `Environment` (`6002-6024`, flags included).
  - configuration provider: `Bind_Source_Elements` caller with `Configuration_Provider` (`5874-5878`).
  - `Bind_Source_Elements` itself (`5652-5745`, stamp at `5742` after the `Failed and not Stamp_Always` return): stamp only when a value was stored.
  - default: `Apply_Defaults` (`6046-6104`, stamp at `6102`), only when `Unset` (unchanged).
  - proposed contracts, enforced here (D12): `Is_Set (A) => Get_Value_Source (A) /= Unset` and `Get_Value_Source (A) = Unset => not Is_Set (A)`. Amend the `Aclida.CLI.Value_Source` package comment (`aclida-cli-value_source.ads:47-48`, "stops at the first source that yields a value") to say a supplied CLI occurrence stops the chain, bare or valued; amend the `Unset` literal to "no CLI occurrence and no lower source bound a value".
- Requirements: new LLR under `requirements/llr/llr_4_handler_captured_arg_access.yaml` (the handle state, parent FUNC-HCAA-002 via `hlr_1_cli_commands.yaml`); `requirements/llr/llr_8_parse.yaml` (FUNC-PARSE-024/025 occurrence policy: the state follows it; add the `Repeatable` first-wins statement if not already explicit at lines ~620-650).
- Requirements to adjust for D12 (a behaviour change, so the statements change, not only the tests):
  - `requirements/llr/llr_20_shell.yaml` item for FUNC-SHELL-002-C (precedence, `implemented_by` `Aclida.CLI.Value_Source` and `Root_Command`, text lines ~58-66): "a command-line value causes the mapped environment variable to be ignored" becomes "a command-line occurrence, bare or valued, …"; "a registered `Value_Provider` is consulted only when neither CLI nor environment supplies the value" keeps its shape with the same change.
  - `requirements/llr/llr_20_shell.yaml` item for the environment name mapping (lines ~38-40): "When the option is not supplied on the command line" becomes "When no command-line occurrence of the option is present (a bare occurrence counts)".
  - `requirements/llr/llr_8_parse.yaml`, optional-value statements (FUNC-PARSE-029): new sentence that a bare occurrence with no implicit value is a counted occurrence with `State = Bare`, binds nothing, and blocks lower sources.
  - `requirements/llr/llr_17_env.yaml` (FUNC-ENV-004, FUNC-ENV-014) and `requirements/llr/llr_19_config.yaml` (provider phase): review the wording that a CLI value suppresses the lower source and align it with "CLI occurrence".
  - `requirements/llr/llr_18_env_prefix_binding.yaml` (line ~12, phase ordering): review only.
  - `requirements/hlr/hlr_6_cli_env_config.yaml` (parent of FUNC-SHELL-002-C and FUNC-ENV-*): review the precedence sentence.
- Requirements (unchanged list, for the State and Source tests): `requirements/hlr/hlr_6_cli_env_config.yaml` (its parent), `requirements/llr/llr_17_env.yaml` (FUNC-ENV-004, FUNC-ENV-014, KI-028 default stamp), `requirements/llr/llr_18_env_prefix_binding.yaml` (prefix binding rows), `requirements/llr/llr_19_config.yaml` (provider source), `requirements/llr/llr_4_handler_captured_arg_access.yaml` (the `Source` accessor on handles, FUNC-HCAA-002).
- Distinguishing tests, State × Source (each row on the five backends; the `State` cases of § 4 A1 are rows 4-12, 14 and 15). `On_Command_Line` and `Has_Bound_Value` belong to the private context result of L4: in L3 the same assertions are written against today's `Has_Value` of the result and the handle accessors, and L4 rewrites them:
  1. Absent × Environment: env set, no CLI → `State = Absent`, `Source = Environment`, `Is_Set = True` (a bound value with `State = Absent`, the P1 case), `On_Command_Line = False` (today's behaviour for the context).
  2. Absent × Default: declared default, no CLI → `Absent`, `Default`, `Is_Set = True`, `On_Command_Line = False`.
  3. Absent × Configuration_Provider: provider value → `Absent`, `Configuration_Provider`, `Is_Set = True`, `On_Command_Line = False`.
  4. Bare with implicit × CLI: `--opt` → `Bare`, `CLI`, `Is_Set`, `On_Command_Line = True`.
  5. Bare with implicit × Environment: `--opt` plus env → `Bare`, `CLI` (env not applied).
  6. Bare without implicit × CLI: `--opt` → `Bare`, `CLI`, not `Is_Set`, `On_Command_Line = True`, `Has_Bound_Value = False` (D8/D10/D12).
  7. Bare without implicit × Environment: `--opt` plus env → `Bare`, `CLI`, not `Is_Set`; the environment value is not applied (D12; the behaviour change).
  8. Bare without implicit × Default: `--opt` plus default → `Bare`, `CLI`, not `Is_Set`; the default is not applied (D12).
  Lot L3b (D16): rows 6–8 above (bare without implicit value) are moved out of L3 because an optional-value option cannot declare zero implicit values today (`Option_Arity` minimum ≥ 1, `aclida-cli-arity.ads:225`; the optional-value factories check the implicit count, `aclida-cli-types-constrained-strings.ads:755`). In L3 the row 8 replacement is implemented: `Test_Row08_Bare_Implicit_Default` (a bare occurrence with an implicit value blocks the default).
  9. Empty × CLI: `--opt=` → `Empty`, `CLI`; Empty × Environment: CLI wins.
  10. Given × CLI: `--opt v` → `Given`, `CLI`; Given × Environment: CLI wins; Given × Default: default not applied.
  11. `Last_Wins`: `--opt a --opt` (bare, no implicit, env set) → `Bare`, `CLI`, `Get_Value = ""`, not `Is_Set`, env not applied (D8, D12; the first value is gone and the source is the new occurrence's); `--opt a --opt=` → `Empty`, `CLI`; `--opt= --opt a` → `Given`, `CLI`.
  12. `Repeatable`: `--opt= --opt v` → `Empty`, `CLI` (first occurrence); `--opt a b` (continuation) → `Given`, one occurrence.
  13. Failing environment conversion: a value the type rejects → `Source = Unset`, the diagnostic is emitted (fix of the stamp at `5482/5514/5525`).
  14. Flags (D9, D11): `--flag` → `Given`, `CLI`; `--no-flag` → `Given`; absent × Environment (flag set from env) → `Absent`, `Environment`; absent × Default → `Absent`, `Default`.
  15. Positionals (D15): supplied `v` → `Given`, `CLI`, `Is_Set`; supplied `""` → `Empty`, `CLI`; not supplied → `Absent`, and `Source` is the lower source that binds it (`Default`, `Environment`) or `Unset`; `Bare` never occurs. Variadic positional `a ""` → `Given` (first value).
- Gate: common gates; the five backends; `check_execution_context.sh` still rejects the name-only `Get_Option (Ctx, Name)`; coverage on the changed bodies (`gmake check-coverage`); the contract of § 4 A1 holds on every row of the matrix (`State /= Absent ⇒ Source = CLI`; `Is_Set` and `Source = CLI` ⇒ `State /= Absent`; `Is_Set ⇒ Source /= Unset`; `Source = Unset ⇒ not Is_Set`). No proof change is expected (`arguments` and `root_command` are not SPARK, and this lot does not touch `options` or `context`), so `prove-diff` on `aclida-cli-command-options` and `aclida-cli-context` must be unchanged; L4 changes them.

### L4: context fix (i) + `Option_Result.State` and `Source` (size M; after L3)

- Scope: remove superseded `Last_Wins` entries from `Ctx.Options` (Sync path, `root_command.adb:5365-5392`); `Option_Result` becomes a private type (D13, § 4: `On_Command_Line`, `Has_Bound_Value`, `State`, `Source`, `Get_Value` with `Pre`) replacing the stored `Found` (`context.ads:414-430`; `context.adb:96-107`, `112-126`, the six `.Found` tests at `145-274`); the 21 `Ctx.Has_Value` test sites migrate to `On_Command_Line` or `Has_Bound_Value` per assertion, and the 24 `Ctx.Get_Value` sites stay; `Extended_Option` entries carry the occurrence state (`options.ads`, SPARK On: proof diff); `Get_Option_Chain` stops returning superseded values; update `aclida_conflict_resolution_tests.adb` (33) and `aclida_execution_context_narrow_tests.adb` (44).
- Construction (review round 3, P1): the proof scheme of § 4 "Proof scheme" lands here, whole. In `aclida-cli-command-options` (SPARK On): the two `Extended_Option` fields (`Occurrence`, `Is_Continuation`; `Clear_State` resets them), `First_Text`, `Is_Recorded`, the `Recorded_Option` predicate subtype and its vector, `Consistent_Occurrence`, `Classify_Occurrence`, `Make_Occurrence`. In `aclida-cli-context` (SPARK On): `Execution_Context.Options` retyped to the `Recorded_Option` vector, `Record_Occurrence` replacing `Add_Option`, `Remove_Option_Entries`, the lookups reading `Recorded_Option` and skipping `Is_Continuation` entries, `To_Option_Result (E : Recorded_Option)` with `Bound`, `Value_Text` written as in the clause table (`Empty_String` when nothing is bound, not `Extended_Option.Get_Value`, which returns the declared default). `Mirror` (`root_command.adb:5119-5143`) shrinks to the non-SPARK shim of § 4 and the new bare-occurrence entry (D10) calls `Record_Occurrence` at the bare branch of the occurrence start. The 29 `Ctx.Add_Option` test sites move to `Record_Occurrence`. `To_Option_Result` and `Find_Option_At_Level` stay body-local and contract-free (§ 4: the invariant check is discharged by inlining). D14: the call from the non-SPARK `Mirror` shim to `Record_Occurrence` is run-time checked under `-gnata` and is registered as a boundary in `docs/proof/boundaries.md` in the same commit (entry in that file's format; the shim is the unit, the contract shape is `Consistent_Occurrence`, not claimed: that the shim's arguments are consistent, evidence: the five-backend suite and the matrix rows of L3). L4's gate is "the boundary entry exists" and "no new unproved checks" in `aclida-cli-context`, `aclida-cli-command-options` and `aclida-cli-value_state`, plus a proof run of the real units that repeats the spike's checks (the invariant at the lookup returns, the predicate at the constructor and at `Append`, the `Record_Occurrence` precondition at any SPARK caller).
- Requirements to adjust for D13: `requirements/llr/llr_6_execution_context_narrow.yaml` and `requirements/hlr/hlr_1_cli_commands.yaml` (FUNC-ECN-011: the accessor results; the `Has_Value`/`Get_Value` wording becomes `On_Command_Line`/`Has_Bound_Value`/`Get_Value`); `requirements/llr/llr_8_parse.yaml` (FUNC-PARSE-005: the level-aware result); `docs/guide/reference/api-command.md:368-370` (guide; L1 review); the deferred level-aware visibility is recorded in ADR-0015 as the LEVEL-AWARE-CAPTURED-OPTIONS note (L1).
- Requirements: `requirements/llr/llr_6_execution_context_narrow.yaml` (FUNC-ECN-010, the level-aware accessors); `requirements/llr/llr_8_parse.yaml` (FUNC-PARSE-005 level-aware accessors, FUNC-PARSE-025 `Last_Wins`); `requirements/hlr/hlr_2_cli_parsing.yaml` if the parent link changes.
- Gate: common gates; the five backends; `gmake prove` (or `tools/prove.sh cli`) diff on `aclida-cli-command-options` and `aclida-cli-context`: no new unproved checks; `gmake check-coverage` on the changed bodies.

### L5: targeted queries, remove `Get_Registry`, document `Internal` (size M)

- Scope: `Has_Root (Root)`, `Command_Count (Root)`, `Get_Command (Root, Id)` in `aclida-cli-commands-root_command.ads/.adb` (D4), reading `Root.Registry` in place; delete `Get_Registry` (`.ads:269`, `.adb:1398-1401`); migrate the six test call sites (`root_command_tests.adb` 140, 908, 933; `help_topic_tests.adb` 336; `run_reset_tests.adb` 756; `command_serialization_tests.adb` 1713); `Root_Command.Internal` header documents it as the only internal copy-out path (D4); CHANGELOG note, no `!` or `BREAKING` (D5).
- Requirements: a new LLR in `requirements/llr/llr_1_cmd.yaml` (the registry queries; none exists), under `requirements/hlr/hlr_1_cli_commands.yaml`; `requirements/llr/llr_13_help_topics.yaml` (REQ-TOPIC-003, `Is_Topic_Command`) is unchanged but re-traced.
- Gate: common gates; the five backends; help stack-probe tests pass at 8 MiB; the examples re-run with the 3.3 runner at `ulimit -S -s 8192` (no overflow); a `.su` scan of the executed help and run paths: no frame over 1 MiB except the `Indefinite_Holders` instances (the Swap is still open until L7, so L5 alone is not the final T3-8 gate).

### L6: test registry locals and the test scripts' stack helper (size M, D6)

- Scope: the 125 `Command_Registry` local declarations in 15 test files move to the heap or to the queries; `libs/cli/tests/scripts/run-all-backends.sh` and `tools/run_e2e.sh` stop sourcing `tools/stack_limit.sh` (D6); `tools/prove.sh` keeps the source only if the check in 3.6 fails for `libs/cli`, and the check is run and reported.
- Requirements: `requirements/llr/llr_12_help.yaml` (the nested-help statement at ~748-759 requires `Storage_Error`-free help under an 8 MiB task stack; it stays and is now checked by the default-stack run). Optional: a non-functional LLR in `requirements/llr/llr_39_nfr.yaml` if the team wants the 8 MiB default written down (decision for the human; not added here).
- Gate: `run-all-backends.sh` on all five backends with the default 8 MiB stack and no stack helper; `run_e2e.sh` likewise; `gmake prove` under 8 MiB for `libs/cli` (3.6) reported with the result.

### L7: `Section_Group` swap (size S, D7)

- Scope: `help-builder.adb:300, 314` sorts `Group_Vectors` (element `Section_Group`, large). Sort an index vector (natural elements) and assemble the output from it, or keep the groups on the heap; order must stay the one `llr_12_help.yaml` specifies for section groups (text at ~682: "exposes its groups in the builder's order, the uncategorised …").
- Requirements: `requirements/llr/llr_12_help.yaml` (section group order); `requirements/llr/llr_17_env.yaml` mentions `Section_Group` and is re-traced.
- Gate: common gates; the five backends; help golden tests (group order unchanged); `.su` scan: `aclida-cli-help.su` shows no frame over 1 MiB; the final T3-8 acceptance is the L5 `.su` scan with L7 applied (no executed-path frame over 1 MiB except the `Indefinite_Holders` instances).

Order: L1 → L2 → L3 → L4 → L5 → L6 → L7 (L3 carries both `State` and `Source`; the former L3 is merged into it, review round 3). L1 lands first so the decision record exists before code changes.

## 9. Review amendments (this round)

- **P1 (A1 contract):** the previous `(State = Absent) = not Is_Set` was false for a bare occurrence without implicit values (`root_command.adb:5271` binds zero values; `arguments.adb:294` tests the stored value count). Restated in § A1 as a one-way pair (`Absent ⇒ not Is_Set`, `Is_Set ⇒ /= Absent`).
- **P1 (A2 comparison):** the previous line "bare → failure" is corrected: a bare occurrence with no implicit value fails, with an implicit value it succeeds. A2 is parked anyway (D1).
- **P1 (B1):** the no-escape and no-temporary claims exceeded the evidence. By-reference passing is a GNAT implementation choice (3.4). B1 is now a rejected alternative with that reason; B2 (D4) is chosen.
- **P2 (summary):** "largest executed frame 0.89 MB" was wrong: the executed 1.94 MB `Section_Group` `Swap` is the largest. Summary item 2 corrected; the Swap is in scope (D7).
- **P2 (L5 gate):** rewritten to "no frame over 1 MiB on executed paths except the never-called holder instances", with the Swap moved to L7 (so the final T3-8 gate is after L7). The 47 sampled runs are stated as not covering every shipped path (3.5).
- **P2 (state maintenance):** specified in § A1 (per occurrence, set once at the occurrence's first node; `Repeatable` first wins; `Last_Wins` reset then set; continuation and delimiter fields never change it).
- **P2 (A3 Pre vs AoRTE):** moot after D3. There is no occurrence-index API, so no `Pre`-based indexing is introduced.

- **Review round 2, P1 (handle contract, § 4 A1):** `Is_Set ⇒ State /= Absent` contradicted D11 (env, provider and default values are bound with `Is_Set = True` and `State = Absent`; the default binder adds its value at `root_command.adb:6060`). Replaced by three facts tied to `Get_Value_Source`: `State /= Absent ⇒ Source = CLI`; `Is_Set` and `Source = CLI` ⇒ `State /= Absent`; `State = Absent` and `Is_Set` ⇒ `Source` in `Environment | Configuration_Provider | Default`. The L3/L3 matrix rows 1–3 now state `Is_Set = True`.
- **Review round 2, P2 (`Option_Result` invariant, § 4):** the invariant now rejects every combination the text claims: `Absent` ⇒ not bound, empty text, `Unset`; a counted occurrence ⇒ `Origin = CLI`; `Empty | Given` ⇒ bound; `Empty` ⇒ empty text; not bound ⇒ empty text. `Bare` has no clause on `Bound`: the entry cannot see whether implicit values were declared, and the claim is narrowed to that. Each clause is verified against `Mirror` (`root_command.adb:5119-5143`) and the construction sites are listed. The invariant is provable only with the entry recording moved into a SPARK unit (`Record_Occurrence`, L4); without that move the claim is withdrawn. **Superseded by review round 3 (§ 4 "Proof scheme"):** moving the recording into SPARK is necessary but not sufficient; the facts are carried by the `Recorded_Option` predicate subtype, not by the postcondition of `Record_Occurrence`.
- **Review round 2, P2 (L1 ADR scope):** the ADR records D1–D13, the D13 cross-review record and the framework alignment (§ 10).

- **Review round 3, P1 (proof plan of the `Option_Result` invariant, § 4):** the `Record_Occurrence` postcondition at one call proves nothing about an entry read back from the vector later, did not cover `Empty ⇒ Value_Text = ""`, and its postconditions contradicted each other for `State = Empty | Given` with `Has_Value = False`. Replaced by a scheme in which the facts are carried by the type of the stored entry: a `Recorded_Option` predicate subtype (`Is_Recorded`) as the element type of the context vector, one contracted constructor (`Make_Occurrence`) behind `Record_Occurrence` (which replaces `Add_Option`), a consistency `Pre` that excludes every inconsistent combination, and an `Is_Continuation` fact because `Mirror` records one entry per value (later entries of an `Empty` occurrence carry non-empty text). Declarations, the units that are SPARK On, every construction and mutation site, and what moves into SPARK are in § 4. Validated by a throwaway spike under `/tmp` (GNATprove 15.1.0, all spike checks proved; the round-2 shape and the missing `Is_Continuation` skip fail as expected). Residual, stated: the non-SPARK `Mirror` shim's call is checked at run time, not proved (D14).
- **Review round 3, P2 (L3 contract vs L3b):** L3 promised `State /= Absent ⇒ Get_Value_Source = CLI` but the `CLI` stamp of a bare occurrence was L3b's. L3 and L3b are merged into one lot (§ 8): `State` and `Source` land together and share one gate; the matrix, the requirement list and the gates are merged; L4 now follows L3.
- **Review round 3, P3 (§ 4 wording):** the (`State = Bare`, `Source = CLI`) example does not disprove the converse of the first fact; it shows only that `State /= Absent` does not imply `Is_Set`. Reworded.

- **Review round 4 (non-blocking):** (P2) the claim that skipping continuations changes no lookup behaviour is limited to binder-produced entries; a directly written continuation without a first entry is now ignored (§ 4). (P2) the round-2 note on provability is marked superseded by the § 4 proof scheme. (P3) the test-only child suggestion for a body-local constructor is removed; no test constructor is needed.

## 9b. Fourth amendment (human answers, 2026-11-15)

- **D14 (Q21):** the `Pre` of `Record_Occurrence` stays; the shim's call is a registered boundary (L4 scope and gate, § 4 residual).
- **D15:** positional `State` stated in § H and the § 4 A1 contract; row 15 added to the L3 matrix; the positional bullet added to the A1 maintenance list. This closes the gap noted after round 3.

## 10. Framework alignment

Source: `workflow/t3-8/frameworks-presence.md` (commit `7035cdcd`). Its citations point into the `existing/frameworks/` clones; its `[inferred]` and `[unverified]` marks are carried over.

- **Presence of a bare token.** Every surveyed framework that accepts a bare token reports it as present: clap `contains_id`, picocli `hasMatchedOption`, click COMMANDLINE, commander `'cli'` (survey §5). D10 matches the majority. No framework has a `Bare` state; bare-ness shows only through a fallback or the value shape (survey §2). Aclida keeps `State` as an explicit axis because every framework that uses `Value = ""` for a bare token collides it with `Empty` (survey §6).
- **Bare without an implicit value.** clap reports presence with no value unless `default_missing_value` is declared (survey §1). D8 (`Is_Set = False`) and D10 (`Found = True`) keep the same split: presence in the context, no bound value in the handle. click errors when a default is set; that is an open discrepancy (survey §1, unverified). Aclida has no error case: the bare occurrence is a counted occurrence.
- **Source.** A separate axis in clap (`value_source`, `ValueSource`), click (`ParameterSource`) and commander (`getOptionValueSource`) (survey §3). Aclida's `Aclida.CLI.Value_Source` has the same shape (CLI, Environment, a configuration-provider slot, Default; `Unset` for "no value"). D11 adopts it unchanged, with the name `Value_Source` rather than `Source`.
- **Repeated options.** Last wins is the majority for repeated scalars: click, commander, clap with an override, picocli when `overwrittenOptionsAllowed` (survey §4). Aclida's `Single` rejects a repeat, as clap's and picocli's defaults do. `State` and `Source` follow the same occurrence (D1, D11).
- **Environment after a bare occurrence.** The survey covers it indirectly: commander's environment never overrides `'cli'` (`command.js:1978-1998`), and clap registers the bare occurrence with source `CommandLine` (`parser.rs:1524-1529`). D12 follows them: a CLI occurrence, bare included, blocks the lower sources.
- **Non-CLI values in the context.** The survey recommends keeping environment and provider values out of `Found` (survey §6). Aclida does the same today: no context mirror for those bindings (§2.2 and § H). Q19 is resolved by D13: the context stays command-line only, and the other sources are read from the handle.
- **Caveats.** cliffy, oclif, optparse and pflag semantics are unverified in the survey. The feature matrix row `existing/frameworks-analysis/01_feature_matrix.md:60-61` is unreliable (survey §5), so this section does not cite it.
