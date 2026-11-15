# T3-8 study: the accessor states and the no-copy registry

- Status: study, docs only. No production code changed. The human chooses the API.
- Date: 2026-11-15. Base: `main` at `57f503c9`, branch `t3-8/study`.
- Toolchain: Alire GNAT 15.2.1 (`gnat_native_15.2.1_4640d4b3`). KI-037 was measured on GNAT 15.1.2; the numbers below are re-measured.
- Build flags of the aclida crate: `-O3 -gnatn` (`libs/cli/config/aclida_cli_config.gpr`), default debug mode, `STRING_TYPE=vss`.
- Plan refs: `docs/plans/2026-10-31-track3-spark-prep.md` § T3-8, § T3-10; `docs/known-issues.md` KI-037, KI-047; `workflow/track2-review-campaign/plan.md:98` (FG-1); ADR-0015, ADR-0041.

## 0. Summary

1. **FG-1 is real, but the defect sits in two places.** `Get_Option_Value` lives in `Aclida.CLI.Parsing.AST` (not in the arguments package). It has no production caller; its only callers are 26 test call sites. It returns `""` for absent, empty and bare, and it returns the first occurrence whatever the policy. The production path is the typed handles, and there the bare case is bound as the declared implicit value. The public `Context.Get_Option` returns the first occurrence even under `Last_Wins`, so it disagrees with the handle. Each of the three states is already present in the data (`Parsed_Option.Has_Value`, `Values`), so no parser change is needed.
2. **KI-037 is already fixed for the shipped code.** After the `Root_Command.Internal` seam, the largest frame in `libs/cli` that is on an executed path is 0.89 MB. All 26 example projects run 47 invocations under an 8 MiB soft stack with no overflow. The public `Get_Registry` has zero production callers left; its 6 callers (4 test files) are all tests. The "by-value" frame is still there for any caller that passes the result straight into an argument (measured: 9,000,016 B).
3. **Recommendation (a):** an occurrence value state on the captured handle (`Value_State = Absent | Empty | Bare | Given`), set by the binder and reset per occurrence, so `Last_Wins` is honoured. Plus: replace the AST accessor with an occurrence-index API (or delete it), and make the context mirror honour `Last_Wins`. X3 is the right shape for requirements and conversions, not for presence.
4. **Recommendation (b):** an in-place generic seam, `With_Registry` (generic formal procedure or query function, taking `Command_Registry` as `in`/`in out`, which GNAT passes by reference). Remove `Get_Registry`. Absorb `Root_Command.Internal` into the same seam (T3-10: absorb). Keep `tools/stack_limit.sh` until the test suite stops declaring 125 registry locals.
5. The acceptance line "`tools/stack_limit.sh` no longer needed for the shipped examples" is **already met** by measurement. The line "8.9 MB by-value return gone from the public API" is not.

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

- `Has_Option` / `Has_Flag` (parse tree): production use at `aclida-cli-commands-root_command.adb:7555-7562` (built-in help/version detection); tests: `posix_compliance` 11 lines, `parser_tests` 31, `unknown_parameter` 2. Presence only, so no state conflation.
- `Get_Option_Values`: no symbol exists (only the README prose above).
- Context accessors (`Aclida.CLI.Context`): `Get_Option (Ctx, Name, Strategy)`, `Get_Local_Option`, `Get_Parent_Option`, `Get_Root_Option`, `Get_Option_Chain` (`aclida-cli-context.ads:458-493`). Production callers in `src`: none. Examples: none (their headers state "no `Ctx.Get_Option` calls"). Test lines per file: `execution_context_narrow_tests.adb` 44, `conflict_resolution_tests.adb` 33, `command_options_tests.adb` 9, `execution_tests.adb` 8, `occurrence_test_support.adb` 3, `integration_tests.adb` 1, plus the `.ads` specs (2 + 9 + 9 + 2). Guide: `docs/guide/reference/api-command.md:368-370`.
- Handle accessors (production path): `Get_Value (Argument_Access)`, `Get_Values`, `Is_Set` (`aclida-cli-arguments.ads:1254, 1261, 1493, 1575`), `Implicit_Count` (`:1082`), `Has_Value` on the constrained families.

