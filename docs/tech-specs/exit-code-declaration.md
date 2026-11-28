# Technical Specification: Exit Code Declaration

**Requirements:** REQ-EXIT-001 .. REQ-EXIT-009 (`docs/requirements/02-functional/cli/exit-codes.sdoc`)
**Roadmap ID:** EXIT-CODE-DECLARATION (tier T3)
**Date:** 2026-09-23
**Status:** Implemented (roadmap EXIT-CODE-DECLARATION done)

> Design document for Phase-3 `.ads` files. Identifiers are final-first;
> minor naming may still shift during Phase 3 reconciliation.

---

## 1. Overview

Applications declare **named exit codes with descriptions, per command**, and the
Help IR surfaces them in a dedicated `Section_Exit_Codes` section rendered as an
`Exit status:` definition list. This is the documentation prerequisite for
MAN-PAGE-GEN (man EXIT STATUS section) and DOC-PIVOT (per-command `exitCodes`
list in the strict 0.1 profile: `code: integer`, `description: text`).

Design pillars (all reuse existing infrastructure):

* **Single source of truth in the registry.** Every command — root and
  subcommands — already lives as a `Command` record in `Command_Registry`
  (`Root_Command.Root_Id` / `Add_Subcommand`). Exit code declarations are
  stored there, on the `Command` record. There is **no** parallel storage on
  `Root_Command`; the root's declarations go through the same `Command` record
  via `Root_Id`. This gives uniform builder access (`Get_Command (Registry,
  Command_Id)`) and makes REQ-EXIT-005 (no inheritance) fall out naturally:
  a command's help reads exactly one `Command` record.
* **Metadata, not behaviour.** Declarations never touch the parse/validate/
  error pipeline. Runtime exit codes continue to flow exclusively through
  `Aclida.CLI.Context.Request_Exit` / `Set_Exit_Code` (REQ-EXIT-008 — zero
  runtime-code changes).
* **Bounded and SPARK-friendly.** Entries live in a
  `SPARK.Containers.Formal.Bounded_Vectors` container with a configurable
  bound (`Max_Exit_Codes` via `Aclida_Cli_Config`), following the
  `Alias_Vector` precedent in `aclida-cli-command.ads`.
* **Additive renderer surface.** The 13th `Section_Kind` value rides the
  existing per-section machinery: default-order slot between
  `Section_Environment_Variables` and `Section_Examples`, hidden/show/override/
  reorder support, and the same definition-list rendering used by the env
  section.

## 2. Framework Survey

| Framework | Exit-code documentation surface | Runtime model | Take |
|-----------|--------------------------------|---------------|------|
| **picocli** (Java) | Rich: `@Command(exitCodeListHeading = "Exit Codes:%n", exitCodeList = {" 0:Successful program execution."})` rendered as a dedicated usage-help section; convention list (`ExitCode.OK=0, SOFTWARE=1, USAGE=2`); documents 0–255 range and sysexits/BSD links | `execute()` returns code; per-command annotation overrides (`exitCodeOnInvalidInput = 64`) | **Primary precedent.** Per-command declaration + help list + plain `code:desc` rendering. Also proves "no standard exists, document your own" framing |
| **cobr­a** (Go) | None in help output; codes live in app docs. `SilenceUsage`/`SilenceErrors` toggles only | `RunE` error → exit 1; no declaration API | Justifies scoped-to-own choice: cobra does not propagate any per-command code docs to children |
| **click** (Python) | None | `ctx.exit(code)` → `Exit(code)` → `sys.exit` | Confirms runtime-only model — our REQ-EXIT-008 thin wiring mirrors `ctx.exit` |
| **clap** (Rust) | None (kind-based only: usage errors → 2) | `ErrorKind.exit_code()` | Confirms conventional 2 for usage; no constant proliferation |

Constants verdict (REQ-EXIT-003): **no new constants** (`Exit_Not_Found` et al.
NOT added). picocli's conventional set is exactly 0/1/2 (we already have 0/1/2/3
via `Aclida.Defaults`), and no surveyed framework names a `not found` code as a
library constant — the showcase yaml carries sysexits names inside *description
text* (`"Package not found (EX_NOINPUT)"`), which is the pattern we adopt.

