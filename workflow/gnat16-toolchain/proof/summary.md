# GNATprove 16 proof candidates — summary (2026-12-01)

Scope: `tools/prove.sh -- -k` (closing-gate line, all crates, default `STRING_TYPE=standard`) on HEAD 16c93a0f.
Candidates only. `tools/proof_baseline/` is NOT modified (human decision).

## Result: the closing-gate proof run stopped at `style` (non-proof failure)

| crate | old baseline | new capture | normalised NEW | normalised FIXED | MOVED | wall time |
|---|---|---|---|---|---|---|
| common | 26 | 26 | 0 | 0 | 0 | 139 s |
| style | 26 | — (not reached) | — | — | — | 1 s (FAIL) |
| reflow | 0 | — (not reached) | — | — | — | — |
| layout | 0 | — (not reached) | — | — | — | — |
| aclida_terminal | 0 | — (not reached) | — | — | — | — |
| cli | 112 | — (not reached) | — | — | — | — |
| docgen | 0 | — (not reached) | — | — | — | — |

Whole run: 141 s wall (`t0`→`t1`), exit RC **1** (`prove.sh` exits 1 on the `style` dependency failure, before `reflow`).

### Blocker (non-proof, verbatim)

```
=== style
sparklib.gpr:1:01: error: duplicate project name "SPARKlib" in "/home/heziode/workspaces/gnat16/aclida-next/libs/style/sparklib.gpr"
ERROR: Command ["gnatprove", "-P", "aclida_style.gpr", "--no-subprojects", "-j0", "--output=oneline", "--memcached-server=file:…/standard/style/vc", "-k"] exited with code 1
FAIL  style (1s)
=== style (dependency of reflow)
warn  style (1s) — red, proving reflow anyway
prove.sh: style did not produce a proof of its own units;
  gnatprove cannot analyse reflow without them.
```

Analysis (read-only, not fixed):
- `libs/style/sparklib.gpr` is a local copy of the SPARKlib project file (`project SPARKlib extends "sparklib_internal"`), committed in ee614d88.
- `GPR_PROJECT_PATH` also carries the Alire `sparklib_16.1.0` build, which defines the same project name `SPARKlib`.
- `libs/style/config/aclida_style_config.gpr` does `with "sparklib.gpr";`, and `libs/common/aclida_common.gpr` does `with "sparklib";`. Two files now provide one project name.
- `alr exec -- gprbuild -P aclida_style.gpr -n` loads without error. `gprls` shows no duplicate. The error appears only under `gnatprove -P … --no-subprojects`.
- The local copy is therefore the probable cause. Removing or renaming it, or pointing the config at the Alire copy, is a project-file change. That is outside this task, so I did not make it.
- Not checked: whether the closing gate's remote host (GNAT 15 per the remote-hosts notes) reproduces this.

Consequence: reflow, layout, aclida_terminal, cli and docgen were **not proved**. Their old baselines are reported above but nothing is compared for them.

## Normalisation (common, the only crate with a capture)

Strip patterns (trailing, repeated; positions were already erased by `tools/prove_findings.sh`):
1. ` [provers reached step limit before completing the proof]` — 25 lines
2. ` [provers reached step and memory limit before completing the proof]` — 1 line

Pattern used: `" \[provers reached [^\]]*\]$"`.

Multiset comparison (`workflow/gnat16-toolchain/proof/common.normalised-diff.txt`):
- raw text: 26 NEW / 26 FIXED (suffix-only text deltas, as predicted)
- normalised: 0 NEW / 0 FIXED
- `[possible fix: …]` hint ignored as a second check: 0 NEW / 0 FIXED
- Classification: 26 MOVED-by-text-only, 0 genuinely NEW, 0 genuinely FIXED.

Top patterns (all `common`): `precondition might fail`, `float overflow check might fail` in `aclida-conversion.adb` (loop-invariant hints), `assertion might fail` (`aclida-conversion.adb:646`). All are the old baseline checks, with the step-limit suffix added. None are new.

## Noise

- `spark_report: error when processing file ./vss-*.spark`: **not observed** (0 occurrences in `prove.log`). The run never reached a crate that uses `vss`.
- Otherwise none.

## Versions

- GNATprove: FSF 16.1.0; Why3 1.8.2+git; Alt-Ergo 2.6.1; cvc5 1.3.2; Z3 4.15.4 (from the cache key).
- `--memcached-server=file:DIR` confirmed present in `gnatprove 16.1.0 --help`.

## .proof-cache key dirs

- Created: `.proof-cache/FSF_16.1.0_Why3_for_gnatprove_version_1.8.2_git_alt-ergo_Alt-Ergo_version_2.6.1_cvc5_cvc5_version_1.3.2_git_86cecd8_on_z3_Z3_version_4.15.4/`
- Kept (not deleted): `.proof-cache/FSF_15.0_Why3_for_gnatprove_version_1.7.1_…/`

## Gates

- `gmake prove-diff`: make exit **2** (prove_diff.sh exit 1). Only `common` had a capture, so the other crates were skipped silently by the default selection. Summary: `prove_diff: common: 26 finding(s) now (0 error(s), 26 unproved check(s)), 26 in the baseline`, then raw FIXED 26 / NEW 26 (text only).
- The raw FAIL is the suffix artefact above. The normalised comparison is clean.

## Deviations

- Full closing-gate proof could not complete, so per-crate candidates exist for `common` only.
- `tools/prove.sh:36` comment corrected (`gnatprove 15.1` → `gnatprove 15.1 and 16.1.0`), separate commit.
- `workflow/gnat16-toolchain/notes.md` is modified by another session and was not staged.

## Next step (needs a decision)

Resolve the `libs/style/sparklib.gpr` duplicate-project conflict, then re-run `tools/prove.sh -- -k` under the heavy lock. Whether to remove the local copy or change the config is a human call.
