# Prove Incrementally

A proof of `libs/common` from a tree where no dependency had ever been proved
costs about 22 minutes on an 18-core machine; with the dependency objects
present it is about two. Almost none of that work is new after an edit — one
unit changed, the other six hundred did not.
This guide shows how to re-prove only what moved, reuse the verification
conditions (VCs) a previous run already discharged, and see whether a proof run
changed anything against a committed baseline.

## Prerequisites

- The Alire environment of the crate you are proving (`libs/*/alire.toml`); the
  scripts reach `gnatprove` through `alr exec`, as everywhere else.
- **GNU make 4+** for the `gmake` targets (`brew install make` on macOS).
- The first proof of a crate (see "Cost model") has to run in full; the cache
  only pays from the second run on.

## How the cache works

`tools/prove.sh` runs gnatprove with persistent artifacts. `<versions>` is the
gnatprove/prover version token of the run.

- **Verified VCs**, `.proof-cache/<versions>/<crate>/vc/<generation>/`. Cleared by
  `PROOF_CACHE=refresh` (the current generation of each crate named), by deleting the
  directory, or by a fresh checkout. Not by `--clean`, not by `gmake clean`.
- **Per-crate proof directory**, `libs/<crate>/obj/gnatprove/`. Cleared by `-- --clean` of that crate.
- **Last full run's capture**, `.proof-cache/<versions>/<crate>/last-run.txt`. Replaced by the next
  full run; a failed run removes it. `--clean` and `refresh` keep it.
- **Partial-run captures**, `.proof-cache/<versions>/<crate>/partial/`. Cleared by the next full run.
- **Failed-run mark**, `.proof-cache/<versions>/<crate>/failed`. Cleared by a full run that analyses.

`--memcached-server=file:<dir>` is gnatprove's own file-backed replacement for
a memcached instance: a VC answered from the cache costs a hash lookup instead
of a solver run. The directory lives *outside* `obj/`, so `--clean` does not
reset it, and it can be saved and restored in CI.

The cache is guarded because gnatprove 16.1.0's cache wrapper stores whatever
the prover printed, including the output of killed or degraded runs (a crash
text, a signalled prover, a low-step "step limit"), and its key does not
include `--memlimit`. Such an entry is replayed forever: on 2026-12-20 one of
them produced 34 spurious findings. The upstream fix is not in the pinned
release, so `tools/prove.sh` guards the store itself:

- **Generation.** The VCs live in `vc/p<policy>-<16 hex>/`. `<policy>` is the
  admission policy revision, `PROOF_CACHE_POLICY` in `tools/prove_lib.sh`; the
  16 hex digits are a hash of that revision, the effective `--memlimit`, OS and
  architecture, and the content of
  the gnatprove, gnatwhy3, wrapper and solver binaries and of the Why3 drivers.
  A VC is replayed only to the toolchain and limit that proved it. If one of
  these pieces cannot be resolved, the run is uncached and a message names it.
- **Admission.** Only four exact forms are replayed, each a complete `unsat`
  answer and nothing else: z3 `unsat` with its statistics block; z3 pattern
  warnings followed by that form; cvc5 `unsat`, its get-info error line and its
  statistics; alt-ergo `Valid` line followed by `unsat`. Everything else
  (gnatwhy3 JSON, a second answer such as a model error, `unknown`, `sat`,
  crashes, other text, truncated output) is recomputed; the residual risks at
  the end of this page are the two exceptions.
- **Scrub.** Before and after every gnatprove invocation on the crate and on its
  dependencies, refused entries are deleted, under `flock` on `vc/.lock`. Without
  `flock` the run is uncached.

`PROOF_CACHE_DIR` moves the root (everything stays under it, which is what CI
saves). `PROOF_CACHE` takes `on` (default), `off` or `refresh`; any other value
exits 2. Within a generation gnatprove keys the entries on the formula itself,
so a crate whose dependency contracts changed does not silently reuse a stale
answer.

## Get a fresh verdict

A warm tree answers from the cache, so a verdict is only as fresh as the
entries it replays. For a diagnostic run that must reuse nothing:

```bash
tools/prove.sh common -- --clean                # reset obj/ of common (exits before analysing)
PROOF_CACHE=refresh tools/prove.sh common       # empty common's current VC generation, then prove
PROOF_CACHE=off tools/prove.sh common           # or: no cache at all for this run
```

