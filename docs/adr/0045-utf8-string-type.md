# One UTF-8 String Type at the Public API: `UTF_8_String`, Private Owned Storage, Text and Raw Argument Values

* Status: accepted (human answers A1–A9 of 2026-12-01 in `workflow/utf8-string-type/questions.md`; planning decision A-W1)
* Deciders: Project maintainers. Human decisions D1–D4 of 2026-12-01 (`workflow/utf8-string-type/brief.md`) and the
  answers A1–A9 of 2026-12-01 (`workflow/utf8-string-type/questions.md`; the ADR and the migration plan are accepted
  in principle, A9), plus the orchestrator's planning decision A-W1 (Windows CI). The decisions are listed in
  § Decisions recorded 2026-12-01. Accepted on 2026-12-01, after the delta review of the recorded answers (r2 SHIPS).
* Date: 2026-12-01 (accepted 2026-12-01); amended 2026-12-31 (lot U7: wording corrections A-1 to A-9, no change of decision)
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
  replacement, one U+FFFD per maximal ill-formed subpart; (b) a new getter returns the raw value (rule: ADR-0045 §4).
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

Chosen options: **P2, S2 (S4 kept open behind the private type), R2 (WTF-8 on Windows, A3), H1, L3 (A1)**, detailed below.

### 1. One representation: UTF-8 bytes in Ada `String`

Every piece of text that Aclida accepts, stores or returns is a sequence of UTF-8 code units held in a `String`. One
`Character` is one byte, an index is a byte index, and `'Length` counts bytes. A user-visible length (constraint
bounds, suggestion limits, columns) is never `'Length`. It is stated in code points (decoded) or in display columns
(umwi). This keeps the KI-046 decision "code points everywhere a user sees a length".

anystrings, uxstrings and vss_text leave the dependency closure of every crate under `libs/` (study § 7); the build
checks the resolved solution of each of these crates (`tools/ci/build_all_crates.sh`, `check_closure`). The engine
tracer (`engine/ada_tracer`, not a distributed crate) keeps the registry pin `vss_text = "=26.2.0"`
(`engine/ada_tracer/alire.toml:38`), because `prettier_ada` 26.0.0 depends on it (decision O-2, 2026-12-31). `Character_Type`,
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

   --  Width of the well-formed sequence starting at Offset (Unicode 18.0,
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
* **String bounds.** The predicate and its helper functions (`Is_Well_Formed`, `Is_Covered`, `Sequence_Width_At`) use zero-based offsets. A slice `S (5 .. 9)` or a null string
  with any bounds satisfies or fails the predicate on its content alone. The text getters of the CLI state `Result'First = 1` in their postcondition (`Get_Value`, `Get_Value_At`,
  `Get_Raw_Value`). Other functions that return a `UTF_8_String`, such as `Name_Of`, state no `Result'First`.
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
  `-gnata` at run time). The tracked test project `libs/cli/tests/common/aclida_cli_tests_common.gpr` sets `-gnatW8` in its `Profile_Switches`
