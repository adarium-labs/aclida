# Remediation packet W1-RE2 — active hyperlink detection in the CLI (human GO, A3 "RE-Q1: do B")

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w1-re`, branch `track2/w1-re-hyperlinks`,
on top of `4137dd5` (W1-RE, re-review SHIPS). ONE attempt: a gate still red
after 3 local fix tries = STOP and report.

Ada conventions (gitignored, NOT in this worktree — read them from the main
checkout, read-only): `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`
and `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

Hyperlinks come back in real terminals that actually support them, decided
by ACTIVE detection (CONOPS §5.1 "detected capabilities"), at a bounded cost:
one XTVERSION query (100 ms timeout) per run, only on a TTY, only when the
passive result is `Likely_Supported`.

## CONTEXT

- Read `workflow/track2-review-campaign/W1-RE-report.md` (what W1-RE did:
  single gate `Has_Detected_Hyperlinks` — TTY_Stdout and `Support = Supported`).
- Today no `libs/*/src` path calls active detection, so `Supported` never
  occurs and OSC 8 never appears (re-review RRE-N1). Callers obtain
  capabilities with `Termicap.Capabilities.Get` (e.g.
  `libs/cli/src/aclida-cli-help-formatters.adb` ~53-64, `aclida-cli-errors.adb`
  ~61, ~251).
- Orchestrator ruling (A3, reportable): do NOT call `Get_Full` / `Detect_Full`
  (all Tier 4 probes, worst case ~6 s). Use the targeted Termicap API (read
  it, never modify `../termicap`):
  `Termicap.XTVERSION.IO.Query_And_Identify (Timeout_Ms : Natural := 100) return XTVERSION_Result`
  (`../termicap/src/termicap-xtversion-io.ads` ~98) and
  `Termicap.Hyperlinks.Refine_With_XTVERSION (Passive : Hyperlinks_Result; XTV : XTVERSION_Result) return Hyperlinks_Result`
  (`../termicap/src/termicap-hyperlinks.ads` ~273; promotes to `Supported`
  on a known-good terminal/version, demotes otherwise, FUNC-HYP-009/010/012).

## SPEC

1. One Aclida function (in `Aclida.Style` or the terminal crate the CLI
   already uses — pick the lowest layer that has Termicap; justify) that
   returns the hyperlink-refined capabilities for a stream:
   passive `Termicap.Capabilities.Get (Stream)`; if the stream is a TTY AND
   `Hyperlinks.Support = Likely_Supported` → `Query_And_Identify (100)` and
   `Refine_With_XTVERSION`; result cached for the process (one query per run
   per stream, protected or library-level state as the crate's conventions
   allow); a non-TTY or any other passive state → no query.
2. Every production call site that decides hyperlink output (help
   formatters, errors/diagnostics rendering, any other `Capabilities.Get`
   feeding `Aclida.Style.Hyperlink` — grep) uses that function for the stream
   it writes to (stderr for diagnostics, stdout for help). `Has_Detected_Hyperlinks`
   stays the single emission gate.
3. Requirement (follow `engine/workflow/tasks/llr.md`): amend the hyperlink
   LLR(s) W1-RE touched (`llr_27_style_hyperlink.3`) or add one statement:
   the framework actively confirms a passively likely hyperlink capability
   with one bounded XTVERSION query per run on a TTY destination before
   emitting OSC 8. `meta.decision` citing CONOPS §5.1 and Track 2 A3.
4. RRE-N2: fix the stale comment in
   `libs/style/examples/hyperlink_fallback/alire.toml` line 6 ("OSC 8
   emission when Supported / Likely_Supported") to the current policy.
5. Tests FIRST: the decision logic with injected inputs (passive result +
   TTY flag + a synthetic `XTVERSION_Result`: Success for a known-good
   terminal → `Supported` → OSC 8; Timeout → stays `Likely_Supported` → plain;
   non-TTY → no query, plain; `Unsupported` passive → no query, plain). Make
   the query injectable (a parameter or a test seam) so tests never touch a
   real terminal. Assert the query runs at most once per stream per run.

## GATE (paste the tail of each into the report)

1. `cd libs/style && alr build`, `cd libs/cli && alr build` — zero compiler messages.
2. `libs/style` tests and `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=xterm-256color tools/run_e2e.sh` AND `TERM=dumb tools/run_e2e.sh` — both 0 FAIL
   (the harness captures stdout → non-TTY → no query, plain labels).
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.
6. Manual note in the report: run one example's `--help` on this machine's
   real terminal if available and state whether OSC 8 appeared and the
   observed latency; if no TTY is available to you, say so.

Commit on `track2/w1-re-hyperlinks` (`feat(style): ...` / `fix(...)`, no
Co-Authored-By). Append "## W1-RE2" to `W1-RE-report.md`: layer chosen and
why, the cache, call sites switched, requirement ids, the worst-case latency
added per run, gate tails.

## DO NOT

- Modify `../termicap`; call `Get_Full` / `Detect_Full`; query on a non-TTY or
  more than once per stream per run; raise the timeout above 100 ms.
- Merge, rebase, push, touch `main`, `requirements/conops.md`,
  `config/*_config.*`, lockfiles.
- Edit e2e expectations to pass; `pragma Assume`, `Annotate ... Assume`,
  suppressed checks, `Warnings (Off)`, masking exception handlers,
  `Ada.Text_IO` (outside the ADR-0019 allowlist).
- Delete, skip or weaken a test.
