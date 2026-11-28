# Study: is the `anystrings` build-time string abstraction worth its cost?

**Date:** 2026-11-28. **Status:** draft for the human decision (no code changed).
**Question (human, 2026-11-28):** `anystrings` lets a build pick any string type. It adds
complexity, and the default backend is `Unbounded_String`. Would it be better to commit to
`Wide_Wide_String` and manage code points, lengths and encodings in Aclida itself?

Every claim below carries a source (file:line or commit). "Not verified" marks what I did
not measure or did not find. Nothing here was re-run for this study: the numbers are the
ones recorded by earlier lots.

## 1. What exists today

- **Decision.** ADR-0006 (`docs/adr/0006-generic-string-abstraction.md`, 2025-12-24, amended
  2026-10-06): Aclida units name `String_Types.String_Type`; the backend is a build switch
  `STRING_TYPE`. Options considered: hard-code `Standard.String`, `Unbounded_String`
  everywhere, generic signature package (earlier choice, never built), tagged hierarchy,
  build-time interface crate (chosen).
- **Five bundled backends plus `custom`.** `standard` (the default) is
  `Ada.Strings.Unbounded.Unbounded_String`; `wide_string`, `wide_wide_string`, `uxstring`
  (`UXStrings`) and `vss` (`VSS.Strings.Virtual_String`). Source: ADR-0006 table;
  `anystring/README.md`.
- **The units differ per backend** (`anystring/docs/text-model.md` § 2): `Length` counts UTF-8
  *bytes* on `standard`, `Wide_Character` units on `wide_string` (no surrogate pairs; UTF-8
  above U+FFFF fails to decode), code points on `wide_wide_string`, `uxstring`, `vss`.
  So "portable" code cannot index by position without a conversion. KI-046 answered with
  `Code_Point_Length` and "code points everywhere a user sees a length" (known-issues.md
  KI-046, Decisions).
- **Size of the abstraction:** about 22,800 lines of Ada in `anystring/src` (`find … | wc -l`,
  2026-11-28), a separate repo with its own proof campaign and CI.
- **Proof status per backend** (human design decisions recorded in memory note
  `anystrings-length-postconditions`, 2026-11-09; `anystring/docs/proof-boundaries.md`): the
  facade is SPARK On on every backend; `standard` bodies are proved from `a-strunb`; the
  `wide_string`, `wide_wide_string`, `uxstring` and `vss` bodies are SPARK Off, trusted, and
  checked at run time by `-gnata` tests. *Not re-verified for this study.*

## 2. Evidence: what the abstraction has cost

### 2.1 Portability bugs the default backend hid
`.opencode/ada-lessons-learned.md` records about ten backend-specific traps (lines 20-94):
`Character'Val` vs `Wide_Character`, `&` ambiguity when `String_Type` coincides with
`Unbounded_String`, string-literal ambiguity under `uxstring`, lossy `To_Latin_1` (every
code point above U+00FF becomes `?`), `Element` returning a UTF-8 *byte* on `standard`.
ADR-0018 records a silent data-loss bug of the same family (14 getters returned `String`
and replaced non-Latin-1 code points by `?`). The project rule that follows
(CLAUDE.md, "Validation tiers") is to build string-touching changes on `standard`,
`uxstring` and a wide backend, and all five at session close. STATUS.md (2026-11-27): 2,892
AUnit tests run on each of five backends.

### 2.2 `vss`: stack and size
- **KI-037** (`docs/known-issues.md:333`). Under `vss`, `String_Type` is the controlled
  `VSS.Strings.Virtual_String`. `Command_Registry` (256 commands x 100 `Option_Def`) was about
  **8.9 MB** and `showcase_app --help` died with `STORAGE_ERROR: stack overflow` on the 8 MiB
  macOS main stack. Adding one `String_Type` to `Option_Def` had moved two frames from 6.7 MB to
  8.9 MB. The help path frame went from 9,108,448 B to 38,576 B (236x) after an internal
  copy-out seam; the public `Get_Registry` was removed (ADR-0043). Residual: never-called
  `Indefinite_Holders` instances of 9.1 MB remain in the unit (known-issues.md:429-445).
- **KI-040** (known-issues.md:~655-690): `Help_Section` is 754,624 B on `standard` and
  **1,936,448 B** on `vss`; `Definition_List` 47,112 B vs 120,840 B. Recorded, not changed.
- **Cubic scan** (lessons line 213-216, commit `354da570`): under `vss` each `Element`
  converts the whole `Virtual_String`, so a loop invariant evaluated by `-gnata` made a scan
  cubic; a 4,096-character option name left the test binary at 100 % CPU for minutes.
