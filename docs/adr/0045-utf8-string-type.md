# One UTF-8 String Type at the Public API: `UTF_8_String`, Private Owned Storage, Text and Raw Argument Values

* Status: proposed
* Deciders: Project maintainers. Human decisions D1–D4 of 2026-12-01 (`workflow/utf8-string-type/brief.md`);
  this record proposes how they are carried out. Points marked **[human choice]** are recommendations that still need
  a human decision; they are repeated, self-contained, in § Open questions for the human.
* Date: 2026-12-01
* Supersedes: ADR-0006 (whole record: the build-time anystrings backend), ADR-0018 (whole record: `String_Type` getter
  results)
* Constrained by: ADR-0003 (verification ladder, no `pragma Assume`), ADR-0015 (captured handles only), ADR-0019
  (terminal output), ADR-0044 (root ownership, argument arena, opaque handles)
* Study: [docs/plans/studies/2026-12-01-utf8-string-type-study.md](../plans/studies/2026-12-01-utf8-string-type-study.md)
* Migration plan: [workflow/utf8-string-type/migration-plan.md](../../workflow/utf8-string-type/migration-plan.md)

## Context and Problem Statement

Aclida programs against `String_Types.String_Type`, the build-time interface of the sibling crate anystrings
(ADR-0006). The backend is chosen once per build (`STRING_TYPE` in `libs/cli/aclida_cli.gpr:39-41`): `standard`
(`Unbounded_String` holding UTF-8 bytes), `wide_string`, `wide_wide_string`, `uxstring`, `vss`, `custom`. Only
`standard` has SPARK-On bodies behind the facade. The 1.0.0 criterion proves `libs/cli` on `standard` only
(`docs/plans/2026-11-22-road-to-1.0.0.md:9-17`). The other four backends cost a five-way test and e2e matrix, contracts
that differ by backend, and the incidents KI-001, KI-004, KI-037 and KI-046 (study § 1).

On 2026-12-01 the human decided (brief, § Human decisions):

- **D1.** Drop the anystrings backends and use one representation before 1.0.0, encoded in UTF-8.
- **D2.** Use the public API model proposed by ksson on ada-lang.io (topic 4999): a `UTF_8_String` subtype of
  `String` with a validity `Dynamic_Predicate`, for parameters **and** getter results. The storage model is not part
  of the interface.
- **D3.** Invalid UTF-8 in argv gets both treatments: (a) the text getter returns `UTF_8_String` with today's U+FFFD
  replacement, one U+FFFD per maximal ill-formed subpart; (b) a new getter returns the exact native bytes.
- **D4.** The toolchain moves to GNAT, GNATprove and sparklib 16.1.0 (lot `gnat16-toolchain`).

This record answers the question that remains: **what exactly is the contract, where does the model break down, and
how does each break point get handled?**

## Decision Drivers

* The 1.0.0 public API must be stable and must not name a storage type (D2).
* AoRTE and the SPARK way: callers prove preconditions and predicates, with no defensive code, no clamps and never
  `Assume` (ADR-0003; project rule of 2026-11-21).
* A client literal such as `Set_Long_Description (Cmd, "Prints the tree")` must be **provable at the client**, not
  only checked at run time.
* Validity must survive storage. A predicate protects parameters and results, not record components.
* A Unix path that is not valid UTF-8 must reach the handler unchanged (D3 b).
* Handlers read values through captured handles only (ADR-0015, ADR-0044).
* The parser must not import rendering. Width belongs to the terminal stack (library split 2b, `aclida_text`).
* Survey `existing/frameworks/` before choosing an API or a behaviour, and prefer the majority (project rule).

## Considered Options

The study (§ 4) weighs the options point by point. In summary:

* Predicate function: (P1) SPARKlib's `Is_Valid_UTF_8` directly, (P2) **Aclida's own expression function with the
  same meaning, plus an equivalence lemma**.
* Storage: (S1) no storage, borrow the caller's array; (S2) **a private type with a type invariant, full view
  `Unbounded_String`**; (S3) SPARK-owned `access String`; (S4) one byte arena per root with spans (ADR-0044 style);
  (S5) VSS or UXStrings internally.
* Raw value: (R1) none, text only; (R2) **a second getter returning `String` bytes**; (R3) a distinct raw type.
* Home: (H1) **`libs/common`**; (H2) a new small crate.
* SPARKlib UTF-8 units: (L1) Alire path pin; (L2) vendored copy under the original unit names; (L3) **vendored copy,
  renamed, with the `Body_Mode` patch**; (L4) none until an Alire release ships them.

## Decision Outcome

Chosen options: **P2, S2 (S4 kept open behind the private type), R2, H1, L3 [human choice for L3]**, detailed below.

### 1. One representation: UTF-8 bytes in Ada `String`

Every piece of text that Aclida accepts, stores or returns is a sequence of UTF-8 code units held in a `String`. One
`Character` is one byte, an index is a byte index, and `'Length` counts bytes. A user-visible length (constraint
bounds, suggestion limits, columns) is never `'Length`. It is stated in code points (decoded) or in display columns
(umwi). This keeps the KI-046 decision "code points everywhere a user sees a length".

anystrings, uxstrings and vss_text leave the dependency closure of every Aclida crate (study § 7). `Character_Type`,
`String_Type`, `To_String_Type` and the `STRING_TYPE` scenario variable disappear from Aclida.

### 2. The public contract: `Aclida.UTF_8`

A new SPARK package `Aclida.UTF_8` in `libs/common` (§ 7) declares:

