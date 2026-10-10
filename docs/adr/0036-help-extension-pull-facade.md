# Help Extension Contract as a Pull Facade over the Owning Document Handle

* Status: accepted (human design gate 2026-10-10, answers A1-A4 in `workflow/help-extension-contract-v2/questions.md`)
* Deciders: Project maintainers (human gate of the `help-extension-contract-v2` design episode, Track 2 decision A23)
* Date: 2026-10-10
* Extends: ADR-0019 (§ Decision Outcome — `Terminal_Buffer` is the value a custom section renderer returns; the Option C rejection is reaffirmed for the extension contract)
* Amends: ADR-0013 (§ Root_Command Features — the per-section renderer override now receives the document handle, not a section value)

## Context and Problem Statement

The help pipeline (`Command IR → Help.Builder → Help IR → Help.Renderer`,
`docs/tech-specs/help-pipeline-redesign.md`) lets an application replace the
rendering of any single section with a callback,
`Aclida.CLI.Help.Renderer_Func`. Since its introduction that callback has
taken the section **by value**:

```ada
type Renderer_Func is access function (Section : Help_Section; Width : Positive) return String_Type;
```

`Help_Section` carries inline bounded formal vectors (groups × entries ×
annotations) and is 754,624 bytes on the `standard` backend and 1,936,448
bytes on `vss`; `Help.Layout`'s list primitives take a `Definition_List`
(47–121 KB) the same way. GNAT passes these `in` parameters by reference, so
nothing is copied today and the 8 MiB stack probes pass — but by-reference
passing of a by-copy record is a compiler choice, not a language guarantee.
Track 2 W2 removed every other stack-sized object from the public surface
(opaque owning `Help_Document` handle, A22; private `Section_Vector`, A23)
and recorded this last one as KI-040.

The framework is AoRTE by design: no run-time error by construction, callers
prove contracts. How should the extension contract give a custom renderer
access to a section's content so that nothing larger than a few KiB ever
crosses the contract, the document cannot be freed or retained by the
callback, and styled output stays within the ADR-0019 invariant?

## Decision Drivers

* **No stack-sized object in a public contract**, on any of the five
  anystrings backends (`standard`, `wide_string`, `wide_wide_string`,
  `uxstring`, `vss`), independently of how a compiler chooses to pass
  parameters.
* **Invalid states impossible** (the A22/A23 philosophy, CONOPS 7.1): a
  callback must be unable to free, rebuild, copy or retain the document it
  reads — enforced by the language, not by documentation.
* **Proof-friendly**: every query total under an explicit `Pre`, with a
  `Post` bounded by a configuration constant, so a SPARK custom renderer can
  prove its loops (ADR-0003 ladder).
* **Styled-ready without ANSI splicing** (ADR-0019 structural invariant):
  a custom renderer must be able to emit styled text without ever putting
  escape bytes into a `String_Type`.
* **One signature change**: the pending ADR-0019 migration of the default
  renderer (from `Aclida.Style.Render` to `Styled` spans) must not force a
  second change of the extension contract.
* **Pre-release**: breaking the contract is free; `help_demo` and the test
  suite are the only callers.
* **Cross-framework evidence** (survey in the tech spec §3): none of picocli,
  clap, click, cobra, optparse-applicative passes a section object by value
  to an extension; the converging shapes are a facade over the live model
  (picocli `IHelpSectionRenderer.render(Help)`, cobra `SetHelpFunc(*Command)`)
  and incremental emission into a styled value or stream (clap `StyledStr`,
  click `HelpFormatter`).

## Considered Options

* **Option A — explicit by-reference parameter**: keep `Help_Section` public
  and pass `not null access constant Help_Section` (and `access constant
  Definition_List` in `Help.Layout`).
* **Option B — pull facade over the owning handle** (chosen): the callback
  receives `Help_Document` (limited, mode `in`) and a section position, and
  reads content through query functions of `Aclida.CLI.Help` with
  `Pre`/`Post`; the IR records become private; the callback returns an
  `Aclida.Terminal.Terminal_Buffer`.
* **Option C — streaming visitor**: the callback is a procedure writing into
  an `aliased in out Aclida.Terminal.Terminal` sink (the injected-sink `Run`
  shape of FUNC-CMD-022).
