# Track 3 — SPARK prep (S2): ordered work, measured cost

Status: plan, 2026-10-31. Basis: `docs/plans/2026-10-05-pre-release-verification.md`
§ Track 3, the Track 2 handoff queue (`workflow/track2-review-campaign/TRACK2-FINAL-report.md`
§ 7), ADR-0003 (verification ladder) and the proof baseline measured by
`workflow/track3-proof-cache/prover-order.md`.

Every figure below is a count or a time that one of the commands shown produced.
Nothing here is an estimate of work undone; where a number cannot be measured
yet (a fix that does not exist), the item says so.

## 1. Where the proof stands

`libs/cli` does not pass SPARK. The baseline
(`tools/proof_baseline/cli.txt`, 3314 findings) decomposes as:

| Class | Count | Source |
|---|---|---|
| SPARK legality / flow **errors** | 3 150 | `tools/proof_baseline/cli.txt`, lines with `\|error\|error\|` |
| unproved **checks** in `libs/cli` | 164 | same file, lines with `\|check\|` |

The other six crates are green: `reflow`, `layout`, `aclida_terminal` and
`docgen` have an empty baseline; `common` and `style` share 69 diagnostics
(§ 3).

```bash
grep -c '|error|error|' tools/proof_baseline/cli.txt     # 3150
grep -c '|check|'       tools/proof_baseline/cli.txt     # 164
```

### The 3 150 errors fall into 5 message families

Classified by normalised message family (the baseline strips positions, so a
family is a pattern). A family is what the message looks like, not why it was
reported — B and C in particular span several situations, partitioned below:

| # | Family | Count | What the family is |
|---|---|---|---|
| A | `... is not allowed in SPARK (due to record component type whose primitive equality is not in SPARK)` | **1 047** | types with **access-to-subprogram components** stored in records: `Handler_Procedure`, `Middleware_Procedure`, `Next_Procedure` (`aclida-cli-execution.ads:47,65,67`), `Legacy_Pre_Run_Hook`, `Legacy_Post_Run_Hook`, the hook procedure (`aclida-cli-hooks.ads:191,192,233`), `Predicate_Function` (`aclida-cli-prerequisites.ads:57`). Such a type has no primitive equality, so every record that *contains* one — `Command`, `Execution_Context`, `Execution_Engine`, `Hook_Entry`, `Middleware_Entry`, `Command_Registry`, … — is rejected, and so is every subtype/aggregate of them. |
| B | `violation of aspect SPARK_Mode at line N` | **1 201** | an entity in a unit that declares `SPARK_Mode` is itself not SPARK; several situations, see below |
| C | `instantiation error at spark-containers-…` | **618** | a container/generic instance whose element type or generic body is not SPARK; several situations, see below |
| D | limited-view messages (`limited view ... is not yet supported`, `consider restructuring code to avoid "limited with"`) | **28** | `aclida-cli-prerequisites.ads` and `aclida-cli-help-renderer.ads` use `limited with` for mutual recursion. |
| E | everything else | **256** | smaller families, listed below. |

```bash
awk -F'|' '$3=="error" && $5 ~ /primitive equality is not in SPARK/' tools/proof_baseline/cli.txt | wc -l  # 1047
awk -F'|' '$3=="error" && $5 ~ /violation of aspect SPARK_Mode/'       tools/proof_baseline/cli.txt | wc -l  # 1201
awk -F'|' '$3=="error" && $5 ~ /^instantiation error/'                 tools/proof_baseline/cli.txt | wc -l  #  618
awk -F'|' '$3=="error" && $5 ~ /limited view|restructuring code/'      tools/proof_baseline/cli.txt | wc -l  #   28
# 3150 - (1047+1201+618+28) = 256
```

### B and C: which diagnostics are associated with which type

B and C are symptom families: one message covers several situations. Each
diagnostic is assigned the most specific **association** tier its data matches.
This is co-occurrence, **not causation** — T3-3a below is how causality gets
measured.

| Tier (most specific first) | Evidence |
|---|---|
| `constrained_generic` | the instantiation target is named in the message and is a constrained-type generic |
| `x3_seam` | the unit is a parsing seam (`Parsing.Lexer`, `Parsing.Parser`), which keeps exception handlers until X3 lands |
| `assoc_carrier` | the unit's own text names a carrier access-to-subprogram type (`type T is access procedure/function` in `libs/cli/src`) |
| `assoc_rejected_type` | the unit's own text names a type the run reports as illegal for a carrier field (set read from the capture, not inferred from Ada) |
| `unresolved` | the only link is a one-hop `with` edge, or nothing matched — reported apart, because a `with` edge is not evidence |

```bash
tools/prove.sh cli -- -k > /tmp/cli-cap.txt
tools/ci/partition_cli_errors.py /tmp/cli-cap.txt .
```

Result (the script fails only if a diagnostic matches **no** tier; the
partitions below sum exactly to 1 201 and 618):

| Family | `assoc_carrier` | `assoc_rejected_type` | `x3_seam` | `constrained_generic` | `unresolved` | Total |
|---|---|---|---|---|---|---|
| B | 667 | 530 | **4** | — | — | **1 201** |
| C | 498 | 114 | — | 4 | 2 | **618** |

**Up to 2 856 of the 3 150 errors (91 %) are associated with the carrier
types**: 1 047 direct, 1 197 of B (`assoc_carrier` + `assoc_rejected_type`) and
612 of C (`assoc_carrier` + `assoc_rejected_type`). The 2 `unresolved` C
entries are not counted, and the 4 `constrained_generic` belong to the
constrained-type generics instead.

That is an **upper bound on what touching a carrier could affect — not a
prediction of what a fix removes.** The tier records that a unit names a type,
not that the diagnostic disappears when the type becomes legal. T3-3a measures
the real FIXED set before any of that number is used for planning.

### Are the 164 unproved checks reachable now?

Yes — they do not wait for legality. They come from units that **already
pass** legality today (`aclida-cli-help.adb` 49,
`distance-textual-damerau_levenshtein.adb` 37, `spark-containers-parameter_checks.ads`
15, `aclida-cli-completion-shells-*` 23, `aclida-cli-arity.adb` 8,
`aclida-results.adb` 6, `aclida-cli-help.ads` 6, `aclida-cli-value_providers`
8, `aclida-cli-suggestions.adb` 4, `aclida-cli-parsing-ast.adb` 3). They are
provable *now*, by the same per-unit workflow as `common` (§ 4), and doing so
shrinks the baseline before the legality work starts — a smaller moving target
for every later `prove-diff`.

