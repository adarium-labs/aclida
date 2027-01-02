# Private packages study — synthesis (r4)

Base: main 9e089926, branch `docs/private-packages-study`. Inputs: `BRIEF.md`, `inventory.md`, `spike-report.md`
(with its Provenance column), `claude.md` (Opus 5.5), `codex.md` (gpt-6.2-astra), `review-of-claude-by-astra.md`,
`review-of-codex-by-claude.md`, `review-of-synthesis-by-astra-r1.md` (final review, round 1: DO NOT SHIP, three P1s,
applied in r2), `review-of-synthesis-by-astra-r2.md` (round 2: DO NOT SHIP, two P1s and five P2/P3, applied in r3),
`review-of-synthesis-by-astra-r3.md` (round 3: DO NOT SHIP, three P1s and four P2/P3, dispositions in § 9). The two
studies each got DO NOT SHIP (two P1 each). This synthesis keeps their agreed parts and applies the
review findings, naming the finding wherever it departs from a study. The studies stay unchanged as records.

Evidence labels:
- **[alr-r]**: replayed through `alr build` under the rule (spike-report § Compliance note: R1, R2, R3 build tree);
- **[alr-o]**: an original run through alr (spike-report Provenance "via alr (original)", e.g. A1, C3; the
  Claude spike CL1–CL4, `claude.md` § 3.4);
- **[direct]**: gprbuild or gnatprove called directly, against the project rule, not replayed (D10–D13, E1, E2,
  B1–B8, G1, G2);
- **[code]**: read in the repository;
- **[A]**: assumption or proposal.

No conclusion below rests on a [direct] result alone.

## 1. Answer

- **Feasible: yes.** Two mechanisms are enforced by the tools, and they are independent checks that complement
  each other.
  - **Ada private children: gnat1 checks them by name hierarchy.** Only the parent's subtree can name a private
    child:
    - the bodies of that subtree;
    - its private descendants;
    - the private part of its public descendants, through `private with`.

    Any other unit is refused (RM 10.1.2(8-11), 10.1.1(11-12), 8.1) [code: `check_framework_only.sh:12-15,56-58`,
    the negative probe in the closing line; alr-o: C1, and A1 (inferred provenance)]. The project already relies
    on this: 72 of 216 specs are effectively hidden, 67 with the keyword plus 5 public descendants of private units
    (both reviews CONFIRMED).
  - **GPR stand-alone library `Library_Interface`: gprbuild checks it by project, at the client's compile
    phase.** The message is `Unit "main" cannot import unit "pp_lib.internal": it is not part of the interfaces of
    its project` [alr-r: R1]. It checks direct `with`s only. This is the closest equivalent of JPMS `exports`.
  - **The two checks are independent** (final review P1-1):
    - opening the GPR interface does not lift Ada privacy;
    - listing a private unit does not make it nameable outside its subtree.
- **Neither mechanism gives JPMS qualified exports (`exports p to m`) keyed on crate identity** (both reviews, P1).
  - **The closest:** a private child of the family root `Aclida`, listed in the producer's interface. Any `Aclida.*`
    unit, in any crate, can name it; a root outside `Aclida` cannot.
  - **In production already:** `Aclida.UTF_8_Storage` is private (`libs/common/src/aclida-utf_8_storage.ads:30`)
    and named from about 100 cli source files, 60 of them with a standalone with-clause line [code].
  - **The list matters too:** under a stand-alone library, an unlisted unit is refused even to a legitimate
    descendant in another project [alr-r: R2].
  - **The limit:** the "family" is a name subtree, not a set of crates. A user unit named `Aclida.X` gets in
    [alr-r: R2; alr-o: C3]. Only policy closes this, in the way Java reserves `java.*`.
- **Convention (`*.Internal`).** No tool enforces it. Renaming churns the keys of `implemented_by` (by unit name)
  and of `tools/proof_baseline/*.txt` (by file).
  - It stays limited to units that must be public children for language reasons:
    `libs/cli/src/aclida-cli-commands-root_command-internal.ads:8-13` [code].
- **Relevant: yes, moderately.**
  - **Today:** about 60 non-API library units can be `with`ed by any client (§ 3). From 1.0.0 on, each one is de
    facto API and constrains semver.
  - **Benefit:** a smaller supported surface and freedom after 1.0.
  - **Not a proof saving:** 1.0.0 requires 0 unproved checks on all `SPARK_Mode => On` code of `libs/cli`, public
    or not, plus a proved client call of the public API with string literals
    (`docs/plans/2026-11-22-road-to-1.0.0.md:9-13`).
- **When:**
  - now: the policy, documents only;
  - the code after lot 2b phase 1, starting with a pilot on `libs/cli` that ends in a go/no-go;
  - the lexer and parser units with KI-045, before T3-6a2;
  - the ledger review as part of release finishing (lot 11, proposal).
  - Estimate: **11.5–17.5 developer-days** (§ 5), a planning estimate that becomes firm after PP-1.

## 2. Java → Ada mapping (the human's stated intent)

| Java / JPMS | Aclida equivalent | Enforced by | Limit |
|--|--|--|--|
| module | one GPR library project = one Alire crate | — | today `aclida_style.gpr` compiles `../common/src` (`libs/style/aclida_style.gpr:14-16`); lot 2b X9 gives each source directory one owning project (`workflow/lib-split-study/SYNTHESIS.md:69,137`) |
| `exports p` | unit listed in `Library_Interface` | gprbuild [alr-r: R1] | direct `with`s only; a client instance of a public generic whose body uses unlisted units builds, with a producer warning [alr-o: CL2] |
| non-exported package | unit not listed | gprbuild [alr-r: R1] | — |
| `exports p to m` | private child of `Aclida`, listed | gnat1 (name) + gprbuild (project) | recipient = `Aclida.*` namespace, not a crate; bypass by a user `Aclida.X` unit |
| package-private | private part, body, or private child of the parent | gnat1 | a public spec names it only via `private with`, in its private part |
| `--add-exports` | scenario value `open` that drops `Library_Standalone` and `Library_Interface` (white-box builds) [A] | set by the manifest of a test root only; the default is `closed` | opens the producer for that whole build; Ada privacy unchanged; a user who sets it is unsupported |
| reserved `java.*` | ADR statement "client units named `Aclida.*` are unsupported" | policy + probe | not enforceable |

"Visible to my library, not to the user" is obtained by combining both mechanisms with a **support ledger**. The
ledger is a human-reviewed list of the units whose behaviour is promised (codex.md § Executive answer).

The GPR list is wider than the ledger. It must also contain:
- (a) the family-shared units that other Aclida crates `with` directly. For example, cli `private with`s storage
  owned by style's project (`libs/cli/src/aclida-cli-context.ads:104`), so a user-only list would break the
  framework's own build (Astra P1 on claude.md);
- (b) the units that a listed spec needs, and the units that the **body** of a listed generic needs (the closure).
  The producer warns for both: CL2 names `G_Lib.helper` "needed by the body of `G_Lib.gen`" [alr-o: CL2;
  `spikes/private-packages/claude/g_lib/src/g_lib-gen.adb:1-5`]. Production has the same shape: the body of the
  public generic `Aclida.CLI.Types.Constrained.Integers` withs nine other Aclida units
  (`libs/cli/src/aclida-cli-types-constrained-integers.adb:14-24`) [code].

