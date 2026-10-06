# Command-Scoped Constraints

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-10-04
* Amends: ADR-0033 (§9: constraints no longer sit on the root only)

## Context and Problem Statement

A typed constraint (`Typed_Rule`, FUNC-VAL-003) can only be registered on the
root: `Add_Constraint (Root, Rule)`. After parsing, every rule is evaluated
whatever command was resolved.

That is harmless for the rules that only bite when one of their arguments is
present (requires, implies, conflicts, mutually-exclusive, value-driven):
on another command their arguments are absent and the rule holds vacuously.
It is wrong for the rules that **demand** a presence:

1. `At_Least_One ([Prod, Staging])` written for `deploy` makes
   `app status` fail with "one of '--prod', '--staging' is required";
2. the same holds for `Exactly_One` and for a generic rule whose condition
   is `Always` and whose effect is `Must_Have` / `Must_Have_One`;
3. the documentation cannot tell where a rule applies: the dump carries every
   rule on the root node and `aclida-doc` lists all of them on the root page
   and repeats them on each page whose command owns a member.

The showcase application had to leave "`remove` requires a mode" out for
that reason. Should a constraint be attachable to a command, and what is its
reach?

## Decision Drivers

* **One scoping model.** Options (FUNC-PARSE-027) and standalone environment
  variables (ADR-0032) already share one: the declaring command and, when
  inheritable (the default), its descendants. Constraints follow it.
* **Backward compatibility.** `Add_Constraint (Root, Rule)` keeps its global
  meaning and its absence of precondition.
* **Captured handles only** (ADR-0015): the command is the `Command_Id`
  returned by `Add_Subcommand`.
* **Checked declarations** (KI-016, KI-024, ADR-0031): a rule that can never
  see one of its arguments is a programming error reported at declaration,
  with a message naming the rule and the fix.
* **Runtime, IR and documentation agree** on the rules of a command.

## Considered Options

1. Root-only rules (status quo), documented as global.
2. Rules declared on a command, scope = the declaring command only.
3. Rules declared on a command, scope = the declaring command and its
   descendants, with `Inheritable => False` restricting it to the command.
4. Skip a rule automatically when none of its members is visible on the
   resolved command (no API change).

## Decision Outcome

Chosen option: **3**, the scope rule of ADR-0032.

### API

```ada
procedure Add_Constraint
  (Root : Root_Command_Access;
   Rule : Typed_Rule);                     --  unchanged: global

procedure Add_Constraint
  (Root        : Root_Command_Access;
   Command_Id  : Command_Id;               --  the root or an Add_Subcommand Id
   Rule        : Typed_Rule;
   Inheritable : Boolean := True);
```

Queries: `Get_Constraint_Owner`, `Is_Constraint_Inheritable`,
`Is_Constraint_In_Scope`, `Has_Unreachable_Member` (and the existing
`Constraint_Count`, `Get_Constraint`). The owner and the flag are stored with
the registration, as for the environment entities.

### Scope

A rule is in scope on command C when it is declared on C, or on a strict
ancestor of C and inheritable. After parsing, only the rules in scope on the
resolved command are evaluated. A rule declared with the root-level call is
owned by the root and inheritable, hence global (unchanged behaviour).

### Declaration check

The command-scoped call carries two preconditions (raise-expression
messages):

* `Command_Id` is registered;
* every argument the rule names is visible from the declaring command: an
  argument (option, flag or positional) declared on that command, an
  inheritable option or flag of a strict ancestor, or a standalone
  environment entity in scope on it. The arguments are the rule's `Members`
  (relationship and value-driven helpers) together with every handle of its
  described condition and effect trees (generic `Rule`).

The arguments must therefore be declared before the rule. The root-level
call is not checked: existing applications register there rules on
sub-command arguments, which stay valid (and global).

An inheritable rule also applies to the descendants, where a non-inheritable
member of the declaring command is never present: for `At_Least_One` this
means the other members must be given. That is the declared meaning;
`Inheritable => False` keeps such a rule on its command.

### IR (amends ADR-0033 §9)

`x-aclida-constraints` sits on the node of the declaring command, in
registration order, with `"recursive": true` when the rule is inheritable
(the dialect key of options and environment entries; omitted = false). A
rule registered with the root-level call is on the root node with
`"recursive": true`. Argument references keep the `{name, command?}` form.

### Documentation

A man or Markdown page lists the constraints in scope on its command: the
inheritable rules of each ancestor, root first, then the command's own, in
registration order within one command; one entry per rule (the order of the
environment entities, ADR-0032). This replaces the former rule ("root page:
all; other pages: the rules naming one of the command's arguments"). The
hidden-entity omission is unchanged.

### Positive Consequences

* `At_Least_One`, `Exactly_One` and `Always -> Must_Have` rules become
  usable on sub-commands; the other commands are no longer affected.
* Runtime, dump and pages select the same rules for a command.
* Fewer evaluations per run (only the rules in scope).

### Negative Consequences

* The dump changes shape for rules registered on sub-commands, and every
  root rule now carries `"recursive": true`; a consumer of the former
  root-only form must read the member on every node.
* The pages of every sub-command now list the global rules (they apply
  there).
* The command-scoped call requires its arguments to be declared first.

## Pros and Cons of the Options

### 1. Root-only

* Good, nothing to change.
* Bad, presence-demanding rules cannot be used in a multi-command
  application.

### 2. Declaring command only

* Good, simplest scope test.
* Bad, a rule on inheritable options of a group must be repeated on every
  leaf; differs from options and environment variables.

### 3. Command and descendants, opt-out

* Good, same model as options and environment entities.
* Good, the opt-out covers option 2.
* Bad, a scope walk per rule (bounded by the registry).

### 4. Automatic skipping

* Good, no API change.
* Bad, a heuristic: a rule on inheritable root options would be skipped or
  not depending on what the user typed; documentation cannot state it.

## Links

* FUNC-VAL-017 (lineage: `docs/requirements/02-functional/cli/val.sdoc` (live: `requirements/llr/llr_9_val.yaml`))
* REQ-IRJSON-021, REQ-MAN-012, REQ-MKDN-008
* ADR-0015 (captured handles), ADR-0032 (scoped environment variables),
  ADR-0033 (IR dialect `aclida-2`)
