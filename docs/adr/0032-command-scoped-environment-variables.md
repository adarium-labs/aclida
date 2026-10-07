# Command-Scoped Standalone Environment Variables

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-10-02
* Amended by: ADR-0033 (§6: `x-aclida-inheritable` replaced by `recursive`)

## Context and Problem Statement

A standalone environment entity (`Environment_Variable`, FUNC-ENV-002) can
only be registered on the root: `Add_Environment_Variable (Root, Var)`. Every
run reads, defaults and validates every entity, the help of every command
lists all of them, the Command IR dump carries them on the root node only,
and `aclida-doc` repeats them on every man and Markdown page.

An application whose variable concerns one sub-command (a deployment token
of `deploy`, the profile of a `config` group) cannot say so:

1. a bad value in a variable that only `deploy` uses breaks `status` with a
   usage error;
2. the help and the generated pages of every command document a variable
   that has no effect there;
3. the dump feed was a 64-entry table; with more than 64 entities the
   handler fed none at all (silent loss of documentation).

Should a standalone entity be attachable to a command, and what is its
reach?

## Decision Drivers

* **One scoping model.** Options already have one: an option is visible on
  its command and, when `Inheritable` (the default), on its descendants
  (FUNC-PARSE-027, FUNC-HELP-018, REQ-IRJSON-017). Authors should not learn a
  second rule.
* **Backward compatibility.** `Add_Environment_Variable (Root, Var)` must keep
  its global meaning.
* **Captured handles only** (ADR-0015): the command is named by the
  `Command_Id` returned by `Add_Subcommand`, never by name.
* **Runtime, help, IR and documentation agree**: the four surfaces select
  the same entities for a command.
* **AoRTE**: no bounded table fed by caller data without a contract the
  caller can prove.

## Considered Options

1. Root-only entities (status quo), documented as global.
2. Entities declared on a command, scope = the declaring command only.
3. Entities declared on a command, scope = the declaring command and its
   descendants, with an opt-out mirroring `Inheritable => False`.
4. Entities with an explicit list of commands.

## Decision Outcome

Chosen option: **3**, the inheritable-option rule.

### API

```ada
procedure Add_Environment_Variable
  (Root        : Root_Command_Access;
   Var         : Argument_Access;
   Inheritable : Boolean := True);        --  declared on the root

procedure Add_Environment_Variable
  (Root        : Root_Command_Access;
   Command_Id  : Command_Id;              --  the root or an Add_Subcommand Id
   Var         : Argument_Access;
   Inheritable : Boolean := True);
```

Queries: `Get_Env_Entity_Owner`, `Is_Env_Entity_Inheritable`,
`Is_Env_Entity_In_Scope`, `Is_Registered_Command`,
`Has_Conflicting_Environment_Variable`.

The scope flag is stored with the registration (the root's entity vector
records owner and flag), not on the entity type: `Environment_Variable` has
no `Inheritable` component (only `Option` and `Flag` do), and a parameter of
the registration call is the minimal equivalent of the option factories'
`Inheritable => False`.

### Scope

An entity is in scope on command C when it is declared on C, or declared on
a strict ancestor of C and inheritable. At run time only the entities in
scope on the resolved command are read, defaulted and validated; the others
stay `Unset` and report nothing. The per-run reset still clears every
entity.

### Declaration check

Two entities reading the same variable (`Get_Env_Name`) must not have
overlapping scopes, i.e. no command may see both. Both registration calls
carry the precondition, with a raise-expression message (the KI-016 /
KI-024 style). Same names on siblings, or on a non-inheritable ancestor and
its descendant, are accepted.

### Help, IR and documentation

* Help: the "Environment variables:" section of a command lists the
  entities in scope: inheritable entities of each ancestor, root first,
  then the command's own, declaration order within one command.
* IR: each entity sits in the `x-aclida-environments` member of its
  declaring node, with `"x-aclida-inheritable": false` when not inheritable
  (REQ-IRJSON-013, REQ-IRJSON-017). The feed is an unbounded vector: every
  entity is emitted.

  > Superseded by ADR-0033 §6: an entry carries `"recursive": true` when inheritable and omits it otherwise (`libs/cli/src/aclida-cli-command-serialization.adb:1266`); `x-aclida-inheritable` is no longer emitted.
* `aclida-doc`: the reader takes the member on any node and the facet; the
  man and Markdown pages list the entities in scope on the page's command,
  in the help's order, first in the ENVIRONMENT section, one entry per name.

### Positive Consequences

* A variable is read, checked and documented where it matters only.
* Same mental model as options; the root call is unchanged.
* The dump no longer loses entities beyond 64.

### Negative Consequences

* The root-level call gains a precondition: registering two entities of the
  same variable on the root (accepted before, read twice) is now rejected.
* Renderers and help compute a scope; a consumer that ignores the marker
  over-documents a non-inheritable entity on the descendants.

## Pros and Cons of the Options

### 1. Root-only

* Good, nothing to change.
* Bad, the three problems above remain.

### 2. Declaring command only

* Good, simplest scope test.
* Bad, a group (`config get`, `config set`) must declare the variable on
  every leaf, and the leaves then clash with each other in documentation;
  differs from options.

### 3. Command and descendants, opt-out

* Good, matches options (cobra persistent flags, clap `global` arguments).
* Good, the opt-out covers the "declaring command only" case.
* Bad, a scope walk per entity and per command (bounded by the registry).

### 4. Explicit command list

* Good, maximum control.
* Bad, a second scoping model, more API and more declaration checks for no
  observed need.

## Links

* FUNC-ENV-014 (lineage: `docs/requirements/02-functional/cli/env.sdoc` (live: `requirements/llr/llr_17_env.yaml`))
* REQ-IRJSON-013, REQ-IRJSON-017, REQ-MAN-009, FUNC-MKDN-012
* ADR-0015 (captured handles), ADR-0023 (Command IR), ADR-0024 (renderers)
* [ADR-0033](0033-ir-dialect-alignment-aclida-2.md) (IR dialect `aclida-2`) —
  amends the IR inheritance key (§6: `recursive`)