(line 17). This ADR does not check whether that profile reaches a source with a non-ASCII literal. The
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
  (migration plan, lots U5). (Accepted with the ADR, A9.) If a public generic formal needs a stored text, a public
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

  On POSIX systems, argv and environment ingress keep Algorithm R of `anystrings_utf_8_replace` (Unicode Standard § 3.9, "U+FFFD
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
  --  The raw value (rule: ADR-0045 §4).
  function Get_Raw_Value (Arg : Argument_Access) return String
  with Post => Get_Raw_Value'Result'First = 1;
  ```

  * **Result type `String`, not a new type** (accepted with the ADR, A9). clap returns `&OsStr`, a distinct type. In
    Ada a plain `String` already cannot reach a `UTF_8_String` parameter without a proof of the predicate, and it
    passes straight to `Ada.Directories`, `Ada.Text_IO.Open` or `GNAT.OS_Lib`. A derived `type Native_String is new
    String` would add a conversion at each of those calls and protect nothing more.
  * **Scope (A5).** Every value-carrying argument, string or typed, like clap, which keeps `raw_vals` beside the typed
    values for every argument (`clap/clap_builder/src/parser/matches/matched_arg.rs:20-21`). Per source:
    * argv, from the process or from an explicit `Run (Root, Argv)` vector (native octets,
      `Aclida.CLI.Native_Vectors.Vector`, A-U2-Q2, read by the same ingress): the raw value is the octets
      of the argument that span the value, by provenance (decisions A1 of 2026-12-04 and A-U2-7 option C).
      A value is bound from one argument element; its raw value is the octets of that element between the
      octets consumed by the scalars before the value and those consumed by the scalars through its end
      (the decoded text of the element, `Aclida.OS_Ingress_Decoding`). So whatever precedes the value (a
      non-ASCII prefix included), each field of a split value (empty fields and U+FFFD at a field edge
      included), and an argument that a shortcut expansion passes through keep their received octets.
      Examples: `--name=` followed by `C3 28` gives `C3 28`; `--nàme=` followed by `C3 28` gives `C3 28`;
      `--list=` followed by `C3 28,b` gives `C3 28` for the first field and `b` for the second. A literal
      token of a shortcut expansion, an implicit value, a default or a provider value has no received
      octets: its raw value is the UTF-8 of its text. The raw value is never a guess (`Native_Value`,
      `aclida-cli-commands-root_command.adb:154-178`);
    * environment variable: the value's octets (decision A5);
    * a default or a value provider: the text that was supplied.

    The arena keeps a separate raw copy only when ingress replaced something; otherwise the raw value is the text.
    The scope and the provenance rule above are the decision `utf8-u3 A1 2026-12-04` (registered in the decision table
    at the end of this record; requirements `llr_8_parse.58` to `llr_8_parse.62`, `llr_17_env.35` and `llr_17_env.37` to `llr_17_env.39`).
    Aclida's own reads of `HOME` and `XDG_*` (completion install, `aclida-cli-completion-install.adb:146-196`) use the
    raw octets for the paths they build (A5).
  * **Survey note.** No surveyed framework returns U+FFFD-replaced text from its main getter. clap rejects invalid
    UTF-8 in its `String` parser (`ErrorKind::InvalidUtf8`, `value_parser.rs:932-937`, `error/kind.rs:256`). clap and
    click replace only for display (`to_string_lossy`; click `format_filename`, `click/src/click/utils.py:407-445`).
    D3 (a) keeps Aclida's current behaviour, a human decision that is not reopened. The raw getter gives the lossless
    path that clap and click users rely on.

#### 4.1 Windows ingress: lossless from 1.0.0 (A3)

Decision A3: Aclida reads the Windows command line and environment itself, in UTF-16, from 1.0.0. The raw getter is
lossless on Windows too.

* **Why not the run-time's argv.** The GNAT run-time converts the UTF-16 command line to UTF-8 before the first Ada
  statement (`rtinit.c`, `WideCharToMultiByte`; Fable research § 6.2, web check). With flags 0 on Windows Vista or
  later that call replaces an unpaired surrogate with U+FFFD
  ([WideCharToMultiByte](https://learn.microsoft.com/en-us/windows/win32/api/stringapiset/nf-stringapiset-widechartomultibyte);
  [Unicode book](https://unicodebook.readthedocs.io/operating_systems.html)). `Ada.Command_Line` therefore cannot be
  the source of raw octets on Windows.
* **WTF-8 in the same raw getter, not a Windows-only UTF-16 accessor (survey).**
  * clap, the one surveyed framework with a lossless path, exposes raw values as one cross-platform type, `OsStr`,
    and works on its octets through `as_encoded_bytes` (`clap/clap_lex/src/ext.rs:187-207`). Rust documents that
    `OsStr` on Windows is stored as WTF-8 and that `as_encoded_bytes` returns those octets
    ([`OsStr::as_encoded_bytes`](https://doc.rust-lang.org/std/ffi/struct.OsStr.html#method.as_encoded_bytes);
    [std `wtf8.rs`](https://rust.googlesource.com/rust/+/HEAD/library/std/src/sys/os_str/wtf8.rs)).
  * click keeps one Python `str` on every platform. It declares `GetCommandLineW` / `CommandLineToArgvW` but never
    calls them (`click/src/click/_winconsole.py:47-51`).
  * picocli, commander.js and cliffy receive strings already decoded by their run-time
    (`picocli/src/main/java/picocli/CommandLine.java:1551`, `commander.js/lib/command.js:1015-1017`,
    `cliffy/internal/runtime/get_args.ts:8-12`).
  * No surveyed framework has a platform-specific accessor. With WTF-8 in `Get_Raw_Value`, the API is the same on
    every platform, and code written on Unix compiles and runs on Windows.
* **WTF-8** ([specification](https://simonsapin.github.io/wtf-8/)) is UTF-8 extended to encode an unpaired surrogate
  code unit with the 3-octet generalized form (`ED A0 80` … `ED BF BF`). The WTF-8 of a well-formed UTF-16 string
  is exactly its UTF-8. So on every well-formed command line the raw octets equal the text, as on Unix. The mapping
  is a bijection between UTF-16 code-unit sequences and WTF-8 strings, so nothing is lost.
* **Text on Windows.** The text getter decodes the UTF-16 value directly, with one U+FFFD per unpaired surrogate.
  For UTF-16 the maximal ill-formed subpart is one code unit, so this is the same rule as on Unix. It is also what
  Rust's `to_string_lossy` and `WideCharToMultiByte` with flags 0 produce. Algorithm R is not applied to the WTF-8
  octets, because it would give three U+FFFD for one surrogate (`ED`, `A0`, `80` are each ill-formed in UTF-8).
* **Ingress units.** The OS calls are a `SPARK_Mode Off` boundary of a few lines each; the rest is SPARK and proved.
  * `GetCommandLineW`: binding, `Off`.
  * Argument splitting: a pure SPARK function on `Wide_String`, implementing the grammar of the GNAT 16 run-time
    (`rtinit.c`), as measured on a Windows host (amendment 2026-12-12 below). The Microsoft C run-time rules of the
    first version of this section are superseded: they differ from GNAT on `""` inside a quoted zone.

    The oracle is behavioural. On a Windows host, for a fixed set of well-formed command lines without wildcards
    (quotes, backslashes, `""`, empty arguments, non-BMP characters), the split must equal what `Ada.Command_Line`
    returns with the same GNAT run-time. Wildcards are excluded from that test by decision (amendment below); any other
    difference is a test failure to resolve in the lot, not a silent change.
  * UTF-16 → WTF-8 encoder and UTF-16 → text decoder: pure SPARK, total.
  * Environment: `GetEnvironmentVariableW` for lookups, `GetEnvironmentStringsW` / `FreeEnvironmentStringsW` for
    iteration (`Off` binding). Names and values go through the same encoder and decoder. Windows compares names
    case-insensitively; the binding keeps that system behaviour.
* **Return path to wide Windows calls.** A public child `Aclida.UTF_8.WTF_8` in `libs/common`, pure SPARK and
  compiled on every platform so that portable code builds everywhere, provides:
  * `function Is_WTF_8 (S : String) return Boolean` (an expression function, like `Is_Well_Formed`);
  * `function To_UTF_16 (Raw : String) return Wide_String with Pre => Is_WTF_8 (Raw)`, the inverse of the ingress
    encoder, so a program passes a raw value to its own `*W` binding (`CreateFileW`, `_wfopen` …) without loss.

  For a well-formed value, the raw octets are UTF-8 and the narrow Ada file APIs work as on Unix, if GNAT's file-name
  encoding on Windows is UTF-8. That is not verified here: lot U3w checks it, and the guide states the GNAT setting
  if needed. Only a name that contains an unpaired surrogate needs the wide path.
* **Where.** The OS ingress units (`Aclida.OS_Ingress`, one body per OS chosen by the project file) replace the
  anystrings OS wrappers (`String_Types.Command_Line`, `String_Types.Environment`) on every platform, so Unix and
  Windows share one path and one set of tests. Placement and size: migration plan, lot U3w.
* **Verification.** AUnit tests of the splitter, the encoder and the decoder run on every host, since they are pure
  functions. A Windows job runs the ingress tests and a small e2e: non-BMP argument, unpaired surrogate through
  `CreateProcessW`, empty argument, quoted spaces, a non-UTF-8-representable environment value. The CI scheme is
  decision A-W1: GitHub-hosted `windows-latest`, every pull request to `main` and every push to `main` plus weekly
  and dispatch, a required check from U3w on (migration plan, CI-W).

#### 4.1 Amendment 2026-12-12 (lot utf8-u3w)

Decided by the human maintainer on 2026-12-12 (A-U3w-1 to A-U3w-6; the decision texts are in the table at the end of
this record). The status stays `accepted`.

* **Splitter grammar (A-U3w-1).** Measured on a Windows host (GNAT 16.1.0, 20 vectors,
  `workflow/utf8-u3w/win-probe/results.txt`):
  * `prog "a b""c d"`: `Ada.Command_Line` gives one argument `a bc d`; the mingw CRT and `CommandLineToArgvW` give
    `a b"c` and `d`. Rule kept: inside a quoted zone, two double quotes keep no character and the zone stays open.
  * `prog """"`: one empty argument (the CRT gives `"`). Same pair rule.
  * Backslashes before `"`: 2n give n backslashes and a quote that opens or closes a zone; 2n+1 give n backslashes
    and a literal quote; other backslashes are literal. Measured identical on every parser.
  * Spaces and tabs separate arguments; an unclosed quote takes the rest of the line; unpaired surrogates and non-BMP
    characters reach the handler as their raw octets. Measured identical on every parser.
  * `argv[0]` is consumed and not returned. Its SearchPath rule was not measured and is not promised.
  * Consequence: on well-formed command lines without wildcards, the split equals `Ada.Command_Line`. The Microsoft C
    run-time rules are not applied.
* **No wildcard expansion, apostrophes as GNAT (A-U3w-2, amended by A-U3w-8 on 2026-12-13).** `*` and `?` are literal
  characters of an argument; the splitter never reads the file system. Measured: `Ada.Command_Line` and the mingw CRT
  expand `*.txt` and `"*.txt"` to the names of the current directory. Aclida keeps `*.txt` under Windows: a visible
  change for programs that relied on expansion, and the only named exception left to the differential test, not a
  silent change. The option that reproduces the expansion was not chosen (cost, and a splitter that depends on the
  directory is not pure).
  * Apostrophes (A-U3w-8, Q-U3w-8, which corrects a fact of A-U3w-2): GNAT removes one outer pair of apostrophes from
    any argument, once the double quotes are processed, whose first and last units are both `'` and that holds at least
    two units, with or without a wildcard (`rtinit.c` of GNAT 16, `append_arg` and the loop over the arguments).
    Aclida does the same: `'x'` gives `x`, `''` gives an empty argument, `'` stays `'`, `'a` stays `'a`, `O'Brien`
    stays, `"'x'"` gives `x`, `'a b'` gives the two arguments `'a` and `b'` (apostrophes do not group), `'*.txt'` gives
    `*.txt` (vector 14 of `workflow/utf8-u3w/win-probe/results.txt`). The reference is the default of GNAT
    (`__gnat_do_argv_expansion = 1`); the option that sets it to 0 would keep the apostrophes, and Aclida does not
    follow it. The rule is applied to the finished argument, so the double quotes come first (`'"a b"'` gives `a b`).
    The two apostrophes stay in the buffer of the splitter outside the argument (its table entry starts one unit later
    and is two units shorter), which keeps the sizes of the two passes unchanged.
* **Public `From_UTF_16` (A-U3w-5).** `Aclida.UTF_8.WTF_8` publishes `Is_WTF_8`, `To_UTF_16` and `From_UTF_16`, with the
  contracts of `workflow/utf8-u3w/plan.md`. `From_UTF_16` carries the precondition `Units'Length <= Natural'Last / 3`
  (representability of the result; Q-U3w-7; no effect for a Windows command line of at most 32 767 units). The round
  trip in the other direction is proved on a private ghost lemma. `Is_WTF_8` is False for a surrogate pair encoded as
  two separate triplets.
* **Environment iteration (A-U3w-3).** `GetEnvironmentStringsW` and `FreeEnvironmentStringsW` are bound now (`Off`) and
  exercised by a private routine of `Aclida.OS_Ingress` that enumerates the environment block, releasing it on every
  path. The routine is tested under Windows in CI. No public API. The boundaries are recorded in
  `docs/proof/boundaries.md`.
* **Environment names (O-U3w-5).** A name that is empty, is not well-formed WTF-8, or contains NUL or `=` is reported
  as absent without an OS call. Otherwise the value is read by one `GetEnvironmentVariableW` into a buffer of 32 767
  units plus the terminator. A present empty value is distinct from an absent variable.
* **NO_COLOR through the seam (A-U3w-4).** `libs/style` and `libs/aclida_terminal` read `NO_COLOR` once through
  `Aclida.OS_Ingress`. The semantics stay: colour is disabled when the variable is present with a non-empty value.
  `libs/docgen` reads `SOURCE_DATE_EPOCH` directly (`aclida_docgen_main.adb:68-69`); it cannot `with` the private seam,
  so it is a follow-up outside this lot.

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
by flow). To get the offset of the first error, the caller uses the diagnostic validator
`Aclida.UTF_8.Validation.Validate`, which returns a `Validation_Result` with the offset. `Validate` has no
postcondition, so its result does not establish the predicate for the prover. The guide page shows the test and the
validator.

