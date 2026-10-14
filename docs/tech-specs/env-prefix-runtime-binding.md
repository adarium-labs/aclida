# Technical Specification: Environment Prefix Runtime Binding

**Requirements:** REQ-ENVPREF-001, REQ-ENVPREF-002
**Cross-referenced (Approved, unchanged):** FUNC-SHELL-002-A..H, FUNC-ENV-004, REQ-IRJSON-006, FUNC-HELP-010
**Roadmap ID:** ENV-PREFIX-RUNTIME-BINDING (tier T3)
**Date:** 2026-09-24
**Status:** Implemented (roadmap ENV-PREFIX-RUNTIME-BINDING done)

> DESIGN document — informs Phase-3 code, not Ada source. All identifiers below were
> verified against source on 2026-09-24 (file/line anchors in the body). No public API
> changes: the feature is realized as one new body-local binding driver plus a
> single-point-of-truth refactor in the help builder.

---

## 1. Overview

`Root.Env_Prefix` (via `Set_Env_Prefix`, `aclida-cli-commands-root_command.ads:821`)
is currently *annotation-only*: help renders derived `[env: NAME]` names
(`aclida-cli-help-builder.adb`, inline logic at ~L320-367 and ~L864-929), the Command IR
JSON dump emits them (`Feed_Env_Name`, `aclida-cli-command-serialization.adb:203-211`,
calling `Env.Resolve_Effective_Name`), but **the run pipeline never reads env vars for
options/arguments/flags** — `Resolve_Effective_Name` is dead code at runtime.

This feature closes that gap in two moves:

1. **Runtime binding** (REQ-ENVPREF-001): a new body-local phase
   `Bind_Option_Env_Bindings` in `Aclida.CLI.Commands.Root_Command`'s run pipeline
   (step 7.4.5, between CLI value sync and provider binding) consults the environment
   for every still-`Unset` registered entity whose effective env name resolves
   non-empty, stamping `Value_Source.Environment` so the later provider/default phases
   skip it (FUNC-SHELL-002-C precedence: CLI → Environment → Configuration_Provider → Default).
2. **Single source of truth** (REQ-ENVPREF-002): both inline derivation blocks in the
   help builder are replaced by calls to
   `Aclida.CLI.Environment.Resolve_Effective_Name` — the exact function the runtime
   (new phase) and the IR dump already use.

Semantics are NOT redefined: FUNC-SHELL-002-A..H remain normative. Standalone
`Environment_Variable` entities keep their explicit-name-only binding
(`Bind_Env_Entities`, FUNC-ENV-001/004) — prefix derivation SHALL NOT apply to them.

## 2. Affected Packages

| Package | File(s) | Change |
|---|---|---|
| `Aclida.CLI.Commands.Root_Command` | `aclida-cli-commands-root_command.adb` | Add body-local `Bind_Option_Env_Bindings` (modelled on `Bind_Config_Providers`, ~L2420); call it as run-pipeline step 7.4.5 (~L2915 area). **No `.ads` change.** |
| `Aclida.CLI.Help.(Builder)` | `aclida-cli-help-builder.adb` | Replace both inline derivation blocks (~L320-367, ~L864-929) with `Env.Resolve_Effective_Name` calls. Adds `with Aclida.CLI.Environment` (leaf package, cycle-free by design). |
| `Aclida.CLI.Environment` | — | **Reused unchanged.** `Resolve_Effective_Name`, `Derive_Env_Name`, `Read`, `Decode_Multi_Value` already exist (`aclida-cli-environment.adb`, spec `:189/:116/:133/:162`). |
| `Aclida.CLI.Value_Source` | — | **Reused unchanged.** `Unset / CLI / Environment / Configuration_Provider / Default`. |
| `Aclida.CLI.Arguments` | — | **Reused unchanged.** `Get_Env_Name`, `Is_Env_Explicit`, `Get_Long_Name`, `Has_Allow_Empty_Env`, `Is_Sensitive`, `Is_Variadic`, `Add_Value_From_String`, `Set_Value_Source`, `Get_Value_Source`. |
| Tests | `libs/cli/tests/src/aclida_env_mapping_tests.adb`, `aclida_help_tests.adb`, `aclida_command_serialization_tests.adb` (+ new file, §10) | New REQ-ENVPREF-001 runtime cases; REQ-ENVPREF-002 regression guards. |