```bash
awk -F'|' '$3=="check"{print $2}' tools/proof_baseline/cli.txt | sort | uniq -c | sort -rn
```

### The CLI flow-only cost

`tools/prove.sh cli -- -k --mode=flow` (no provers): **6 s warm**. That is the
unit of iteration for everything in § 5's legality items — 6 s to learn whether
a contract or a `SPARK_Mode` change moved the error set.

## 2. Measured costs (this machine, 18 cores)

| Operation | Time | Source |
|---|---|---|
| `prove` whole workspace, warm | 37-39 s | `workflow/track3-proof-cache/measurements.md` § b |
| `prove` whole workspace, cold | 190-215 s | same, § a |
| `prove-unit` a `common` unit, warm | 4-5 s | same, § c-d |
| `prove-unit` a `cli` unit, warm | 26 s | measured for this plan (§ 6) |
| `prove cli --mode=flow`, warm | 6 s | § 1 |
| `prove common` cold / warm | 28 s / 3 s | `prover-order.md` § 5 (applied config) |
| CLI AUnit suite, run | 10 s (2 278 tests, 0 failures) | § 6 |
| `libs/cli/tests` rebuild after an Ada change | 39 s cold, 2 s no-op | § 6 |
| Library rebuild (`libs/cli`), incremental | a few seconds | `alr build` |

A fix-prove iteration on a `common` unit therefore costs about **9 s** (edit,
`prove-unit`, read the diff); on a `cli` legality fix, about **35 s** (26 s
unit prove + 6 s flow + the edit). A full gate (`prove` + `prove-diff` +
`tests`) costs about **90 s** warm. Nothing in § 5 needs a cold run except a
baseline refresh.

## 3. Unproved checks: `common` and `style`

Both baselines hold the same 69 diagnostics, because `aclida_style.gpr`
compiles `../common/src` as its own sources — **one work item fixes both**.

| Family | Count | Likely cause |
|---|---|---|
| `precondition might fail` (incl. the 12 through `aclida-results.adb` instantiations) | **44** | a precondition the caller cannot see: stating the bound on the conversion entry points discharges the caller's obligation |
| `implicit aspect Always_Terminates ... loop might be nonterminating` | **10** | **missing loop variant** on `As_Fraction` and the `Round_Rational` loops |
| `float overflow check might fail` | **9** | a real numeric-robustness question (`Round_Rational`, 3 instantiations × 3 sites): needs a bound or a loop invariant |
| `overflow check might fail, cannot prove upper bound for Count + 1` | **3** | loop invariant on `Count` |
| `assertion might fail` | **3** | an assertion without a supporting invariant |

```bash
awk -F'|' '$3=="check"{print $2}' tools/proof_baseline/common.txt | sort | uniq -c   # per unit
python3 - <<'EOF'   # the table above, by family
import re, collections
rows = [l.split("|") for l in open("tools/proof_baseline/common.txt")
        if not l.startswith("#") and l.strip()]
c = collections.Counter()
for r in rows:
    msg = re.sub(r" \[.*", "", r[4].strip())
    if msg.startswith("precondition might fail"): c["precondition"] += 1
    elif "float overflow" in msg: c["float overflow"] += 1
    elif "cannot prove upper bound for Count" in msg: c["count+1 overflow"] += 1
    elif "Always_Terminates" in msg: c["always_terminates"] += 1
    elif msg.startswith("assertion might fail"): c["assertion"] += 1
    else: c["other: " + msg[:40]] += 1
print(sum(c.values()), c.most_common())
EOF
```

The split that matters for the plan: **44 of 69** are "the caller cannot see the
bound" (a contract fixes them); **25** are genuine numeric or termination
obligations on `Round_Rational` and `As_Fraction` (a loop invariant or a variant
fixes them). The framework must be AoRTE on caller data, so none of the 29 may
be discharged with `pragma Assume` (Track 3 hygiene rule, § 5).

## 4. How S2 packets use the tooling

| Moment | Command | Why |
|---|---|---|
| while iterating | `gmake prove-unit UNIT=<file>` (4-5 s common, 26 s cli) | one unit, cache-warm |
| after an edit set | `gmake prove-changed` | only what moved, by `git diff` |
| before believing a fix | `gmake prove` then `gmake prove-diff` | NEW fails, FIXED informs |
| a legality fix that should clear N errors | `prove cli -- -k --mode=flow`, then `prove-diff cli` | 6 s; the FIXED list is the acceptance evidence |
| the gate for an item | `gmake prove-diff` (all crates) | must show the item's FIXED set and **0 NEW** |
| recording an improvement | `gmake prove-baseline-update` | **only** when the diff is FIXED-only; a NEW line means stop |
| CI | `act` first, push rarely | one push per accepted packet; the `prove-flow` job fails on any NEW pair |

The baseline is a **multiset**: a second copy of a known diagnostic is a NEW
finding, so a fix that trades one error for another is visible even when the
count is unchanged.

## 5. Ordered work list for S2

Order: dependencies first (an item that unblocks others comes before a cheaper
one), then most diagnostics touched per unit of effort — a count of
*associations* until T3-3a replaces it with a measured FIXED set. Effort classes: **S** ≤ 1
day, **M** 1-3 days, **L** > 3 days (one engineer, with the tooling above).

Which diagnostics are *associated* with which type (association, not
causation — T3-3a measures the causal part):

```mermaid
graph LR
  B["B: 1201 SPARK_Mode<br/>violations"] --> BA["1197 associated with<br/>carrier types"]
  B --> BX["4 associated with<br/>the parsing seam"]
  C["C: 618 instantiation<br/>errors"] --> CA["612 associated with<br/>carrier types"]
  C --> CC["4 constrained-generic<br/>2 unresolved"]
  A["A: 1047 direct errors"] --> AC["2856 associated<br/>(upper bound, not causal)"]
  BA --> AC
  CA --> AC
  BX --> X3N["T3-2 X3"]
```

Work order:

```mermaid
graph LR
  T3-1["T3-1 unproved checks:<br/>cli, provable today"]
  T3-1 --> T3-4["T3-4 widen scope:<br/>re-baseline"]
  T3-2["T3-2 X3 exception<br/>channel (option 2)"] --> T3-3["T3-3 legality:<br/>carrier types"]
  T3-3a["T3-3a causal spike:<br/>measure one FIXED set"] --> T3-3
  T3-3 --> T3-5["T3-5 legality D:<br/>limited view"]
  T3-3 --> T3-7["T3-7 FG-3 N6 Pre"]
  T3-3 --> T3-8["T3-8 FG-1 accessors<br/>+ non-copying Get_Registry"]
  T3-2 --> T3-6["T3-6 legality E:<br/>remainder"]
  T3-3 --> T3-6
  T3-5 --> T3-6
  T3-1 --> T3-9["T3-9 common/style<br/>unproved checks"]
  T3-6 --> T3-10["T3-10 Root_Command.Internal"]
```

### T3-1 — Prove the 164 cli checks that are already reachable

- **Goal**: shrink the baseline before touching legality; prove that the
  164 checks come from units whose legality already passes.
- **Units** (all 164, from the baseline):

  | Unit | Checks | Ours? |
  |---|---|---|
  | `aclida-cli-help.adb` | 49 | yes |
  | `distance-textual-damerau_levenshtein.adb` / `.ads` | 37 + 1 | **no** — vendored `distance` crate |
  | `spark-containers-parameter_checks.ads` | 15 | **no** — sparklib instantiation artifacts |
  | `aclida-cli-completion-shells-backend.adb` / `.ads` | 12 + 4 | yes |
  | `aclida-cli-completion-shells-registry.adb` | 11 | yes |
  | `aclida-cli-arity.adb` | 8 | yes |
  | `aclida-cli-help.ads` | 6 | yes |
  | `aclida-results.adb` | 6 | yes (in `common`) |
  | `aclida-cli-value_providers.ads` / `.adb` | 4 + 4 | yes |
  | `aclida-cli-suggestions.adb` | 4 | yes |
  | `aclida-cli-parsing-ast.adb` | 3 | yes |

  **53 are not ours** (38 `distance`, 15 sparklib) and cannot be fixed in this
  repository; 111 are. That is the first decision this item needs.
- **Root cause**: mixed; the majority (52 `precondition might fail`, 15
  `discriminant`, 8 `array index`) are contract gaps on callers.
- **Acceptance**: `prove-diff cli` shows the item's FIXED count and 0 NEW;
  `gmake prove` green for the touched units; CLI suite 2 278/2 278;
  `-gnatwe` clean. Coverage ratchet only if Ada bodies change.
- **Cost**: **M**. ~35 s per iteration × an estimated 20-40 iterations across
  11 units, plus the vendored-crate decision. The vendored-crate decision is
  the risk: proving a dependency is out of scope by the current rule
  (`--no-subprojects`), so the honest options are to exclude the 53 from the
  baseline with a documented rationale, or to promote `distance` to a proved
  crate of its own.
- **Risk**: the 53 vendored/sparklib checks cannot be fixed here; they must be
  excluded from the baseline with a reason, or the baseline stays non-empty by
  design. Excluding them is a baseline edit, so it needs the same review as a
  FIXED-only update.

### T3-2 — X3: exceptions out of the conversion path (option 2)

- Decision (2026-11-03): see ADR-0041 (option 1, result-returning conversion; supersedes the option-2 recommendation below).

- **Goal**: make the value-conversion error channel a value, so the parsing
  path can be SPARK. `workflow/ci-green-code-findings/x3-exception-error-channel.md`
  records the facts (68 call sites, ~60 `raise` sites, 8 catch boundaries) and
  recommends option 2: a pure `Check_Value (Arg, Value) return Conversion_Outcome`
  called first, with `Add_Value_From_String` keeping a precondition.
- **Units**: `aclida-cli-arguments.ads` (the primitive), the six
  `aclida-cli-types-constrained-*.adb` families, `aclida-cli-commands-root_command.adb`
  (the 8 boundaries).
- **Root cause**: CONOPS §7.1 forbids exceptions as control flow; ADR-0003
  cannot put a unit with exception handlers in SPARK.
- **Acceptance**: an ADR (option 2) is **required before coding** — this is a
  design decision, not a mechanical fix; then the units move to
  `SPARK_Mode => On`, `prove-diff cli` shows the FIXED set the ADR predicts and
  0 NEW, the CLI suite is green with the tests that expect `Constraint_Error`
  rewritten, and `-gnatwe` is clean.
- **Cost**: **L**. This is the largest single item: an ADR, a primitive change
  across 68 call sites, and test rewrites.
- **Risk**: highest of the list — it changes a public primitive. It is also the
  only item that unblocks the parsing path (C and E both sit behind it), which
  is why it comes second rather than later. **Human gate: the ADR.**

### T3-3a — Causal spike: measure what one carrier fix removes

- **Goal**: replace the association counts with a measured FIXED set. Nothing
  in § 1 claims a fix removes the diagnostics *associated* with a type; this
  item produces the evidence, before T3-3 is scoped from it.
- **Units**: none changed on the branch under work — a scratch branch off the
  current one.
- **Procedure**: make **one** carrier type SPARK-legal, or wrap its uses behind
  a legal boundary (the two candidate shapes are in T3-3). Keep it minimal and
  reversible; it does not have to be the design the crate will ship.
- **Acceptance** (all measured, none inferred):
  1. `tools/prove.sh cli -- -k --mode=flow > /tmp/admin-flow.txt`, twice (with
     and without the spike), and `tools/ci/partition_cli_errors.py` on both;
  2. `tools/prove_diff.sh cli` against the current baseline: the FIXED list is
     the measurement — its **size** and its **shape** (does it remove whole
     message families, or scattered entries?);
  3. the spike branch is discarded after the numbers are recorded here.
- **Cost**: **S** (hours). One carrier, one flow run (6 s warm per iteration),
  one partition run.
- **Risk**: the first carrier may be the easy one and overstate what the rest
  cost. Record which type was picked and why, so the extrapolation is honest —
  and if a second carrier is cheap, spike that too.
