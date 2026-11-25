# Technical Specification: Command IR JSON Dump (`__dump-registry`)

**Requirements:** REQ-IRJSON-001..REQ-IRJSON-021 (`docs/requirements/02-functional/cli/command-ir-json-dump.sdoc`, Implemented)
**Decisions:** ADR-0023 (pivot-first export), ADR-0033 (dialect `aclida-2`, supersedes ADR-0023 point 1 and the 1024 convention)
**Roadmap:** COMMAND-IR-JSON-DUMP (T3)
**Date:** 2026-09-24 (initial), updated 2026-10-03 for ADR-0033
**Status:** Implemented (dialect `aclida-2`)

---

## 1. Overview

This feature turns the current Command IR — `Aclida.CLI.Command.Command_Registry` plus the
rich per-argument metadata and application-wide state held by `Root_Command` — into a
single, deterministic, lossless JSON document:

* A library package **`Aclida.CLI.Command.Serialization`**
  (`libs/cli/src/aclida-cli-command-serialization.ads/.adb`) with primary entry point
  `Serialize_To_JSON (Input : Dump_Input)` (REQ-IRJSON-001).
* A hidden built-in root subcommand **`__dump-registry`** that prints the document to
  standard output and exits 0, mirroring the existing `__complete` pattern (REQ-IRJSON-008).
  Its handler `Handle_Dump_Registry` (`aclida-cli-commands-root_command.adb`) builds the feed.

Key non-goals (fixed by the requirements): JSON only, no YAML; hand-rolled emitter,
zero new dependencies; plain strings (no TranslatableText); SPARK level NONE; no
dependency on `Root_Command` from the serialization package (dependency direction is
strictly downward).

**Authoritative document shape.** The emitted document is a valid OpenCLI 0.1 document
plus the Aclida superset (`existing/spec-cli/schema-delta.md` annex; worked example
`existing/spec-cli/examples/aclida-showcase.yaml`, 116/116 on the workbench conformance
matrix; base schema `existing/spec-cli/open-cli/schema.json` `$defs`: `Command`,
`Option`, `Argument`, `ExitCode`, `Arity`, `Metadata`). The dialect rule of ADR-0033 §1
governs every key:

1. a key is **unprefixed only if OpenCLI 0.1 defines it with the same meaning**
   (`opencli`, `info.title|summary|description|version|contact|license`, `command`,
   `commands`, `name`, `aliases`, `description`, `hidden`, `options`, `arguments`,
   `required`, `arity`, `acceptedValues`, `group`, `recursive`, `exitCodes`, `metadata`,
   `interactive`, `conventions`); the envelope marker `schema` is the single exception;
