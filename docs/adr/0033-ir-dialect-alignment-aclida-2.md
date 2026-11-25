# Command IR Dialect Alignment on OpenCLI 0.1: the `aclida-2` Schema

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-10-02
* Supersedes: ADR-0023 (point 1, 1024 arity, `aclida-1` envelope, topic encoding), ADR-0024 (`aclida-1` schema marker)
* Amends: ADR-0032 (IR inheritance key)
* Amended by: ADR-0034 (§9)
* Extended by: ADR-0035 (documentation facts)

## Context and Problem Statement

ADR-0023 made the Command IR dump (`__dump-registry`) the single interop
artifact: an OpenCLI 0.1 document plus `x-aclida-*` extensions, with the
proposal annex (`existing/spec-cli/schema-delta.md`) and its worked example
(`existing/spec-cli/examples/aclida-showcase.yaml`) as the superset
contract. A three-way audit (2026-10-02) of the annex, the dump producer and
`aclida-doc` found that the dialect actually emitted drifted from both
OpenCLI and the annex:

1. **Base fields missed or misnamed.** The dump emits `subcommands` where
   OpenCLI has `commands` (ADR-0023 wrongly listed `subcommands` as the
   upstream name), `x-aclida-inheritable` where OpenCLI has `recursive`,
   free text where OpenCLI has `acceptedValues`, and does not use
   `metadata`. A plain OpenCLI reader (and the annex workbench) cannot walk
   a real dump.
2. **Proposals emitted as base fields.** `longDescription`, `parsingMode`,
   `deprecated`/`deprecationMessage` on commands and object-form `examples`
   are annex *proposals*, not OpenCLI 0.1 fields, yet they are emitted
   without the `x-aclida-` prefix the annex prescribes for documents.
3. **Name collisions and drift.** `x-aclida-type` carries a completion hint
   in the dump but a typed-value object in the annex; the annex says
   `x-aclida-environment` / `preconditions`, the dump
   `x-aclida-environments` / `x-aclida-prerequisites`; per-value details
   (`x-aclida-allowed-details`) replaced the allowed text.
4. **Missing facts.** Typed values (kind, bounds, enumeration aliases,
   string constraints), the constraint system, positional and
   standalone-environment facets, built-in markers, application-wide
   parser settings, epilogue, metadata and hooks never reach the dump.
5. **Arity.** `maximum: 1024` stands for "unbounded" (an integer is
   required, default 1), which is ambiguous with a declared 1024.
6. **Derived roll-ups** (`x-aclida-categories`, `x-aclida-envNames`) repeat
   per-object facts; the category roll-up even mixes the command's own
   category with its options' (ambiguous).

No commit introducing these names argued for them against the OpenCLI or
annex names (history checked: 43d2304, 368d38c, 31a510d); they are drift.

## Decision Drivers

* **Valid OpenCLI 0.1.** A dump must be a valid OpenCLI 0.1 document that a
  plain OpenCLI reader walks correctly (commands, options, arguments).
* **One mechanical mapping to the annex.** If OpenCLI adopts a proposal,
  migrating is a prefix strip plus a case change (ADR-0023 point 3).
* **Lossless, no invented facts.** Every declared fact that changes how the
  CLI is invoked or documented reaches the dump; nothing is emitted that the
  API cannot supply (REQ-MAN-008 spirit).
* **Single source of truth.** No derived data in the IR.
* **One producer, one consumer, nothing published.** The only consumer is
  `aclida-doc` in this repository; a clean break is cheaper than a
  compatibility layer.

## Considered Options

* **A. Keep `aclida-1`, fix bugs only.** Leaves the dump invalid for OpenCLI
  readers and the annex inconsistent with its only producer.
* **B. Rename in place, keep the `aclida-1` marker.** Silent format change
  under the same marker.
* **C. New dialect rule, `aclida-2` marker, strict consumer.** Chosen.

## Decision Outcome

Chosen option: **C**.