Iconography verdict: picocli `exitCodeListHeading` free-text ↔ our configurable
`Title_*_Default` pattern in `Aclida.Defaults`; we add
`Title_Exit_Status_Default := "Exit status:"` (man-page `EXIT STATUS` casing,
lowered to match sibling titles like `Environment variables:`).

## 3. Storage and Bound (`Aclida.CLI.Command` + config)

### 3.1 Config variable (`libs/cli/alire.toml`)

```toml
Max_Exit_Codes = {type = "Integer", first = 15, last = 64, default = 24}
```

The lower bound 15 is the size of the sysexits bundle (codes 64–78), the largest
(human decision 2026-11-28, KI-051 K1b): a command with no explicit entry accepts
every style, and `Set_Exit_Code_Style` takes the precondition
`Can_Set_Exit_Code_Style` (explicit entries kept + bundle codes no explicit entry
declares ≤ `Max_Exit_Codes`). The default 24 accommodates the full sysexits bundle (15, codes 64–78) + conventional 4
(0/1/2/3, code 0 shared) + ~5 application codes. `Aclida_Cli_Config` regenerates
on `alr build`; the human-editable knob keeps the intake plan's
"4 system + N user" sizing discussion moot.

### 3.2 Types and operations (`libs/cli/src/aclida-cli-command.ads`)

Next to `Alias_Vector` machinery:

```ada
Max_Exit_Codes : constant := Aclida_Cli_Config.Max_Exit_Codes;

type Exit_Code_Entry is record
   Code        : Aclida.Defaults.Exit_Code;
   Description : String_Type;
end record;
--  @relation(REQ-EXIT-002)

package Exit_Code_Vectors is new
  SPARK.Containers.Formal.Vectors
    (Index_Type => Positive, Element_Type => Exit_Code_Entry, "=" => Exit_Code_Entries_Equal);
--  Exit_Code_Entries_Equal compares Code only: container equality ignores the
--  description and the bundle flag.

type Exit_Code_Style is (Style_None, Style_Plain, Style_Sysexits);
--  @relation(REQ-EXIT-004)

--  Public declaration: the exit-code store is opaque.
type Exit_Code_Store is private;

--  Full view, in the private part of the package: the entries and the
--  installed style travel together, so a whole-store assignment copies a
--  validated, self-consistent state.
subtype Exit_Code_Vector is Exit_Code_Vectors.Vector;
type Exit_Code_Store is record
   Entries         : Exit_Code_Vector (Max_Exit_Codes);
   Style_Installed : Exit_Code_Style := Style_None;
end record;
```

`Command` record gains one opaque field after `Options`:

```ada
--  Declared exit codes and the installed bundle style, per command; help order is ascending by Code
--  @relation(REQ-EXIT-002) @relation(REQ-EXIT-005)
--  Opaque: the entries and the style are reached only through the Exit Code subprograms
--  (Add_Exit_Code, Has_Exit_Code, Get_Exit_Code_Count, Get_Exit_Code_Entry, Set_Exit_Code_Style,
--  Get_Exit_Code_Style).  Track 2 remnants study § H Q2, 2026-11-20.
Exit_Codes : Exit_Code_Store;
```

Declaration ops on `Command` (also usable directly on `Command` values before
`Add_Subcommand`, matching `Set_Long_Description` usage):

```ada
procedure Add_Exit_Code (Cmd : in out Command; Code : Exit_Code; Description : String_Type)
  with Pre  => (Length < Max_Exit_Codes or else Has_Exit_Code (Cmd, Code)),
       Post => Has_Exit_Code (Cmd, Code);
--  Same-code redeclaration replaces the previous Description (last-write-wins)
--  and clears the bundle flag. Note (phase-3 reconciliation): commits a
--  simpler Post than drafted (Count'Old on a function call is rejected by
--  GNAT's Unevaluated_Use_Of_Old rules); the append/replacement behaviour is
--  pinned by AUnit tests. @relation(REQ-EXIT-002)

function Has_Exit_Code (Cmd : Command; Code : Exit_Code) return Boolean;
function Get_Exit_Code_Count (Cmd : Command) return Natural;
--  Completed in the private part as an expression function over the store.
function Get_Exit_Code_Entry (Cmd : Command; Index : Positive) return Exit_Code_Entry
  with Pre => Index <= Get_Exit_Code_Count (Cmd);

procedure Set_Exit_Code_Style (Cmd : in out Command; Style : Exit_Code_Style);
--  Style_Plain installs 0/1/2/3/4 with conventional short descriptions;
--  Style_Sysexits installs 64..78 with conventional one-line descriptions;
--  Style_None removes bundle entries only. @relation(REQ-EXIT-004)
```