```ada
package Aclida.UTF_8
  with SPARK_Mode, Pure, Always_Terminates
is
   --  The octet at a zero-based offset, independent of the bounds of S.
   function Octet_At (S : String; Offset : Natural) return Natural
   is (Character'Pos (S (S'First + Offset)))
   with Global => null, Pre => Offset < S'Length;

   --  Width of the well-formed sequence starting at Offset (Unicode 15.1,
   --  Table 3-7), or 0 when no well-formed sequence starts there.
   function Sequence_Width_At (S : String; Offset : Natural) return Natural
   is (...)  --  the nine rows of Table 3-7, as SPARKlib writes them
   with Global => null, Pre => Offset < S'Length, Post => Sequence_Width_At'Result <= 4;

   --  Offset starts a well-formed sequence, or lies inside one that starts
   --  at most three octets before it.
   function Is_Covered (S : String; Offset : Natural) return Boolean
   is (Sequence_Width_At (S, Offset) > 0
       or else (for some Back in 1 .. Natural'Min (3, Offset) =>
                  Sequence_Width_At (S, Offset - Back) > Back))
   with Global => null, Pre => Offset < S'Length;

   function Is_Well_Formed (S : String) return Boolean
   is (S'Length = 0
       or else (for all Offset in Natural range 0 .. S'Length - 1 => Is_Covered (S, Offset)))
   with Global => null;

   subtype UTF_8_String is String
   with Dynamic_Predicate => Is_Well_Formed (UTF_8_String);

   procedure Lemma_Concatenation (Left, Right : UTF_8_String)
   with Ghost, Global => null,
     Pre  => Left'Length <= Natural'Last - Right'Length,
     Post => Is_Well_Formed (Left & Right);

   --  Aclida's own operations (code-point length, decoding with U+FFFD,
   --  iteration, validation with error offset) follow; their contracts name
   --  only Is_Well_Formed and UTF_8_String, never a SPARKlib unit.
end Aclida.UTF_8;

--  Not visible to clients: the bridge to the vendored SPARKlib units.
private package Aclida.UTF_8.SPARKlib_Bridge
  with SPARK_Mode, Always_Terminates
is
   procedure Lemma_Equivalent_To_SPARKlib (S : String)
   with Ghost, Global => null,
     Post => Is_Well_Formed (S) = <vendored SPARKlib UTF_8>.Is_Valid_UTF_8 (S);
end Aclida.UTF_8.SPARKlib_Bridge;
```

* **Expression function, not SPARKlib's function (P2).** With `Dynamic_Predicate =>
  SPARK.Strings.Unicode.UTF_8.Is_Valid_UTF_8 (…)`, a client call `Set ("abc")` is **not provable**: GNATprove 16.1.0
  at `--level=2` reports "predicate check might fail" on both literal calls of the test client
  (`/tmp/gnat16-check/sparkutf8/obj/gnatprove/gnatprove.out:37`, `Demo.Run` 2 checks of 4 proved). SPARKlib completes
  `Is_Valid_UTF_8` in its body (`spark-strings-unicode-utf_8.adb:687-688`, `is (Valid_From (S, 0))`), so callers see
  only its declaration. Its postcondition says only that the empty string is valid (`.ads:146-147`). Aclida's
  predicate is therefore an expression function, visible in the spec and non-recursive.
* **Why a local, quantified form.** UTF-8 is self-synchronizing: a string is well formed exactly when every offset is
  covered by a well-formed sequence that starts at it or at most three octets before it. A continuation octet cannot
  start a sequence, and every second, third or fourth octet allowed by Table 3-7 is a continuation octet. So no
  sequence can start inside another, and covering every offset is the same as splitting the string into well-formed
  sequences. This form has no recursion and no hidden body. For an ASCII literal each offset is discharged by the
  first disjunct (`Sequence_Width_At = 1`). The prototype must measure provability on a short ASCII literal, a
  200-byte help text and a non-ASCII literal (migration plan, lot U0).
* **Same meaning as SPARKlib (equivalence lemma, private).** `Lemma_Equivalent_To_SPARKlib` lets the bodies of
  `Aclida.UTF_8` call SPARKlib operations (`Decode_One`, cursors, `Code_Point_Length`, `Slice`, the ghost `Model`),
  whose preconditions are stated with `Is_Valid_UTF_8`, and return their results as `UTF_8_String`. The lemma and
  every mention of the vendored unit live in the private child `Aclida.UTF_8.SPARKlib_Bridge`. Other Aclida units
  call `Aclida.UTF_8` operations, never SPARKlib directly. Replacing the vendored copy with a released sparklib (§ 8)
  then changes one private unit and nothing a client can see. If Gold contracts later need a ghost code-point model
  in public specs (lib-split decision D4), `Aclida.UTF_8` declares its own model type for them and does not re-export
  SPARKlib's `Text`. Proof plan: the direction "well formed implies
  valid" by induction over the sequence decomposition with SPARKlib's `Lemma_Append`; the other direction needs a
  characterization of `Is_Valid_UTF_8` that the public spec does not give. If the prototype cannot prove it from the
  public contracts, the vendored copy (§ 8) exposes `Is_Valid_UTF_8` as an expression function. That is the same
  change proposed upstream (forum draft, suggestion 1). The lemma is proved, never assumed.
* **String bounds.** The predicate and every operation use zero-based offsets. A slice `S (5 .. 9)` or a null string
  with any bounds satisfies or fails the predicate on its content alone. Every Aclida function that returns a `String`
  or `UTF_8_String` states `Result'First = 1` in its postcondition.