### 1.2 `Get_Registry`, `Root_Command.Internal`, `Command_Registry` by value

| file:line | kind | what it does with the value |
|---|---|---|
| `libs/cli/src/aclida-cli-commands-root_command.ads:269` and `.adb:1398-1401` | src | the public function, returns `Command_Registry` by value |
| `libs/cli/src/aclida-cli-commands-root_command.ads:271-274` | src doc | says "a Get_Registry copy (about 9 MB under vss) … overflows (KI-037)" |
| `libs/cli/tests/src/aclida_root_command_tests.adb:140, 908, 933` (139 is a comment) | test | `Has_Root (Root.Get_Registry (R))`, `Get_Command (Root.Get_Registry (R), …)` |
| `libs/cli/tests/src/aclida_help_topic_tests.adb:336` | test | `Get_Command (Root.Get_Registry (R), …)` (argument temp) |
| `libs/cli/tests/src/aclida_run_reset_tests.adb:756` | test | `Regist : constant Command_Registry := Root.Get_Registry (App)` |
| `libs/cli/tests/src/aclida_command_serialization_tests.adb:1713` | test | `Regist := Root.Get_Registry (R)` |
| `libs/cli/src/aclida-cli-commands-root_command-internal.ads:50`, `.adb:13-19` | src | `Copy_Registry (Root; Registry : out Command_Registry)`, `Root.Registry` assigned in place |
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
| bare `--opt` (optional-value option) | `""` (Has_Value False) | `Found => True` with the first declared implicit value; **no** `Found` if no implicit value is declared (nothing is bound, `Bind_Implicit_Values` 5271-5278) | `Is_Set = True`, `Get_Value = implicit value`; the handle cannot tell it from `--opt=<implicit>` |
| repeated `--opt a --opt b` | first node's first value (`a`): first occurrence, regardless of policy | depends on policy (see 2.2) | Single: second bound? no (`root_command.adb:5353-5363`). Repeatable: `Get_Value = a`, `Get_Values = [a,b]`. Last_Wins: `Get_Value = b` (handle reset at `5365-5392`) |

Result: the AST accessor maps **absent, empty and bare to the same `""`**. Under `Last_Wins` the handle returns the last occurrence, the AST accessor the first, and the context mirror the first (see 2.2).

### 2.2 Context mirror and `Last_Wins`

- `Sync_AST_To_Handles` (`root_command.adb:4927`, loop 5307-5431) binds each value to the handle and calls `Mirror` (`5119-5143`) through `Bind_One_Value` (`5148-5240`, `Mirror` at `5233`). Every bound value appends one `Extended_Option` to `Ctx.Options`. Under `Last_Wins` the handle is reset (`Args.Reset`, `5392`) but `Ctx.Options` is **not** trimmed, so both occurrences stay.
- `Find_Option_At_Level` returns the first match (`context.adb:112-126`), so `Get_Option` returns the **first** occurrence under `Last_Wins`.
- `Get_Option_Chain` (`context.adb:282-`) walks every entry, so it returns **superseded** `Last_Wins` values too. The narrower `Options.Get_Option_Chain` (`aclida-cli-command-options.adb:498-517`) copies only the first matching entry.
- `Get_Option (Options package)` = local lookup only (`options.adb:468-477`, "For now, just check local options").
- No test pins the context-level result under `Last_Wins` (grep of `Last_Wins` in `tests/src`: no assertion on `Get_Option`). The behaviour above is from reading the code; the first test that exercises it would confirm it. I did not execute it.

### 2.3 Contracts and proof status

