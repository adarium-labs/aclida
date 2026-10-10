# Remediation packet W2-RL3 — help IR fully private, test seams out of the shipped library, renderer leak (Q23 / A23)

Worker: codeur-pi, fresh context. Workspace `~/.paseo/worktrees/17iq30tk/track2-w2-rl`,
branch `track2/w2-rl-legacy-help`, on top of `4ac2109` (W2-RL2). ONE attempt: a gate still red
after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.
Requirements / docs may be edited (A8), each requirement change with a `meta.decision` citing
Track 2 A23. Signature changes on the help surface are pre-validated by the human (A23).

## CONTEXT

Section "## W2-RL2" of `workflow/track2-review-campaign/W2-RL-report.md` and
`git show track2/w2-review:workflow/track2-review-campaign/questions.md` (Q22 / A22,
Q23 / A23). Measured by the reviewer (public-API-only /tmp probe, `ulimit -s 8192`):
`Help.Section_Vector (Help.Max_Sections)` = 12,073,992 bytes (standard) / 30,983,176 (vss);
`Help_Section` = 754,624 / 1,936,448; handle = 64 bits. `Renderer.Render` on an unbuilt /
freed handle raises `Constraint_Error` (null dereference).

## SPEC (human A23: option A)

1. W2-RL-005: `Section_Vector`, its formal-vector instance and every other type whose objects
   are document-sized (any vector / array of `Help_Section`, the IR record) move to the PRIVATE
   part of `Aclida.CLI.Help` (or a private child); the public surface keeps the small handle,
   `Help_Section` (custom-renderer contract), and what applications need for custom renderers.
   Check every public spec of `Aclida.CLI.Help*`, `Root_Command` and `Command`: no public type
   whose single object exceeds ~1 MiB other than `Help_Section` / `Definition_List` (W2-RL-007,
   recorded, not changed). Report the largest remaining public help type per backend.
2. Test seams out of the shipped library: `Aclida.CLI.Help.Test_Seam` (W2-RL2) and
   `Aclida.CLI.Help.Builder.Test_Seam` (W2-RH2) move from `libs/cli/src` to the test project
   (`libs/cli/tests/src`), still as child units of the same parents (a child unit compiled in
   another project sees its parent's private part). Nothing in `libs/cli/src` refers to them;
   the library's shipped sources no longer contain them. The live-document counter: if it must
   stay in the library (allocation is only observable there), keep it in a private part and
   expose it only through the test-project seam. Same for any new counter below.
3. NEW (human, design exploration — validated by the orchestrator):
   `Render_Entries_With_Annotations` (`aclida-cli-help-renderer.adb` ~944-998) allocates
   `Merged_Ptr := new Definition_List (Max_Entries_Per_Section)` through a local access type
   and never frees it — a leak on every rendering of an entries section / group. Fix it so the
   list is released exactly once on every path (normal and exceptional), or avoid the heap
   object altogether if a by-reference local is not stack-heavy (it is document-group-sized —
   measure; do not put it on the stack if it exceeds ~1 MiB). Extend the live-object test
   pattern (`Live_Help_Documents`) to these merged lists: tests FIRST (red on `4ac2109`) — a
   normal render and a render whose custom section renderer raises leave no live merged list.
4. Renderer, one look (human note): the loops over `Section_Vectors.Element (Doc.IR.Sections, I)`
   (~1222, ~1254, ~1281) create a 754 KB (1.9 MB vss) `Help_Section` copy per iteration. Replace
   them with by-reference access (`Constant_Reference` / a renamed element / an indexing helper
   of the formal vector) where the formal-vector API allows it in this SPARK mode; if not
   possible, say why. Same review for any other per-element copy of a `Help_Section` or a
   `Definition_List` inside the help bodies (Builder, Layout, Renderer) — list what you changed.
5. Public probe (compile-time): an application-style probe under `libs/cli/tests/` (test or
   documented script run by the gate) proves that an application `with`-ing only the shipped
   library cannot name `Section_Vector` or the seams (expected compile error), and that build +
   render + free through the public handle API works at 8 MiB on every backend (the existing
   8 MiB probes keep passing).
6. `Renderer.Render` (and any other operation reading the IR through a handle) gets a
   precondition `Is_Built (Document)` (new public query on the handle);
   `Build_Help_Document`'s postcondition establishes it; `Free` makes it False. Test:
   precondition failure on an unbuilt and on a freed handle (Assertion_Error).
7. W2-RL-006: rewrite `docs/tech-specs/enum-value-descriptions.md` (~79, 278, 442, 532, 554) to
   name the Builder / Renderer pipeline, or put the superseded design in an explicitly
   labelled historical block; every remaining mention of a deleted API in `docs/` is locally
   and unambiguously historical (grep and list).
8. W2-RL-007: record in `docs/known-issues.md` (new KI entry) that the custom-renderer contract
   passes `Help_Section` and `Help.Layout` passes `Definition_List` by value (sizes per
   backend); by-reference is GNAT behavior, not a language guarantee; a help extension
   contract v2 design episode (tech-spec amendment + ADR, human gate) is scheduled after W2
   closes and before W3.

## GATE (tails into `workflow/track2-review-campaign/W2-RL-report.md`, section "## W2-RL3")

1. `cd libs/cli && alr build` and `alr build --release` — zero compiler messages; every example
   and every other library crate builds.
2. `libs/cli/tests/scripts/run-all-backends.sh` (all 5) — 0 failures.
3. `tools/run_e2e.sh --all-backends` under `TERM=dumb` — no golden change.
4. `gmake test`, `gmake validate-reqs`, `gmake trace-check`, `gmake check-workflow` — 0 errors
   (`implemented_by` / `--@covers` pointing at moved seam units fixed); `.pot --check`.
5. `tools/prove.sh cli` — no new unproved check vs `4ac2109`.

Format only the lines you change (never reformat whole files you only partially change). Commit
on `track2/w2-rl-legacy-help` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change production help output, the custom-renderer contract (`Help_Section` by value stays —
  W2-RL-007 is recorded only; the v2 contract is a later design episode), the overflow policy,
  group order, the capacity defaults, any stack size.
- Merge, rebase, push, touch `main`, `track2/w2-integration`, other branches,
  `config/*_config.*`, lockfiles, or anything outside the repository.
- `pragma Assume`, suppressed checks, `Warnings (Off)`, `Ada.Text_IO` in library code; weaken a
  test without explaining it.