## 3. Type Design

**No new types.** The feature exclusively composes existing types:

* `Aclida.CLI.Environment.Env_Reading` / `Env_Source` (`Unset / Empty / Present`) —
  the POSIX-distinction discriminator (FUNC-SHELL-002-F, FUNC-ENV-004). No new
  three-state type is introduced (explicitly required by FUNC-ENV-004).
* `Aclida.CLI.Value_Source` — precedence stamp. The new phase only ever stores
  `Environment`.
* `Env.Resolve_Effective_Name (Long_Name, Prefix, Env_Name, Env_Is_Explicit) return String_Type`
  — the single name-resolution function (spec at `aclida-cli-environment.ads:189`,
  body `:115-128`): explicit mapping wins; else `Derive_Env_Name (Long_Name, Prefix)`
  when both long name and prefix are non-empty; else `Empty_String`.

### Pipeline integration (text diagram — current → new)

```
Run_With_Argv (root_command.adb, step 7 area)
  7.3/7.4   Sync_AST_To_Handles        stamps Value_Source.CLI on argv-matched handles   [unchanged]
  7.4.1     unknown-collector copy                                                        [unchanged]
  7.4.5     Bind_Env_Entities         standalone env entities, explicit names ONLY        [unchanged, renumbered 7.4.6]
  7.4.6     Bind_Config_Providers     Unset-only, first-Found-wins                        [unchanged, renumbered 7.4.7]
  7.4.7     Apply_Defaults            Unset-only, Default_Count > 0                       [unchanged, renumbered 7.4.8]
```
becomes

```
Run_With_Argv (root_command.adb, step 7 area)
  7.3/7.4   Sync_AST_To_Handles        Value_Source.CLI on argv-matched handles
  7.4.1     unknown-collector copy
  7.4.5     Bind_Option_Env_Bindings   NEW — option-bound env phase (this feature)
                                       @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-C)
  7.4.6     Bind_Env_Entities          standalone entities, explicit names only (unchanged)
  7.4.7     Bind_Config_Providers      Unset-only (unchanged)
  7.4.8     Apply_Defaults             Unset-only (unchanged)
  ...       7.6 Validate / 7.7 relationships / aggregate exit
```

Insertion **before** `Bind_Env_Entities` (rather than after) is positionally free —
the two phases iterate disjoint entity sets (`Root_Cmd.Custom_Args` vs
`Root_Cmd.Env_Entities`) — and keeps renumbering churn local to the three step
comments. Provider/default phases need no change: they are `Unset`-gated, so an
entity bound by the env phase is skipped automatically (precedence slot 2 filled).

### Data flow (per entity in `Root_Cmd.Custom_Args`)

```mermaid
flowchart TD
    Entity["Entity (Argument_Access, Value_Source = Unset after CLI)"]
    Resolve["Effective := Env.Resolve_Effective_Name (Get_Long_Name (Entity), Root.Get_Env_Prefix (Root_Cmd), Get_Env_Name (Entity), Is_Env_Explicit (Entity))"]
    NoMap["skip: no mapping, derivation disabled; then providers, then defaults"]
    Read["Reading := Env.Read (Effective)"]
    Unset["skip, leave Unset (FUNC-SHELL-002-F)"]
    EmptySkip["skip, leave Unset (FUNC-SHELL-002-F)"]
    EmptyBind["bind Reading.Value: the empty string passes conversion if the type accepts it (FUNC-ENV-004 mirror)"]
    Present["bind Reading.Value"]
    Variadic["Is_Variadic: Values := Env.Decode_Multi_Value (Reading.Value, ':'); one Add_Value_From_String per element, order preserved"]
    FlagCase["Flag: Add_Value_From_String ignores the value, flag presence semantics"]
    Single["else: single Add_Value_From_String"]
    Failure["Add_Value_From_String raises Constraint_Error on conversion failure: caught here, Val.Add_Error, aggregate (never raised outward)"]
    Success["on success: Value_Source := Environment"]
    Next["Bind_Config_Providers (sees Environment, skips), then Apply_Defaults (sees Environment, skips)"]
    Entity --> Resolve
    Resolve -->|"Effective = Empty_String"| NoMap
    Resolve -->|"otherwise"| Read
    Read -->|"Reading.Source = Unset"| Unset
    Read -->|"Empty and not Has_Allow_Empty_Env"| EmptySkip
    Read -->|"Empty and Has_Allow_Empty_Env"| EmptyBind
    Read -->|"Present"| Present
    Present --> Variadic
    Present --> FlagCase
    Present --> Single
    Variadic --> Failure
    FlagCase --> Failure
    Single --> Failure
    Variadic --> Success
    FlagCase --> Success
    Single --> Success
    Success --> Next
    Unset --> Next
    EmptySkip --> Next
    EmptyBind --> Next
```