`refresh` empties only the generation of the crates named on the command line:
dependencies and other generations stay. Because it deletes, it refuses (exit 2)
a cache root that is not physically inside the repository, whether the root
exists yet or not: a `..` that leaves the repository, a symlink inside it (even
one that points back in), or `.`/`..` in the part that does not exist yet. It
deletes under the same `flock` as a proof run: when the crate's `vc/` exists and
its lock cannot be taken (no `flock`), it refuses (exit 1) and proves nothing.
Refresh a dependency the same way when its VCs are the suspect.

## Prove one unit

```bash
gmake prove-unit UNIT=libs/style/src/aclida-style.ads
tools/prove.sh --unit libs/reflow/src/aclida-reflow.adb
```

The crate is inferred from the path; pass it explicitly when the file lives
somewhere ambiguous (`CRATE=style`). A body also proves its spec, because the
spec's contracts are part of the unit.

To read the result of a unit run:

1. Read the status line that ends the summary: `findings = baseline (N known)` or
   `NEW findings vs baseline: N (M known)`. The exit status is:

   | Exit | Meaning |
   |------|---------|
   | 0 | the analysis is complete and the unit has no finding |
   | 1 | a finding (even a baseline one), or a failed or incomplete analysis: `tools/prove.sh --unit` exits 1 |
   | 2 | the same case through `gmake prove-unit` (make reports a failed recipe), or an invalid invocation |

2. If the line says `NEW`, the unit has a finding the baseline does not know: fix it. Accept it only
   with a human decision.
3. Run `gmake prove-diff CRATE=<crate>`. It compares every capture of the crate with
   `tools/proof_baseline/<crate>.txt` and exits 1 on a NEW finding. It proves nothing itself.
4. A verdict needs the whole crate: run `gmake prove`, then `gmake prove-diff`. A unit run is not a verdict.

## Prove one subprogram

```bash
gmake prove-subp SUBP=libs/common/src/aclida-conversion.ads:108
```

`--limit-subp` proves the checks of the subprogram declared at that line, and
nothing else. Use it while working on one contract; re-prove the whole crate
before you trust the result.

## Prove what changed

```bash
gmake prove-changed                 # against origin/main
gmake prove-changed BASE=HEAD~3
tools/prove.sh --changed main
```

The script diffs the working tree (tracked and untracked sources) against
`BASE`, groups the changed files by crate, and proves only the units the crate
itself owns — a change under `libs/<crate>/tests/` selects nothing, because the
test project is not part of the crate's proof scope. Crates that changed are
proved in dependency order, so a later crate reuses the fresh results of the
earlier ones. When nothing relevant changed it exits 0 without running
gnatprove.

## Read the delta

Every run is captured next to its cache, normalised into one line per finding
(`tools/prove_findings.sh`: crate, file, kind, severity, message with every
line/column erased), and compared with the committed baseline:

```bash
gmake prove-diff                    # every crate with a capture or a baseline
gmake prove-diff CRATE=cli          # one crate
tools/prove_diff.sh reflow style
```

- **NEW** findings — present now, absent from `tools/proof_baseline/<crate>.txt`
  — are printed and make the command exit 1. That is the regression signal.
- A crate with a baseline and **no capture** (not proved in this checkout) also
  makes the command exit 1, and is named:
  it is never passed over as "0 NEW". Prove it, or leave it out by naming the
  crates you want (`gmake prove-diff CRATE=cli`).
- Every capture of a crate is compared: the full one and each partial one taken
  since the last full run. A run that did not analyse (the `failed` mark) fails
  the crate until a full run analyses again; `--update-baseline` is refused
  while partial captures exist, because a baseline describes the whole crate.
- Captures are normalised before comparison: the prover status of an unproved
  check (`[provers reached step limit …]`, `[provers gave up …]`) and its
  `(e.g. when …)` counter-example hint are not part of a finding's identity.
- **FIXED** findings — in the baseline, no longer reported — are printed for
  information and suggest a baseline refresh. They are reported for a full run
  only: a `--unit` run legitimately lacks the findings of the units it did not
  analyse.
- Exit 0 means the run is a subset of the baseline, including a run that is
  still red because of findings the baseline already pins (KI-039).

Both classes are covered: the SPARK legality and flow errors `libs/cli` is
known to produce, and the unproved checks the passing crates still carry. The
comparison is a **multiset**: one line per reported diagnostic, duplicates
kept, so a second copy of an already-known check is a NEW finding. Source
positions are erased, so moving code is not.

## Refresh the baseline

```bash
gmake prove                          # full run, all crates
gmake prove-baseline-update          # rewrite every baseline from the captures
gmake prove-baseline-update CRATE=cli
```

