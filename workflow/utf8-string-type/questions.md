# utf8-string-type — questions and answers (append-only)

Format (`workflow/README.md`): one `## Q<n>` block per question, answered by an `A<n>` line. Answers are recorded
verbatim as relayed by the parent orchestrator. The short decision text after each answer is the stable
`meta.decision` text that requirement yaml cites. Question numbers follow ADR-0045 § Decisions recorded 2026-12-01:
Q1–Q5 are the ADR questions, Q6–Q8 the requirement, plan and forum questions, Q9 the gate on the ADR and the plan.

## Q1 — 2026-12-01 — How should Aclida get SPARKlib's new UTF-8 package before AdaCore releases it?

A1 — 2026-12-01 — human (relayed by parent): Q1 = (a) private, renamed, minimal vendored copy of SPARKlib UTF_8 at a pinned commit, patch traced.

Decision text: `utf8-string-type A1 2026-12-01: private, renamed, minimal vendored copy of SPARKlib UTF_8 at a pinned commit, patch traced`

## Q2 — 2026-12-01 — Should the proved Unicode helpers of anystrings be copied into Aclida, stay a dependency, or move to a shared crate?

A2 — 2026-12-01 — human (relayed by parent): Q2 = (a) copy anystrings' Unicode helpers into libs/common, BUT update the Unicode tables to the latest released Unicode version (human believes there was a recent release; verify the current version on unicode.org — do not assume 15.1), and keep it consistent with umwi (sibling ../umwi, display width / graphemes), which must also be on that same Unicode version. Add to the plan: check umwi's Unicode version; if behind, a umwi update task (sibling lib: own worktree/branch in ../umwi, pin bump in Aclida; human OK given for the update itself, push still needs parent OK). Size it.

Decision text: `utf8-string-type A2 2026-12-01: anystrings Unicode helpers copied into libs/common with tables at the latest released Unicode version (18.0.0), the same version as umwi`

## Q3 — 2026-12-01 — On Windows, what should the raw-bytes getter return, given that the native argument is UTF-16?

A3 — 2026-12-01 — human (relayed by parent): Q3 = (b) lossless Windows ingress from 1.0: bind GetCommandLineW (+ environment via GetEnvironmentStringsW/_wgetenv equivalent), WTF-8 for raw octets (or a Windows-only UTF-16 accessor — pick in the ADR with framework survey), and the return path for UTF-16 Windows calls. Size it in the plan (3–5 d estimate) and plan the Windows CI runner — mind the GitHub Actions quota (private repo, 2,000 min/month, $0 budget, Windows minutes count 2×): propose the cheapest scheme (e.g. Windows job only on main/weekly/dispatch, or a local Windows VM/WSL-less runner) as a question if it needs a human choice.

Decision text: `utf8-string-type A3 2026-12-01: lossless Windows ingress from 1.0 (GetCommandLineW, wide environment), raw octets in WTF-8, UTF-16 return path for wide Windows calls`

## Q4 — 2026-12-01 — What interop with VSS, UXStrings and anystrings ships with 1.0.0?

A4 — 2026-12-01 — human (relayed by parent): Q4 = (a) how-to guide page with verified conversion examples; adapters later on demand.

Decision text: `utf8-string-type A4 2026-12-01: interop through a how-to guide page with verified conversion examples; adapters later on demand`

## Q5 — 2026-12-01 — Does 1.0.0 also guarantee recovery of the raw octets of environment-variable values, not only of argv?

A5 — 2026-12-01 — human (relayed by parent): Q5 = (a) raw octets for argv AND environment-sourced values; Aclida reads HOME/XDG_* raw.

Decision text: `utf8-string-type A5 2026-12-01: raw octets for argv and environment-sourced values; Aclida reads HOME and XDG_* raw`

(Q-R2 of `requirements-changes.md` is the same question; A5 answers it.)

## Q6 — 2026-12-01 — Do you accept the CONOPS changes of § 2 (wording of 5.2 and 7.2, new leaf 3.5)? (requirements-changes.md Q-R1)

A6 — 2026-12-01 — human (relayed by parent): Q-R1 = (a) apply CONOPS changes as proposed (leaf 3.5 under Values; backend clauses removed from 5.2/7.2); wording follows Q3=(b) (no Windows exception needed) and Q5=(a).

Decision text: `utf8-string-type A6 2026-12-01: CONOPS leaf 3.5 added under Values; backend clauses removed from 5.2 and 7.2`

## Q7 — 2026-12-01 — Should the frozen shortcut lot 3b resume now, or wait for the string migration? (migration-plan.md Q-M2)

A7 — 2026-12-01 — human (relayed by parent): Q-M2 = (b) lot 3b stays frozen, rebased after U7, merged before KI-051 K3.

Decision text: `utf8-string-type A7 2026-12-01: lot 3b stays frozen, rebased after U7, merged before KI-051 K3`

## Q8 — 2026-12-01 — Should the reply go out now, after the prototype, or in two parts? (forum-draft.md Q-F1)

A8 — 2026-12-01 — human (relayed by parent): Q-F1 = (c) two forum messages; the parent drafts them with the human — do NOTHING more on forum-draft.md.