## 4. Interface Design

### 4.1 New body-local driver (`root_command.adb`, placed next to `Bind_Config_Providers`)

```ada
   --  Option-bound environment variable binding driver
   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-C)
   procedure Bind_Option_Env_Bindings
     (Root_Cmd : Root_Command_Access; Validation_Errors : in out Val.Aggregate_Result);
```

Shape mirrors `Bind_Config_Providers` exactly (`root_command.adb:2420-2490`):

```ada
   procedure Bind_Option_Env_Bindings
     (Root_Cmd : Root_Command_Access; Validation_Errors : in out Val.Aggregate_Result) is
      use type Aclida.CLI.Value_Source.Value_Source;
   begin
      for J in 1 .. Root_Cmd.Custom_Args.Count loop
         declare
            Entity    : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
         begin
            if Args.Get_Value_Source (Entity) = Aclida.CLI.Value_Source.Unset then
               declare
                  Effective : constant String_Type :=
                    Env.Resolve_Effective_Name
                      (Long_Name       => Args.Get_Long_Name (Entity),
                       Prefix          => Root.Get_Env_Prefix (Root_Cmd),
                       Env_Name        => Args.Get_Env_Name (Entity),
                       Env_Is_Explicit => Args.Is_Env_Explicit (Entity));
               begin
                  if String_Types.Length (Effective) > 0 then
                     ...  -- Env.Read + Present/Empty handling per §3 data flow
                  end if;
               end;
            end if;
         end;
      end loop;
   end Bind_Option_Env_Bindings;
```

### 4.2 Decisions per design question

| # | Question | Decision | Rationale |
|---|---|---|---|
| 1 | Phase placement | New body-local `Bind_Option_Env_Bindings` between `Sync_AST_To_Handles` and `Bind_Env_Entities`; **not** an extension of `Bind_Env_Entities` | Keeps the standalone-entity driver (FUNC-ENV-00x path) untouched — zero regression surface there; iteration shape copies `Bind_Config_Providers` (recommended because it preserves the standalone binding path verbatim) |
| 2 | Name resolution | One `Resolve_Effective_Name` call per entity, per §4.1 | That call is itself REQ-ENVPREF-002's mandated function; no second derivation site is allowed anywhere |
| 3 | Prefix normalization | **Do NOT normalize in `Set_Env_Prefix`.** Keep verbatim storage | REQ-IRJSON dump emits `Env_Prefix` verbatim (`x-aclida-env-prefix`); set-time normalization would change dump output for lowercase prefixes and surprise existing callers. `.ads` already documents "accepted but may produce unresolvable names". After the REQ-ENVPREF-002 refactor, runtime/help/dump all agree whatever the prefix — the inconsistency class is eliminated by the shared function, not by prefix health-checks |
| 4 | Flags | Treat like any entity: Present (or Empty + `Has_Allow_Empty_Env`) → `Add_Value_From_String`, stamp `Environment` | `Flag.Add_Value_From_String` (`arguments.adb:287-294`) ignores the value and sets `Set := True` — this *is* presence semantics; no `Boolean_Presence_Environment_Variable` special-casing needed (that class is for standalone entities) |
| 4b | Positional `Argument`s | Included, same path (derivation needs a name to exist — `Get_Long_Name` returns `Empty_String` only for truly unnamed positional entities, in which case resolution is `Empty_String` and the skip is harmless) | REQ-ENVPREF-001 says "every Option, Argument, and Flag entity" |
| 5 | Variadic | `Env.Decode_Multi_Value (Reading.Value, ':')` + per-element `Add_Value_From_String` | Identical to `Bind_Env_Entities` variadic arm (`root_command.adb:2316-2338`); `:` is the established multi-value delimiter (FUNC-PARSE-015); no whitespace splitting, no `++` semantics (FUNC-SHELL-002-H) |
| 6 | Scope | All `Root_Cmd.Custom_Args` entries regardless of declaring `Command_Id` — same as `Bind_Config_Providers` / `Apply_Defaults` / step 7.6 | Consistency over optimization: those phases already bind globally, and `Effective = Empty_String` naturally skips non-matching entities. Mirroring the neighbours avoids a third scoping policy to reason about |
| 7 | Help builder | Replace both inline blocks with `Resolve_Effective_Name`; keep `Build_Annotations` signature | §4.3 below |
| 8 | Example `env_mapping` | No functional change needed (already calls `Set_Env_Prefix ("MYAPP")`); refresh README/comments to state that env vars are now **read at runtime** | Runtime was a no-op before; user-facing doc must not promise more than the code does |

