# Review — help-extension-contract-v2

Reviewer: reviewer-pi (Terra), fresh context, read-only (agent ab5d62ad). Range `b1a3e88..HEAD`
(HEAD `714e830`).

VERDICT: SHIPS — 0 P0, 0 P1, 2 P2.

- F1 (P2) `docs/tech-specs/help-extension-contract-v2.md` ~227 and ~774: the tech spec still lists
  `Example_Vector` as public and as measured by the positive probe; since A8 it is private and
  examples are read through `Root_Command.Example_Count` / `Example_At` (`docs/features.md` is
  correct). Fix: amend §4.1 and §9.4.
- F2 (P2) `libs/cli/tests/src/aclida_help_facade_tests.adb` ~918
  `Test_Render_Section_Default_Options_Format` only checks that both outputs contain `--host`;
  it does not prove that `Render_Section` uses the DEFAULT options format rather than the root's
  configured one (llr_12_help.25). Fix: compare with the Options slice of the default rendering
  and assert it differs from the configured-root block, with a configuration whose output is
  observably different.

Checks passed: formatter-only e2ce275, no msgid change in dcc9985; facade queries via
Constant_Reference with Pre / refined Posts; `Renderer_Func` takes the limited handle in mode
`in` (no free / rebuild from a callback); `Generate_Help_Core` and `Build_Help_Document` release
on normal and exceptional paths; merged-list release; Layout exposes only String_Type
primitives, list operations in the private child; negative probes cover the private IR records,
`Example_Vector`, the private child, the test seam and the v1 renderer profile; no Assume /
suppression / proof-dodging Off; validate evidence consistent (five backends, both-TERM e2e,
byte-identical help_demo).

Process note: Serena navigation failed ("no project was active") — future agent prompts must
ask to activate the Serena project on the worktree path first.
