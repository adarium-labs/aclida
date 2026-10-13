# W4-RA report — C1 CI full parity (A60)

Branch `track2/w4-ra` (base `0a66e1f`). Owning batch: `.github/workflows/**` plus new
`tools/ci/*`. No Makefile change (W4-RB owns it), no `requirements/` write, no
`gmake signoff`.

## Cluster

| Id | Source | Change |
|---|---|---|
| C1 | terra:F1 | CI now provisions the six path-pinned siblings, installs the toolchain via Alire, and runs the **same gates as the local release gate**. Every `if: ${{ false }}` job is gone. |

## What changed

| File | Role |
|---|---|
| `.github/workflows/ci.yml` | Rewritten: 11 jobs, no disabled job, sibling setup + Alire cache in every toolchain job |
| `tools/ci/siblings.txt` | The six pins in one place (name / public remote / commit) |
| `tools/ci/checkout-siblings.sh` | Materialises the six checkouts next to the repo (or in a cache dir) at the pinned commits, and fails closed unless HEAD equals the pin; idempotent |
| `tools/ci/build_all_crates.sh` | dev + release build of every first-party library crate |
| `tools/ci/prove_flow_baseline.txt` | The 300 unique error-only `(file, message)` pairs of the libs/cli flow run |
| `tools/ci/check_prove_flow.sh` | Fails only when the flow error set grows past the baseline |

The Makefile's `report` target does not depend on `check-coverage` yet (W4-RB), and
the `.pot` drift check has no make target: the workflow calls the underlying script
for both and lists the gap here (rule: call the script, list the gap).

## CI job layout

| Job | Runs |
|---|---|
| `text-io-gates` | `scripts/check-no-ada-text-io.sh`, `scripts/check-string-types-text-io.sh` |
| `requirements` | engine self-tests, `check-python`, `gmake validate-reqs`, migration-map diff, `gmake check-workflow` |
| `build-crates` | `tools/ci/build_all_crates.sh` — all 7 crates, debug + release, standard |
| `unit-tests` | `gmake test` (every AUnit suite) |
| `backend-gates` | `libs/cli/tests/scripts/run-all-backends.sh` — five backends + the three compiler probes |
| `e2e` (matrix `dumb`, `xterm-256color`) | `tools/run_e2e.sh --all-backends` |
| `format-check` | `gmake format && git diff --exit-code` |
| `pot-check` | `tools/i18n_extract/scripts/regen_pot.sh --check` |
| `trace-check` | `make build-tracer` then `gmake trace-check` |
| `report` | `gmake report`, then `gmake check-coverage` (the gap above), uploads `reports/report` |
| `prove-flow` | `tools/prove.sh cli -- -k --mode=flow`; green ⇒ pass, red ⇒ `tools/ci/check_prove_flow.sh` |

Every toolchain job restores `~/.local/share/alire`, the sibling checkouts
(`.ci-siblings`, keyed on `tools/ci/siblings.txt`) and, where the tracer is used,
`engine/ada_tracer/{obj,bin}`. `e2e` installs `bbt=0.3.0`; `report` installs
`gnatcov`; `format-check` installs `gnatformat`. The checkouts are cached under the
workspace and exposed at the Alire path pins (`<parent>/<name>`) as symlinks by
`checkout-siblings.sh`.

No job is disabled. `trace-check` is **expected red** on this baseline (the single
`llr_20_shell.32` gap the packet names); that is the point of F1 — the evidence is
now visible instead of green by omission. `prove-flow` is red by design (KI-039) but
bounded by the committed baseline.

## Sibling pins (A65 publication, 2026-10-13)

| name | pinned commit | remote (public HTTPS) | reachable? |
|---|---|---|---|
| anystring | `648d2cfd99356fbf2ef6b6ac01f7efaa31a85d66` | adarium-labs/anystring | yes — `master` HEAD |
| umwi | `9b9bd64ddf6692fe91eed3961d289f635e171705` | mosteo/umwi | yes — `main` HEAD (upstream merge, replaces fork `b7b0e10`) |
| radix_literals | `026e1badcaa44b0be0641a2d683deacb98f4149f` | adarium-labs/radix_literals | yes — current `main` |
| termicap | `2883ec6f3ba8fb2b5a9bf8d7c9ef3e9eebaa620d` | adarium-labs/termicap | yes — ancestor of `main` |
| functional | `9795914f8c0c3ad82921ddf2f589b8d5413a2014` | abitofhelp/functional | yes — ancestor of `main` |
| vss_text | `7dd4c487cac67b822104f65160c97aa252055c96` | AdaCore/vss-text | yes — ancestor of `main` |

