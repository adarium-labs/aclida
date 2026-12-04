# tooling-docs-backlog — questions (append-only)

Agents append `## Q<n> — <date> — <agent> — <task>`; the orchestrator relays to the parent and writes `A<n>`.

## Q1 — 2026-12-04 — style-env test agent — test/style-env-independent (libs/style background-mode tests)

**Current behaviour.** `Current_Background_Mode` (`libs/style/src/aclida-style.adb:1447`) calls `Termicap.Color.Dark_Light.Detect.Detect_Theme`. Read from the termicap source (not run): that call opens `/dev/tty` and sends an OSC 11 colour query with a 1 s timeout; if no reply, it falls back to the `COLORFGBG` environment variable. Two tests in `libs/style/tests/src/aclida_style_background_mode_tests.adb` (`Test_Current_Background_Mode_Is_Unknown_Without_Tty`, `Test_Current_Background_Mode_After_Refresh_Is_Unknown`) expect `Unknown` in a non-TTY environment.

**Done (commit `be967dbd` on `test/style-env-independent`, no library change).** A test-side guard clears `COLORFGBG` for those two tests and restores it on scope exit. Before: with `COLORFGBG=15;0`, 2 failed assertions. After: 183/183 green with `COLORFGBG=15;0`, 183/183 green with `COLORFGBG` unset, 183/183 green with stdin from `/dev/null`. Assertions unchanged.

**Not solved: the TTY branch.** Example: run the test binary in a real terminal emulator that answers OSC 11 with a colour reply. `Detect_Theme` then returns Dark or Light, and the test at line 273 fails even with `COLORFGBG` unset. The test cannot control the terminal's reply without a seam. I could not reproduce this here: a pseudo-TTY run needs `script`, which the lean-ctx shell allowlist blocks.

**Options.**
1. **(Recommended)** Run the style test binary detached from its controlling terminal: prefix it with `setsid` in the `TEST_ENV` / test recipe of the root `Makefile`. With no controlling terminal, opening `/dev/tty` fails, so the OSC probe fails fast and the new guard covers the `COLORFGBG` fallback. Cost: one-line Makefile change, fully reversible, no public API impact. Caveat: `setsid` is util-linux, so macOS (arm64 is a supported host) needs a fallback, for example a `perl -MPOSIX -e 'setsid; exec @ARGV'` wrapper. Not verified on macOS.
2. Public test seam in `libs/style` (a child test package or a documented procedure that injects the probe result). Cost: medium. Reversible. **Adds a public subprogram** to `libs/style`, which the current decision forbids without sign-off.
3. Seam in `termicap` (for example an env or `Termicap.Override` switch that skips the OSC query). Cost: high; needs the termicap maintainer and a pin bump. Changes a human-owned sibling library's public API.
4. Accept the residual: keep the tests as they are and document that they assume no terminal answers OSC 11. Zero cost, but the tests stay environment-dependent.

**Ask.** Choose option 1, 2, 3 or 4. If 1, confirm that a Makefile change for the `test` recipe is in scope for this backlog lot (macOS fallback to be decided then).

## Q2 — 2026-12-04 — tooling-docs TL1 agent — TL1 prove_diff 1a (several captures) and the stale-capture part of 1b

**What the lot is.** `tools/prove_diff.sh` compares a proof capture with `tools/proof_baseline/<crate>.txt`. Item 1a: a gate that proves several units or crates in sequence has only one capture checked, so earlier captures are silently ignored.

**Current behaviour (read from the code).** There is exactly one capture per crate, `.proof-cache/<prover token>/<crate>/last-run.txt` (`prove_capture_file`, `tools/prove_lib.sh`). `tools/prove.sh` replaces that file on every run of the crate that analysed, and partial runs (`--unit`, `--subp`, `--changed`) replace it too. Example: `tools/prove.sh --unit libs/common/src/a.adb` then `tools/prove.sh --unit libs/common/src/b.adb`. Only the `b` findings survive in `last-run.txt`. `prove_diff.sh common` then reports `0 NEW`, and any NEW finding in `a` was never looked at. A second gap: when a crate's dependencies are proved first (`tools/prove.sh:616-646`), their runs write no capture at all (the log goes to `$SCRATCH/dep-<crate>.log`). So `tools/prove.sh cli` proves `common` and `style` and never publishes their findings. Second part of 1b: when a run fails before publishing (`tools/prove.sh:728-741` publishes only for an analysed run; a dependency failure exits the loop at `:643-645`), the PREVIOUS run's capture stays in place. `prove_diff.sh` cannot tell it is stale, and reports `0 NEW` for the crate.

**Why prove_diff alone cannot fix it.** An overwritten capture is gone; `prove_diff.sh` only reads the file. Both gaps are in `tools/prove.sh`, which is not among the in-scope files of TL1 (the spec lists `tools/prove_diff.sh`, `tools/test_prove_tools.sh`, and the Makefile only if a target must pass an argument). The defect-(b) part that IS in prove_diff is done: a baselined crate with no capture now fails and is named, and `--update-baseline` no longer exits 0 on a failed crate.

