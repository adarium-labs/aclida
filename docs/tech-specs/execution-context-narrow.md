# Technical Specification: Execution Context Narrowing — Hard Deletion of Name/Index Lookup

**Requirements:** FUNC-ECN-001, FUNC-ECN-002, FUNC-ECN-003, FUNC-ECN-004, FUNC-ECN-005, FUNC-ECN-006, FUNC-ECN-007, FUNC-ECN-008, FUNC-ECN-009, FUNC-ECN-010, FUNC-ECN-011
**Date:** 2026-05-18
**Status:** Implemented (roadmap EXECUTION-CONTEXT-NARROW done)
**ADR:** `docs/adr/0015-ban-name-and-index-lookups-in-handlers.md`
**Predecessors:**
* `docs/tech-specs/handler-captured-arg-access.md` (FUNC-HCAA-001..005)
* `docs/tech-specs/validation-callback-arg-ref.md` (FUNC-VCAR-001..007)
**Roadmap:** `EXECUTION-CONTEXT-NARROW`

## 1. Overview

This feature completes the migration begun by HANDLER-CAPTURED-ARG-ACCESS and
VALIDATION-CALLBACK-ARG-REF by **deleting** the remaining name- and index-based
lookup surface from `Aclida.CLI.Context`. The predecessor features established
the captured-handle pattern in user handlers (HCAA) and removed the last
library-internal by-name lookup site in the validation closures (VCAR).
This feature is therefore a hard cut: every public accessor enumerated in
FUNC-ECN-001..006 is removed in the same change set that migrates the last
122 call sites to captured handles.

Because Aclida is pre-1.0 (see ADR-0015 §6.3 and FUNC-ECN-001 COMMENT), the
deletion is not preceded by a `pragma Obsolescent` grace period; the project
chooses a single coordinated atomic migration over a transitional alias
window.

The phase is dominated by **mechanical migration**, not by new design. The
type system, the storage layout of `Execution_Context`, and the captured-handle
accessor vocabulary (`Is_Set`, `Get_Value`, `Flags.Is_Set`) are all already in
place; this feature removes obsolete fields, deletes obsolete subprograms, and
rewrites call sites to use what is already there.

## 2. Affected Packages

### 2.1 Primary surface (the deletion target)

| File | Phase 3 change |
|------|----------------|
| `libs/cli/src/aclida-cli-context.ads` | Delete five lookup subprograms (`Get_Argument` ×2, `Get_Argument_Ref`, `Get_Option (Name)`, `Get_Flag`), delete the two collection-view fields (`Arguments`, `Options`) from the `Execution_Context` record, delete the `Argument_Vectors`/`Argument_Vector`/`Argument_Entry` types, delete `Argument_Count`, delete the matching `Has_Value`/`Get_Value` overloads on `Argument_Result` and `Option_Result` if they become orphaned, and delete the corresponding `Add_Argument` / `Add_Option` mutators. |
| `libs/cli/src/aclida-cli-context.adb` | Delete the bodies for every subprogram removed in the spec. Rewrite the two internal sites at L125 (`Get_Argument_Or` → `Get_Argument`) and L168 (`Get_Option_Or` → `Get_Option`) so they no longer call deleted symbols — see §6 for the wrapper-removal question. |
| `libs/cli/src/aclida-cli-commands-root_command.adb` | Migrate the three index-based call sites (L1022, L2261, L2305) to read directly from the AST/registered argument list during population, removing the `Ctx.Get_Argument (Context, I)` indirection. |

### 2.2 Adjacent legacy accessors not enumerated by FUNC-ECN-001..006

The following public symbols in `aclida-cli-context.ads` use the same banned
identity-resolution pattern but are not named explicitly by the
requirements set. They are flagged here as open questions for the human gate
(§9, Q1): the design's working assumption is **delete them in this feature**
because leaving them would re-open the banned pattern under a different name
and violate the spirit of FUNC-ECN-010.