- `AST.Get_Option_Value`, `Has_Option`, `Has_Flag`: no `Pre` / `Post` (`ast.ads:498-504`). Unit is `SPARK_Mode` On. `tools/proof_baseline/cli.txt` has **no** entries for `aclida-cli-parsing-ast.*`, so the recorded baseline has no unproved checks there. This is baseline evidence, not a fresh GNATprove run (not run here).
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
| 1,937,184 | `spark-containers-formal-vectors.adb:1195` `REVERSE_ELEMENTS` (in `aclida-cli-help.adb`) | Section_Group vector instance |
| 1,937,168 | `spark-containers-formal-vectors.adb:1259` `SWAP` (in `aclida-cli-help.adb`) | executed: `Group_Vectors.Swap` in `aclida-cli-help-builder.adb:300, 314` (sort of Section_Group, large element) |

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

Record of 9,000,000 characters, library-level object, `-O3 -gnatn` (the aclida flags):

| shape | frame |
|---|---|
| `procedure Use_In (X : Big)` (mode `in`) | 8 B (by reference) |
| `Use_Out (X : out Big)`, `Use_In_Out` | 8 B (by reference) |
| `Caller_Ref` (passes a library object) | 8 B |
| `Caller_Temp`: `Use_In (Get_Copy)` where `Get_Copy` is a non-inlined function returning `Big` | **9,000,016 B**: the function result becomes a temporary in the caller's frame |
| `Caller_Object`: `Local : constant Big := Get_Copy;` then `Use_In (Local)` | 8 B (not in the frame; placement not verified) |

At `-O0` the same pattern also shows `Make` with a 9 MB frame. Conclusion: `in`-mode parameters are passed by reference; the 9 MB cost comes from **a function result used directly as an argument**, which is exactly the `Get_Registry (Root)` pattern in the seven test call sites.

### 3.5 Limits of this measurement

- Static `.su` numbers are per function, not per call path; the 1 MiB list is not a worst-case stack bound.
- The runtime test covers `--help` and one typical argv per example, not every path.
- Test binaries (`libs/cli/tests`) were **not** built; their registry locals and `Get_Registry` callers are not measured, only inferred from the spike.
- GNAT 15.2.1 here; KI-037 was on 15.1.2.

## 4. Options for (a): accessor states and occurrence policy

Common constraints: `String_Type` only (never `String` / `Unbounded_String`); captured `Argument_Access` / `Flag_Access` handles, no name or index lookup for new public accessors (ADR-0015, FUNC-ECN-010); the `check_execution_context.sh` negative probe requires the name-only `Get_Option (Ctx, Name)` to stay rejected.

### A1: value state on the captured handle (recommended for production)

```ada
type Value_State is (Absent, Empty, Bare, Given);

function State (Argument_Instance : Argument_Access) return Value_State;
--  Absent: Is_Set = False.  Empty: one value "".  Bare: bound from the
--  declared implicit values (FUNC-PARSE-029).  Given: an attached value.
--  The state of the last occurrence under Last_Wins, of the first under
--  Repeatable (the same rule as Get_Value).
```

Implementation sketch: store `Last_State : Value_State := Absent` in `Argument` (`arguments.ads:1486-1489`); set it in `Bind_One_Value`/`Bind_Implicit_Values` (`root_command.adb:5148-5240, 5271-5278`); reset in `Args.Reset`. Contract sketch: `Post => (State'Result = Absent) = not Is_Set (Argument_Instance)`.

- Occurrence returned: first for Repeatable, last for Last_Wins (follows the handle, already consistent with `Get_Value`).
- Migration: additive. No existing call site changes. The new field touches ~5 binder sites and `Reset`.
- SPARK: `arguments.ads` is not in SPARK, so no proof burden; the enum is trivially SPARK-friendly.
- Test that separates the states: four invocations (`prog`, `prog --opt=`, `prog --opt` with an implicit value, `prog --opt v`), plus `prog --opt a --opt=` under Last_Wins → `Empty`.

### A2: X3-typed "require a value" (complement, not a presence accessor)

```ada
function Required_Value (Argument_Instance : Argument_Access) return Option_Value_Result;
--  Option_Value_Result = Aclida.Results instance: Success_Type = String_Type,
--  Error_Type = Aclida.Errors.String_Error (the Parse_Results pattern, types.ads:86-100).
--  Failure: absent, or bare with no implicit value.
```