### 4.3 Help builder refactor (REQ-ENVPREF-002, exact edits)

In `Build_Annotations` (`aclida-cli-help-builder.adb:320-367`), replace the
`Has_Explicit or else Has_Prefix` guard + ~30-line derivation loop with:

```ada
      --  4. Env annotation — explicit or prefix-derived, via the single
      --     resolution point (REQ-ENVPREF-002; runtime agreement REQ-ENVPREF-001).
      declare
         Effective : constant String_Type :=
           Env.Resolve_Effective_Name
             (Long_Name       => Args.Get_Long_Name (Arg),
              Prefix          => Env_Prefix,
              Env_Name        => Args.Get_Env_Name (Arg),
              Env_Is_Explicit => Args.Is_Env_Explicit (Arg));
      begin
         if String_Types.Length (Effective) > 0 then
            declare
               Ann : Annotation (Annot_Env);
            begin
               Ann.Env_Name     := Effective;
               Ann.Is_Sensitive := Args.Is_Sensitive (Arg);
               Ann.Allow_Empty  := Args.Has_Allow_Empty_Env (Arg);
               Ann.Hide_Name    := Hide_Env_Name;
               ...  -- append as today
            end;
         end if;
      end;
```

Same substitution in `Section_Environment_Variables` Pass 1
(`aclida-cli-help-builder.adb:875-929`): `E.Left_Column := Effective` where
`Effective` is the `Resolve_Effective_Name` result for `A`, `Env_Prefix`.

**Output compatibility:** for every configuration with an uppercase prefix or with
explicit `Set_Env_Name` mappings (all existing tests use prefix `"MYAPP"`, e.g. `aclida_help_tests.adb:1123`), the output is byte-identical: the inline version
upper-cases the whole concatenation `PREFIX_long-name`, which equals
`PREFIX & "_" & derived(Long_Name)` whenever `PREFIX` is already uppercase. The
only observable change is for a **lowercase** prefix: help previously showed
`MYAPP_FOO` while the dump/runtime produce `myapp_FOO`; after the refactor help
agrees with the dump and the runtime. That agreement (not preservation of a
disagreement) is the requirement's point — record in the change log message.

## 5. SPARK Strategy

* **Zero spec deltas.** The `.ads` files of `Environment`, `Arguments`,
  `Root_Command`, `Value_Source` are untouched; only `.adb` bodies change.
* All modified units are already `pragma SPARK_Mode (Off)` at file level
  (`aclida-cli-environment.ads:52` — env boundary; `root_command.adb` run pipeline;
  `aclida-cli-help-builder.adb`). No proven unit is touched; the 77 lexer proofs and
  existing `Environment` Silver postcondition (`Resolve_Effective_Name`) are unaffected.
* No new loop invariants or contracts: the new body-local driver is plain SPARK-Off
  Ada, following `Bind_Config_Providers`.