Phase-3 status (reconciled with code): `Exit_Code_Entry` carries the
`From_Style : Boolean` flag; `Max_Exit_Codes` re-exported in
`Aclida.CLI.Command` from `Aclida_Cli_Config`; bodies for the four `Command`
ops plus the `Root_Command` builders/accessors (`Sorted_Exit_Codes` internal
helper) were written during phase 3 to keep the library compiling; internal
helpers `Remove_Style_Bundle` / `Install_Style_Entry` implement the bundle
semantics. `alr build` is green.

**Style merge rule** (documented in the `.ads`, matching REQ-EXIT-004):
`Set_Exit_Code_Style` behaves as a *bundle replacement*: it first clears every
entry the previous `Set_Exit_Code_Style` call installed (tracked by an
install-order bit on `Exit_Code_Entry`: `From_Style : Boolean := False`),
then installs the new bundle's entries. `From_Style => False` entries (explicit
`Add_Exit_Code`) are never touched by style changes. Bundle entries can be
individually overridden by a later `Add_Exit_Code` (their `From_Style` flag
clears); this makes "bundle, then customize one description" deterministic in
both orders.

Style bundle descriptions are `String_Type` constants built in the Command
body via `To_String_Type` (standard anystrings pattern; backend-portable).

### 3.3 Why registry-only storage (decision)

* `Root_Command` already redirects root-state into either its own record
  (Version, Epilogue — root-*only* display artifacts) or the registry
  (options, subcommands — per-*command* artifacts). Exit codes are per-command
  artifacts → registry. The `help builder` reads `Get_Command (Registry,
  Command_Id)` for `Current` — one uniform read path, no
  "is this the root?" special case.
* `Update_Command (Registry, Id, Cmd)` already exists for post-registration
  mutation (read-modify-write), which the `Root_Command` overloads use.
* REQ-EXIT-005 semantics (own-only, no inheritance) hold by construction: the
  builder reads exactly one record.

## 4. Root_Command API (`libs/cli/src/aclida-cli-commands-root_command.ads`)

Mirrors `Set_Epilogue`/`Set_Metadata` builder patterns; 4 subprograms
(+ accessors), all `@relation(REQ-EXIT-002|004|005)`:

```ada
--  Root command (the application's own exit codes)
procedure Add_Exit_Code (Root : Root_Command_Access; Code : Exit_Code; Description : String_Type);
procedure Set_Exit_Code_Style (Root : Root_Command_Access; Style : Aclida.CLI.Command.Exit_Code_Style);

--  Subcommands (via registry read-modify-write)
procedure Add_Exit_Code (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id;
                         Code : Exit_Code; Description : String_Type);
procedure Set_Exit_Code_Style (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id;
                               Style : Aclida.CLI.Command.Exit_Code_Style);

--  Test/introspection accessors
function Get_Exit_Codes (Root : Root_Command_Access) return Aclida.CLI.Command.Exit_Code_Array;
function Get_Exit_Codes (Root : Root_Command_Access; Id : ...) return Aclida.CLI.Command.Exit_Code_Array;
```

Root overloads without `Id` implement via `Get_Command (Root.Registry,
Root.Root_Id)` + mutate + `Update_Command` (SPARK-simple; non-root `Id`
precondition = existing command id contract). `Exit_Code` remains the existing
`Root_Command`-visible subtype (already re-exported from `Defaults` at line
101–107 of the spec).

Bounded-container overflow at declaration time is a programming error raised
via precondition (`Max_Exit_Codes` exceeded with all-distinct codes) — same
stance as `Add_Alias` (`Pre => Length < Max_Aliases`). This maps to REQ-EXIT-002's
"assertion" comment; no exceptions are raised by the feature itself.