- **Outcome used by**: T3-3's scope and estimate (its acceptance becomes "the
  measured FIXED deltas"), and the ordering in § 7 if the ratio moves.

#### Measured (T3-3a), 2026-11-03

**Result: a valid, measured FIXED set — and it is not "the carriers", it is one
root.** Making the *predicate* carrier index-based removes **3 062 of 3 150**
errors (97 %); making `Handler_Procedure`, the most referenced carrier, index-based
removes only **299 (net 247)**, and nothing at all once the predicate is fixed.
The 2 856 association ceiling counted a cascade, not independent causes.

**Correction of the first write-up (`120136a`).** It reported a flow-phase
*abort* and discarded its 3 057 FIXED as an artifact. Both claims are wrong:

- `gnatprove: error during analysis of data and information flow` is printed by
  the **pristine** baseline too (`/tmp/t33a2-before.txt:3158`) and by every
  capture in which a unit has a SPARK legality error. It is the exit message of
  a run with errors, not an abort marker. Phase 3 completes (`Summary logged in …` is printed, and the
  flow summary tables below grow).
- The collapse is real. `Predicate_Function` is the component of
  `Prerequisite_Definition`, whose vector sits in `Command`, which sits in
  `Execution_Context`. Its access-type equality is the root of the
  "record component type whose primitive equality is not in SPARK" chain
  (family A), and every unit mentioning those types re-reports it (families B and
  C). The earlier spike did remove the root; it only looked broken because it
  declared its slot table as SPARK-On body state (`Require_Predicate with output
  global "Predicate_Count" ... [E0005]`, `/tmp/t33a-exp-c.txt`).
  The failed first attempt is otherwise as recorded: the opaque-private shape (a) as
  first written does not compile (`premature use of type with private component`
  at the `Prerequisite_Vectors` instantiation).

Verification that the freed units are analysed, not skipped
(`gnatprove.out` of each flow run, `grep "skipped for this unit"` and the summary
table):

| Run | units skipped "error during checking of SPARK_Mode" | flow Data Dependencies | Termination | Total checks |
|---|---:|---:|---:|---:|
| baseline `425cf64` | 15 | 137 | 473 | 1 259 |
| E2 (predicate) | 11 | 263 | 811 | 1 739 |
| E12 (predicate + handler) | 10 | 263 | 811 | 1 740 |

**Baseline** (unchanged code, base `425cf64`) — `tools/prove.sh cli -- -k --mode=flow`,
18 s wall (warm VC cache), 3 150 errors, 0 unproved; its normalised multiset equals
`tools/proof_baseline/cli.txt` (checked by the previous coder with
`tools/prove_findings.sh`). Families/tiers by `tools/ci/partition_cli_errors.py`:
A 1 047 direct; B 667 `assoc_carrier` / 530 `assoc_rejected_type` / 4 `x3_seam`;
C 498 / 114 / 4 `constrained_generic` / 2 `unresolved`; D 28; E 256.

**Design of the spikes (shape b, flow-analysable).** Two new package pairs per
carrier, all on the scratch branches only:

- `Aclida.CLI.Handler_Table` (spec `SPARK_Mode`, `Abstract_State => (Table)`,
  body `SPARK_Mode => Off`): `type Handler_Id is range 0 .. 1024`,
  `Invoke (Id, Context)` with `Global => (Input => Table)`. SPARK units
  (`Execution`) store and pass only `Handler_Id`; `Chain_State.Handler`,
  `Handler_Entry.Handler`, `Get_Handler`, `Run_Middleware_Stage` changed type.
- `Aclida.CLI.Handler_Registration` (whole package `SPARK_Mode => Off`): owns
  `Handler_Procedure` and the slot array of access values; `Register` (dedupes,
  returns the id) and `Call`. `Execution.Attach_Handler (…; Handler_Procedure)`
  survives as a `SPARK_Mode => Off` overload that registers then calls the
  index overload; `Root_Command` (no `SPARK_Mode`) only re-points its
  `Handler` parameters at `Handler_Registration.Handler_Procedure`.
- The predicate carrier got the same pair (`Predicate_Table`,
  `Predicate_Registration`); both use `limited with Aclida.CLI.Context` because
  `Prerequisites` cannot with `Context` without a cycle.

This avoids the earlier abort-looking failure (SPARK-On body state of an
access type). `Register` is an Off-package function that SPARK code never
calls, so no output global crosses into SPARK; `Invoke`'s `Global => Input`
is the only declared effect (soundness gap: a registered handler can mutate
anything its closure reaches, the contract says nothing — the same gap
`Execute_Command` already has).

| Run | Branch / SHA | Change | findings | FIXED | NEW | flow wall |
|---|---|---|---:|---:|---:|---:|
| baseline | `425cf64` | — | 3 150 | — | — | 18 s |
| E1 handler only | `70c52bd` (on `scratch/t3-3a-carrier-spike`) | shape (b) | 2 903 | 299 | 52 | 15 s |
| E2 predicate only | `43ae421` | shape (b) | 107 | 3 062 | 19 | 45 s |
| E12 predicate + handler | `9fb5834` | shape (b) | 107 | 3 062 | 19 | 46 s |
| E12a, same, `Handler_Id` private with SPARK full view (shape a′) | `spike-e12a` tip | opaque handle | 107 | 3 062 | 19 | 43 s |

E12 and E12a produce an **identical** multiset of findings (`diff` of the
normalised `after.keys`): the opaque-handle variant costs 17 extra lines
(`To_Index` / `From_Index`) and changes no diagnostic. Cold-vs-warm cache
explains the 15 s vs 45 s: E1 re-used cached units, E2 and E12 add new units.

**E2 (predicate) by family and tier**, tiers computed on the pristine sources so
they do not move with the spike (`/tmp/t33a/classify.py`, scratch, reproduces the
baseline partition):

| Family / tier | before | after | FIXED | NEW |
|---|---:|---:|---:|---:|
| A direct | 1 047 | 0 | 1 047 | 0 |
| B `assoc_carrier` | 667 | 17 | 650 | 0 |
| B `assoc_rejected_type` | 530 | 0 | 530 | 0 |
| B `x3_seam` | 4 | 4 | 0 | 0 |
| C `assoc_carrier` | 498 | 14 | 484 | 0 |
| C `assoc_rejected_type` | 114 | 0 | 114 | 0 |
| C `constrained_generic` / `unresolved` | 4 / 2 | 4 / 2 | 0 | 0 |
| D direct | 28 | 12 | 18 | 2 |
| E direct | 256 | 54 | 219 | 17 |
| **Total** | **3 150** | **107** | **3 062** | **19** |

