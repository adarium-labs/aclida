# Technical Specification: Help Topics

**Requirements:** REQ-TOPIC-001 .. REQ-TOPIC-009 (`docs/requirements/02-functional/cli/help-topics.sdoc`)
**Roadmap ID:** HELP-TOPICS (tier T3)
**Date:** 2026-09-24
**Status:** Implemented (roadmap HELP-TOPICS done)

> Design document for Phase-3 `.ads` files. Identifiers are final-first;
> minor naming may still shift during Phase 3 reconciliation.
> **Decision recorded here (to be restated in ADR-0022):** topics are made by
> *explicit declaration* (`Mode_Topic` + `Make_Topic`), never inferred from a
> missing handler (Decision 4 of the roadmap rationale).

---

## 1. Overview

Applications declare **help-only, non-executable entries ("topics")** that are
registered as ordinary subcommands but never execute: dispatching a topic
emits its author-supplied long description as raw text and returns
`Exit_Success`. Topics are listed in help output in their own `Topics:` section
(`Section_Topics`, the 14th `Section_Kind` value), participate in built-in
`app help <topic>` routing and in TAB completion (annotated `"(topic)"`), and
a handler-less non-topic command now produces an actionable runtime diagnostic
instead of silently degrading to help output.

Design pillars (all reuse existing infrastructure):

* **Same shape as EXIT-CODE-DECLARATION.** Declarative metadata on the
  existing `Command` record, an opt-in Help IR section omitted when unused,
  additive output only. No new `alire.toml` config variables: a topic is a
  normal `Command` in the registry, bounded by the existing `Max_Commands` /
  `Max_Subcommands` — no parallel storage, no separate namespace.
* **One bypass path, two entry points.** The dispatch bypass lives at one
  place — `Run`'s control flow immediately after command resolution — and the
  built-in help subcommand reuses the same internal emit helper. Neither
  entry ever builds a `Help_Document` for the topic: no usage line, no options
  table, no sections.
* **Explicit, not inferred.** A no-handler command is only valid as a topic if
  its mode is `Mode_Topic`. The framework never guesses from a missing
  handler — that is exactly the failure mode the REQ-TOPIC-009 diagnostic
  eliminates (cobra's inference-based approach is the anti-pattern here; see
  Framework Survey).
* **No handler channel exists for topics.** `Command` stores no handler
  (handlers live in the engine keyed by `Command_Id`, ADR-0015); prevention is
  therefore a *framework assertion* (preconditions) on every handler-taking
  registration entry point, plus the dispatch bypass making topic execution
  unreachable by construction.

## 2. Framework Survey

| Framework | Help-topics model | Dispatch of a topic | Listing in help | Verdict |
|-----------|-------------------|---------------------|-----------------|---------|
| **cobra** (Go) | Inferred: `IsAdditionalHelpTopicCommand` = not runnable, not deprecated/hidden, no runnable descendants — a *guess from missing handlers*, recursively (cobra `command.go` L1623–1660) | `execute()` → `!Runnable()` → returns `flag.ErrHelp` → prints the topic's **full help** (usage line, flags table — Help pipeline re-entered) | `"Additional help topics:"` hardcoded heading in the usage template, `rpad(CommandPath)`-aligned one-liner | Closest precedent for the *section*. Its **inference** is exactly what Decision 4 rejects (accidental topics, no actionable diagnostic); its full-help dispatch is exactly what REQ-TOPIC-004 forbids |
| oclif | Convention-based: filesystem (`src/commands/<topic>/<cmd>.ts`) turns directories into implicit topics; `mycli help <topic>` lists the topic's commands | Not applicable (topic = grouping, not entity) | "Command Topics" block in generated README/help | Validates "topic listed separately from commands", but topics are *containers*, not free-text entities |
| click (Python) | None as entities. `Group(invoke_without_command=...)` / `no_args_is_help` let a group be non-executable but still render **full group help** | Group body / help renderer | Not separated | Confirms non-executable entries are a real user need; click still re-enters the help renderer |
| clap (Rust) | None (cookbook "Topics" = doc chapters only) | — | — | Niche feature; no precedent to copy |
| commander.js | None (`addHelpText` blocks only) | — | — | Confirms the free-text *payload* is usually bolted on as help text |
| picocli | None | — | — | — |

