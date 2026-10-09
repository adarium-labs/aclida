# Track 2 — orchestrator handoff (2026-10-09)

Read this first in a NEW orchestrator session (the previous session exceeded its context
budget). Authoritative run state: `plan.md`, `questions.md` (A1-A19), `W1-triage.md`,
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
  - help overflow: `track2/w2-rc-help` (`74bda9f`; C5, C12, Q10, Q13) — accepted by A16
    (RRC3-F1 is the accepted overflow policy; its boundary tests ride with W2-RH);
  - validation fatal / exact blocking: `track2/w2-rj-validation-fatal` (`c296a62` code +
    `e89fc7a` llr_22 text, A14 / A18) — W2-RJ3 Terra re-review SHIPS, no finding (note:
    warning-only marker prose remains in legacy StrictDoc inputs under `docs/requirements/`
    and older tech-spec prose — non-canonical, out of scope).

## In flight (Paseo agents; one attempt each, then a fresh Terra re-review)

| Batch | Branch / worktree (`~/.paseo/worktrees/17iq30tk/`) | Decision | Agent id |
|---|---|---|---|
| W2-RH (T1, T2, N4, T7, N2 + A16 overflow boundary tests) | `track2/w2-rc-help` / `track2-w2-rc`, packet `0f6c499`, commits `948dfca` `596aa3e` `de34314` + report `a7fd355` (gate green: 1993/1993 x3, e2e 28/28; A16 capacity 1/2 not buildable — compile-time config) — Terra re-review DO NOT SHIP (Q19, 3 P1 + P2 + P3) → A19 → W2-RH2 packet `b686475` running | A7, A16, A19 | W2-RH worker cee0a79e, re-review 920416f1; W2-RH2 worker a9b227cb-f954-4dd6-a22f-141b12302070 |
| W2-RD5 (nested Run checked before any sink change; fixed untranslated rejection on outer stderr) | `track2/w2-rd-run-core` / `track2-w2-rd`, packet `1677341`, fix `09815a5` + report `27efefb` — Terra re-review SHIPS, no finding → **W2-RD line closed** | A17 | worker 8327bca9-4952-455c-97b1-c0d8e2bc745b, re-review e5166e6d-a4ca-4dca-8469-f1573f04e2ad |
| W2-INT (merge RJ, RA, RE, RD now; RC after W2-RH ships; full session-close gate). Orchestrator choice: W2-RI (N1, N6) runs on top of the integration branch, because it touches files changed by RA (hooks / execution), RD (execution) and RE (prerequisites) | `track2/w2-integration` / `track2-w2-int` (workspace `wks_fe8ddc0b051044ab`), packet `W2-INT-packet.md` on `track2/w2-review` | — | see below |

Re-review prompt pattern: read-only Terra (`pi/openai/gpt-5.6-terra`) in the review
workspace `wks_2db81ecd876cb6c5` (`track2-w2-review`), "review ONLY `git diff <packet
commit>..<fix commit>`", explicit checks, output verdict line + JSON v1. A failed re-review
escalates to the human (one attempt per finding) with a fact-based explanation (the human
asked for detailed facts, in French, before deciding).

## Queued (W2)

- W2-RI: N1 (prerequisite / execution outcome records → discriminated shape like W1-RD),
  N6 (container equality ignores payload) — after W2-RD5 closes (execution files). N5 moved
  into W2-RD3/RD4.
- P2 for the next gate: RRA3-F1 (total-capacity test does not evidence the strengthened
  public contract → LLR on public preconditions + contract inventory check).
- Then: merge the W2 lines onto `track2/w2-integration` from `track2/w1-integration`
  (dry-run first; expect conflicts in `aclida-cli-commands-root_command.adb`,
  `aclida-cli-execution.adb`, `libs/cli/po/aclida_cli.pot`, `docs/requirements-migration-map.md`
  (regenerate with `gmake validate-reqs`), and the `Execute_Hooks_At_Point` signature change
  of W2-RA vs W2-RD call sites); full gate (5 backends, e2e both TERM, style/common suites,
  validate-reqs, trace-check, check-workflow); close W2 in `plan.md`; start W3.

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
  argument storage for full `Run` re-entrancy (A15); merging the two lexer pipelines (W1 T3).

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
