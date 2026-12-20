# proof-cache-key — T3c: real-prover demonstration (stale VC replay)

Script: `workflow/proof-cache-key/demo.sh before|after`. Crate `common`, real gnatprove 16.1.0
(z3 4.15.4, cvc5 1.3.2, alt-ergo 2.6.1), `PROOF_JOBS=2`, every run under `flock /tmp/aclida-heavy.lock`,
`PROOF_CACHE_DIR=/tmp/pck-demo/<mode>` (emptied with `trash` at the start of each mode).

- `before`: `tools/` of main `1c93b4c4` exported to `.demo-main/` beside this worktree's `libs/` (`libs -> ../libs`).
- `after`: this branch's `tools/prove.sh` (HEAD `4790b88b`).
- Findings: `tools/prove_findings.sh` (`prove_findings` on the run's `last-run.txt`, counted by `prove_findings_counts`:
  total / errors / checks). A run counts only when its capture holds `Summary logged in`.

## Results

Commands: A = `prove.sh common -- --clean`, then `-- --memlimit=30`; B = `-- --clean`, then default
limits; C = `PROOF_CACHE=off`, `-- --clean` then a default run. Main's scripts have no scrub.

| Step | Mode | Exit | Findings (total / errors / checks) | Duration | Cache entries (`vc/`) | Scrub lines |
|------|------|------|------|------|------|------|
| A | before | 0 | 5213 / 0 / 5213 | 1986 s | 0 → 7792 | none |
| B | before | 0 | **64** / 0 / 64 | 2102 s | 7792 → 19447 | none |
| C | before | 0 | 8 / 0 / 8 | 700 s | n/a (off) | none |
| A | after | 0 | 5213 / 0 / 5213 | 1797 s | 0 → 0 | pre 0 of 0; post 7791 of 7791 removed |
| B | after | 0 | **8** / 0 / 8 | 772 s | 0 → 9310 | pre 0 of 0; post 9920 of 19230 removed |
| C | after | 0 | 8 / 0 / 8 | 701 s | n/a (off) | none |

Captures and logs: `/tmp/pck-demo-logs/<mode>-<step>.{log,capture.txt,findings}`, summary `<mode>.summary`.

Relation:

- before: B (64) ≠ C (8). The 64 B findings contain 42 `provers gave up` lines; C has none. The run replayed
  the degraded verdicts stored by A (`--memlimit=30` is not in main's cache key). `DEMO before: RED reproduced`.
- after: B (8) = C (8), with identical sorted finding lists (`cmp`). The `--memlimit=30` run lands in its own
  generation (`p3-<hash>`, `memlimit` in the key), and its refused answers are scrubbed. `DEMO after: GREEN`.

## Notes and caveats

- Crate `common` (root of the crate order). The cold reference C took 700 s, under the 15 min budget. Only the
  degraded A run exceeded it (33 min): memlimit 30 makes provers give up, slowly. No cheaper crate was tried.
- `B-clean` and `C-clean` rows of the summaries echo the previous capture. Their `find` window is one second and
  the previous run wrote its capture within it. These rows are not used in the verdict (it uses B-default and
  C-off only). Known demo-script limitation, not a tooling result.
- Durations are wall-clock on a shared host (load ≈ 15 on 8 cores, other sessions' gnatprove runs). Compare
  the rows, not the absolute times.
- Cleanup: `.demo-main/` and `/tmp/pck-demo/` removed with `trash`; logs kept in `/tmp/pck-demo-logs/`.
  `/.demo-main/` was added to the git common `info/exclude` (shared by the worktrees of this repository) for the
  duration of the run and removed afterwards.
- tools/ and libs/ were not modified. `--clean` reset `libs/common/obj/` of this worktree only.

## Re-run on the final commit (a74903b7, rebased on main 2eb44d85, after review r6 SHIPS)

Runner 3911bafe, crate `common`, logs `/tmp/pck-demo-final/{before,after}-logs/`. The `*-clean` rows echo the
previous capture; the verdict compares B (default limits, warm cache) with C (`PROOF_CACHE=off`).

| Step | Mode | Exit | Findings | Duration | Cache entries |
|------|------|------|------|------|------|
| A (`--memlimit=30`) | before | 0 | 5213 | 1742 s | 7793 |
| B (default, warm) | before | 0 | **64** | 2067 s | 19395 |
| C (cold, off) | before | 0 | 8 | 701 s | n/a |
| A (`--memlimit=30`) | after | 0 | 5213 | 1790 s | 879 kept (admitted forms only) |
| B (default, warm) | after | 0 | **8** | 783 s | 19456 |
| C (cold, off) | after | 0 | 8 | 700 s | n/a |

- `DEMO before: RED reproduced (B findings differ from C)`, exit 0.
- `DEMO after: GREEN (B findings = C findings)`, exit 0.
- A warm `-- --clean` re-run after B (step C-clean, after mode) took 118 s against 700 s cold: the admitted
  entries keep the cache useful.