**Take:** no surveyed framework emits *raw author text* on dispatch without
re-entering its help pipeline, and only cobra has topic *sections* — via
inference. Aclida's design is deliberately stricter on both axes: explicit
declaration (REQ-TOPIC-009 becomes possible) and raw-text dispatch
(REQ-TOPIC-004 keeps `Help.Builder` out of the path entirely). The
`Topics:` rendering (cobra's `rpad`-aligned one-liner, click's group listing)
converges on the same definition-list shape we already use for `Commands:`.

## 3. Type Design

### 3.1 `Command_Mode` (`libs/cli/src/aclida-cli-command.ads`)

```ada
type Command_Mode is
  (Mode_Normal,
   Mode_Direct,
   Mode_Hybrid,
   Mode_Topic);  --  non-executable, help-only entry @relation(REQ-TOPIC-002)
```

* Appended as the **4th (last) literal** — mirrors `Section_Exit_Codes`
  insertion policy: no positional reliance exists in the codebase (verified:
  all `Command_Mode` dispatching in `*.adb` is equality comparison, no
  `case` without `when others` exists), and appending is the conservative
  choice.
* New expression function, mirroring `Is_Direct_Mode` / `Is_Hybrid_Mode`:

  ```ada
  --  Check if command is a declared help-only topic @relation(REQ-TOPIC-002)
  function Is_Topic_Mode (Cmd : Command) return Boolean
  is (Cmd.Mode = Mode_Topic);
  ```

### 3.2 `Make_Topic` factory (`aclida-cli-command.ads`, REQ-TOPIC-003)

```ada
--  Create a help-only topic: declared non-executable entry whose long
--  description is emitted verbatim on dispatch.  No handler may be attached.
--  Set the short (listing) description afterwards via Set_Description.
--  @relation(REQ-TOPIC-002) @relation(REQ-TOPIC-003)
function Make_Topic (Name : String_Type; Long_Description : String_Type := Empty_String) return Command
with
  Post =>
    Get_Name (Make_Topic'Result) = Name
    and then Get_Long_Description (Make_Topic'Result) = Long_Description
    and then Is_Topic_Mode (Make_Topic'Result);
```

Body mirrors `Make_Direct_Command` (`Cmd := Make_Command (Name);` then
`Cmd.Long_Description := Long_Description; Cmd.Mode := Mode_Topic;`).

**Short description decision.** REQ-TOPIC-003 fixes the factory signature to
`(Name, Long_Description)` but the `Topics:` listing (REQ-TOPIC-005/006) needs
a short line per topic, and `Command` has **no `Set_Description` today**
(short descriptions are only settable through the `Make_*` factories). This
spec therefore adds the missing accessor, which is also useful for plain
commands:

```ada
--  Set the short description (help listings).  @relation(REQ-TOPIC-003)
procedure Set_Description (Cmd : in out Command; Description : String_Type)
  with Post => Get_Description (Cmd) = Description;
```

Canonical topic declaration:

```ada
Concepts : Cmd.Command :=_Cmd.Make_Topic (To_String_Type ("concepts"),
                                          To_String_Type ("multi-line free text ..."));
Cmd.Set_Description (Concepts, To_String_Type ("Background reading on the domain model"));
Add_Subcommand (Root, Concepts);
```

*Alternative considered and rejected:* a 3-param `Make_Topic (Name,
Description, Long_Description)` overload — with both `Description` and
`Long_Description` parameters, positional call sites become error-prone
(`Make_Topic (N, S)` reads as "which text is this?"); an explicit
`Set_Description` keeps the sdoc-mandated factory shape and is self-documenting.
Revisit only if Phase 3 usability review prefers the overload.