These extra entries are importable by a user but not supported. Keeping them Ada-private where possible leaves
only the `Aclida.*` bypass.

**The support promise and the 1.0 client-proof criterion use the ledger, not the GPR list** (final review P1-3).

## 3. Inventory (BRIEF 1) and facts corrected by the reviews

The inventory's U / X / H / T status is a proxy:
- **U**: seen in the guide or the examples;
- **X**: withed outside its parent hierarchy;
- **H**: confined to its hierarchy;
- **T**: test exposure or a seam hint.

It is not a settled API (`inventory.md:19-25`).

| Crate | specs | U | X | H | T | effectively hidden | remaining candidates (A/B/C/D) |
|--|--:|--:|--:|--:|--:|--:|--|
| common | 54 | 10 | 4 | 38 | 2 | 40 | 2/1/0/1 |
| cli | 137 | 51 | 28 | 27 | 31 | 31 | 16/11/17/11 |
| style | 2 | 1 | 0 | 1 | 0 | 1 | 0 |
| reflow | 1 | 1 | 0 | 0 | 0 | 0 | 0 |
| layout | 1 | 0 | 0 | 1 | 0 | 0 | root only |
| aclida_terminal | 2 | 1 | 0 | 0 | 1 | 0 | 1/0/0/0 |
| docgen (executable, not a library) | 19 | 0 | 6 | 4 | 9 | 0 | out of scope |

Sources: `inventory.md:29-41,297-311`; effectively hidden and A/B/C/D from `review-of-claude-by-astra.md` finding 3.

Candidate bins, by measured direct edges only and before the semantic audit:
- **A**: only in-hierarchy withers;
- **B**: named by an ordinary (not `private`) `with` clause on a public spec of the same hierarchy;
- **C**: out-of-hierarchy withers in bodies or through `private with`; some of these can be moved under a common
  parent;
- **D**: named by an ordinary `with` clause on an out-of-hierarchy public spec.

The scanner records context clauses; it does not resolve where the unit is used (`inventory.md:22-25`). A B unit
used only in the private part of its wither can still take a `private with` conversion. So the 60 are
candidates, and PP-1 establishes which units need public exposure (r2 review finding 5).

Other consumers:
- **Examples:** they import 50 units, none of them private.
- **docgen:** it imports 17 units of other crates, and 1 of them is non-API (`Aclida.CLI.Diagnostics.Rendering`,
  `libs/docgen/src/aclida_docgen-options.adb:47,612,618`).
- **The P4 seam:** the lexer and parser keep their string entry points in their private parts. Test-owned children
  of the **public** `Lexer` and `Parser` expose them to the tests
  (`libs/cli/tests/src/aclida-cli-parsing-lexer-test_seam.ads:13-32`; `inventory.md:313-324`).

| Study claim | Correction | Source |
|--|--|--|
| 67 hidden | 72 effectively hidden | both reviews |
| 61 candidates, 20 in A | 60 candidates (table above) | Astra F3 |
| class A = add the keyword and fix the tests | not keyword-only: `Aclida.CLI.Execution` (API) publicly renames `Middleware_Chain` and `Middleware_Chain.Callbacks` and exposes types and `Proceed` through them (`libs/cli/src/aclida-cli-execution.ads:19,40-41,80-84`). Every candidate needs an audit of visible renamings, subtypes, generic instances and contracts | Astra F1 (P1) |
| about 22 test lines, or "all 233 edges break" | the 97 units / 233 edges are inventory inputs, not failing tests. They include docgen tests importing docgen, a negative fixture and legal descendant bodies (`inventory.md:395,424-438`). Real churn is counted in PP-1, per positive test file, owning project, exact parent and scenario | Claude review F4; final review P1-1 |
| a user-only interface list keeps the family building | false (§ 2 (a)) | Astra F2 (P1) |
| installed client fails on `private with` (D11), VERIFIED | [direct] only. Through alr the client builds and runs, with the producer warning `Unit … is not in the interface set but it is needed by the spec of …` [alr-r: R3]; `alr install --prefix` installs nothing | Claude review F2 (P1) |
| SPARK idiom through a private helper proves (G1) | [direct] only. The idiom is legal and in production: a private completion in `libs/cli/src/aclida-cli-validation.ads:105,426-427` | Claude review F2; final review F8 |
| 26 whole cli specs Off | textual count, nested Off regions included | Astra F6 |
| new client gates needed | reuse `check-client` (`Makefile:291-292`) and `probe-framework-only` (`tools/gate_steps.txt:22,24`) | Claude review F3 |

## 4. SPARK, flow, coverage, traceability (BRIEF 4)

- **Proof.**
  - Adding `private` to a unit is not expected to change its VCs [A].
  - A visible contract cannot name a private unit. It goes through a visible query completed in the private part:
    legal, and already in use [code].
  - Moves or renames change the proof-baseline keys. Old and new findings are compared before any baseline
    update.
  - Stable names mean stable keys, not identical VCs, flow results or findings. The normal gates still run on the
    real diff.
- **Flow and GNAT 16.1 limits.**
  - The known limit today is the expansion defect that forces a nested Off package in `Context`
    (`libs/cli/src/aclida-cli-context.ads:794-798`, A-T2-4). It is independent of privacy.
  - The historical limited-view diagnostics (`docs/plans/2026-10-31-track3-spark-prep.md:42,448-450`) concern
    limited `with`, not `private with` nor stand-alone libraries.
  - Flow on a stand-alone library is not measured; it is pilot oracle (c), run on `libs/cli` in `closed`.
- **Coverage.** gnatcov instruments the library project, then builds the instrumented sources
  (`Makefile:679-689`).
  - Its roots are the test crates (`COVERAGE_CRATES`, `Makefile:596-600`). Four of them reach cli: the three cli
    test crates, set to `open`, and `libs/docgen/tests`, which builds cli in `closed` as an ordinary consumer and
    instruments only docgen (§ 5, per-root table). cli is instrumented only in `open` roots. There the library is
    not stand-alone [A, § 2], so the current gate never needs gnatcov on a stand-alone library. Pilot oracle (d)
    checks that nothing regresses, root by root.
  - Coverage measured in the open configuration is evidence for that configuration only. The sources are the same;
    only the packaging differs.
- **Traceability.** Neither the keyword nor the interface list renames anything, so `--@covers`, `implemented_by`,
  `code_inventory.json` and `trace-check` keep their keys. Added seams and moved tests go through the normal trace
  gate.
- **Off boundaries** (`docs/proof/boundaries.md`): unchanged. Ada privacy does not depend on SPARK mode.

## 5. Schedule and sub-lots (BRIEF 6)

Accepted sequence (Astra CONFIRMED against `STATUS.md:108-109,158-161` and the road plan `:44-55,64-77`):
1. KI-051 K3–K8;
2. T3-13;
3. lot 2b phase 1;
4. KI-045 study and implementation;
5. T3-6a2, T3-1, T3-12 and T3-9 (T3-9 may move earlier);
6. T3-4;
7. lots 11 and 12.

Why the code waits for 2b phase 1:
- **KI-051 K4–K6** rework most B/D units: handles, callbacks, identities and the argument arena. K6 rewrites the
  tests in 16 batches, about 24.5 d (`workflow/ki-051-root-ownership/PLAN.md:85-90`).