Decision A4: 1.0.0 documents these conversions in a how-to guide page, with verified examples (each one compiled and
run in the guide's example crate, migration plan U7). Adapters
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
* **Units copied from anystrings into `common` (decision A2)**, with their proofs:
  * the U+FFFD decoder (`anystrings_utf_8_replace`);
  * the validator with error offset (`anystrings_utf_8_validate`);
  * the proved case mapping over UTF-8 (`anystrings_utf_8_case`, `anystrings_simple_case`, `anystrings_ucd_case`;
    bodies `SPARK_Mode`), with its generator (`anystring/tools/ucd`: `regenerate.sh`, `src/ucd_generator.adb`) and
    regression cases.

  `Aclida.UTF_8.Simple_Case` is named in 9 files of `libs/cli/src`.
* **Unicode version: 18.0.0, the same as umwi (A2).**
  * The latest released version is Unicode 18.0.0, dated 2026 September 16 on
    <https://www.unicode.org/versions/latest/> (read 2026-12-01; the page still carries a "preliminary draft"
    banner).
  * anystrings' case tables were generated from UCD **15.1.0** (`anystring/src/anystrings_ucd_case.ads:4-6`,
    "Generated by tools/ucd … from the Unicode Character Database 15.1.0 files"). The copy is regenerated from UCD
    18.0.0 in migration lot U2.
  * umwi, which owns display width and grapheme clusters, is pinned at `20ffbd5` (`tools/ci/siblings.txt:26-27`, "UCD
    18.0.0 tables (20ffbd5)"; umwi commit `20ffbd5` "chore: refresh Unicode data tables (UCD 18.0.0)"). Its generated
    tables contain Emoji 18.0 entries (`umwi/src/umwi-generated.ads:985`). umwi is therefore already on 18.0.0 and
    needs no update for A2.
  * Consistency rule: Aclida's case tables and umwi's width/grapheme tables use the same UCD version. `Aclida.UTF_8`
    records its version in a constant (`UNICODE_VERSION : constant String := "18.0.0"`), and a test compares it with
    the version recorded for the umwi pin.
  * Caveat: umwi's generator downloads `…/Public/UCD/latest/…` (`umwi/generator/refresh.sh:20-23`), so its tables do
    not record their version in the source. A comment still names 15.0.0 (`umwi/src/umwi.ads:84`). A small optional
    umwi hygiene task is in the migration plan (UM1).

### 8. SPARKlib `SPARK.Strings.Unicode.UTF_8`: adoption path (L3, decision A1)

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
* **L3, chosen (A1): a vendored, renamed, private, minimal subset.**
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
  * **Dependency kept.** `sparklib` 16.1.0 stays a dependency of `common` (`libs/common/alire.toml:19`,
    `libs/common/aclida_common.gpr:2`): the vendored units are added over the released sparklib (see "Minimal" above).
  * **Coverage exclusion (human decision A-U0-cov, 2026-12-02).** The four vendored units with statements
    (`aclida-utf_8-vendored_sparklib-unicode-utf_8.adb`/`.ads`, `-unicode-models.ads`, `-unicode.ads`) are excluded
    from gnatcov instrumentation (`--excluded-source-files`) and from the coverage inventory (`--exclude`), through
    one named list, `COVERAGE_EXCLUDED_SOURCES` in the `Makefile`. No glob, no other unit, and
    `tools/coverage_baseline.json` is not edited for them. The justification: this is deactivated third-party code,
    its only caller is a Ghost lemma (`Aclida.UTF_8.SPARKlib_Bridge`), so no executable path reaches it; its
    correctness rests on the proof gate of `common` and on the recorded provenance (commit `82358bd0`, patch file).
    The exclusion is temporary: it goes away with the vendored copy when a released sparklib ships these units.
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
* Paths that are not UTF-8 reach handlers through `Get_Raw_Value`, the raw value (rule: ADR-0045 §4), matching clap and click.
* Raw values are lossless on Windows too (WTF-8, A3), from argv and from the environment (A5), with the same API on
  every platform.
* The 1,427 `To_String_Type` calls in `libs/cli/src`, the 3,336 literal wraps in the CLI tests and the 848 in the
  examples go away (study § 5).
* The reflow `To_Latin_1` defect and the anystrings version split disappear.
* The storage can change later (arena spans) without breaking 1.0.0 users.

### Negative Consequences

* A large migration: 3,766 `String_Type` occurrences under `libs/*/src`, 69 public CLI specs (study § 5). Its
  order relative to KI-051, T3-13, the 2b split and KI-045 is fixed in the migration plan.
* `Unbounded_String` contracts stay trusted (as today on `standard`). umwi and `Ada.Command_Line` stay `Off` boundaries.
* Applications built on VSS or UXStrings convert at the boundary; the `custom` backend disappears.
* Windows needs its own ingress (A3): a `GetCommandLineW` and wide-environment binding, a SPARK argument splitter that
  follows the GNAT 16 run-time grammar (the 4.1 amendment of 2026-12-12, lines 360-371: the Microsoft C run-time rules
  are not applied), WTF-8 conversions, and a Windows CI job (`.github/workflows/windows.yml`, job `windows-ingress`).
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

## Decisions recorded 2026-12-01

The human answered every open question of this record on 2026-12-01, accepting the ADR and the migration plan in
principle (A9). The answers are recorded verbatim in `workflow/utf8-string-type/questions.md`. Each line below is
the stable `meta.decision` text that requirement yaml cites.

| Id | Question | Decision text (`meta.decision`) | Where applied |
|---|---|---|---|
| A1 | How to get SPARKlib's UTF-8 package before its release | `utf8-string-type A1 2026-12-01: private, renamed, minimal vendored copy of SPARKlib UTF_8 at a pinned commit, patch traced` | § 2 (private bridge), § 8 (L3) |
| A2 | anystrings' Unicode helpers | `utf8-string-type A2 2026-12-01: anystrings Unicode helpers copied into libs/common with tables at the latest released Unicode version (18.0.0), the same version as umwi` | § 7 |
| A3 | Windows raw values | `utf8-string-type A3 2026-12-01: lossless Windows ingress from 1.0 (GetCommandLineW, wide environment), raw octets in WTF-8, UTF-16 return path for wide Windows calls` | § 4.1 |
| A4 | Interop | `utf8-string-type A4 2026-12-01: interop through a how-to guide page with verified conversion examples; adapters later on demand` | § 6 |
| A5 | Environment raw values | `utf8-string-type A5 2026-12-01: raw octets for argv and environment-sourced values; Aclida reads HOME and XDG_* raw` | § 4 (Scope) |
| A6 | CONOPS changes | `utf8-string-type A6 2026-12-01: CONOPS leaf 3.5 added under Values; backend clauses removed from 5.2 and 7.2` | `requirements-changes.md` § 2 |
| A7 | Frozen lot 3b | `utf8-string-type A7 2026-12-01: lot 3b stays frozen, rebased after U7, merged before KI-051 K3` | migration plan § 3, § 4 |
| A8 | Forum reply | `utf8-string-type A8 2026-12-01: two forum messages, drafted by the parent with the human` | `forum-draft.md` (not edited by this lot) |
| A9 | This record and the plan | `utf8-string-type A9 2026-12-01: ADR-0045 and the migration plan accepted in principle` | Status `accepted` 2026-12-01 after the delta review (r2 SHIPS) |
| U3-A1 | Scope of the raw getters (lot utf8-u3) | `utf8-u3 A1 2026-12-04: every value getter has a raw mirror (Get_Raw_Value, Get_Raw_Value_At, Get_Raw_Values); the raw value is the received octets of the value's element by provenance, and the UTF-8 of its text when no octets were received` | § 4 (Scope), `llr_8_parse.58` to `llr_8_parse.62`, `llr_17_env.35`, `llr_17_env.37` to `llr_17_env.39` |
| U3w-A1 | Windows splitter grammar (lot utf8-u3w) | `utf8-u3w A-U3w-1 2026-12-12: the Windows command line is split with the GNAT 16 run-time grammar, as measured on a Windows host (two double quotes inside a quoted zone keep no character and the zone stays open; backslash rules as measured; argv[0] consumed, not returned); the Microsoft C run-time rules are not applied` | § 4.1 amendment |
| U3w-A2 | Wildcards and apostrophes | `utf8-u3w A-U3w-2 2026-12-12: no wildcard expansion; the difference from Ada.Command_Line is a named exception of the differential test` and `utf8-u3w A-U3w-8 2026-12-13: the outer pair of apostrophes of an argument is removed as GNAT 16 does (default __gnat_do_argv_expansion = 1), with or without a wildcard; the wildcards are the only named exception left` | § 4.1 amendment |
| U3w-A3 | Public UTF-16 round trip | `utf8-u3w A-U3w-5 2026-12-12: From_UTF_16 is public in Aclida.UTF_8.WTF_8 with the contracts of plan.md; the round trip in the other direction is a private ghost lemma` | § 4.1 amendment |
| U3w-A4 | Environment iteration | `utf8-u3w A-U3w-3 2026-12-12: GetEnvironmentStringsW and FreeEnvironmentStringsW are bound now and exercised by a private routine, tested under Windows in CI` | § 4.1 amendment |
| U3w-A5 | NO_COLOR and docgen | `utf8-u3w A-U3w-4 2026-12-12: style and terminal read NO_COLOR once through the seam; docgen (SOURCE_DATE_EPOCH) is a follow-up outside the lot` | § 4.1 amendment |
| U3w-A6 | Environment names | `utf8-u3w O-U3w-5 2026-12-12: an empty, non-WTF-8, NUL-containing or equals-containing name is absent without an OS call; a present empty value is distinct from an absent one` | § 4.1 amendment |

## Open questions for the human

None. The Windows CI scheme needed by A3 was decided by the orchestrator as a planning decision, A-W1
(`workflow/utf8-string-type/questions.md`; decision text `utf8-string-type A-W1 2026-12-01: Windows CI on GitHub-hosted
windows-latest, every PR to main and push to main plus weekly and dispatch, required check from U3w on`).