### 3.3 `Section_Topics` in the Help IR (`libs/cli/src/aclida-cli-help.ads`)

`Section_Kind` gains its 14th value, placed **immediately after
`Section_Subcommands`** (matching the default render order, per
REQ-TOPIC-005):

```ada
Section_Subcommands,            --  table of subcommands grouped by category
Section_Topics,                 --  help-only entries (when any) @relation(REQ-TOPIC-005)
Section_Environment_Variables,
```

Content kind: `Content_Definition_List` reusing `Definition_Entry`
(`Left_Column => topic name`, `Right_Column => short description`); the
`Annotations`, `Is_Deprecated`, `Is_Hidden` components stay default — identical
to the `Section_Exit_Codes` precedent. No IR record changes. Enum insertion
mid-sequence follows the verified rule above (check all
`case ... Section_Kind` sites during Phase 3; exit codes already proved the
mid-insertion is safe with explicit `when` branches).

## 4. Interface Design

### 4.1 Registration (REQ-TOPIC-003 — no changes to `Root_Command` API shape)

Topics register through the **existing** `Add_Subcommand` overloads exactly
like subcommands: normal alias, category, hidden-state handling; bounded by
existing constraints. **Handler-attachment prevention** — every entry point
that accepts a handler gains a precondition (the framework's standard
"assertion" for programming errors, matching wide use of `Pre => ...` in
this codebase; see `Register_Global_Hook`, `Add_Exit_Code`):

* `Add_Subcommand (Root, Cmd, Handler)` and the `Child_Id`/`Parent_Id`
  overloads with a `Handler` parameter:
  `Pre => Handler = null or else not Cmd.Is_Topic_Mode` (non-null-Handler +
  topic = programming error; passing `null` to a topic stays legal — that is
  how the no-handler overloads behave anyway).
* `Set_Handler (Root, Command_Id, Handler)` on `Root_Command`:
  `Pre => not Is_Topic_Mode (Get_Command (Root.Registry, Command_Id))` — the
  post-registration mutation path is covered too, so no executable topic can
  exist through any public API.
* **Belt-and-braces:** even if a handler were smuggled onto a topic by a
  future internal path, the dispatch bypass (§4.3) runs *before* engine
  dispatch, so the handler is unreachable. Topic-with-handler can exist in no
  reachable state.

### 4.2 Dispatch bypass — `Run` control flow (REQ-TOPIC-004)

`Run` (`aclida-cli-commands-root_command.adb`, Step 6 → Step 7):

* **Placement:** immediately after resolution succeeds
  (`Cmd.Is_Resolved (Resolution)` check at ~L2722, *before* the Step 6.5
  unknown-command-at-root heuristic and *before* Step 7 context creation).
  Rationale: the requirement forbids hooks, middleware, validation, and help
  rendering for topics; placing the check before context creation makes
  skipping all of those structural, not conditional.
* **Guard:** `Is_Topic_Mode (Cmd.Get_Command (Root_Cmd.Registry,
  Cmd.Path_Leaf (Resolution.Path)))`.
* **Body:** emit the topic's `Get_Long_Description` raw via the existing
  output machinery — `Term.Emit (Stdout_Sink, Term.Plain (Long_Desc))`; return
  `Exit_Success`. No trailing newline logic beyond what `Term.Emit` applies to
  the text itself; no word-wrapping, no `Help.Builder` call, no `Help_Document`.
* **Remaining arguments:** per REQ-TOPIC-001 scope, "resolving a topic name
  ends the dispatch" — leftover tokens are not diagnosed and not dispatched.
* The bypass is one private body-level helper shared with the built-in help
  routing:

  ```ada
  --  Internal: emit a topic's long description raw to stdout (the single
  --  dispatch-bypass surface; used by Run and by Handle_Help).
  procedure Emit_Topic_Description (Root : Root_Command_Access; Topic_Id : Cmd.Command_Id);
  ```