### 1. The dialect rule

1. A key is **unprefixed only if OpenCLI 0.1 (`open-cli/schema.json`)
   defines it with the same meaning**: `opencli`, `info` (`title`,
   `summary`, `description`, `version`, `contact`, `license`), `command`,
   `commands`, `name`, `aliases`, `description`, `hidden`, `options`,
   `arguments`, `required`, `arity`, `acceptedValues`, `group`,
   `recursive`, `exitCodes` (`code`, `description`), `metadata`
   (`name`, `value`), `interactive`, `conventions`.
2. Every other key of an OpenCLI object is `x-aclida-<kebab-case>`, the
   kebab-case of the annex's camelCase proposal name
   (`longDescription` → `x-aclida-long-description`).
3. Keys **inside** an `x-aclida-*` object or array element are ours:
   unprefixed camelCase (`x-aclida-environments[].defaultHint`).
4. The annex keeps the camelCase proposal names and states this mapping
   once; its worked example uses the document form.

### 2. Envelope

`"opencli": "0.1"`, `"schema": "aclida-2"`. `aclida-doc` accepts only
`aclida-2` (strict gate, REQ-MAN-001). `info.version` is always emitted
(required by OpenCLI; empty string when undeclared). Since 2026-10-04
(annex alignment) the base `conventions` object follows `info`:
`{"groupOptions": true, "optionSeparator": " ", "x-aclida-attached-separator": "="}`,
the fixed parsing conventions of Aclida.

### 3. Commands

| Fact | `aclida-1` | `aclida-2` |
| --- | --- | --- |
| Sub-commands | `subcommands` | `commands` |
| Long description | `longDescription` | `x-aclida-long-description` |
| Parsing mode | `parsingMode` + `x-aclida-topic` | `x-aclida-parsing-mode`: `normal` (omitted) \| `direct` \| `hybrid` \| `topic`; `x-aclida-topic` removed |
| Deprecation | `deprecated`, `deprecationMessage` | `x-aclida-deprecated`, `x-aclida-deprecation-message` (as on options) |
| Examples | `examples[]` objects | `x-aclida-examples[] {command, description?}`; base `examples` not emitted |
| Own category | `x-aclida-category` | unchanged |
| Category roll-up | `x-aclida-categories[]` | **removed** (derived) |
| Env roll-up | `x-aclida-envNames[]` | **removed** (derived) |
| Standalone env vars | `x-aclida-environments[]` | unchanged key, entry shape §6 |
| Prerequisites | `x-aclida-prerequisites[]` | unchanged key (API vocabulary), entries `{kind, key?, value?, path?, variable?, predicate?, message?}`: `failureMessage` → `message`; the 7 API kinds |
| Unknown parameters | `x-aclida-unknown-params` (override only) | override per command; application-wide value on `info` (§7) |
| Collected-argument warning | — | `x-aclida-collected-argument-warning` per command override |
| Metadata | — | base `metadata[] {name, value}` on the root command (`Set_Metadata`) |
| Built-in command | — | `x-aclida-builtin: true` (help, version, completion, shortcut, `__complete`) |

### 4. Options and their value holder

| Fact | `aclida-1` | `aclida-2` |
| --- | --- | --- |
| Inheritance | `x-aclida-inheritable: false` | base `recursive: true` when inheritable, omitted otherwise (base default `false`) |
| Completion hint | `x-aclida-type: "file_path"` | `x-aclida-completion-hint` |
| Completion provider | `x-aclida-completion-provider: true` | unchanged (the API provider has no id; the annex shape `{id, description}` is amended to a boolean) |
| Allowed values | `x-aclida-allowed` **or** `x-aclida-allowed-details` | `x-aclida-allowed` (display text, always when constrained) + base `acceptedValues` on the value holder for finite value sets (input spellings) + `x-aclida-type` (§5); `x-aclida-allowed-details` removed (folded into `x-aclida-type.values`) |
| Default | `x-aclida-default` (first value only) | string for one value, array of strings for several; `""` is an explicit empty default; absent = none |
| Built-in option | — | `x-aclida-builtin: true` (`--help`, `--version`) |