Every sibling is now a plain fetch of a public commit; the anystring base+patch
fallback and the umwi `refs/pull/1/head` workaround are gone (see the follow-up
section).

Pins follow AGENTS.md/CLAUDE.md where documented (termicap `2883ec6`, functional
`9795914`, vss_text `7dd4c48`) and each local sibling's HEAD otherwise. **Discrepancy
to report:** the local termicap checkout is at `472f5e1`, six commits ahead of the
documented pin; those six commits touch only Windows console detection
(`src/windows/*`), so the Linux CI build is unaffected, and a build against the
pinned tree was exercised below.

## Validation

Tooling: `actionlint` was not installed; it was built from source for this run
(`go install …/actionlint@latest`, v1.7.12).

| # | Check | Result |
|---|---|---|
| 1 | `actionlint .github/workflows/ci.yml` | exit 0, no findings |
| 2 | YAML parse (`uv run --with pyyaml`) | parsed; 11 jobs |
| 3 | `tools/ci/checkout-siblings.sh` (fresh `SIBLINGS_DIR`) | exit 0; all six pins fetched; anystring tree = target tree `ce3ad09…`; second run idempotent |
| 4 | `tools/ci/build_all_crates.sh` (standard, local siblings) | exit 0; 7 crates × {debug, release} |
| 5 | isolated worktree + the **pinned** siblings (A65 pins, termicap `2883ec6`) | all 7 crates × {debug, release} build, exit 0 |
| 6 | `gmake test` (local tree) | exit 0 — cli **2163/2163**, docgen 311, style 182, reflow 87, common 90, terminal 28; 0 failed / 0 errors each |
| 7 | `gmake test` (isolated worktree, pinned siblings) | exit 0 — same counts |
| 8 | `gmake check-workflow` | exit 0 — 12 tasks, thin agents for 3 harnesses, `/dev` twins in step |
| 9 | `gmake validate-reqs` | exit 0 — 57 files, 0 errors, 1 pre-existing warning (`llr_1_cmd.17`); migration 0 violations; requirements trace 52 files, 0 errors |
| 10 | `gmake trace-check` | exit **2** — 52 files, 1 error: `llr_20_shell.32` (`E-TRACE-UNCOVERED`), exactly the packet's expectation |
| 11 | `gmake format` | exit 0, no Ada drift |
| 12 | `regen_pot.sh --check` | exit 0 — 229 framework entries, `libs/cli/po/aclida_cli.pot` up to date |
| 13 | `tools/prove.sh cli -- -k --mode=flow` (local) | exit 1 — 1305 diagnostics / 302 unique kind-inclusive / **300 unique error-only**; baseline written from this run |
| 14 | `check_prove_flow.sh` on the isolated pinned-sibling run | exit 0 — 300 vs 300, no new pair |

Zero first-party compiler messages in every build; the only build notes are the
pre-existing `shared.gpr: warning: there are no sources of language "Ada"` baseline
note from a generic subproject.

## Negative runs (rule 2)

```
$ : > /tmp/w4ra_empty.txt
$ tools/ci/check_prove_flow.sh /tmp/w4ra_empty.txt
check_prove_flow: no error diagnostic parsed from '/tmp/w4ra_empty.txt' —
  the capture failed or the gnatprove report format changed;
  refresh the baseline only after checking the raw output by hand.
exit 1

$ tools/ci/check_prove_flow.sh /tmp/w4ra_prove_flow_grown.txt   # raw + one fake pair
prove flow: 301 unique error(s) now, 300 in the baseline
prove flow: FAIL — 1 new error pair(s):
  + aclida-cli-fake.adb: brand new unproved thing
exit 1

$ tools/ci/check_prove_flow.sh /tmp/w4ra_prove_flow.txt /tmp/nonexistent.baseline
check_prove_flow: baseline '/tmp/nonexistent.baseline' not found
exit 1
```

The sibling script fails closed on an unreachable pin and, after checkout, a
`HEAD` equality guard rejects any drift; the `require .git`/`cat-file` guards make
a missing checkout a hard error before any build (the A65 follow-up shows the
negative run verbatim).

## Follow-up (A65 publication)

The W4-RA re-review (`W4-RA-rereview.md`) raised one P1: the unpublished anystring
fallback was not verified to reproduce its declared pin. The human then published
both siblings, so the fallback and the umwi PR-ref workaround were removed rather
than hardened.

### Pins after A65

| name | old pin | new pin | remote |
|---|---|---|---|
| anystring | `648d2cf` via `Heziode/anystring` base+patch | `648d2cf` | **adarium-labs/anystring** (`master` HEAD) |
| umwi | `b7b0e10` via `mosteo/umwi` `refs/pull/1/head` | `9b9bd64` | **mosteo/umwi** (`main` HEAD) |

