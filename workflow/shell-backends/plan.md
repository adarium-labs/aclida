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
- [x] implementation — worker-passed (bodies for the eight units; debug + release `libs/cli`
  builds clean under `-gnatwe`; `gmake test` 2892/2892 — cli 2194, docgen 311, style 182,
  reflow 87, common 90, aclida_terminal 28; 0 failed assertions / 0 unexpected errors;
  `run-all-backends.sh` all five green, 2194/2194 each + probes; e2e `--all-backends`
  141/141 under `TERM=dumb` and `TERM=xterm-256color`; `gmake format && git diff --exit-code`
  clean; `validate-reqs` 0 violations; `trace-check` / `trace-check-code` 52 file(s)
  0 error(s)/0 warning(s); `.pot` up to date.  Q1–Q3 resolved (A77/A81).  One disclosed
  private-part deviation: `aliased` on `Root_Command.Shell_Backends` (blueprint §6.7 needs
  `'Access`))
- [x] prove — worker-passed (`workflow/shell-backends/prove.md`; KI-039 flow set 300 = baseline, 0 new;
  targeted gnatprove exit 0; the named backend totals proved; registry `Find`/`Length` proved,
  `Element`/`Register` residuals justified with exact messages; `gmake trace-check-proof` green;
  build/test/all-five-backends/format green)
- [ ] validate — worker-passed: NO (see `workflow/shell-backends/validate.md`). 8/10 oracle steps green; 2 red:
  (1) `regen_pot.sh --check --no-build` exit 1 — `libs/cli/po/aclida_cli.pot` line reference stale
  (`aclida-cli-completion-shells-registry.adb:192` vs current `:201`, introduced by prove `9d1de8a`);
  (2) `gmake report` exit 2 — `coverage-test` fails compiling the unrelated, feature-untouched
  `libs/cli/tests/src/aclida_help_examples_tests.adb:102:11` under `-gnatwe` (`-gnatwj` obsolescent aggregate);
  diagnostic all-crates coverage 81.54 % stmt+mcdc (fully 21490/26355) vs integration baseline 81.45 % — no drop.
  Prove flow-set guard 300 unique errors = baseline. `.ai/.impl-lock` absent.
- [ ] review — todo
