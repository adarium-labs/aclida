# Private packages study — independent study (Claude)

Base: main 9e089926, branch `docs/private-packages-study` (inventory a2bf1480, spike cf352d63). Question and points:
`BRIEF.md`. Every claim is tagged **[V]** (VERIFIED: I read the file:line, or the spike output) or **[A]**
(ASSUMED: reasoning or documentation memory, not measured here). Spike case IDs (A1…H2) are those of
`spike-report.md`; my own extra cases are **CL1–CL4** (`spikes/private-packages/claude/`, § 3.4).

## 0. Executive answer

- **Feasible: yes.** Ada `private package` is enforced by the compiler (gnat1) against every unit outside the parent's
  subtree [V: A1–A3, B1, B7]. A GPR `Library_Interface` is enforced by gprbuild against every client project, for
  direct `with`s of unlisted units, including client units that borrow the library's own name [V: D2, D3, D7]. Each
  mechanism covers the other's hole. Together they are the closest Ada/GPR equivalent of a JPMS module that
  exports some packages and not others.
- **Relevant: yes, moderately.** Today **61 library units that are not user API can be `with`ed by any client**
  (§ 1). From 1.0.0 on, each of them is de facto API (Hyrum's law) and will constrain the semver of every
  later release. Hiding them costs about **8 developer days** (§ 6). It does **not** reduce the proof effort: the
  release criterion proves every `SPARK_Mode => On` unit, public or not [V: `docs/plans/2026-11-22-road-to-1.0.0.md:9-12`].
- **Recommended mechanism: a combination, not one mechanism.**
  1. Ada private children for units confined to a hierarchy (compiler-enforced; most of them already are: 67 + 5).
  2. Private children **of the family root `Aclida`** for internals shared between Aclida crates. This is the Ada
     form of JPMS qualified exports (`exports p to m`), scoped by the namespace (§ 3.2).
  3. `Library_Interface` on every library project, with a per-library scenario variable `closed` (default) or
     `open` (tests, coverage, docgen). This is the JPMS `exports` list, and `open` plays the role of `--add-exports`.
  4. No mass renaming to `*.Internal`. The suffix is kept only for a unit that must be a public child to reach
     its parent's private part (the `Root_Command.Internal` case).
- **When:** the policy (an ADR and a rule for new units) **now**, documents only. The code **after KI-051 K8
  and after lot 2b phase 1, before KI-045 and the proof lots.** The final review of the interface lists goes
  into release finishing (lot 11). Rationale in § 6.

## 1. Inventory reading (BRIEF point 1)

**Spot checks.**
- 216 specs under `libs/*/src` and 67 `private package` specs (cli 31, common 35, style 1) [V: my `grep -l '^\s*private\s+package'`
  and `ls` counts, matching `inventory.md:29-35`].
- Test seams reach private units through the hierarchy, not through any special access. For example,
  `Aclida.CLI.Boundary_Cuts_Test_Seam` is a child of `Aclida.CLI` that lives in the test project, and its body `with`s the private
  `Aclida.CLI.Boundary_Cuts` [V: `libs/cli/tests/src/aclida-cli-boundary_cuts_test_seam.ads:8-13`, `.adb:8`]. This is
  spike C3 put into production.

**Corrections and refinements to the inventory** (it classifies by the `private` keyword only):
1. **Five units are already hidden by the compiler** even though they have no `private` keyword. Each is a public
   child of a private unit, and a `with` of a child implicitly names its private ancestor [V: spike A3, B7]. The five:
   `Aclida.UTF_8.Vendored_Sparklib.Unicode`, `…Unicode.Models`, `…Unicode.UTF_8` (parent private, `inventory.md:83`
   row 31), `Aclida.UTF_8_Decoded.Properties` (row 37 parent P), `Aclida.UTF_8_Walk.Lemmas` (row 44 parent P).
   Effective compiler-hidden count: **72**, not 67.
2. **docgen is a tool, not a library.** `aclida_docgen.gpr` declares no `Library_Name` [V: `inventory.md:330`;
   `libs/docgen/aclida_docgen.gpr:4-12`]. Its 19 units are not a library surface, so they are out of scope.
3. **common is not a library project today.** `aclida_common.gpr` has no `Library_Name` [V: `libs/common/aclida_common.gpr:5-20`].
   Instead, `aclida_style.gpr` compiles `../common/src` into `libaclida_style` [V: `libs/style/aclida_style.gpr:5,14,16`], and `aclida_cli`
   reaches common only through `aclida_style` [V: `libs/cli/alire.toml:43-48`, no `aclida_common`]. As a result,
   a `Library_Interface` for the common units could only be declared on `aclida_style.gpr` today.

**My classification** of the non-private, non-U units, computed from the inventory columns `out-src`, `pub-out` and
`pub-in` (`inventory.md:133-295`). The computation excludes docgen, the crate root `Aclida.Layout` and the five
already-hidden units. Result: **61 units**:

| Class | Meaning | # | Units (abridged) | Path to hiding |
|--|--|--|--|--|
| A | only in-hierarchy withers, no public-spec wither | 20 | `OS_State`, `UTF_8.UCD_Case_Tables`, `Terminal.Platform`, `CLI.Argument_Arena`, 5 `Completion.Shells.*` (`Arguments`, 4 `*_Backend`), `Damerau_Levenshtein`, `Help.Layout`, `Middleware_Chain`, `Prerequisites.Vectors`, 4 `Types.Constrained.*.Internal`, `Types.Numeric_Conversions`, `Validation.Constraints` | the `private` keyword; about 22 test `with` lines re-pointed to seams |
| B | withed in the visible part of a public spec of the same hierarchy | 12 | `Conversion`, `Execution_Machine`, `Generic_Identities`, `Identities`, `Handler_Handle`, `Hook_Handle`, `Legacy_{Pre,Post}_Hook_Handle`, `Parsing.Tokens`, `Predicate_Handle`, `User_Code`, `Value_Vectors` | `private with` where the use is only in a private part; otherwise `Library_Interface` |
| C | out-of-hierarchy withers, in bodies or `private with` | 17 | `Root_Command.Internal`, `Completion.{Engine,Install}`, `Shells.{Builtins,Detect}`, `Context.Observation`, `Diagnostics.Rendering`, `I18n.{Call_Sites,Parse_Messages}`, `Parsing.Lexer`, `Prerequisites.Predicates`, `Enumerations.Boolean_Forms`, `Validation.{Descriptions,Effect_Interface,Typed_Constraints}`, 2 `*.Handle.Callbacks` | a move or rename to a flat private child of `Aclida.CLI`, **or** `Library_Interface` only |
| D | withed in the visible part of an out-of-hierarchy public spec | 12 | `UTF_8.Simple_Case`, `Arguments.Handle`, `Command.Serialization` (+ `Doc_Fact_Feed_Vectors`), 6 `*.Callbacks`, `Shortcuts.Handle`, `Value_Providers.Handle` | Ada cannot hide them; `Library_Interface` only (gprbuild checks direct withs only, § 3.4) |

- The 64 U units: their status comes from the examples and the guide, so "examples use only U units" holds by
  construction [V: `inventory.md:19,319`]. The U set is a **proposal** for the interface list, not a decision. The
  human owns the API (Q4).
- Tests: 97 non-U units are withed by tests through 233 edges, and 15 test-seam specs exist [V: `inventory.md:315`].
  Under a closed `Library_Interface`, every one of these edges breaks (D2, D7). This is why tests need the `open`
  mode (§ 2.3).
- docgen src `with`s a single non-U unit: `Aclida.CLI.Diagnostics.Rendering` [V: `inventory.md:317,449`].

## 2. Ada feasibility (BRIEF point 2)

### 2.1 What the language gives
- A private child `P.C` can be named only by units of `P`'s subtree [V: A1–A3]. A public spec of that subtree can
  name it only with `private with`, and only in its private part [V: B1, B2, B3]. A visible-part expression function
  or `Pre` that names it is illegal [V: B4, B5, G2]. A `Pre` on a private-part declaration is legal [V: B6].
- The project already uses this idiom under SPARK. `Aclida.CLI.Context` `private with`s the private
  `Aclida.UTF_8_Storage` and completes its components and expression functions in the private part [V:
  `libs/cli/src/aclida-cli-context.ads:104,820,848,852`]. `Aclida.CLI.Validation` states a `Type_Invariant`
  through the private `Aclida.CLI.Error_Log` [V: `libs/cli/src/aclida-cli-validation.ads:51,389,420-422`].
- **Generics:** a public generic whose body `with`s private units can be instantiated by any client. For example,
  `Constrained.Integers`'s body `with`s the private `CLI.Ingress`, `CLI.Stored_String_Vectors` and `CLI.Text_Seam`
  [V: `libs/cli/src/aclida-cli-types-constrained-integers.adb:16-18`], and the examples instantiate it (9
  example withers) [V: `inventory.md:245`; CL1].
- **Limit (the KI-037 shape).** A unit that needs a parent's private part *and* a reader outside that parent's subtree
  cannot be a private child. `Root_Command.Internal` is public for exactly this reason [V:
  `libs/cli/src/aclida-cli-commands-root_command-internal.ads:8-13`]. Most of class C has the same shape: children
  that read their parent's private part, or generic children such as `Boolean_Forms`.

### 2.2 The hierarchy bypass
Any unit named `Aclida.CLI.Anything`, compiled in any project, reaches every private child of `Aclida.CLI` [V: C3;
D13 with an installed lib]. This is the Ada counterpart of the Java split-package hole that JPMS closed. Only
`Library_Interface` closes it, and only for units that are **not** listed [V: D7].

### 2.3 Tests, docgen, examples
- **Tests** today: the AUnit project `with`s the library project [V: `libs/cli/tests/aclida_cli_tests.gpr:2,11`], and it
  reaches private units through test-project children (15 seams). The P4 lexer seam reaches the private part of
  `Lexer` the same way [V: `libs/cli/tests/src/aclida-cli-parsing-lexer-test_seam.ads:16-20`;
  `libs/cli/src/aclida-cli-parsing-lexer.ads:171,197-210`]. The `private` keyword alone breaks nothing in this
  scheme. A closed `Library_Interface` breaks both the direct withs (D2) and the seams (D7). Three options:
  - a scenario variable (the interface declared in one `case` branch only) [V: the `pp_lib.gpr` pattern, `spikes/private-packages/pp_lib/pp_lib.gpr:7-27`, base vs D1];
  - an extending project that redeclares the interface [V: E1];
  - compiling the library sources into the test project [V: E2, which builds a second copy and conflicts with the per-project gnatcov instrumentation, `Makefile:682`].

  **Recommendation: the scenario variable.**
- **docgen**: its one non-API import can be served by building in `open` mode (it is a root tool crate), or by
  listing `Diagnostics.Rendering` in the interface (Q3).
- **Examples**: they use U units only, by construction, so they build in `closed` mode. That closed-mode build
  becomes the positive gate.

### 2.4 Alternatives compared
- The **`*.Internal` naming convention** is a header statement and nothing more ("FRAMEWORK-INTERNAL — NOT PART OF THE PUBLIC API",
  5 units) [V: `inventory.md:328`]. No tool enforces it, and renaming means churn in LLR `implemented_by` (865
  entries, keyed by unit name, e.g. `requirements/llr/llr_10_constrained_strings.yaml:46`) and in the proof
  baselines (keyed by file name, `tools/proof_baseline/cli.txt:3`) [V].
- **`pragma Restrictions (No_Dependence)`** is partition-wide, so it also forbids the library's own use of the unit.
  It is unusable for this purpose [V: H2].
- **A negative compile probe** is the existing regression pattern: `check_framework_only.sh` asserts that
  `Aclida.CLI.Recording` and `Translator_Failure` stay private [V: `libs/cli/tests/scripts/check_framework_only.sh:1-15,57-60`].
  It verifies a mechanism; it does not enforce anything by itself.

## 3. Java → Ada mapping (BRIEF point 3)

### 3.1 Mapping

| JPMS / Java | Ada / GPR / Alire | Enforced by |
|--|--|--|
| module | GPR library project (one Alire crate) | — |
| `exports p` | unit listed in `Library_Interface` (or its file in `Interfaces`) [V: D1, D5] | gprbuild, at the client's compile phase [V: D2] |
| non-exported package | unit not listed | gprbuild, for direct `with`s only [V: D2, CL2] |
| `exports p to m` (qualified) | **no GPR equivalent.** Closest: a private child of the family root `Aclida`, listed in the interface (§ 3.2) | gnat1 for non-`Aclida.*` clients [V: A1] |
| package-private member | private part, body, or private child of the parent | gnat1 [V: B2–B6] |
| split packages forbidden | nothing forbids a client unit named `Aclida.X` | only an unlisted unit is protected [V: C3, D7, D13] |
| `--add-exports` / `--add-opens` | scenario `open`, or an extending project [V: E1] | explicit act of the client |
| `requires transitive` | GPR `with` / Alire `depends-on` | alr / gprbuild |

### 3.2 Qualified exports for the Aclida family
- **Already in use.** The 35 private units of common are private children of `Aclida`. Every `Aclida.*` unit, in any crate, may
  `with` them, and nothing outside `Aclida` may. `Aclida.UTF_8_Storage` has 65 withers in other crates [V:
  `inventory.md:43,424`; `aclida-cli-context.ads:104`]. So "visible to common, cli, style and terminal, invisible to
  users" already holds today, enforced by the compiler.
- **What `Library_Interface` adds:** it also applies to a consuming *library* [V: spike-report note "applies whether the
  client is in another project or another library"]. After X9, if common becomes its own library with an interface, every
  family-shared private unit must appear in common's list. Otherwise cli's bodies fail, exactly as in D7 [V by analogy
  with D7]. Once listed, the unit stays Ada-private [V: D11 fix, then A1 again]. Only the `Aclida.*`-named bypass remains [V:
  D13].
- **Rule proposed:** interface of crate K = K's user API, plus every unit that the D9 warning reports as needed by an
  interface spec **or by a generic body** [V: CL2 output, below], plus K's family-shared private units. Then
  family-shared units are hidden by Ada, and K-only units are hidden by both mechanisms.
- **Effect of lot 2b:** phase 1 creates `aclida_text` and `aclida_vt`, moves `style`, `reflow` and `Terminal_Buffer`, and stops `style`
  from compiling `common/src` [V: `workflow/lib-split-study/SYNTHESIS.md:69,76-78,139-140`; road plan
  `:66`]. The interface lists and the family-shared sets therefore change in 2b. Declaring them before 2b would be
  rework. For the new crates to be covered by the family-root mechanism, their units must sit under `Aclida.*`
  [A: the crate-name question Q-B is still open in the plan, road plan `:66`].

### 3.3 Client-side enforcement
- **Build tree (Alire pin or index, source build):** a `with` of an unlisted unit ends in "cannot import unit …
  it is not part of the interfaces of its project" and `compilation phase failed`. `alr build` passes the failure
  through [V: D2, F]. The error comes from gprbuild, not the compiler, and appears whatever the library kind [V: D2,
  D4].
- **Installed (`gprinstall`):** unlisted sources are not installed [V: D10, D12]. An interface spec that needs an
  unlisted spec makes the install unusable [V: D11]. The warning at library build time predicts this [V: D9].

### 3.4 My spike (CL1–CL4), GNAT 16.1 via alr
Layout: `g_lib` (static library) with a public generic `G_Lib.Gen` whose **body** `with`s the public `G_Lib.Helper` and the
private `G_Lib.Secret`, and a generic `G_Lib.Gen_Priv` whose **spec** `private with`s `Secret`. `G_IFACE=iface` declares
`Library_Interface ("G_Lib","G_Lib.Gen","G_Lib.Gen_Priv")`. The `g_client` main instantiates the generics
(`spikes/private-packages/claude/run.sh`, `mains/`).

| # | Case | Result (verbatim) |
|--|--|--|
| CL1 | instance of `Gen`, no interface | `Success: Build finished successfully`; prints ` 41` |
| CL2 | instance of `Gen`, interface | builds and runs (` 41`); library warning: `Unit "G_Lib.secret" is not in the interface set / but it is needed by the spec of "G_Lib.gen_Priv" / Unit "G_Lib.helper" is not in the interface set / but it is needed by the body of "G_Lib.gen"`; `[bind SAL] g_lib`, `b__g_lib.adb` |
| CL3 | instance of `Gen_Priv`, no interface | builds, prints ` 42` |
| CL4 | instance of `Gen_Priv`, interface | builds, prints ` 42`, same warning |

Two facts [V]:
- In a build tree, gprbuild does not reject a client whose instance depends on unlisted units.
- The D9 warning also covers the dependencies of generic **bodies**. For installs, this makes the interface closure
  include the units withed by the constrained generics' bodies (about ten, `…integers.adb:14-24`). Any unit in that
  closure that is not already private becomes `with`able from an installed library (Q4).

Setting `Library_Interface` also makes the library a stand-alone library (SAL) with its own elaboration unit. CL2
shows the `[bind SAL]` step [V].

## 4. SPARK, gnatcov, traceability (BRIEF point 4)

- **Proof with private packages:** the idiom is unchanged: visible `Pre` through a visible function that is
  completed in the private part with a call to the private unit. It proved with no visibility warning in G1 [V: G1],
  and it is already used in the code (§ 2.1) [V]. Adding the `private` keyword to a class A unit does not change any
  VC [A]. A **rename** changes unit and file names. It would churn `tools/proof_baseline/*.txt` (keyed by file)
  [V: `cli.txt:3`], the VC cache [A] and `docs/proof/boundaries.md` (13 `B-*` entries naming units, e.g. B-OS-1
  `Aclida.OS_State`) [V: `boundaries.md:246`]. This is one more reason to rename nothing.
- **`SPARK_Mode => Off` boundaries:** 26 cli specs are Off (`inventory.md:521`). Hiding a unit changes none of them. Several C/D
  units are Off (`I18n.Call_Sites`, `Diagnostics.Rendering`, `Shells.Builtins/Detect`, `Root_Command.Internal`) [V:
  `inventory.md:151,160-161,173,200`]. For these, `Library_Interface` is the only hiding tool.
- **Library_Interface and gnatprove:** not measured. `tools/prove.sh` proves each crate on its own library project [V:
  `tools/prove.sh:154-160`]. The interface check concerns client imports, so it should not affect the library's own
  proof [A]. A client proof project (release criterion: "a client call of the public API … proves") uses only
  listed units [A]. **Measuring this was forbidden to me** (no gnatprove in this task), so it is the first task of PP-2a.
- **gnatcov:** private packages are covered today like any other unit [A: 67 private units exist and the coverage
  gate runs on them]. gnatcov instruments the library project (`--projects "$lib" --no-subprojects`) [V:
  `Makefile:682`]. How it interacts with a SAL (extra buffer units versus the interface check) is **not measured** [A:
  risk]. Mitigation: coverage builds in `open` mode, where no interface is declared. Nothing changes then.
- **Traceability:** the keyword and `Library_Interface` touch no unit name, so `--@covers`, `implemented_by`,
  `code_inventory.json` and `trace-check` are unaffected [A, consistent with the keying above]. Renames would
  break them (865 `implemented_by` entries) [V].

## 5. Relevance (BRIEF point 5)

**Benefits**
- The 1.0.0 surface drops from 64 + 61 withable units to the listed ones. After 1.0, any of the 61 can change
  without a major version.
- The hierarchy bypass closes for unlisted units [V: D7].
- The interface list becomes a reviewable artefact of the public API, a natural input for the API reference
  pages (`docs/guide/reference/README.md` lists 5 API pages) [V: `inventory.md:332`].

**Non-benefits**
- No proof saving: every On unit is proved for 1.0.0 [V: road plan `:9-12`].
- No runtime effect.

**Cost**
- About 8 d (§ 6).
- Test churn: about 22 lines (class A). The other classes need no test change in `open` mode.
- A second build mode to gate.

**Reference frameworks** (`existing/frameworks/`):

| Framework | Mechanism | Enforced? | Evidence |
|--|--|--|--|
| clap | private modules `mod mkeymap; mod output; mod util;`; cross-crate internals used by `clap_derive` kept `pub` but `#[doc(hidden)]`; `pub(crate)` 431 uses in 46 files | module privacy: compiler (crate = module); cross-crate: convention | `clap/clap_builder/src/lib.rs:44-46`; `clap/src/lib.rs:90-93`; `clap/clap_builder/src/macros.rs:164-166`; grep count [V] |
| picocli | JPMS `module info.picocli { exports picocli; }`; codegen module exports 4 packages | JVM | `picocli/src/main/java9/module-info.java:79-80`; `picocli/picocli-codegen/src/main/java9/module-info.java` [V] |
| commander.js | `package.json` `"exports": {".": …}`; `lib/*.js` not exported | Node resolver [A on Node behaviour] | `commander.js/package.json:42-47` [V] |
| cliffy | per-package `exports` maps; shared internals in a separately published `@cliffy/internal` marked "for internal use only", imported by siblings | exports: Deno; family internals: convention | `cliffy/command/deno.json:4-17`; `cliffy/internal/README.md:1-6`; `cliffy/command/command.ts:42-44` [V] |
| cobra | no `internal/` directory; lower-case identifiers (package-private) | Go compiler | `find cobra -name internal` empty; `cobra/command.go:171-176`; `cobra/args.go:28` [V] |
| click | underscore modules (`_compat`, `_termui_impl`, `_utils`, `_winconsole`, `_textwrap`), API re-exported in `__init__` | convention | `click/src/click/_termui_impl.py:1-5`; `click/src/click/__init__.py:10-13` [V] |
| optparse-applicative | `Options.Applicative.Internal`, `…Builder.Internal` **exposed** (public but unstable) | convention | `optparse-applicative/optparse-applicative.cabal:94-110` [V] |
| oclif | `main: lib/index.js`, no `exports` map (deep imports possible) | none | `oclif/package.json:74,86` [V] |

**Pattern across the frameworks**
- Where the ecosystem offers a module-level check (Rust, JPMS, Node or Deno exports, Go), the frameworks use it.
  Convention is the fallback where it does not (Python, Haskell `.Internal`).
- No framework enforces **cross-package family** internals: clap uses `doc(hidden)`, cliffy a published `internal`
  package. Aclida's private children of `Aclida` already do better than that.
- This supports "enforce with `Library_Interface`, and keep Ada privacy for the family".

## 6. Schedule (BRIEF point 6)

**Constraints**
- KI-051 K4–K6 rework the class B/D units: handles, callbacks, identities, the argument arena [V:
  `workflow/ki-051-root-ownership/PLAN.md:85-88`]. K6 rewrites the tests in 16 batches (24.5 d) [V: `PLAN.md:88`].
  Hiding units earlier means double work and conflicts in Track A's files.
- Lot 2b redraws crate boundaries (§ 3.2). Interface lists declared before it would be rewritten.
- Renames are avoided (§ 4), so the keyword and interface lots barely touch the proof. They must still precede
  T3-4 (the final proof scope), because the listed units are "the public API" of the client-proof criterion [A].
- KI-045 changes lexer and parser types, but no unit of PP-1/PP-2 is renamed there.

**Sub-lots**

| Sub-lot | Content | When | Days |
|--|--|--|--|
| PP-0 | ADR "library visibility policy" (the 4 rules of § 0, the interface-list rule of § 3.2, the reserved `Aclida.*` namespace); rule for new units: born private unless a cross-hierarchy wither forces otherwise; reviewer checklist line | **now**, documents only (like K0) | 1 |
| PP-1a | `private` on class A (20 units); re-point about 22 test withs through seams; extend `check_framework_only.sh` | after K8 and 2b phase 1 | 1.5–2 |
| PP-1b | class B: `private with` where the use is private-part only; the rest left to PP-2 | same | 1–1.5 |
| PP-2a | spike: SAL + gnatcov instrument; gnatprove of a closed-mode client; does an Alire dependency's `[environment]` reach dependents? | after 2b phase 1, before KI-045 | 1 |
| PP-2b | `Library_Interface` per library crate under `ACLIDA_<CRATE>_INTERFACE := closed\|open`; tests, coverage and docgen in `open` | same | 2 |
| PP-2c | gates: examples and `check-client` in `closed`; negative probes (an unlisted unit; an `Aclida.CLI.*` client child, D7); D9 warning treated as an error (Q4 A) | same | 1 |
| PP-3 | interface lists reviewed as the 1.0.0 API freeze, against the API reference pages | lot 11 (release finishing) | 0.5–1 |

Total: **8–9.5 d**. Class C/D restructuring: not planned, 0 d (`Library_Interface` covers them).
2b's new crates follow PP-0 from the start, at no extra cost [A].

```mermaid
flowchart LR
  PP0[PP-0 policy ADR<br/>now, docs only] -.rule for new units.-> K
  K[KI-051 K3–K8] --> T313[T3-13] --> L2B[2b phase 1<br/>new crates born per PP-0]
  L2B --> PP1[PP-1 private keyword<br/>A + B]
  L2B --> PP2[PP-2 Library_Interface<br/>spike, lists, gates]
  PP1 --> KI045[KI-045 study + impl]
  PP2 --> KI045
  KI045 --> PROOF[T3-6a2, T3-1, T3-12, T3-9]
  PROOF --> T34[T3-4 final proof scope]
  T34 --> L11[lot 11 + PP-3 API freeze] --> PUB[lot 12 publication]
```

PP-1 and PP-2 can run on Track B while Track A starts the KI-045 study. They only need 2b to be merged [A].

## 7. Risks

| # | Risk | Likelihood / impact | Mitigation |
|--|--|--|--|
| R1 | gnatcov instrumentation of a SAL fails or mis-counts | unknown / M | coverage in `open` mode; PP-2a measures |
| R2 | gnatprove of a client project or test project trips on the interface check | unknown / M | proof on library projects unchanged [A]; PP-2a measures |
| R3 | SAL elaboration (`b__*.adb`, CL2) changes elaboration order for about 190 units | low / M [A] | the full suite and the examples once in `closed` mode (PP-2c) |
| R4 | an Alire dependency's `[environment]` leaks `open` to users | unknown / H | per-crate variable names, set only by root crates (tests, docgen); PP-2a measures |
| R5 | bypass by client units named `Aclida.*` (C3, D13) | certain / L | reserved-namespace statement + D7 probe; listed family units stay exposed to such a client |
| R6 | interface lists drift (a new unit not listed) | M / L | `closed` examples build + D9-as-error gate |
| R7 | collision with K6 test batches | H if done early | schedule after K8 |
| R8 | the installed-library (`gprinstall`) closure exposes non-private units needed by generic bodies (CL2) | certain if installs are supported / L | make those units private, or declare `gprinstall` unsupported at 1.0 (Q4) |

## 8. Questions for the human

**Q1. Which hiding mechanism for 1.0.0?**

The compiler's private packages hide a unit from every unit outside its parent's subtree. A client can bypass this
by naming its own unit `Aclida.CLI.X`. The gprbuild `Library_Interface` hides unlisted units from every client
project, including such bypasses.

- A: both, plus private children of `Aclida` for internals shared between Aclida crates. **(Recommended)**
- B: private packages only. The bypass stays open, and 29 non-API units (classes C/D) stay withable.
- C: `Library_Interface` only, with no more `private` conversions.
- D: the `*.Internal` naming convention only.

**Q2. When?**

KI-051 K4–K8 and lot 2b rework the affected units and crates. K6 rewrites the tests over 24.5 days.

- A: the policy ADR now (documents only), the code after K8 and 2b phase 1 and before KI-045, and the API freeze in
  lot 11. About 8 days in total. **(Recommended)**
- B: everything at release finishing, after the proof lots.
- C: now, before K4. This means double work with K4–K6.

**Q3. How do the tests and docgen reach hidden units once `Library_Interface` is declared?**

Today the tests `with` 97 non-API units, and docgen `with`s `Aclida.CLI.Diagnostics.Rendering`.

- A: a per-library scenario variable, `closed` by default and `open` for tests, coverage and docgen. It works like
  Java's `--add-exports`. **(Recommended)**
- B: the test project extends the library and redeclares the interface.
- C: the tests compile the library sources themselves. This builds a second copy and is bad for gnatcov.

For docgen only, A can be replaced by listing `Diagnostics.Rendering` in the interface.

**Q4. What goes in each interface list?**

A library installed with `gprinstall` must list every unit needed by a listed spec or by a generic body. Otherwise
clients fail with "file not found" (spike D11, CL2).

- A: a closure-complete list (user API, the needed units and the family-shared units), with the D9 warning treated
  as an error. Any needed unit that is not private becomes withable from an installed library. **(Recommended)**
  Later, make those units private where possible.
- B: a minimal list (user API only), accepting the warnings and declaring `gprinstall` unsupported at 1.0 (Alire
  source builds only).

**Q5. Reserved namespace**

Should the ADR state that client units named `Aclida.*` are unsupported (as Java reserves `java.*`)? A gate would add
a probe showing that such a unit cannot import an unlisted unit (spike D7).

- A: yes. **(Recommended)**
- B: no statement.