Review the diff before committing it: a baseline rewritten from a *broken* run
(fewer findings because gnatprove stopped early) would hide the regression.
The tool refuses to rewrite a capture without gnatprove's completion marker,
and the line-number stripping means an ordinary refactor should produce no diff
at all — while an added occurrence of a known diagnostic does.

## Find the expensive checks

```bash
gmake prove-stats                       # every crate, top 10 by time and steps
gmake prove-stats CRATE=common TOP=20
tools/prove_stats.py libs/common/obj/standard/gnatprove --format csv
```

`gmake prove-stats` runs `tools/prove.sh` with `--report=statistics`
(incremental: a warm tree answers from the cache, it never forces `--clean`)
and then reads the per-unit `.spark` JSON, which breaks every check down by
prover attempt, time and steps.
The text report's "most difficult proved checks" section lists only proved
checks and merges the attempts; the `.spark` files also cover the ones that
failed, which is what a prover-set change affects. A check's cost is the sum of
its attempts — a split check runs its provers once per branch, and each branch
costs wall time — so a check stopped by the timeout shows that timeout.

## The CI gate

Job `prove-flow` runs `tools/prove.sh cli -- -k --mode=flow` and feeds the
capture to `tools/ci/check_prove_flow.sh`, which is the same comparison for one
crate: green when the crate passes, otherwise a subset check against
`tools/proof_baseline/cli.txt` (it reports only NEW findings, since a flow-only
run legitimately has no unproved checks).

## Cost model

Measured on the 18-core machine, `-j0`, before the admission rule:

| Run | Wall time |
|---|---|
| cold: cache empty, `obj/` removed | 191 s (22 min for a `common` whose dependencies were never proved) |
| warm: nothing changed | 39 s (to be re-measured) |
| `--unit` on the largest `common` unit, warm | 4 s (to be re-measured) |
| the same after `--clean` of `obj/`, cache kept | to be re-measured |

These warm figures are not current. Admission replays the four forms above, so a
warm run recomputes the VCs whose answer is none of them (about 31 % of a real
archive of 3586 entries); the warm rows are still to be re-measured. The cold row
is unaffected. The
cache held 21.7 MiB for the whole workspace before the generation layout; its
size is to be re-measured too.

## Caveats

- A crate's proof reads its dependencies' gnatprove artifacts. When they are
  missing, gnatprove analyses nothing and prints "no checks generated" *and
  exits 0* — which used to look green. `tools/prove.sh` now proves the missing
  first-party dependencies first, and treats that output as a failure;
  `tools/prove_diff.sh` refuses to compare such a capture, and `tools/prove.sh`
  verifies that a `--unit` run analysed only the units it asked for (from the
  per-unit `.spark` files: `gnatprove.out` is cumulative). Dependency order is
  `common style reflow layout aclida_terminal cli docgen` (`docgen` imports
  `aclida_cli.gpr`).
- `--clean` resets one crate's proof directory and exits before analysing. It
  keeps the VC cache: an entry the admission rule accepts still answers. Clean
  a single crate at a time: cleaning a crate another one depends on leaves the
  dependent reading an incomplete closure until that crate is re-proved.
- The cache directory is git-ignored but *not* authoritative: deleting it, or
  running `PROOF_CACHE=refresh`, only costs time.
- Entries from before the generation layout (`<crate>/vc/` with no generation
  directory) and entries of other generations are never read. They are dead
  weight: delete them by hand (`trash`), or start from a fresh checkout.
- **Residual risk, accepted.** Inside one gnatprove invocation, two obligations
  with byte-identical input share a key. A refused answer written for the first
  can be replayed to the second before the post-scrub. The effect is a transient
  false red confined to that run, never a false green; the next run's pre-scrub
  removes the entry.
- **Residual risk of the cvc5 form (A-Cache-Q2).** That form ends with statistics lines, and
  nothing marks their end: output cut after the complete `unsat` answer, at a
  line boundary or inside a value, is still admitted. The replayed verdict is
  that complete `unsat`, so this is never a false green; only the statistics of
  that entry are short. (A z3 block cut before its `)` and an alt-ergo answer
  cut before `unsat` are refused.)
- `prove-diff` reads the capture of the **current** namespace only. After a
  gnatprove upgrade, the old captures are
  listed as incomparable and the command exits non-zero rather than comparing
  two different analyses.
- `--output=oneline` is forced on every run the scripts capture. A capture made
  by hand with the default pretty output carries source excerpts and will not
  parse into findings.