**E1 (handler only) by family and tier:**

| Family / tier | before | after | FIXED | NEW |
|---|---:|---:|---:|---:|
| A direct | 1 047 | 958 | 105 | 16 |
| B `assoc_carrier` | 667 | 582 | 93 | 8 |
| B `assoc_rejected_type` | 530 | 532 | 0 | 2 |
| B `unresolved` | 0 | 2 | 0 | 2 |
| B `x3_seam` | 4 | 4 | 0 | 0 |
| C `assoc_carrier` | 498 | 417 | 92 | 11 |
| C `assoc_rejected_type` / `constrained_generic` / `unresolved` | 114 / 4 / 2 | 114 / 4 / 2 | 0 | 0 |
| D direct | 28 | 30 | 0 | 2 |
| E direct | 256 | 258 | 9 | 11 |
| **Total** | **3 150** | **2 903** | **299** | **52** |

**Shape of FIXED.** E2: whole message families (A and the two `assoc_rejected_type`
tiers go to zero), not scattered entries. E1: 277 of its 299 FIXED are in
`aclida-cli-execution.ads` (the `Handler_Vectors` instantiation messages) and 22
in `execution.adb`; nothing in `Command`/`Context` moves, because the
predicate keeps them illegal.

**NEW entries — E2 (19, all attributable):**

- 12 × `aclida-cli-hooks.ads`: `equality on access types is not allowed in SPARK`
  (lines 273–275, `Hook_Procedure` family): unmasked by the fix; the **next carrier**.
- 2 × `aclida-cli-execution.adb`: `access to subprogram with global effects is not
  allowed in SPARK` (the `Execute_Next_In_Chain'Access` middleware continuation)
  and `"Evaluate_All" is not allowed in SPARK`.
- 3 × `aclida-cli-command.adb` medium `implicit aspect Always_Terminates on
  "Has_Exit_Code" / "Has_Circular_Dependency" / "Resolve_Command" could be
  incorrect, loop might be nonterminating`: genuine flow findings now reachable
  (the 3 "unproved checks").
- 2 × `aclida-cli-predicate_table.ads`: `limited view of type "Execution_Context"
  … not yet supported` + `consider restructuring code to avoid "limited with"` —
  spike artifact (the same limited-view error already stands at
  `aclida-cli-prerequisites.ads:57`).

**NEW entries — E1 (52):** 32 × `aclida-cli-prerequisites.ads` and 12 ×
`aclida-cli-execution.adb`, 2 each in `context.ads` / `command.ads`:
messages already in the baseline whose *multiplicity* rose (each re-analysis of
the now-visible units repeats them; text unchanged, no new rule), plus 4 ×
`aclida-cli-handler_table.ads` (the spike's own `Execution_Context` parameter,
illegal for the same inherited reason as every other `Execution_Context` use).
They are not attributed individually; the E1 net is −247.

**What remains after the root is fixed (E2 floor, 107).** `hooks.ads` (12
access-equality, `Hook_Procedure`), `Unbounded_Vectors` instantiations over
access elements in `root_command` and `completion-shells-arguments` (dozens of messages),
`help-renderer` (`Live_Merged_Lists` output global, E0005; a
`Root_Command_Access` limited view), `parsing-parser` (three SPARK-Off message
functions called from SPARK) and `parsing-lexer` (box notation), the four
`x3_seam`/`constrained_generic` entries, the prerequisites limited views. The
next carriers are `Hook_Procedure`, `Middleware_Procedure`/`Next_Procedure` and
the object access types held by `Unbounded_Vectors`; the handler is not
among the blockers of the first layer.

**Cost.**

| Spike | Files | + / − lines |
|---|---:|---:|
| E1 handler (`425cf64..70c52bd` on the E1 branch) | 8 (4 new, 4 edited) | 144 / 36 |
| E2 predicate (`425cf64..43ae421`) | 6 (4 new, 2 edited) | 98 / 9 |
| E12 both (`425cf64..9fb5834`) | 14 | 242 / 45 |
| E12a opaque handle | 14 | 259 / 45 |

