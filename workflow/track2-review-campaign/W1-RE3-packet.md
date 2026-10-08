# Remediation packet W1-RE3 — atomic hyperlink cache + no public test seam (human GO, A4 "Q5: yes")

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w1-re`, branch `track2/w1-re-hyperlinks`,
on top of `8f65f7a` (W1-RE2). ONE attempt: a gate still red after 3 local
fix tries = STOP and report.

Ada conventions (gitignored, NOT in this worktree — read them from the main
checkout, read-only): `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`
and `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

The XTVERSION confirmation runs at most once per stream per run even under
concurrent first callers, and production code cannot inject capabilities,
inject a query, or reset the cache.

## CONTEXT

Read `workflow/track2-review-campaign/W1-RE-report.md` § W1-RE2. Findings
(`git show track2/w1-review:workflow/track2-review-campaign/questions.md`, Q5):
- RRE2-F1: `Hyperlink_Cache.Get_Cached` (`libs/style/src/aclida-style.adb`
  ~1063) and `Set_Cached` (~1068) are separate protected calls with the
  query (`Refined_Hyperlinks (..., Query)`, ~1088) between them.
- RRE2-F2: the public spec (`libs/style/src/aclida-style.ads` ~677-711)
  declares `type XTVERSION_Query is access function ...`,
  `type Capabilities_Provider is access function ...`, the injectable
  parameters of `Hyperlink_Capabilities`, and `procedure Refresh_Hyperlink_Cache`.

## SPEC (human GO on the orchestrator's recommendation)

1. Public API (`aclida-style.ads`) keeps exactly:
   - `function Hyperlink_Capabilities (Stream : Termicap.TTY.Stream_Kind := Termicap.TTY.Stdout) return Termicap.Capabilities.Terminal_Capabilities`
     (production: passive `Get`, the TTY + `Likely_Supported` test, the
     bounded query, `Refine_With_XTVERSION`, cache);
   - `function Refine_For_Destination (Passive : Termicap.Capabilities.Terminal_Capabilities; Is_TTY : Boolean; XTV : Termicap.XTVERSION.XTVERSION_Result) return Termicap.Capabilities.Terminal_Capabilities`
     — side-effect free (no I/O, no cache), the whole decision, used by
     `Hyperlink_Capabilities` and by the tests;
   - a pure predicate telling whether a query is warranted
     (`Needs_Confirmation (Passive, Is_TTY) return Boolean`) if it helps the
     tests — side-effect free.
   `XTVERSION_Query`, `Capabilities_Provider`, the injectable parameters and
   `Refresh_Hyperlink_Cache` leave the public spec (body-local, or deleted).
2. Cache protocol in the body — one protected object, no potentially blocking
   operation inside it:
   - `procedure Reserve (Stream; Owner : out Boolean; Ready : out Boolean; Caps : out Terminal_Capabilities)`
     — atomically: if the slot is ready, return its value (`Ready => True`);
     else if nobody owns it, mark it "in progress" and make the caller the
     owner; else the caller is neither (must wait);
   - `entry Wait (Stream_Kind) (Caps : out Terminal_Capabilities)` — entry
     family, barrier "slot ready";
   - `procedure Publish (Stream; Caps)` — store, mark ready, release waiters.
   The owner runs the passive `Get` + query OUTSIDE the protected object, then
   `Publish`es. The query result for a stream is computed exactly once per
   process.
3. Tests (no real terminal): `Refine_For_Destination` / `Needs_Confirmation`
   cover promote (known-good XTVERSION → Supported → OSC 8 through
   `Has_Detected_Hyperlinks`), timeout / parse error (stays plain), non-TTY
   (no query warranted, plain), Unsupported / Unknown passive (no query, plain).
   Replace the W1-RE2 tests that used the removed hooks; each rewritten test
   keeps its intent (list them). The once-per-run guarantee is argued in the
   report from the protocol (it is reviewed, not unit-tested).
4. Requirements: if `llr_27_style_hyperlink` mentions the injectable seam or
   the cache reset, amend through `engine/workflow/tasks/llr.md`; otherwise no
   change.

## GATE (paste the tail of each into the report)

1. `cd libs/style && alr build`, `cd libs/cli && alr build` — zero compiler messages.
2. `libs/style` tests and `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=xterm-256color tools/run_e2e.sh` AND `TERM=dumb tools/run_e2e.sh` — both 0 FAIL.
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w1-re-hyperlinks` (`fix(style): atomic hyperlink cache, no public test seam`,
no Co-Authored-By). Append "## W1-RE3" to `W1-RE-report.md`: the final
public API, the protocol (with the once-per-run argument), rewritten tests,
gate tails.

## DO NOT

- Modify `../termicap`; call `Get_Full` / `Detect_Full`; query inside a
  protected action; query on a non-TTY; raise the 100 ms timeout.
- Merge, rebase, push, touch `main`, `requirements/conops.md`,
  `config/*_config.*`, lockfiles.
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  masking exception handlers, `Ada.Text_IO`.
- Delete or weaken a test's intent (rewrites onto the pure function are
  expected and must be listed).