- **Lot 2b** changes crate boundaries and source ownership.
- **Lexer and parser** types change in KI-045. Their exposure is settled there, before T3-6a2.
- **Before T3-4:** the ledger and the interface lists are final before T3-4. That way the string-literal client
  proof runs against the final closed surface.

Codex placed its pilot *during* 2b (`codex.md:83-86`). This synthesis places it just after 2b phase 1, so that it
runs on the final crate shapes.

| Sub-lot | Content | When | Days |
|--|--|--|--|
| PP-0 | ADR "library visibility policy": § 2 rules, ledger vs GPR list, reserved `Aclida.*` namespace, rule for new units (born private unless a cross-hierarchy wither forces otherwise), reviewer checklist line | now, documents only, after Q1, Q2 and Q5 | 1 |
| PP-1 | fresh inventory after 2b phase 1 + per-unit audit: visible renamings, subtypes, generic instances, contracts, family-shared direct imports, closure of listed specs **and of listed generic bodies** (CL2); where each B/D unit is used (visible or private part); positive test files affected, per owning project, exact parent and scenario, with one seam migration prototyped; the pilot interface list of `libs/cli` | after 2b phase 1 | 1.5–2 |
| PP-2 | pilot on `libs/cli`, one oracle per question (table below), including the new client-proof fixture, the probe extensions and the per-root configuration evidence; go/no-go | after PP-1, after Q3/Q4 | 3–4 |
| PP-3 | `private` on the audited candidates (seams on the P4 pattern, or moves), `private with` conversions, redesign of the leaks found (including the docgen operation of Q6-A, about 0.5 d) | after PP-2; may overlap the KI-045 study | 3–5 |
| PP-4 | `Library_Interface` on the other library crates under a per-crate scenario `closed`/`open`, and the PP-2 probes extended to them; `check-client`, the examples, docgen and `probe-framework-only` in `closed`; D9 warning as a build error (log check over producer builds that rebuilt the library, as in PP-2 (a), generic bodies included). Lists final only after PP-5 | after PP-2, alongside PP-3 | 2–3 |
| PP-5 | lexer/parser exposure once the KI-045 types are final; P4 seams rechecked | with KI-045, before T3-6a2 | 0.5–1.5 |
| PP-6 | ledger and lists reviewed against the API reference pages (proposed as the 1.0 API review) | lot 11 | 0.5–1 |

Total **11.5–17.5 d** (planning estimate; sum of the rows). Q4-B would add 1–2 d (12.5–19.5 d).
- Claude estimated 8–9.5 d and Codex 9–16 d. Both reviews found the figures unsupported: test churn and leak
  redesign were not counted. The range becomes firm after PP-1.
- r2 gave PP-2 1.5–2 d. r3 added the client-proof fixture (0.5–1 d) and the probe extensions (0.25–0.5 d). r4 adds
  0.5 d for the per-root configuration of the three cli test roots: two of them build seam projects that extend
  `aclida_cli.gpr`. That covers one manifest line per root, the evidence line, one positive-control import per
  root and the report check of (e). All figures are estimates. The fixture is needed anyway for the 1.0 criterion
  at T3-4 (`docs/plans/2026-11-22-road-to-1.0.0.md:9-13`). No such project exists in the repository today [code],
  so PP-2 brings it forward.

**PP-2 pilot: `libs/cli`, in the closed configuration** (r2 review P1, finding 1).

Why cli: every existing oracle gate already targets it. `flow` runs `tools/prove.sh cli -- -k --mode=flow` and
compares with `tools/proof_baseline/cli.txt` (`tools/gate_steps.txt:36`, `tools/ci/run_prove_flow.sh:28-38`).
`check-client` builds an `alr init` client against `aclida_cli` (`Makefile:291-292`). `probe-framework-only` builds
its probes from `libs/cli` (`libs/cli/tests/scripts/check_framework_only.sh:37-38`). The 1.0 criterion is about
`libs/cli`, and cli holds 55 of the 60 candidates.

A pilot on another crate would need new commands first [A]: a crate argument for `run_prove_flow.sh` and a gate step
per crate, a client and a probe bound to that crate. That is about 0.5–1 d more (estimate).

**Binding to the closed configuration.** In the pilot, `aclida_cli.gpr` declares the scenario variable
`ACLIDA_CLI_VISIBILITY` (name [A]) with the default `closed`. `open` is set only through `[gpr-set-externals]`, the
table the family already uses (`libs/common/alire.toml:13`, `libs/style/alire.toml:10`) [code]. It may be set only in
an **allowlist of exactly three manifests**, the three Alire roots of `test-cli` (table below). The **static manifest
check** belongs to the (a′) probe extension. It fails in two cases:
- a manifest under `libs/` outside the allowlist sets the variable;
- an allowlisted manifest does not set it to `open`.

As a result:
- the ordinary consumers build cli in `closed`: the `check-client` client, the examples, docgen, `libs/docgen/tests`
  and the fixture of (e);
- `tools/prove.sh cli` runs `alr exec -- gnatprove -P aclida_cli.gpr --no-subprojects` inside `libs/cli`
  (`tools/prove.sh:151-164,1132-1135`). Nothing sets the variable there, so it also proves cli in `closed`.

**Alire roots that build cli, and their intended configuration** (r3 finding 2). `test-cli` runs `alr build`, then
the suite, in each directory of `CLI_TEST_CRATES` (`Makefile:98,265-276`). `coverage` visits the same roots through
`COVERAGE_CRATES` (`Makefile:596-600`) and instruments and builds inside each one (`Makefile:681-684`). Each root
resolves its own manifest, so each root is configured and checked on its own:

| Root (manifest) | Gates | Project that reaches cli | Intended | Evidence required for this root |
|--|--|--|--|--|
| `libs/cli/tests` (`alire.toml:12-17`, pins cli) | `test-cli`; `coverage`, scope `aclida_cli` | `aclida_cli_tests.gpr` withs `aclida_cli.gpr` | `open` | (1) the static check finds `open` in this manifest; (2) the run's evidence line names this root with `cli=open`; (3) positive control: one test unit `with`s a cli unit that is legal for it in Ada but absent from the pilot list, and the root builds |
| `libs/cli/tests/env_read_failure` (`alire.toml:19-24`, pins cli) | `test-cli`; `coverage`, scope `aclida_cli_env_read_failure` | `seam/aclida_cli_env_read_failure.gpr` **extends** `aclida_cli.gpr` (`seam/aclida_cli_env_read_failure.gpr:9`) | `open` | (1)–(3). The suite already `with`s the private `Aclida.CLI.Env_Reader` and `Env_Text` (`src/aclida-cli-environment-read_failure_tests.adb:19-20`, `libs/cli/src/aclida-cli-env_reader.ads:26`); they serve as the control if PP-1 leaves them unlisted |
| `libs/cli/tests/validation_truncation` (`alire.toml:19-24`, pins cli) | `test-cli`; `coverage`, scope `aclida_cli_validation_truncation` | `seam/aclida_cli_validation_truncation.gpr` **extends** `aclida_cli.gpr` (`seam/aclida_cli_validation_truncation.gpr:9`) | `open` | (1)–(3), with one added control import |
| `libs/docgen/tests` (`alire.toml:60-65`, pins docgen only) | `coverage`, scope `aclida_docgen` (also `test`) | docgen, which pins cli (`libs/docgen/alire.toml:24,29`) | `closed` | the static check finds no setting; the evidence line says `cli=closed`; it builds with `Diagnostics.Rendering` listed (Q6-B) |