### 4.3 Built-in help routing (REQ-TOPIC-007, Should)

`Handle_Help` (body ~L1153) walks `app help a b c` name-by-name via
`Cmd.Find_Subcommand`. Change after each name resolves:

* if the newly resolved command `Is_Topic_Mode` → call
  `Emit_Topic_Description` and return success (exit code untouched = 0);
* otherwise continue the walk; non-topic and unknown-name behaviours are
  **unchanged** (existing `Generate_Help` path / unknown-command diagnostic).
* `app help` with no arguments → existing root-help path, which now inherits
  the `Topics:` section automatically through the builder (§4.4).

The 2nd-level guard guarantees the requirement's "MUST NOT re-enter the Help
IR builder": a topic name in `app help <topic>` branches to the raw-text
helper instead of `Generate_Help (Current_Root, Current_Id, Path)`.

### 4.4 Help builder (`libs/cli/src/aclida-cli-help-builder.adb`, REQ-TOPIC-005)

1. **Default order**: insert `Section_Topics` after `Section_Subcommands` in
   `Default_Order` (~L1051).
2. **Section assembly** (`Build_Section` dispatch case), following the
   `Section_Exit_Codes` block exactly:

   ```ada
   when Section_Topics =>
      --  Declared help-only entries @relation(REQ-TOPIC-005)
      --  Populated ONLY when >= 1 non-hidden Mode_Topic child exists;
      --  omitted otherwise, keeping existing help outputs byte-identical
      --  (opt-in surface, mirroring the exit-codes rule).
   ```

   * Detection: walk `The_Cmd`'s children via `Get_Subcommand_Id (1 .. n)` —
     registration order — and include child iff
     `Is_Topic_Mode (Child) and then not Is_Hidden (Child)`.
   * Ordering: registration order, identical to the `Section_Subcommands`
     listing (`Link_Subcommand` appends → vector order is registration order);
     deterministic, no sorting needed @relation(REQ-TOPIC-005).
   * Entries: `Definition_Entry'(Left_Column => Child.Name,
     Right_Column => Child.Description, ...)`.
   * Zero qualifying children → return `Invisible_Section` (section omitted
     entirely; the exact exit-codes emptiness rule).
   * Per-section machinery (`Set_Section_Order`, `Hide_Section`/
     `Show_Section`, `Set_Section_Renderer`) picks the kind up for free — it
     dispatches on the enum; only the `Default_Order` literal must change.

### 4.5 Terminal renderer (REQ-TOPIC-006)

* **No renderer dispatch branch is needed**: the generic
  `Content_Definition_List` path (heading + definition-list rendering)
  renders the section, as proven by the exit-codes reconciliation. Topic lines
  therefore inherit the exact same column-alignment, indentation, and
  width-aware description-wrapping behaviour as the `Commands:` section —
  same visual grammar by construction, satisfying REQ-TOPIC-006's
  "definition-list style matching Commands:".
* No `(topic)` markers in terminal output — the separate heading *is* the
  disambiguation (REQ-TOPIC-006; annotation is completion-only, §4.6).
* Heading text via the existing configurable-title pattern
  (`Aclida.Defaults`, @relation(REQ-TOPIC-006)):

  ```ada
  function Title_Topics_Default return String_Type;   --  "Topics:"
  --  Defaults_Configuration gains: Title_Topics : String_Default_Func;
  ```

  Builder wiring: `Title => Aclida.Defaults.Config.Title_Topics.all`, like
  `Title_Exit_Status` for the exit-status section.  *Current state (Track 2
  W5):* config-v2 (ADR-0037) retired `Aclida.Defaults.Config` and the
  `Title_*` functions; the builder translates the literal `"Topics:"`
  (msgctxt `section-title`) through the i18n seam.

### 4.6 Completion (REQ-TOPIC-008, Should)