### 5. Typed values: `x-aclida-type`

On every value holder (an option's `arguments[0]`, every positional, every
standalone environment entry as `type`), when the entity is typed:

```json
{ "kind": "integer|modular|float|fixed_point|enumeration|string|boolean|boolean_presence",
  "minimum": "1", "maximum": "65535", "modulus": "256",
  "digits": 6, "delta": "0.01", "acceptsRadix": true,
  "values": [{ "value": "json", "image": "JSON", "aliases": ["js"], "description": "…" }],
  "caseInsensitive": true,
  "length": { "minimum": 1, "maximum": 64 }, "nonEmpty": true,
  "charset": "…", "forbiddenCharset": "…", "prefix": "…", "suffix": "…",
  "contains": "…", "allowedValues": ["…"], "forbiddenValues": ["…"],
  "booleanForms": { "yesNo": true, "numeric": true, "onOff": true },
  "presenceMeans": true,
  "validators": { "count": 2, "typeValidator": false } }
```

Members that do not apply are omitted. Numeric bounds are strings in the
decimal form the help prints (no precision loss for fixed and modular
types). Untyped entities and flags carry no `x-aclida-type`. The facts come
from a new dispatching primitive `Get_Type_Info` on `Abstract_Argument`,
overridden by each constrained-type generic (no behaviour change). A custom
validator has no identity in the API: only its count is emitted.

### 6. Positionals and standalone environment variables

Positionals carry the same value facets as an option's value holder:
`x-aclida-default`, `x-aclida-default-hint`, `x-aclida-type`,
`acceptedValues`, `x-aclida-allowed`, `x-aclida-completion-hint`,
`x-aclida-completion-provider`, `x-aclida-sensitive`, `x-aclida-deprecated`
(+ message), `x-aclida-category`, `x-aclida-env` with
`x-aclida-env-allow-empty`, and the base `group` tag (the last two since
2026-10-04, as on options).

`x-aclida-environments[]` entries: `name`, `description`, `default` (string
or array), `defaultHint`, `allowed`, `type`, `sensitive`, `allowEmpty`,
`required`, `hidden`, `category`, `recursive` (true when inheritable,
ADR-0032). Hidden entities are emitted with `hidden: true`; renderers skip
them.

### 7. Application-wide settings (`info`)

`x-aclida-env-prefix` (unchanged), `x-aclida-authors` (unchanged),
`x-aclida-epilogue`, `x-aclida-unknown-params`
(`strict|permissive|collector`), `x-aclida-collected-argument-warning`,
`x-aclida-conflict-strategy` (the API values, kebab-case),
`x-aclida-variadic-terminator` (`"++"`), `x-aclida-value-providers[]`
(provider names, precedence order), `x-aclida-shortcuts` (`{providers[]}`,
names in chain order), `x-aclida-hooks[] {point, priority, global?, command?}`
(execution order), `x-aclida-value-source-precedence` (since 2026-10-04:
`["cli", "environment", "configuration-provider", "default"]`, the fixed
chain, highest first).

### 8. Arity

`minimum` is always emitted; `maximum` is emitted when bounded (including
1) and **omitted when unbounded**. This follows the OpenCLI draft text
("If not specified, unlimited number of items are allowed",
`open-cli/draft.md:192`). The schema's `maximum` default of `1` contradicts
that sentence; the annex proposes fixing the schema default, not the
sentence (it previously proposed the opposite). The 1024 convention is
retired.

### 9. Constraints: `x-aclida-constraints`

The API registers constraints on the root only (`Add_Constraint`), so the
array sits on the root command:

> **Amended by ADR-0034 (2026-10-04).** A constraint can be declared on any
> command; the array sits on the node of the declaring command and an
> inheritable entry (the default, and every root-level registration) carries
> `"recursive": true`.

