# Draft reply to ksson — ada-lang.io topic 4999

Status: **draft, not posted.** The parent orchestrator shows it to the human, who decides whether to post it and
edits it freely. Facts behind each paragraph: `docs/adr/0045-utf8-string-type.md` and
`docs/plans/studies/2026-12-01-utf8-string-type-study.md` (sections named in brackets are for the human only;
remove them before posting).

Recommended split (Q-F1 (c)): **post 1 now** = everything below except the bracketed "[post 2]" sentence; **post 2
after the prototype (lot U0)** = the measured result of Aclida's own predicate on client literals.

---

Thanks a lot for taking the time to look at this, and for the very concrete question. Short version: we are
adopting your model. Aclida drops its build-time choice of string backend (anystrings: `Unbounded_String`,
`Wide_String`, `Wide_Wide_String`, UXStrings, VSS) and will use one representation, UTF-8, before 1.0.0. The
public API will take and return a `UTF_8_String` subtype of `String` with a validity predicate, as you sketched:

```ada
procedure Set_Long_Description (Cmd : in out Command; Long_Description : UTF_8_String);
function Get_Value (Arg : Argument_Access) return UTF_8_String;
```

The storage stays inside the library (owned, private, allocated internally). It is not part of the interface, so we
can change it later without touching user code.

You asked where the model breaks down. In short, nowhere fatal, but there are a few places that need an explicit
answer:

1. **Invalid UTF-8 on the command line.** On Unix, argv is bytes, and a file name does not have to be UTF-8.
   A getter that returns `UTF_8_String` cannot return those bytes. We will have two getters: the text getter
   returns the argument with one U+FFFD per maximal ill-formed subpart (what we already do today), and a second
   getter returns the exact bytes, for paths and for passing arguments on to a subprocess. This is the same split
   as clap's `get_one::<String>` / `get_raw` + `OsString`. [ADR-0045 § Decision 4]
2. **The predicate is lost once the text is stored.** A subtype predicate protects parameters and results, not
   what sits in a record. We keep validity with a type invariant on the private storage type (first version:
   `Unbounded_String` in the full view, whose contracts in the GNAT 16.1.0 run-time state the content, e.g.
   `To_String (To_Unbounded_String (S)) = S`). Every getter can then return `UTF_8_String` with a proof, not a
   check. [ADR-0045 § Decision 3]
3. **Proving the predicate at the client.** This one surprised us. With exactly your declaration
   (`Dynamic_Predicate => SPARK.Strings.Unicode.UTF_8.Is_Valid_UTF_8 (UTF_8_String)`), a SPARK client calling
   `Set ("abc")` gets "predicate check might fail" (GNAT 16.1.0 and GNATprove 16.1.0 from Alire, `--level=2`,
   sparklib master `82358bd0`). The reason: `Is_Valid_UTF_8`
   is completed as an expression function in the package body, so callers only see its declaration and its
   postcondition, which only says that the empty string is valid. So Aclida's predicate will be its own
   expression function, visible in the spec, with the same meaning, and we will prove a lemma linking it to
   SPARKlib's `Is_Valid_UTF_8`. That way we can use SPARKlib's operations inside the library. [post 2: "With that
   predicate, `Set ("abc")`, a non-ASCII literal and a 200-byte literal prove with GNATprove 16.1.0 at `--level=2`" —
   only once measured in U0.] [ADR-0045 § Decision 2]
4. **Bounds.** A `String` handed to us may not start at 1 (a slice) or may be empty with odd bounds. The predicate
   and every operation work on zero-based byte offsets, like SPARKlib's package. Every function result has
   `'First = 1` in its postcondition.
5. **`&` and lengths.** A client `A & B` must prove `A'Length <= Natural'Last - B'Length`. Aclida's own
   concatenations carry that precondition. For clients we will provide a ghost lemma saying that concatenating two
   valid strings gives a valid string, so `Set (A & B)` stays provable.
6. **Windows.** The command line is UTF-16 and may contain unpaired surrogates, which no UTF-8 string can hold. We
   have not tested yet what the GNAT run-time hands to Ada there, and whether the "exact bytes" getter should be
   lossless on Windows (our own `GetCommandLineW` binding and a WTF-8 form, as Rust does) is still open on our side.
   We will report once tested on a Windows host.
7. **Text the library builds itself.** Help, diagnostics, "did you mean", shortcut expansions and translated
   messages have no caller-owned array behind them, so the library has to own some text anyway. That is fine with
   your model, since storage is internal. It is also why "push storage to the user" alone would not be enough.
8. **Display width.** Width (East Asian width, grapheme clusters) already goes through umwi on UTF-8 bytes, so a
   UTF-8 representation removes a conversion instead of adding one.

**Notes on `SPARK.Strings.Unicode.UTF_8`** (sparklib master `82358bd0`, built from the source tree, since it is in no
Alire sparklib release yet):

