# Track 2 — orchestrator handoff (2026-10-09)

Read this first in a NEW orchestrator session (the previous session exceeded its context
budget). Authoritative run state: `plan.md`, `questions.md` (A1-A41), `W1-triage.md`,
`W2-triage.md` on branch `track2/w2-review`. Nothing is merged to `main`.

## Done

- W1 closed and integrated on `track2/w1-integration` (`3810de6`; full session-close gate
  green: 5 backends, e2e 136/136 under both TERM).
- W2 reviewed (3/3 DO NOT SHIP, 39 findings, `W2-triage.md` C1-C12). Closed W2 lines, each
  re-reviewed SHIPS by a fresh Terra:
  - hooks: `track2/w2-ra-hooks` (`9627924`; C1, C4, C8, C9, C11, Q11-a/b/c, T3, T5);
  - validation: `track2/w2-rb-validation` (`b2da2b6`) → `track2/w2-rg-validation-api`
    (`d1a834b`; T6, T8, T9, N3, RRB-F1);
  - prerequisite i18n: `track2/w2-re-prereq-i18n` (`5768dde`; T11);
  - help: `track2/w2-rc-help` (`74bda9f` RC3 accepted by A16; W2-RH `a7fd355` DO NOT SHIP →
    Q19 / A19 → W2-RH2 `8ca7eeb`..`7340239` SHIPS, no finding; T1, T2, N4, T7, N2, A16
    capacities 1/2 through the `Help.Builder.Test_Seam` child);
  - run core: `track2/w2-rd-run-core` (`09815a5` + report `27efefb`, W2-RD5 SHIPS, A17);
  - validation fatal / exact blocking: `track2/w2-rj-validation-fatal` (`c296a62` code +
    `e89fc7a` llr_22 text, A14 / A18) — W2-RJ3 Terra re-review SHIPS, no finding (note:
    warning-only marker prose remains in legacy StrictDoc inputs under `docs/requirements/`
    and older tech-spec prose — non-canonical, out of scope).

## In flight (Paseo agents; one attempt each, then a fresh Terra re-review)

| Batch | Branch / worktree (`~/.paseo/worktrees/17iq30tk/`) | Decision | Agent id |
|---|---|---|---|
| W2-INT — merges 1-4 done (`83f96a7` RJ, `bfdf7f6` RA, `49f6f1c` RE `.pot` regenerated, `d865cd7` RD with the RA × RD semantic merge in `root_command.adb`; report `1a580ed`; full gate green: 5 backends 2030 each, e2e all backends 136 ok / 4 skip under both TERM, `gmake test`, validate-reqs (1 warning W-RS3 on `llr_1_cmd.17`, pre-existing RD text), trace-check, check-workflow). Merge 5 `4c45651` (RC/RH, `.pot` regenerated) + fix `d842caa` (AUnit runner task stack 64 → 512 MiB: the W2-RC capacity defaults grew the legacy `Help_Template` ~8x, a by-value return overflowed 64 MiB under VSS — possible AoRTE / Storage_Error risk for real programs, being quantified by the Terra review) + report `482a8bd`; full gate green (5 backends 2049 each, e2e 136 ok / 4 skip both TERM). Terra review of the resolutions running: 138c6732-5e26-4216-8ad7-e79c35e4dc1f. W2-RI started on `track2/w2-ri-outcomes` off `482a8bd` (worktree `track2-w2-ri`, workspace `wks_048c3791547f353d`): a8e32b54-74f4-4350-bc79-b1e54c761cbd. Orchestrator choice: W2-RI runs on top of the integration branch (touches files changed by RA, RD and RE). The merge resolutions still need a Terra review | `track2/w2-integration` / `track2-w2-int` (workspace `wks_fe8ddc0b051044ab`), packet `W2-INT-packet.md` on `track2/w2-review` | — | 15b46244-2d1b-4fea-a78a-b975b5c84079 |