- Why not as the presence accessor: absence is a valid state of an optional option, not an error. Using X3 for presence makes "absent" a failure and forces callers to branch on the message. ADR-0041 uses X3 for conversion and requirement failures; this is the same shape.
- Occurrence: as A1. Migration: additive. Test: absent → failure with translated message; bare without implicit → failure; empty → success `""`.

### A3: occurrence-index API on the parse tree (for tests, and to retire the by-name accessor)

```ada
type Occurrence_Value_Kind is (Empty_Value, Bare_Value, Attached_Value);
function Occurrence_Count (Tree : Parse_Tree; Name : String_Type) return Natural;
function Occurrence_Kind (Tree : Parse_Tree; Name : String_Type; Index : Positive)
  return Occurrence_Value_Kind
  with Pre => Index <= Occurrence_Count (Tree, Name);
function Occurrence_Value (Tree : Parse_Tree; Name : String_Type; Index : Positive)
  return String_Type with Pre => Index <= Occurrence_Count (Tree, Name);
```

- Policy-free by construction: the caller decides first or last. The AST has no `Last_Wins` knowledge (that lives in binding).
- SPARK: `ast` is SPARK On; the contracts above are provable by the same bounded-vector reasoning already used (`Get_Argument` has `Pre => Index <= Tree.Argument_Count`). Not proved here.
- Migration: 26 test call sites in 3 files; 0 production. Alternative: **delete** `AST.Get_Option_Value` (no production caller; pre-release, so no shim).

### Context-level fix (applies to all three)

Public `Context.Get_Option` returns the first occurrence under `Last_Wins`. Two fixes:

- (i) On a `Last_Wins` replacement, remove the superseded `Ctx.Options` entries of that declaration (`Bind_One_Value` path, `root_command.adb:5365-5392`). Behaviour change for the public API; `Get_Option_Chain` then stops returning superseded values.
- (ii) Add a state field to `Option_Result` (`context.ads:414-417`: `Found`, `Value`) so absent / empty / bare are distinguishable there too.

Conflict tests: `aclida_conflict_resolution_tests.adb` (33 lines), `aclida_execution_context_narrow_tests.adb` (44 lines) cover this and must be updated.

### Option comparison (a)

| | A1 handle state | A2 X3 require | A3 occurrence index | Context fix |
|---|---|---|---|---|
| addresses FG-1 in production | yes | partly (needs A1 to branch) | no (tests only) | yes (public API) |
| honours Last_Wins | yes | yes | caller chooses | after fix (i) |
| distinguishes bare from empty | yes | yes (bare → failure) | yes | after (ii) |
| changes call sites | 0 | 0 | 26 tests | 33 + 44 + 9 + 9 + 8 + 3 + 1 (context test lines) |
| SPARK impact | none | none | contracts on SPARK-On `ast` | none |

## 5. Options for (b): the no-copy registry

Facts used: `in`, `out`, `in out` of a large record are passed by reference (spike 3.4); `Is_Topic_Command` already reads in place; `Copy_Registry` already assigns in place.

### B1: in-place generic seam (recommended)

```ada
generic
   type State is limited private;  --  or a result type
   with procedure Visit (Registry : Aclida.CLI.Command.Command_Registry; S : in out State);
procedure Aclida.CLI.Commands.Root_Command.With_Registry
  (Root : Root_Command_Access; S : in out State);
--  Body: Visit (Root.Registry, S);

--  Query form, small result:
generic
   type Result is private;
   with function Query (Registry : Aclida.CLI.Command.Command_Registry) return Result;
function Aclida.CLI.Commands.Root_Command.Query_Registry (Root : Root_Command_Access) return Result;
```

- No registry escapes; no temporary; reads `Root.Registry` by reference.
- Frame: removes the 9 MB result because no `Command_Registry` is returned. Justified by spike 3.4 (`Caller_Ref`, `Use_In` 8–16 B).
- SPARK: generic formal subprograms are SPARK-compatible. The `Root_Command` body is not in SPARK today, so no proof change. Access-to-subprogram would not be SPARK; this option avoids it.
- Internal seam (T3-10): **absorb.** The help builder can instantiate `With_Registry` once and copy inside the `Visit`, so `Root_Command.Internal` has no remaining reason to exist. Two ways to read a registry becomes one.
- `Get_Registry`: remove (pre-release; AGENTS.md: no deprecation cycle, no `!` marker). 6 test call sites move to `Query_Registry` or `With_Registry`.
- `stack_limit.sh`: keep until the 125 test registry locals move to heap or the new seam (lot L6).

