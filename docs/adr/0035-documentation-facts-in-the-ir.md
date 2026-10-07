# Documentation Facts in the Command IR

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-10-04
* Extends: ADR-0033 (IR dialect `aclida-2`), ADR-0024 (renderers read the IR)

## Context and Problem Statement

The OpenCLI annex (`existing/spec-cli`, Contribution 3 and §6) proposes
documentation facts that real man pages carry: license, contact, a long
description in `info`, FILES, STANDARDS, SEE ALSO, BUGS, HISTORY, custom
sections, the man-page header defaults, and the names of the completion
entry points. Aclida produces none of them (the 2026-10-04 alignment tagged
them "not produced by Aclida (yet)"):

1. the application cannot declare them, so they live outside the
   application: `aclida-doc` options (`--see-also`, `--section`,
   `--title`, `--source`, `--manual`) that every build script must repeat;
2. the dump is therefore not self-sufficient: two consumers of the same dump
   (aclida-doc, the annex workbench, a third-party renderer) document the
   application differently;
3. a reader of the dump cannot find the completion entry points except by
   knowing Aclida's built-in command names.

Which of these facts should the application declare, and how do they reach
the dump and the documentation?

## Decision Drivers

* **Self-sufficient dump.** Everything a page shows about the application
  comes from the dump; a renderer option only overrides.
* **No invented facts** (ADR-0033): a fact is emitted only when declared,
  or when it is a fixed property of Aclida.
* **Captured handles only** (ADR-0015): per-command facts name the command
  by its `Command_Id`.
* **Checked declarations** (KI-016): a malformed declaration fails its
  precondition with a message naming the rule.
* **AoRTE**: unbounded storage for caller data (no table that silently drops
  an entry).
* **Help unchanged**: these are documentation facts; the `--help` output
  keeps its current sections.

## Considered Options

1. Status quo: aclida-doc options only; the annex keeps the facts as
   proposals.
2. Declaration API on `Root_Command` for every annex fact, emitted in the
   dump; aclida-doc options override.
3. Option 2 for the facts the application owns, derivation for the facts
   Aclida already knows, nothing for the facts that are not properties of the
   application.

## Decision Outcome

Chosen option: **3**.

### Declared facts (new API)

Application-wide, on the root (`info`):

```ada
procedure Set_License (Root; Name : String_Type; Identifier, Url : String_Type := "");
procedure Set_Contact (Root; Name, Url, Email : String_Type := "");   --  one at least
subtype Man_Section is Positive range 1 .. 9;
procedure Set_Man_Section (Root; Section : Man_Section);
procedure Set_Man_Title  (Root; Title  : String_Type);
procedure Set_Man_Source (Root; Source : String_Type);
procedure Set_Man_Manual (Root; Manual : String_Type);
```

Per command (`Command_Id` = the root or an `Add_Subcommand` Id, checked):

```ada
procedure Add_See_Also       (Root; Command_Id; Name : String_Type; Section : See_Also_Section := 0);
procedure Add_File           (Root; Command_Id; Path : String_Type; Description : String_Type := "");
procedure Add_Standard       (Root; Command_Id; Text : String_Type);
procedure Set_Bugs           (Root; Command_Id; Text : String_Type);
procedure Set_History        (Root; Command_Id; Text : String_Type);
procedure Add_Custom_Section (Root; Command_Id; Title, Content : String_Type);
```

`See_Also_Section` is `Natural range 0 .. 9` (0 = no section). Texts are
non-empty (preconditions); a second `Set_*` replaces the first. The facts
are stored in the root (registration order, unbounded vectors), not in the
`Command` records: the registry stays the same size (KI-037). A fact
belongs to the page of its command only (no inheritance: SEE ALSO, FILES or
BUGS of a group do not describe its sub-commands).

### Derived facts (no API)

* `info.description` (base OpenCLI): the root's long description, already
  declared (`Set_Long_Description` / the command value); still emitted as the
  root's `x-aclida-long-description` too.
* `x-aclida-builtin-role` on each framework-generated command: `help`,
  `version`, `completion` (prints the scripts), `complete` (the runtime
  `__complete` entry), `shortcut`. It replaces the annex `completionEntry`
  proposal: the roles name the entry points without a second declaration.

### Not supported

* `completionDirective` per option: in Aclida a directive is the result of a
  completion provider at run time, not a declaration.
* A description of an option's value holder: one description per option.
* `interactive`: no prompt notion in Aclida.
* `reproducibleBuilds` of the man block: a tooling choice of aclida-doc
  (`--date`, `SOURCE_DATE_EPOCH`).

### IR (`aclida-2`, additive)

`info`: `description`, `license {name, identifier?, url?}`,
`contact {name?, url?, email?}` (base OpenCLI objects),
`x-aclida-man {section?, title?, source?, manual?}` (declared members only).

Command object: `x-aclida-see-also` (strings `"name(section)"` or
`"name"`), `x-aclida-files [{path, description?}]`, `x-aclida-standards`
(strings), `x-aclida-bugs`, `x-aclida-history` (strings),
`x-aclida-custom-sections [{title, content}]`, `x-aclida-builtin-role`.
Omitted when not declared; registration order.

### aclida-doc

* Precedence: an explicit option (`--section`, `--title`, `--source`,
  `--manual`) overrides the dump's `x-aclida-man`, which overrides the
  derived default. `--see-also` entries are added to the dump's ones
  (deduplicated, sorted as today).
* New man sections, in the man-pages(7) order: FILES after ENVIRONMENT;
  STANDARDS and HISTORY after EXIT STATUS; BUGS after NOTES; the custom
  sections (their title as declared) after BUGS; COPYRIGHT (the license) on
  the root page after AUTHORS; the contact closes AUTHORS. Markdown: the same
  facts as level-2 sections (License on the root page). Each new section can
  be suppressed with `--no-section` like the others.

### Positive Consequences

* The dump documents the application on its own; build scripts lose their
  per-application aclida-doc flags.
* Base OpenCLI readers get `description`, `license` and `contact`.
* The completion entry points are explicit.

### Negative Consequences

* Ten declarations more on `Root_Command`.
* The man and Markdown renderers gain six sections.
* `info.description` duplicates the root long description in the dump.

## Links

* FUNC-DOCF-001..004 (lineage: `docs/requirements/02-functional/cli/doc-facts.sdoc` (live: `requirements/llr/llr_14_doc_facts.yaml`))
* REQ-IRJSON-022, REQ-MAN-017, REQ-MKDN-013
* ADR-0015, ADR-0024, ADR-0033, ADR-0034; annex `schema-delta.md` §3, §6
