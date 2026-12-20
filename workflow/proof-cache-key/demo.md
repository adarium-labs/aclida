# proof-cache-key — T3c: real-prover demonstration (stale VC replay)

Script: `workflow/proof-cache-key/demo.sh before|after`. Crate `common`, real gnatprove 16.1.0
(z3 4.15.4, cvc5 1.3.2, alt-ergo 2.6.1), `PROOF_JOBS=2`, every run under `flock /tmp/aclida-heavy.lock`,
`PROOF_CACHE_DIR=/tmp/pck-demo/<mode>` (emptied with `trash` at the start of each mode).

- `before`: `tools/` of main `1c93b4c4` exported to `.demo-main/` beside this worktree's `libs/` (`libs -> ../libs`).
- `after`: this branch's `tools/prove.sh` (HEAD `4790b88b`).
- Findings: `tools/prove_findings.sh` (`prove_findings` on the run's `last-run.txt`, counted by `prove_findings_counts`:
  total / errors / checks). A run counts only when its capture holds `Summary logged in`.

## Results

| Step | Mode | Command | Exit | Findings (total / errors / checks) | Duration | Cache entries (`vc/`) | Scrub lines |
|------|------|---------|------|------|------|------|------|
| A | before | `prove.sh common -- --clean`, then `-- --memlimit=30` | 0 | 5213 / 0 / 5213 | 1986 s | 0 → 7792 | none (no scrub in main) |
| B | before | `prove.sh common -- --clean`, then default limits | 0 | **64** / 0 / 64 | 2102 s | 7792 → 19447 | none |
| C | before | `PROOF_CACHE=off prove.sh common -- --clean`, then `PROOF_CACHE=off prove.sh common` | 0 | 8 / 0 / 8 | 700 s | n/a (off) | none |
| A | after | same as before | 0 | 5213 / 0 / 5213 | 1797 s | 0 → 0 | pre 0 of 0; post 7791 of 7791 removed |
| B | after | same as before | 0 | **8** / 0 / 8 | 772 s | 0 → 9310 | pre 0 of 0; post 9920 of 19230 removed |
| C | after | same as before | 0 | 8 / 0 / 8 | 701 s | n/a (off) | none |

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