### B2: narrow query functions

`Command_Count (Root)`, `Command_Ids (Root)`, `Get_Command (Root, Id) : Command`, plus existing `Is_Topic_Command`.

- Nothing large is returned except `Command` (about 35 KB under vss: `Command` holds 100 `Option_Def`s; not a KI-037 problem).
- Pro: the simplest public surface. Con: the help builder needs the whole registry snapshot; either many queries or an IR export. Migration: 6 test sites plus the help builder rewrite.

### B3: access-to-constant view

```ada
function Registry_Ref (Root : Root_Command_Access) return access constant Command_Registry;
```

- No copy (returns an access); caller uses `Registry_Ref (Root).all`. Not spike-measured.
- Con: a reference that is invalidated by `Add_Command` and dies with `Root`; the one-reading-path rule and the handle philosophy argue against it for the public API. Acceptable as an internal detail only.

### Comparison (b)

| | B1 generic seam | B2 narrow queries | B3 access-constant |
|---|---|---|---|
| removes 9 MB frame | yes | yes | yes |
| registry escapes | no | no | yes (lifetime) |
| SPARK | generic formals OK | OK | access types: keep off the public spec |
| absorbs `Internal` (T3-10) | yes | no (help builder rewrite) | no |
| `Get_Registry` fate | remove | remove | remove |
| migration | 6 tests + help builder | 6 tests + help builder | 6 tests + help builder |

### What happens to the other pieces

- `Root_Command.Internal`: absorb into B1 (recommended), then delete the unit and its header (T3-10 decision: absorb).
- `tools/stack_limit.sh`: the examples no longer need it (measured, 3.3). It stays for `run-all-backends.sh` and `run_e2e.sh` until the tests stop declaring 125 `Command_Registry` locals. `prove.sh` uses it only for the gnatprove recursion; keep it there, or drop it if gnatprove runs with a larger stack. Decision for the human (Q10).
- The 1.9 MB `Section_Group` swap (`help-builder.adb:300, 314`) and the 9.1 MB unused `Indefinite_Holders` instance (`serialization.ads:402`) are separate follow-ups; the holder frames are never called (KI-037), so they do not contribute to any path, but they still show in `.su` scans.

## 6. Recommendation

- (a): **A1** for the production answer (`State` on the handle, binder-set, `Last_Wins`-aware), **A3** for the parse tree (replace the 26 test call sites; or delete `AST.Get_Option_Value` outright), **Context fix (i)+(ii)**, and use **A2** only for "require a value" call sites. X3 is not the presence type.
- (b): **B1** (`With_Registry` generic seam plus `Query_Registry`), remove `Get_Registry`, absorb `Root_Command.Internal`, keep `tools/stack_limit.sh` until lot L6.

Why not B3: it reintroduces the lifetime question the handle pattern was made to avoid. Why not B2 alone: the help builder needs a snapshot.

## 7. Risks and open questions for the human

Questions (each changes what gets built):