`tools/ci/siblings.txt` is now `name | remote | commit`; `checkout-siblings.sh`
plain-fetches all heads/tags, checks out the pin, and fails closed unless
`git rev-parse HEAD` equals it. `tools/ci/patches/anystring.patch` and the
`tools/ci/patches/` directory are deleted.

### umwi `9b9bd64` vs local `b7b0e10`

After `git -C …/umwi fetch https://github.com/mosteo/umwi`:

- `b7b0e10` **is an ancestor** of `9b9bd64` (`git merge-base --is-ancestor`).
- `9b9bd64` is the upstream **merge** of mosteo `32496c1` with the fork `b7b0e10`
  (`feat: grapheme-clustering, update to Unicode 17`), and its tree resolved to
  the fork side.
- **The trees are byte-identical:** `git rev-parse 9b9bd64^{tree}` ==
  `git rev-parse b7b0e10^{tree}` == `985a054ccb227039ec59b28d6db279af8e1af61e`;
  `git diff b7b0e10 9b9bd64` is empty.

So no file the project uses differs, and a build against `9b9bd64` cannot differ
from one against `b7b0e10`. The full scratch suite was still run against
`9b9bd64` in a layout that mimics CI (`checkout-siblings.sh` into
`/tmp/w4ra-a65/cache`, symlinks at `/tmp/w4ra-a65/<name>`, a detached worktree at
`/tmp/w4ra-a65/aclida`), **not** in the human's checkout:

| Check against umwi `9b9bd64` | Result |
|---|---|
| `tools/ci/build_all_crates.sh` (7 crates × debug/release) | exit 0 |
| `gmake test` | exit 0 — cli 2163, docgen 311, style 182, reflow 87, common 90, terminal 28; 0 failed / 0 errors each |
| `tools/prove.sh cli -- -k --mode=flow` + `check_prove_flow.sh` | exit 1 / exit 0 — 300 unique vs 300 baseline |
| `run-all-backends.sh` (all five) | **exit 1** — `standard`, `wide_string`, `wide_wide_string` ok (2163 each); **`vss` and `uxstring` fail to compile** |

### Pre-existing backend failure found (not A65, not W4-RA)

`run-all-backends.sh` is red on the current tree under `vss` and `uxstring`, in a
test file this batch does not own:

```
aclida_typed_env_vars_tests.adb:2279:62: error: ambiguous expression (cannot resolve "&")
   possible interpretation at string_types.ads:98 / :83   (vss)
   possible interpretation at string_types.ads:96 / :81   (uxstring)
```

