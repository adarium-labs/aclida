# utf8-string-type — migration plan (sized sub-lots)

Phase 1 deliverable, for the human gate together with
[ADR-0045](../../docs/adr/0045-utf8-string-type.md). Inputs: the study
([2026-12-01-utf8-string-type-study.md](../../docs/plans/studies/2026-12-01-utf8-string-type-study.md), § 5 for the
counts) and [requirements-changes.md](requirements-changes.md). Base `8214bf34`.

Cost classes as in the road plan: **S** ≤ 1 day, **M** 1–3 days, **L** > 3 days. These are developer-day estimates
(Haiku coders, Opus for U0 and U2), not measurements. A "ref" is a whole-word `String_Type` occurrence, counted with
`cat <files> | grep -wo String_Type | wc -l` from `libs/cli/src` (group patterns in § 2).

## 1. Principles

1. **Prerequisite:** lot `gnat16-toolchain` merged (D4). The SPARKlib UTF-8 units and the content contracts of
   `Unbounded_String` that the storage relies on are GNAT 16 facts (study § 2.2, § 3).
2. **Drop the matrix early (U1).** Once `STRING_TYPE` is fixed to `standard`, `String_Type` *is* `Unbounded_String`
   holding UTF-8. Every later lot can then convert at its seams with `Ada.Strings.Unbounded.To_String` /
   `To_Unbounded_String`, and validates on one backend only. This is consistent with D1, which removes the backends
   anyway.
3. **One pass per unit.** Each CLI unit changes its spec and body in the same batch, leaves before dependents, so a
   unit is edited once.
4. **Proof once, on the final shape.** The proof lots of the road plan (4–7: KI-045, T3-6a2, T3-1) come after this
   migration and after KI-051, as today. During the migration, proof is a ratchet (no new unproved check), not a
   campaign. **Gate cadence (planning decision):** every sub-lot merged to `main` runs `gmake prove-diff` on the
   crates it changes (`CRATE=cli` for U0, U3, U5a–U5e, U6, U7) with NEW = 0. While a lot is in development, between
   merges, changed-unit proofs (`gmake prove-unit`) and flow are enough. The merge gate is not relaxed.
5. **Tests do not move twice.** A test-support identity function `To_String_Type (Item : String) return String` keeps
   the 3,336 literal wraps of `libs/cli/tests/src` compiling as the API switches to `UTF_8_String`. The wraps go
   away in KI-051 K6, which rewrites every test unit anyway (`workflow/ki-051-root-ownership/PLAN.md` § K6, 16
   batches). Ada resolves the overload by the expected type; a wrap in a context that expects both types (rare,
   e.g. `"&"` operands) gets a qualified expression.

## 2. Sub-lots

