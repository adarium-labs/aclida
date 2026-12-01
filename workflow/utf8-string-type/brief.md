# Lot `utf8-string-type` — one UTF-8 string type instead of the 5 anystrings backends (before 1.0.0)

Parent: the session that wrote this brief (human decisions 2026-12-01). Lot orchestrator: one Opus agent, skill
`orchestration-discipline`. URGENT: goes before every other code lot except `gnat16-toolchain` (prerequisite for the
code phases). Human gates go through the parent (self-contained questions, French).

## Human decisions (2026-12-01) — do not reopen
- D1. Aclida drops the build-time anystrings backends (standard, uxstring, vss, wide_string, wide_wide_string) and uses
  ONE representation before 1.0.0, so the 1.0.0 API is stable. Encoding: UTF-8.
- D2. Public API model proposed by ksson (forum, below): `UTF_8_String` (a `String` subtype with a validity
  Dynamic_Predicate) for parameters AND getter results; the storage model is NOT part of the interface (owned,
  allocated internally; Unbounded_String or other private representation).
- D3. Invalid UTF-8 in argv: BOTH (a) the text getter returns `UTF_8_String` with the current U+FFFD replacement
  (one U+FFFD per maximal ill-formed subpart), AND (b) a new getter returns the exact native bytes (paths etc., like
  clap's OsStr / `get_raw`).
- D4. Toolchain moves to GNAT 16.1.0 / GNATprove 16.1.0 / sparklib 16.1.0 (lot `gnat16-toolchain`).
- Breaking API is allowed (pre-1.0); CONOPS/HLR/LLR may be changed, each change traced with meta.decision.

## Inputs (read them; do not redo the research)
- Reports (outside git): existing/frameworks-analysis/string-strategy/fable-research.md (languages, CLI frameworks,
  Ada/SPARK storage options, anystrings internals) and astra-analysis.md (Codex Astra: migration size, borrowing vs
  owning in libs/cli, timing).
- Prior decisions to supersede: docs/adr/0006-generic-string-abstraction.md, docs/adr/0018-string-type-for-user-
  value-getters.md; related ADR-0019 (Text_IO abstraction), ADR-0044 (root ownership arena, KI-051);
  study docs/plans/studies/etude-string-abstraction-input-adr.md (2026-11-27, recommended keeping anystrings — now
  overruled by D1); docs/plans/2026-11-22-road-to-1.0.0.md (:30-31 reserve; 1.0.0 criterion naming vss/wws proof
  runs); conops.md:153,189-191 (identical behaviour on every backend).
- Measured facts: ~9,800 `String_Type` refs under libs/, 69–75 of 103 libs/cli specs expose it publicly, ~1,510
  `To_String_Type` calls in libs, 728 literal wraps in examples; only `standard` has SPARK-On anystrings bodies;
  cli unproved baseline 112 on standard; non-standard backends: vss 885 legality errors, uxstring unprovable.
- SPARKlib `SPARK.Strings.Unicode.UTF_8` (AdaCore SPARKlib commit 82358bd0, src/full/spark-strings-unicode-utf_8.ad[sb],
  Apache-2.0 WITH LLVM-exception; clone in /tmp/sparklib-utf8-check/sparklib, closure 18 files/4162 lines):
  validation with error offset, Decode_One/Encode_One, Code_Point_Length, Byte_Span/Slice, cursors, ghost model,
  Lemma_Append. Not in any Alire sparklib release yet. On GNAT 16: 2 errors only, `SPARK_Mode (SPARKlib_Config.
  Body_Mode)` (.ads:512, .adb:8) → patched to `On`, then 1059 checks, 1 unproved (To_Byte_Span post, timeout).
  BUT a client `Set ("abc")` with `subtype UTF_8_String is String with Dynamic_Predicate => SPARK.Strings.Unicode.
  UTF_8.Is_Valid_UTF_8 (UTF_8_String)` is NOT provable (Is_Valid_UTF_8 is not an expression function). Hence:
  Aclida's own public `UTF_8_String` predicate must be an expression function (client literals provable), with
  the same semantics as SPARKlib's, plus a lemma linking the two so SPARKlib's operations can be used internally.
  (Logs: /tmp/gnat16-check/sparkutf8/.) ksson invited improvement suggestions for that package — collect them.

## Forum feedback (ada-lang.io topic 4999, user ksson)
Post #3: "I think utf-8 has 'won' and it is a good choice as the internal format … Storage is different … Does your
cli library need to allocate new strings? If not, you could push the problem to the user."
Post #6: "a subtype predicate would express what you want … `subtype UTF_8_String is String with Dynamic_Predicate
=> SPARK.Strings.Unicode.UTF_8.Is_Valid_UTF_8 (UTF_8_String);` … There is no problem with your library allocating
memory … But does the chosen storage model have to be part of the interface? … how much of your interface could be
rewritten by using the above UTF_8_String type instead of an owning type such as VSS? e.g.
`procedure Set_Long_Description (Cmd : in out Command; Long_Description : UTF_8_String);`
`function Get_Value (Arg : Argument_Access) return UTF_8_String;` … You can still allocate internally … or even use
VSS or other string types internally. Where does the above model break down?"
Known break points to address in the design: invalid argv (D3), predicate lost once stored (need a type invariant or
proved-valid internal representation), client proof of literal arguments, String bounds not starting at 1,
`&` overflow preconditions, Windows argv (UTF-16 command line, unpaired surrogates), terminal width (umwi).

## Phases
1. Study + ADR (may start NOW, docs only, in parallel with `gnat16-toolchain`): new ADR superseding 0006/0018
   (UTF_8_String contract, internal storage + invariant, D3 raw-bytes getter design and name surveyed in
   existing/frameworks (clap get_raw/OsStr, click surrogateescape…), interop adapters for anystrings/VSS/UXStrings as
   optional crate or child packages, SPARKlib UTF_8 adoption path: path pin vs vendored copy + Body_Mode patch,
   predicate-equivalence lemma), requirement changes (CONOPS backend clause, HLR/LLR on ingress), CI/gate changes
   (remove backend matrix), 1.0.0 criterion change in the plan, and a MIGRATION PLAN in sized sub-lots ordered to
   minimise re-proof, with its interaction with: KI-051 K3–K8 (ADR-0044 arena could store UTF-8 bytes directly),
   T3-13, 2b library split (aclida_text width), KI-045, the frozen anystring pin-bump lot (likely obsolete — say so)
   and frozen lot 3b (rebase). Also a draft forum answer to ksson (where the model breaks down, the GNAT-15/16 and
   expression-function findings) — never post it; the parent shows it to the human.
   Human gate: ADR + migration plan.
2. Prototype (after `gnat16-toolchain` is merged): UTF_8_String package (libs/common or a new small crate — decide in
   the ADR), `Set_Long_Description` and `Get_Value` migrated end to end, raw-bytes getter, proved on GNAT 16 incl. a
   client literal call; tests.
3. Migration sub-lots per the accepted plan, each with fresh Terra review and full closing gate.

## Roles
Study/ADR author: an Opus agent (architecture-grade; profile `architecte` for the hard calls) or Sonnet; reviewer
Codex GPT-5.6 Terra fresh each round; coders Haiku 5.5; runners Haiku. Before asking the human: survey
existing/frameworks, then a Codex Astra (gpt-6.2-astra, high) second opinion.