- With GNAT 15.2 it does not compile. All 115 error lines come from ghost assertion levels, a GNAT 16
  feature: "`Static` is undefined", "expression of aspect GHOST must be static" (`Ghost => Static`), and level-tagged
  contracts such as `Post => (Runtime => …, Static => …)` read as aggregates ("expected type Boolean" / "found a
  composite type").
- With GNAT 16.1.0 (Alire `gnat_native` 16.1.0) there are two errors only: `pragma SPARK_Mode (SPARKlib_Config.Body_Mode)` (spec, line 512) and
  `SPARK_Mode => SPARKlib_Config.Body_Mode` (body, line 8) are rejected ("argument for pragma SPARK_MODE must be
  identifier"). After patching both to `On`, GNATprove 16.1.0 at `--level=2` (`-j4`, default timeouts) reports
  1059 checks, 3 not proved. Two are our client's literal predicate checks
  (point 3 above). One is a postcondition of `To_Byte_Span` that times out
  (`Scalar_Sequences.Get (Result, I) = Scalar_Sequences.Get (Source, First + I - 1)`).

Suggestions, in case they are useful:

1. Make `Is_Valid_UTF_8` visible to client proofs: an expression function in the spec, or at least a postcondition
   that characterizes it. Two cheap steps would already help a lot: `Post => (if Is_ASCII (S) then
   Is_Valid_UTF_8'Result)`, which makes every ASCII literal provable at the client, and a lemma for prefix/rest
   (`Is_Valid_UTF_8 (S) = (S'Length = 0 or else (Valid_At (S, 0) and then Is_Valid_UTF_8 (rest)))`).
2. Add a `Lemma_Concat` (two valid strings give a valid concatenation, and the model is the concatenation of the
   models). Only the one-scalar `Lemma_Append` exists today.
3. Add a replacing decoder, or at least a function giving the length of the maximal ill-formed subpart at an
   offset (Unicode 15, § 3.9, "U+FFFD Substitution of Maximal Subparts"). `Validate` gives the first error offset,
   but every CLI or terminal library needs the lossy, total decode too, and the subpart length is the subtle part.
4. A `Decode_One` that is total (it returns an error unit instead of requiring `Valid_At`) would make a lossy
   iterator straightforward to prove.
5. Accept a static Boolean in `SPARK_Mode`, or ship `On`/`Off` variants of the units, so the package builds with
   the released GNAT 16.1 without a patch.
6. Release it in an Alire `sparklib` version. Today a client has to vendor 18 files (4,162 lines) of the closure.

Thanks again: your question made us fix the API before 1.0 rather than after.

---

Sources for the human (not for posting):
- Client proof failure and SPARKlib proof summary: `/tmp/gnat16-check/sparkutf8/src/demo.ad[sb]`,
  `/tmp/gnat16-check/sparkutf8/obj/gnatprove/gnatprove.out` (Total 1059, Unproved 3; `Demo.Run` 2 of 4 proved;
  `To_Byte_Span` 34 of 35 proved), `/tmp/gnat16-check/scripts/p1.sh` (`--level=2 -j4`).
- The 2-line patch: `diff` of `/tmp/gnat16-check/sparkutf8/vendor/spark-strings-unicode-utf_8.ad[sb]` against the
  clone (`.ads:512`, `.adb:8`). GNAT 16.1.0 error text: `/tmp/gnat16-check/sparkutf8-compile.log`.
- GNAT 15.2: `/tmp/sparklib-utf8-check/build.log` (115 lines matching `error:`). The toolchain of that run is not
  recorded in the log; the brief states GNAT 15.2.
- `Is_Valid_UTF_8` completion in the body: `spark-strings-unicode-utf_8.adb:687-688` (`is (Valid_From (S, 0))`);
  its spec has only `Post => (if S'Length = 0 then Is_Valid_UTF_8'Result)` (`.ads:146-147`).
- Windows (not stated in the post): `WideCharToMultiByte` reference
  (https://learn.microsoft.com/en-us/windows/win32/api/stringapiset/nf-stringapiset-widechartomultibyte) and
  https://unicodebook.readthedocs.io/operating_systems.html (flags 0 on Vista or later: lone surrogates become
  U+FFFD). GNAT `rtinit.c` call: Fable research § 6.2 (web check); flags not verified. Not tested on a Windows host.
- Tool versions: Alire releases `gnat_native_16.1.0_9f74f58a` and `gnatprove_16.1.0_82528bef` (`~/.local/share/alire/`),
  selected by `/tmp/gnat16-check/scripts/sel.sh`. The GNAT 15.2 run's exact version is not recorded in its log.

## Open questions for the human

### Q-F1. Should the reply go out now, after the prototype, or in two parts?

- **Context.** Aclida's forum thread on ada-lang.io (topic 4999): ksson proposed the `UTF_8_String` model, which you
  adopted on 2026-12-01. This draft states two things not yet proved in Aclida itself:
  - Aclida's own expression-function predicate makes `Set ("abc")` provable. This is expected, not measured; only the
    SPARKlib-predicate failure is measured.
  - The Windows behaviour. The draft now states it only as untested and open, not as fact.
- **Options.**
  - (a) Post everything now, without the "[post 2]" sentence. ksson gets early feedback, but the thread never
    hears whether Aclida's own predicate works.
  - (b) Post everything after the phase-2 prototype (lot U0) has measured the literal proofs, about a week later.
    The SPARKlib suggestions wait for no reason.
  - (c) **Split.** Post 1 now: the design decision, the break points and the measured SPARKlib results with tool
    versions and proof level. Post 2 after U0: the measured result of Aclida's own predicate on client literals. It
    costs one extra short post.
- **Recommendation:** (c). The SPARKlib findings are measured and independent of Aclida's prototype; the
  literal-proof claim is not measured yet.
- **Without an answer:** nothing is posted. Agents never post.