| Lot | Content | Files / units | Est. refs changed | Proof impact | Re-proof cost | Cost |
|---|---|---|---|---|---|---|
| **U-R** | Requirement and doc changes of `requirements-changes.md` § 2–§ 4 (CONOPS by the human, re-signed); new HLR/LLR for ingress, raw octets and the `UTF_8_String` contract | ~40 yaml files, `conops.md` (human) | — | none | none | M (1.5 d) |
| **U0** (phase 2 prototype) | `Aclida.UTF_8` (predicate expression function, `Lemma_Concatenation`, `Aclida.UTF_8_Storage` (invariant), private bridge `Aclida.UTF_8.SPARKlib_Bridge` with `Lemma_Equivalent_To_SPARKlib`, vendored renamed private minimal SPARKlib subset at `82358bd0` with its patch file (ADR-0045 Q1); closing the 3 open checks of the measured run (2 client literal checks, the `To_Byte_Span` postcondition); `Set_Long_Description` ×2 and `Get_Value` ×2 end to end; `Get_Raw_Value` ×2; raw octets in the arena; argv ingress in `Run`; a SPARK client unit calling with an ASCII literal, a non-ASCII literal and a 200-octet literal, proved; AUnit tests incl. the invalid-octet cases of `requirements-changes.md` § 4.5 | new: `libs/common/src/aclida-utf_8.ad[sb]`, `aclida-utf_8_storage.ad[sb]`, 4 vendored units; changed: `aclida-cli-command.ad[sb]` (`:472`, `:158`), `aclida-cli-commands-root_command.ad[sb]` (`:199`, `:1553`, `Run` `:9216-9224`), `aclida-cli-arguments.ad[sb]` (`:1351`), `aclida-cli-types-constrained-strings.ad[sb]` (`:839`, `:858`), `aclida-cli-argument_arena.ad[sb]` (`:598-599`), `libs/common/alire.toml` | ~40 | new SPARK units proved to 0 (except the SPARKlib `To_Byte_Span` timeout, decided in U0); `prove-unit` on 6 changed CLI units; measure: literal provability, lemma proof, the vendored units' proof time | `prove-unit` per changed unit; `prove-diff CRATE=common` and `CRATE=cli` at merge | L (5 d: 4 + 1 proof budget for the 3 open checks) |
| **U1** | Matrix removal: CI job `backend-gates`, `e2e --all-backends`, `run-all-backends.sh` and the string-backend probes, `remote_gate.sh` steps and `closing` preset, `pre_review.sh` BACKENDS, `prove_lib.sh`/`prove.sh` backend loops, `STRING_TYPE` in 52 `.gpr` and in the Makefile, per-backend dirs; docs that state the 5-backend rule (`requirements-changes.md` § 5). `anystrings` stays a dependency (standard only) until U7 | ~80 files, no Ada source | 0 | none (`standard` unchanged); the proof cache loses its backend level once | one cold `prove` (cache path change) | M (2.5 d) |
| **U2** | `libs/common` without anystrings: Algorithm R decoder (proved; today body `Off`), validator with error offset, case mapping and UCD tables (copied per study Q2), `Aclida.Containers.String_Vectors` on stored text, `Aclida.Conversion` on `UTF_8_String`, `Aclida.Errors.String_Error.Message` | `libs/common/src/*` (10 files, 61 refs) + 5–7 copied units | ~90 (61 in common + callers' conversions) | common baseline 26 (`tools/proof_baseline/common.txt`) re-measured; decoder proof is new work | `prove-diff CRATE=common`; cli dependents rebuild | M (3 d) |
| **U3** | Ingress and raw octets everywhere: `Run` (process and injected argv), environment readers (`aclida-cli-environment.adb:65`, `:70`; `i18n.adb:233-234`; `completion-shells-detect.adb:257-258`; `prerequisites-predicates.adb:53-60`; `completion-install.adb:146-196`; `root_command.adb:4319-4320`, `:9763-9768`, `:9806-9808`); `Get_Raw_Value*` mirrors for every value getter; raw retention for environment-sourced values and Aclida's own `HOME`/`XDG_*` path reads only if ADR-0045 Q5 (a); Windows per ADR-0045 Q3 | ~10 units | ~60 | arena and root reads; new raw getters proved | `prove-unit`; `prove-diff CRATE=cli` at merge | M (3 d) |
| **U4** | Terminal stack: `aclida_terminal` (40 refs; `Put_To_Sink` drops `To_UTF_8`, `aclida-terminal.adb:182`), `style` (64; `Visible_Width` without `To_UTF_8`), `reflow` (60; removes `To_Latin_1`, fixes the study § 2.7 defect, with a regression test on `"é"` and `"→"`), `layout` (1) | 8 src files + their tests (style 9, reflow 9, terminal 4 test files `with String_Types`) | ~165 | style baseline 26 re-measured; reflow/terminal baselines | `prove-diff` per crate | M (3 d) |
| **U5a** | CLI typed generics: `aclida-cli-types-*` (constrained strings, enumerations, integers, modular, floats, fixed point, booleans, boolean forms) | 19 files | 1,303 | largest public surface (study § 5: 96 + 68 + 4×60 + 37 + 30 visible) | `prove-unit` per unit; `prove-diff CRATE=cli` at merge | L (5 d) |
| **U5b** | Arguments, command, options, context, prerequisites, validation | 34 files (`arguments*` 3, `command.ad?`/`command-options`/`context*`/`prerequisites*` 12, `validation*` 19) | 109 + 267 + 177 = 553 | `arguments`/`command` are proof hot spots | `prove-diff CRATE=cli` at merge; full `closing` gate | L (4 d) |
| **U5c** | Parsing, errors, i18n, diagnostics; **salvage the pin-bump lexer contracts** (§ 4) | 19 files (`parsing-*` 7, `errors*` 2, `i18n*` 6, `diagnostics*` 4) | 109 + 99 + 85 + 30 = 323 | lexer is the first Gold unit (ADR-0003); salvaged contracts closed 6 checks on `standard` (112 → 106, pin-bump plan G2) | `prove-unit` on the lexer; `prove-diff CRATE=cli` at merge | M (3 d) |
| **U5d** | Help, completion, serialization, shortcuts | 43 files (`help*` 10, `completion*` 26, `command-serialization*` 2, `shortcuts*` 5) | 304 + 328 + 123 + 53 = 808 | `Conversion_Boundary.To_Wide` sites (22) replaced by `Aclida.UTF_8` decoding; IR dump `llr_21_command_ir_json_dump.12` simplification | `prove-unit`; `prove-diff CRATE=cli` at merge | L (4 d) |
| **U5e** | Root command, execution/hooks/middleware, environment/providers, arena/identities, the rest | `commands-root_command*` 4, `execution*`/`hooks*`/`middleware*` 10, environment/providers 7, `argument_arena*`/`identities*` 3, remaining ~10 | 319 + 48 + 55 + 7 + ~210 = ~640 | `root_command.adb` (the KI-051 K3–K8 target) | `prove-diff CRATE=cli` at merge; full `closing` gate | L (4 d) |
| **U6** | Examples and docgen: 28 example crates (848 literal wraps, 119 refs), `libs/docgen` (12 refs, 32 `To_String_Type`); `readme_quickstart` and `tools/check_readme_example.sh`; e2e goldens re-checked (`env_mapping.md:172`) | 28 crates + docgen | ~1,000 | examples' SPARK mains (`prove-unit` where present) | `prove-diff CRATE=cli` at merge (SPARK example mains) | M (3 d) |
| **U7** | Close: anystrings, uxstrings, vss_text out of every manifest and `tools/ci/siblings.txt`; project docs (AGENTS.md § Backend portability, CONTRIBUTING, lessons learned § String Types, engine/workflow tasks); interop how-to guide page (study Q4); KI-001/004/037/046 closed as obsolete; ADR-0045 → accepted; ADR-0006/0018 tombstones checked; STATUS and road plan criterion (`requirements-changes.md` § 6); grouped proof/coverage ratchet (human decision) | ~30 files | — | baselines ratcheted once | final `prove` + coverage | M (2 d) |

Total ≈ 43 developer days (U-R 1.5, U0 5, U1 2.5, U2 3, U3 3, U4 3, U5a–e 20, U6 3, U7 2). The 3,336 test
literal wraps (1,069 test refs) are **not** in this total. They go to KI-051 K6 (principle 5); the test edits that
U5 batches need for compiling (variables declared `String_Type` in tests) are included in each batch.

Group patterns for the U5 counts (run in `libs/cli/src`): `ls | grep -E '^aclida-cli-(<pattern>)'`, with the
patterns `types-`, `arguments`, `command\.ad|command-options|context|prerequisites`, `validation`, `parsing-`,
`errors`, `i18n`, `diagnostics`, `help`, `completion`, `command-serialization`, `shortcuts`, `commands-root_command`,
`execution|hooks|middleware`, `environment|value_provider|providers`, `argument_arena|identities`. 144 of 186 files
in `libs/cli/src` name `String_Type` (`grep -rlw String_Type . | wc -l`).

Each lot: own branch and worktree, fresh Terra review, gate = build, `standard` tests, e2e, flow, `prove-unit` on the
changed SPARK units, `prove-diff` NEW = 0 on the changed crates (principle 4), reqs, pot, dco, pre-review. The full
`remote_gate.sh … closing` preset (which also runs coverage) runs at U1, U5b, U5e and U7. The other merges run the
lot gate above, which already includes `prove-diff`.
After U1 the `closing` preset no longer contains `all-backends`.

## 3. Order and dependencies

```mermaid
flowchart TD
    G16[gnat16-toolchain merged] --> UR[U-R requirements and CONOPS]
    G16 --> U0[U0 prototype - phase 2]
    UR --> U0
    U0 --> GATE{{Human gate on prototype evidence}}
    GATE --> U1[U1 drop the backend matrix]
    U1 --> U2[U2 libs/common without anystrings]
    U2 --> U3[U3 ingress and raw octets]
    U2 --> U4[U4 terminal stack]
    U3 --> U5a[U5a typed generics]
    U5a --> U5b[U5b arguments, command, validation]
    U5b --> U5c[U5c parsing, errors, i18n, diagnostics]
    U5b --> U5d[U5d help, completion, serialization, shortcuts]
    U5c --> U5e[U5e root command, execution, rest]
    U5d --> U5e
    U4 --> U6[U6 examples and docgen]
    U5e --> U6
    U6 --> U7[U7 close: manifests, docs, KI, baselines]
    U7 --> L3B[lot 3b rebased and merged - Q-M2 option b]
    L3B --> K3[KI-051 K3 to K8, K6 drops test wraps]
    U4 --> S2B[2b library split: aclida_text on Aclida.UTF_8]
    K3 --> T313[T3-13]
    T313 --> S2B
    S2B --> KI045[KI-045 capacities, in octets or code points]
    KI045 --> PROOF[Proof lots T3-6a2, T3-1, T3-4]
```

Lot 3b is drawn under the recommended option of Q-M2, (b): kept frozen, rebased after U7, merged before K3. Under
option (a) it would merge before U1 instead, and the node moves above U1 with no other edge changing.

The 2b split keeps its road-plan place after T3-13. The edge U4 → 2b only says that 2b starts from a migrated
terminal stack.

## 4. Interaction with the other lots

| Lot | Interaction | Recommendation |
|---|---|---|
| **gnat16-toolchain** (in progress) | Prerequisite: SPARKlib UTF-8 compiles on GNAT 16 only; `Unbounded_String` content contracts checked on 16.1.0; proof baselines move with the toolchain anyway | U-R may start now (docs). U0 starts after the merge |
| **KI-051 K3–K8** (ADR-0044; K2 done) | K3 (limited root), K4 (handles, typed generics, `Values` reads), K4c, K5 rewrite the same units as U5a/U5b/U5e. The arena of K2 stores `String_Type` (`aclida-cli-argument_arena.ads:598-599`); with U0/U3 it stores the private stored text plus raw octets, so the arena already holds UTF-8 octets. Spans into one per-root octet buffer can come later behind the private type (ADR-0045 § 3). K4 step 0 measured spec sizes "on standard, uxstring and vss" (PLAN.md § K4): after U1 it measures one representation. K6 (16 test batches, 24.5 d) drops the test literal wraps (principle 5). K8's legacy grep adds `To_String_Type` (helper) = 0 | The brief puts this lot first, so **K3 starts after U7**. K3–K8 then write the new handle API directly in `UTF_8_String`, and nothing is migrated twice. `Get_Raw_Value` follows the K4 read form (`Values`, handle), as `Get_Value` does |
| **T3-13** (validators provable, translation at render) | Changes `Get_Message` / `Get_All_Errors` (public), which return text | After KI-051 as planned; its new signatures use `UTF_8_String` |
| **2b library split** (`aclida_text`, `aclida_vt`) | `aclida_text` owns width/wrap (lib-split `SYNTHESIS.md:77`); X9 hygiene includes the anystrings `~0.1`/`~0.3` split (`SYNTHESIS.md:22`), which U2/U7 remove. Lib-split decision D4 (Gold over text content) can use SPARKlib's ghost model (study § 3) | 2b starts from the migrated terminal stack (U4) and from `Aclida.UTF_8` in `common`. No string type is designed in 2b |
| **KI-045** (capacities derived from input size) | Capacities were counted in `String_Type` units (octets on `standard`, code points elsewhere). With one representation, each capacity is stated in octets (storage) or code points (user-visible) | After this migration (Astra analysis: "Finish before KI-045 fixes capacity units"). The KI-045 study states the unit of each capacity |
| **Frozen anystring pin-bump lot** (branch `build/anystring-pin-d13a3ef`, HEAD `fa15ed77`) | Diff: `tools/ci/siblings.txt` pin 914f551 → d13a3ef, `aclida-cli-parsing-lexer.ad[sb]` contracts (commits `12e83d49` Find_Char/Append_Token posts, `d07478a5` private subtype `Max_Token_Vector`, `d8ddcacc` format), plan. Closing gate not green (`workflow/anystring-pin-bump/plan.md` on that branch: Alire re-solve of uxstrings 0.9.4 in all-backends, tracer `vss_text` env, pot diff, `prove-flow.txt` artefact, TESTS waiver gap) | **Obsolete as a pin bump**: anystrings leaves the closure in U7 and the matrix in U1, so the pin, its per-backend counts (vss 885 legality errors, wide 223 → 140 …) and gate issue 1 have no object. **Salvage:** the lexer contract design (the 3 commits, backend-independent; `standard` 112 → 106 measured by its G2 `prove-diff`), cherry-picked into U5c and re-measured. **Keep as tooling follow-ups:** issue 4 (`prove-flow.txt` left by the flow step) and issue 5 (`pre_review.sh` reads `PRE_REVIEW_ALLOW` for MASKING only). Issue 2 (tracer `vss_text`) belongs to `engine/ada_tracer`, not to this lot. The out-of-scope overflow `lexer.ads:249:109` stays a proof-lot candidate. Close the branch after the cherry-pick |
| **Frozen lot 3b** (branch `lot3b-ki-049-050-shortcuts`, HEAD `bc718530`; T2b WIP, T3 not started) | Diff: `aclida-cli-commands-root_command.adb` (299 lines changed), `.ads` (45), `aclida-cli-shortcuts.ads`, `shortcuts-handle-callbacks.ad[sb]`, tests `aclida_shortcuts_tests.adb` (739) and `aclida_typed_booleans_tests.adb` (321), `llr_20_shell.yaml`, backlog LLR (`git diff --stat` of the merge base, 15 files, +1,683/−120). All code is `String_Type`-based. The U lots touching the same files are U0 (`root_command` `:199`, `:1553`, `Run`), U3 (`Run`, env reads) and U5e (root command) | If 3b resumes now (Q-M2 a, not recommended), it merges before U1: its closing gate still runs the five backends, and later U lots rebase on it. 3b's hunks in `root_command.adb` sit around lines 7088-7380 (e.g. `d613ad5e`), away from U0's `Run` (`:9216-9224`) and `Set_Long_Description` (`:1553`), so conflicts are expected mainly in U5e. **Recommended, Q-M2 (b): it stays frozen, rebases after U7 and merges before K3.** Conflicts are then in `root_command.adb` (shortcut add / `Add_Shortcut`, against U0, U3 and U5e) and `.ads`, plus mechanical type changes in its 739 test lines (compiling through the identity helper). Its gate then runs on `standard` only. No U lot waits for 3b |

## 5. Risks

| Risk | Mitigation |
|---|---|
| Long literals are not provable with the quantified predicate | U0 measures 3 literal sizes; fallback ASCII fast path in the predicate (study § 2.3) |
| The second direction of the SPARKlib equivalence lemma cannot be proved from SPARKlib's public contracts | U0: expose `Is_Valid_UTF_8` as an expression function in the vendored copy (the change proposed upstream) |
| The type invariant on a record holding `Unbounded_String` hits a SPARK restriction | U0 checks it first. Fallback: getters that build their result from validated inputs carry a `Post => Is_Well_Formed` ghost chain (heavier) |
| Proof regressions inside a lot | Flow and `prove-unit` during development; `prove-diff` NEW = 0 at every merge (principle 4) |
| Behaviour drift (rendered bytes, IR dump) | Byte-compare e2e goldens and the IR dump before/after each U5 batch; non-ASCII cases of lot 3 kept |
| Windows argv | Smoke test on a Windows host before 1.0.0 (ADR-0045 § 4) |

## 6. Open questions for the human

Context: Aclida (Ada 2022/SPARK command-line framework, pre-1.0) is migrating from five build-time string
backends to one UTF-8 type, `UTF_8_String`. You decided on 2026-12-01 that this lot goes before every other code lot
except the GNAT 16 toolchain lot. The migration touches about 3,500 type references in `libs/cli/src` across about 12
sub-lots.

### Q-M2. Should the frozen shortcut lot 3b resume now, or wait for the string migration?

- **Today.** Lot 3b (KI-049/KI-050: `shortcut add` refuses a real command name; expansions with options) is frozen
  by your 2026-12-01 order. T0, T1 and T2a passed review, T2b is WIP with its review fixes, and T3 has not started. It
  adds about 1,700 lines, mostly in `root_command` and the shortcut tests, all written with `String_Type`.
- **Options.**
  - (a) Resume it now, in parallel with U-R and U0 (which are docs or a branch prototype), and merge it before U1. Its
    closing gate still runs on the five backends, and the U lots rebase on it, mainly in U5e (root command). It costs
    human attention on a third track while gnat16-toolchain and this lot run; the parent handoff caps active tracks at
    2–3.
  - (b) **Keep it frozen.** Rebase it after U7 and merge it before KI-051 K3 (3b must precede K3). Expect conflicts in
    `root_command.adb` (U0, U3 and U5e change it) and type changes in its test lines, which compile through the
    identity helper. Its closing gate then runs on one backend.
  - Either is reversible.
- **Recommendation:** (b). Human attention is the bottleneck, and (b) keeps two tracks.
- **Without an answer:** (b), as your freeze order states.
