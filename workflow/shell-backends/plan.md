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
- [x] llr — oracle-passed — human LLR gate 2026-10-12 (A63) approved, .40 reworded
- [x] plan — worker-passed (`workflow/shell-backends/implementation.md`); orchestrator re-runs
  `gmake check-workflow` + the file-present oracle next
- [x] ads — worker-passed (specs for `Backend`/`Registry`/`Builtins` + the five changed units;
  `-gnatc` clean on all eight, `gmake trace-check-code` 52 file(s), 0 error(s), 0 warning(s);
  one recorded deviation: `Shell_Name_Array` stays in `Shells` because the parent cannot
  `with` its own child — human interface checkpoint next)
- [x] ads (A68 follow-up, approved API A67) — worker-passed: `Arguments.Rejection_Message`
  added for non-raising selector rejection; `-gnatc` clean, `gmake trace-check-code`
  52 file(s), 0 error(s), 0 warning(s); new primitive awaits the interface checkpoint
- [x] test-generation — worker-passed (new `aclida_shell_backend_tests` suite: toy backend
  exercising registration/collision/pre-Run/listing/selector/IR/install/detection + built-in
  byte-identity; `.34` install/detect/selector routines migrated to `Registry.Create_Selector`
  and the registry-driven detection core; `-gnatc` clean on the three touched units,
  `gmake trace-check` 52 file(s) 0 error(s)/0 warning(s); runtime red expected until
  implementation)
- [x] example — worker-passed (`libs/cli/examples/custom_shell/`: a toy Nushell-like
  `Nu_Backend` registered before `Run`, its `Result_Type` checked; bbt golden
  `tests/custom_shell.md` for the listing, script, alias, invalid-value and
  `--install` scenarios; `-gnatc` clean on the two sources with zero compiler
  messages; registered in `aclida_cli_examples.gpr` and the examples README; the
  two usability findings below are recorded in notes.md)
- [ ] implementation — todo
- [ ] prove — todo
- [ ] validate — todo
- [ ] review — todo