- KI-046 study (`workflow/ki-046/study.md:12`): `Split_By_Char` was quadratic on `vss`.
- KI-001: a GNAT 16.1 internal compiler error under `vss` (known-issues.md:32), worked around.

### 2.3 `uxstring`: time and memory
- **KI-046** (known-issues.md:925). On `uxstring` with `UXS1`, a long delimited value was
  quadratic: **61 s** for 2,000 fields and **93 s** for one 131,000-character argument, against
  0.34 s and 0.21 s on `standard`. Root cause: anystring pinned `UXS1`, where reaching a code
  point walks from the start. Fix: anystring moved to `UXS5` (code-point array) plus an
  Aclida conversion seam; now flat (0.03-0.06 s).
- **Memory price accepted by decision Q14** (known-issues.md:1031-1045): peak RSS for the
  131,000-character value is `uxstring` 20.6 MiB vs `standard` 15.0 MiB and
  `wide_wide_string` 15.0 MiB. The increment over each baseline is +7.3 MiB on `uxstring`,
  about fourteen copies of the 0.5 MiB code-point array; "the peak is not decomposed
  further". `UXS5` stores 4 bytes per code point.
- This is the only memory-growth record I found for a backend. **I found no record of a
  backend filling the machine's RAM.** The one OOM in the notes (2026-11-04, memory note
  `linux-server-env`) was a cgroup kill when `ci-local-fast` ran beside two agents' builds;
  it is not tied to a string backend. If you remember a RAM incident, its source is not in
  the repo, git history or the notes I read (not checked: claude-mem observations).

### 2.4 Proof
- KI-039 (known-issues.md:575-600): `vss_text` (a third-party crate pulled in by anystrings
  whatever the backend) fails SPARK checking on `Magic_String_Base'Class`, and gnat2why
  overflows an 8 MB stack on its UCD tables. `libs/cli` is at **127 unproved checks**
  (STATUS.md, 2026-11-27).
- Lessons (line 210): under `uxstring` `String_Type` is a private wrapper, and SPARK rejects it
  as an actual for an `Extensions_Visible` formal; pass local copies. anystring 914f551
  also made `String_Type` private on `wide_wide_string`.
- Release target (CLAUDE.md, memory `release-target-1-0-0`): 1.0.0 ships when `libs/cli` is
  formally proved, so proof cost weighs more than for most libraries.

### 2.5 Encoding at the boundary
Wide backends wrote Latin-1 or brackets to the terminal until anystring `d9781e6`
(known-issues.md:300-331); `uxstring` `Get_Line` raised on invalid UTF-8. All fixed in
anystrings, with the regression suite `Text_IO_Test`. Each backend multiplies the surface
for this class of bug.

## 3. Evidence: what the abstraction buys

- A library consumer keeps its own string type (README of anystring: codebases split between
  `Unbounded_String`, `UXString`, wide strings, VSS). **Not verified:** whether any real
  user needs a backend other than the default; the project has no external users yet
  (AGENTS.md, "Pre-release").
- Aclida's own code never names a concrete type, so it could change policy later in one
  place. Counter-point: the seam leaks (`Code_Point_Length`, `Conversion_Boundary`, per-backend
  `Display_Width` caveats).
- U+FFFD ingress and the scalar-only invariant are now uniform (aclida pins `7364880a`,
  `914f551`), which is a gain a hand-rolled single type would also need to build.

## 4. Options

| | A. Keep as is (5 backends) | B. Keep the facade, bundle fewer backends | C. One concrete type in Aclida (`Wide_Wide_String` / code points) | D. One type, thin edge adapter |
|---|---|---|---|---|
| Proof | Facade proved; 4 backends trusted | Fewer trusted bodies | One representation to prove, in Aclida's own contracts | As C, adapter outside SPARK |
| Test matrix | x5 (x6 with `custom`) | x2-3 | x1 | x1 + adapter tests |
| Stack size (`vss` 8.9 MB registry) | Present while `vss` ships | Gone if `vss` dropped | Fixed-size `Wide_Wide_Character` arrays or heap, chosen by us | Same as C |
| Time pitfalls (quadratic `Element`) | Present on `vss`, was on `uxstring` | Reduced | None by construction (array indexing) | Same as C |
| Memory | 4 B/code point on `uxstring`, `wide_wide_string` | Same | 4 B/code point, always | Same as C |
| User choice of string type | Full | Partial | None; convert at the API edge | Edge conversion |
| Work | None | Small (drop backends in anystring, keep the pins) | Large: every `String_Type` use in 63 specs and the tests; ADR-0006, ADR-0018 rewritten | Medium-large |
| Risk | Continued cost, known | Low | Re-doing UTF-8 decode, case mapping (UCD), width, grapheme logic that anystring and `umwi` already implement and prove | Same, narrower |