```json
{ "kind": "mutually-exclusive|at-least-one|exactly-one|co-occurring|requires|implies|conflicts|value|rule",
  "id": "…", "severity": "error|warning|fatal", "message": "…", "recursive": true,
  "members": [ { "name": "--a" }, { "name": "--b", "command": "config get" } ],
  "when": { "op": "and", "of": [ { "op": "present", "arg": { "name": "--level" } },
                                 { "op": "gt", "arg": { "name": "--level" }, "value": "3" } ] },
  "then": { "op": "must-have", "args": [ { "name": "--x" } ] } }
```

(Argument references are objects, §10.5; the bare strings of the first
version of this example were stale.)

Relationship helpers emit `kind` + `members` (source first for the
directional kinds); value-driven helpers emit `members` (source, then
targets) and the `when` / `then` trees, generic rules the trees only
(`op`: present, absent, and, or, not, always, never, eq, ne,
lt, le, gt, ge, in-range, one-of, not-one-of, length-*, starts-with,
ends-with, contains, only-chars, without-chars; effects: must-have,
must-have-one, must-not-have, exactly-one, fail, and, or). The facts come from a
`Describe` null procedure on the condition and effect interfaces and an
`Origin` field on `Typed_Rule` set by each helper (no evaluation change).
`To_String` (translated, lossy) is never used as structure. The annex
Contribution 2 is amended to this vocabulary and to root scope (to
command scope since ADR-0034).

**Amended 2026-11-24 (KI-048 P7e-1b, human decision).** The `Describe`
primitive of a condition or effect takes a closed `Description`
(`Aclida.CLI.Validation.Descriptions`), not a public node vector. Each
operator has its own constructor with exactly its operands (`Present`,
`Equal`, `In_Range`, `One_Of`, `Must_Have`, `Fail`, ...); composites take
descriptions already built (`Negate`, `Conjoin`, `Disjoin`), so a node cannot
mix an operator with the wrong arity (r12) and a composite cannot reference a
child that does not exist (r13). A description that is never assigned reads as
`unknown`. The description is read back through a generic walk, not through
indices. The emitted JSON is unchanged.

**Amended 2026-10-09 (Track 2 A14 / RRJ-F3).** The `severity` member
carries all three framework levels: `error` (the default), `warning`, and
`fatal` (the blocking severity of ADR-0030, Track 2 A8). A consumer must
accept `fatal` as a known value, never as unknown content.

### 10. Clarifications (settled while aligning the annex, 2026-10-03)

1. **Envelope marker.** `schema` is the single unprefixed key outside
   OpenCLI 0.1 (the annex marker, ADR-0023); every other proposal, including
   `info` ones (`x-aclida-language`, `x-aclida-man`), follows rule 2, and the
   keys inside them follow rule 3 (camelCase).
2. **Option versus value holder.** `x-aclida-type`, `acceptedValues` and
   `arity` sit on the value holder (`arguments[0]`); every other option facet
   (default, default hint, allowed text, completion hint and provider, env,
   sensitive, occurrences, deprecation, category, builtin, recursive) sits on
   the option object.
3. **`acceptedValues`** lists the canonical input spellings (enumeration
   representations, string allowed values); aliases and Ada images live only
   in `x-aclida-type.values`.
4. **Arity.** An absent `arity` object means the base default
   `{minimum: 1, maximum: 1}`; inside an `arity` object, an omitted
   `maximum` means unbounded. (The OpenCLI draft is itself inconsistent: its
   table gives `maximum` a default of 1 next to the "unlimited" sentence.)