`Aclida.CLI.Completion.Engine.Get_Subcommand_Completions` already iterates all
children and does **not** filter by mode — topics are already returned. The
only change is the annotation: when `Is_Topic_Mode (Sub_Cmd)`, append the
`"(topic)"` marker to the descriptive text:

```ada
Desc : constant String :=
  As_UTF_8 (Cmd.Get_Description (Sub_Cmd))
  & (if Cmd.Is_Topic_Mode (Sub_Cmd) then " (topic)" else "");
```

* Prefix filtering, quote handling, ordering: untouched — identical treatment
  flows through `Filter_By_Prefix`.
* Machine-readable formats: every shell backend (bash/zsh/fish/PowerShell)
  carries the description as text via `Format_Output`, so the suffix lands in
  a format-appropriate place in all of them; no per-backend code.
* Empty-description topics: `" (topic)"` still annotates the bare entry (the
  marker is the point of the requirement); description `""` ⇒ output
  `"(topic)"` — acceptable and test-pinned.

### 4.7 Runtime diagnostic (REQ-TOPIC-009)

Where: `Run`'s engine-dispatch outcome handling, the `when Exec.No_Handler =>`
branch (~L3051). **This branch changes meaning: today it prints help and
returns `Exit_Success`; under this feature it becomes the
forgotten-handler diagnostic.** Design:

```ada
when Exec.Exec_No_Handler =>
   --  A topic can never reach dispatch (bypass §4.3), but a hypothetical
   --  leak path still honours REQ-TOPIC-004:
   if Is_Topic_Mode (Resolved_Cmd) then
      Emit_Topic_Description (Root_Cmd, Resolved_Cmd_Id);
      return Exit_Success;
   end if;
   --  REQ-TOPIC-009: declared runnable but nothing to run
   Term.Emit_Line (Stderr_Sink, Term.Plain
     (To_String_Type ("Error: no handler attached for command '")
      & Get_Path_String (Root_Cmd, Resolution.Path) & To_String_Type ("'.")
      & To_String_Type ("The command is declared executable (mode Normal/Direct/Hybrid) but"
                        " has no handler; attach one (Add_Subcommand with Handler or"
                        " Set_Handler), or declare it as a help topic (Make_Topic).")));
   return Exit_Usage_Error;
```

* **Exit code decision:** `Exit_Usage_Error` (2) from `Aclida.Defaults` — the
  failure is a dispatch/contract failure visible to the invoking user, not an
  unexpected framework crash (`Exit_Internal` stays reserved for the
  `when others` internal-error handler at the bottom of `Run`).
* **Wording:** names the resolved path, states the missing handler, states the
  declared-executable mismatch, and names both remedies — clearly distinct
  from `"Error: Unknown command '...'"`.
* **Compatibility note (the one real behaviour change in this feature):**
  handler-less commands today silently fall back to help + success. After
  this feature, *only* `Mode_Topic` commands get that courtesy; every other
  handler-less command is a diagnostic. See R-1.

## 5. SPARK Strategy

Feature spark level: **candidate** (gold for the core library unchanged).
Same measured posture as the exit-code feature:

* `Aclida.CLI.Command` keeps `SPARK_Mode => On`; new surface is an appended
  enum literal, an expression function (`Is_Topic_Mode`), `Make_Topic` (simple
  function, provable postconditions in the sdoc shape), and `Set_Description`
  (single assignment + post). All proof-friendly.
* Measured-baseline rule (exit-code spec §11) still applies: `Command` is
  already non-SPARK-legal at baseline (`Prerequisites` equality); the feature
  must not worsen any unit's provability class — verify with
  `alr exec -- gnatprove -P aclida_cli.gpr -u aclida-cli-command.ads` before
  and after during Phase 6.
* `Root_Command` body, Help.Builder body, Completion engine: outside proof
  scope today; new code follows the loop-invariant-light, access-island
  patterns already used there.
* `Enum literal position`: compile-time exhaustiveness of `case Command_Mode`
  is the enforced guard per REQ-TOPIC-002's comment — Phase 3 greps and
  compiles every dispatch site (currently none are `case`-based).