2. every other key of an OpenCLI object is `x-aclida-<kebab-case>` (the kebab-case of
   the annex's camelCase proposal name);
3. keys **inside** an `x-aclida-*` value are camelCase (`defaultHint`, `caseInsensitive`).

## 2. Affected Packages

| Package / file | Change |
|---|---|
| `Aclida.CLI.Command.Serialization` (`aclida-cli-command-serialization.ads/.adb`) | IR→JSON emitter (this spec) |
| `Aclida.CLI.Commands.Root_Command` (`aclida-cli-commands-root_command.ads/.adb`) | `Add_Builtin_Dump_Subcommand`, `Builtins.Dump_Id`, `Handle_Dump_Registry` (feed construction, §4.4), `Should_Early_Exit` first-token check |
| `Aclida.CLI.Arguments` | `Get_Type_Info` dispatching primitive (+ `Type_Info` record), `Default_Count` / `Get_Default_Value`, overridden by each constrained-type generic (ADR-0033 §5; no behaviour change) |
| `Aclida.CLI.Validation.Condition_Interface` / `Typed_Rules` | `Describe` primitives on condition/effect nodes (closed `Descriptions.Description`, built with operation-specific constructors), `Typed_Rule.Origin` set by each helper (ADR-0033 §9; no evaluation change) |
| `libs/cli/tests/src/aclida_command_serialization_tests.ads/.adb` | AUnit suite (goldens), registered in `aclida_cli_tests.adb` |
| `libs/docgen` (`aclida-doc`) | consumer: strict `aclida-2` gate, reader for the new keys, derivations (§4.6) |

Help/completion hidden-exclusion paths keep `__dump-registry` out automatically because it
is registered via `Set_Hidden` (REQ-IRJSON-008).

## 3. Type Design

### 3.1 Supplemental feed — decision D1: *handles, not snapshots*

The rich facets (`aliases`, `hidden`, `deprecated`, `sensitive`, `required`, defaults,
completion hints, typed-value facts, `group`, negation, explicit `Env_Name`,
`Allow_Empty_Env`, category, inheritance, value surface) live on the `Abstract_Argument`
hierarchy, not in the registry's parser-level `Option_Def`. Two candidate shapes were
weighed:

* **(a) Plain data snapshot** — a record of copied field values per argument.
* **(b) Handle feed** — `(Command_Id, Argument_Access)` pairs; the serializer extracts
  facets through the public `Aclida.CLI.Arguments` API.

**Decision: (b).** Rationale: lossless by construction (the `Arguments` API is the single
source of truth for argument facets — any facet added later is picked up without an API
change); zero field copying; no drift between snapshot logic and the argument classes;
the dependency stays downward (`Serialization → Arguments`, never `→ Root_Command`).
Accessors used by the emitter: `Get_Name`, `Get_Description`, `Is_Required`, `Is_Hidden`,
`Get_Arity`, `Get_Group_ID`, `Get_Long_Name`/`Get_Short_Name`,
`Is_Deprecated`/`Get_Deprecation_Message`, `Is_Sensitive`, `Has_Allow_Empty_Env`,
`Is_Env_Explicit`, `Get_Env_Name`, `Get_Value_Hint`, `Get_Completion_Provider`,
`Get_Default_Value_As_String` (flags), `Default_Count`/`Get_Default_Value`,
`Get_Default_Hint`, `Get_Allowed_Values_Description`, `Get_Type_Info`, `Get_Category`,
`Is_Inheritable`, `Is_Optional_Value`, `Get_Implicit_Value_As_String`, `Get_Delimiters`,
`Get_Word_Capture`, `Effective_Occurrences`, `Has_Default_Value_Hidden`,
`Has_Negation_Suppressed`, `Is_Flag`, `Is_Argument` (positional vs option/flag).

The other feed tables (all unbounded vectors except the argument, exclusion and author
tables) carry the facts that are not argument facets: standalone environment entities
(`Environment_Entry`, with the entity's handle), examples, root metadata, hooks
(`Hook_Feed_Entry {Point, Priority, Command_Id}`), value providers, shortcut providers,
root constraints (`Typed_Rule`), built-in command Ids, the built-in help flag's long name,
and the application-wide settings (`Epilogue`, `Unknown_Mode`, `Collected_Warning`,
`Conflict`, `Shortcuts_Enabled`, `Default_Occurrences`).

### 3.2 Envelope and object shapes (decisions D5, D6)

All member orders below are fixed (golden-pinned, REQ-IRJSON-010) and mirror the
emit procedures and the `.adb` header comment (D5/D6). "?" marks a member omitted when
the facet is unset.

**Envelope** — exactly four members (REQ-IRJSON-002):

```
{ "opencli": "0.1", "schema": "aclida-2", "info": {...}, "command": {...} }
```

`Opencli_Version_Marker = "0.1"`, `Schema_Version_Marker = "aclida-2"`,
`Variadic_Terminator = "++"` are plain `String` constants of the spec.

**`info`** (`Emit_Info`; REQ-IRJSON-002, -011, -020):
`title` (root name), `summary`?, `version` (**always**, `""` when undeclared),
`x-aclida-env-prefix`?, `x-aclida-authors`?, `x-aclida-epilogue`?,
`x-aclida-unknown-params` (always: `strict|permissive|collector`),
`x-aclida-collected-argument-warning` (always, boolean),
`x-aclida-conflict-strategy` (always: `local-priority|global-priority|strict-error|merge-values`),
`x-aclida-variadic-terminator` (always `"++"`), `x-aclida-value-providers`? (provider
names, precedence order), `x-aclida-shortcuts`? (only when shortcut expansion is enabled:
`{providers: [{name, entries?: [{alias, expansion[]}]}]}`, chain order; `entries` only
for a `Static_Shortcut_Provider`), `x-aclida-hooks`? (`[{point, priority, command?}]`
in the hook registry's order — the engine keeps it sorted by priority; `point` the
kebab-case of `Hook_Point_Name`, e.g. `on-post-handler`; `command` the space-separated
path below the root, omitted for the root or a global hook). `license` / `contact` are
not in the IR → never emitted.

**Command node** (`Emit_Command`; REQ-IRJSON-003):
`name`, `description`?, `x-aclida-long-description`?, `aliases`?, `hidden`?,
`x-aclida-deprecated`?, `x-aclida-deprecation-message`?, `x-aclida-parsing-mode`?
(`direct|hybrid|topic`; omitted for normal), `x-aclida-builtin`?, `options[]`?,
`arguments[]`?, `commands[]`?, `exitCodes[]`?, `x-aclida-examples[]`?
(`{command, description?}`), `metadata[]`? (root only, `{name, value}`, map key order),
`x-aclida-category`? (own category `{name, description?}`), `x-aclida-environments[]`?
(declaring node only), `x-aclida-prerequisites[]`?, `x-aclida-unknown-params`?
(override only), `x-aclida-collected-argument-warning`? (override only),
`x-aclida-constraints[]`? (root only).

* `aliases`: registry `Alias_Count`/`Get_Alias` order (registration order).
* `commands[]`: recursive over the `Subcommands` Id list in **registration order**;
  guards: excluded Id (D8) → depth cap (`Cmd.Max_Path_Depth`, on the emitted depth); omitted when no
  child is emitted.
* `x-aclida-builtin`: the commands fed through `Add_Builtin_Command` — `help`, `version`,
  `completion`, `__complete`, `shortcut` and its `add`/`remove`/`list` children.
* `x-aclida-prerequisites[]`: `{kind, key?, value?, path?, variable?, predicate?,
  message?}`; `kind` the lowercase `Prerequisite_Kind` image (`metadata_key_present`,
  `metadata_key_equals`, `file_exists`, `directory_exists`,
  `environment_variable_present`, `environment_variable_equals`, `custom_predicate`);
  payload per kind; `message` = the custom failure message when non-empty.
* Removed from `aclida-1`: `longDescription`, `parsingMode`, `x-aclida-topic`,
  `deprecated`, `deprecationMessage`, `examples`, `subcommands`,
  `x-aclida-categories`, `x-aclida-envNames`.

**Option object, feed handle** (`Emit_Feed_Option`):
`name` (`--long`, or `-x` for a short-only option), `aliases`? (the short spelling),
`required`? (`true` iff declared `Required`), `description`?, `group`?, `arguments[]`?
(value holder, only when the option consumes values: arity maximum > 0), `hidden`?,
`recursive`? (`true` when inheritable), `x-aclida-category`?, `x-aclida-env`? +
`x-aclida-env-allow-empty` (always `true`/`false` when a binding exists),
`x-aclida-sensitive`?, `x-aclida-occurrences`? (`repeatable|last-wins`),
`x-aclida-completion-hint`? (lowercase value-hint name, e.g. `file_path`),
`x-aclida-completion-provider`?, `x-aclida-default`? **or** `x-aclida-default-hint`?,
`x-aclida-allowed`? (exactly the help's "Allowed:" text), `x-aclida-no-negation`?,
`x-aclida-deprecated`?, `x-aclida-deprecation-message`?, `x-aclida-builtin`?
(the `--version` handle).

* Defaults (`Emit_Defaults`): a string for one value, an array of strings for several,
  `""` kept as an explicit empty default; otherwise the non-empty hint. A **flag** emits
  `x-aclida-default` = `"true"`/`"false"` (`Get_Default_Value_As_String`) unless it is a
  counter (effective policy `Repeatable`) or declared `Hide_Default_Value`; a flag never
  carries a hint nor `x-aclida-type`.

**Option object, registry-only definition** (`Emit_Def_Option`; D3 unmatched `Option_Def`,
in practice the built-in `--help`): `name`, `aliases`?, `description`?, `arguments[]`?
(`required: true`, `arity {minimum: 1, maximum?}`), `recursive`? (`Def_Rec.Inherited`),
`x-aclida-occurrences`? (root default), `x-aclida-no-negation` (a flag), `x-aclida-builtin`?
(the definition named by `Dump_Options.Help_Long_Name`). The built-in help definition is
emitted **on the root only** (ADR-0033 §10.12), with `recursive: true` and
`x-aclida-builtin: true`.

**Value holder** (`Emit_Value_Holder`, `arguments[0]` of an option):
`name` (long name upper-cased, dashes → underscores; the short spelling for a short-only
option), `required` (`false` for an optional value), `arity {minimum, maximum?}`
(minimum ≥ 1; `maximum` omitted when unbounded, i.e. `Natural'Last`; the 1024 sentinel is
retired), `acceptedValues`?, `x-aclida-type`?, `x-aclida-delimiter`?,
`x-aclida-delimiter-alternatives`?, `x-aclida-word-capture`? (`"variadic"` only),
`x-aclida-implicit-value`? (present whenever an implicit value is declared, even `""`; ADR-0043 D16d).

**Positional** (`Emit_Feed_Positional`; ADR-0033 §6):
`name`, `required`? (arity minimum > 0), `description`?, `arity` (always;
`maximum` omitted when unbounded), `acceptedValues`?, `x-aclida-type`?, `x-aclida-env`?,
`hidden`?, `x-aclida-category`?, `x-aclida-sensitive`?, `x-aclida-completion-hint`?,
`x-aclida-completion-provider`?, `x-aclida-default`? or `x-aclida-default-hint`?,
`x-aclida-allowed`?, `x-aclida-deprecated`?, `x-aclida-deprecation-message`?.
A positional registered through `Add_Option` has no registry `Option_Def`, so it is never
emitted as an option.

**`x-aclida-environments[]` entry** (`Emit_Environment_Entry`; camelCase inside):
`name`, `description`?, `default`? (string or array) or `defaultHint`?, `allowed`?,
`type`?, `sensitive`?, `allowEmpty`?, `required`? (arity minimum > 0), `hidden`?,
`category`?, `recursive`? (`true` when inheritable). A presence variable carries
`type: {kind: "boolean_presence", presenceMeans}`. Hidden entries are emitted;
renderers skip them.

**`x-aclida-type`** (`Emit_Type_Info`, from `Get_Type_Info`; ADR-0033 §5):
`kind` (`integer|modular|float|fixed_point|enumeration|string|boolean|boolean_presence`),
`minimum`?, `maximum`?, `modulus`? (strings, the help's decimal form), `digits`?
(float), `delta`? (string, fixed point), `acceptsRadix`? (only `true`), `values`?
(`[{value, image?, aliases?, description?}]`, enumeration), `caseInsensitive`? (only
`true`), `length`? (`{minimum?, maximum?}`), `nonEmpty`?, `charset`?,
`forbiddenCharset`?, `prefix`?, `suffix`?, `contains`?, `allowedValues`?,
`forbiddenValues`?, `booleanForms` (`{yesNo, numeric, onOff}`, kind `boolean`),
`presenceMeans` (kind `boolean_presence`), `validators`? (`{count, typeValidator}` when
any). Untyped entities and flags: nothing.

**`acceptedValues`** (`Accepted_Values`): enumeration `values[].value`; a string's allowed
values; for a Boolean `true`/`false` plus `yes`/`no`, `1`/`0`, `on`/`off` per enabled
form; omitted otherwise. Aliases and images live only in `x-aclida-type.values`.

**`x-aclida-constraints[]` entry** (`Emit_Constraint`, root only, registration order):
`kind` (from `Typed_Rule.Origin`: `mutually-exclusive|at-least-one|exactly-one|
co-occurring|requires|implies|conflicts|value|rule`), `id`?, `severity` (always,
`error|warning`), `message`?, `members` (every kind except `rule`; source first for the
directional kinds), `when` / `then` (kinds `value` and `rule`).

* Argument reference (`Emit_Reference_Members`): `{name, command?}` — `name` the help
  spelling (`Display_Name`), `command` the path below the root of the handle's owner in
  the feed; omitted for the root and when the handle is not in the feed.
* Condition node `{op, arg?, value?, values?, minimum?, maximum?, of?}`; effect node
  `{op, args?, message?, of?}` (`Emit_Description`, a walk of the closed description: each composite lists
  exactly its children in `of`). `op` = kebab-case of the `Rule_Op` name without `Op_`
  (`Op_Unknown` → `"unknown"`; `Op_Exactly_One` → `"exactly-one"`, only reachable in a
  generic `Rule`). `values` for `one-of`/`not-one-of`; `minimum`/`maximum` for
  `in-range`/`length-in-range`; `value` for the comparisons, `length-lt|le|gt|ge` and the
  text operators; `message` on `fail` when custom; `of` for `and`/`or`/`not`.

`exitCodes[]` — per `Get_Exit_Code_Entry (Cmd, Index)`: declaration order, `code`
(integer, minimal digits), `description`. `From_Style` is not emitted (REQ-IRJSON-004).

### 3.3 Coverage audit (facet → emitted location)

Reproduces the requirements' audit table; re-validate whenever the IR grows a facet (REQ-IRJSON-007).

| IR facet | Disposition in document |
|---|---|
| Name, Description, Long_Description | `name`, `description`, `x-aclida-long-description` |
| Aliases | `aliases` (registration order) |
| Parent_Id, Subcommands | tree position; `commands[]` (registration order, recursive) |
| Options (`Option_Def` backbone) | `options[]`: name/aliases/`arguments[]` holder/description/`recursive` |
| Custom_Args rich metadata | merged into `options[]` / command `arguments[]` via feed (D1) |
| Typed values (`Get_Type_Info`) | holder / positional `x-aclida-type` + `acceptedValues`; env entry `type` |
| Deprecation (command, option, positional) | `x-aclida-deprecated` + `x-aclida-deprecation-message` |
| Hidden (command, option, positional, env entry) | `hidden` |
| Sensitive | `x-aclida-sensitive` / env entry `sensitive` |
| Category (command, option, positional, env entry) | own `x-aclida-category` / `category` — no roll-up |
| Exit codes (Code, Description, From_Style) | `exitCodes[]` (code+description); From_Style not emitted |
| Prerequisites | `x-aclida-prerequisites[]` (structured, `message`) |
| Unknown_Mode, collected warning (+ Override) | `info` (always) + per-command override only |
| Conflict strategy, variadic terminator, epilogue | `info.x-aclida-conflict-strategy`, `-variadic-terminator`, `-epilogue` |
| Value providers, shortcut providers | `info.x-aclida-value-providers`, `info.x-aclida-shortcuts` |
| Registered hooks | `info.x-aclida-hooks` (point, priority, command); implementations: **DOCUMENTED GAP** |
| Root metadata | root `metadata[]` |
| Built-ins | `x-aclida-builtin` (commands, `--help`, `--version`) |
| Root constraints | root `x-aclida-constraints[]` |
| Mode incl. Mode_Topic | `x-aclida-parsing-mode` (normal omitted) |
| Env bindings (explicit + derived) | option `x-aclida-env` + `x-aclida-env-allow-empty`; positional `x-aclida-env`; no roll-up |
| Standalone environment entities | `x-aclida-environments[]` on the declaring node |
| Inheritance | `recursive: true` (options, registry definitions, env entries) |
| Is_Root | represented by envelope position |
| Custom validator identity | **DOCUMENTED GAP** — count only (`validators.count`) |
| i18n TranslatableText | **DOCUMENTED GAP** — plain strings this slice (per REQ-IRJSON-007) |
| Traceability (@relation ids) | **DOCUMENTED GAP** — not runtime IR data; not representable |
| `__dump-registry` itself | **excluded** from output (REQ-IRJSON-008) |

## 4. Interface Design

### 4.1 `Aclida.CLI.Command.Serialization` — public spec (as implemented)

* Constants: `Max_Registry_Args = 71` (Root_Command's 70 custom args + the built-in
  version flag), `Max_Excluded_Commands = 8`, `Max_Authors = 64`, the markers
  `Opencli_Version_Marker`, `Schema_Version_Marker`, `Variadic_Terminator`, and
  `Dump_Command_Name = "__dump-registry"` (registration only; the serializer never
  name-matches).
* `Dump_Arg_Entry {Command_Id, Handle, Env_Bound, Builtin}` — `Env_Bound = False` for a
  handle the runtime never reads from the environment (the version flag); `Builtin` emits
  `x-aclida-builtin`.
* `Environment_Entry {Name, Description, Default, Allowed, Default_Hint, Command_Id,
  Inheritable, Handle}` — with a non-null `Handle` every value facet is read through the
  `Arguments` API; the string fields are the fallback of a handle-less entry.
* `Dump_Options` — the request record of one dump (P7e-3, human 2026-11-25): the settings
  `App_Version`, `Env_Prefix`, `Default_Occurrences`, `Help_Long_Name`, `Version_Short_Name`,
  `Info_Docs`, `Epilogue`, `Unknown_Mode`, `Collected_Warning`, `Conflict`, `Shortcuts_Enabled`,
  and the feeds `Captured_Args` (captured argument handles) and `Hooks`. Its defaults are the
  Root_Command defaults.
* `Dump_Input` — private. It holds the registry snapshot (`Registry_Holders.Holder`), `Root_Id`,
  the settings above, the bounded argument / exclusion / author tables and the unbounded
  vectors `Environments`, `Examples`, `Value_Providers`, `Shortcuts`, `Hooks`, `Metadata`,
  `Builtin_Commands`, `Constraints`. It is read through `Arg_Count` and `Excluded_Count` only.
* Builders: `Make_Dump_Input (Registry, Root_Id, Options)` (one constructor; `Options` defaults
  to none; `Pre`: `Root_Id` is in the registry, at most `Max_Registry_Args` captured handles,
  each non-null, and every owner of `Options` (captured handles and hooks) is accepted by the
  public query `Is_Dump_Owner (Registry, Root_Id, Id)`, llr_21.29). `Add_Dump_Arg`
  (`Pre => Arg_Count (Input) < Max_Registry_Args`; `Status : out Feed_Result`: an owner that is
  neither `No_Command` nor a command of the tree the dump walks (`Root_Id` and its descendants)
  is refused, the failure names it, nothing is added; Q7, human 2026-11-24 and 2026-11-25,
  llr_21.27). `Add_Dump_Hook` (same owner rule and `Status`, llr_21.28). `Add_Dump_Example`,
  `Add_Dump_Metadata`, `Add_Dump_Value_Provider`, `Add_Dump_Shortcut_Provider`,
  `Add_Dump_Constraint`, `Add_Builtin_Command`, `Add_Doc_Fact`, `Add_Excluded_Command`
  (`Pre => Excluded_Count (Input) < Max_Excluded_Commands`), `Set_Authors`
  (`Pre => Authors'Length <= Max_Authors`), `Set_Environment_Entities`, `Add_Environment_Entity`.
  The framework's own feed is not a separate package: the `__dump-registry` handler fills a
  `Dump_Options` from its root and calls `Make_Dump_Input` once (the private child
  `Aclida.CLI.Dump_Feed` is removed).
* `Serialize_To_JSON (Input : Dump_Input; Document : out String_Type; Outcome : out Callback_Outcome.Outcome)`
  without precondition: the request's `Root_Id` and owners are established by `Make_Dump_Input`
  (its precondition, `Is_Dump_Owner`) and by the checked builders; registry-only overload
  `Serialize_To_JSON (Registry, Root_Id; Document : out String_Type; Outcome : out Callback_Outcome.Outcome)`.
  `Outcome` is `Ok` with the document, or `Callback_Raised` with the exception name and message of a provider that
  raised while the document was built; the document is then empty (`llr_21_command_ir_json_dump.26`, human decision
  2026-11-06, errors as values). `To_Json_String` (escaping, §4.3).

Public API is `String_Type`-only (ADR-0006).

### 4.2 Emitter design

* **Buffer:** one `String_Type` buffer appended by a recursive `Emit_Command` walk
  (`App_T` for Latin-1 implementation text, `App_S` for `String_Type` content).
* **Numbers:** minimal-digit emission (`App_Num`, repeated div 10) — no `Integer'Image`
  leading space, no locale.
* **Fixed member order everywhere** (as pinned in §3.2); two-space indent per level; one
  member per line; exactly one trailing newline; no timestamps/addresses/hash-order
  content anywhere.
* **Recursion & guards:** excluded Id (D8) → depth cap `Cmd.Max_Path_Depth`. No visited
  set: the registry is a tree by construction (llr_1_cmd.63), so a child is reached once. Constraint trees are walked over the
  closed description (`Descriptions.Walk`): a composite's children are reached through
  backward distances that always point to an earlier node, so the walk strictly descends.
* **Self-exclusion (D8):** the handler registers the `__dump-registry` child's *Id* in
  `Excluded_Commands`; the serializer never name-matches (ADR-0015). `__complete` and the
  other built-ins appear in the dump (hidden ones with `"hidden": true`) and carry
  `x-aclida-builtin: true`.
* **Option merge (D3):** the registry `Option_Vector` is the backbone (registration
  order); a feed handle of the same command matches by normalized long name (leading
  dashes stripped) or short character; unmatched backbone definitions emit through
  `Emit_Def_Option` (the built-in help definition only on the root), unmatched feed
  options are appended in feed order (the version flag, fed last, therefore follows
  `--help`).
* **Paths (§10.5):** `Command_Path` walks `Get_Parent_Command (Registry, Id)` up to the dump's
  root (`Root_Id`; one loop decision, no step cap: a parent's ID is lower than its child's; the
  parent links live in the registry, not in the `Command` record), joining names with one
  space; the path is below that root and complete at any depth. The owner it starts from is
  in the walked tree: `Add_Dump_Arg` and `Add_Dump_Hook` refuse any other (`Is_Dump_Owner`, in the
  package body), so every per-command hook carries its path (llr_21.28).

### 4.3 UTF-8 normalization and JSON escaping — decision D7

`To_Json_String`, per code point `Cp` (the value is decoded with `To_Wide_Wide_String`, so
the standard backend's UTF-8 bytes are escaped per code point, not per byte):

1. `"` → `\"`; `\` → `\\`.
2. `0x08/0x0C/0x0A/0x0D/0x09` → `\b \f \n \r \t`.
3. `Cp < 0x20` → `\u00XX` (XX = lowercase hex).
4. `Cp in 0x20..0x7E` → literal.
5. `Cp in 0x7F..0xFFFF` → `\uXXXX`.
6. `Cp in 0x10000..0x10FFFF` → **surrogate pair** of `\uXXXX \uXXXX`
   (`0xD800 + (Cp-0x10000)/0x400`, `0xDC00 + (Cp-0x10000) mod 0x400`).
7. `Cp > 0x10FFFF` → `�` (replacement). Total function, never raises
   (REQ-IRJSON-009).

**Policy — uniform `\uXXXX` for all code points ≥ 0x7F on every backend** (ASCII output
only). Adopted: REQ-IRJSON-009 states the uniform policy; one golden per application is
byte-identical across all backends (REQ-IRJSON-010).

### 4.4 `Root_Command` wiring

* `Add_Builtin_Dump_Subcommand (Root)` registers `__dump-registry` hidden on the root
  (mirrors `__complete`), stores the child Id in `Builtins.Dump_Id` and attaches
  `Handle_Dump_Registry`. Called unconditionally from `Run` (dev surface, not gated by
  completion).
* `Should_Early_Exit` returns `Continue` for the first token `"__dump-registry"` (like
  `"__complete"`), skipping the `--help`/`--version` scans.
* `Handle_Dump_Registry` builds the feed from `Current_Root`, in this order:
  `Make_Dump_Input (Registry, Root_Id, Version, Env_Prefix, Default_Occurrences)`;
  `Add_Excluded_Command (Dump_Id)`; every non-null `Custom_Args` entry
  (`Add_Dump_Arg`, registration order); the version flag handle on the root with
  `Env_Bound => False, Builtin => True`; `Help_Long_Name` from the help flag; the
  built-in command Ids (`help`, `version`, `completion`, `__complete`, `shortcut` and its
  children); `Epilogue`, `Unknown_Mode`, `Collected_Warning`, `Conflict`; the value
  providers (precedence order); `Shortcuts_Enabled` and the shortcut providers (chain
  order); the engine's hook registry (`H.Hook_Point`, `H.Priority`, `H.Command_Id`);
  the root metadata map (key order); the root constraints (registration order); the
  authors; the standalone environment entities (with owner, inheritable flag and
  handle); the examples of every command. Then `Serialize_To_JSON`, one stdout write,
  exit code 0.
* Dependency direction: `root_command.adb` withs `Aclida.CLI.Command.Serialization`;
  the serialization package must NOT with `Root_Command`.

### 4.5 Example wiring

`showcase_app __dump-registry`, `doc_producer_demo __dump-registry` and
`hello_world __dump-registry` produce the fixtures pinned in
`libs/docgen/test-data/dumps/` (regenerated for `aclida-2`), the input of the
`aclida-doc` goldens (MAN-PAGE-GEN / MARKDOWN-DOC-GEN).

### 4.6 Consumer (`aclida-doc`) alignment

* Strict gate: `schema` must be `"aclida-2"`; an `"aclida-1"` dump fails with
  `K_Invalid_Dump`: "unsupported schema marker value "aclida-1" (expected "aclida-2"):
  the aclida-1 dialect is retired (ADR-0033); regenerate the dump with the
  __dump-registry of a current producer". Tolerance policy unchanged (unknown
  `x-aclida-*` members silent, unknown non-`x-` members warned, path-precise errors such
  as `$.command.commands[2].options[0].name`).
* Reads the `aclida-2` keys (`commands`, `x-aclida-long-description`,
  `x-aclida-parsing-mode`, `x-aclida-examples`, `recursive`, `x-aclida-builtin`,
  `x-aclida-completion-hint`, `x-aclida-type`, `acceptedValues`, string-or-array
  defaults, camelCase environment entries); an absent arity `maximum` is read as
  `Natural'Last` (unbounded).
* Derivations after the read (`Derive`): each command's env-name list is collected from
  its own options' and positionals' `x-aclida-env` (no roll-up in the dump); the root's
  built-in recursive options (`--help`) are listed among the own options of every
  descendant, so the renderers keep their per-page `--help` treatment.
* Renderers skip hidden standalone environment entries; the Markdown Arguments table
  renders `kind: <kind>` from the positional's `x-aclida-type` (FUNC-MKDN-009). The man
  goldens are byte-identical across the dialect change; the Markdown goldens gained the
  kind parts.
* Rendering of the remaining `aclida-2` facets (constraints, enumeration value details,
  positional / standalone-environment facets, epilogue, metadata, value providers, shortcuts)
  and the list of facets deliberately not rendered (completion hints, built-in markers, info
  parser settings, hooks, type members already in the Allowed text, `acceptedValues`) are
  specified by REQ-MAN-012..016 / REQ-MKDN-008..012 (man and Markdown tech specs §4.6 carry the
  per-key matrices). The dump itself is unchanged by them.

## 5. SPARK Strategy

Per REQ-IRJSON-001: verification level **NONE**. No proof aspects forced. Package declared
`SPARK_Mode (Off)` (consistent with sibling emitter bodies). Backend portability
rules of the underlying `String_Type` machinery still apply (REQ-IRJSON-009): opaque
`Character_Type` via `'Val`/`'Pos`, `String_Types."&"` / `To_String_Type` /
`From_Character` / `Element` / `Length` only; qualification of all string literals where
overloads exist.

## 6. Dependencies

`Aclida.CLI.Command.Serialization` withs (all downward): `Aclida.CLI.Arguments`,
`Aclida.CLI.Arity`, `Aclida.CLI.Command.Options`, `Aclida.CLI.Completion`,
`Aclida.CLI.Environment` (pure `Resolve_Effective_Name`, D4), `Aclida.CLI.Hooks`,
`Aclida.CLI.Occurrences`, `Aclida.CLI.Prerequisites`, `Aclida.CLI.Shortcuts`,
`Aclida.CLI.Validation.Condition_Interface`, `Aclida.CLI.Validation.Typed_Rules`,
`Aclida.CLI.Value_Providers`. **Zero new external crates** (REQ-IRJSON-001).
`Root_Command` withs `Serialization` (allowed; the reverse direction is forbidden).

## 7. Error Handling

* No exceptions in library code; `To_Json_String` is total; code points above `0x10FFFF`
  become `�` rather than raising (REQ-IRJSON-009).
* `Root_Id` validity and feed-table capacity: preconditions on the public subprograms
  (caller contract — REQ-IRJSON-001 classifies a bad `Root_Id` as a precondition
  violation). The handler builds all inputs from verified accessors, so they hold by
  construction.
* A constraint node the producer cannot describe degrades to `{"op": "unknown"}`; a null
  argument reference to `{"name": ""}` — never a wrong fact.
* No `Result` values are introduced: a serialization over `Dump_Input` always succeeds
  structurally.

## 8. Risks and Open Questions

1. **Resolved (ADR-0033):** marker values (`"0.1"` / `"aclida-2"`), base-versus-extension
   placement of `longDescription`/`parsingMode`/deprecation/examples, the prerequisites
   wording (structured keyed conditions), the uniform `\uXXXX` policy, and the 1024
   arity sentinel.
2. **Kept in step:** `Get_Type_Info` overrides and the `Describe` primitives must follow
   every new constrained type and condition/effect node; an unknown node degrades to
   `"unknown"` (ADR-0033 Consequences).
3. **Backend portability traps** (see `.opencode/ada-lessons-learned.md`): uxstring
   literal qualification; explicit `Character_Type'Val` at Latin-1 boundaries; validate
   under a wide backend and `uxstring`.
4. **Determinism under mutation** (REQ-IRJSON-010): fixed member order and appended arrays
   keep unrelated bytes stable; the mutation test pins it. Root metadata follows the key
   order of the root's metadata map.
5. **Gaps:** hook implementations, custom-validator identity, i18n TranslatableText,
   traceability ids (§3.3).

## 9. Framework Survey

How the reference frameworks expose the registry for external consumption — the pattern
space for "dump my CLI as data":

* **picocli (Java)** — the closest analogue to this feature and the strongest signal.
  Its `CommandSpec` is a *programmatic command IR*, and `picocli-codegen` walks the spec
  tree to emit structured output: GraalVM reflection/resource **JSON config** generators
  (`codegen/aot/graalvm/*ConfigGenerator*`) and the **ManPageGenerator**
  (`codegen/docgen/manpage`) which renders arbitrary sections from the same spec model.
  picocli also supports arbitrary declared "sections" — the man-page generator is the
  downstream consumer of an IR dump, exactly our MAN-PAGE-GEN story. Lesson: one IR,
  multiple renderers; the dump is a contract, renderers are transforms — which is the
  architecture REQ-IRJSON-001..021 prescribe.
* **cobra (Go)** — no registry-dump command; instead *generation at build time*: Go/PowerShell
  `completion.go` templates render shell scripts by walking `Root().Commands()` with
  `VisitAll` (registration order + `CalledAs` overrides), and doc generators
  (`GenMarkdownTree`) recurse the same way with per-command files. Lesson: cobra defines
  a stable *traversal order* (name-sorted in its tree) which every renderer shares; our
  requirements pin **registration order** instead — equally deterministic and closer to
  user-authored layout. The `__complete`/`__completeNoDesc` hidden-builtin-with-early-
  bypass pattern is cobra's invention and where Aclida already mirrors (so `__dump-registry`
  is the third wheel of that pattern, not a new one).
* **clap (Rust)** — no runtime dump; completion output *is* the dump for consumers:
  `clap_complete` and the newer `clap_complete_nushell` render parser-IR-shaped data
  (command tree, args, value hints/`PossibleValues`) from the `ArgMatches`/`Command`
  builder model; nushell's generator emits a full structured description of commands
  including long descriptions and per-arg kinds (`VaArgs`, flag vs option). Lesson:
  completion scripts are poor-man's IR dumps and hit fidelity walls (no hidden commands,
  no deprecated facets); a first-class JSON IR (ours) is strictly more capable —
  validates the roadmap's pivot direction.
* **click (Python)** — supports *programmatic* introspection (`ctx.command.commands`,
  `params` walk over the group tree, `__click__` cell in shell completion) but ships no
  structured export; doc tooling is external (`sphinx-click`) and re-parses live
  objects. Lesson: without a serialized contract, every consumer must import the
  framework itself — the opposite of the external-tool pipeline this feature enables.
* **optparse-applicative (Haskell)** — declarative parser combinators yield help-only
  output; no IR export beyond that. Its *typed* option model (parsing result type / arity
  in the `Parser` type) hints at why Aclida's typed-value system matters in the dump
  (`x-aclida-type`, now emitted), but there is nothing to copy for serialization itself.

No surveyed framework today emits an OpenCLI-superstyle **JSON registry document** as a
runtime command; picocli's codegen JSON outputs (GraalVM config) are the nearest
precedent. The superset envelope + `x-*` namespace is Aclida-native; accordingly this
spec evolves the framework's own `__complete`.* pattern rather than porting one.

## 10. Test Strategy

AUnit suite `libs/cli/tests/src/aclida_command_serialization_tests.{ads,adb}`, registered
in `aclida_cli_tests.adb`; runs in every backend binary.

* **Escaping/normalization units:** `To_Json_String` on quotes, backslash, each control
  char, DEL, high code points (incl. a surrogate-pair case). REQ-IRJSON-009.
* **Structural validity helper:** in-test balance scanner over the emitted text applied to
  every document produced in the suite — REQ-IRJSON-010 validity.
* **Envelope tests:** minimal registry (root only, empty feed) still yields the exact
  four-member top level with `info.version` present — REQ-IRJSON-002.
* **Field-mapping goldens:** fixture registries (aliases order, parsing modes incl.
  `topic`, exit codes declaration order, categories, env names incl. derived prefix
  names, overrides, prerequisites, typed values, multi-value defaults, unbounded arity,
  constraints of every kind, hooks, shortcuts, metadata, built-ins) with ASCII golden
  byte-equality — REQ-IRJSON-003..021.
* **Option merging:** registry-only `Option_Def` without feed entry still emits; feed
  entry without registry entry still emits; matching by long/short names — D3; the
  built-in help definition emitted on the root only.
* **Hidden/self exclusion:** the emitted document contains no `"__dump-registry"` entry
  — REQ-IRJSON-008.
* **End-to-end:** `Run` with argv `("__dump-registry")`: exit code 0, stdout bytes
  == direct `Serialize_To_JSON` result, no extra content — REQ-IRJSON-008.
* **Mutation determinism:** dump, add one subcommand + one option, re-dump, assert only
  the affected regions changed — REQ-IRJSON-010.
* **Backend portability:** byte-identical output across binaries (uniform `\uXXXX`).
* **Consumer:** `libs/docgen` reader tests (the `aclida-1` rejection diagnostic,
  unbounded arity, derivations) and the man/Markdown goldens over the regenerated dumps.

## Traceability Summary

| Requirement | Sections |
|---|---|
| REQ-IRJSON-001 | §3.1 (D1), §4.1, §4.4, §6, §7 |
| REQ-IRJSON-002 | §3.2 (envelope, `info`), §4.2 |
| REQ-IRJSON-003 | §3.2 (command node), §4.2 |
| REQ-IRJSON-004 | §3.2 (`exitCodes`) |
| REQ-IRJSON-005 | §3.2, §3.3 |
| REQ-IRJSON-006 | §3.2 (D4: `Resolve_Effective_Name`), §4.6 |
| REQ-IRJSON-007 | §1 (dialect rule), §3.3 |
| REQ-IRJSON-008 | §4.2 (D8), §4.4 |
| REQ-IRJSON-009 | §4.3 (D7) |
| REQ-IRJSON-010 | §3.2 ordering, §4.2 emitter, §10 |
| REQ-IRJSON-011 | §3.2 (`info`), §4.4 |
| REQ-IRJSON-012 | §3.2 (option, value holder, positional) |
| REQ-IRJSON-013 | §3.2 (`x-aclida-environments`), §4.4 |
| REQ-IRJSON-014 | §3.2 (option objects) |
| REQ-IRJSON-015 | §3.2 (flags, registry-only definitions), §4.2 |
| REQ-IRJSON-016 | §3.2 (`x-aclida-examples`), §4.4 |
| REQ-IRJSON-017 | §3.2 (`recursive`), §4.6 |
| REQ-IRJSON-018 | §3.2 (value holder, defaults/hints) |
| REQ-IRJSON-019 | §3.2 (`x-aclida-type`, `acceptedValues`, arity, defaults, positional) |
| REQ-IRJSON-020 | §3.2 (`info` settings, `metadata`, built-ins), §4.4 |
| REQ-IRJSON-021 | §3.2 (`x-aclida-constraints`), §7 |