* `gnatprove` after implementation must show the same proven baseline as before
  (regression, not new goals).

## 6. Dependencies

* No new crates, no new `with` chains beyond one `with Aclida.CLI.Environment;`
  added to `aclida-cli-help-builder.adb` (leaf package, no cycle — designed for this
  per its header notes).
* Environment access stays behind `String_Types.Environment` (`Get_Env`/`Env_Exists`);
  Aclida never calls `Ada.Environment_Variables` in library code (existing rule).
* All public strings remain `String_Type` (anystrings); no `'-'`-literal assumptions —
  the only character constants are built as `Character_Type'Val (Character'Pos ('-'))`
  inside `Derive_Env_Name`, already backend-portable.

## 7. Error Handling

* **Result pattern throughout.** `Add_Value_From_String` on typed arguments raises
  `Constraint_Error` on conversion failure (e.g. invalid integer text,
  `aclida-cli-types-constrained-integers.adb:565-570`); the binding site catches
  `when E : others` and routes it into the aggregate, exactly like
  `Bind_Env_Entities` and `Bind_Config_Providers`. Nothing is raised outward; the
  run continues; the aggregate later produces "Validation failed:" + `Exit_Usage_Error`
  (`root_command.adb:3038-3050`). Malformed env values are never silently discarded
  (FUNC-SHELL-002-D, FUNC-ENV-003).
* Message shape mirrors `Bind_Env_Entities`:
  `Val.Add_Error (Validation_Errors, To_String_Type ("Env ") & Effective & To_String_Type (": ") & ...)`.
* **Sensitive redaction (FUNC-SHELL-002-G):** the raw value must not appear in
  diagnostics. The default exception text embeds the raw value
  (`"Invalid integer value: '<RAW>' ..."`), so when `Args.Is_Sensitive (Entity)` the
  new phase emits the FUNC-SHELL-002-G-sanctioned fixed phrasing instead:
  `"Env " & Effective & ": value is set but failed validation"` — the env variable
  *name* is fine to reveal (help shows it too, per FUNC-SHELL-002-E/G), the *value* is
  not. Non-sensitive entities keep the exception message.
* **Standalone-path gap (out of scope, recorded):** `Bind_Env_Entities`
  (`root_command.adb:2300-2306`) writes the raw exception message without a sensitive
  check. The standalone entity surface is FUNC-ENV-* governed and its `Boolean_Presence`
  arm synthesizes "true"/"false" (no raw value). Changing it is one line if a review
  wants full FUNC-SHELL-002-G parity, but it is not required by REQ-ENVPREF-001/002
  and intentionally deferred to keep the bugfix ring minimal (§8, R-3).

## 8. Risks and Open Questions

| # | Risk / Question | Mitigation |
|---|---|---|
| R-1 | IR dump byte-stability (REQ-ENVPREF-002 regression guard) | Serialization files (`Feed_Env_Name` + golden fixture `aclida_command_serialization_tests.adb:266`) are untouched by this feature. Golden test runs unchanged before/after; no code path in `command-serialization.adb` is modified |
| R-2 | Help goldens | Only lowercase-prefix help output can change (now agreeing with runtime/dump). Existing help tests use uppercase prefixes/`explicit` names; run full help suite to confirm zero diffs |
| R-3 | `Bind_Env_Entities` lacks the sensitive check (pre-existing) | Documented gap in §7; candidate one-line follow-up if a later review wants FUNC-SHELL-002-G parity on the standalone path |
| R-4 | Lowercase prefix could produce names POSIX rejects (e.g. `myapp-foo_FOO` if the prefix itself contains hyphens) | Pre-existing documented semantics ("accepted but may produce unresolvable names"); unchanged. The runtime now merely agrees with help/dump. No validation added — that would be a new behavior not required by any Approved requirement |
| R-5 | Stamp on partial variadic failure (existing `Bind_Env_Entities` variants stamp `Environment` even if some elements failed conversion) | Mirror exactly — consistency with the standing behavior; per-element errors still land in the aggregate, so validation fails regardless |
| R-6 | Ordering: entity consumed by two phases? | Impossible — phases are `Unset`-gated; env stamp precedes providers/defaults by call order |
| R-7 | Multi-backend portability of the new code | The driver adds no new character literals or backend-specific calls; `String_Types."="`/`Length` only. Validate once under `uxstring` + one wide backend per project rule |