`libs/cli/tests` and the examples were not updated: `Get_Handler (…) =
Simple_Handler'Access` in `aclida_execution_tests.adb` and the
`Predicate`-field tests no longer compile on the scratch branches. A shipping
version also needs `Handler_Count`-style capacity (the table caps at 1 024
distinct handlers and fails with `Constraint_Error` on overflow, an AoRTE hole to close), an
`Initializes`/`Part_Of` story for the `Table` abstract state (flow warns "no
subprogram exists that can initialize abstract state"), and the `docgen`
crate's `Command_Handlers` call sites.

**What this means for T3-3.**

1. Scope T3-3 from the **root**, not from the 2 856 ceiling. Fix order by
   measurement: the predicate in `Prerequisite_Definition` first (3 062);
   then re-measure, because the floor shows `Hook_Procedure` and
   `Middleware_Procedure` as the next layer.
2. Option (b), a handler/predicate registry with index handles, is **feasible
   and flow-analysable** with SPARK code storing only an id: both carriers
   completed Phase 3 with no abort and no output-global hole. It costs about
   100 lines and two package pairs per carrier family, and shifts the access
   values behind an Off body whose `Global` contract is trusted, not proved.
3. Option (a), an Off boundary with a narrow typed interface, *is* the same
   design here: a private `Handler_Id` whose full view is SPARK (E12a)
   yields the identical finding set, so (a) and (b) differ only in API
   opacity, not in what the prover sees. The variant that does not work is the
   one that tries to hide the *access type itself* in a private part under a
   record that instantiates `SPARK.Containers.Formal.Vectors`
   (`premature use of type with private component`).
4. The question for the human is therefore not (a) vs (b) but whether the
   public API may take `Handler => Foo'Access` through an Off overload and
   store ids (ADR-0015 precedent), or must expose ids to users.

**Commands** (every number above comes from these; scratch branches `spike-e2`,
`spike-e12`, `spike-e12a` and the E1 commit `70c52bd` hold the code):

```bash
tools/prove.sh cli -- -k --mode=flow > /tmp/t33a2-before.txt 2>&1     # baseline, 425cf64
git checkout 70c52bd && tools/prove.sh cli -- -k --mode=flow > /tmp/t33a2-hb1.txt 2>&1   # E1
git checkout spike-e2   && tools/prove.sh cli -- -k --mode=flow > /tmp/t33a2-e2.txt  2>&1 # E2
git checkout spike-e12  && tools/prove.sh cli -- -k --mode=flow > /tmp/t33a2-e12.txt 2>&1 # E12
git checkout spike-e12a && tools/prove.sh cli -- -k --mode=flow > /tmp/t33a2-e12a.txt 2>&1 # E12a
# skip counts and flow totals: gnatprove.out copied after each run (grep "skipped for this unit")
python3 -I classify.py <425cf64 libs/cli/src> <425cf64 tools/ci/partition_cli_errors.py> \
    /tmp/t33a2-before.txt /tmp/t33a2-before.txt /tmp/t33a2-<run>.txt <out>
```

`classify.py` is a scratch script (`/tmp/t33a/classify.py`) computing the
`tools/prove_findings.sh` normalisation (basename | severity | detail with
positions erased) as multisets, tiers from the pristine sources.
`tools/prove_diff.sh cli` cannot give the FIXED list: the committed baseline is
`-k` (`mode=full`), the capture is `--mode=flow`, and it suppresses FIXED on a
signature mismatch.

### T3-3 — Legality A: access-to-subprogram in SPARK-mode-On records

**Decision (2026-11-03): see ADR-0040.** Public API keeps `Foo'Access` (access types become `not null`); an Off package owns the unbounded access table and the SPARK records store indices; T3-3 proceeds layer by layer from the root (predicate, then hooks, then middleware), each layer re-measured by FIXED/NEW multiset. The association ceiling below is superseded by the T3-3a measurements, which are unchanged.

- **Goal**: make the carrier types (or the boundaries that hold them) SPARK
  legal. The association data says the ceiling is **up to 2 856 of the 3 150
  errors (91 %)**; the acceptance for this item is **not** that number but the
  FIXED set T3-3a measured, extended until the remaining association tiers are
  empty or documented.
- **Units**: `aclida-cli-execution.ads`, `aclida-cli-hooks.ads`,
  `aclida-cli-prerequisites.ads`, `aclida-cli-command.ads`, `aclida-cli-context.ads`
  and their bodies.
- **Root cause**: a record with an access-to-subprogram component has no
  primitive equality, so the record is illegal in SPARK. The fix is structural,
  not per-entity: either (a) keep those records outside SPARK (an explicit,
  documented `SPARK_Mode => Off` boundary with a narrow typed interface), or
  (b) replace the stored access values with an index into a SPARK-friendly
  table (a handler *registry* rather than a handler *pointer*). ADR-0015
  (handler handles) is the precedent for (b).
- **Acceptance**: `prove cli -- -k --mode=flow` then `prove-diff cli` reports
  the carrier-related FIXED delta (family A plus the `assoc_carrier` /
  `assoc_rejected_type` entries of B and C that the change actually removes,
  as measured, not the association count), 0 NEW. The B/C entries outside
  this scope stay with their owners: `x3_seam` (4 in B) with T3-2,
  `constrained_generic` (4 in C) with T3-6, `unresolved` (2 in C) as an
  explicit investigation in T3-6. The units that remain off have a
  documented boundary; the CLI suite is green; `-gnatwe` clean; coverage
  ratchet if bodies changed.
- **Cost**: **L** for (b), **M** for (a). Effort is dominated by the design
  choice, which is a human gate; the proof iterations themselves are cheap
  (6 s flow each).
- **Risk**: (b) touches the public handler API (`Handler_Procedure` is public)
  and would be a breaking change; (a) reduces the proved surface, which
  contradicts the ADR-0003 ladder for the core, so it needs an explicit,
  recorded decision. **Recommend (b) for the core, (a) for the hook table**,
  and let the ADR say why.

### T3-4 — Widen the proof scope and re-baseline

- **Goal**: with cli legal, prove the whole closure rather than per-crate
  `--no-subprojects`, so cross-crate contracts are checked.
- **Units**: the `meta/aclida` aggregate (an aggregate proof root does not
  exist yet — this item creates it).
- **Root cause**: proof scope is per crate today because the closure was not
  SPARK-legal; once T3-2/T3-3 land, the closure is.
- **Acceptance**: one aggregate run proves every crate; `prove-diff` 0 NEW
  against the per-crate baselines; `gmake report` reads a single run.
- **Cost**: **M**. Mostly plumbing (`tools/prove.sh` already takes a crate
  list; the aggregate `.gpr` and the report path are the work).
- **Risk**: a widened scope may surface latent errors in a crate that passed
  alone. Budget one re-baseline and treat every NEW as a finding, not a
  nuisance.

### T3-5 — Legality D: the `limited with` pair (28 errors)

- **Goal**: remove the limited-view errors in `aclida-cli-prerequisites.ads`
  and `aclida-cli-help-renderer.ads`.
- **Root cause**: mutual recursion expressed through `limited with`.
- **Acceptance**: those 28 lines leave the baseline (FIXED), 0 NEW.
- **Cost**: **S** (one restructuring, a few proof iterations).
- **Risk**: low, but the restructuring touches a public spec shape; check the
  API freeze rules before renaming.

### T3-6 — Legality E: the 256 remainder

- **Goal**: clear what is left after T3-2/T3-3/T3-5, including the B/C
  entries outside T3-3's carrier scope: the 4 `constrained_generic` C entries
  and an investigation of the 2 `unresolved` C entries (the 4 `x3_seam` B
  entries stay with T3-2).
- **Root cause**: heterogeneous — modular-type `Range_Shifted` (14), the
  `Model`/aggregate families (80) that A's fix should mostly take with it, the
  `Prerequisite_Definition` type (67, a second access-to-subprogram instance),
  and a tail of operator and `separate`-body consequences.
- **Acceptance**: as T3-3, with the item's FIXED set.
- **Cost**: **M**. Size it *after* T3-3 — the count will be smaller than 256,
  and guessing the split now would be invention.
- **Risk**: some entries may be unfixable without a design change (a genuine
  SPARK limitation); those become documented boundaries, not silent exclusions.

### T3-7 — FG-3: `Tokenize_Args_Leveled` Pre (N6)

- **Definition** (`workflow/track2-review-campaign/plan.md:103`): the routine
  treats argv beyond `Levels'Range` as level 0 instead of stating a precondition.
- **Goal**: state the `Pre` the code already assumes.
- **Units**: the lexer/parser entry point.
- **Acceptance**: the `Pre` is stated and proved; `prove-diff` 0 NEW; any test
  that passed out-of-range argv now fails loudly (expected — it was relying on
  an unspecified behaviour).
- **Cost**: **S**. One contract plus the caller updates. Best done *with* T3-3,
  since the unit will be re-proved anyway.
- **Risk**: a caller may rely on the level-0 fallback; the CLI suite will say.

### T3-8 — FG-1 + the non-copying `Get_Registry` (closes KI-037)

- **Status (2026-11-17): done** — lots L1–L7 of [ADR-0043](../adr/0043-option-occurrence-state-and-registry-queries.md) on branch `t3-8/l7-section-group-swap` (L7 closes KI-037; merge pending). `Get_Registry` removed (L5), test registries on the heap (L6), `Section_Group` swap through a heap scratch (L7, ADR-0043 D7). The residual never-called `Indefinite_Holders` frames are recorded in `docs/known-issues.md` § KI-037.

- **Decision record**: [ADR-0043](../adr/0043-option-occurrence-state-and-registry-queries.md) (accepted 2026-11-15); full design and lots in `workflow/t3-8/study.md`.
- **Definitions**:
  - **FG-1** (`plan.md:98`): `Get_Option_Value` conflates absent / empty / bare
    optional value and returns the first occurrence; accessor semantics were
    never re-examined. Recommended track: "API item (X3 error-shape design)".
  - **KI-037** (`docs/known-issues.md`): `Root.Get_Registry` returns
    `Command_Registry` **by value** (~8.9 MB under `vss`), so a caller's frame
    overflows an 8 MiB stack. The help path is fixed (internal copy-out seam,
    2026-10-27); **public callers still copy**.
- **Goal**: (a) an accessor contract that can express absent/empty/bare, with
  the X3 outcome type; (b) a public non-copying replacement for `Get_Registry`
  (an in-place `Update_Registry (Root; Registry : in out …)` or a borrowed
  view), so KI-037's workaround disappears.
- **Units**: `aclida-cli-commands-root_command.ads/.adb`, `aclida-cli-arguments.ads`
  (accessors), ADR-0015/ADR-0036 precedents.
- **Acceptance**: the 8.9 MB by-value return is gone from the public API;
  `tools/stack_limit.sh` is no longer needed for the shipped examples (prove
  it: run them with the 8 MiB default); accessor semantics have a test that
  distinguishes the three states; proof of the new contracts; CLI suite green;
  coverage on the changed bodies.
- **Cost**: **L** — a public API change plus the KI-037 closure proof.
- **Risk**: breaking change for clients; it is the right time, since the crate
  is pre-release (AGENTS.md) and the alternative is shipping an 8.9 MB copy.

### T3-9 — The `common`/`style` 69 unproved checks

- **Goal**: zero unproved checks in both, or a documented exclusion per
  remaining one.
- **Units**: `aclida-conversion.adb` (53), `aclida-results.adb` (12),
  `aclida-errors.adb` (2), `aclida-containers-string_vectors.adb` (2) —
  counted on the baseline; **one item fixes both crates** because `style`
  compiles `common`'s sources. The largest single block is `aclida-conversion.adb`.
- **Root cause**: 44 contract gaps (a `Pre` the caller cannot see), 25 genuine
  numeric/termination obligations (§ 3).
- **Acceptance**: `prove-diff common style` shows 69 FIXED, 0 NEW; no
  `pragma Assume`; both baselines empty; CLI suite untouched; coverage ratchet
  on the changed bodies.
- **Cost**: **M**. `prove-unit` on `common` is 4-5 s, so iterations are cheap;
  the effort is in *finding* the invariants (the `Round_Rational` float bounds
  are the hard ones).
- **Risk**: the 25 genuine obligations may not be provable in the current
  `--steps` budget; raising the budget for one unit is allowed (a documented
  per-unit `package Prove` override), silencing them is not.

### T3-10 — `Root_Command.Internal` status

- **Status (2026-11-17): decided, no further code.** `Root_Command.Internal` stays the private copy-out point (ADR-0043, lot L5); the new queries do not go through it.

- **Decision (2026-11-15)**: `Root_Command.Internal` stays as the private copy-out seam of the help builder, documented as the only internal path; it does not absorb the new queries (ADR-0043 D4; `workflow/t3-8/study.md` § H, § 5).
- **Current state** (measured): `libs/cli/src/aclida-cli-commands-root_command-internal.ads:43`
  declares `with SPARK_Mode => Off`, and the spec carries a
  `SPARK Status: Not applicable (SPARK_Mode => Off)` header. The unit exists as
  the copy-out seam that closed the help path's part of KI-037.
- **Question for S2**: after T3-8 replaces the public by-value return, does the
  internal seam stay (a private implementation detail), or does it absorb the
  new borrowed-view API?
- **Goal**: decide and record; no error count is attached to it today.
- **Acceptance**: an ADR amendment (or a one-line decision in
  `docs/known-issues.md` KI-037) and, if it changes, the same gates as T3-8.
- **Cost**: **S** (decision plus a short edit), **M** if it absorbs T3-8's API.
- **Risk**: leaving it undecided keeps two ways to read a registry.

### T3-6a2 — Prove the parser and the lexer (added 2026-11-13)

- **Origin**: T3-6a cleared the parser/lexer legality errors, so GNATprove analysed
  `aclida-cli-parsing-parser.adb`/`-lexer.adb` for the first time: 90 unproved checks,
  pre-existing, audited in `workflow/t3-6/t3-6a-unmasked-audit.md` and recorded in the
  baseline (human decision 2026-11-13).
- **Goal**: those 90 lines FIXED (contracts, loop invariants, `Always_Terminates`,
  index bounds); the inactive-variant initialisation reports resolved without
  `pragma Assume`.
- **Cost**: **M/L**. Order: after T3-6c.

### T3-11 — The i18n translator under the errors-as-values policy (added 2026-11-13)

- **Current state**: an exception raised by the user's translator propagates out of
  `Aclida.CLI.I18n.Parse_Messages.Localized_Message` and the seam (B-I18N-1), as it
  already did before T3-6a; the B-CB dispatches turn a callback exception into
  `callback-error` (exit 3, ADR-0042 § 3).
- **Goal**: decide (human) whether the translator follows ADR-0042 § 3 (outcome or
  fallback to the default text), then apply it at the seam.
- **Cost**: **S/M**. Order: after T3-6c; no API decision taken yet.

### T3-12 — Numeric Constrained generics under SPARK (added 2026-11-13)

- **Origin**: T3-6c (human decision 2026-11-13) moved the validator storage of
  the six constrained families to an opaque store, so the 14 KI-039 legality
  lines are gone for the instantiated families (Strings, Enumerations). The four
  numeric generics (Integers, Floats, Fixed_Point, Modular) are still not
  instantiated in the library, so the proof does not reach them. A draft
  instantiation unit (`workflow/t3-6/t3-6c-proof-instances.ads.draft`) shows
  2 051 errors in their SPARK surface. Measured and classified in
  `workflow/t3-6/t3-6c-numeric-generics-debt.md`.
- **Goal**: 0 legality errors through a library-level instantiation unit of the
  four families (the draft is the starting point), then the proof of their
  bodies. Causes in order: the tagged `Validation.Typed_Rules` layer reached
  through `Typed_Constraints` (240 lines), the access constructors `Create_*`
  (132 lines), the global outputs of `Create_*` (48), the Off dependencies (45),
  the attributes (16), then the rest.
- **Cost**: **L**. Order: after T3-6a2 (the parser and lexer proofs do not depend
  on it).

### T3-13 — Validators provable via translate-at-render (added 2026-11-17)

- **Origin**: T3-11 L1. The eleven SPARK On declarations of `Aclida.CLI.Validation`
  that reach the translation helpers are `SPARK_Mode => Off` (boundary B-VAL-2,
  human decision Q-S1 = D), because a translator failure writes the run's guard
  and a SPARK function may not have an output global. Design study:
  `workflow/t3-11/spark-blocker.md`, option A.
- **Goal**: the built-in validators in SPARK. Each validator returns a key, its
  parameter and the English default (pure, provable, body On); an Off renderer
  translates at the point of use, on the pattern of `I18n.Parse_Messages`
  (B-I18N-1). The spike (`spark-blocker.md` § 3.A) proves the postcondition with
  0 unproved checks.
- **Open question (human, Q-S2 (b)).** The rendering contract. Option A changes
  what an application sees when it prints a raw validator result today:
  `Get_Message` and `Get_All_Errors` return the English default, and the translated
  text exists only through a new render function. `llr_16_i18n.3` and `.4` do not
  fix the moment of translation, so the contract must be decided, and the tests
  of `aclida_i18n_tests.adb` (validator messages) re-pointed. Until then the
  validators stay the documented Off boundary of B-VAL-2.
- **Cost**: **L** (validation spec and body, the aggregate and error types, the
  two `root_command` consumers, a new Off renderer with the msgid literals,
  about eight tests, guide and inventory). Order: after T3-11 lots 4 to 7 (their
  `prove_diff` gate applies to this work too).

### Explicitly out of S2

From the Track 2 queue, still open but not SPARK: the per-run argument storage
(full `Run` re-entrancy, A15; **dropped**, human decision 2026-11-20, Track 2 remnants study § H, Q1: nested `Run` stays rejected as a permanent contract), private `Command`/`Parse_Tree`, merging the two
lexer pipelines, FG-2 dead-code cleanup, FG-4 weak-test batch, and FG-5…FG-8
(requirements/CI). The plan lists them so a reader knows they are not missing.

## 6. Measurements taken for this plan

```bash
# CLI suite: build (cold) and run
cd libs/cli/tests && alr build            # 39 s cold, 2 s no-op
./bin/standard/aclida_cli_tests           # 2278 tests, 0 failures, 10 s

# cli, on the warm workspace
tools/prove.sh cli -- -k --mode=flow      # 6 s
tools/prove.sh --unit libs/cli/src/aclida-cli-arity.adb   # 26 s, rc 0
```

The 26 s figure is the honest cost of a `cli` unit iteration: it includes the
flow analysis of a crate that is still red. On a `common` unit the same loop is
4-5 s (`measurements.md` § c).

## 7. What the numbers say about order

| Item | Errors/checks cleared | Effort | Ratio |
|---|---|---|---|
| T3-3 (carrier types) | ≤2 856 errors associated (91 %); real FIXED set from T3-3a | L | largest by count, causality unmeasured |
| T3-1 | up to 111 checks (53 are vendored/sparklib) | M | good, and it is provable today |
| T3-5 (D) | 28 errors | S | good |
| T3-9 | 69 checks × 2 crates | M | good |
| T3-6 (E) | ≤ 256 errors | M | depends on T3-3 and T3-2 |
| T3-2 (X3) | 4 B errors directly; unblocks the parsing path and part of E | L | prerequisite, not a ratio play |
| T3-4 | none directly | M | prerequisite for cross-crate guarantees |
| T3-7/T3-8/T3-10 | few errors | S/L/L | correctness/API debt, not error-count |

T3-3 has the highest ratio but needs a human design decision first, and T3-2 is
its prerequisite for the parsing path. T3-1 is the only item that pays off
immediately with no design gate, which is why it is first.

## References

- ADR-0003 — verification ladder (AoRTE/Silver on `libs/cli`, Gold on the
  designated core units; no discharge by `pragma Assume`).
- `workflow/track3-proof-cache/measurements.md`, `prover-order.md` — the cache,
  the timings and the prover configuration the estimates above use.
- `tools/proof_baseline/*.txt` — the numbers in § 1 and § 3.
- `workflow/ci-green-code-findings/x3-exception-error-channel.md` — T3-2.
- `workflow/track2-review-campaign/plan.md` — FG-1 (line 98), FG-3 (line 103).
- `docs/known-issues.md` KI-037, KI-039 — the two defects T3-8 and T3-3 close.