- **Q1 (a):** Should bare be a distinct state on the handle (A1), or is `--opt` defined as its implicit value (FUNC-PARSE-029 today)? The three-state requirement only matters if apps need to know "given bare".
- **Q2 (a):** Under `Last_Wins`, should `Context.Get_Option` return the last occurrence (fix i)? This is a public behaviour change, and `Get_Option_Chain` would stop returning superseded values.
- **Q3 (a):** Replace `Option_Result (Found, Value)` with a state-carrying result? Pre-release, so a breaking change is allowed.
- **Q4 (a):** Delete `AST.Get_Option_Value` (no production caller) or keep it as a test helper (A3)?
- **Q5 (a):** For a "required value" call site, is absence a failure (A2) or a state (A1)?
- **Q6 (b):** B1 (generic seam) or B2 (narrow queries) as the public style?
- **Q7 (b):** Confirm T3-10 = absorb `Root_Command.Internal` into the new seam (my recommendation) rather than keeping it private.
- **Q8 (b):** Confirm `Get_Registry` is removed, not deprecated (pre-release).
- **Q9 (b):** Shrink `Max_Commands` (256) as an independent lever? ADR-0031 note: about 2.2 MB per registry under vss. This is a configuration change, not an API one.
- **Q10 (b):** `tools/stack_limit.sh`: keep for the test harness until lot L6, or accept a larger stack for tests now and delete it earlier?
- **Q11 (docs):** Update KI-037 ("exactly one production call site") and the README's `Get_Option_Values` mention. OK to edit `docs/known-issues.md` in lot L1?
- **Q12 (ops):** The sibling worktrees (`anystring` 1, `umwi` 4, `vss_text` 1) are dirty from other sessions. Who owns them?

Risks:

- Breaking public API (`Get_Registry`, `Option_Result`, `Get_Option_Chain`) for adopters: acceptable pre-release; announce in the CHANGELOG without `!` markers.
- The context mirror change affects 33 + 44 + 9 + 9 + 8 + 3 + 1 test lines; these pin the first-occurrence behaviour indirectly. Expect rewrites, not just new tests.
- B1 relies on GNAT passing `in` records by reference. Measured on GNAT 15.2.1 at `-O0` and `-O3`. A regression would show as a frame increase; gate it with a `.su` check (L5).
- The `.su` list cannot distinguish never-called frames; the L5 gate must scan the executed call paths (or the runtime examples), not only the static list.
- Measurements are not from a full test-suite build (3.5). A passing examples run does not prove the test binaries are safe at 8 MiB.

## 8. Proposed implementation lots (each with a gate)

| lot | scope | size | gate |
|---|---|---|---|
| L1 | decision record: ADR amendment (option state and registry seam); KI-037 text fix; README `Get_Option_Values` fix; the stale `help-builder.adb` comments | S | `gmake validate-reqs` only if requirement files change; `gmake check-workflow`; docs review |
| L2 | parse tree: replace `AST.Get_Option_Value` with A3 (or delete), migrate 26 test call sites; distinguishing test for the four states | S | CLI suite on `standard` and `vss` (`gmake test`, vss binary); `tools/prove.sh cli` shows no new unproved checks in `aclida-cli-parsing-ast` |
| L3 | handle state (A1): `Last_Wins`/`Repeatable`/`Bare`/`Empty` tests; binder sets and resets the state | M | CLI suite on `standard`, `uxstring`, `vss`; `check_execution_context.sh` still rejects `Get_Option (Ctx, Name)` |
| L4 | context mirror fix (i) and `Option_Result` state (ii); update conflict tests | M | CLI suite on all backends; `check_execution_context.sh`; coverage on changed bodies (`gmake check-coverage`) |
| L5 | registry seam: `With_Registry` / `Query_Registry` (B1); remove `Get_Registry`; help builder moves to the seam; delete `Root_Command.Internal`; 6 test call sites migrate | M | help stack-probe tests pass at 8 MiB; examples re-run with `run-examples` at `ulimit -s 8192` (no overflow); `.su` scan of executed help/run paths shows no frame over 1 MiB except the holder instances |
| L6 | tests: move 125 `Command_Registry` locals to the heap or the seam; drop `stack_limit.sh` from `run-all-backends.sh` and `run_e2e.sh` (keep `prove.sh` if still needed) | M | `run-all-backends.sh` on all backends with the default 8 MiB stack |
| L7 (follow-up) | `Section_Group` sort (`help-builder.adb:300, 314`) and the unused `Indefinite_Holders` instance (`serialization.ads:402`) | S | `.su` scan; help output golden tests |

Order: L1 (human decides Q1–Q8 first) → L2 → L3 → L4 → L5 → L6. L7 optional.

Commit: `docs(t3-8): study of the accessor states and the no-copy registry` (docs only; no code change in this lot).