## 6. Dependencies

* **No new external dependencies.** Topics are registry `Command` records
  bounded by existing `Max_Commands` / `Max_Subcommands`; no config-variable
  additions to `libs/cli/alire.toml` (unlike exit codes, nothing new is
  counted per-search).
* No ADR referenced beyond existing ones (ADR-0003 gold target, ADR-0006
  string abstraction, ADR-0015 captured handles). **ADR-0022** (explicit
  declaration vs inference) is written separately; this spec states the
  decision but does not produce the ADR.
* String-Type mandate: every new public parameter/return is `String_Type`;
  backends standard + one wide + uxstring validated in the battery (§7.3).

## 7. Error Handling

### 7.1 Declaration-time (programming errors → preconditions, no exceptions)

* `Set_Handler` on a topic / `Add_Subcommand` with `Handler /= null` on a
  topic → violated `Pre` (§4.1), the framework's assertion idiom.
* `Max_Subcommands` / alias / category bounds: existing preconditions
  unchanged.

### 7.2 Run-time (Result-style pipeline, no exceptions)

* Topic dispatch: cannot fail — resolution failure is handled by the existing
  unknown-command machinery before the bypass; successful resolution returns
  `Exit_Success` unconditionally (REQ-TOPIC-004).
* Missing handler: `Exit_Usage_Error` diagnostic (§4.7) through the existing
  stderr `Term.Emit_Line` path.
* `app help <unknown>`: existing behaviour untouched.

### 7.3 Test strategy sketch (multi-backend AUnit, new suite
`libs/cli/tests/src/aclida_help_topic_tests.adb(+.ads)`, registered in
`aclida_cli_tests.adb`)

1. **Command unit:** `Is_Topic_Mode (Make_Topic)`, name/long-description
   postconditions, `Get_Mode = Mode_Topic`; `Set_Description` post;
   `Is_Topic_Mode (Make_Command) = False`.
2. **Dispatch bypass:** `Run` on an app whose subcommand is a topic → stdout
   byte-equals the long description (captured sink), returns `Exit_Success`,
   contains no `Usage:` / `Topics:` banner; a registered per-command hook
   attached at `On_Before_Execute` provably did **not** fire.
3. **Help IR:** builder with ≥1 topic → `Section_Topics` present,
   registration order, hidden topics excluded; zero topics → section absent
   (byte-identical golden).
4. **Renderer golden:** `Topics:` heading + aligned definition list identical
   in style to `Commands:`; narrow-width description wrapping;
   `Hide_Section (Section_Topics)` and `Set_Section_Order` honoured.
5. **Built-in help:** `app help <topic>` → raw long description +
   `Exit_Success`; `app help <command>` unchanged; `app help` lists
   `Topics:` when any; `app help <unknown>` unchanged.
6. **Completion:** `Get_Subcommand_Completions` includes topics with
   `"(topic)"` suffix, identical prefix filtering; no-topic app → outputs
   unchanged.
7. **REQ-TOPIC-009:** handler-less Normal leaf → stderr diagnostic naming the
   path + `Exit_Usage_Error`; the *same* command redeclared via `Make_Topic`
   → success (the pairing test from the requirement COMMENT); wording distinct
   from unknown-command error.
8. **Regression:** full battery green on `standard` + one wide backend +
   `uxstring`; all existing help goldens byte-identical except apps declaring
   topics.

## 8. Risks and Open Questions

* **R-1 (behaviour change, needs human sign-off):** §4.7 makes *every*
  handler-less non-topic command an error instead of a help fallback. The
  common "group command with subcommands and no handler" idiom (`app remote`)
  is affected even though it is not the "forgotten handler" failure the
  requirement targets. Strict reading of REQ-TOPIC-009 is implemented here
  (requirement is Must and unconditional; conflicts with nothing explicitly
  approved since `app remote` help fallback was never a requirement).
  *Alternative* (would need a requirements amendment): gate the diagnostic on
  `not Has_Subcommands`, keeping help for group commands. Escalate during
  phase 7 review if the battery reveals the strict reading is too disruptive.