5. **Argument references.** Constraint members, `arg` and `args` are
   objects `{name, command?}`: `name` is the spelling the help prints
   (`--format`, a positional's name), `command` the space-separated path
   below the root (`"config get"`), omitted for the root. A constraint may
   involve arguments of several commands (an inherited option, or any
   command for a root-level registration); bare names would clash.
6. **Constraint nodes.** Conditions: `{op, arg?, value?, values?, minimum?,
   maximum?, of?}` (`values` for `one-of`/`not-one-of`, `minimum`/`maximum`
   for `in-range` and `length-in-range`, `value` for comparisons, the
   `length-lt|le|gt|ge` operators and the text operators; `not` takes a
   one-element `of`). Effects: `{op, args?, message?, of?}` (`message` on
   `fail` when the rule carries a custom one). `kind: value` is produced by
   the value-driven `When_*` helpers, `kind: rule` by the generic `Rule`. The
   API has no environment-variable condition: none is defined.
7. **Hooks.** `point` is the kebab-case of the API name (`on-post-handler`);
   `command` uses the path form of item 5. Hooks carry no description (the
   API has none). Amended 2026-10-04: a global hook carries `global: true`
   (a hook of the root command, which has no path, was otherwise read as
   global); the array is in execution order (priority, global first at equal
   priority, then registration).
8. **Shortcuts.** `{providers: [{name, entries?}]}`: `entries`
   (`[{alias, expansion[]}]`) only for a provider whose entries the API can
   enumerate (a static provider); a dynamic provider is a name only.
9. **Presence variables.** A presence-mode environment variable is
   `type: {kind: boolean_presence, presenceMeans}`; there is no separate
   presence field.
10. **Flags.** A flag carries no `x-aclida-type`; its default, when emitted,
    is the string `"true"` or `"false"`.
11. **Display texts.** `x-aclida-allowed` is exactly the help's "Allowed:"
    text (e.g. `[1 .. 65535]`); `x-aclida-collected-argument-warning` is a
    boolean; completion hints use the API value-hint names in lowercase
    (`file_path`, `dir_path`, `hostname`, …).
12. **Built-ins.** `--help` is emitted once, on the root, with
    `recursive: true` and `x-aclida-builtin: true`; built-in commands are
    marked `x-aclida-builtin: true` and documentation renderers keep their
    current treatment of them.

### 11. Out of scope

Translatable text (`{msgid, default}`, annex Contribution 1) stays out:
strings are plain (REQ-IRJSON-007). `Group_ID` keeps the base `group`
display tag (it has no enforced semantics today). Help-layout settings are
rendering, not interface.

### Consequences

* Good: a dump is a valid OpenCLI 0.1 document; base readers see the
  command tree, inheritance and finite value sets.
* Good: the annex, its worked example, the workbench and the producer share
  one vocabulary with one mechanical rule.
* Good: typed values and constraints become available to `aclida-doc`,
  completion generators and external validators.
* Bad: breaking change of the dump (`aclida-1` documents are rejected by
  `aclida-doc`); fixtures and goldens are regenerated.
* Bad: two new API-internal primitives (`Get_Type_Info`, `Describe`) must be
  kept in step with every constrained type and condition/effect node; an
  unknown node degrades to `{"op": "unknown"}`, never to a wrong fact.

## Related

* Supersedes [ADR-0023](0023-pivot-first-command-ir-export.md) point 1
  (field-name list), its 1024 convention, the `aclida-1` envelope and the
  `parsingMode` / `x-aclida-topic` topic encoding (§2, §3, §8).
* Supersedes the `aclida-1` schema marker of
  [ADR-0024](0024-renderers-as-external-schema-only-tools.md) (§2).
* Amends [ADR-0032](0032-command-scoped-environment-variables.md): the IR
  inheritance key `x-aclida-inheritable` is replaced by `recursive` (§4, §6).
* Amended by [ADR-0034](0034-command-scoped-constraints.md) (§9: constraints
  on any command).
* Extended by [ADR-0035](0035-documentation-facts-in-the-ir.md)
  (documentation facts).
* ADR-0029 (occurrences), ADR-0031 (value surface), ADR-0032 (command-scoped
  environment variables).
* Found alongside: `Exactly_One` always failed at run time (its pair
  condition was dropped); fixed separately.