* `Get_Argument_Or (Ctx, Name, Default) return String` (`context.ads:344`)
* `Get_Option_Or (Ctx, Name, Default) return String` (`context.ads:381`)
* `Get_Option_Values (Ctx, Name) return Value_Vector` (`context.ads:386`)
* `Has_Typed_Arg (Ctx, Name) return Boolean` (`context.ads:508`)
* `Get_Local_Option (Ctx, Name)` / `Get_Parent_Option (Ctx, Name)` /
  `Get_Root_Option (Ctx, Name)` / `Get_Option_Chain (Ctx, Name)` /
  `Get_Option (Ctx, Name, Strategy)` — the level-aware variants at
  `context.ads:400-435`.

The level-aware variants are the more interesting case: they exist because
`FUNC-PARSE-005` requires explicit access to options at specific levels of
the command hierarchy. Captured-handle access reads one populated object and
does not currently expose that per-level history. **Position:** keep the
level-aware accessors for now and treat FUNC-PARSE-005 as outside this
feature's scope. Open question Q2 in §9 confirms this with the human gate.

### 2.3 Internal infrastructure that becomes dead code

* The `Typed_Args_Storage` field on `Execution_Context` together with
  `Add_Typed_Arg_Ref` / `Has_Typed_Arg` / `Get_Argument_Ref` exists solely to
  support runtime name → `Argument_Access` resolution. Once
  `Get_Argument_Ref (Ctx, Name)` is deleted (FUNC-ECN-003), the only remaining
  consumers are `root_command.adb:1835` and `root_command.adb:2033`, which
  use `Has_Typed_Arg` to detect duplicate registration during population.
  Those two sites can be reframed by tracking population through the registered
  `Argument_Access` itself (e.g., `Args.Is_Set` after population, or by
  inspecting the AST without writing to `Execution_Context`). **Position:**
  delete `Typed_Args_Storage` and its mutator entirely; the framework no
  longer needs context-side name → handle indirection. Open question Q3.
* The `Arguments : Argument_Vector` and `Options : Extended_Option_Vector`
  fields are removed by FUNC-ECN-006. Their parsing-time population in
  `root_command.adb` (`Ctx.Add_Argument` / `Ctx.Add_Option`) becomes dead
  code and is deleted with them. Argument and option *runtime state* lives
  on the registered `Argument_Access` / `Flag_Access` / `Option_Access`
  objects from this point forward; the context no longer mirrors it.

### 2.4 Out of scope

* `Aclida.CLI.Validation.*` — already migrated by VCAR; no further change here.
* Display / help / introspection of registered arguments
  (`Aclida.CLI.Help.*`, `Aclida.CLI.Suggestions`) — these read command
  metadata, not execution context, and remain untouched.
* `Get_Unknown_Parameter` (`context.ads:474`) — uses 1-based indexing into a
  collector list, but that is a *content stream*, not identity resolution.
  It is explicitly preserved (see FUNC-ECN-010 COMMENT distinguishing
  "identity resolution" from "iteration over a content stream").

## 3. Type and API Deletion Strategy

### 3.1 Symbols deleted from `Aclida.CLI.Context`

The full deletion set in `aclida-cli-context.ads`:

```ada
--  Deleted by FUNC-ECN-001
function Get_Argument (Ctx : Execution_Context; Index : Positive)
   return Argument_Result;

--  Deleted by FUNC-ECN-002
function Get_Argument (Ctx : Execution_Context; Name : String_Type)
   return Argument_Result;

--  Deleted by FUNC-ECN-003
function Get_Argument_Ref (Ctx : Execution_Context; Name : String_Type)
   return Args.Argument_Access;

--  Deleted by FUNC-ECN-004
function Get_Option (Ctx : Execution_Context; Name : String_Type)
   return Option_Result;

--  Deleted by FUNC-ECN-005
function Get_Flag (Ctx : Execution_Context; Name : String_Type) return Boolean;
```