The line is `Args.Set_Env_Name (Delimited_Secret.all, +ENV_SENS_DEP & "_PAIR");`
(from `88f067c`, carried by the ENV-FIX merge). The same failure reproduces in the
**main worktree with the local (old) siblings** (`run-all-backends.sh vss uxstring`,
exit 1), so it is independent of the A65 pins and of the scratch layout. It is a
backend-portability defect for the owner of `libs/cli/tests/**`; the CI
`backend-gates` job will be red on this baseline until it is fixed. Reported here,
not fixed (outside W4-RA's file ownership).

### Local dev sibling: should it move?

Functionally no (identical tree), but for pin hygiene/consistency with CI, yes.
The human's checkout was **not** changed here; the exact commands:

```
git -C /Users/heziode/workspaces/Ada/umwi fetch https://github.com/mosteo/umwi
git -C /Users/heziode/workspaces/Ada/umwi checkout --detach 9b9bd64ddf6692fe91eed3961d289f635e171705
```

### Re-validation for A65

| # | Check | Result |
|---|---|---|
| 1 | `actionlint .github/workflows/ci.yml` | exit 0 |
| 2 | `bash -n` on the three `tools/ci/*.sh` | ok |
| 3 | `checkout-siblings.sh` in a scratch dir | all six pins ok; anystring tree `ce3ad09…` == local; umwi tree `985a054…` == local `b7b0e10`; second run idempotent |
| 4 | negative: umwi pin replaced by `000…0` | `checkout-siblings: umwi: commit 000…0 is not reachable from https://github.com/mosteo/umwi.git`, exit 1, no build attempted |

## Untested here (cannot run GitHub Actions)

- **No job was executed on a GitHub runner.** The workflow's YAML, shell steps and
  the local gate they mirror were validated, but `actions/checkout`,
  `setup-alire`, `actions/cache`, `alr install gnatcov/bbt/gnatformat`, the
  `GITHUB_PATH` behaviour of `alr exec`, and the symlink/`.ci-siblings` cache
  restore were not run under the runner. The sibling provisioning, the full
  build/test and the prove baseline **were** run in an isolated worktree against
  the exact pinned commits, which is the closest local reproduction.
- `e2e`, `report`/`check-coverage` and the `.pot` job were not run end-to-end
  for this batch (RA's GATE asks those of RC/RE1/RE2). The scripts they
  call exist and are unchanged. `backend-gates` was run in the A65 scratch
  layout and is red on the pre-existing `vss`/`uxstring` test bug above.
- termicap is built at the documented `2883ec6`; the local sibling HEAD `472f5e1`
  was never the CI pin, so the Windows-only delta is not exercised (Linux runner).

## Gaps handed to the owner of the Makefile (W4-RB)

- `gmake report` should depend on `gmake check-coverage`; the workflow calls the
  gate explicitly until then.
- There is no make target for the `.pot` drift check; the workflow calls
  `tools/i18n_extract/scripts/regen_pot.sh --check`.

## Follow-up (A94)

W4-RA re-review 2 (`W4-RA-rereview2.md`) found one P1 in
`tools/ci/checkout-siblings.sh`: the script fetched only when the pin object was
absent locally, so a restored/warm sibling cache could satisfy the check with an
object the declared remote no longer advertised (force-push, deleted branch).
The reachability guard was therefore local, not remote.

### Change

`checkout-siblings.sh` now, for every sibling and every run:

1. **always fetches** the declared remote with pruning —
   `git fetch -q --prune --prune-tags origin "+refs/heads/*:refs/remotes/origin/*" "+refs/tags/*:refs/tags/*"`
   — even when the object already exists locally;
2. requires the pin to be **contained in a ref fetched this run** —
   `git for-each-ref --format='%(refname)' --contains "$commit" refs/remotes/origin refs/tags`
   must be non-empty — and fails closed with a force-push/deleted-branch message
   otherwise; a missing object fails earlier with "not advertised by any fetched
   head or tag";
3. keeps the post-checkout `HEAD == pin` assertion.

`--prune` drops stale remote-tracking branches and `--prune-tags` drops local
tags the remote no longer has, so nothing left by an older checkout can count as
reachable. The script stays idempotent (second run is a fast no-op fetch).

### Runs (verbatim)

Positive — fresh checkout, then warm-cache rerun:

```
$ SIBLINGS_DIR=/tmp/w4ra-a94/cache tools/ci/checkout-siblings.sh   # fresh
ok     anystring @ 648d2cfd99356fbf2ef6b6ac01f7efaa31a85d66
ok     umwi @ 9b9bd64ddf6692fe91eed3961d289f635e171705
ok     radix_literals @ 026e1badcaa44b0be0641a2d683deacb98f4149f
ok     termicap @ 2883ec6f3ba8fb2b5a9bf8d7c9ef3e9eebaa620d
ok     functional @ 9795914f8c0c3ad82921ddf2f589b8d5413a2014
ok     vss_text @ 7dd4c487cac67b822104f65160c97aa252055c96
exit 0

$ SIBLINGS_DIR=/tmp/w4ra-a94/cache tools/ci/checkout-siblings.sh   # warm
(same six ok lines)  exit 0
```

Negative (a) — a cache whose pin exists locally but is not contained in any
fetched ref (a dangling local commit the remote does not have):

```
$ sha=$(echo a94-local-only | git -C /tmp/w4ra-a94/cache/umwi commit-tree \
          "$(git -C /tmp/w4ra-a94/cache/umwi rev-parse HEAD^{tree})")
$ git -C /tmp/w4ra-a94/cache/umwi cat-file -e "$sha^{commit}"   # object exists locally
$ # umwi pin set to $sha in siblings.txt
ok     anystring @ 648d2cfd99356fbf2ef6b6ac01f7efaa31a85d66
checkout-siblings: umwi: commit daa8b60393199e4796df69f39459a114997e49ce exists locally but is not contained in any fetched head or tag of https://github.com/mosteo/umwi.git (force-push or deleted branch?)
exit 1
```

Negative (b) — an unreachable commit id:

```
$ # umwi pin set to 0000000000000000000000000000000000000000
ok     anystring @ 648d2cfd99356fbf2ef6b6ac01f7efaa31a85d66
checkout-siblings: umwi: commit 0000000000000000000000000000000000000000 is not advertised by any fetched head or tag of https://github.com/mosteo/umwi.git
exit 1
```

A warm rerun after the negative cases passes again (the failed run left no bad
ref behind). `actionlint .github/workflows/ci.yml` exits 0; `bash -n` on the
script is clean.