Decision text: `utf8-string-type A8 2026-12-01: two forum messages, drafted by the parent with the human`

## Q9 — 2026-12-01 — Human gate on ADR-0045 and the migration plan

A9 — 2026-12-01 — human (relayed by parent): ADR-0045 + migration plan: accepted in principle (the human answered every question on that basis). Keep ADR status Proposed (the orchestrator flips it to Accepted after the delta review SHIPS — do not do it yourself).

Decision text: `utf8-string-type A9 2026-12-01: ADR-0045 and the migration plan accepted in principle`

## Q-W1 — 2026-12-01 — Which runner and which trigger should the new Windows CI job use? (migration-plan.md)

A-W1 — 2026-12-01 — orchestrator (planning decision; Astra second opinion):
- Runner: GitHub-hosted `windows-latest` x64.
- Triggers: every pull request targeting main + every push to main (no path filter: shared strings, build files and pins can break Windows ingress indirectly), plus weekly schedule (runner-image drift) and manual dispatch.
- The Windows check is required before U3w merges and stays required afterwards.
- Job content: build libs/common and libs/cli on Windows (gnat_native 16.1.0 + gnatprove 16.1.0 have Windows x86-64 Alire manifests, installation and duration unmeasured); a child launched through CreateProcessW with a UTF-16 command line and environment block covering empty arguments, quotes, backslashes, non-BMP characters and lone surrogates; assert the exact WTF-8 octets and the UTF-16 code units returned through a wide Windows call. The pure splitter proof stays on Linux. Wine on Linux hosts optional for local feedback only; self-hosted Windows runner rejected (public repo + fork PRs, no host, maintenance).
- Reopen as a human choice only if the repo goes private and the allowance (GitHub Free org: $12/month compute ≈ 1,200 standard Windows minutes at $0.010/min; https://docs.github.com/en/billing/reference/actions-runner-pricing) forces a trade between spending and pre-merge coverage.

Advisor's view: `workflow/utf8-string-type/second-opinion-astra-ci.md`.

Decision text: `utf8-string-type A-W1 2026-12-01: Windows CI on GitHub-hosted windows-latest, every PR to main and push to main plus weekly and dispatch, required check from U3w on`

## Q-UR1 — 2026-12-01 — How should the new CONOPS leaf 3.5 pass `gmake validate-reqs` while its requirements are not implemented yet? (U-R)

Project Aclida, lot utf8-string-type, sub-lot U-R (requirements text only, no Ada). U-R applies `requirements-changes.md` § 2–§ 4: it adds CONOPS leaf 3.5 (text crosses the interface as UTF-8; an ill-formed command-line or environment value reaches the handler as U+FFFD text plus the native octets) and three new HLR statements below it, whose LLRs describe code that U0/U3/U3w will write.

Current behaviour: I put the three new HLRs in the backlog containers `requirements/backlog/hlr/hlr_2_cli_parsing_backlog.yaml` (.1), `hlr_6_cli_env_config_backlog.yaml` (.1) and `hlr_13_nfr_backlog.yaml` (.5), with `status: approved`, as `requirements/README.md` § Backlog prescribes for a requirement with nothing to trace to. Schema and EARS checks pass (0 errors). `gmake validate-reqs` then fails with exactly one error: `requirements/conops.md:130: [ERROR E-TRACE-UNCOVERED] CONOPS node '3.5' is covered by no HLR and no waiver`. README says the remedy is a waiver in `requirements/trace_waivers.yaml` with the reason `backlog: <statement ids>`. A waiver is a reviewed decision that needs a human sign-off (header of `trace_waivers.yaml`, AGENTS.md human-only list). The sandbox also denied me writing that waiver, so I did not add it.

Already decided, not reopened: D1–D4, A1–A9 and A-W1; the CONOPS wording of leaf 3.5 (A6); ADR-0045 accepted.

Options:
- (a) Human adds the waiver for leaf 3.5 to `trace_waivers.yaml` (proposed text: `backlog: realized only by hlr_2_cli_parsing_backlog.1, hlr_6_cli_env_config_backlog.1 and hlr_13_nfr_backlog.5 (leaf added by human decision 2026-12-01, utf8-string-type A6), whose LLRs are approved and land with sub-lots U0, U3 and U3w; removed when the umbrellas move to the traced containers`) and re-signs. Same pattern as leaves 1.4 and 7.3. Cheap, reversible; the waiver is deleted when U3 moves the statements. Recommended.
- (b) Authorize me to put the new HLR and LLRs in the traced containers (`hlr_2_cli_parsing.yaml`, `llr_8_parse.yaml`, …, ids as in § 3.2/§ 4.5) with `status: approved`. Then `trace-check` fails on missing code/test links until U3 lands, so the closing gate stays red for the whole migration. Not recommended.

Without an answer: U-R stays blocked at gate 1. I commit what is done (CONOPS, HLR) and stop before the LLR edits (§ 4) and the road plan, since the gate result would not change.

A-UR1 — 2026-12-01 — orchestrator: option (a); the agent writes the leaf 3.5 waiver in trace_waivers.yaml (pattern of leaves 1.4/7.3), the human signs it off with the CONOPS re-sign (gmake signoff is human-only).