## 9. Framework Survey

| Framework | Prefix mechanism | Where consulted | Sources stamping | Notable patterns / pitfalls |
|---|---|---|---|---|
| **clap** (Rust, `clap_builder`) | **None built-in.** `Arg::env("NAME")` takes an explicit `OsStr` name only; the "APP_OPTION" convention is user-side | Parser phase `add_env` (`parser/parser.rs:1406-1431`): after parsing, iterates every arg, **skips args already present in the matcher** (CLI wins), routes the raw env value through the same `react` pipeline | `ValueSource::EnvVariable` enum next to `CommandLine`/`DefaultValue` (`value_source.rs`); `is_explicit()` covers `CommandLine` and `EnvVariable` | Same shape we adopt: presence-gated post-parse pass + shared conversion + source stamp. Pitfall they solved: env runs *inside* parsing errors (`ClapResult`), so env values produce the identical error surface as typed CLI input |
| **click** (Python) | `Context(auto_envvar_prefix=...)`; **normalizes the prefix at Context construction**: `upper()` + `replace("-", "_")`, and child commands inherit `parent_prefix + "_" + INFO_NAME.upper()` (hierarchical) (`core.py:409-421`) | `Parameter.consume_value` (`core.py:~2296-2334`): order **COMMANDLINE → ENVIRONMENT → DEFAULT_MAP → DEFAULT**, with `ParameterSource` per parameter; `resolve_envvar_value(ctx)` derives `AUTO_ENVVAR_PREFIX + "_" + NAME.upper()` per parameter | `ParameterSource.ENVIRONMENT` | Closest analog to our full chain. `value_from_envvar` splits multi-value env strings on the type's delimiter for `nargs != 1` (our `Decode_Multi_Value`, FUNC-SHELL-002-H). Prefix normalization at **set time** is click's choice — we deliberately do NOT copy it (§4.2 #3) because our IR dump emits the prefix verbatim |
| **cobra** (Go) | Zero parser-level env support: delegated to Viper (`viper.AutomaticEnv()`, `viper.SetEnvPrefix("PREFIX")` + `SetEnvKeyReplacer(".", "_")`) | **Lazy, at `Get` time** — values resolved when the handler reads them, not during parse; no per-flag presence bookkeeping | None — Viper has no per-flag source enum; precedence comes from Viper's `Get` ordering (flag > env > config > key/value store > default) | The contrary pattern: cobra has nothing to refactor because binding does not exist. Shows the niche is real (no mainstream Go CLI parses env in the parser), but the bind-time model (clap/click) is the one our architecture already chose via `Value_Source` |
| **picocli** (Java) | None (no env-prefix or env binding) | Only via a user-supplied `IDefaultValueProvider` callback invoked during `parse` | Source recorded indistinguishably from a declared `defaultValue` | Same provider-slot concept as our `Configuration_Provider` (FUNC-SHELL-003); env is not a first-class slot, users roll their own |
| **optparse-applicative** (Haskell) | None | — | — | Pure CLI combinator; confirms env is a peripheral concern in the surveyed set |

Take-aways informing this design:

1. clap's *post-CLI, Unset-gated, shared-conversion, source-stamping* pass is the
   consensus shape and what FUNC-SHELL-003's provider slot was designed around —
   our `Bind_Option_Env_Bindings` slots into it without touching the contract (§3 diagram).
2. click's need for `ParameterSource` = our existing `Value_Source`; nothing to invent.
3. The one place a framework pays for a bad decision is prefix normalization:
   click upper-cases at store time but then has *no dump surface* to stay consistent
   with. We have three built-in consumers of `Env_Prefix` (help, IR dump, runtime), so
   storing verbatim + routing every consumer through `Resolve_Effective_Name` is the
   only combination that keeps them mutually consistent (REQ-ENVPREF-002).

## 10. Test Plan (mapped to requirement acceptance)

Existing env-var test suites: `aclida_env_mapping_tests.adb` (prefix/derivation),
`aclida_help_tests.adb` (annotations), `aclida_command_serialization_tests.adb`
(dump goldens). Pattern: tests mutate the real process environment with
`Ada.Environment_Variables` `Set`/`Clear` (established, e.g.
`aclida_help_tests.adb:1152-1167`, `aclida_environment_tests.adb:92-160`); Aclida-side
API calls still use `String_Type` only.

**REQ-ENVPREF-001 cases** (extend `aclida_env_mapping_tests.adb` + new
`aclida_env_prefix_runtime_tests.ad[bs]`):

| Test | Verified acceptance |
|---|---|
| PrefixConfig + EnvVarPresent + OptionAbsent → Option bound, `Get_Value_Source = Environment` | REQ-ENVPREF-001 main bullet |
| EnvVarPresent + OptionOnArgv → CLI wins; env not read (option value = CLI value) | FUNC-SHELL-002-C point 1 |
| EnvVarUnset → Option remains `Unset` after phase | REQ-ENVPREF-001 |
| EnvVarSetToEmpty without `Allow_Empty_Env` → treated as unset; with `Set_Allow_Empty_Env (True)` (string option) → binds `""` | FUNC-SHELL-002-F |
| Explicit `Set_Env_Name` wins over derivation even with prefix configured | FUNC-SHELL-002-B + FUNC-SHELL-002-A |
| Empty prefix → phase is a no-op (entity falls to provider, then `Default` stamped when Default_Count > 0) | REQ-ENVPREF-001 (fallback chain) |
| Malformed value on integer option → aggregate Result error, source-attributed message `Env APP_PORT: ...`; handler not dispatched; `Exit_Usage_Error` | FUNC-SHELL-002-D |
| Sensitive integer option, malformed env → message contains env **name**, not the value | FUNC-SHELL-002-G |
| Variadic option, env `"a:b:c"` → three values in order; value source Environment | FUNC-SHELL-002-H |
| Flag + present env → flag `Is_Set` true, source Environment; flag + unset env → still unset | §4.2 #4 |
| Standalone `Add_Environment_Variable` entity with only prefix-configured root and no explicit name → NOT bound by the new phase (explicit-name-only preserved) | Entity-class exclusion |
| Argument (positional, named) + prefix → derived-name binding | §4.2 #4b |
| Provider slot drop-back: env present ⇒ `Value_Provider.Lookup` NOT called for that entity | FUNC-SHELL-002-C point 3 gate |

**REQ-ENVPREF-002 cases** (extend `aclida_help_tests.adb`, keep
`aclida_command_serialization_tests.adb` golden green):

| Test | Acceptance |
|---|---|
| Help `[env: NAME]` for derived mapping equals `Resolve_Effective_Name` output, prefix configured | (b) help annotation |
| Help Environment-Variables section Pass-1 entries equal `Resolve_Effective_Name` output (explicit + derived) | (b) section |
| IR dump golden test unmodified and passing before/after refactor | (c) + byte-stability guard |
| New unit test asserting `Section_Environment_Variables` Pass-1 name = runtime-resolved name the binder actually read (same fixture: prefix + env var present → bound) | "runtime binding agrees with the names annotated in help" |

**Suites to run:** at minimum the `standard` backend plus one wide backend plus
`uxstring`, per the backend-portability rule; plus `alr exec -- gnatprove -P aclida_cli.gpr`
(baseline, no new goals).

## 11. Implementation Notes for Phase 3

* Code locations: `root_command.adb` — new procedure after `Bind_Config_Providers`
  (~L2490), new call at old line ~2915, renumber the three step comments (7.4.5→7.4.6
  etc.). `help_builder.adb` — two blocks (~L320-367, ~L875-929) + one `with`.
* Add `@relation(REQ-ENVPREF-001)` to `Bind_Option_Env_Bindings`;
  `@relation(REQ-ENVPREF-002)` to the refactored help blocks (comment-level only).
* Keep every literal passed to overloaded subprograms qualified
  (`To_String_Type (": ")` etc.), per the backend-portability checklist.
* Update `libs/cli/examples/env_mapping` README/comments (§4.2 #8) — behavior now
  differs from pre-feature (env vars actually consulted at runtime).