**Options.**
1. **(Recommended)** Change `tools/prove.sh` so that (i) every run of a crate removes that crate's previous capture before it starts, so a failed run leaves none (the stale-capture gap); (ii) a partial run writes its capture to a separate file (for example `last-partial-<unit>.txt`, one per run) and never replaces a full capture; (iii) the captures of dependency runs are published too. `tools/prove_diff.sh` then compares the full capture and every partial capture of the crate taken since the last full run. Cost: about 40 lines in `prove.sh`, a new `prove_lib.sh` helper, and fixtures in `tools/test_prove_tools.sh` (the stub `alr` already exists there). Reversible. It changes the cache layout that CI saves and restores (`.proof-cache/`), so the CI cache key may need a look.
2. Only (i): delete the crate's capture at the start of its run. Cheapest, closes the stale-capture gap, but `--unit` runs still overwrite each other (gap 1a stays open).
3. Keep `tools/prove.sh` as it is and make the gate run `prove_diff` straight after each `prove.sh` call, per crate. Zero code cost, but the remote-gate sub-lot that calls `prove-diff` per crate would then have to be built around this ordering, and gap 1a stays a trap for anyone who runs partial proofs by hand.

**Recommendation.** Option 1. The remote-gate sub-lot calls `prove-diff` per crate after a proof run, and that is exactly the sequence where the overwrite and the stale capture bite. Option 2 is the fallback if the cache layout must not change in this lot.

**Ask.** Choose 1, 2 or 3. For 1 or 2, confirm that `tools/prove.sh` may change in this lot (it is outside the in-scope list). I have not touched it. Until you answer, 1a stays open and the stale-capture gap of 1b stays open.

Q1 update: no existing seam — the search of termicap (read only) and libs/style found no env condition or override that skips the /dev/tty probe for Detect_Theme.

Citations (termicap = ../termicap, aclida = this worktree):
- aclida-style.adb:222 — Detect_Theme (Timeout_Ms => 1_000): the only caller passes a fixed timeout, so the test cannot make it 0.
- termicap-color-dark_light-detect.adb:12-14 — Detect_Theme forwards straight to Detection.Detect_Background_Color: no env read, no TTY check.
- termicap-color-detection.adb:32 — the OSC step runs only if Effective_Timeout > 0 (timeout, not settable from the test via Aclida).
- termicap-color-detection.adb:65-67 — COLORFGBG fallback (the condition already handled by the guard).
- termicap-color-bg_query-io.adb:56-58 — env is captured only to pick the multiplexer passthrough; it does not skip the query.
- termicap-color-bg_query-io.adb:65-68 — Termicap.OSC.Open failure makes the query report Timed_Out.
- posix/termicap-osc.adb:145-152 — Open_Terminal: unconditional open of /dev/tty, no isatty/TERM/NO_COLOR/CI check.
- c/termicap_osc.c:27 — open("/dev/tty", 2) is the only open on the path.
- posix/termicap-osc.adb:500-505 — Open: /dev/tty open failure returns Session_No_Terminal.
- posix/termicap-osc.adb:507 — Is_Foreground_Process check (process state, not env).
- posix/termicap-osc.adb:518-527 — single-session guard (Session_Already_Active), state not env.
- termicap-override.ads (Override_Mode, Set_Override) — colour-level override only; not consulted on the background path.
- libs/style: aclida-style.ads:161 (Background_Mode), :775 (Refresh_Background_Cache), :783 (Set_Background_Detection_Strategy) — no forced-mode setter, no parameterised refresh; aclida-style.ads:593-611 explicit-mode overloads take Background_Mode, but Current_Background_Mode itself takes no parameter. aclida-style.adb:108 (protected Detection_Cache) is body-private. No Internal/Testing/private child unit exists in libs/style/src (only aclida-style.ads and aclida-style.adb).

Non-env candidate, NOT applied (needs a decision): Termicap.OSC.Open (termicap-osc.ads:162) is public. A test that holds an open Probe_Session makes the nested probe return Session_Already_Active (termicap-osc.adb:518-525) → Timed_Out → COLORFGBG fallback (cleared by the guard) → Unknown. With no TTY it already fails earlier. It uses only the public termicap API, no termicap change, but it puts the controlling terminal in raw mode for the test's duration and couples the test to the single-session guard, which is a side effect, not a designed seam.

Status: nothing applied; no gates re-run; no new commit for Q1. Gate state unchanged from the previous report (be967dbd).

A2 — 2026-12-04 — orchestrator: option 1. Item 1a is in the lot's scope; `tools/prove.sh` and `tools/prove_lib.sh`
are tooling, not public Ada API nor baselines, so the scope extends to them for this item (planning decision, no human
needed). Requirements: (i) a crate run removes its previous capture before starting, so a failed run leaves none;
(ii) partial runs (`--unit`/`--subp`/`--changed`) never replace a full capture and every partial capture since the last
full run is compared; (iii) dependency runs publish their capture. Check the CI cache save/restore of `.proof-cache/`
(.github/workflows/ci.yml) still works; no baseline change.

A1 — 2026-12-04 — orchestrator (after Codex Astra advisor 3568b6d6, recommends option 1): option 1, no public API
change. The style test binary is launched in a new POSIX session (no controlling terminal) by BOTH the ordinary test
recipe and the coverage recipe (Makefile:224 and :541 areas), through one portable launcher (python3
`subprocess.run(argv, start_new_session=True)`, works on Linux and macOS; propagates the exit status, signal deaths
included). COLORFGBG guard commit be967dbd kept. Accepted residual, documented in the test file header: running the
binary by hand in a terminal that answers OSC 11 still fails those two tests. Option 2 (private style seam) stays
possible later; reported to the parent as a default decision, reversible.
