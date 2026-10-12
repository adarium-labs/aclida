# Feature: shell-backends — application-registered completion shell backends (Track 2 A39; llr_20_shell.32)

Branch `track2/shell-backends` from `track2/w2-integration` `0a66e1f` (W3 + R2 + ENV-FIX
integrated, full gate green). All tasks run in this worktree
(`~/.paseo/worktrees/17iq30tk/track2-shell-backends`, workspace `wks_ab7a2c1a75a46da2`).

- [x] architecture — oracle-passed (`893638b`; tech spec + ADR-0038 + arc42; orchestrator re-run:
  spec present, `gmake build` exit 0) — human design gate 2026-10-12 (A59): six decisions,
  ADR-0038 and the nine ★ recommendations (Q1 built-ins permanent, Q2 fail-fast collisions in
  one case-insensitive namespace, Q3 backend-supplied install path / Is_Install_Supported, Q4
  built-ins keep detection order then registration order, Q5 IR acceptedValues from the
  registry, Q6 llr_20_shell.32 back to approved, Q7 byte-identity incl. listing / detection, Q8
  registry-aware Abstract_Argument selector, Q9 registration before the first Run only) APPROVED
- [x] llr — worker-passed (`7be1ef7`; llr_20_shell.32 split + llr_20_shell.39-49, llr_20_shell.34
  registry-driven; `gmake validate-reqs` 0 errors + the one pre-existing W-RS3 on llr_1_cmd.17;
  trace-check lists .32 and .39-.49 uncovered/dangling until test-generation/ads) — human LLR
  gate next
- [ ] plan — todo
- [ ] ads — todo
- [ ] test-generation — todo
- [ ] example — todo
- [ ] implementation — todo
- [ ] prove — todo
- [ ] validate — todo
- [ ] review — todo