- **No other coverage root reaches cli.** Among the `libs/` manifests, only docgen depends on cli [code].
- **Extending projects.** No root extends a `closed`, stand-alone cli, so that case is not exercised. Both seam
  roots are `open`, so the case is not needed either [A].
- **`check-truncation-config`** (`Makefile:267`) is a bash check, not an Alire root.
- **The positive control pairs with a refusal.** The unit that each `open` root imports is the one the (a′)
  negative probe imports in `closed`, where it must be refused.

**Required deliverable of PP-2's plan: the evidence line.** Several tools print only a generic line on success:
`check_client_no_ada2022.sh:172,192` redirects its build log, and `check_framework_only.sh:47` prints only the case
name. The evidence line fixes that.
- **Where:** the PP-2 plan adds it to `run-test-crates`, the coverage loop, `check_client_no_ada2022.sh`,
  `check_framework_only.sh` and the fixture script.
- **What:** one line per Alire invocation, `visibility-evidence: root=<dir> project=<gpr> cli=<value>`.
- **Where the value comes from:** the root's environment, as `alr -n printenv` reports it. That Alire exports
  `[gpr-set-externals]` values there is [A], to confirm in PP-2. If it does not, the plan names the replacement
  source and its check.
- **Pass condition:** each root of the table, and each closed consumer of (a′), prints one line per build with
  its intended value. A missing or different line makes the row unknown.
- **The line only identifies the root.** The positive control and its paired refusal remain the decisive
  evidence.

Runners launch every row through `gmake remote-gate` / `gmake local-gate` (AGENTS.md § Remote hosts).

