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
   crates it changes (`CRATE=cli` for U0, U3, U3w, U5a–U5e, U6, U7) with NEW = 0. While a lot is in development, between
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
| **U0** (phase 2 prototype) | `Aclida.UTF_8` (predicate expression function, `Lemma_Concatenation`, `Aclida.UTF_8_Storage` (invariant), private bridge `Aclida.UTF_8.SPARKlib_Bridge` with `Lemma_Equivalent_To_SPARKlib`, vendored renamed private minimal SPARKlib subset at `82358bd0` with its patch file (decision A1); closing the 3 open checks of the measured run (2 client literal checks, the `To_Byte_Span` postcondition); `Set_Long_Description` ×2 and `Get_Value` ×2 end to end; `Get_Raw_Value` ×2; raw octets in the arena; argv ingress in `Run`; a SPARK client unit calling with an ASCII literal, a non-ASCII literal and a 200-octet literal, proved; AUnit tests incl. the invalid-octet cases of `requirements-changes.md` § 4.5 | new: `libs/common/src/aclida-utf_8.ad[sb]`, `aclida-utf_8_storage.ad[sb]`, 4 vendored units; changed: `aclida-cli-command.ad[sb]` (`:472`, `:158`), `aclida-cli-commands-root_command.ad[sb]` (`:199`, `:1553`, `Run` `:9216-9224`), `aclida-cli-arguments.ad[sb]` (`:1351`), `aclida-cli-types-constrained-strings.ad[sb]` (`:839`, `:858`), `aclida-cli-argument_arena.ad[sb]` (`:598-599`), `libs/common/alire.toml` | ~40 | new SPARK units proved to 0 (except the SPARKlib `To_Byte_Span` timeout, decided in U0); `prove-unit` on 6 changed CLI units; measure: literal provability, lemma proof, the vendored units' proof time | `prove-unit` per changed unit; `prove-diff CRATE=common` and `CRATE=cli` at merge | L (5 d: 4 + 1 proof budget for the 3 open checks) |
| **U1** | Matrix removal: CI job `backend-gates`, `e2e --all-backends`, `run-all-backends.sh` and the string-backend probes, `remote_gate.sh` steps and `closing` preset, `pre_review.sh` BACKENDS, `prove_lib.sh`/`prove.sh` backend loops, `STRING_TYPE` in 52 `.gpr` and in the Makefile, per-backend dirs; docs that state the 5-backend rule (`requirements-changes.md` § 5). `anystrings` stays a dependency (standard only) until U7 | ~80 files, no Ada source | 0 | none (`standard` unchanged); the proof cache loses its backend level once | one cold `prove` (cache path change) | M (2.5 d) |
| **U2** | `libs/common` without anystrings (decision A2): Algorithm R decoder (proved; today body `Off`), validator with error offset, case mapping copied with its generator (`anystring/tools/ucd`: `regenerate.sh`, `src/ucd_generator.adb`) and **regenerated from UCD 18.0.0** (today 15.1.0, `anystring/src/anystrings_ucd_case.ads:4-6`): fetch the 18.0.0 data files, regenerate, review the case-mapping diff 15.1 → 18.0, extend the regression cases, re-prove the table unit; `UNICODE_VERSION` constant and the umwi consistency check (§ 2.1); `Aclida.Containers.String_Vectors` on stored text, `Aclida.Conversion` on `UTF_8_String`, `Aclida.Errors.String_Error.Message` | `libs/common/src/*` (10 files, 61 refs) + 5–7 copied units + the generator | ~90 (61 in common + callers' conversions) | common baseline 26 (`tools/proof_baseline/common.txt`) re-measured; decoder proof and the regenerated case tables are new work | `prove-diff CRATE=common`; cli dependents rebuild | L (4.5 d: 3 + 1.5 for the 18.0.0 regeneration) |
| **U3** | Ingress and raw octets everywhere: `Run` (process and injected argv), environment readers (`aclida-cli-environment.adb:65`, `:70`; `i18n.adb:233-234`; `completion-shells-detect.adb:257-258`; `prerequisites-predicates.adb:53-60`; `completion-install.adb:146-196`; `root_command.adb:4319-4320`, `:9763-9768`, `:9806-9808`); `Get_Raw_Value*` mirrors for every value getter; a non-ASCII argv prefix keeps the received octets (A-U2-7, option C deferred here); raw retention for environment-sourced values, and Aclida's own `HOME`/`XDG_*` path reads use the raw octets (decision A5); the OS ingress seam `Aclida.OS_Ingress` with its POSIX body (the Windows body is U3w) | ~10 units | ~60 | arena and root reads; new raw getters proved | `prove-unit`; `prove-diff CRATE=cli` at merge | M (3.5 d: 3 + 0.5 for the environment raw octets) |
| **U3w** (Windows ingress, A3) | `Aclida.OS_Ingress` Windows body: `GetCommandLineW`, `GetEnvironmentVariableW`, `GetEnvironmentStringsW` / `FreeEnvironmentStringsW` bindings (`Off`, a few lines each); SPARK argument splitter on `Wide_String` (Microsoft C run-time rules, ADR-0045 § 4.1); UTF-16 → WTF-8 encoder and UTF-16 → text decoder (one U+FFFD per unpaired surrogate); `Aclida.UTF_8.WTF_8` (`Is_WTF_8`, `To_UTF_16`, round-trip proved); differential test of the splitter against `Ada.Command_Line` on a Windows host; Windows e2e (non-BMP, unpaired surrogate via `CreateProcessW`, empty argument, quoted spaces, environment value); check of GNAT's file-name encoding on Windows; guide note | new: `libs/common/src/aclida-utf_8-wtf_8.ad[sb]`, `aclida-os_ingress*` Windows body and its project-file selection; tests | ~20 (ingress seam only; the raw storage comes from U3) | splitter, encoder, decoder and round trip proved; `Off` bodies listed in `docs/proof/boundaries.md` | `prove-unit` on the new units; `prove-diff CRATE=common` and `CRATE=cli` at merge; Windows job (CI-W, `windows.yml`) green, U3w adding to that same job the native build of `libs/common` and `libs/cli`, the ingress unit tests, the exact WTF-8 octets, the differential splitter test and the child of the transport harness switched to `Aclida.OS_Ingress`, and removing the « en attente — U3w » marks; the required-check setting stays human | L (5 d, upper end of the 3–5 d estimate: the C run-time splitting rules and the differential oracle are the uncertain part) |
| **CI-W** (Windows CI job, A-W1; W1 = option A) | One job `windows-ingress` on GitHub-hosted `windows-latest` x64, in its own file `.github/workflows/windows.yml` (outside `tools/ci/ci_plan.sh`, `ci.yml` and the local gate, all unchanged). Triggers: every pull request targeting `main`, every push to `main` (no path filter), every push to `ci/windows-*` (recognition), a weekly schedule and manual dispatch; the required check is set by a human when U3w merges. Content: Alire 2.1.1 with `gnat_native` 16.1.0 and `gprbuild`; the pinned `gnatprove` 16.1.0 installed and checked by version (no proof on Windows); sibling checkouts and termicap built at their pins; a standalone UTF-16 transport harness (`tools/ci/windows_ingress_harness`, no Aclida dependency) that launches a child through `CreateProcessW` with a UTF-16 command line and environment block and compares the code units exactly (empty argument, quotes, backslashes, non-BMP, lone surrogates, environment value). The native build of `libs/common` and `libs/cli`, the ingress unit tests, the exact WTF-8 octets, one U+FFFD per lone surrogate and the differential splitter test are listed as « en attente — U3w » in the run summary and never block | `.github/workflows/windows.yml` and `tools/ci/windows_ingress_harness/` (new) | — | none | — | M (1.5 d: the hosted-image toolchain installation and the termicap build on Windows are unmeasured) |
| **UM1** (umwi hygiene, optional) | umwi is already on UCD 18.0.0 (`tools/ci/siblings.txt:31-32`, umwi `20ffbd5`), so A2 needs **no** umwi update. Optional: pin the UCD version in `umwi/generator/refresh.sh:20-23` (today `…/UCD/latest/…`), record it in the generated header and as a constant, and fix the stale 15.0.0 comment (`umwi/src/umwi.ads:84`). Own worktree and branch in `../umwi`, pin bump in `tools/ci/siblings.txt`; the human OK for umwi updates is given (A2); push needs the parent's OK; upstream is `mosteo/umwi` (`siblings.txt:32`), so an upstream pull request is opened by the human | umwi: 3 files; Aclida: `tools/ci/siblings.txt` | — | none in Aclida | — | S (0.5 d) |
| **U4** | Terminal stack: `aclida_terminal` (40 refs; `Put_To_Sink` drops `To_UTF_8`, `aclida-terminal.adb:182`), `style` (64; `Visible_Width` without `To_UTF_8`), `reflow` (60; removes `To_Latin_1`, fixes the study § 2.7 defect, with a regression test on `"é"` and `"→"`), `layout` (1) | 8 src files + their tests (style 9, reflow 9, terminal 4 test files `with String_Types`) | ~165 | style baseline 26 re-measured; reflow/terminal baselines | `prove-diff` per crate | M (3 d) |
| **U5a** | CLI typed generics: `aclida-cli-types-*` (constrained strings, enumerations, integers, modular, floats, fixed point, booleans, boolean forms) | 19 files | 1,303 | largest public surface (study § 5: 96 + 68 + 4×60 + 37 + 30 visible) | `prove-unit` per unit; `prove-diff CRATE=cli` at merge | L (5 d) |
| **U5b** | Arguments, command, options, context, prerequisites, validation | 34 files (`arguments*` 3, `command.ad?`/`command-options`/`context*`/`prerequisites*` 12, `validation*` 19) | 109 + 267 + 177 = 553 | `arguments`/`command` are proof hot spots | `prove-diff CRATE=cli` at merge; full `closing` gate | L (4 d) |
| **U5c** | Parsing, errors, i18n, diagnostics; **salvage the pin-bump lexer contracts** (§ 4) | 19 files (`parsing-*` 7, `errors*` 2, `i18n*` 6, `diagnostics*` 4) | 109 + 99 + 85 + 30 = 323 | lexer is the first Gold unit (ADR-0003); salvaged contracts closed 6 checks on `standard` (112 → 106, pin-bump plan G2) | `prove-unit` on the lexer; `prove-diff CRATE=cli` at merge | M (3 d) |
| **U5d** | Help, completion, serialization, shortcuts | 43 files (`help*` 10, `completion*` 26, `command-serialization*` 2, `shortcuts*` 5) | 304 + 328 + 123 + 53 = 808 | `Conversion_Boundary.To_Wide` sites (22) replaced by `Aclida.UTF_8` decoding; IR dump `llr_21_command_ir_json_dump.12` simplification | `prove-unit`; `prove-diff CRATE=cli` at merge | L (4 d) |
| **U5e** | Root command, execution/hooks/middleware, environment/providers, arena/identities, the rest | `commands-root_command*` 4, `execution*`/`hooks*`/`middleware*` 10, environment/providers 7, `argument_arena*`/`identities*` 3, remaining ~10 | 319 + 48 + 55 + 7 + ~210 = ~640 | `root_command.adb` (the KI-051 K3–K8 target) | `prove-diff CRATE=cli` at merge; full `closing` gate | L (4 d) |
| **U6** | Examples and docgen: 28 example crates (848 literal wraps, 119 refs), `libs/docgen` (12 refs, 32 `To_String_Type`); `readme_quickstart` and `tools/check_readme_example.sh`; e2e goldens re-checked (`env_mapping.md:172`) | 28 crates + docgen | ~1,000 | examples' SPARK mains (`prove-unit` where present) | `prove-diff CRATE=cli` at merge (SPARK example mains) | M (3 d) |
| **U5f** (test tree off anystrings, A-U5e-1) | **Done, awaiting merge** (no merge date). `libs/*/tests` has 0 anystrings references in code, checked by `workflow/utf8-u5f/check_no_anystrings.sh` (RC 0 on every test tree). `Ada.Strings.Unbounded` is also gone outside `libs/docgen/tests` (kept for U6). Fixed text is `String` or `UTF_8_String`. Variable text is stored in `Ada.Containers.Indefinite_Holders` (one value) or `Ada.Containers.Indefinite_Vectors` (lists); no new bounded container. The environment adapter is `Ada.Environment_Variables` (`""` when the variable is absent or on exception, as before). Shared helper `Aclida_UTF8_Test_Text.To_Latin_1` is the historical Latin-1 projection, direct traversal, with 5 tests. The identity `Aclida_UTF8_Test_Text.To_String_Type` stays until KI-051 K6. Foreign `Termicap` records are built with `<>` or the public XTVERSION parser. Suite: 4 360 tests (4 355 + 5 helper), 0 failures. Test manifests keep anystrings until U7 | ~106 test units | 645 refs + 1,431 wraps (count at `21c368d2`, recount after U5e) | none (test code) | none | M (2–4 d) |
| **U7** | Test manifests can now drop anystrings (no test tree depends on it after U5f). Close: anystrings, uxstrings, vss_text out of every manifest and `tools/ci/siblings.txt`; project docs (AGENTS.md § Backend portability, CONTRIBUTING, lessons learned § String Types, engine/workflow tasks); interop how-to guide page with verified conversion examples compiled and run in a guide example crate (decision A4); KI-001/004/037/046 closed as obsolete; ADR-0045 text checked against what was built (accepted 2026-12-01); ADR-0006/0018 tombstones checked; STATUS and road plan criterion (`requirements-changes.md` § 6); grouped proof/coverage ratchet (human decision) | ~30 files | — | baselines ratcheted once | final `prove` + coverage | M (2 d) |

Total ≈ 51.5 developer days (U-R 1.5, U0 5, U1 2.5, U2 4.5, U3 3.5, U3w 5, CI-W 1.5, U4 3, U5a–e 20, U6 3, U7 2), plus
2–4 d for U5f (A-U5e-1), plus
0.5 d if the optional UM1 is done. The previous total was 43 d; the recorded answers add 8.5 d (A2 regeneration 1.5,
A5 environment raw 0.5, A3 Windows ingress 5, and the Windows CI job 1.5 under A-W1). The 3,336 test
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

### 2.1 Unicode version check (decision A2)

- **Latest released Unicode version: 18.0.0**, dated 2026 September 16 on <https://www.unicode.org/versions/latest/>
  (read 2026-12-01; the page still shows a "preliminary draft" banner, and an IETF draft also states the 16 September 2026
  release: <https://www.ietf.org/archive/id/draft-faltstrom-unicode-18-04.html>). It is not 15.1.
- **anystrings' case tables (to copy): UCD 15.1.0**, `anystring/src/anystrings_ucd_case.ads:4-6` (anystring
  `914f551`). They are regenerated from 18.0.0 in U2.
- **umwi: UCD 18.0.0.** Aclida pins umwi `20ffbd5` (`tools/ci/siblings.txt:31-32`: "UCD 18.0.0 tables (20ffbd5)").
  The sibling checkout `/home/heziode/workspaces/umwi` is at `20ffbd5` ("chore: refresh Unicode data tables (UCD
  18.0.0) (#4)", 2026-11-06), and its generated tables carry Emoji 18.0 entries (`umwi/src/umwi-generated.ads:985`,
  `:1125`, `:1157`). **umwi is not behind, so no umwi update task is needed for A2.**
- **Caveat.** umwi's generator fetches `…/Public/UCD/latest/…` (`umwi/generator/refresh.sh:20-23`), so the version is
  recorded only in the commit message and in Aclida's sibling note, and a comment still names 15.0.0
  (`umwi/src/umwi.ads:84`). The optional UM1 fixes that.
- **Consistency check (in U2).** `Aclida.UTF_8.UNICODE_VERSION = "18.0.0"`. A gate script compares it with the
  version recorded for the umwi pin in `tools/ci/siblings.txt`, or with umwi's own constant once UM1 lands. A future
  Unicode release updates both in one lot.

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
    U3 --> U3w[U3w Windows ingress]
    CIW[CI-W Windows job] --> U3w
    U3w --> U7
    UM1[UM1 umwi hygiene - optional] -.-> U7
    U3 --> U5a[U5a typed generics]
    U5a --> U5b[U5b arguments, command, validation]
    U5b --> U5c[U5c parsing, errors, i18n, diagnostics]
    U5b --> U5d[U5d help, completion, serialization, shortcuts]
    U5c --> U5e[U5e root command, execution, rest]
    U5d --> U5e
    U4 --> U6[U6 examples and docgen]
    U5e --> U6
    U5e --> U5f[U5f test tree off anystrings]
    U5f --> U7
    U6 --> U7[U7 close: manifests, docs, KI, baselines]
    U7 --> L3B[lot 3b rebased and merged - decision A7]
    L3B --> K3[KI-051 K3 to K8, K6 drops test wraps]
    U4 --> S2B[2b library split: aclida_text on Aclida.UTF_8]
    K3 --> T313[T3-13]
    T313 --> S2B
    S2B --> KI045[KI-045 capacities, in octets or code points]
    KI045 --> PROOF[Proof lots T3-6a2, T3-1, T3-4]
```

Lot 3b follows decision A7 (2026-12-01): kept frozen, rebased after U7, merged before KI-051 K3. U3w runs after U3
(it plugs a second body into the ingress seam U3 creates) and in parallel with U4 and the U5 batches. It needs the
CI-W job for its gate, and U7 closes only after it. The dashed edge marks the optional UM1.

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
| **Frozen lot 3b** (branch `lot3b-ki-049-050-shortcuts`, HEAD `bc718530`; T2b WIP, T3 not started) | Diff: `aclida-cli-commands-root_command.adb` (299 lines changed), `.ads` (45), `aclida-cli-shortcuts.ads`, `shortcuts-handle-callbacks.ad[sb]`, tests `aclida_shortcuts_tests.adb` (739) and `aclida_typed_booleans_tests.adb` (321), `llr_20_shell.yaml`, backlog LLR (`git diff --stat` of the merge base, 15 files, +1,683/−120). All code is `String_Type`-based. The U lots touching the same files are U0 (`root_command` `:199`, `:1553`, `Run`), U3 (`Run`, env reads) and U5e (root command) | **Decision A7 (2026-12-01): it stays frozen, rebases after U7 and merges before K3.** 3b's hunks in `root_command.adb` sit around lines 7088-7380 (e.g. `d613ad5e`). Conflicts are then in `root_command.adb` (shortcut add / `Add_Shortcut`, against U0, U3 and U5e) and `.ads`, plus mechanical type changes in its 739 test lines (compiling through the identity helper). Its gate then runs on `standard` only. No U lot waits for 3b |

## 5. Risks

| Risk | Mitigation |
|---|---|
| Long literals are not provable with the quantified predicate | U0 measures 3 literal sizes; fallback ASCII fast path in the predicate (study § 2.3) |
| The second direction of the SPARKlib equivalence lemma cannot be proved from SPARKlib's public contracts | U0: expose `Is_Valid_UTF_8` as an expression function in the vendored copy (the change proposed upstream) |
| The type invariant on a record holding `Unbounded_String` hits a SPARK restriction | U0 checks it first. Fallback: getters that build their result from validated inputs carry a `Post => Is_Well_Formed` ghost chain (heavier) |
| Proof regressions inside a lot | Flow and `prove-unit` during development; `prove-diff` NEW = 0 at every merge (principle 4) |
| Behaviour drift (rendered bytes, IR dump) | Byte-compare e2e goldens and the IR dump before/after each U5 batch; non-ASCII cases of lot 3 kept |
| Windows splitting differs from `Ada.Command_Line` (`""` in quotes, program name, wildcards) | U3w differential oracle on a fixed vector set; each difference resolved in the lot, never silently shipped |
| GNAT's narrow file APIs on Windows do not use UTF-8 for file names | U3w checks it; the guide states the GNAT setting, and `To_UTF_16` covers wide calls |
| The repository goes private again and the Windows job draws on the compute allowance | A-W1 reopens as a human choice only if the allowance forces a trade between spending and pre-merge coverage |

## 6. Answers recorded 2026-12-01 and open questions

- **Q-M2** (lot 3b): answered **A7**, "Q-M2 = (b) lot 3b stays frozen, rebased after U7, merged before KI-051 K3."
- **Q-U5e-1** (test tree vs U7, 2026-12-27): answered **A-U5e-1**, option A: a new lot U5f moves `libs/cli/tests/src` off anystrings after U5e (parallel with U6 allowed), before U7; gate = 0 anystrings reference in the tests and the full suite green (`workflow/utf8-u5e/questions.md`).
  Applied in § 3 and § 4.
- **Q-M1** was dropped in review round 1 (the merge gate is not relaxed, principle 4).
- Verbatim record: `workflow/utf8-string-type/questions.md`.

- **Q-W1** (Windows CI runner and triggers): **decided, see A-W1** (`questions.md`). It is a planning decision of the
  orchestrator, with an Astra second opinion (`second-opinion-astra-ci.md`): GitHub-hosted `windows-latest`, every
  pull request to `main` and every push to `main` plus weekly and dispatch, and a required check from U3w on. Applied
  in the CI-W row of § 2.
- **W1** (human, 2026-12-08, Q-CIW-1 in `workflow/utf8-ciw/questions.md`): **option A**. The CI-W job ships the
  toolchain, termicap and the standalone `CreateProcessW` harness now; the build of `libs/common` and `libs/cli` and
  the ingress tests are shown as « en attente — U3w » in the run summary and added by U3w, because `src/windows` does
  not exist before U3w. The CI-W row of § 2 and the U3w row are corrected accordingly in the CI-W lot (T1).

Open questions for the human: none.
- **U5a short names (2026-12-11, A-U5a-1/5/7)**: the option short name becomes one Unicode code point, typed by
  subtypes of `Wide_Wide_Character` in a new package `Aclida.CLI.Short_Names` (`Optional_Short_Name` with sentinel
  `No_Short`, and `Short_Name` without it). U5a leaves every `Short_Name` parameter unchanged; **U5c** switches it in
  one cross-cutting commit (type, storage in `Arguments`/`Command.Options`, lexer recognition, attached-value lookup,
  help, IR, built-in `-h`/`-V`). Admitted domain (A-U5a-6, 2026-12-11): Unicode letters and decimal digits,
  General_Category `Lu Ll Lt Lm Lo Nd` of UCD 18.0.0, from a generated interval table, with a predicate provable
  without locale (a superset of the POSIX XBD 12.2 Guideline 3 alnum set). Consequences in the same U5c commit: the
  help fallback `-?` becomes long-only (like `-V`); the lexer tests on `-@` and `-=` become negative tests;
  `llr_8_parse.22` is amended with a `meta.decision`; the guide documents the POSIX reservation of `-W` and the
  `-o=file` difference with getopt (Aclida yields `file`, getopt `=file`). U5c
  must also fix `Assign_Locations`, which reads `=` at a code-point position used as a byte index
  (`aclida-cli-parsing-lexer.adb:345, 436, 636`).