## 5. Help IR (`libs/cli/src/aclida-cli-help.ads`)

* `Section_Kind` gains **`Section_Exit_Codes`** (13th value, placed after
  `Section_Environment_Variables`, before `Section_Examples` — matching the
  default render order; enum position affects `Section_Kind_Set` initialization
  sites only, `[others => False]` stays valid).
* Content: `Content_Definition_List` reusing `Definition_Entry`
  (`Left_Column => code rendered as decimal text`, `Right_Column =>
  description`). No IR record changes; annotations/deprecated fields stay
  null/default.

## 6. Builder (`libs/cli/src/aclida-cli-help-builder.adb`)

1. **Default order array**: insert `Section_Exit_Codes` between
   `Section_Environment_Variables` and `Section_Examples` (literal array at
   ~L985).
2. **Section assembly** (dispatch case at ~L850, emit site ~L962):
   * Return value of section: the `Section_Content (Kind => Content_Definition_List)`
     with entries built from `Get_Exit_Code_Count` / `Get_Exit_Code_Entry` on `Get_Command (Registry, Command_Id)` (the store itself is private).
   * **Deterministic ordering**: copy entries into a local formal array and
     insertion-sort ascending by `Code` (SPARK-provable, ≤ 24 entries) in the
     builder body — renderer never sorts.
   * **Skip empty**: if the (deduplicated) set is empty, the section is not
     appended at all (REQ-EXIT-005; keeps existing outputs byte-identical).
   * Dedup guarantees: `Add_Exit_Code` replacement semantics mean the record
     never holds duplicate codes.

## 7. Renderer (`libs/cli/src/aclida-cli-help-renderer.adb`)

* Heading: comes from the section title set by the builder.  *Current state
  (Track 2 W5):* config-v2 (ADR-0037) retired `Aclida.Defaults.Config`; the
  builder now translates the literal `"Exit status:"` (msgctxt
  `section-title`) through the i18n seam.  *Original design:*
  `Aclida.Defaults.Config.Title_Exit_Status.all` (backed by
  `Title_Exit_Status_Default` = `"Exit status:"`).  Phase-6 reconciliation:
  NO renderer dispatch branch was needed — the generic
  `Content_Definition_List` path (heading + `Render_Entries_With_Annotations`)
  renders the section unchanged, giving the standard code/description
  definition-list alignment and width-aware wrapping for free.
* Determinism: builder emits ascending code order; renderer preserves order.

## 8. Runtime follow-through (REQ-EXIT-008 — documentation only)

No production-code changes. The contract is documented in:
* `Aclida.CLI.Command` package header — "declared codes describe what handlers
  request via `Request_Exit`/`Set_Exit_Code`; the framework does not validate
  correspondence."
* User guide (docs/guide) — handler-mapping convention paragraph.
* AUnit round-trip test proves declared-code == process exit through `Run`.

## 9. Dependencies & ADRs

* No new external dependencies (Formal Vectors + anystrings already in use).
* No new ADR: fully additive, follows ADR-0007/0011/0015 constraints; the two
  decisions worth recording (registry-only storage, no auto-inject) are captured
  in the requirements COMMENTs per the roadmap intake's "ADRs: none needed if
  additive".
* Deviation note: roadmap rationale's "Auto-inject 4 standard codes" is
  superseded by REQ-EXIT-005 (explicit opt-in); visible in
  `exit-codes.sdoc` section text.

## 10. Files touched

| File | Change |
|------|--------|
| `libs/cli/alire.toml` | `Max_Exit_Codes` config variable |
| `libs/cli/src/aclida-cli-command.ads/.adb` | `Exit_Code_Entry`, vector, `Exit_Code_Style`, add/set style/get ops, style bundles |
| `libs/cli/src/aclida-cli-commands-root_command.ads/.adb` | 4 builder ops + 2 accessors |
| `libs/cli/src/aclida-cli-help.ads` | `Section_Exit_Codes` enum value |
| `libs/cli/src/aclida-cli-help-builder.adb` | default order + assembly + sort |
| `libs/cli/src/aclida-cli-help-renderer.adb` | dispatch branch |
| `libs/cli/src/aclida-defaults.ads/.adb` | `Title_Exit_Status` hook |
| `libs/cli/tests/src/test_exit_codes.adb(+suite wiring)` | new AUnit suite |
| `libs/cli/examples/showcase_app/...` | declare install 0/64/69 etc.; update expected help goldens |