* **Concatenation.** `A & B` costs the caller the length check `A'Length <= Natural'Last - B'Length`, as any Ada
  concatenation does. Aclida's own concatenations carry that precondition; there is no clamp. A predicate cannot
  overload `"&"`, because a subtype is not a new type. Validity of `A & B` comes from `Lemma_Concatenation`: the
  client calls it as a ghost statement, or the prover finds it unaided (to measure in U0). Static literals such as
  `"--" & "verbose"` fold into one literal.
* **Name.** `UTF_8_String` is the name given by D2. It is homonymous with `Ada.Strings.UTF_Encoding.UTF_8_String`, a
  plain subtype with no predicate. A unit that `use`s both packages loses direct visibility of both names (RM
  8.4), so the documentation shows the qualified name or a local subtype.
* **Source encoding.** A non-ASCII `String` literal is UTF-8 only if the source is compiled without `-gnatW8`. With
  `-gnatW8`, GNAT reads `"é"` as the Latin-1 character `E9`, which the predicate rejects (at proof time, or under
  `-gnata` at run time). No Aclida project file sets `-gnatW8` (`grep -rln gnatW8 libs --include=*.gpr`: 0 files). The
  guide states the rule.

### 3. Storage: private, owned, with a type invariant

```ada
private package Aclida.UTF_8_Storage
  with SPARK_Mode, Always_Terminates
is
   type Stored_String is private
   with Default_Initial_Condition => Length (Stored_String) = 0;

   function Length (Item : Stored_String) return Natural with Global => null;  --  octets

   function Value (Item : Stored_String) return Aclida.UTF_8.UTF_8_String
   with Global => null, Post => Value'Result'First = 1 and then Value'Result'Length = Length (Item);

   function To_Stored (Item : Aclida.UTF_8.UTF_8_String) return Stored_String
   with Global => null, Post => Value (To_Stored'Result) = Item;

   procedure Append (Target : in out Stored_String; Item : Aclida.UTF_8.UTF_8_String)
   with Global => null,
     Pre  => Item'Length <= Natural'Last - Length (Target),
     Post => Value (Target) = Value (Target)'Old & Item;
private
   type Stored_String is record
      Bytes : Ada.Strings.Unbounded.Unbounded_String;
   end record
   with Type_Invariant => Aclida.UTF_8.Is_Well_Formed (Ada.Strings.Unbounded.To_String (Bytes));
end Aclida.UTF_8_Storage;
```

* **The predicate is lost once text is stored, so validity lives in a type invariant (S2).** GNATprove assumes the
  invariant on the inputs of the package's public subprograms and checks it on their outputs, so `Value` returns a
  `UTF_8_String` with a proof, not a run-time check. A predicate on the full type would be checked at every internal
  assignment and would make building text harder. An invariant is checked only at the package boundary.
