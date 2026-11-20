[0m
> orchestrator · zai-org/GLM-5.3
# Cross-validation review: ADR-0040 vs. Study S vs. Study A

*Reviewer scope: document-only review of the three attached files, judged against Ada 2022 / SPARK 2022 / GNATprove 15 semantics. No tools, no code, no branches were consulted.*

---

## Verdict

Both studies independently refute ADR-0040 on its two load-bearing claims — the causal premise (records containing access-to-subprogram values are illegal *per se*) and the necessity argument (an index table is required for legality) — and their measurements match: narrowing `Predicate_Function`'s limited-view profile alone removes 3,062 of 3,150 errors (S §3 E6; A, "Causal scratch intervention"), and S shows the protected table buys the prover nothing (E3 ≡ E5, identical multisets, §3). Both find `Chain_State` (`execution.adb:245`) as a second defect ADR-0040 never mentions, and both correctly reject ADR-0040's admitted `Global => (Input => Table)` as a contract falsifiable through the public `Register` — ADR-0040 must be superseded. On invocation soundness, A states the right principle (an admitted contract is a proof assumption, and no frame claim over arbitrary Ada code is honest for a SPARK caller), while S correctly observes that SPARK itself runs on exactly such an obligation-based frame for indirect calls — enforced at `'Access` where the target is analyzable, admitted elsewhere — and arranges, once the library owns no reachable state, for the core's proofs not to depend on the assumption's falsity for user-owned state. S's Option E is the only recommendation measured on the real code and the only one meeting all maintainer constraints; A's core/host protocol is the only design with no admitted frame on the main path, and S has already prototyped and level-2-proved that very pattern (`p1`, "E-pull"). **Recommendation: adopt S's Option E now, with A's invocation doctrine in the ADR wording, and commit E-pull (the request/response core) as the terminal layer; layer 1 becomes E3.**

---

## Root cause

**The studies agree, and the agreement is the strongest result in either document.** Both attribute the 3,062-error cascade to M1 — the *profile* of `Predicate_Function` (`aclida-cli-prerequisites.ads:57`) naming `Execution_Context` through a `limited with` (A pins the `limited with` at line 30), which makes the access type, and hence `Prerequisite_Definition` / `Prerequisite_Vector` / `Command`, illegal as record components — not to access-to-subprogram components per se. Both separately identify the remaining mechanisms: `=` on access values in SPARK (S's M2; A: "Explicit `L.F = R.F` is rejected", hooks at `aclida-cli-hooks.ads:273–275`) and `'Access` of a subprogram with global effects caused by `Chain_State` (S's M3; A's state table, same line 245).

**Evidence quality: convincing, and independently replicated.** S (E6, extending project, multiset comparison) and A (Boolean stand-in, scratch copy, `tools/prove_findings.sh` normalization) change only the profile and get the *same* delta: **3,062 FIXED** against the same 3,150 baseline. Neither ran the other's experiment; the replication is genuinely independent. The apparent NEW-count discrepancy (S: 14; A: 17; T3-3a: 19) reconciles exactly:

| Count | Errors | Unproved checks | Spike artefacts |
|---|---:|---:|---:|
| S (error lines only) | 14 | — (not counted) | 0 |
| A (findings) | 14 | 3 (termination) | 0 |
| T3-3a (findings) | 14 | 3 | 2 (`limited with`, spike-introduced) |

This reconciliation, which only S partially states, should go into the superseding ADR so the three runs stop being compared as if inconsistent.

Two further concordances strengthen the conclusion: both show a *second* limited-view profile (`Evaluate_All`, prerequisites line 153) survives the predicate fix (S: T3-5; A names it explicitly), and both show an access-typed record/component is legal when the profile is complete (S `b1`/`b2`/`e1`; A `direct.ads`, `hidden.ads`). A's fair caveat — validator families "do not all share the predicate's limited-view cause" and must not be extrapolated from the 3,062 — is compatible with S and worth recording. Limitations, both declared: interventions are deliberately semantic-breaking probes (Boolean/stand-in profiles), evidence is `--mode=flow` legality only, and neither study compiled or ran a shipping design. For a *causality* claim about legality errors, flow-mode evidence is sufficient; neither study overclaims here.

---

## Invocation soundness

**What SPARK actually assumes.**

1. **Access-to-subprogram types carry no `Global` aspect** — GNATprove 15 rejects it (S `b1`: "incorrect placement"; A: "rejects `Global => null` placed on an access-to-subprogram type"). For a call through such a type in analyzed code, SPARK's model is that the designated subprogram has **no effects other than on its parameters**. Enforcement happens where `'Access` is taken *and the target is analyzable*: "access to subprogram with global effects is not allowed in SPARK" (S `b4`; A `enforcement.log`). `Pre`/`Post` on the access type are real: checked at the call, `'Access` checked for LSP against the type's contract (S `b4`). Where the target is `SPARK_Mode => Off`, none of this is checked — the frame is an **obligation on the registrant**, admitted.
2. **`SPARK_Mode` Off callees**: the body is outside analysis; the visible contract is assumed verbatim. GNATprove uses the declared `Global`/`Pre`/`Post` to discharge the caller's obligations and never verifies the Off body honors them. Both studies' designs rely on this wrapper pattern and both measured it as accepted (S E3 flow-clean; S `m1` proved at level 2; A's probes flow-accepted).

**Can a SPARK caller soundly rely on the frame?** Mechanically yes — the proofs go through. Epistemically, only as far as the assumption is true, and A is right that "an admitted contract is a proof assumption, not a license to assert a known false condition" — in DO-178C terms it is equivalent to a `pragma Assume` at the wrapper boundary (which ADR-0003 bans; the recorded-exception mechanism is the assumption register, and it only works if the assumption is *justified*). ADR-0040 fails that test decisively: `Evaluate` claims `Global => (Input => Table)` while the public `Register` writes `Table`, so any callback that registers falsifies the contract one call away; `In_Out => Table` would not help (arbitrary application state is still omitted), and the protected object only serializes access, it does not make the frame true.

S's position survives a stricter reading than A allows, but only conditionally. The literal annotation `Global => null` on the Off dispatch (S §4-E, appendix `e1`) is **false** for any non-SPARK callback that touches its own globals — which, as S itself notes (§2.2.3), is most CLI handlers, since I/O is a global effect. However, the falsity is *invisible to the core's proofs* if three conditions hold: (a) the core reads and owns no SPARK-visible global state on the path (requires `Chain_State` removal — designed, `m1` proved); (b) no library-internal state is reachable from the callback except through its parameters (S's R1 concedes this is only *documented*, e.g. "a global pointer to the executing `Root_Command`"; A's "snapshots or restricted handles, not an uncontrolled alias" is the stronger requirement); (c) whatever the core needs after the call is re-established by contract or validation (S's `m1` rely/guarantee `Post` for the chain is real evidence; `e1`'s parameter `Post` is admitted). Under those conditions the assumption, though literally false, is conservative for the library's proof obligations — this is the precise, defensible content of S's rule that "a T2 contract may speak only of parameters, never of library-owned state." What S under-addresses is propagation: `Execute_Command`'s own visible frame inherits the same admission (ADR-0040 concedes this gap exists; S is silent), so any SPARK client of the executing core is also relying on it.

On opacity, A attacks a position S does not hold: opacity in S is a *legality* device (E3), never an invocation argument; S's invocation story is the T-ladder. The genuine disagreement is narrow and largely semantic-but-consequential: A treats a frame promise to a SPARK caller as categorically dishonest for unrestricted targets; S treats it as an obligation contract — the same one SPARK itself makes for every indirect call — admitted where unenforceable. For unrestricted callbacks, A's boundary (core never calls out; host validates on re-entry) is the only arrangement with **no assumption of this class at all**, and the trust moves to a small, testable driver/validation surface. S's `p1` is that arrangement, already proved at level 2. Re-entry: with package state, re-entry mutates shared objects (ADR-0040's table; its own "must not re-enter the table" caveat concedes the hazard); with S's values, a nested chain inside one run gets fresh `Chain`/`Context` (`m1`; a nested public `Run` is rejected, ADR-0013); with A's protocol, the host serializes and the core is per-request. Aliasing through user global pointers into core state remains an unprovable residual in every design — R1 in S's own table.

**Adjudication.** A's principle is the soundness ceiling; S's E is an honest interim *if and only if* the ADR states the frame as a registrant obligation, keeps the library state-free on the path, and treats alias-leak prevention as a verification obligation rather than a documentation note. ADR-0040's contract, by contrast, is unsound as stated and must not ship.

---

## Comparison table

| Axis | ADR-0040 (table + indices) | S: Option E (opaque handles, Off dispatch) | A: registry + direct restricted + core/host protocol |
|---|---|---|---|
| **Soundness of proof claim** | Unsound: admitted `Global => (Input => Table)` falsifiable via public `Register`; necessity argument for the table refuted by both studies | Storage legality measured (E3 ≡ E5); invocation frame admitted T2, parameter-only; literally false for Off callbacks but arranged conservative for core proofs (conditions a–c above); R1–R4 residual table honest | Strongest in principle: no frame assumption across arbitrary calls; core contracts true by construction; trust confined to host driver + validation, which is small and testable — but the protocol is unprototyped for the real library |
| **AoRTE** | `Storage_Error` remains (unbounded table); "index valid by construction" overstated (default init, staleness); no `Constraint_Error` from capacity | No index, no capacity, `Pre => not Is_Null`; nullable handle avoids S's own `b3` not-null-element trap; `Storage_Error` only from existing `Max_*` vectors; R2 (exceptions from callbacks) **unverified** | Bounded registry → capacity-failure result; unbounded → allocation/`Storage_Error`; ID checks flow-verified only; **no deductive proof at all** (Why3 blocked); core/host arithmetic checks unproved |
| **Task safety without package state** | Package state retained; protected object serializes the table but frame still false; re-entry rule needed; `Chain_State` race unaddressed | All values; `Chain_State` → explicit `Chain` (proved, `m1`); task-safe by construction; strongest measured claim | All state application-owned; concurrency protocols *proposed, not verified*; snapshot semantics for registration-during-run; destruction rules unverified |
| **API impact (`Foo'Access`)** | Keeps `Foo'Access` + `not null`; equality via table; Option C rejected | Keeps `Foo'Access` + `not null`; type name moves to `Callbacks` child; test comparisons need `Is_Same`/`Evaluate`; SPARK users cannot register from SPARK code (registration already Off) | Keeps `Foo'Access` for attach; predicate *signature* changes under the view redesign; non-null caution for optional absence; core gets request/response (facade can hide it) |
| **Migration / proof cost** | Index plumbing per family, `Initializes`/`Part_Of`, table tests; wrong-comparison churn | Lowest and **measured**: predicate 3 files/~50 lines + 19 changed lines; hooks ~11 lines; chain + 5 test files; docgen none; flow runs 12–29 s; ~180 table lines deleted from layer 1 | Highest: context/view split, ownership moves for ten package-variable sites, protocol implementation, validator conformance; census is a lexical lower bound (22 CLI files + tests + docgen) |
| **Risk** | Unsound contract shipping; shared-state hazards | Residual assumptions R1–R4 (documented); R2 unresolved; flow-only integration evidence; admitted frame persists until E-pull | Execution risk: little measured beyond the profile delta; no deductive evidence; protocol/nesting unprototyped; largest regression surface |

**Contradictions between the studies** (all adjudicable, none fatal):

1. **Exception policy** — direct conflict: S R2 traps `others` into a status at the dispatch body; A (migration step 5) forbids "a catch-all [that] converts a callback defect into validation failure" per ADR-0041. Resolvable: trap into a *distinct execution-error status*, never a validation result — needs an explicit maintainers' ruling before the middleware layer.
2. **"True contract" vs "cannot truthfully promise"** — the core S/A dispute, adjudicated above: S's T2 is an obligation contract, defensible under conditions (a)–(c); A's no-assumption core is the ceiling. Partly a framing difference with real ADR-wording consequences.
3. **Hooks equality** — A warns against dropping comparisons to pass legality; S's `e1` keeps full-payload identity via opaque handle `=`. Compatible; A's warning is satisfied by S's mechanism. Note S measured the *helper* path (E4) on real hooks; the handle-equality path for hooks is mechanism-verified (`e1`) but not measured on the real code.
4. **"Premature use" failure** — A says its separate-package probe "disproves the broad claim" and did not reproduce the T3-3a failure; S's `a1` reproduces it *same-package* only. No contradiction: both localize the failure to package placement.
5. **NEW-count optics** — 14 vs 17 vs 19; fully reconciled by counting convention (above).

---

## Errors and unverified claims per study

### Study S (carrier-options-2026-11.md)

* **§1.3 "A true contract exists" — overstated.** The contract is an *obligation*, not a fact, for non-SPARK callbacks; §2.2.3 concedes this, but the headline ("true") and the spec annotation (`Global => null`, §4-E, appendix `e1`) invite the reading A attacks. The annotation is literally false for any handler doing I/O or touching its own globals.
* **§5 table row "Callback reaches library state: no" — asserted, not established.** The callback's parameter (`Context`) *is* library state; R1 (§6) itself concedes reachability through captured/global pointers, with documentation as the only mitigation. The row contradicts S's own residual table.
* **Propagation unaddressed:** S never discusses that `Execute_Command`'s visible SPARK frame inherits the admitted T2 assumption (ADR-0040 concedes the gap; S is silent on it).
* **Unverified (mostly self-flagged, §8):** no compile/test of migrated code; real-code evidence flow-only, while the "42 exposed" audit lives in `-k` full mode and was not re-run; R2 exception trapping not prototyped; `r1` (runtime access-type `Post`) not run; `b3`'s run-time `Constraint_Error` not executed; options A/C/D inferred from prototypes, not measured; B's cycle-free predicate profile undesigned; the hooks-layer handle-equality claim rests on `e1`, not a real-code run.
* **Minor:** §4-E says Invoke has "no `Post` beyond what the type guarantees," while the `e1` excerpt shows an admitted parameter `Post` — an internal wording inconsistency.
* **Citations outside the evidence set:** "A7 N6 / opaque:F24", "A15, N5", "E0005", "T3-5" are not defined in the attached files; the conclusions drawn from them cannot be checked by this review.
* **Scope gap:** §2.3's package-state audit is narrower than A's (misses `i18n.adb:33–55`, `diagnostics.adb:256`, `help-builder.ads:182`, `types-constrained-enumerations.adb:28–38`, `aclida-defaults.ads:87`) — flagged as approximate by S, but the ADR that follows should carry the fuller inventory.

### Study A (carrier-study-astra-2026-11.md)

* **Recommendation under-measured relative to its ambition.** Only the Boolean-profile intervention has a full-crate delta; the recommended core/host protocol is unprototyped for the real library and for middleware nesting ("preserving nested middleware semantics has not been prototyped"); concurrency protocols are "proposed, not verified." A declares all of this, but the document's normative sections (Options table, Migration plan) read stronger than the evidence.
* **No deductive evidence at all** (Why3 socket blocked) — every "flow accepted" is legality/flow only, whereas S has level-2 proofs for the key mechanisms (`e1`, `m1`, `p1`, `a1`). This is an evidence asymmetry favoring S on mechanism soundness, and A should not have framed its probes as equivalent support for shipping decisions without saying so per claim (it mostly does).
* **"Neither 'unbounded' nor 'private' proves ADR-0040's claimed impossibility of invalid indices" — overbroad as a rebuttal.** Within ADR-0040's *single* append-only table with `Pre => Is_Registered`, the index story is mostly coherent; the default-initialization/wrong-owner/copy/deletion critiques land on per-application registry designs (which A recommends) and on any multi-registry future. The critique is valid for the design space A proposes; it slightly mislabels ADR-0040's exact mechanism.
* **Validator-family claims are reading-based** ("they do not all share the predicate's limited-view cause") without per-family measurements, though A does caution against extrapolation.
* **Framing asymmetry:** "Off invocation cannot truthfully promise purity for arbitrary code" ignores that SPARK's own indirect-call model is exactly such an obligation-based promise, enforced where analyzable (both studies verified the enforcement at `'Access`). The defensible version of A's point is the one A states elsewhere: *a SPARK caller should not be made to rely on it* — not that such contracts cannot exist.
* **Unverified (self-flagged, "Open risks"):** real lightweight-context split and behavior preservation; opaque predicate cycle break on Aclida ("unverified" — note S's E3 has since measured exactly this); request/response execution protocol; access-type postcondition compatibility, termination, user-exception guarantees; class-wide container ownership; global-state inventory exhaustiveness; migration totals; performance.
* **Direct contradiction with S requiring a ruling:** migration step 5 ("No catch-all converts a callback defect into validation failure") vs. S's R2 trap-to-status.

Both studies are candid about their limits; neither contains a technical error that invalidates its measurements. The defects are, in both cases, overstated headlines over honest bodies — S's "true contract" and A's "cannot truthfully promise" are the two sides of the same coin.

---

## Recommendation and first step

**Recommendation: a precisely defined hybrid — "E now, pull later, A's doctrine in the wording."**

1. **Adopt S's Option E as the carrier design** (supersede ADR-0040): opaque private handles with Off full views, an Off `Callbacks` child holding the public `not null` access type and `To_Handle`/`Evaluate`/`Invoke`, records storing handle values, the explicit `Chain` replacing `Chain_State`, layer order predicate → hooks → middleware → handler, each gated by the FIXED/NEW multiset. It is the only option measured on the real code (E3/E4), it satisfies every maintainer constraint (no package state, `Foo'Access` + `not null` unchanged, smallest migration), and E3 ≡ E5 proves ADR-0040's table machinery buys nothing.
2. **Write the invocation contract in A's terms.** The superseding ADR must state: the dispatch frame (`Global => null`, `Pre => not Is_Null`) is a *registrant obligation* in the SPARK access-to-subprogram tradition — enforced at `'Access` for SPARK-On targets (T1), admitted and reviewed for the rest (T2) — never a fact about arbitrary code; admitted frames may speak only of parameters, never of library-owned state; the executing entry points' visible frames inherit the same admission; and alias-leak prevention (no reachable pointers into engine/internals from callback-visible state) is a verification obligation, not a documentation note.
3. **Commit E-pull (S's `p1` = A's core/host protocol) as the terminal layer of the main path**, not an optional extra. Both studies independently identify it as the only arrangement with no T2 assumption for the prerequisite→hook→handler sequence, and S has already proved the machine at level 2; the Off driver plus validated re-entry becomes the small, reviewed, tested trusted surface. This is where A's recommendation lives, and adopting it dissolves the residual S/A dispute for everything that matters.
4. **Take A's extras on board:** the broader package-state inventory (i18n, diagnostics, help counters, defaults, completion backends, `root_command` globals) as a tracked item outside the carrier scope; owner-scoped validation rules if any registry/ID machinery ever returns; and the counting-convention fix (record errors *and* findings per layer) so E-runs and T3-3a numbers are comparable.
5. **Rule on the exception contradiction before the middleware layer:** trap callback defects into a distinct execution-error status (S R2) without ever mapping them onto validation results (A, ADR-0041) — compatible, but the dispatch-body shape depends on the ruling.

```mermaid
flowchart TD
  subgraph now["Layers 1-3 (measured, E3/E4/m1)"]
    U["Foo'Access (not null)"] --> CB["Callbacks (Off): To_Handle"]
    CB --> H["Handle: SPARK spec, Off full view"]
    H --> REC["Records store handle values; Chain is a value"]
    REC --> D["Off dispatch, one line; frame = obligation, not fact"]
  end
  subgraph endgame["Terminal layer (p1, level-2 proved)"]
    CORE["Proved core: Next_Action (Machine, Action)"] -->|"request: evaluate / run"| DRV["Off driver + validated re-entry"]
    DRV -->|"report"| CORE
    DRV -.->|"only caller of user code"| U
  end
```

**Concrete first step — layer 1 becomes E3.** On `track3/t3-3-l1-predicate`: delete `Predicate_Index` and `Predicate_Index.Table` (5 files, 241 lines; ~180 of table, protected object, `Initializes`, `Is_Registered`, dedup, forged-index prose) and replace with `Predicate_Handle` (SPARK spec, Off private part, full view = the original profile's access type, `No_Handle`, `Is_Null`) plus `Predicate_Handle.Callbacks` (Off: public `not null Predicate_Function`, `To_Handle`, `Evaluate`) — 3 files, ~50 lines, per S §7.1. In `Prerequisites`: `Predicate : Predicate_Handle.Handle` in the variant, `Require_Predicate` declared Off, body `Item.Predicate /= No_Predicate and then Callbacks.Evaluate (Item.Predicate, Context)`. Delete the 190-line table test suite; add the handle round-trip tests (`To_Handle`/`Evaluate`, `Is_Null`, same-`'Access` equality). Salvage per S §7.1 (measurement gate, `not null` type, behavioural predicate tests, LLR/tech-spec/migration-map reworded from index/Register to handle/`To_Handle`; regenerate the `.pot`). Re-run the multiset gate expecting 102 errors / 3,062 FIXED / 14 NEW in error counting (105 findings / 17 NEW in finding counting — record both), and re-run the `-k` full-mode exposed-check audit, since E3 was measured in flow mode only. Write the new ADR (supersede 0040, with the corrected M1–M3 causal account, the T-ladder, the obligation-frame wording, R1–R4, and E-pull as a committed milestone) before or with the layer, not after.
glm rc=0