Additionally, removed under FUNC-ECN-006:

```ada
--  Inside the Execution_Context record:
Arguments : Argument_Vector (Max_Arguments);
Options   : Opt.Extended_Option_Vector (Opt.Max_Extended_Options);
```

And the corresponding population mutators that become unreachable:

```ada
procedure Add_Argument (Ctx : ..., Name, Value, Index);
procedure Add_Option   (Ctx : ..., Opt : Extended_Option);
```

If the human gate accepts Q1/Q3, also delete:

```ada
Get_Argument_Or, Get_Option_Or, Get_Option_Values,
Has_Typed_Arg, Add_Typed_Arg_Ref,
Typed_Args_Storage / Typed_Arg_Entry / Typed_Arg_Array,
Argument_Vectors / Argument_Vector / Argument_Entry,
Argument_Count.
```

The two `Has_Value` / `Get_Value` overloads on `Argument_Result` and
`Option_Result` lose their only callers and become dead helpers; they are
deleted along with the `Argument_Result` and `Option_Result` types
themselves.

### 3.2 Resulting shape of `Execution_Context`

After the cut, the record holds only command identity, the unknown-parameter
content stream, execution state, metadata, and the conflict-resolution
strategy. Argument and option *values* are no longer stored on the context;
they live on the registered argument objects:

```ada
type Execution_Context is record
   Command_Id        : Cmd.Command_Id_Extended;
   Command_Name      : String_Type;
   Command_Path      : Cmd.Command_Path (Cmd.Max_Path_Depth);
   Unknown_Params    : AST.Unknown_Parameter_Vector (AST.MAX_UNKNOWN_PARAMETERS);
   State             : Execution_State;
   Metadata          : Metadata_Vector (Max_Metadata);
   Conflict_Strategy : Opt.Conflict_Strategy := Opt.Local_Priority;
end record;
```

This is the smallest record that still satisfies every preserved requirement
(`FUNC-PARSE-005` if Q2 is accepted, `FUNC-PARSE-007`, `FUNC-CMD-004`,
`FUNC-CMD-005`, `FUNC-CMD-009`).

### 3.3 No replacement API

Per FUNC-ECN-010, no new public accessor is added that identifies a
registered argument, option, or flag by name or by integer index. The
captured-handle pattern documented in `handler-captured-arg-access.md` is the
sole supported access mechanism for registered arguments after this feature
lands.

## 4. Migration Sequence

The migration is ordered so the library compiles cleanly at each commit
boundary. The branch is built and tested with `alr build` and `alr run`
between every step; no step relies on follow-up cleanup to compile.

### Step A — Test fixture isolation (pre-work, optional)