* **R-2 `Make_Topic` short-description ergonomics:** the sdoc signature offers
  no slot for the listing description; this spec adds `Set_Description`
  (§3.2). If Phase 3 usability review prefers a 3-param factory overload
  instead, the builder/renderer/tests are unaffected.
* **R-3 enum insertion order:** `Section_Topics` inserted mid-`Section_Kind`
  and `Mode_Topic` appended — grep all `case Section_Kind` sites in Phase 3
  (the mid-insertion precedent from exit codes proved safe; explicit `when`
  branches added where compilers flag gaps).
* **R-4 long-description emission fidelity:** raw text must be byte-identical
  across backends — no `To_Latin_1` round-trips, no wrapping; test 2 above
  pins bytes on all three validated backends.
* **O-1** Should the bypass also suppress `On_Finalize` (the exit-code-era
  hook documented as "fires on all paths")? Requirements say *any hook* is
  bypassed — spec follows the requirement; flagged for the ADR-0022 text.
* **O-2** Aliases of topics: `app help <alias>` and completion of aliases
  work via existing `Matches_Name` / alias vectors; direct alias dispatch also
  bypasses (resolution path is identical). Confirm with an AUnit case.

## 9. Phase handoffs

* **Phase 3 (spec-to-ads):** §3 and §4 signatures — `Command_Mode` literal,
  `Is_Topic_Mode`, `Make_Topic`, `Set_Description`, `Section_Topics`,
  `Title_Topics`; `Pre` blocks on handler-taking registration; compile via
  `cd libs/cli && alr build` (link errors expected until Phase 6).
* **Phase 4 (spec-to-test):** §7.3 items 1–8 as failing-first AUnit suites.
* **Phase 5 (example-update):** showcase_app declares two topics with short +
  long descriptions; expected-help goldens updated.
* **Phase 6 (ada-implement):** bodies per §4, battery + gnatprove.
* **Phase 7 (validate):** format, prove, full battery, roadmap update through
  `tools/roadmap.ts`, `deps` validation.

---

## 10. Decision log (orchestrator, 2026-09-24 — autonomous mode)

* **R-1 (REQ-TOPIC-009 scope) — RESOLVED.** The diagnostic fires only for
  an *execution leaf*: resolved command with `Mode /= Mode_Topic`, no
  handler, AND no registered subcommands. A bare group invocation
  (`app remote`) resolves through the `Exec_No_Handler` branch today and
  currently shows help + `Exit_Success`; that behaviour stays
  byte-identical (group-command idiom preserved, no test churn).
  REQ-TOPIC-009 amended with a SCOPE NOTE. This is dispatch-path scoping,
  not intent inference — `Mode_Topic` remains the only explicit way to
  declare a valid no-handler entry (recorded in ADR-0022).
* **R-2 (`Set_Description` escalation) — RESOLVED differently.** No
  `Set_Description` is added. `Make_Topic` mirrors the factory family
  exactly: `Make_Topic (Name; Description := Empty; Long_Description :=
  Empty)` — every existing factory takes `Description` second, and
  `Add_Subcommand` carries no description parameter, so the short
  description must come from the factory. REQ-TOPIC-003 amended. The
  sdoc's original three-parameter alternative is effectively adopted, but
  with `Description` (not `Long_Description`) as second positional, to
  keep positional-call parity with `Make_Command`.
* **Phase 3 handoff amendment:** `Set_Description` is DROPPED from the
  §9 Phase-3 list; implement `Make_Topic` with the family-mirroring
  signature instead.
* **O-1 (hooks under bypass):** confirmed per requirement — the topic
  bypass skips all hooks including `On_Finalize`; ADR-0022 must record
  the deliberate divergence from the "On_Finalize fires on all paths"
  comment for the normal execution path.
