# Remediation packet W2-RH — help rendering P2 batch + overflow policy boundary tests (A7 / Q16 / A16)

Worker: codeur-pi, fresh context. Workspace `~/.paseo/worktrees/17iq30tk/track2-w2-rc`,
branch `track2/w2-rc-help`, on top of `74bda9f` (W2-RC3, accepted by A16). ONE attempt: a
gate still red after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.
Requirements / ADR may be edited (A8), each change with a `meta.decision` citing the Track 2
decision (A7 for T1/T2/N4/T7/N2, A16 for the overflow tests).

## GOAL

Terminal help renders wide / combining Unicode labels aligned and never drops the value
placeholder of a short-only option; the help code and docs say what the code does (group
order, legacy surface, `Build_Help_Document` precondition); the overflow-group policy
accepted in A16 is pinned by boundary tests.

## CONTEXT

`workflow/track2-review-campaign/W2-triage.md` (T1, T2, T7, N2, N4 and the A7 rulings) and
`git show track2/w2-review:workflow/track2-review-campaign/questions.md` (A7, Q16, A16).
Reviewer files: `W2-review-sol.json` (F8 = T1, F9 = T2), `W2-review-opus.json`
(F13 = T7, F20 = N2, F22 = N4).

## SPEC

1. T1 (sol:F8): detailed allowed-value descriptions measure and pad labels with
   `Visible_Width`, not `Length`, in every detailed allowed-values renderer
   (`help-renderer.adb` ~450-470, `help-layout.adb` ~226, ~244; llr_12_help.15). Test: a
   wide (CJK) label and a combining-mark label line up with an ASCII label.
2. T2 (sol:F9): a short-only value-taking option keeps its `<META>` placeholder in terminal
   help, including its variadic / repeatable suffix when applicable (`help-builder.adb`
   ~250-252). Tests: short-only single value, short-only repeatable / variadic.
3. N4 (opus:F22): the IR / help contract says the uncategorised help group is last;
   `Sort_Groups` puts it first (clap-like). Find the owning requirement(s), docs and
   comments (`help.ads`, IR LLR, docgen) and make text and code agree. Default: keep the
   code order (first) and correct the text; change the code only if a requirement plus a
   golden / test already pins "last" — justify in the report.
4. T7 (opus:F13, A7 "MAKE REAL"): the legacy help surface (`Help_Format`, `Help_Template`,
   `Help_Config`, registry `Generate_Help`, `Help.Formatters`) stays; correct its false
   header (it claims stub bodies raising `Program_Error` while `help.adb` ~316-563 is live)
   and document it as the legacy renderer (no production user; deletion is a post-release
   decision). No behavior change.
5. N2 (opus:F20): `Build_Help_Document` comment claims a `Pre` on `Command_Id` that is not
   declared and `Root_Cmd` may be null: either declare the contract the comment promises
   (`Root_Cmd /= null and then` registered command — check every caller can satisfy it,
   AoRTE: callers prove) or correct the comment; justify.
6. A16 boundary tests (overflow policy, `help-builder.adb` ~235-264): with
   `Max_Groups_Per_Section` = 1 and = 2, an application category titled "Other options"
   (literal) and one translated to the overflow title, arriving AFTER the overflow group
   exists, route into the overflow group (the accepted policy: once no slot is left, every
   new category overflows, whatever its name); and arriving BEFORE (capacity available) it
   is a normal category, distinct from the overflow group. Tests only — no policy change.

Tests FIRST for T1 and T2 (fail on `74bda9f`, then pass). The A16 tests pin current
behavior (green on `74bda9f`; say so).

## GATE (tails into `workflow/track2-review-campaign/W2-RC-report.md`, section "## W2-RH")

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` (string handling
   touched by T1).
4. `TERM=dumb tools/run_e2e.sh` (update e2e goldens only if T2 / N4 legitimately change
   output — list each).
5. Docgen suite if N4 touches docgen; `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-rc-help` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change the overflow policy, the `Is_Overflow` identity, hooks, validation, execution / Run.
- Delete the legacy help surface.
- Merge, rebase, push, touch `main`, `config/*_config.*`, lockfiles, or anything outside the
  repository (toolchains, `~/.local/share/alire`).
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`, `Ada.Text_IO`.
  Weaken a test without explaining it.