Re-review prompt pattern: read-only Terra (`pi/openai/gpt-5.6-terra`) in the review
workspace `wks_2db81ecd876cb6c5` (`track2-w2-review`), "review ONLY `git diff <packet
commit>..<fix commit>`", explicit checks, output verdict line + JSON v1. A failed re-review
escalates to the human (one attempt per finding) with a fact-based explanation (the human
asked for detailed facts, in French, before deciding).

## Queued (W2)

State 2026-10-09 (later):
- W2-INT Terra review (138c6732): every merge resolution PASSES; DO NOT SHIP on W2-INT-001
  (P1 AoRTE: legacy help IR 12-31 MB by value → `Storage_Error` on an 8 MiB stack; production
  `--help` safe, heap) → Q20 → A20: delete the legacy help surface → W2-RL running on
  `track2/w2-rl-legacy-help` off `482a8bd` (worktree `track2-w2-rl`, workspace
  `wks_ede8576042128bf4`, packet `W2-RL-packet.md` on `track2/w2-review`) — done: `152fe08` code, `47a5961` reqs, report `005af7d` + `fab9c42` (gate green: 5 backends 2011 each, e2e 136 ok / 4 skip both TERM, runner stack back to 64 MiB, 8 MiB `--help` probe on every backend); Terra re-review 9a9409a0 DO NOT SHIP (Q22: leak on exception, public 12 MB Help_Document) → A22 opaque owning handle → W2-RL2 packet `a42cf1a`, agent 8d668709 — done: `df1ecfc` code, `742996d` docs, report `4ac2109` (2014 x5, e2e 136 ok / 4 skip both TERM, proof unchanged); Terra re-review ac87a94a DO NOT SHIP (Q23: public Section_Vector, shipped test seam) → A23 → W2-RL3 packet `46a114d` (+ human-found renderer Definition_List leak), agent 672a2031 — done: `4c6566b` `0cbb87b` `46549e4` + report `2f5f919`; re-review 5cb30a7a DO NOT SHIP (Q24: probes manual only) → A24 → W2-RL4 `19320e7` inline (probes in run-all-backends, 2018 x5 green) → Terra 66baf198 SHIPS → **W2-RL line closed** (head `19320e7`). W2-INT2 (merge RI + RL into `track2/w2-integration`, full gate) running with integration agent 15b46244; W2-RL worker
  ffb2de67-c2f0-4889-a0f0-7982a4a194c2.
- W2-RI on `track2/w2-ri-outcomes` (`5038ce5` + report `b2eb0fa`) re-review DO NOT SHIP (Q21: exit code not tied to status) → A21 → W2-RI2 `f521992` + report `232b377` Terra re-review SHIPS, no finding → **W2-RI line closed** (head `232b377`; W2-RI gate was: 2052/2052 x3, e2e 28/28,
  proof error set unchanged) — Terra re-review running: 53524c9a-d05b-4b33-8863-f48ecf15d399.
- Next: when W2-RL ships, merge W2-RI and W2-RL into `track2/w2-integration` (expect conflicts
  only if both touched `docs/features.md` / migration map / `.pot`), full session-close gate,
  short Terra review of those merges, close W2 in `plan.md`; then the human-scheduled DESIGN EPISODE (help custom-renderer contract v2: architecture task → tech-spec amendment + ADR, Option B pull facade, HUMAN GATE on the ADR — see A23 in `questions.md`) BEFORE W3.
- P2 for the next gate: RRA3-F1 (total-capacity test does not evidence the strengthened
  public contract → LLR on public preconditions + contract inventory check); RRG-F1
  (`Get_Primary_Option_Name` obsolescence comment); W-RS3 warning on `llr_1_cmd.17`.

## Carried items

- W3: W3-P1 (vacuous `Assert (True)` evidence in `aclida_typed_relationships_tests.adb`
  citing llr_9_val.16/.17; search the suite for the pattern); test-crate `-gnatyc` style
  warnings.
- W4: W4-T1 (scripted PTY harness answering XTVERSION; first customer = black-box
  two-caller concurrency test of `Hyperlink_Capabilities`); W4-T2 (gnat_native 15.1.2 vs
  Xcode 27 `-mmacosx-version-min`; corrupt empty `langkit_support-generic_api-unparsing.o`
  in the shared Alire cache — workaround: `regen_pot.sh --no-build` with an already-built
  extractor).
- W5: N7 (stale package headers).
- Track 3: X3 (exception value channel), T10, N2-W1 (proof quality).
- Post-release architecture: private `Command` / `Parse_Tree` (RR02-F2, N4-W1); per-run
  argument storage for full `Run` re-entrancy (A15; **dropped**, human decision 2026-11-20,
  Track 2 remnants study § H, Q1: nested `Run` stays rejected as a permanent contract); merging
  the two lexer pipelines (W1 T3).

## Environment facts

- Sibling symlinks in `~/.paseo/worktrees/17iq30tk/` (anystring functional radix_literals
  termicap umwi vss_text) must exist before a build agent runs.
- `.opencode/*` is gitignored: packets cite
  `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md` and
  `ada-lessons-learned.md` by absolute path.
- Toolchain flag `-mmacosx-version-min=14.0` added by an agent to the gnat_native 15.1.2 gcc
  wrappers: KEPT (human). Every packet forbids touching anything outside the repository.
- CONOPS / HLR / LLR are editable pre-release (A8), each change with a `meta.decision`.
- The ECC GateGuard hook asks for facts before each new file / first edit; lean-ctx blocks
  `sh`, `python3 -c`, `node -e`, `perl -pi` and redirects into project paths (use /tmp).
- Helper scripts: `/tmp/t2_w1_convert.mjs <dir> <wave>` (review JSON → orchestrator input),
  `/tmp/t2_extract_review.mjs <transcript.jsonl> <out.json>` (Claude reviewer report from its
  transcript). They live in /tmp — recreate if lost.

## State 2026-10-10 — W2 closed, DESIGN episode running

- W2 closed in `plan.md` (`d4d1715`): `track2/w2-integration` head `b1a3e88` carries every W2
  line (RJ, RA, RE, RD, RC/RH, RI, RL); W2-INT2 merge review SHIPS; full gate green.
- DESIGN — help extension contract v2 (A23): branch `track2/help-contract-v2` off `b1a3e88`
  (worktree `track2-help-v2`, workspace `wks_561ad5b20f038035`); input
  `workflow/help-extension-contract-v2/notes.md` (`a4d5350`); architecture task running with the
  `architecte` profile (Fable 5.1, heavy SPARK strategy): agent
  77b94b37-fcea-41d6-8663-14da043424cf. Output: tech spec + ADR (Proposed) + open questions →
  HUMAN GATE on the ADR → then implementation (llr / ads / tests / implementation / review
  chain) → merge into `track2/w2-integration` → W3.

## Standing rule (human, 2026-10-10) — Pi / omp agents use Serena MCP

Every Pi / omp create_agent prompt or task packet touching code must tell the agent to use the
Serena MCP tools for everything Serena can handle (`initial_instructions` once,
`get_symbols_overview` instead of whole-file reads, `find_symbol` with body only when needed,
`find_referencing_symbols` instead of grep for usages, `replace_symbol_body` /
`insert_after_symbol` / `replace_content` for edits, `get_diagnostics_for_file` before
building); plain file tools only for builds, git, goldens, non-code files. Faster agents.

## State 2026-10-10 (evening) — help contract v2 done, merging

- `help-extension-contract-v2` (DESIGN episode, A23; ADR-0036 accepted) complete on
  `track2/help-contract-v2` head `c11e286`: chain architecture → llr → plan → ads →
  test-generation → example → implementation (+ follow-up A7/A8) → prove (Silver on the facade)
  → validate (A9: `gmake report` red pre-existing → W2-COV) → review SHIPS (2 P2 fixed
  `3319ef2`, re-review SHIPS). Run state in `workflow/help-extension-contract-v2/` on that branch.
- W2-INT3 (merge into `track2/w2-integration` + full gate) running with integration agent
  15b46244.
- Next: W2-COV (fix the SPARK elaboration early-call error that breaks the gnatcov build of
  `aclida-cli-execution` — `Handler_Count` called during elaboration via `Create_Engine`; add
  `gmake report` to the integration gate) → then W3.
- W2-COV done (`0d56998` + report `df1e5ad` on `track2/w2-cov`; root cause: gnatcov lowers
  expression functions into `*_With_State` helpers emitted above them, so `Create_Engine`'s Post
  calling a later `Handler_Count` broke SPARK RM 7.7 early-call regions in the instrumented
  build only; fix = pure reorder; `gmake report` exit 0, stmt+mcdc 80.3 % full / 86.1 % with
  partial); Terra re-review SHIPS; lesson added to `.opencode/ada-lessons-learned.md`.
  `gmake report` is now part of the integration gate (W2-INT packet amendment). W2-INT4 (merge
  + gate) running with integration agent 15b46244. Then: close the DESIGN line in `plan.md`,
  start W3.

## State 2026-10-11 — W3 in progress (A25: census + slices)

- Review workspace `track2-w3-review` (branch `track2/w3-review` off `f0f3743`, workspace
  `wks_c921fa2cd722b694`).
- Phase 1 census done: `878045c` `workflow/track2-review-campaign/W3-census.md` (+ scripts):
  2055 routines reconciled; 43 `Assert (True)` + 62 always-True + 24 can-only-be-False
  conditions; 3 routines without assertion; 1 swallowing suspect; 252 TAG-GAP / 896 inherited
  (55 LLRs only via inherited tags); 141 package-level globals; 2,786 test-crate diagnostics of
  which 2,057 `-gnatyc` = one per `--@covers` line (systemic, → W4); W3-P1 confirmed (16/16
  `Assert (True)` in `aclida_typed_relationships_tests.adb`).
- Phase 2 (packet `561985e` `W3-packet-review.md`): slice 1 types-data — Terra
  1e56f1a3-9fb5-43d5-ad6c-c4722e1ad458; slice 2 parsing / hooks / misc — Sol (codex)
  1856c787-1ca2-4732-a2bd-6cb17f6826d7; slice 3 validation / help — Opus integrity lead
  0e4c7a51-96e7-4339-a8e5-71d48a2d238a. Then: review-orchestrator merge → `W3-triage.md` →
  P0/P1 remediation, P2/P3 human gate.
- W3 phase 2 done: 3 reports (`8067d01`, `W3-review-{terra,sol,opus}.json`), triage `2571ca2`
  `W3-triage.md` (5 P1 T3-C1..C5, 10 P2 + 1 P3 T3-N1..N11); human A26 (take all) + A27 (regex
  rule as a negative compile probe). Remediation packet `3cf1596` `W3-remediation-packet.md`
  (on `track2/w3-review`); rule: strengthen the test, a strengthened test that fails = CODE
  DEFECT reported, never weakened. Seven workers, each in `track2-w3-r<x>` off `f0f3743`:
  RA 99de6f00 (typed relationships), RB 207e35aa (constrained strings + regex probe),
  RC e87140f1 (parsing / context), RD ad0f3952 (hooks), RE 626d7e1d (config), RF 992a189c
  (help), RG 30ae1ada (providers / env). Then: Terra re-review per batch, merge into
  `track2/w2-integration` with the full gate (incl. `gmake report`), R2 re-tagging, close W3.
- W3 status 2026-10-11: RA (`5544f05`), RB, RD (`f10a917`) SHIPS. Follow-ups after A28-A31:
  RC2 (Last_Wins CODE fix + `---invalid` TAG-GAP) worker e87140f1; RG2 (3 test completions)
  worker 30ae1ada; RE2 (Config restore exception-safe, non-vacuous Terminal_Width, comments)
  worker 626d7e1d; RF2 (delete With_Help_Hint, untrimmed width helper, positional_args_demo
  fragility) worker 992a189c. DESIGN `config-v2` (A29): branch `track2/config-v2` off `f0f3743`
  (worktree `track2-config-v2`, workspace `wks_aaa332786c01628e`), notes `d5c3346`, architecture
  task (quotidien) 866e6c91-e78f-4dd4-a48f-e3fdc3aa09b8 → HUMAN GATE on the ADR. R2 re-tagging
  (incl. the 63 blanket llr_12_help.9/.10 tags of `aclida_root_command_tests.adb`) after the W3
  lines merge.
- W3 lines closed (each re-reviewed SHIPS): RA `5544f05`, RB (branch head), RD `f10a917`,
  RE `22aa75b` (RE2 + orchestrator tag fix), RF `ad0ae7d` (RF2: With_Help_Hint deleted A30,
  width helper, positional_args_demo cwd-independent), RG `cdcd7c9` (RG3: provider named in the
  validation-failure note A32, re-review P2 nit applied). Remaining: RC3 (A34 validation result
  channel refactor) worker e87140f1. config-v2: llr `55e011a` approved (A8); plan task
  5fd128f0 running.
- W3 RC closed: RC2 `ba2845a` (Last_Wins validates replaced values, A28) + RC3 `89db77e` (A34:
  dispatching `Validate` returns `Aclida.CLI.Types.Validation_Result`, no Constraint_Error for
  validation failures; Run_Conversion_Failed guard; tests) + `4b82a92` (message assertions);
  re-review SHIPS. All seven W3 lines closed. W3-INT (merge w3-review + RA RD RE RG RF RB RC into
  `track2/w2-integration`, full gate incl. `gmake report`) running with integration agent
  15b46244. Next: R2 re-tagging; config-v2 continues (plan task 5fd128f0; merge integration into
  `track2/config-v2` before its `ads` task).
- W3-INT merged (`448ca2f` on `track2/w2-integration`; merges 249af92 … 9fb7e80; full gate green
  incl. `gmake report` ≈80.9 %, 2067 x5 + help-surface + regex probes, e2e 136 ok / 4 skip both
  TERM, prove flow set identical); merge-resolution review SHIPS (d8663311).
- config-v2: plan `946c306`; integration merged into `track2/config-v2` (`42f0ddf`); ads task
  6ae5b0da running (interface checkpoint next).
- R2 re-tagging: packet `c271cc4` `R2-packet.md`; branch `track2/r2-retag` off `448ca2f`
  (worktree `track2-r2`, workspace `wks_6b467568717276aa`); agent 83de1426 (excludes the files
  config-v2 rewrites). W3 closes after config-v2 + R2 merge.
- R2 (A35): `track2/r2-retag` reset to honest state `5eb850a` (only root_command_tests and
  concrete_conditions_effects genuinely narrowed; inherited 875 → 753) + grouping `562528f`.
  R2b, four parallel per-routine narrowing workers on branches off `562528f`:
  A ebbc4c66 (`track2/r2b-a`: lexer / parser / posix / command / arity, 241 routines),
  B 4504906f (`track2/r2b-b`: completion / integration / options / serialization, 233),
  C 6ad87f8a (`track2/r2b-c`: typed env vars / validation / types, 215),
  D be29b45b (`track2/r2b-d`: env prefix / diagnostics / execution / misc, 222). Each: per-routine
  table report, then a Terra sample review of the tags.
- config-v2: test-generation `6625c7c` oracle-passed; example task cd8fcf21 running (API
  checkpoint next), then implementation → prove → validate → review.
- R2b done: A `bea3bf0` (271 routines, inherited 190 → 0, TAG-GAP 51 → 0, gained llr_8_parse.19),
  B `4face42` (233, gained 17 incl. llr_21_command_ir_json_dump.25 newly reached), C `f022ac2`
  (215, gained 13), D `f5c8ae4` (222, gained 22); none lost; gmake test 2067 and trace-check 0
  on each. Terra sample reviews (≥30 routines each, DO NOT SHIP above 10 % wrong / any copying):
  A 2bb2dbc9, B 1892a022, C 242e2c00, D 91dab3ab.
- config-v2: example `36156c1` approved (A10); implementation task b834bdd0 running
  (`.ai/.impl-lock` set — remove when it finishes).
- R2b sample reviews: all four DO NOT SHIP (10-20 % wrong tags; weak tags kept to preserve the
  last evidence) → A36 / A37. R2c (Opus, full re-audit of every routine, honest tags, uncovered
  statements listed for R2-T; findings JSON `R2b-<X>-review.json` in each group worktree):
  A a85e0bd3, B d5668b51, C ca9bf67b, D 85c322fc. Then: merge the four groups into
  `track2/r2-retag`, R2-T writes the missing tests (W3 rule), new Terra sample, merge R2 into
  integration.

## CONSOLIDATED STATE 2026-10-11 (read this first in a new session)

Integration branch: `track2/w2-integration` head `448ca2f` (W1 + W2 + help contract v2 + W2-COV +
all W3 lines; full gate green incl. `gmake report` ≈80.9 %). Nothing on `main`.
Decisions: `questions.md` A1-A41 (this branch). Feature run states live on their own branches.

In flight:
1. config-v2 (A29 / A33, ADR-0037 retire Aclida.Defaults.Config + Help_Styles): branch
   `track2/config-v2` (worktree `track2-config-v2`, workspace `wks_aaa332786c01628e`), run state
   `workflow/config-v2/` (plan.md, questions.md A1-A11, implementation.md). Done: architecture,
   llr, plan, ads, test-generation, example, implementation (cli 2113, 5 backends, e2e). Running:
   prove (Fable) 0b1cdd85. Next: validate (codeur-pi; full gate incl. run-all-backends all five,
   run_e2e --all-backends, `gmake report`) → review (Terra) → merge into `track2/w2-integration`
   with the full gate (it already contains the W3 merge `42f0ddf`).
2. R2 re-tagging (A35-A37, A38-A41): branches `track2/r2b-{a,b,c,d}` (off `track2/r2-retag`
   `562528f`; worktrees `track2-r2b-{a,b,c,d}`). R2c (Opus) done: A `5ca3dbe`, B `d0fa797`
   (+ 3-tag fix by d5668b51 running), C `a7cf013`, D `ab4e81f`; Terra samples C / D SHIPS, A ok on
   its files. Next:
   a. merge r2b-a..d into `track2/r2-retag` (disjoint files);
   b. R2-T (tests, W3 rule — a failing new test = code defect reported): real tests for
      llr_8_parse.7 (sub-command vs positional priority; retag the 25 delimiter_dispatch routines
      honestly), llr_8_parse.15 (amended per A38: user root global flags + `--help`, `--version`
      root-only), llr_21_command_ir_json_dump.10, llr_17_env.12/.13/.16/.17/.25 (standalone env
      binding), llr_6_execution_context_narrow.11, llr_7_exit_codes.12 (pinned narrow-width
      rendered section, same assertion on every backend via run-all-backends),
      llr_6_execution_context_narrow.4 (A40 negative compile probe + companion AUnit tag),
      `Split_By_Delimiter ("")` vs llr_8_parse.49; amend llr_8_parse.15 (A38) and llr_20_shell.34
      text (meta.decision); llr_20_shell.32 stays uncovered until the A39 feature (waiver or
      backlog note in the meantime — ask the human if trace-check must stay green);
   c. A41 sampled Terra audit of the routine-level tags in the files outside the four groups
      (exclude the nine config-v2 files); full Opus R2c only for files > 5 % wrong;
   d. merge `track2/r2-retag` into `track2/w2-integration` (after config-v2 merges, to avoid
      conflicts on the nine config-v2 test files), full gate.
3. After R2 + config-v2 merged: close W3 in `plan.md`; schedule the A39 feature
   (application-registered shell backends: architecture → ADR → human gate → chain); then W4
   (build system, scripts, examples, CI — includes the test-crate `-gnatyc` / `--@covers` style
   conflict, the shared-Alire-cache build races seen when several worktrees build the tracer at
   once, the W4-T1 PTY harness, W4-T2 toolchain items) and W5 (docs).

Process rules in force: Pi / omp agents must `activate_project` Serena on their worktree first
(memory `pi-agents-use-serena`); re-review every fix diff with a fresh Terra; a failed re-review
goes to the human with facts in French; the orchestrator re-runs every oracle itself.

### Update (same day, later)
- R2c-B 3-tag fix `44027c7` (checked: tag lines only). Groups A-D merged into `track2/r2-retag`
  → `bf625a8` (no conflict). trace-check: 11 uncovered = env.12/.13/.16/.25, shell.32,
  json_dump.10, hooks.7 (NEW: B and D each dropped their over-broad `.7` tags; no test runs
  On_Initialize ordering), narrow.4/.11, exit_codes.12, parse.15. (env.17 now covered.)
- R2-T launched: agent 99cccaca (Opus), worktree `track2-r2-t` (workspace
  `wks_e692630450875061`, branch `track2/r2-t` off `bf625a8`), packet `R2-T-packet.md` (`134b8a4`).
- A41 sampled audit launched: agent dec32ef7 (Terra), worktree `track2-r2`, packet
  `R2-A41-audit-packet.md`, output `R2-A41-review.json` (uncommitted, in `track2-r2`).
- Then: FULL-PASS files → Opus R2c pass; merge `track2/r2-t` into `track2/r2-retag`; Terra review
  of R2-T diff; merge R2 into integration after config-v2.
- A41 Terra sample (`R2-A41-review.json`, uncommitted in `track2-r2`): 85/206 sampled routines
  wrong (41 %), 24/30 files FULL-PASS. delimiter_dispatch full audit added to R2-T (addendum);
  other 23 files → R2c-E c0cd8f3d (`track2/r2c-e`, wks_f78e7e5d940acc5f), R2c-F f52dd66a
  (`track2/r2c-f`, wks_8bae1ad18a1029d8), R2c-G f5b8602f (`track2/r2c-g`, wks_e9598882f277149c),
  all Opus, packet `R2c-EFG-packet.md` (`5c492b7`). Their newly-uncovered lists feed a further
  test batch (R2-T2) after R2-T.
- 2026-10-11 ~17h: every Claude agent hit the session limit (reset 19:50); re-prompted at 22:10
  (same ids): prove 0b1cdd85, R2-T 99cccaca, R2c-E/F/G. Sub-agents are ALWAYS Paseo agents.
- A42 (22:15): claude agents archived, relaunched on codeur-pi (Pi DeepSeek V4.1 Flash):
  prove eb574a62, R2-T bef79e6b, R2c-E e4ce6d93, R2c-F c290af9d, R2c-G 5a1f349b. Never use
  claude/* providers for sub-agents. Terra re-review of each result is mandatory.
- R2c-E `d231df2` Terra SHIPS (0/30) → merged into `track2/r2-retag` `fd7a8a5` (+ A41 JSON
  `3e5844d`). R2c-F `f2a99f1` Terra DO NOT SHIP 2/36 (accessor-only routines on parse
  statements) → follow-up sent to c290af9d. R2c-G `a73fb84` Terra DO NOT SHIP 7/34 (i18n kept
  unchecked, env factory, Present condition; A41 i18n:1015 unfixed) → follow-up sent to
  5a1f349b. Fix diffs then get a FRESH Terra re-review (one attempt; failure → human).
- Carry to the config-v2-files retag (after config-v2 merge): `aclida_parse_diagnostics_tests.adb:564`
  `Test_Env_Value_Error` really verifies llr_17_env.15 (untagged).
- Weak tests reported by R2c E/F/G (not tag issues, later batch): help_pipeline duplicate
  `or else` disjunct; root_command Test_Empty_Epilogue_No_Output / Test_Fallback_Help_Flag_Character;
  near-unfalsifiable non-empty asserts; Test_Set_Per_Command_Mode never reads back; Assert (True)
  routines in group F; 8 env factory `/= null` tests; i18n goldens never vary the seam.
  Requirement gap: `--help` wins over required/repeat validation (no test-verified LLR).
- R2c-F (A43) and R2c-G (Terra re-review SHIPS) merged → `track2/r2-retag` `c5d8b72`; trace-check
  21 uncovered (R2-T closes 10 of them). config-v2 prove worker-passed `f0ac76c` (plan `db16d7e`);
  validate d90ade20 running. R2-T `f0e408c` (cli 2079, 5 backends, trace 1 = shell.32): CODE
  DEFECT `Split_By_Char ("")` → 0 values vs llr_8_parse.49 (arity.adb:402) — Terra review
  68705d96 running (incl. caller analysis), then human decision on the defect.
- R2-T2 (after R2-T merge): llr_17_env.1/.5/.6/.9/.14/.21/.22/.23/.24 need real tests; .15 tag
  on `aclida_parse_diagnostics_tests.adb:564` at the config-v2-files retag.
- R2-T: P2 fix `496e7d2`, A45 strict validator check `d6fd8ab`, A44 Arity empty-split fix
  `d61e622` (cli 2080, 5 backends) — Terra re-review 2 SHIPS → merged `track2/r2-retag` `4e0ff68`;
  trace-check 11 = llr_17_env.1/.5/.6/.9/.14/.15/.21/.22/.23/.24 + shell.32. Orchestrator re-run of
  build + gmake test on 4e0ff68 in progress.
- R2-T2 launched: 3bd8997a (codeur-pi), worktree `track2-r2-t2` (wks_3d9d20b4a6fa4214, branch
  `track2/r2-t2` off `4e0ff68`), packet `R2-T2-packet.md` (`df8c89b`). Then Terra review → merge
  → R2 into integration (after config-v2).
- R2-T2 `69da490` (6 routines, cli 2086): Terra DO NOT SHIP (3 MAJOR: .1 no CLI-token/handler
  check, .5 setter not exercised, .23 only one masking path) → follow-up sent to 3bd8997a.
  3 CODE DEFECTS → A46 fix code, AFTER config-v2 + R2 merge (help-builder overlap): "ENV-HELP fix
  batch" on a branch off integration.
- config-v2 validate `da9a8b5`: 8/10 green (5 backends 2113, e2e 136 ok both TERM, report 81.13 %,
  flow set identical); FAIL format drift (19 files) + .pot line refs → impl follow-up 2ebad5b6.
  Then Terra review → human merge gate → merge. Requirements meta.status moves are the
  orchestrator's at merge (validate.md note).
- R2-T2 `e4581f2`: .1/.5 fixed; .23 re-review failed → A47 third attempt (3bd8997a). New CODE
  DEFECTS A48 (validator-text leak) and A49 (standalone env validators never run) join A46 in
  the ENV fix batch after config-v2.
- config-v2 review DO NOT SHIP (F1 P0 Collect_* bodies SPARK Off under trusted Post; F2 P1
  Compose_Identity concat preconditions) → fix `e70a365`/`351d8f6` (codeur-pi; Serena could not
  activate: "activate_project requires session_id") → fresh Terra re-review d64be144.
- A50: config-v2 → amend llr_16_i18n.7 + merge into integration + full gate: agent 4fe72b66
  (worktrees track2-config-v2 then track2-w2-int), report CFG2-INT-report.md.
- R2-T2 A47 third attempt `e802357` → fresh Terra re-review 2 4e27d3db.
- R2-T2 A51 `030d2c7` → Terra re-review 3 SHIPS → merged `track2/r2-retag` `2f40cf1` (cli 2091).
  trace-check 5 = llr_17_env.15 (config-v2 file tag), .21/.22/.24 (ENV fix batch: A46/A48/A49,
  kept-aside tests verbatim in R2-T2-report.md Follow-ups 1-3), llr_20_shell.32 (A39).
  R2 is COMPLETE pending: merge into integration after config-v2, then the config-v2-files retag.
- DeepInfra billing stop (402) killed the A50 merge agent after the merge; credits restored by
  the human. Orchestrator ran the gate itself (`/tmp/track2_int_gate.sh <wt> <logdir>`):
  config-v2 merged `4b38727` (A50 `79e1658`), FULL GATE GREEN → CFG2-INT-report `5de8bfb`
  (cli 2113 ×5 backends, e2e 136 ok ×2 TERM, report 81.11 %, flow 300 unique unchanged).
- R2 merged into integration `12b21a1` (git-clean); full gate running (logs /tmp/r2-int-gate).
- R2c-H (nine config-v2 test files + llr_17_env.15 tag): dd3e1e0c, branch `track2/r2c-h` off
  `4b38727`, packet `84edfe8`. ENV-FIX packet `bec427f` ready (launch off integration after R2
  gate green; .22 PART B = public API → ads human checkpoint).
- R2 merged into integration `12b21a1`; gate green except the 5 scheduled uncovered statements
  → R2-INT-report `085416b` (cli 2137 ×5, e2e 136 ×2, report 81.32 %, flow 300). Integration
  head = `085416b`.
- R2c-H: fix `a762d93` (re-review failed on 1 retag) → A52 strengthen tests `dc1fa6d` (5 routines,
  mutation-checked) → fresh Terra re-review 2 5095447c. Then merge `track2/r2c-h` into integration.
- ENV-FIX launched: c? (see Paseo "[ENV-FIX]"), worktree `track2-env-fix` (wks_c726f6f6433d394a,
  branch `track2/env-fix` off `085416b`), packet `bec427f`. .22 PART B API → human ads checkpoint.
- Tooling note for W4: in Pi agents Serena activates but the Ada language server does not
  initialise (agents fall back to plain reads); earlier "activate_project requires session_id".
- R2c-H (A52/A53, Terra re-review 3 SHIPS) merged into integration `0c20476`. Gate: all green
  except e2e TERM=dumb (Alire "unexpected error" race with the concurrent ENV-FIX build; xterm
  run 136/0; dumb re-run in progress) and trace-check: llr_17_env.21/.24, llr_20_shell.32 as
  scheduled, llr_17_env.22 now covered by aclida_help_tests (A43 clause), and NEW llr_9_val.8
  uncovered (cross-branch: R2 retagged the constructor-state carriers to none:, R2c-H dropped
  the help-display one) → R2-T3 632ae520 writes real default-application tests (branch
  `track2/r2-t3` off `0c20476`, wks_e83abeba4939dc74). cli 2142.
- Integration head `234472d` (+ report commit): config-v2, R2, R2c-H, R2-T3 merged; cli 2148;
  trace-check uncovered = llr_17_env.21/.24 (ENV-FIX) + llr_20_shell.32 (A39). R2 track DONE.
- ENV-FIX (0570b9c7): review P0 fixes + A54 PART B API in progress → fresh Terra re-review →
  human merge gate → merge (gate full).
- ENV-FIX (A46/A48/A49/A54/A55/A56/A57; new statement llr_17_env.34; public API
  Set/Get_Option_Env_Category_Display_Priority, Set/Is_..._Pinned_First, Set/Is_..._Hidden) merged
  into integration `9572258`; full gate running (/tmp/envfix-int-gate). Expected trace-check after
  merge: only llr_20_shell.32 (A39).
- Carried P3: flag help shows no explicit required/optional status (llr_17_env.34 wording).
- W3 + R2 CLOSED (plan `f90258f`); integration head `0a66e1f`, full gate green, trace-check only
  llr_20_shell.32. A39 feature started: branch `track2/shell-backends` off `0a66e1f` (worktree
  `track2-shell-backends`, wks_ab7a2c1a75a46da2), notes/plan `31180ff`; architecture worker
  launched (see Paseo "[architecture] shell-backends"). Next: human design gate on its six
  decisions + ADR. W4 is unblocked (can start in parallel: review wave).
- W4 review wave launched (A58): Terra 266c3076 (S1), Sol 105e9683 (S2), Opus b60faa9d (S3);
  reports W4-review-{terra,sol,opus}.md in `track2-w4-review`. Next: merge → W4-triage.md →
  P0/P1 remediation, P2/P3 human gate.
- W4: reports + triage `490ee3e` (track2/w4-review: 7 P1 clusters C1-C7, 13 P2/P3); A60-A62;
  packet `6386a7a`; running RA 8ee2bc27 (CI), RB dd78e74f (Makefile/tracer/coverage), RC aa87eb39
  (-gnatwe), RD 7a52e283 (scripts); RE1 / RE2 (examples) to launch off `track2/w4-rc` after RC.
- A39: architecture gate A59, LLR gate A63 (llr_20_shell.32/.34/.39-.49; .40 reword sent to the
  llr agent f79737ee); next task: plan.
- W4: RD fix 3048732 → re-review failed → A64 second attempt (7a52e283). RA CI 1035f2b (11 jobs,
  actionlint ok, local pinned build ok) → Terra re-review 9bd30b8c; A65: human publishes anystring
  648d2cf + umwi b7b0e10, then RA swaps to plain pins (follow-up for 8ee2bc27).
- A39: plan ebe32b8 (P6: selector rejection reuses the existing Constraint_Error conversion
  channel = pre-existing debt X3/Track 3 — raise at the ads checkpoint); ads worker ae211632.
- W4-RA Terra re-review: DO NOT SHIP, single P1 (checkout-siblings.sh:66 applies the anystring
  patch fallback without verifying the expected tree hash ce3ad09…). Resolved by A65: once the
  human publishes anystring 648d2cf and umwi b7b0e10, RA drops the patch / PR-ref and pins plain
  commits; that swap gets a fresh Terra re-review. WAITING on the human's publication.
- W4-RD merged into integration `5ad1944` (script gates green). W4-RB re-review failed → A69/A70
  second attempt (dd78e74f). A39: A67 API + A71 Rejection_Message validated; test-generation
  worker launched (see Paseo "[test-generation] shell-backends").
- W4-RC (-gnatwe, Terra SHIPS: 1254 registrations, 2173 tag pairs, no evidence lost) merged into
  integration `e777999` (gmake test green). RE1 (C7/C10-C12) and RE2 (C13-C20) launched off
  `e777999` (worktrees track2-w4-re1 / -re2). RB second attempt (A69/A70) under Terra re-review 2.
  A39 test-generation `c3a27fe` (31 routines, oracle re-run ok) — warnings cleanup for -gnatwe sent.
- A39: tests warning-free under -gnatwe `35e6e5c`; branch synced with integration `efcb469`;
  example task (custom_shell) launched. W4-RB third attempt (A72) sent to dd78e74f.
- A39: example `e71c30e` validated (A75); implementation worker launched. W4-RB fifth attempt
  `f640020` (exact terminator; alr 2.1.0 has no structured solve output) under Terra re-review 5.
- Follow-up note: `Aclida.CLI.Completion.Completion_Result` is not tagged (no prefixed notation).
- Integration `d1372c9`: W4-RD, RC, RB, RE2 merged. Pending W4: RE1 (A78 second attempt), RA
  (waits for the human's sibling publication, A65). New PROV-SENS batch 98ed4474 (A79). A39
  implementation resumed after A77. W4 full gate after RE1 + RA + PROV-SENS merges.
- Integration `9bb143a`: W4-RE1 merged (conflict in package_manager_handlers resolved by hand:
  pragma Unreferenced + Get_Flag; 8 touched examples e2e ok). PROV-SENS `3cabcaf` review DO NOT
  SHIP → A80 (API extension, checkpoint pending) + P1/P2 fixes. A39 implementation `305a6a1`
  (lib clean, e2e 141 ok both TERM) → Q2 test-side fixes (A81) sent to the test-generation agent.
- MERGE ORDER CONSTRAINT: requirement keys must be contiguous (E-DESCKEY). A39 owns
  llr_20_shell.39-.49; PROV-SENS's review-only split statement is llr_20_shell.50 (`3aab97f`).
  → merge `track2/shell-backends` into integration FIRST, then `track2/prov-sens`; validate-reqs
  / trace-check only on the combined state. PROV-SENS (A82 `e1d59c3`, 2170 tests, flow 300)
  under Terra re-review 04c9e556. A39: implementation worker-passed `bbd77b6`; prove 3eb8e410.
- A39 prove `9d1de8a`: flow set identical (300); unproved: Registry.Element (container Pre + null
  exclusion), Register 4/12, Generate_Install_Instructions & preconditions; post-checkpoint API
  tweaks: Nullable_Shell_Backend_Access now `access constant`, Element `Pre'Class` — FOR THE
  REVIEW to rule (AoRTE + A67 checkpoint). Validate worker launched.
- REGRESSION found: since W4-RC (-gnatwe), `gmake report` is RED on integration — the
  gnatcov-instrumented coverage build of the test crates uses a warning set with -gnatwj etc.
  (first failure aclida_help_examples_tests.adb:102 `(1 .. 14 => ' ')`). Fix batch W4-RC2
  (branch `track2/w4-rc2` off `9bb143a`, wks_e2f099ed3a7a251e). The integration gate (step 12)
  was not re-run after RC/RB/RE*: run the FULL gate after RC2 + PROV-SENS + A39 + RA.
- A39 MERGED into integration `ced97e7` (A88). Full gate running (/tmp/a39-int-gate); `gmake
  report` expected RED until W4-RC2. Next merges: PROV-SENS (after its A86 re-review), W4-RC2,
  W4-RA (waits on the human's sibling publication).
- W4-RC2 merged `3987572` (root cause: -O0 coverage build emits -gnatwj; one-char fix). Integration
  `gmake report` now compiles but fails the ratchet on A39 code → A39 coverage task (A90), branch
  `track2/a39-coverage` off `3987572` (wks_26ce1d06e7e0dd13).
- Integration `aeec1fd`: A39 coverage merged (`326e361`), coverage baseline ratcheted to 82.06 %.
  W4-RA published pins `962ee26` (umwi 9b9bd64 == b7b0e10 tree; anystring 648d2cf) → A94 cache fix.
  PROV-SENS A92 last attempt running.
- PROV-SENS merged into integration `39f0aa4` (A79-A95: provider/declared sensitivity in every
  diagnostic, excerpt redaction, parser-attributed redaction, display-width excerpts, KI-041,
  coverage 82.37 %). All W4 lines merged (RA, RB, RC, RC2, RD, RE1, RE2) + A39 + A39 coverage.
  W4 closing full gate running (/tmp/w4-close-gate); then raise the coverage baseline, write the
  W4 close report, close W4 in plan.md, start W5 (docs).

## STATE 2026-10-14 — W4 CLOSED, W5 NEXT
- Integration `track2/w2-integration` HEAD `28b7624` (W4-CLOSE report): every W1-W4 line, A39 and
  PROV-SENS merged; full gate green (cli 2245 ×5, e2e 161 ×2 TERM, report 82.37 % with the ratchet
  baseline raised, flow 300 KI-039, trace-check 0, no uncovered statement). Decisions A1-A95.
- Plan `4bedac3`: W3, R2, A39, W4 done. Remaining: W5 (docs: guide rewrite getting-started /
  reference / validation how-to + N7 stale package headers), then final (consolidated report,
  STATUS/CHANGELOG, human merge gate onto main).
- Sub-agents: Paseo Pi DeepSeek V4.1 Flash workers; Terra reviewers; Opus allowed only as a
  reviewer when the human says so (A58). Integration gate script: /tmp/track2_int_gate.sh <wt> <logdir>.

## STATE 2026-10-14 (later) — housekeeping done, W5 running
Read THIS section first; the earlier sections are history and may lag. `plan.md` and
`questions.md` are authoritative.
- Housekeeping (`questions.md` § Housekeeping 2026-10-14): 7 stale `— OPEN` headers closed,
  dangling "A10" fixed to "A8 (answer to Q10)", every carried item allocated in `plan.md`
  § Queues (W5-carry: N3, N7, W2-RL-006 class; final-gate queue FG-1 … FG-8), RRG-F1 closed,
  llr_20_shell.32 verified covered by A39 (no waiver; trace-check 0 / 0 on `28b7624`).

### Decision-numbering discipline (rule from 2026-10-14)
- `A<n>` / `Q<n>` with no prefix = Track 2 campaign decisions, only in this directory's
  `questions.md`. One sequence, append-only. Never reuse a number, never skip one.
- A design episode or feature run (its own `workflow/<feature>/questions.md`) uses its own
  namespace. Write the prefix on every citation OUTSIDE that feature's own files: `CV2-A10`
  (config-v2), `HCV2-A7` (help-extension-contract-v2), `SB-A3` (shell-backends), and for later
  episodes `<FEATURE-TAG>-A<n>`. When the human answers a feature question that also changes the
  campaign, the campaign record cites both numbers (e.g. "A59 = SB design gate").
- Earlier HANDOFF lines that cite feature decisions without a prefix ("example `36156c1` approved
  (A10)", "follow-up A7/A8", "A9: gmake report red") are config-v2 / help-contract-v2 numbers.
  Read them as CV2-A10, HCV2-A7/A8, HCV2-A9. They were not rewritten (history).

### CONOPS re-signoff procedure (A8 lifted "CONOPS untouched"; the signature mechanism stays)
- `requirements/signoffs.yaml` holds a human sign-off per review item (`conops`, `waiver:<leaf>`,
  any derived requirement), keyed to a sha256 digest of the reviewed text
  (`engine/report/src/vreport/signoff.py`). Current state on `28b7624`: all 4 items signed
  (Quentin DAUPRAT, 2026-10-05). `conops.md` has been unchanged since the sign-off.
- Editing `requirements/conops.md` (allowed by A8, through the hlr task spec with a dated
  `meta.decision` / note citing the human answer) makes the stored digest stale. `gmake signoff`
  then lists `conops LAPSED`, and `gmake report` renders "CONOPS validity: sign-off lapsed". This
  is not an exit-status gate, so a lapse is SILENT on every automated check. The same applies to
  `trace_waivers.yaml` entries (`waiver:<leaf>`).
- Procedure for any edit of conops.md or a waiver:
  1. The orchestrator / worker NEVER recomputes or edits a digest (signoffs.yaml header: "Agents
     MAY NOT recompute the digest automatically").
  2. After the edit, run `gmake signoff` and record the LAPSED item in the batch report and in
     `questions.md` as a question for the human (the text that changed + the diff).
  3. The human re-reads and re-signs: `gmake signoff ITEM=conops BY="<name>" DATE=<yyyy-mm-dd>
     NOTE="<decision id>"`. A re-stamp keeps the `note:`.
  4. Gate: the final merge gate requires `gmake signoff` → "all N items carry a current
     sign-off". The final report checks this explicitly.

### W5 (in progress)
- Authoring worker (profile quotidien), worktree `track2-w5-docs`, branch `track2/w5-docs` off
  integration `28b7624`; packet `W5-packet.md` (this directory). Then a light review: Terra
  (technical accuracy vs code) + Sol (tutorial edge cases) on the diff, then the orchestrator
  spot-compiles the guide examples, merges into integration with the gate, and writes the
  consolidated final report. STOP there: the merge to main is the human's.
- W5 launched: agent 91d73815-1cb2-414c-a803-b4e7e995e93a (profile quotidien = claude Opus 5.5,
  named explicitly by the human for W5; an exception to A42 for this wave only), workspace
  `wks_bcf6e14ce3b3b973`, worktree `track2-w5-docs`, packet `a14ed1f`.
- W5 authoring done (`track2/w5-docs` 615b4a3 … 8f5dad3, worker gate green, 9 questions Q1-Q9 in
  W5-report.md). Orchestrator spot-check: tutorial rebuilt from scratch per the guide in
  /tmp/w5-orch (fails without `-gnat2022` as the guide says, builds with it); all 7 shown outputs
  identical (exit statuses from the worker's bbt log: lean-ctx blocks running fresh binaries).
  Light review: Terra 1cbf4943 SHIPS (P2 TERRA-001 Make_Topic signature); Sol 8e651639 DO NOT SHIP
  (P1 SOL-001 sibling checkout setup missing before `alr with`; P2 SOL-002 As_Warning
  contradiction). Sol accidentally ran `alr init` in the shared worktree (untracked hello_cli/,
  removed by the worker). One remediation round sent to 91d73815, then a fresh Terra re-review.
- ENVIRONMENT FINDING (for the human, not changed: outside the repo): the sibling symlinks in
  `~/.paseo/worktrees/17iq30tk/` have pointed into `/tmp/w4ra-rereview3.IaFKd5/cache/<name>`
  since 2026-10-13 18:35 (set during the W4-RA re-review 3). Those checkouts sit at the CI pins
  (anystring 648d2cf, functional 9795914, radix_literals 026e1ba, termicap 2883ec6, umwi 9b9bd64,
  vss_text 7dd4c48; the only local changes are Alire-regenerated config files), so every gate
  since then, including W4-CLOSE, ran against the published, release-intended set. But /tmp is
  volatile, and the canonical siblings in ~/workspaces/Ada differ (termicap 472f5e1, umwi
  b7b0e10). Re-point or re-materialise them deliberately (`tools/ci/checkout-siblings.sh`).
- W5 fix round `39e8a47` `bf295c4` → fresh Terra re-review 00c6c405 SHIPS, no finding → merged into
  integration `e9635a9`; full gate running (/tmp/w5-int-gate).
- STANDING RULE (human, 2026-10-14): NO ASCII DIAGRAMS. Every diagram in the docs is Mermaid
  (flowchart / classDiagram / sequenceDiagram / stateDiagram-v2). Real program output samples
  stay in ```text blocks. Every doc packet and doc review prompt must state it. User docs
  follow Diátaxis, and each guide page must be VERIFIED in its quadrant (not assumed).
  W5 had neither check → follow-up round W5-D sent to 91d73815 (convert every ASCII diagram in
  docs/ + README to Mermaid; Diátaxis audit table), then a fresh review, a re-merge and the
  docs gate.
- W5-D Terra 2315446e SHIPS (44/44 Mermaid rendered) → merged `cb48c38`. Full gate on `e9635a9`
  green (cli 2245 ×5, e2e 161 ×2 TERM, report 82.37 %, flow 300 identical to W4-CLOSE);
  validate-reqs / trace-check / check-workflow re-run on `cb48c38` unchanged; signoffs current.
- FINAL REPORT `TRACK2-FINAL-report.md` (integration `0f86d44`, copy here). Track 2 STOPS: the merge
  to main, the FG queue and the W5 questions Q1-Q10 belong to the human. Note: the integration
  branch holds an older plan.md / questions.md; bring this run-state branch in at the merge.

## STATE 2026-10-15 — release-prep batch: toolchain policy (item 1)

- ENVIRONMENT FINDING (for the operator, not changed by the repository): during follow-up D
  (2026-10-14) the machine-global Alire toolchain had auto-updated to `gnat_native 16.1.0`,
  which broke `gmake check-tracer-solution` / `gmake trace-check` — the tracer pins
  `gnat = "=15.1.2"` / `gnat_native = "=15.1.2"` (`engine/ada_tracer/alire.toml`; libadalang
  < 26 does not declare its incompatibility with gnat >= 16). A coder downgraded the global
  selection to `gnat_native 15.1.2` as a **TEMPORARY** measure
  (`~/.config/alire/settings.toml` `[toolchain.use]`).
- OWNERSHIP: the machine-global selection is the HUMAN's decision — keep 15.1.2, revert to
  16.1.0, or adopt another policy. The repository **no longer depends on it** (human decision
  2026-10-15, per-crate scoped policy): `tools/toolchain.expected` declares per-crate policies
  (library crates: floor GNAT 15; tracer and i18n extractor: exact 15.1.2) and
  `tools/check_toolchain.sh` checks what each crate RESOLVES (`alr show --solve`), never the
  global selection. `gmake doctor` prints the global selection as information only;
  `gmake check-toolchain-libs` / `check-toolchain-tracer` gate `build` and the tracer targets.
  See `docs/known-issues.md` KI-042.

## STATE 2026-10-27 — toolchain alignment: gnat_native 15.1.2 validated family-wide

- The machine-wide toolchain selection STAYS at `gnat_native 15.1.2` — a human decision on
  2026-10-27, no longer a temporary measure. The repository still does not depend on it.
- Twelve library-family crates had drifted to 16.1.0 (`libs/aclida_terminal`,
  `libs/aclida_terminal/tests`, `libs/layout`, `libs/reflow`, `libs/reflow/tests`,
  `libs/reflow/examples/paragraph_demo`, `libs/style/tests`, and the five
  `libs/style/examples/*`). They were aligned by deleting each crate's `alire/alire.lock` and
  re-solving — `alr -n update` does not move a lockfile that pins another compiler — and
  rebuilding. Lockfiles are gitignored local state; nothing was committed for them.
- `gnat_native 15.1.2` is now the VALIDATED library compiler: `build_all_crates` (7 crates,
  debug + release), `gmake test` (2961 tests), the AUnit suite on all five anystrings backends
  (2263 tests each), `run_e2e.sh --all-backends` (161 ok / 4 skip / 0 FAIL) and the trace,
  requirement, i18n and format gates all pass. The `.ali` proof reads each file's contents
  (an `.ali` starts with `V "GNAT Lib v15"`), run from the repository root:
  `find libs -name '*.ali' -not -path '*/alire/*' -exec grep -l '^V "GNAT Lib v15' {} + | wc -l`
  → 3874; the same with `v16` → 0; `grep -L '^V "GNAT Lib v1[56]'` → 0 (neither line); plain
  `find libs -name '*.ali' -not -path '*/alire/*' | wc -l` → 3874 total.
  Aligning a lagging crate is a repo-relative procedure (back the lockfile up next to itself,
  delete and re-solve, roll back by restoring the backup), recorded in
  `tools/toolchain.expected`; the `~/.local/share/alire/builds` cache state is the operator's
  to clear, never a task's.
- The alignment exposed KI-037's real defect: 15.1.2 materialises the by-value
  `Root.Get_Registry` temporary that 16.1.0 elided, so the `vss` suite crashed inside the help
  path. Fixed by the `fix(help)` commit: an internal copy-out seam
  (`Aclida.CLI.Commands.Root_Command.Internal.Copy_Registry`) takes the builder's frame from
  9,108,448 B to 38,576 B. The public `Get_Registry` function is unchanged, so any caller of it
  still needs a large stack under `vss`. The three 8 MiB stack probes pass on every backend,
  and `tools/stack_limit.sh` stays.
- Two traps, recorded as procedure in `tools/toolchain.expected`: deleting the lagging
  crates' lockfiles (because `alr update` keeps a pinned compiler), with a repo-relative backup
  and rollback; and Alire's dependency build caches — keyed by dependency hash, not by
  compiler, so after a switch they can hold mixed `.ali` and a bind fails with
  `<unit>.ali is incorrectly formatted` or a SIGTRAP. Observed: two bind failures
  (`a-szuvau.ali` under vss, `umwi-properties.ali` under standard) that cleared on re-running
  the same target; the cause was not isolated. That cache state lives outside the repository:
  a task reports it and leaves it alone; clearing it is the operator's call. See
  `docs/known-issues.md` KI-042.