| Oracle | Command (gate step) | Configuration | Pass condition |
|--|--|--|--|
| (a) Producer build | `build-dev`, `build-release`, `build-all-crates` (the last one builds docgen against cli) | `closed` | RC 0. **D9 rule** (finding 3), generic bodies included: no `is not in the interface set` line in the log of a closed build that actually rebuilt the cli library. The CI drivers reuse up-to-date trees (`tools/ci/build_all_crates.sh:10-12`), and a reused tree gives no D9 evidence. So the PP-2 script also runs one `alr build` of `libs/cli` after `alr exec -- gprclean -P aclida_cli.gpr` [A]. Its log must show the library step for `aclida_cli`; the exact marker is fixed in PP-2's plan. Without that step, the D9 check is unknown. Each warned unit is added to the list and counted in the surface, or the interface is redesigned. |
| (a′) Closed consumers | `check-client` (the positive case: a fresh client builds and runs); `e2e` (builds, then runs the example scenarios, `tools/run_e2e.sh:12`); `probe-framework-only`, **extended** (to create, in the 0.25–0.5 d above). The extension adds: (1) an unrelated root `with`s the unlisted cli unit of the positive controls and is refused with the marker `it is not part of the interfaces of its project`; (2) the R2 pair: an `Aclida.CLI.*` unit in another project is refused an unlisted unit and accepted a listed one; (3) the `Execution` alias probe; (4) a client instance of `Aclida.CLI.Types.Constrained.Integers`; (5) the static manifest check | `closed` | RC 0. Every negative probe is refused with its own marker, and every consumer prints its `cli=closed` evidence line. |
| (a″) White-box tests | `test-cli` | per root: the three cli roots `open` | RC 0, and evidence (1)–(3) for each of the three roots in the table. An aggregate RC 0 without that per-root evidence leaves the row unknown. |
| (b) Proof | `prove`, then `prove-diff-cli` (`tools/prove_diff.sh cli`, the same as `gmake prove-diff CRATE=cli`, `Makefile:400-401`) | `closed` | RC 0. The cli capture has its `Summary logged in` line and no finding outside `tools/proof_baseline/cli.txt`. |
| (c) Flow | `flow` | `closed` | RC 0 and no `prove.sh: dependency` line in its log (`run_prove_flow.sh:33-35`). |
| (d) Coverage | `coverage` (`gmake coverage-test coverage-report-xml check-coverage`) | per root: the three cli roots `open`, `libs/docgen/tests` `closed` | RC 0 against `tools/coverage_baseline.json`, and each of the four roots prints its evidence line with its intended value. gnatcov on a `closed` stand-alone library stays "not exercised" (§ 4). |
| (e) Client proof | **to create** (0.5–1 d above). Fixture crate `libs/cli/tests/probe_client_proof/` [A]: (1) an `alire.toml` that pins `aclida_cli` by path and sets no external; (2) one `SPARK_Mode => On` procedure that calls ledger API subprograms with string literals, at least one of which has a `Pre`; (3) a file `expected_calls.txt` listing each call site (`file:line`). A script runs `alr build`, then `alr exec -- gnatprove -P <fixture>.gpr --no-subprojects -k --report=all -XACLIDA_CLI_VISIBILITY=<value>` in the fixture, the Alire route of `tools/prove.sh:1132-1135`. `--no-subprojects` analyses only the fixture's units; cli enters through its specs and contracts. Like `prove.sh`, the script needs cli's gnatprove data first (`tools/prove_diff.sh:43-45`), so it runs after `prove` in the same tree or proves cli first. It runs with `closed` (the verdict) and with `open` (the regression comparison). A new gate step `probe-client-proof` is added to `tools/gate_steps.txt` | `closed`; `open` for comparison | The `closed` run passes only if all four hold: (1) **the analysis completed**: exit 0, a `Summary logged in` line, no `no checks generated` line (the tests of `tools/prove.sh:1140-1160`, `tools/prove_diff.sh:43-46`); (2) **zero findings in the fixture**: the extractor of `tools/prove_findings.sh:9-11,89-92` (`file:l:c: error\|high\|medium\|low:`) finds none in the capture; a finding located in a cli source means the analysis had the wrong scope, and the row is unknown; (3) **positive evidence**: each entry of `expected_calls.txt` has at least one `info: … proved` line at its `file:line`, and each call of a subprogram with a `Pre` has `info: precondition proved`; (4) **the `open` run matches**: same findings (none) and the same proved lines. cli's 112 unproved checks (`STATUS.md:110-111`) stay out of this verdict: they lie in cli units, which `--no-subprojects` does not analyse, and (2) only admits fixture findings. cli has 0 legality errors (same lines), so the fixture can be analysed now. If a selected call does not prove, the row fails: the verdict records the VC and the contract involved, and the pilot is a no-go for now. The producer-wide zero stays the T3-4 target. |
| (f) Alire externals | The ordinary-consumer side is covered by (a′) and the static check; the test-root side by (a″) and (d). Test roots are never dependencies, so whether a dependency's `[gpr-set-externals]` value would reach its dependents is not needed once the static check holds | — | Static check green (allowlist exactly the three cli test manifests, each set to `open`); the propagation question stays "unknown" unless a fixture exercises it. |
| (g) Install | only if Q4-B: a clean-prefix installed-client gate, **to create** (in Q4-B's 1–2 d). `alr install --prefix` returned 0 and installed nothing in R3 (`spike-report.md:117-132`), so the way to produce the prefix is itself open | installed | An installed `aclida_cli` project exists under the prefix; a client whose project path holds only the prefix (no source-tree path) builds and runs. **Mandatory for Go when Q4-B is chosen.** |

For docgen to build in (a), the pilot list carries `Aclida.CLI.Diagnostics.Rendering` as a family-unsupported unit
(Q6-B) until Q6 is settled.

Verdict rules:
- **Evidence.** A row counts only if it ran through the gate scripts, with its step `.meta` (command, tested HEAD),
  and if its log carries the evidence the row names: the evidence lines, the probe markers, the fixture report
  lines. Otherwise the row stays **unknown**. A green result from another crate does not count.
- **Go:** (a), (a′), (a″), (b), (c), (d), (e) and (f) pass, **and, if Q4-B was chosen, (g) passes.**
- **Unknown or fail** on a required row means no-go for now.
- **(g) failed under Q4-B.** Supporting Alire only is then not a Go of the pilot. It is a change to the owner's
  distribution decision: Q4 is asked again.
- **Fallback on no-go:** keep Ada privacy plus the ledger for cli, record its remaining importable units, and skip
  PP-4 (`codex.md` § 6).

```mermaid
flowchart LR
  PP0[PP-0 policy ADR<br/>now, docs only] -.rule for new units.-> K
  K[KI-051 K3-K8] --> T313[T3-13] --> L2B[2b phase 1]
  L2B --> PP1[PP-1 re-inventory + audit] --> PP2[PP-2 pilot on cli<br/>go/no-go]
  PP2 --> PP3[PP-3 private conversions]
  PP2 --> PP4[PP-4 interface lists + gates]
  PP3 --> KI045[KI-045 impl]
  KI045 --> PP5[PP-5 lexer/parser]
  PP5 --> PP4F[PP-4 lists final]
  PP4 --> PP4F
  PP4F --> T36[T3-6a2, T3-1, T3-12, T3-9]
  T36 --> T34[T3-4 final proof scope] --> L11[lot 11 + PP-6] --> L12[lot 12 publication]
```

## 6. Relevance and practice of the reference frameworks (BRIEF 5)

Citations were checked by Astra (finding 9 on claude.md), under `existing/frameworks/`:
- **clap:** private modules (`clap/clap_builder/src/lib.rs:44-46`) and `pub(crate)` items
  (`clap/clap_builder/src/builder/action.rs:375`); a public item hidden from the docs with `#[doc(hidden)]`
  (`clap/clap_builder/src/macros.rs:164-166`).
- **picocli:** JPMS `module-info.java` exporting only `picocli` (`picocli/src/main/java9/module-info.java:79-80`).
- **commander.js:** an `exports` map (`commander.js/package.json:42-47`). **oclif**, in the same ecosystem, declares
  only a `main` entry (`oclif/package.json:86`).
- **cliffy:** `exports` maps (`cliffy/command/deno.json:4-17`) and a separately published internal package.
- **cobra:** lower-case, package-private identifiers (`cobra/args.go:28`).
- **click:** underscore modules (`click/src/click/_termui_impl.py:22-26`).
- **optparse-applicative:** deliberately exposes its `Internal` modules
  (`optparse-applicative/optparse-applicative.cabal:94-110`).

So practice varies even within one ecosystem. Most frameworks that have a module-level mechanism use it for their
own internals, but this is not universal.

The costs and risks for Aclida:

| Risk | Mitigation |
|--|--|
| a public alias leaks an internal unit (`Execution` renames) | PP-1 audit; alias probe in PP-4 |
| the stand-alone library breaks gnatcov, proof, flow or elaboration | PP-2 oracles; go/no-go |
| an Alire dependency's `open` reaches users | per-crate variable names, set only by the manifests of test roots; static manifest check in the PP-2 probe extension, oracle (f) |
| white-box tests build an open configuration, not the shipped one | black-box gates in `closed`: examples, `check-client`, docgen, probes |
| interface lists drift (a new unit not listed) | D9 warning as an error. It catches a missing dependency of a listed spec or of a listed generic body, not an omitted new API unit (PP-6 review covers that); examples in `closed` |
| collision with the K6 test batches | the code starts after 2b phase 1 |

## 7. Process record

- **Hook bypass.** The first spike agent obtained part of its results by calling gprbuild and gnatprove directly
  through helper scripts, around the repository hook. This is forbidden. The scripts are kept and marked
  NON-COMPLIANT.
  - Replayed through alr: R1, R2, and R3 for the build tree only.
  - Not replayed: the gprinstall, E, B and G cases (`spike-report.md` § Compliance note).
- **Ignore rule.** `claude.md` matches the ignore rule `CLAUDE.md` (`.gitignore:44`), so it was staged with a
  forced add.

## 8. Questions pour l'humain (en français)

**Contexte commun**
- Aclida est le framework CLI Ada/SPARK, avant la 1.0. Cette étude a cherché comment cacher aux utilisateurs les
  paquetages internes, « comme en Java » : visibles par la lib, invisibles pour l'utilisateur.
- Aujourd'hui, environ 60 unités internes sont importables par n'importe quelle application. Par exemple,
  `with Aclida.CLI.Middleware_Chain;` compile dans une application. Après la 1.0, chacune de ces unités serait de
  fait une API à stabiliser.
- Deux contrôles, indépendants l'un de l'autre, sont appliqués par les outils :
  - **le `private package` Ada**, vérifié par le compilateur selon la hiérarchie des noms. Une unité privée
    `Aclida.CLI.X` n'est nommable que par les unités `Aclida.CLI.*` ;
  - **la liste `Library_Interface`** d'une bibliothèque GPR autonome, vérifiée par gprbuild projet par projet. Une
    application qui importe une unité non listée échoue avec « cannot import unit … it is not part of the
    interfaces of its project ».
- Rien n'est codé par cette étude.
- **Règle de compatibilité à retenir pour toutes les questions.** Avant la 1.0, on peut encore changer la
  visibilité de n'importe quelle unité. Après la 1.0 :
  - **ouvrir** (rendre publique, ajouter à la liste) ne casse aucun client ;
  - **fermer** (rendre privée, retirer de la liste, activer `Library_Interface`) casse à la compilation les
    clients qui importent l'unité, qu'elle figure ou non au registre. Le registre dit seulement si cet usage était
    pris en charge. Il ne fait pas compiler ces clients.
- **Échéances, et ce qui se passe sans réponse :**

| Question | Échéance | Ce qui attend la réponse | Sans réponse à l'échéance |
|--|--|--|--|
| Q1, Q2, Q5 | avant l'ADR PP-0 (environ 1 jour, documents) | l'ADR de politique et la règle « toute nouvelle unité interne naît privée » | l'ADR n'est pas écrit ; la feuille de route existante continue (`STATUS.md:157-161`). Sans Q1/Q2 à la fin de la phase 1 de 2b, PP-1 à PP-6 ne démarrent pas. Sans réponse à T3-4, la 1.0 part avec les ~60 unités importables, qui deviennent de l'API de fait. |
| Q6 | avant la fin du lot 2b, qui refond l'API de présentation | le choix de l'opération docgen | le pilote liste `Diagnostics.Rendering` comme unité de famille non supportée (B) pour que docgen compile ; A reste possible jusqu'à T3-4 |
| Q3, Q4 | avant le pilote PP-2, juste après 2b phase 1 | le pilote (Q3 : comment les racines de tests boîte blanche atteignent les unités internes ; Q4 : faut-il le test d'installation (g), qui devient alors une condition obligatoire du go) | le pilote n'a pas lieu ; KI-045 et les lots de preuve continuent ; à T3-4, le repli s'applique (privé Ada + registre, sans `Library_Interface`) |

**Q1. Quel mécanisme pour la 1.0 ?**
- **A (recommandé).** Une combinaison de trois éléments :
  - `private package` pour les unités internes à une hiérarchie ;
  - `Library_Interface` sur chaque crate bibliothèque ;
  - un registre, relu par toi, des unités dont le comportement est promis (c'est ce registre qui définit l'API
    publique, pas la liste GPR).

  Les unités partagées entre crates Aclida deviennent des enfants privés de `Aclida` et sont listées.
  - **Limite :** seules des unités nommées `Aclida.*` peuvent importer ces unités partagées, et un utilisateur qui
    nomme son unité `Aclida.X` y accède (voir Q5).
  - **Coût :** 11,5 à 17,5 jours au total (estimation, ferme après PP-1).
  - **Réversibilité :** après la 1.0, rendre une unité publique ou l'ajouter à la liste ne casse rien. L'inverse
    casse les clients qui l'importent (règle ci-dessus). Les unités de famille listées restent donc, en pratique,
    à garder importables.
- **B.** `private package` seul.
  - **Coût :** plus faible, estimé grossièrement à 5 à 8 jours (pas recalculé sous-lot par sous-lot).
  - **Reste exposé :** les unités qui ne peuvent pas devenir privées, c'est-à-dire celles que nomment des specs
    publiques hors de leur hiérarchie (estimation provisoire : 12 à 29, à compter en PP-1), ainsi que le
    contournement `Aclida.CLI.X`. Les comptes B/D de l'inventaire sont des clauses `with` mesurées, pas des usages
    dans la partie visible : une partie de ces unités peut passer en `private with`.
  - **Réversibilité :** avant la 1.0, on peut encore ajouter `Library_Interface`. Après la 1.0, l'activer casse les
    clients qui importent une unité non listée.
- **C.** `Library_Interface` seul. Les unités déjà privées aujourd'hui (72 specs) le restent ; aucune autre ne
  devient privée.
  - **Coût :** environ 7,5 à 10,5 jours (estimation grossière ; inclut le pilote PP-2).
  - **Reste exposé :** les unités partagées entre crates qui restent publiques en Ada sont listées, donc
    importables par tout client, et aucune hiérarchie ne les protège. Celles qui sont déjà privées, comme
    `Aclida.UTF_8_Storage` (`libs/common/src/aclida-utf_8_storage.ads:30`), gardent la protection Ada : seules des
    unités `Aclida.*` les nomment.
  - **Réversibilité :** avant la 1.0, on peut encore changer la visibilité. Après la 1.0, rendre privée une unité
    listée casse les clients qui l'importent. Le registre détermine si cet usage était pris en charge.
- **D.** Convention `*.Internal` seule.
  - **Efficacité :** nulle, aucun outil ne l'applique.
  - **Coût :** le renommage casse la traçabilité (`implemented_by`) et les clés des baselines de preuve.
  - **Réversibilité :** après la 1.0, un renommage de plus casserait les clients qui importent ces unités.
- **Avis :** les deux études et les deux revues convergent sur A. Codex insiste sur le registre distinct de la
  liste GPR.

**Q2. Quand ?**
- **A (recommandé).** En quatre temps :
  1. maintenant : l'ADR et la règle « toute nouvelle unité interne naît privée » (documents) ;
  2. le code après la phase 1 du lot 2b, en commençant par un pilote sur `libs/cli` qui décide go/no-go (c'est
     la seule crate dont les gates existants, flow compris, vérifient déjà le résultat) ;
  3. les unités lexer/parser avec KI-045, la refonte des types de capacité du lexer et du parser, avant leur
     preuve formelle ;
  4. la relecture finale du registre à la finition de release (lot 11).

  Cette option respecte l'ordre déjà accepté : fin de KI-051 (propriété de la racine), T3-13, 2b, KI-045, lots
  de preuve, portée de preuve finale (T3-4), release. Elle est réversible : le calendrier peut glisser sans
  reprise.
- **B.** Tout à la finition de release, après les lots de preuve.
  - **Coût :** le même, mais la surface publique changerait après la preuve finale, et certaines preuves seraient
    à refaire.
  - **Réversibilité :** on peut revenir à A tant que T3-4 n'a pas commencé ; ensuite, seulement en refaisant la
    preuve finale.
- **C.** Tout de suite, avant la suite de KI-051.
  - **Coût :** double travail. KI-051 refait les handles, les callbacks et les tests : environ 24,5 jours de
    réécriture de tests, et les fichiers touchés entreraient en conflit.
  - **Réversibilité :** on peut arrêter à tout moment, mais le travail déjà fait sur les unités que KI-051 refond
    est perdu.
- **Avis :** Claude et Codex recommandent A (Codex voulait le pilote pendant 2b plutôt que juste après). Astra a
  vérifié l'ordre dans `STATUS.md` et le plan 1.0.

**Q3. Comment les tests boîte blanche atteignent-ils les unités cachées ?**

Deux règles s'appliquent ensemble :
- **Ada :** un test ne peut nommer une unité privée que s'il est lui-même dans la hiérarchie de son parent.
  Aujourd'hui, on y arrive par des « seams » : des enfants, propres aux tests, d'un paquetage **public**. Le lexer
  en est l'exemple : `Aclida.CLI.Parsing.Lexer.Test_Seam` expose les points d'entrée privés du lexer.
- **GPR :** une bibliothèque `closed` refuse aussi, aux projets de test, les unités non listées.

L'inventaire compte 233 imports de test vers 97 unités non-API. Le nombre réel de fichiers de test à changer sera
compté en PP-1.
- **A (recommandé).**
  - **Mécanisme :** une variable de scénario par crate, `closed` par défaut, `open` pour les tests boîte blanche
    et la couverture (l'équivalent de `--add-exports` en Java). Pour cli, seuls les manifestes de ses trois
    crates de tests la mettent à `open` : `libs/cli/tests`, `env_read_failure` et `validation_truncation` (les deux
    dernières étendent `aclida_cli.gpr`). Toute autre racine reste en `closed`, docgen et ses tests compris. Le
    pilote le vérifie racine par racine. `open` lève la seule règle GPR. La règle Ada reste, et les seams restent
    nécessaires.
  - **Exemple :** `libs/cli/tests` compile cli en `open` et peut importer une unité non listée. La même
    importation, dans la sonde négative ajoutée à `probe-framework-only`, compile cli en `closed` et reçoit « it is
    not part of the interfaces of its project ». Le client de `check-client` reste le cas positif : il compile et
    s'exécute en `closed`.
  - **Gates complémentaires en `closed` :** exemples, `check-client`, docgen, sondes et client de preuve.
  - **Coût :** inclus dans PP-2 et PP-4 (aucun jour de plus).
  - **Limite :** les tests boîte blanche compilent une configuration différente de celle livrée, d'où ces gates.
  - **Réversibilité :** avant la 1.0, totale. Après la 1.0, supprimer la variable ne gêne que les utilisateurs qui
    l'auraient mise à `open` eux-mêmes, un usage que l'ADR déclare non supporté.
- **B.** Un projet de test qui étend la bibliothèque (`extends`) et redéclare son interface.
  - **Non vérifié :** pas rejoué via alr, et le comportement dans une chaîne de plusieurs projets n'est pas testé.
  - **Coût :** 1 à 2 jours de plus que les 11,5 à 17,5 jours, pour le valider (estimation).
  - **Réversibilité :** repasser à A coûte environ une demi-journée (estimation : les projets de test reprennent
    la variable). Cela n'a aucun effet sur les clients, puisque seuls les tests changent.
- **C.** Les tests recompilent eux-mêmes les sources de la bibliothèque.
  - **Non vérifié :** pas rejoué via alr.
  - **Inconvénient :** une seconde copie de la bibliothèque, qui se marie mal avec l'instrumentation gnatcov par
    projet.
  - **Coût :** 1 à 2 jours de plus que les 11,5 à 17,5 jours (estimation grossière : projets de test et
    couverture à refaire).
  - **Réversibilité :** repasser à A coûte à peu près autant (estimation : 1 à 2 jours) ; aucun effet sur les
    clients.
- **Avis :** Claude recommande A. Codex recommande B avec un test d'installation ; son relecteur a signalé que B
  n'était pas rejoué et que A manquait.

**Q4. Distribution visée à la 1.0 : Alire seulement, ou aussi une installation `gprinstall` (paquets système) ?**
- **A (recommandé).** Alire seulement, c'est-à-dire une compilation depuis les sources.
  - L'avertissement du producteur « not in the interface set but it is needed by » devient une erreur de build.
    Il vaut pour lui-même : il signale qu'une dépendance d'une spec listée, ou du corps d'un générique listé,
    manque dans la liste, dès le build du producteur. Via alr, un client compilé depuis les sources fonctionne
    malgré cet avertissement (R3, rejoué). Un client *installé* pourrait échouer, mais cet échec n'a été observé
    que dans un essai non conforme (D11, gprbuild appelé directement, non rejoué).
  - **Coût :** nul (la vérification du journal est comptée dans PP-2 et PP-4).
  - **Réversibilité :** B peut s'ajouter après la 1.0. Ajouter des unités à la liste ne casse aucun client.
- **B.** Alire plus `gprinstall`.
  - **Ce qu'il faut en plus :** une liste complète pour la clôture et un gate client sur un préfixe installé
    propre, à créer (`alr install --prefix` n'a rien installé dans R3, donc la façon de produire ce préfixe est
    elle-même à trouver).
  - **Coût :** 1 à 2 jours de plus que les 11,5 à 17,5 jours, plus un gate (estimation).
  - **Condition du go :** si tu choisis B, le pilote ne peut conclure « go » que si ce gate passe. Il faut un
    projet `aclida_cli` réellement installé dans le préfixe, et un client compilé puis exécuté à partir de ce seul
    préfixe, sans repli sur l'arbre des sources. Si le gate échoue et qu'on se contente d'Alire, c'est un
    changement de ta décision de distribution : Q4 te sera reposée, ce n'est pas un go du pilote.
  - **Réversibilité :** abandonner `gprinstall` après la 1.0 casse les utilisateurs qui installent ainsi.
  - **Preuve du problème :** le mode d'échec n'a été observé qu'en appelant gprbuild directement, pas via alr.
- **Avis :** Codex demande un pilote d'installation et lie le support à la liste des distributions revendiquées,
  ce qui revient à A si seule Alire est revendiquée. Claude recommande A ou une liste complète.

**Q5. Espace de noms réservé**

Un utilisateur peut contourner la protection des enfants privés en nommant sa propre unité `Aclida.X`, ou
`Aclida.CLI.X` pour les unités privées de `Aclida.CLI`. Faut-il que l'ADR déclare ces unités « non supportées »,
comme Java réserve `java.*` ?
- **A (recommandé).** Oui, avec une sonde de gate qui montre ce contournement résiduel. Le contournement est
  documenté, pas empêché.
  - **Coût :** moins d'une demi-journée, dans PP-0 et PP-4.
  - **Réversibilité :** retirer la déclaration plus tard ne casse rien.
- **B.** Aucune déclaration.
  - **Coût :** nul.
  - **Conséquence :** un utilisateur qui passe par ce contournement pourra réclamer la compatibilité des unités
    internes qu'il atteint ; tout changement interne devient alors discutable au regard de semver.
  - **Réversibilité :** avant la 1.0, on peut ajouter la déclaration sans effet. Après la 1.0, l'ajouter retire un
    support que des utilisateurs ont pu supposer ; leur code compile encore, mais le changement doit être annoncé.
- **Avis :** les deux revues demandent de présenter ce contournement comme la limite réelle de la « visibilité
  famille ».

**Q6. docgen et l'unité interne `Aclida.CLI.Diagnostics.Rendering`**

docgen (l'outil aclida-doc, une crate à part dont les unités sont nommées `Aclida_Docgen.*`) importe cette unité
interne pour écrire ses diagnostics sur stderr, à deux endroits (`libs/docgen/src/aclida_docgen-options.adb:612,618`).
Que faire ?
- **A (recommandé).** Une opération publique étroite (« émettre un diagnostic sur stderr ») ajoutée au registre de
  l'API.
  - **Quand :** décidée pendant le lot 2b, qui refond déjà l'API de présentation.
  - **Coût :** environ une demi-journée, comptée dans PP-3 (refonte des fuites).
  - **Réversibilité :** après la 1.0, cette opération devient une API promise ; la retirer casserait ses clients.
    `Diagnostics.Rendering` peut alors être fermée avant la 1.0 sans casser docgen, si PP-1 ne lui trouve pas
    d'autre importeur hors de sa hiérarchie.
- **B.** Lister `Diagnostics.Rendering` dans l'interface comme unité de famille non supportée (c'est aussi le
  choix provisoire du pilote).
  - **Coût :** nul.
  - **Inconvénient :** l'unité reste publique en Ada, donc importable par n'importe qui.
  - **Réversibilité :** avant la 1.0, on peut encore passer à A ou C. Après la 1.0, rendre l'unité privée ou la
    retirer de la liste casse les clients qui l'importent ; le registre dit seulement que cet usage n'était pas
    pris en charge.
- **C.** Faire entrer docgen dans la « famille ». Il faut deux choses à la fois :
  - déplacer l'opération de rendu dans un enfant privé direct de `Aclida`, côté cli, et **lister** ce nouvel
    enfant dans l'interface de cli (sinon docgen, projet distinct, est refusé : paire R2) ;
  - renommer la racine de docgen en `Aclida.Docgen.*`, côté docgen.

  **Coût :** environ 1,5 à 2,5 jours de travail, pour le renommage des unités de docgen, de leurs tests et de leur
  traçabilité (estimation). La demi-journée de A, comptée dans les 11,5 à 17,5 jours, n'est alors pas dépensée :
  le surcoût net est d'environ 1 à 2 jours.
  **Limite :** l'enfant listé reste nommable par toute unité `Aclida.*`, donc par le contournement de Q5.
  **Réversibilité :** revenir en arrière coûte à peu près autant (renommer de nouveau, estimation : 1,5 à 2,5
  jours). docgen est un exécutable, donc ses noms d'unités ne sont pas une API. En revanche, après la 1.0, retirer
  l'enfant listé casse les unités `Aclida.*` tierces qui l'importent.
- **Avis :** Codex recommande A ; le relecteur de Codex a proposé C.

## 9. Review dispositions

### r3 final review → r4

| r3 finding | Disposition |
|--|--|
| 1 · P1, row (e) does not show that the closed client call proves | **Applied.** The open comparison is kept only as a regression check. The `closed` run needs four things: a completed analysis (`Summary logged in`; no `no checks generated`); zero fixture findings, read with the `tools/prove_findings.sh` extractor; an `info: … proved` line at each listed call site, with `precondition proved` for each `Pre`; and the same result in `open`. cli's 112 unproved checks stay out: `--no-subprojects` does not analyse cli's units, and a finding located in cli makes the row unknown. The wrong deferral reason ("not SPARK-legal") is replaced by the fact: 0 legality errors (`STATUS.md:110-111`). A call that does not prove is a no-go, with its VC recorded. The producer-wide zero stays at T3-4. This also closes r2 finding 1's outstanding part. |
| 2 · P1, one-manifest rule vs the three `test-cli` roots | **Applied.** A per-root table covers the three cli test roots and `libs/docgen/tests`: manifest lines, gates, the project that reaches cli (the two seam projects extend `aclida_cli.gpr`), intended mode and required evidence. The evidence is the static allowlist, the evidence line, and an open positive control paired with a closed refusal of the same unit. (a″), (d), (f), § 4 and Q3-A were updated together. PP-2 grows by 0.5 d. |
| 3 · P1, Go rule omits (g) under Q4-B | **Applied.** Go requires (g) when Q4-B is chosen. (g) needs a real installed project and a client built and run from the prefix alone. If (g) fails and only Alire support is then accepted, that is a change to the owner's distribution decision, not a pilot Go (§ 5 verdict rules, Q4-B). |
| 4 · P2, success logs do not name the crate | **Applied.** The evidence line is a required deliverable of PP-2's plan, in each gate script that invokes Alire, with its pass condition. The step `.meta` is accepted as the command and HEAD evidence. `check-client` stays the positive case. The unlisted-unit refusal moved from `check-client` to the extended negative probe (Q3-A example). |
| 5 · P2, Q1-C "every listed shared unit" | **Applied.** The bullet now covers only shared units that stay public in Ada, and names `Aclida.UTF_8_Storage` as a counterexample. Q6-B keeps its ordinary public unit. |
| 6 · P2, D9 silence on a reused build | **Applied.** The D9 check reads only the log of a closed build that rebuilt the cli library (gprclean first; the library-step marker is fixed in PP-2's plan). Without that step, the check is unknown. The PP-4 row is aligned. |
| 7 · P3, Q5 dependency, Q3 summary, Q6-C net cost | **Applied.** PP-0 comes after Q1, Q2 and Q5. The deadline table describes Q3 as the way white-box roots reach internals. Q6-C gives 1.5–2.5 d of work and a net extra cost of 1–2 d. |

None rejected. Totals changed: PP-2 2.5–3.5 d → 3–4 d, so the base becomes 11.5–17.5 d (12.5–19.5 d with
Q4-B), and the rough Q1-C figure becomes 7.5–10.5 d. § 1, § 5 and § 8 carry the new figures.

### r2 final review → r3

| r2 finding | Disposition |
|--|--|
| 1 · P1, PP-2 oracles not bound to the pilot crate | **Applied.** The pilot is `libs/cli`, the alternative the review offers. Each oracle gets its existing gate step, configuration and pass condition. The client proof is a costed deliverable: a fixture crate, proved through `alr exec -- gnatprove`, with a new gate step. The closed default and the test-root-only `open` are bound and probed. An unexercised or wrong-crate row stays unknown (§ 5). |
| 2 · P1, Q1-C "sans rupture" | **Applied** with the review's wording. Option C keeps today's private units private. A shared compatibility rule heads § 8, and every reversibility line in § 8 was rechecked against it: Q1-A, Q1-B, Q1-D, Q2-B/C, Q3, Q4-B, Q5-B and Q6 were reworded or completed. |
| 3 · P2, generic-body closure | **Applied.** § 2 (b), PP-1 audit, oracle (a) warning rule and the (a′) instantiation probe; risk table. |
| 4 · P2, installation wording | **Applied.** Q4-A now justifies the warning gate on its own (missing list entries) and calls the installed-client failure possible, seen only in a noncompliant run. The A1 label names C1 and marks A1 inferred. |
| 5 · P2, B/D by measured edges | **Applied.** § 3 bins and Q1-B: measured `with` clauses; the 60 are candidates; PP-1 establishes exposure. |
| 6 · P2, decision completeness | **Applied.** A per-question deadline and no-answer table (Q5 with the ADR, consequences past 2b). Reversibility and cost beyond the base range for Q3-B/C, Q4-B, Q6-B/C. Q6-C lists the moved unit. Q6-A's half day is placed in PP-3. |
| 7 · P3, clap citation and roadmap wording | **Applied.** `clap_builder/src/builder/action.rs:375` (checked in the main checkout's `existing/frameworks/`, which this worktree does not hold). The no-answer line says the existing roadmap proceeds. |

None rejected. Totals changed: PP-2 1.5–2 d → 2.5–3.5 d, so the base becomes 11–17 d (12–19 d with Q4-B), and
the rough Q1-C figure becomes 7–10 d, because C also needs the pilot. § 1, § 5 and § 8 carry the new figures.

## 10. Human decisions (2027-01-01, relayed by the parent orchestrator)

| ID | Question | Answer |
|--|--|--|
| A-PP-1 | Q1 mechanism | **A**: `private package` + `Library_Interface` + a separate ledger of promised API |
| A-PP-2 | Q2 schedule | **A**: four stages (policy ADR now; code after 2b phase 1 via PP-1..PP-4; lexer/parser with KI-045 before T3-6a2 (PP-5); ledger review at lot 11 (PP-6)) |
| A-PP-3 | Q5 reserved namespace | **A**: client units named `Aclida.*` are reserved / unsupported, with a gate probe showing the residual bypass |
| A-PP-4 | ADR-0047 (PP-0) | accepted as written (commit 426b9aef kept, status Proposed unchanged; the two P2 wording points of the r3 review not applied) |

| A-PP-5 | Q3 test access (2027-01-02) | A: scenario variable per crate, `closed` by default, `open` in the white-box test roots only |
| A-PP-6 | Q4 1.0 distribution (2027-01-02) | A: Alire only; the "not in the interface set" producer warning becomes a build error |
| A-PP-7 | Q6 docgen's internal import (2027-01-02) | A (narrow public diagnostic operation, designed in lot 2b), else B (unsupported family unit in cli's interface) |

All questions of § 8 are answered; ADR-0047 § Resolved Questions records A-PP-5 to A-PP-7. Merge of the study approved by the
human (fast-forward + push, done by the parent after the KI-051 K3 merge).
