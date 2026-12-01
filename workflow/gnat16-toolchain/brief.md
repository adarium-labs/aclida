# Lot `gnat16-toolchain` — move Aclida to GNAT 16.1.0 / GNATprove 16.1.0 / sparklib 16.1.0

Parent: the session that wrote this brief (human decision 2026-12-01). Lot orchestrator: one Opus agent,
skill `orchestration-discipline`. Stop at "ready to merge" and report to the parent; the parent merges and pushes.

## Why
Human decisions 2026-12-01:
1. Switch the toolchain to GNAT 16 now (accepted risk: GNATprove 16.1.0 on Alire is "built from an intermediate
   commit of SPARK Pro").
2. Aclida drops the 5 anystrings backends for a single UTF-8 string type before 1.0.0 (separate lot
   `utf8-string-type`, which needs GNAT 16 for AdaCore SPARKlib's new `SPARK.Strings.Unicode.UTF_8`).
This lot goes BEFORE every other code lot. Lot 3b (shortcuts KI-049/KI-050) and the anystring pin-bump lot are
frozen (see workflow/session-study/parent-handoff.md).

## Facts from the feasibility check (2026-12-01, Linux x86_64, isolated, logs in /tmp/gnat16-check/)
- Alire has gnat_native 16.1.0 (x86_64-linux, alire-project/GNAT-FSF-builds tag gnat-16.1.0-1), gnatprove 16.1.0
  (tag gnatprove-16.1.0-1; Why3 1.8.2+git, alt-ergo 2.6.1, cvc5 1.3.2, z3 4.15.4), sparklib 16.1.0 (commit 6d13c71).
  These three are already deployed in the default cache ~/.local/share/alire (default toolchain still 15.2.1).
- Aclida built with 0 new warnings under -gnatwe after exactly three changes:
  a. `gnatprove ^15.1.0` / `sparklib ^15.1.0` → `^16.1.0` in 10 alire.toml of the aclida crates;
  b. same bump in sibling `../termicap` (else `file "spark.ads" not found`) — sibling change: human OK given for this
     lot (fix-own-sibling-libs rule: own worktree/branch in termicap, pin bump in aclida; push needs parent OK);
  c. SPARKlib 16 API change in libs/cli/src/aclida-cli-help-builder.adb: `Vectors.Reference (V'Access, I)` →
     `Reference (V, I)`, 9 call sites.
- libs/cli/tests standard: 2980/2980 pass. `tools/prove.sh common -- -k`: 26 unproved = baseline 26, but messages
  gained suffixes (`[provers reached step limit …]`), so prove_diff shows 26 NEW / 26 FIXED (text only).
  `spark_report: error when processing file ./vss-*.spark` noise seen.
- vss_text @7dd4c48 and anystring compile on 16.1.0. Only `standard` backend was tested.
- The user's Mac already used gnat_native 16.1.0 (Oct 2026; KI-001 aarch64 ICE workaround in aclida_cli.gpr).

## Scope (everything that names the toolchain)
- All alire.toml under libs/, tools/, engine/ (grep `gnat`, `gnatprove`, `sparklib`); `engine/ada_tracer` pins
  `gnat = "=15.1.2"` and libadalang < 26 may not build on 16: decide (study) whether tools keep their own toolchain
  or move; report the choice.
- CI: `.github/workflows/ci.yml` `ALIRE_TOOLCHAIN` (gnat_native=15.1.2 gprbuild); `tools/toolchain.expected`
  (libs_min_gnat_major=15, i18n_extract pin 15.2.1); any doc naming the toolchain (CLAUDE.md, AGENTS.md,
  CONTRIBUTING.md, README, docs/toolchain/).
- 46 untracked alire.lock files: re-solve (`alr -n update`) — coordinate with the queued "reproducible deps" lot
  (do not version lockfiles here unless trivially coherent; report).
- Remote gate hosts (memory remote-agent-hosts.md; tools/remote_gate.sh): tower pc-amd-wsl and VPS paseo-agents select
  GNAT 15.2.1 through Alire. Changing host toolchain config is a machine change: prepare the exact commands, ask the
  parent before running them.
- Proof: re-prove every crate (common, style, cli, …) with GNATprove 16, rebuild .proof-cache, produce the new
  baseline candidates in tools/proof_baseline/ — baseline changes are HUMAN decisions: report old/new counts per
  crate and a normalised diff (strip the new message suffixes) before committing them.
- Coverage ratchet (tools/coverage_baseline.json) must stay green.
- Until lot `utf8-string-type` lands, all 5 string backends still exist: the closing gate is the full line, all
  backends (run-all-backends.sh, run_e2e.sh --all-backends), via `tools/remote_gate.sh <user@host> <branch> closing`.

## Roles
Coders: Claude Haiku 5.5 (profile `codeur`). Reviewer: Codex GPT-5.6 Terra (profile `reviewer`), fresh each round.
Escalation ladder per memory subagents-via-paseo.md. Runners: Haiku, foreground, machine lock.

## Exit
Branch rebased on main, closing gate green on GNAT 16 (RC table + commit hash), Terra SHIPS, baseline proposal
reported, CHANGELOG/docs updated, notes in workflow/gnat16-toolchain/{plan,notes}.md. Then report to the parent.