* **Option D — shrink the IR only**: replace the inline bounded vectors by
  heap-backed `Unbounded_Vectors` so that `Help_Section` becomes small, and
  keep the by-value contract.

## Decision Outcome

Chosen option: **Option B — pull facade over the owning handle**, because it
is the only option that removes the large types from the public surface
*and* makes the lifetime rule a compile-time property *and* keeps the output
a value, while matching the strongest precedent (picocli) and the direction
the human set in A23.

The contract (full sketch with contracts in
`docs/tech-specs/help-extension-contract-v2.md` §4–§5):

```ada
subtype Section_Index is Positive range 1 .. Max_Sections;
subtype Group_Index   is Positive range 1 .. Max_Groups_Per_Section;
subtype Entry_Index   is Positive range 1 .. Max_Entries_Per_Section;

type Renderer_Func is access function
  (Document : Help_Document; Section : Section_Index) return Aclida.Terminal.Terminal_Buffer;

--  Document:  Section_Count, Document_Width, Application_Name, Find_Section, Has_Section
--  Section:   Kind_Of, Title_Of, Description_Of, Is_Visible, Content_Kind_Of, Text_Of,
--             Is_Wrapped_On_Render, Group_Count
--  Group:     Group_Title, Group_Description, Group_Display_Priority, Group_Overflow_Count,
--             Is_Overflow_Group, Entry_Count
--  Entry:     Entry_At (returns a Definition_Entry, <= 8 KiB on every backend)
--  Default:   Help.Renderer.Render_Section (Document, Section) return Terminal_Buffer
```

Every query has `Pre => Is_Built (Document) and then <index bounds>` and a
`Post` bounded by the configuration constants; list sections are presented
uniformly as groups (a plain definition list is one untitled group).
`Help_Section`, `Section_Content`, `Section_Group`, `Group_List` and
`Definition_List` move to the private part of `Aclida.CLI.Help`; the two
list-taking primitives of `Help.Layout` move to a **private child**
`Aclida.CLI.Help.List_Layout`; `Help.Layout` keeps its `String_Type`
primitives public. A compile probe asserts, per backend, that every public
help type is at most 8 KiB, and that the private types are not nameable.

### Positive Consequences

* KI-040 is closed structurally: no public help contract passes or returns
  anything larger than a `Definition_Entry` (≤ 1 KiB at the default
  configuration, ≤ 3.5 KiB at the maximum one on `vss`), on every backend,
  whatever the compiler's parameter-passing choice.
* The lifetime rule is a language rule: an `in` formal of a limited type
  cannot be passed to `Free` / `Build_Help_Document` (`in out`), cannot be
  copied, cannot be `'Access`-ed. The handle is valid for the dynamic extent
  of the call and `Generate_Help_Core` releases it afterwards, as today.
* A custom renderer composes `Plain` / `Styled` / `&` / `Append_Newline`
  buffers and never touches ANSI; the pipeline materialises styles with the
  same capability snapshot as the default renderer. The contract survives
  the ADR-0019 renderer migration unchanged (only `Render_Section`'s span
  content becomes styled).
* The default rendering of any section is reusable from inside a callback
  (`Render_Section`), the picocli `help.optionList()` pattern, so decorating
  the framework's output is one call.
* The facade's `Post`s are the proof lever for applications; tests read
  sections through the same contract, which retires `Help.Test_Seam`'s
  by-reference section view.
* The internal IR representation is free to change later (e.g. heap-backed
  vectors) without touching the public surface.

### Negative Consequences

* Breaking change for the two existing custom renderers (`help_demo`
  scenario 4, four test renderers) and for every test reading sections
  through the seam — mechanical, pre-release, listed in the tech spec §9–§10.
* Custom renderers gain `with Aclida.Terminal;` (already a dependency of
  `aclida_cli`).
* Until the ADR-0019 migration of `help-renderer.adb` is done,
  `Render_Section` returns an unstyled buffer (the default path still
  produces ANSI inside a `String_Type`, which must not be lifted into a
  `Terminal_Buffer`). Recorded as an interim limitation, not hidden.
* One more (private) unit, `Aclida.CLI.Help.List_Layout`, and two test-seam
  fixtures replace the direct `Definition_List` / `Group_List` construction
  in the layout and overflow-routing tests.
