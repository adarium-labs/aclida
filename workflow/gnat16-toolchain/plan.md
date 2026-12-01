# gnat16-toolchain — move Aclida to GNAT 16.1.0 / GNATprove 16.1.0 / sparklib 16.1.0
Base: 8214bf34  Worktree: /home/heziode/workspaces/gnat16/aclida-next  Branche: build/gnat16-toolchain
Brief: workflow/gnat16-toolchain/brief.md (on main, untracked; copied here at T2).

Sandbox: /home/heziode/workspaces/gnat16/ holds the aclida worktree AND private sibling checkouts
(git worktrees of anystring, umwi, radix_literals, functional, vss_text at their pins; termicap on branch
build/gnat16-sparklib) so GNAT 16 objects never land in the shared ~/workspaces/<sibling> dirs used by the
frozen lots. Machine lock: `flock /tmp/aclida-heavy.lock` on every heavy job.

| # | Tâche | Agent / rôle | Statut | Refus | Preuve |
|---|-------|--------------|--------|-------|--------|
| T1 | Sandbox siblings + build bump (alire.toml pins, compiler floor, termicap sparklib 16, help-builder SPARKlib 16 API) ; build dev+release 0 msg, tests standard/uxstring/wide_wide_string | codeur Haiku fa5f83d8 | oracle-passed (own gate; closing gate in T4) | 0 | c5cfa430, fa141649; termicap 8516092. Builds RC 0 (0 Aclida msgs), tests 2980/2980 ×3 backends, e2e std 35 ok, spikes RC 0, solve gnat 16.1.0 via sparklib 16 (>=16) |
| T2 | termicap rebase onto its origin/main 1.0.1 + pin; tools/engine toolchain decision (ada_tracer, i18n_extract), CI ALIRE_TOOLCHAIN, toolchain.expected + check_toolchain, requirement floor, docs, CHANGELOG | Haiku 29b41da2, then Sonnet e48a5b14 (escalation) | SHIPS r3 | 2 | 4e39cf9e..16c93a0f + a23015e3 c870f230 2e0fd824; termicap daafc44 a5401a2 |
| T5 | User_Code.World option A + B-CB-1 doc + baselines regenerated | Haiku ed5d9493 | SHIPS r2 | 1 | a30b70d8, 20bfc366, ea4dc8fe |
| T3 | Re-prove every crate with GNATprove 16 (-k), rebuild .proof-cache, normalised old/new diff, baseline candidates (NOT committed) | Haiku d1c754ea | SHIPS r2; blocked on QUESTION (User_Code.World flow) | 1 | 47eb41c8, 8f32528f (sparklib gpr), 2030fd2d (candidates); prove RC 0 1324 s; prove-diff/flow RC 1 on 1 NEW |
| T4/T6 | Closing gate, local (A3), closing step list of tools/remote_gate.sh | runner Haiku 685188a3 | done | 0 | 06dec70d: 10 steps RC 0; coverage RC 2 = pre-existing main red (lot 3 files, fixed by frozen lot 3b T0); pre-review RC 2 = TESTS documented exceptions |
| R | Terra reviews: T1+T2 r1 e0dd2b42 DNS, r2 7842ed53 DNS, r3 59a1ce9a SHIPS; T3 r1 de00fe45 DNS, r2 487b8e79 SHIPS | Terra | done | — | |

## Orchestrator decisions on T1 questions (2026-12-01)
- Zero-messages rule = Aclida's own sources (CLAUDE.md: every library .gpr under libs/). Messages printed while
  Alire builds third-party/sibling dependencies (simple_components strings_edit-*, anystring
  anystrings_simple_case.adb:180/262 line length) are not this lot's; reported to the parent, not fixed here.
- `gmake pre-review` TESTS FAIL on fa141649 is an orchestrator-documented exception: the help-builder change is an
  API adaptation (SPARKlib 16 `Reference (V, I)` instead of `Reference (V'Access, I)`), no behaviour change; the
  existing help tests (2980/2980 on 3 backends) exercise these paths. The tool has no TESTS waiver (known follow-up
  in workflow/session-study/parent-handoff.md). Same handling as the anystring pin-bump lot.
- termicap: the shared checkout's main = origin/main = edef90f (termicap 1.0.1, 31 commits after the 2883ec6 pin,
  some fixing the same GNAT 16 warnings). The sparklib-16 commit is rebased onto edef90f so it can land on
  termicap main; the aclida pin moves 2883ec6 → that commit (push of termicap needs the parent's OK).
- Sandbox caveat: Alire regenerates sibling config/* files inside the sandbox worktrees (umwi, vss_text); sandbox only.
- 2026-12-01 (T5): `gmake pre-review` TESTS FAIL on libs/cli/src/aclida-cli-user_code.{ads,adb} is a second
  orchestrator-documented exception: the human-approved contract change (questions.md A1) adds only aspects and an
  empty SPARK_Mode Off body; there is no executable behaviour to test, and a test written only for the gate would be
  masking. MASKING on that body and on tools/proof_baseline/* is waived with the documented PRE_REVIEW_ALLOW=MASKING
  (A1, A2).