* **`Unbounded_String` full view, first.** It is the storage of today's `standard` backend, so today's proofs and the
  112-check baseline carry over. GNAT 16.1.0's `a-strunb.ads` states content postconditions: `To_String
  (To_Unbounded_String (S)) = S` (`:122-127`), `To_String'Result'First = 1` (`:135-139`), `Append` exact content with
  the precondition `New_Item'Length <= Natural'Last - Length (Source)` (`:159-166`), and `Default_Initial_Condition =>
  Length = 0` (`:106`). The empty default satisfies the invariant. Those contracts are trusted, not proved against the
  run-time body; the private part of `a-strunb.ads` is `SPARK_Mode (Off)` (`:1567`). That is the same trust as today on
  `standard`, recorded as a named assumption in `docs/proof/boundaries.md`.
* **Not part of the interface.** `Aclida.UTF_8_Storage` is a **private child of `Aclida`**: only bodies and private
  parts of `Aclida.*` units can name it (through `private with`). The language then enforces D2. Public records that
  expose `String_Type` components or vectors in their visible part are made private or replaced by getters
  (migration plan, lots U5). **[human choice, low stakes]** If a public generic formal needs a stored text, a public
  child `Aclida.UTF_8.Holders` is the fallback.
* **Later, with no API change.** Because nothing public names the store, the full view can later become spans into
  one byte arena per root (ADR-0044 § 2–4 already owns the argument values per root). Values then become definite and
  copyable, and parsed values can be spans of the argv copy. Not needed for 1.0.0.
* **Rejected for 1.0.0:** S1 (borrowing): Ada has no lifetime-checked borrow that outlives a call, argv has no
  caller-owned storage, and built text (help, diagnostics, translations, shortcut expansions) has no caller array
  (study § 2.8). S3 makes every record holding text move-only. S5 brings controlled types back into SPARK specs (the
  KI-039 vss legality errors).

### 4. Argument values: a text getter and a raw-bytes getter (D3)

* **Text (D3 a).** Every getter that returns text returns `UTF_8_String`, with `Result'First = 1`:

  ```ada
  function Get_Value (Arg : Argument_Access) return Aclida.UTF_8.UTF_8_String
  with Post => Get_Value'Result'First = 1;
  procedure Set_Long_Description (Cmd : in out Command; Long_Description : Aclida.UTF_8.UTF_8_String);
  ```

  Argv and environment ingress keep Algorithm R of `anystrings_utf_8_replace` (Unicode 15.1 § 3.9, "U+FFFD
  Substitution of Maximal Subparts": one U+FFFD per maximal ill-formed subpart; `anystrings_utf_8_replace.ads:12-13`).
  Today that body is `SPARK_Mode => Off` (`.adb:16-17`) and is called without checking its precondition
  (`standard_command_line.adb:25-27`). It moves into `libs/common` and is proved there (migration plan U2).
* **Raw bytes (D3 b): `Get_Raw_Value` / `Get_Raw_Value_At` returning `String`.** The name follows the majority of the
  surveyed frameworks that expose one: clap `get_raw` / `get_raw_occurrences`
  (`clap/clap_builder/src/parser/matches/arg_matches.rs:313`, `:367`), commander `rawArgs`
  (`commander.js/lib/command.js:1019`), cliffy `getRawArgs` (`cliffy/command/command.ts:2745`). picocli says
  "original" (`originalStringValues`, `picocli/src/main/java/picocli/CommandLine.java:9280`). The project rule bans
  abbreviations; `Raw` is a word. The getters mirror `Get_Value` / `Get_Value_At`
  (`aclida-cli-types-constrained-strings.ads:839`, `:858`) and move with them to the handle form of ADR-0044 § 4
  (`Values`) in KI-051 K4.

  ```ada
  --  The exact octets the operating system or the value source gave for this
  --  value, before UTF-8 replacement. No encoding is guaranteed.
  function Get_Raw_Value (Arg : Argument_Access) return String
  with Post => Get_Raw_Value'Result'First = 1;
  ```

  * **Result type `String`, not a new type** [human choice, low stakes]. clap returns `&OsStr`, a distinct type. In
    Ada a plain `String` already cannot reach a `UTF_8_String` parameter without a proof of the predicate, and it
    passes straight to `Ada.Directories`, `Ada.Text_IO.Open` or `GNAT.OS_Lib`. A derived `type Native_String is new
    String` would add a conversion at each of those calls and protect nothing more.
  * **Scope.** Every value-carrying argument, string or typed, like clap, which keeps `raw_vals` beside the typed
    values for every argument (`clap/clap_builder/src/parser/matches/matched_arg.rs:20-21`). For argv the raw value is
    the token's octets (for `--opt=value` and clusters, the octets of the value part). For a default, a value provider
    or an injected `Run (Root, Argv)` vector, it is the text that was supplied. **For an environment variable** the
    recommendation is the value's octets too, but D3 names argv only, so that scope is **[human choice]** (Q5).
    Without an answer, an environment-sourced value's raw value is its text. The arena keeps a separate raw copy only when ingress replaced something. Otherwise the raw
    value is the text.
  * **Survey note.** No surveyed framework returns U+FFFD-replaced text from its main getter: clap rejects invalid
    UTF-8 in its `String` parser (`ErrorKind::InvalidUtf8`, `value_parser.rs:932-937`, `error/kind.rs:256`). clap and
    click replace only for display (`to_string_lossy`; click `format_filename`, `click/src/click/utils.py:407-445`).
    D3 (a) keeps Aclida's current behaviour, a human decision that is not reopened. The raw getter gives the lossless
    path that clap and click users rely on.
* **Windows command line.** The process receives UTF-16, which may hold unpaired surrogates. The GNAT run-time
  converts it to UTF-8 before the first Ada statement (`rtinit.c`, `WideCharToMultiByte` on the UTF-8 code page; Fable
  research § 6.2, web check; the flags GNAT passes are not verified). With flags 0 on Windows Vista or later, that
  call replaces an unpaired surrogate with U+FFFD ([WideCharToMultiByte](https://learn.microsoft.com/en-us/windows/win32/api/stringapiset/nf-stringapiset-widechartomultibyte);
  [Unicode book, operating systems](https://unicodebook.readthedocs.io/operating_systems.html)). Consequences:
  * The text getter returns the same text as on Unix for well-formed input. An unpaired surrogate arrives as U+FFFD
    (`EF BF BD`).
  * The raw getter returns the run-time's UTF-8 octets, **not** the original UTF-16. That is lossless for every
    well-formed command line and lossy only for unpaired surrogates.
  * D3 (b) promises "the exact native bytes". On Windows the native argument is UTF-16, so returning the run-time's
    converted octets is an **exception to D3 that needs explicit human approval** (Q3). clap documents its
    invalid-UTF-8 error as "Non-Windows platforms only" (`clap_builder/src/error/kind.rs:231-233`), and Aclida would
    document the same asymmetry.
  * The alternative is lossless ingress: an own `GetCommandLineW` binding, with the raw value either as WTF-8 octets
    (as Rust's `OsString` does) or as a Windows-only UTF-16 accessor. Either needs a way back to the wide OS calls
    (`CreateFileW` …), because WTF-8 is not accepted by the narrow Windows APIs. Changing the raw octets after 1.0.0
    is observable by users, so this choice belongs before 1.0.0. **[human choice]**
  * To verify on a Windows host before 1.0.0: a non-BMP argument, an unpaired surrogate, an empty argument, quoted
    spaces. This is not tested today.

### 5. Terminal width

Width already works on UTF-8 octets: `Umwi.Count (Umwi.UTF8_String (Raw), …)` in `libs/style/src/aclida-style.adb:1344-1348`,
`Umwi.Clusters (Umwi.UTF8_String (Raw_Str))` in `libs/reflow/src/aclida-reflow.adb:58`. With UTF-8 text the
`To_UTF_8` / `To_Latin_1` step before umwi disappears. That fixes a latent defect: `Wrap_Core` feeds
`To_Latin_1 (Text)` (`aclida-reflow.adb:487`) to umwi as UTF-8, and on `standard` `To_Latin_1` writes each code point
up to U+00FF as one octet and `?` above (`anystring/src/strings/standard/standard_string_operations.adb:153-165`). So
non-ASCII text is measured as ill-formed UTF-8 and stored back as Latin-1 octets. This is found by reading, not
reproduced (study § 2.7). Width stays a trusted boundary (umwi has no `SPARK_Mode`). Its policy moves to `aclida_text`
in the library split 2b.

### 6. Interoperability with anystrings, VSS and UXStrings

The core depends on none of them. A user converts at the boundary:

| Application type | Into Aclida | Out of Aclida |
|---|---|---|
| `Unbounded_String` holding UTF-8 | `To_String (U)` | `To_Unbounded_String (S)` |
| VSS `Virtual_String` | `VSS.Strings.Conversions.To_UTF_8_String (V)` | `VSS.Strings.Conversions.To_Virtual_String (S)` (`vss-strings-conversions.ads:17-29`) |
| UXStrings `UXString` (UXS5, 0.9.2) | `To_UTF_8 (U)` (`uxstrings5.ads:172`, `Output_BOM => False` by default) | `From_UTF_8 (S)` (`uxstrings5.ads:174`) |
| anystrings `String_Type` | `To_UTF_8 (S)` (byte-identical on every backend, `anystring/docs/text-model.md` § 5) | checked `From_UTF_8` |

The UXStrings lines were read in the Alire cache: `~/.local/share/alire/releases/uxstrings_0.9.2_985379d8/src/uxstrings5.ads`.
That is the version the current anystrings resolution uses; anystrings selects the `UXS5` variant (Fable research
§ 4.1). Their behaviour on ill-formed input was not checked. A SPARK caller holding the result of a conversion has a
plain `String`, whose validity the prover cannot know. It establishes the predicate with a run-time test
(`if Aclida.UTF_8.Is_Well_Formed (S) then Set_Long_Description (Cmd, S); end if;`, after which the predicate holds
by flow), or with the checked constructor of `Aclida.UTF_8` that returns a `Result` with the error offset. The guide
page shows both.

Recommendation **[human choice]**: 1.0.0 documents these one-line conversions in a how-to guide page. Adapters
(validation with a `Result`, typed readers) ship only on demand, as **separate optional Alire crates**
(`aclida_vss`, `aclida_anystrings`, …) so the core builds without those dependencies. Child packages inside the core
would pull VSS or UXStrings into every closure.

### 7. Where the package lives: `libs/common` (H1)

* Every Aclida crate already depends on `common`; it sits below `cli`, `style`, `reflow`, `layout` and
  `aclida_terminal`. The low-level text owner then stays below the renderers, so the parser imports no rendering. The
  library-split study puts presentation values, width and wrap in `aclida_text` (`workflow/lib-split-study/SYNTHESIS.md:77`),
  which is not where a parser should get its string type.
* A new crate before 1.0.0 would add a manifest, pins, a proof baseline file and CI wiring for about four units.
  Moving `Aclida.UTF_8` into its own crate later keeps every package name, so it is reversible.
* `common` drops `anystrings ~0.1.0` (`libs/common/alire.toml:14`, `:22`). That also removes the unsatisfiable
  `~0.1` / `~0.3` split between crates recorded by the library-split study (`SYNTHESIS.md:22`).
* Units moved from anystrings into `common`, with their proofs: the U+FFFD decoder (`anystrings_utf_8_replace`), the
  validator with error offset (`anystrings_utf_8_validate`), and the proved case mapping over UTF-8 with its UCD
  tables (`anystrings_utf_8_case`, `anystrings_simple_case`, `anystrings_ucd_case`; bodies `SPARK_Mode`).
  `Simple_To_Lower` is used in 14 files of `libs/cli/src`. **[human choice]** The alternative is to keep a dependency
  on anystrings for these String-based units only (study § 4.6).

### 8. SPARKlib `SPARK.Strings.Unicode.UTF_8`: adoption path (L3) [human choice]

Facts (study § 3):

* The units come from AdaCore SPARKlib master `82358bd0` (2026-11-27), license `Apache-2.0 WITH LLVM-exception`,
  the same as Aclida (`spark-strings-unicode-utf_8.ads:4`). They are in no Alire release: `sparklib_16.1.0`
  has no `spark-strings*` unit except `spark-c-strings`.
* With GNAT 15.2 they do not compile: 115 lines match `error:` in `/tmp/sparklib-utf8-check/build.log`. Ghost
  assertion levels such as `Static` are undefined there.
* With GNAT 16.1.0 they compile after one change on two lines: `SPARKlib_Config.Body_Mode` → `On` at `.ads:512` and
  `.adb:8`. GNAT 16.1.0 rejects the selected name ("argument for pragma SPARK_MODE must be identifier",
  `/tmp/gnat16-check/sparkutf8-compile.log`). The proof then gives 1059 checks, 3 unproved: the client's 2 literal
  predicate checks (§ 2) and 1 postcondition of `To_Byte_Span` (`gnatprove.out:165`, 34 of 35).
* The SPARKlib repository has no `alire.toml`. Its project files are templates (`sparklib.gpr.templ`).

Options:

* **L1, Alire path pin** to a local checkout with a hand-written manifest. This replaces sparklib 16.1.0 for the whole
  closure and every Aclida client must repeat the pin. It cannot be published in the Alire index.
* **L2, vendored copy under the original names.** It works today and breaks the build of any client whose closure
  later contains a sparklib release that ships the same units (two sources for one unit name).
* **L3, recommended: a vendored, renamed, private, minimal subset.**
  * **Renamed** into Aclida's namespace, as **private** children (for example `private package
    Aclida.UTF_8.Vendored_SPARKlib…`). Only `Aclida.UTF_8.SPARKlib_Bridge` and the `Aclida.UTF_8` bodies can name
    them (§ 2), so no client spec ever depends on them.
  * **Minimal.** U0 starts from the four units missing from sparklib 16.1.0 (`SPARK.Strings`,
    `SPARK.Strings.Unicode`, `.Models`, `.UTF_8`) over the released sparklib 16.1.0. It vendors another unit of the
    18-file test closure only if GNAT 16.1.0 requires it, and the U0 report lists which ones and why.
  * **Pinned and recorded.** Source commit `82358bd0` is pinned. The rename and the `Body_Mode` → `On` patch are
    recorded as a patch file next to the copy, the AdaCore copyright and license headers are kept, and the copy is
    listed in `NOTICE.md`.
  * **Removal.** When an Alire sparklib release ships the units, the copy is deleted and only the bridge changes.
* **Proof budget for L3 (in U0, +1 d).** Three checks are open in the measured run
  (`/tmp/gnat16-check/sparkutf8/obj/gnatprove/gnatprove.out:37`, `:165`):
  * The 2 client literal predicate checks: closed by design with Aclida's expression-function predicate (P2), and
    measured in U0.
  * The 1 library postcondition of `To_Byte_Span`, which times out. Options: a per-unit proof level or timeout for
    the vendored unit, a proof hint recorded in the patch file, or a baseline entry approved by the human. A vendored
    check is never assumed.
* **L4, no SPARKlib for 1.0.0.** Aclida's own package covers validation, replacement and case mapping. It loses the
  ghost code-point model (`Model`, `Text`), which is what "Gold over text content" (lib-split decision D4, option A)
  needs.

Under L2 or L3 the vendored units enter `common`'s proof gate, so the `To_Byte_Span` timeout must be handled as above.
U0 decides how from the measurement.

### Positive Consequences

* One representation, one proof claim, one test matrix: the five-way gate becomes one run (study § 7).
* Client literals are provable, and getters return valid text with a proof (invariant), not a run-time check.
* Paths that are not UTF-8 reach handlers byte-exact (`Get_Raw_Value`), matching clap and click.
* The 1,427 `To_String_Type` calls in `libs/cli/src`, the 3,336 literal wraps in the CLI tests and the 848 in the
  examples go away (study § 5).
* The reflow `To_Latin_1` defect and the anystrings version split disappear.
* The storage can change later (arena spans) without breaking 1.0.0 users.

### Negative Consequences

* A large migration: 3,766 `String_Type` occurrences under `libs/*/src`, 69 public CLI specs (study § 5). Its
  order relative to KI-051, T3-13, the 2b split and KI-045 is fixed in the migration plan.
* `Unbounded_String` contracts stay trusted (as today on `standard`). umwi and `Ada.Command_Line` stay `Off` boundaries.
* Applications built on VSS or UXStrings convert at the boundary; the `custom` backend disappears.
* Windows: unless lossless ingress is chosen (Q3), the raw getter is lossy for unpaired surrogates, an exception to
  "exact native bytes" that needs human approval.
* The `UTF_8_String` name clashes with `Ada.Strings.UTF_Encoding.UTF_8_String` under two `use` clauses.
* Requirements, CONOPS § 5.2 and § 7.2, the 1.0.0 criterion and the project's backend-portability rules change
  (`workflow/utf8-string-type/requirements-changes.md`).

## Pros and Cons of the Options

### P1, SPARKlib `Is_Valid_UTF_8` as the predicate

* Good, because it has one definition and no lemma.
* Bad, because client literal predicate checks are unprovable (measured, § 2). That breaks the "callers prove"
  driver for every user of the API.

### P2, Aclida expression function plus equivalence lemma (chosen)

* Good, because it is visible to client proofs and non-recursive.
* Good, because SPARKlib's operations stay usable through the lemma.
* Bad, because there are two definitions. The lemma's second direction may need the vendored copy to expose
  `Is_Valid_UTF_8`.

### S1, borrow the caller's array

* Good, because it needs no allocation.
* Bad, because Ada has no borrow that outlives the call, argv has no stable caller object
  (`Ada.Command_Line.Argument` returns a new `String` each call), and the framework builds text itself (study § 2.8).

### S2, private type, type invariant, `Unbounded_String` full view (chosen)

* Good, because it keeps today's proven storage and contracts, and validity survives storage.
* Bad, because its contracts are trusted and it uses the controlled run-time type behind `SPARK_Mode Off`.

### S3, SPARK-owned `access String`

* Good, because it is fully proved storage.
* Bad, because every record holding text becomes move-only, and it needs explicit `Free` and leak proofs everywhere.

### S4, byte arena per root with spans

* Good, because values become definite and copyable, with no per-string allocation.
* Bad, because it is the largest redesign. It stays possible later behind S2's private type.

### S5, VSS or UXStrings internally

* Bad, because the controlled types are not legal in SPARK specs (KI-039 vss errors). It would also pull a large
  dependency into every closure.

### R1, text only

* Bad, because a non-UTF-8 Unix path cannot be opened: two different file names can collapse into the same replaced
  text (D3 b rejects it).

### R2, `Get_Raw_Value` returning `String` (chosen)

* Good, because it needs no conversion to call OS APIs, and the predicate already prevents misuse as text.

### R3, a distinct raw type

* Good, because it mirrors Rust's `OsStr`.
* Bad, because every OS call needs a conversion, for no extra safety in SPARK.

### H1 `libs/common` (chosen) / H2 new crate

* H1 is good, because it is already in every closure and sits below the renderers. It is bad, because `common`'s
  proof baseline (26) is shared with other work.
* H2 is good, because it is independently publishable. It is bad, because it means a new manifest, pins, baseline and
  CI for four units before 1.0.0.

### L1 / L2 / L3 / L4

See § 8.

## Links

* Supersedes [ADR-0006](0006-generic-string-abstraction.md) and [ADR-0018](0018-string-type-for-user-value-getters.md)
* Constrained by [ADR-0003](0003-spark-gold-target.md), [ADR-0015](0015-ban-name-and-index-lookups-in-handlers.md),
  [ADR-0019](0019-terminal-output-abstraction.md), [ADR-0044](0044-root-ownership-argument-arena-opaque-handles.md)
* Study: [2026-12-01-utf8-string-type-study.md](../plans/studies/2026-12-01-utf8-string-type-study.md)
* Requirement changes: [requirements-changes.md](../../workflow/utf8-string-type/requirements-changes.md)
* Migration plan: [migration-plan.md](../../workflow/utf8-string-type/migration-plan.md)
* Prior research (outside git): `existing/frameworks-analysis/string-strategy/fable-research.md`, `astra-analysis.md`

## Open questions for the human

The same questions close the study (§ 8).

Each question is self-contained. Context for all of them: Aclida is an Ada 2022/SPARK command-line framework heading
for 1.0.0. The lot `utf8-string-type` replaces the five build-time string backends of anystrings (`standard`,
`wide_string`, `wide_wide_string`, `uxstring`, `vss`) with one UTF-8 type, `UTF_8_String`: a `String` subtype whose
predicate says "well-formed UTF-8". Already decided by the human on 2026-12-01:
- one UTF-8 representation before 1.0.0;
- ksson's `UTF_8_String` model for parameters and getter results, with storage hidden;
- for command-line arguments, the text getter keeps today's U+FFFD replacement, and a raw getter returns the exact
  native bytes;
- toolchain GNAT 16.1.0.

### Q1. How should Aclida get SPARKlib's new UTF-8 package before AdaCore releases it?

- **Current behaviour.** `SPARK.Strings.Unicode.UTF_8` (validation with error offset, decoding, cursors, slicing,
  and a ghost code-point model for functional proofs) exists only in SPARKlib's git master `82358bd0`. It is in no
  Alire release, and the repository has no Alire manifest.
  - GNAT 15.2 cannot compile it.
  - GNAT 16.1.0 needs a 2-line patch (`SPARK_Mode (SPARKlib_Config.Body_Mode)` → `On`).
  - Then GNATprove 16.1.0 at `--level=2` gives 1059 checks, with 1 timeout inside the package (`To_Byte_Span`
    postcondition).
  - Example: Aclida's `Code_Point_Length ("héllo")` = 5 could be implemented and proved with SPARKlib's
    `Code_Point_Length`, or with Aclida's own code.
- **Already decided.** Aclida's public predicate is its own expression function (with SPARKlib's, client literals
  are unprovable). Whatever is chosen here stays private: no client spec names SPARKlib (ADR-0045 § 2).
- **Options.**
  - (a) **Vendored, renamed, private, minimal subset.** Start from the 4 units missing from sparklib 16.1.0, pin
    commit `82358bd0`, record the rename and patch in a patch file, keep the AdaCore header, add a NOTICE entry.
    Cost: about 1 extra day in the prototype (U0), including the timeout (per-unit proof level, proof hint, or a
    human-approved baseline entry). Reversible: deleted when sparklib ships it, and only one private unit changes.
  - (b) Copy under the original unit names. Same cost. A client whose closure later contains a sparklib release with
    these units gets a duplicate-unit build failure. Reversible, but the breakage lands on users.
  - (c) Alire path pin to a local checkout with a hand-written manifest. It replaces sparklib for the whole closure,
    every client repeats the pin, and Aclida cannot be published in the Alire index. Cheap now, expensive at release.
  - (d) No SPARKlib UTF-8 for 1.0.0. Aclida's own package covers validation, replacement and code-point counting.
    It loses the ghost model that "Gold over text content" (proving e.g. that wrapping preserves the text) needs.
    Cheapest now, and reversible after 1.0.0 because the use is private.
- **Recommendation:** (a).
- **Without an answer:** U0 uses (a) and keeps the use behind the private bridge, so a later switch to (d) only drops
  the bridge.

### Q2. Should the proved Unicode helpers of anystrings be copied into Aclida, stay a dependency, or move to a shared crate?

- **Current behaviour.** Aclida uses four backend-independent units of the sibling crate anystrings:
  - the U+FFFD replacement decoder. Its body is not proved (`SPARK_Mode => Off`), and its precondition
    `Source'Length <= Natural'Last / 3` (3× expansion) is not established by the argv wrapper today;
  - the UTF-8 validator;
  - the proved case mapping, with its Unicode 15.1 tables. `Simple_To_Lower` is used in 14 CLI source files, e.g.
    case-insensitive option matching, so `--Straße` is compared with `--strasse` through it.
- **Already decided.** anystrings leaves Aclida's public API; its backend facade has no place in Aclida.
- **Options.**
  - (a) **Copy them into `libs/common`** with their tables, generator provenance and regression cases, and prove the
    decoder there. anystrings, uxstrings and vss_text then leave Aclida's closure entirely. Cost: part of U2 (3 days).
    Aclida becomes the owner of Unicode-version updates for these units.
  - (b) Keep depending on anystrings. Its per-build backend facade stays in the closure, so a VSS application using
    Aclida still selects a backend for it, and the sibling keeps being pinned.
  - (c) Extract them into a shared Unicode-only crate that both anystrings and Aclida depend on. One owner and no
    duplication, but one more crate to publish before 1.0.0.
  - All three are reversible.
- **Recommendation:** (a) for 1.0.0, naming the Aclida maintainer as owner of Unicode updates. (c) remains possible
  later. anystrings is a sibling library you own, so copying from it is your decision.
- **Without an answer:** U2 cannot start; U0 and U1 can.

### Q3. On Windows, what should the raw-bytes getter return, given that the native argument is UTF-16?

- **Current behaviour.** The GNAT run-time converts the UTF-16 command line to UTF-8 before Aclida runs. The flags
  it passes are not verified, and nothing is tested on a Windows host. Per Microsoft's documentation, with flags 0
  an unpaired surrogate becomes U+FFFD. Example: a file name holding a lone `U+D800` (possible on NTFS) would reach
  Aclida as `EF BF BD`, and the original cannot be recovered.
- **Already decided.** On Unix the raw getter returns the exact native octets. Your decision says "exact native
  bytes"; on Windows the native form is UTF-16 code units, which a `String` of octets cannot hold.
- **Options.**
  - (a) **Return the run-time's UTF-8 octets.** This is lossless for every well-formed command line and lossy only
    for unpaired surrogates. It is an **explicit exception to "exact native bytes"**, which you would approve and
    which is documented. Cost: a Windows smoke test before 1.0.0. Changing the raw octets after 1.0.0 is a visible
    behaviour change.
  - (b) **Lossless ingress before 1.0.0.** An own `GetCommandLineW` binding (one more `SPARK_Mode Off` unit, its own
    argument splitting), with either WTF-8 octets in the same raw getter (Rust's model) or a Windows-only UTF-16
    accessor. Either needs a route back to wide OS calls (`CreateFileW` …), since narrow Windows APIs do not accept
    WTF-8. Cost: about 3–5 days and a Windows CI runner.
  - (c) (a) for 1.0.0, then (b) after 1.0.0 behind the same getter. That changes results for unpaired surrogates
    only, which is observable but rare.
- **Recommendation:** (a), with the exception written into CONOPS leaf 3.5 and the guide. (b) only if Windows path
  fidelity is a 1.0.0 goal.
- **Without an answer:** (a) is implemented, but the exception is not documented as approved, and the release notes
  must say so.

### Q4. What interop with VSS, UXStrings and anystrings ships with 1.0.0?

- **Current behaviour.** Users on VSS or UXStrings build Aclida on their backend and need no conversion. After the
  change they convert at the boundary:
  - VSS: `VSS.Strings.Conversions.To_UTF_8_String (V)` into Aclida, `To_Virtual_String (S)` out of it;
  - UXStrings 0.9.2 (UXS5): `To_UTF_8 (U)` / `From_UTF_8 (S)`;
  - anystrings: `To_UTF_8` / checked `From_UTF_8`.

  A SPARK caller must then establish the predicate, either with `if Aclida.UTF_8.Is_Well_Formed (S) then … end if`
  or with the checked constructor that returns a `Result`.
- **Already decided.** The core depends on none of these libraries.
- **Options.**
  - (a) **A how-to guide page** with verified conversion examples for all three libraries, including the SPARK
    validity step. Adapter crates (validation result, typed readers) come later, on demand, as separate optional
    Alire crates. Cost: part of U7.
  - (b) Ship the adapter crates with 1.0.0. That is 2–3 more crates to build, test, prove and publish before the
    release.
  - Both are reversible: adapters can be added at any time.
- **Recommendation:** (a).
- **Without an answer:** (a).

### Q5. Does 1.0.0 also guarantee recovery of the raw octets of environment-variable values, not only of argv?

- **Current behaviour.** Environment values take the same U+FFFD replacement as argv. On Unix,
  `ACLIDA_CONFIG=$'/tmp/caf\xe9'` reaches the handler as `/tmp/caf�`, with no way back to the file name. Aclida
  itself reads `HOME` and `XDG_*` to install completion scripts. On Windows, how the run-time converts environment
  values is not verified.
- **Already decided.** Raw-octet recovery for **command-line** values. Your decision names argv only.
- **Options.**
  - (a) **Argv and environment values.** `Get_Raw_Value` returns the octets of whichever source supplied the value,
    and Aclida's own path reads (`HOME`, `XDG_*`) use raw octets. Cost: small, because the per-value raw copy is
    already kept for argv (about half a day in U3). On Windows the same exception as Q3 applies.
  - (b) Argv only. For an environment-sourced value, the raw getter returns the text. Simplest, but a configuration
    path in an environment variable can still be unrecoverable.
  - Reversible before 1.0.0. Changing it after 1.0.0 changes `Get_Raw_Value` results.
- **Recommendation:** (a). Paths in environment variables are as common as paths on the command line, and clap's
  raw values cover every argument whatever its source.
- **Without an answer:** (b), the literal scope of your decision. The proposed CONOPS leaf 3.5 then mentions argv
  only.