Observations that bear on the choice:
1. `wide_wide_string` already behaves like option C on the measured cases: 15.0 MiB RSS, 0.010 s
   on the 131,000-character value, same as `standard` (known-issues.md:1007-1017). Option C
   does not look slower or bigger than what the default gives today.
2. The 4 B/code point cost of C is what `uxstring` already pays and the project accepted.
3. Dropping `vss` (B) removes KI-037/KI-040-type size pressure and the cubic-scan trap, the
   third-party `vss_text` SPARK failure, and a compiler-bug surface (KI-001), without
   touching the others.
4. Unicode algorithms (case mapping from UCD 15.1.0, display width, graphemes) live in
   anystring and `umwi`; C would have to keep depending on them, so the dependency on
   anystring does not disappear, it only gets thinner.

## 5. Not verified (to measure before deciding)

1. How many Aclida call sites depend on backend-specific behaviour (count the uses of
   `Element`, `Slice`, `To_Latin_1`, `As_UTF_8` in `libs/*/src`): this sizes option C/D.
2. Stack and heap size of `Command_Registry` and `Help_Section` on `wide_wide_string` and
   `uxstring` (only `standard` and `vss` figures are recorded).
3. Whether `wide_wide_string` proves better than `standard` in practice: the proof of the
   facade does not change, but a concrete array type may remove the need for the private
   wrapper restrictions (lessons line 210).
4. The "fills the RAM" memory: not found in the sources listed above; search claude-mem
   observations, or give the date.
5. Real demand for non-default backends: ask the forum readers (this is the question
   proposed for the announcement).

## 5b. Measurement 5.1 (2026-11-28, grep counts, upper bounds)

Textual occurrences in `libs/<crate>/src` (`grep -o`, so `Length (` also counts non-string
lengths; treat as upper bounds, not call-site counts):

| Crate | Files | Files naming `String_Types` | `Element (` | `Slice (` | `To_Latin_1` | `To_UTF_8`/`As_UTF_8` | `To_/From_Wide_Wide_String` | `Length (` |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| cli | 178 | 68 | 445 | 67 | 7 | 21 | 57 | 914 |
| common | 10 | 3 | 2 | 0 | 0 | 3 | 0 | 1 |
| style | 2 | 2 | 0 | 0 | 3 | 2 | 0 | 2 |
| reflow | 2 | 1 | 0 | 0 | 10 | 1 | 0 | 0 |
| aclida_terminal | 4 | 3 | 7 | 3 | 0 | 4 | 0 | 12 |
| docgen | 37 | 4 | 46 | 0 | 0 | 8 | 0 | 127 |

Reading: the abstraction is wide (68 `cli` files name `String_Types`, about 445 `Element (`
and 67 `Slice (` occurrences), so option C/D is a large refactor, as expected. The
conversion-boundary calls that actually carry backend differences are few (57
wide-wide conversions, 21 UTF-8, 7 Latin-1 in `cli`), which suggests that most call sites
do not depend on the backend and that a change of representation could stay mostly
mechanical behind `String_Types` itself. Not checked: how many of the 445 `Element` uses
loop over a string (the cost pattern of KI-046).

Measurements 5.2 (stack and heap sizes of `Command_Registry` and `Help_Section` on
`wide_wide_string` and `uxstring`) and 5.3 are not done: they need builds on each backend,
which lean-ctx blocks for agents (memory note `anystrings-length-postconditions`); the
orchestrator or the human runs them.

## 6. Recommendation (tentative, for the human)

Do not rewrite now. Take two low-cost steps, in this order:
1. Run the three measurements 5.1-5.3. They decide between B and C/D.
2. Prefer **B** unless the counts of 5.1 are small: keep the `String_Types` facade and the
   default, and make `wide_wide_string` the documented reference backend. Mark `vss` and
   `custom` as best-effort until a user asks for them, and drop `vss` from the release gate
   if it keeps costing a lot. Decide C only if 5.1 shows that few call sites need the
   abstraction.
Reason: 1.0.0 is gated on proof, and every trusted backend body, the `vss_text` closure and
the five-backend gate add cost without a known user. The measured evidence does not show
`wide_wide_string` as worse than the others.

## 7. Human decisions needed
- Is a documented, tested set of backends smaller than five acceptable for 1.0.0?
- If yes: which to keep (`standard`, `wide_wide_string`, `uxstring`?), and is `vss` dropped
  from the gate or from the crate?
- Is option C/D to be studied in depth (a lot), or is B enough for 1.0.0?