## 11. SPARK Strategy

* Phase-3 reconciliation (measured): `Aclida.CLI.Command` is ALREADY
  non-SPARK-legal at baseline (first violation at the pre-existing
  `Prerequisites` component: "record component type whose primitive equality
  is not in SPARK"; `Aclida.CLI.Help` likewise fails on the `Help_Template`
  volatile-global-inputs, a type since deleted by Track 2 A20). Measured gnatprove outputs (unit-limited runs):
  `-u aclida-cli-help.ads -u aclida-defaults.ads` → Initialization 3/3
  unproved IDENTICAL before and after; `-u aclida-cli-command.ads` → same
  violation class before (236) and after (286 — more instances of the same
  root cause). The feature therefore does not worsen any unit's provability
  class; REQ-EXIT-009's "keep or improve" holds. The SPARK-clean central unit
  (`aclida-cli-command`) remains a roadmap candidate for a dedicated
  SPARK upgrade feature (Prerequisite_Vector's equality is the first blocker,
  not this feature's code).
* Builder sort (phase 6 target): insertion sort over a `Max_Exit_Codes`
  bounded array; loop invariants trivial. Any provable-where-possible effort
  lands in the Help.Builder/Renderer additions (marked pure, no globals).

## 12. Backend Portability

Descriptions are `String_Type` end-to-end; rendered code column is produced via
integer → text conversion on `Character_Type` digits (existing backend
conversion utilities — verify the exact helper during Phase 3; if none exists
for `Exit_Code'Base`, add a backend-agnostic `Code_Image` in the Command body
using `Character_Type'Val`, no direct `Character` literals).
Validation battery: standard → one wide backend → uxstring.

## 13. Test Plan (Phase 4 contract for spec-to-test)

All in new `libs/cli/tests/src/test_exit_codes*.adb` (+ suite registration):

1. **Declarations**: append; re-declare same code (replacement); `Max_Exit_Codes`
   bound precondition (distinct codes); style bundles (`Style_Plain` → 4 codes;
   `Style_Sysexits` → 15 codes 64..78; bundle-then-override and
   override-then-bundle ordering; `Style_None` clears only `From_Style` entries).
2. **Scoping**: root codes absent from subcommand help; subcommand codes absent
   from root help; parent+child both declare → independent sets (REQ-EXIT-005).
3. **Help IR**: `Build_Help_Document` with declarations → entries sorted
   ascending regardless of declaration order; definition-list content shape;
   empty → no section in document.
4. **Renderer**: golden deterministic lines (`Exit status:` heading, aligned
   `code  description`), multi-entry (0/2/64/69), description wrapping at narrow
   width, section-order override + hide honoured (existing machinery).
5. **Runtime round-trip**: declare 69; handler calls `Request_Exit (Ctx, 69)`;
   `Run` returns 69.
6. **showcase_app**: rendered help of `install` contains `0  Success`,
   `64  Usage error (EX_USAGE)`, `69  Registry unavailable (EX_UNAVAILABLE)`.
7. **Regression**: full battery green — `cd libs/cli/tests && alr build &&
   ./bin/standard/aclida_cli_tests` (1302+ existing tests must stay green, plus
   re-verify no help golden changed anywhere unless the example declared codes).

## 14. Risks & Open Questions

* **R-1 `Section_Kind` enum insertion order**: placing the new literal mid-enum
  could break positional case branches in formatter/renderer switch statements.
  Mitigation: grep all `case ... Section_Kind` and `when` clauses during Phase 3;
  add explicit `when` branch + compile.
* **R-2 `Command` record size growth** (+~24-entry vector per command): bounded
  formal vector, size ≈ 24 × (4–8 B + String_Type rep). Acceptable vs
  `Options : Option_Vector (Max_Options=100)`. Backend memory check in test
  battery (compiles = sufficient).
* **R-3 `Exit_Code` type visibility**: `Defaults.Exit_Code` vs
  `String_Types.Command_Line.Exit_Status` — reuse `Defaults.Exit_Code` alias in
  `Aclida.CLI.Command` to avoid a third name for the same subtype.
* **R-4 Config regeneration**: adding the alire.toml variable regenerates
  `config/aclida_cli_config.ads` (never hand-edited, per project rules) and
  adds the constant to every crate whose build pulls the config — verify tests
  crate builds after `alr build` in `libs/cli`.
* **O-1** Renderer width behaviour when a code+description pair wraps: confirm
  the env definition-list wrapping indent is reused verbatim (expected yes).

## 15. Phase Handoffs

* **Phase 3 (spec-to-ads)**: implement §3–§7 signatures; compile via
  `cd libs/cli && alr build` (link errors expected until Phase 6).
* **Phase 4 (spec-to-test)**: §13 items 1–6 as failing-first AUnit suites
  (compilation-only verification).
* **Phase 5 (example-update)**: showcase_app declarations per §13-7.
* **Phase 6 (ada-implement)**: bodies per §3–§8, then full battery + gnatprove.
* **Phase 7 (validate)**: format, prove, battery, roadmap complete + `deps`.

## 16. Reserved Framework-Class Codes (Track 2 A1 (2))

The framework itself emits a small set of exit codes for its own reasons. Those
codes are **reserved**: an application declaration can no longer shadow them
(remediation of review findings RR0-F1 and UC-F1).

The reserved set, under **every** installed style:

| Code | Name | Emitted when |
|------|------|--------------|
| `2`  | `Aclida.Defaults.Exit_Usage_Error` | usage error, plain styles |
| `3`  | `Aclida.Defaults.Exit_Internal` | internal error, every style |
| `4`  | `Aclida.Defaults.Exit_Hook_Rejected` | hook rejection, plain styles |
| `64` | `EX_USAGE` | usage error, `Style_Sysexits` |
| `78` | `EX_CONFIG` | hook rejection, `Style_Sysexits` |

`0`, `1` and `70` stay declarable: handlers return `0`/`1`, and the framework
never maps internal errors to `70` (they stay `3`), so `70` is an ordinary
application code. `Aclida.Defaults.Is_Reserved_Exit_Code` is the single
predicate that encodes the set.

API consequences (`Aclida.CLI.Command`, `Aclida.CLI.Commands.Root_Command`):

* the existing `Add_Exit_Code` procedures gain
  `Pre => not Is_Reserved_Exit_Code (Code)` — a caller-proved contract, no
  run-time branch hiding the failure (AoRTE style);
* a never-failing overload with a trailing
  `Status : out Exit_Code_Declaration_Status` (`Declared` / `Rejected_Reserved`
  / `Rejected_Capacity`) is the form for application-chosen codes: on a
  reserved code it changes nothing and reports `Rejected_Reserved`, and a new
  code on a table already filled to `Max_Exit_Codes` changes nothing and
  reports `Rejected_Capacity` (redeclaring an already declared non-reserved
  code on a full table still reports `Declared`);
* `Set_Exit_Code_Style` is the only writer of reserved entries — the plain
  bundle installs `2`/`3`/`4`, the sysexits bundle installs `64`/`78` (and the
  rest of `64..78`, all conventional descriptions);
* `Set_Exit_Code_Style` also records the installed style on the command
  (`Get_Exit_Code_Style`), and the framework selects its own usage and
  hook-rejection codes from that style instead of from entry provenance.
  The command whose style applies is the resolved leaf command once the
  command path is known (a parse or validation error, `On_Post_Parse`,
  `On_Validation_Success`, the handler hook points) and the root before
  resolution (`On_Initialize`, `On_Pre_Parse`, an error raised before the path
  is known).  Codes are per command with no inheritance, so a subcommand left
  at `Style_None` uses its own plain codes even under a sysexits root.

The help exit-status section is unchanged in shape: when a style is installed
the bundle entries (including the reserved codes) are listed there as before.
For `Style_None`, the table lists only the explicitly declared codes.

The user-facing statement of the reserved set lives in the user guide
(`docs/guide/reference/api-exit-codes.md`).