Identify and isolate the AUnit tests that exist solely to exercise the
runtime name-resolution error path (e.g., "Get_Option returns Found=False
for unknown name"). FUNC-ECN-008 COMMENT permits retiring such tests outright
because the captured-handle API does not have that error surface — the
handle is always valid by construction.

### Step B — Library-internal migration (FUNC-ECN-007)

Five library-internal sites:

| Site | Current call | Replacement |
|------|--------------|-------------|
| `context.adb:125` (inside `Get_Argument_Or`) | `Get_Argument (Ctx, Name)` | Deleted with the wrapper (Q1). If Q1 is rejected, this wrapper must be rewritten to walk the registered-argument set directly — but the wrapper is itself banned by FUNC-ECN-010, so deletion is the consistent answer. |
| `context.adb:168` (inside `Get_Option_Or`) | `Get_Option (Ctx, Name)` | Same as above. |
| `root_command.adb:1022` | `Ctx.Get_Argument (Context, I)` inside an unknown-parameter diagnostic loop | Read the value directly from the AST positional token list or from the registered argument's `Get_Value`. The diagnostic does not need an `Execution_Context` round-trip. |
| `root_command.adb:2261` | `Ctx.Get_Argument (Context, 1)` for single-argument fast path | Same — replace with direct registered-argument access. |
| `root_command.adb:2305` | `Ctx.Get_Argument (Context, I)` inside a value-formatting loop | Same. |

Plus the two `Has_Typed_Arg` sites at `root_command.adb:1835` and `:2033`,
which under Q3 are reframed to inspect the registered argument's populated
state rather than asking the context whether a typed-arg ref was registered.

After Step B the library compiles with the lookup accessors still present
but unused. The remaining 117 call sites live in tests (41) and examples (76).

### Step C — Test migration (FUNC-ECN-008)

All 41 test call sites are rewritten to capture handles at fixture setup
time and call `Has_Value` / `Get_Value` (arguments and options) or
`Flags.Is_Set` (flags) in assertions. Each test that was previously asserting
"unknown name returns `Found=False`" is retired or rewritten to assert a
structural invariant on the registered set instead (FUNC-ECN-008 COMMENT).

The test files affected and their approximate count by file are recorded in
the roadmap inventory for this entry; the largest single test consumer is
`aclida_execution_tests.adb` (≈37 call-site matches today).

### Step D — Example migration (FUNC-ECN-009)

All 76 example call sites are rewritten. The migration pattern is uniform:

```ada
--  Before — registration only, lookup in handler body
App : constant Command := Create ("hello")
   .Add_Argument (Named ("name").Default_Value ("World"))
   .Handler (Greet'Access);

procedure Greet (Ctx : Context) is
begin
   Put_Line ("Hello, " & Ctx.Get_Argument ("name").Get_Value & "!");
end Greet;

--  After — captured handle, no Ctx lookup
Name_Arg : constant Arguments.Argument_Access :=
  Arguments.New_Argument (To_String_Type ("name"),
                          Default => To_String_Type ("World"));

App : constant Command := Create ("hello")
   .Add_Argument (Name_Arg)
   .Handler (Greet'Access);

procedure Greet (Ctx : Context) is
begin
   Put_Line ("Hello, " & To_Latin_1 (Arguments.Get_Value (Name_Arg)) & "!");
end Greet;
```

The same pattern applies for options (substitute `New_Option`) and flags
(substitute `New_Flag` and `.Is_Set` from `Flags`). The roadmap inventory
records the 48 `Get_Flag (Name)` sites in examples as the single largest
sub-group; these collapse mechanically to `Some_Flag.Is_Set`.

Example handlers that previously iterated `Ctx.Arguments` or `Ctx.Options`
are redesigned to iterate the registration-time list of captured handles
held by the application (FUNC-ECN-006 COMMENT). No example in the inventory
appears to depend on contextual collection iteration except where a
captured-handle equivalent exists.

### Step E — Hard deletion (FUNC-ECN-001..006)

With every call site migrated and the library still building from Step B,
delete the five subprograms and the two collection fields in a single commit.
This commit changes only `aclida-cli-context.ads` and `.adb` (and
transitively any `with` clauses for `Argument_Vectors` that are now unused).
The hard deletion is therefore a small, reviewable diff at the end of a
large mechanical sequence.

### Step F — Cleanup pass

* Drop now-unused `with Argument_Vectors;` / unused parsing imports in
  `aclida-cli-context.adb`.
* Update the `@summary` / `@description` header of `aclida-cli-context.ads`
  to remove the entire "Legacy Compatibility Surface (scheduled for removal)"
  block (currently `context.ads:53-71`). Replace with a definitive
  "Argument values live on the registered handles; the context does not
  mirror them" paragraph.
* Refresh `docs/architecture/03-building-blocks.md` if it describes the
  context as the value store. (To verify in Phase 3.)
* Drop ADR-0015 §6.3 "Scope and Limitations: Deferred Deletions" since the
  deletion has now occurred. Status of ADR-0015 advances from `proposed` to
  `accepted` if not already done by VCAR.

## 5. SPARK Strategy

The current `Aclida.CLI.Context` package declares `with SPARK_Mode` and its
helpers are nominally analyzable. The deletion is unambiguously *strictly
reducing* the SPARK surface: every subprogram removed contained either a
linear name-search loop or an integer-indexed vector access whose
preconditions had to be hand-stated, while the captured-handle replacements
read a single populated record field through a `not null` access.

**Posture.**
* The package remains `with SPARK_Mode` at the spec level.
* The removed subprograms were `SPARK_Mode` candidates (except
  `Get_Argument_Ref`, explicitly `SPARK_Mode => Off` per `context.ads:505`).
  Removing them strictly removes proof obligations; no proof regresses.
* `Typed_Args_Storage` and `Has_Typed_Arg` carry `SPARK_Mode => Off`. Their
  removal also removes the only `SPARK_Mode => Off` islands in the
  positional-argument access path. The post-feature context spec should be
  cleanly analyzable end-to-end *except* for the unknown-parameter and
  metadata vectors that already opt out via container choice.
* No new proof contracts are added by this feature. The shape of
  `Execution_Context` is structurally simpler than before; existing
  proof obligations on `Add_Unknown_Parameter`, `Set_Phase`, `Set_Error`
  and the read-only state accessors are unchanged.

The opportunity to broaden `SPARK_Mode On` over more of the context's
read surface is *not* taken in this feature; that follows in a future
SPARK-tightening pass. The conservative stance is justified because
the change is otherwise large and mechanical, and bundling SPARK widening
into the same diff blurs review.

## 6. Validation Approach

### 6.1 Compile-time enforcement

The strongest validation is structural: after Step E, the symbols
`Get_Argument`, `Get_Argument_Ref`, `Get_Option (Name)`, and `Get_Flag` are
no longer declared in `aclida-cli-context.ads`. Any residual call site —
test, example, or library — fails to compile. This is the mechanism FUNC-ECN-007,
-008, -009 rely on for completeness: the build will not pass while any caller
remains.

A grep-based completeness check is run as part of the Step F cleanup:

```
$ grep -RnE 'Get_(Argument|Option|Flag|Argument_Ref)\s*\(\s*[A-Za-z_]+\s*,' \
       libs/cli/src libs/cli/tests libs/cli/examples
(no output expected)

$ grep -RnE 'Ctx\.(Arguments|Options)' libs/cli/src libs/cli/tests libs/cli/examples
(no output expected, except for AST/parsing internal uses unrelated to Execution_Context)
```

These two greps are documented in §7 of the requirements file's COMMENTs and
should be wired into CI as a lint or pre-commit check after this feature
lands, both to enforce FUNC-ECN-010 going forward and to catch accidental
re-introductions during review.

### 6.2 Behavioural equivalence (FUNC-ECN-011)

The non-regression requirement is satisfied through three layers:

1. **AUnit test suite.** After Step C, the migrated suite covers the same
   semantic surface — argument value, option value, flag state for every
   exercised input — as the pre-migration suite. Tests retired in Step A
   were exclusively probing an error path that no longer exists, not a
   behavioural change.
2. **Example smoke tests.** Each example program in `libs/cli/examples/` is
   built and run with a representative input set (already documented in each
   example's `README.md` or `expected.txt` where present). Output before and
   after migration is byte-identical for the same inputs.
3. **Spot proof.** The architectural argument from the predecessor tech
   specs holds: registration creates a handle, parsing populates the
   registered object, the handler observes the populated object. The
   captured-handle path observes the same populated state that
   `Get_Argument (Name)` would have read through name resolution. There is
   no behavioural divergence to detect.

### 6.3 Forward-constraint enforcement (FUNC-ECN-010)

FUNC-ECN-010 is a forward-looking constraint. It is enforced by:

* The two greps in §6.1, run in CI.
* A reviewer-facing line in the ADR-0015 acceptance checklist: any pull
  request that adds an `Execution_Context`-taking public subprogram with a
  `Name : String_Type` or `Index : Positive` parameter must be raised as an
  ADR update first.
* No automated mechanism beyond the grep is added; this matches the posture
  established for FUNC-VCAR-005 by the predecessor.

## 7. Dependencies

No new external dependencies. Specifically:

* The dependency chain `anystrings`, `functional`, `SPARK.Containers.Formal`
  is unchanged.
* `Aclida.CLI.Arguments` is already imported by `Aclida.CLI.Context`
  (`context.ads:89`); no new `with` clause is needed for the captured-handle
  pattern in test or example code that already imports
  `Aclida.CLI.Arguments`.
* The predecessor `VALIDATION-CALLBACK-ARG-REF` must land before this
  feature begins; otherwise the validation closures in `root_command.adb`
  would still rely on `Ctx.Get_Option (Name)` and would have to be migrated
  here too, conflating two features. The roadmap entry already records
  `depends_on: [VALIDATION-CALLBACK-ARG-REF]`.

No new test framework, no new SPARK toolchain features, no new build flag.

## 8. Risks and Open Questions

| # | Risk / question | Impact | Position / mitigation |
|---|-----------------|--------|-----------------------|
| Q1 | Adjacent legacy accessors (`Get_Argument_Or`, `Get_Option_Or`, `Get_Option_Values`, `Has_Typed_Arg`) are not enumerated by FUNC-ECN-001..006 but are by-name lookups in everything but signature. | Leaving them silently re-permits the banned pattern under a different name; deleting them broadens the feature past the literal requirement text. | Position: delete them in the same commit as FUNC-ECN-001..006. Justification: FUNC-ECN-010 forbids any name-keyed identity-resolution accessor, and these qualify. **Open question for the human gate: confirm scope expansion.** |
| Q2 | Level-aware option accessors (`Get_Local_Option`, `Get_Parent_Option`, `Get_Root_Option`, `Get_Option_Chain`, `Get_Option (Ctx, Name, Strategy)`) at `context.ads:400-435` are also name-keyed. | They exist specifically for FUNC-PARSE-005; the captured-handle pattern does not currently expose per-level history. | Position: keep them for now and treat FUNC-PARSE-005 redesign as out of scope (a future feature, e.g., `LEVEL-AWARE-CAPTURED-OPTIONS`). The greps in §6.1 must therefore exclude these names or, more cleanly, FUNC-ECN-010 must be read narrowly until the follow-on lands. **Open question for the human gate.** |
| Q3 | `Has_Typed_Arg` is consumed by two internal sites in `root_command.adb` as a deduplication probe during population. | Removing the field forces a small redesign of those two sites. | Position: deduplicate by inspecting the AST or by checking population state on the registered handle (`Args.Is_Set` after the population block completes). Concrete code shape is determined in Phase 3. **Open question for the human gate.** |
| Q4 | Out-of-tree users of Aclida may have written handlers that call deleted accessors. | API break with no `pragma Obsolescent` window. | Aclida is pre-1.0 and ADR-0015 explicitly accepts this. CHANGELOG entry MUST list every deleted symbol with the captured-handle replacement and a code-shape diff. No further mitigation. |
| Q5 | Examples that previously iterated `Ctx.Arguments` or `Ctx.Options` (collection views) may have no direct captured-handle equivalent. | Some examples may need a small redesign rather than a literal substitution. | Position: inspect each such example in Step D. If a legitimate enumeration use exists, the application provides its own list of captured handles at registration. No new framework introspection API is added (FUNC-ECN-010). |
| Q6 | Test isolation in Step A may retire tests that, while named after the deleted error path, actually cover other behaviour. | Coverage regression. | Mitigation: review each retired test against the assertion-by-assertion semantic surface. Default to *rewrite* over *retire* when uncertain. Track retired tests in the feature's PR description for reviewer scrutiny. |
| Q7 | The `Argument_Result` and `Option_Result` discriminated-by-`Found` types disappear with their callers. | Mild reorganization noise; not a behavioural risk. | Position: delete them. They are not exported outside `Aclida.CLI.Context`. |
| Q8 | Bundling 122-site mechanical migration with API deletion in a single feature is a large diff. | Review burden. | Mitigation: the migration sequence in §4 is committed step-by-step (B → C → D → E → F). Step E (the deletion proper) is a small isolated commit. Steps C and D may be split per-example/per-test-suite to keep individual commits reviewable. |

## 9. Framework Survey

This survey draws on the cross-framework analyses in
`existing/frameworks/HANDLER_BINDING_ANALYSIS.md`,
`existing/frameworks/INTER_ARGUMENT_VALIDATION_SURVEY_2026-05-18.md`, and
`existing/frameworks/TYPED_ARGUMENT_ERGONOMICS_COMPARISON.md`, plus targeted
inspection of each framework's handler-binding code. The question asked of
each: **how does the framework expose parsed values to user handler code,
and what role (if any) does a "context" object play?**

### 9.1 clap (Rust) — `existing/frameworks/clap/`

* **Model.** Two coexisting handler styles:
  (a) the *derive* style binds values to typed struct fields at parse time
  (`#[derive(Parser)] struct Args { name: String, verbose: bool }`), so the
  user handler never asks for a value by name — it reads `args.name`;
  (b) the *builder* style returns an `ArgMatches` map and the user calls
  `matches.get_one::<String>("name")`, which is exactly the name-keyed
  pattern Aclida is leaving.
* **Cite.** Derive: `existing/frameworks/clap/examples/derive_ref/`. Builder:
  `existing/frameworks/clap/examples/tutorial_builder/03_03_positional.rs`.
* **What we keep.** The derive style is the precedent for "registration
  produces a typed handle the handler reads through". Aclida cannot match
  derive macros, but `Argument_Access` captured at registration is the
  same idea expressed in Ada — the handle bridges registration to handler
  without a runtime name lookup.
* **What we reject.** The builder/`ArgMatches` model is exactly what
  `Get_Option (Name)` was; clap retains it as a back-compat option, but it
  is documented as the less-recommended path. Aclida does not need the
  back-compat hedge — pre-1.0 deletion is cleaner.

### 9.2 click (Python) — `existing/frameworks/click/`

* **Model.** Click handlers receive parsed values as **keyword arguments**
  injected by name into the handler function: `@click.argument("name")` →
  `def cmd(name): ...`. Inside the handler the user reads `name` directly,
  not `ctx.params["name"]`. The latter `ctx.params[...]` dict access does
  exist (`existing/frameworks/click/src/click/core.py`) but is reserved for
  introspection, not the primary handler path.
* **What we keep.** The kwarg injection model is the strongest precedent
  for "the handler never says the name again after registration". Ada's
  type system reaches the same destination through captured access rather
  than through Python's runtime kwarg machinery, but the design intent is
  identical: registration is the only place the name appears.
* **What we reject.** `ctx.params[name]` — direct equivalent of
  `Ctx.Get_Argument (Name)`.

### 9.3 cobra (Go) — `existing/frameworks/cobra/`

* **Model.** Cobra binds flags to caller-owned Go variables at registration
  (`cmd.Flags().StringVar(&name, "name", "", "...")`), and the handler reads
  the bound variable directly. The flag set also exposes
  `cmd.Flags().GetString("name")` for runtime by-name lookup, which is the
  name-keyed pattern.
* **Cite.** `existing/frameworks/cobra/command.go`,
  `existing/frameworks/cobra/example_test.go`.
* **What we keep.** "Caller-owned variable bound at registration, handler
  reads it directly" is structurally identical to Aclida's captured
  `Argument_Access`. The Ada handle is heap-allocated and access-typed where
  Cobra's is a stack variable address, but the lifecycle is the same:
  parsing populates the variable the caller already holds.
* **What we reject.** `GetString (Name)` — the by-name backdoor.

### 9.4 optparse-applicative (Haskell) — `existing/frameworks/optparse-applicative/`

* **Model.** A `Parser a` is composed applicatively from sub-parsers and
  *yields* a typed value `a` directly. Identity is type-level: the parser
  for `name :: String` produces `String`, not `("name", String)`. There is
  no "context" object; the handler is simply applied to the yielded
  record.
* **Cite.** `existing/frameworks/optparse-applicative/tests/Examples/Hello.hs`,
  `Options.Applicative.Builder`.
* **What we keep.** The "no by-name lookup ever" stance. The Aclida
  captured-handle pattern is the structural Ada analogue: identity flows
  through a value (the access), not through a string.
* **What we reject.** Nothing — this is the design Aclida is approaching
  asymptotically.

### 9.5 picocli (Java) — `existing/frameworks/picocli/`

* **Model.** `@Option(names = "--name") String name;` annotated on a field
  of the command class; reflection populates the field at parse time and
  the handler (the command class's `call()` / `run()` method) reads the
  field. No context object, no name-keyed map.
* **Cite.** `existing/frameworks/picocli/picocli-examples/.../arggroup/...`.
* **What we keep.** Picocli matches optparse-applicative philosophically:
  registration site (the annotation) and read site (the field reference)
  are the same compile-time entity. Aclida's captured `Argument_Access`
  serves the same dual role: it is what `Add_Argument` consumes and what
  the handler reads.

### 9.6 Synthesis

Two camps, identical to the conclusion of the VCAR tech spec (§2):

1. **By-identity** (optparse-applicative, picocli, clap-derive, cobra-bound,
   click-kwarg-injection): the registration site produces an entity that
   *is* the handle, and the handler reads through that entity directly. No
   string travels from registration to handler. **This is where Aclida
   lands after EXECUTION-CONTEXT-NARROW.**

2. **By-name lookup** (clap-builder, click-`ctx.params`, cobra-`GetString`):
   parsed values land in a map keyed by name and the handler queries the
   map. Every framework that supports both keeps this around only as a
   back-compat or introspection path. **This is what Aclida deletes here.**

Notably, *every* surveyed framework supports the by-identity camp; the
by-name camp is universally treated as legacy or introspection. Pre-1.0
Aclida is in a position to keep only the by-identity surface — a position
post-1.0 frameworks could not reach without a deprecation cycle. The
deletion of the by-name surface is therefore not just consistent with the
state of the art, it is the *only* path consistent with it that the project
still has the freedom to take.

## 10. Links and Traceability

* Requirements: FUNC-ECN-001..FUNC-ECN-011
  (`docs/requirements/02-functional/cli/execution-context-narrow.sdoc`)
* ADR: `docs/adr/0015-ban-name-and-index-lookups-in-handlers.md`
* Predecessor tech specs:
  * `docs/tech-specs/handler-captured-arg-access.md` (FUNC-HCAA-001..005)
  * `docs/tech-specs/validation-callback-arg-ref.md` (FUNC-VCAR-001..007)
* Roadmap: `EXECUTION-CONTEXT-NARROW`
* Inventory source: `.ai/.dev-state.json` (122 sites: 5 LIB-INTERNAL, 41 TEST, 76 EXAMPLE)
* Framework survey inputs: `existing/frameworks/HANDLER_BINDING_ANALYSIS.md`,
  `existing/frameworks/INTER_ARGUMENT_VALIDATION_SURVEY_2026-05-18.md`,
  `existing/frameworks/TYPED_ARGUMENT_ERGONOMICS_COMPARISON.md`.
* Future follow-on: `LEVEL-AWARE-CAPTURED-OPTIONS` (if Q2 is resolved by
  later migration), `CONSTRAINED-STRINGS` (typed value access over captured
  handles).