* `Help.Builder.Test_Seam`'s `Append_Group_Entry` cannot keep a private type
  in its visible part; it becomes a routing fixture with small summary
  records.

## Pros and Cons of the Options

### Option A — explicit by-reference parameter

`Renderer_Func (Section : not null access constant Help_Section; Width : Positive) return String_Type`.

* Good, because it removes the compiler dependency with a one-token change
  and keeps the existing accessors (`Section.Content.Groups`, …).
* Good, because the test seam already hands out `access constant Help_Section`.
* Bad, because `Help_Section`, `Group_List` and `Definition_List` stay
  public: an application can still declare a 754 KB–1.9 MB object on its
  stack, which is exactly the "invalid state" A23 set out to make impossible.
* Bad, because an access-to-constant parameter in a SPARK spec drags the
  ownership rules into every application that wants to prove its renderer,
  for no proof benefit.
* Bad, because it keeps the renderer bound to the IR's physical shape
  (discriminated `Section_Content`, nested vectors), so any later IR change
  is a public break again.

### Option B — pull facade over the owning handle (chosen)

* Good, because nothing larger than a `Definition_Entry` crosses the
  contract, and the bound is asserted by the compile probe on every backend.
* Good, because the lifetime rule is enforced by Ada's mode and limitedness
  rules, not by a comment.
* Good, because every query is total under a stated `Pre` and bounded by a
  `Post`; SPARK callers prove their loops from the `Post`s.
* Good, because the returned `Terminal_Buffer` is styled and ANSI-free by
  construction (ADR-0019 Option A), and it is the shape clap's `StyledStr`
  validates at scale.
* Good, because the IR representation becomes an implementation detail.
* Bad, because it is the largest API change of the four (new query surface,
  private types, seams rewritten), although the callers are two.
* Bad, because reading an entry copies it (≤ 8 KiB) instead of aliasing it —
  a cost that is the point of the design.

### Option C — streaming visitor

`procedure (Document : Help_Document; Section : Section_Index; Sink : aliased in out Aclida.Terminal.Terminal)`.

* Good, because the output is never copied and the shape matches the
  injected-sink `Run` overload (FUNC-CMD-022) and click's `HelpFormatter`.
* Bad, because ADR-0019 already rejected this shape (its Option C) for the
  renderer: the output stops being a value. `Generate_Help` returning a
  `String_Type` would have to open a `Capture` sink internally (an `Open`
  with side effects; colour resolved by the sink, so `Capture + Auto` means
  no colour), the framework could no longer post-process or measure a
  section, and tests could only inspect through capture.
* Bad, because `Terminal` has unknown discriminants and `Open` has side
  effects: a callback cannot create a scratch sink, so composing two
  renderers is impossible.
* Bad, because a stateful handle in the callback is hostile to SPARK (the
  same argument as ADR-0019).

### Option D — shrink the IR only

Replace the inline bounded `Definition_List` / `Group_List` by
`SPARK.Containers.Formal.Unbounded_Vectors` (as `Allowed_Value_Details`
already is) so that `Help_Section` becomes small, and keep the by-value
contract.

* Good, because it also reduces the library's own heap footprint (12–31 MB
  per document today) and removes the heaviest-variant cost.
* Bad, because it keeps the renderer coupled to the IR's physical shape and
  keeps the by-value contract: the size would be small *now*, with nothing
  preventing the next field from making it large again — the probe would
  catch it, but the contract would not prevent it.
* Bad, because it changes equality functions, the builder and every seam
  for a result the facade obtains without touching the representation.
* Recorded as a possible later internal improvement ("HELP-IR-SLIM", tech
  spec §11), orthogonal to this decision.

## Links

* Design: `docs/tech-specs/help-extension-contract-v2.md` (contracts, survey, migration, open questions)
* Amends: `docs/tech-specs/help-pipeline-redesign.md` §4.4 (section-level customisation API)
* Closes: KI-040 (`docs/known-issues.md`) on implementation
* Related: ADR-0003 (SPARK ladder), ADR-0006 (`String_Type` mandate), ADR-0015 (captured handles, no name lookup), ADR-0019 (terminal output abstraction), ADR-0013 (Run entry point and injected sinks)
* Track 2 decisions A20, A22, A23 (`workflow/track2-review-campaign/questions.md`)
