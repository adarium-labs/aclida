# Prover configuration — measurement

Question: do the prover set, its order and the proof budget change what Aclida
proves, or what it costs? Measured on `common` and `style`, the two crates that
pass SPARK (libs/cli is red on legality, KI-039, and was skipped as the packet
asked).

**Every table below is generated**, and the command that generated it is given
underneath. `tools/prove_stats.py --summary` reads a run's kept `.spark` tree;
`--reconcile` matches a run's text capture against that tree.
`gmake prove-stats` uses the same script for the ranking.

## Reading the counts

A run produces three different counts of "things that did not prove", and they
are not interchangeable:

| Count | Source | What one unit is |
|---|---|---|
| `proof_entries`, `proof_not_info` | `.spark` `proof` array | one check a prover attempted |
| `flow_not_info` | `.spark` `flow` array | one flow check — this is where `Always_Terminates` lives |
| `reconcile_diagnostics` | the text capture, via `tools/prove_findings.sh` | one reported diagnostic, positions erased |

The last is the one `tools/proof_baseline/` holds and `gmake prove-diff` gates
on. The first two add up to more entries than diagnostics because gnatprove
reports one check **once per instantiation**; for `common` the whole gap is one
position, `aclida-conversion.adb:189` (6 entries, 3 diagnostics — three float
instantiations). `--reconcile` prints exactly that line, and nothing else, for
every run below.

## 1. Which provers run today

`gnatprove --help` marks `cvc5*` as the default and lists the order; a default
`common` run really does call all three, which the attempt counts show
(`attempts_CVC5=555 attempts_Z3=555 attempts_altergo=555` below). So today's
configuration is `cvc5, z3, altergo` in that order, at `--level=2
--timeout=10` for `common` (its `package Prove`) and gnatprove's own defaults
for `style` (no `package Prove` in `libs/style/aclida_style.gpr`).

## 2. `common` — prover set, at the gpr's budget

All runs cold: throwaway `PROOF_CACHE_DIR`, `obj/standard/gnatprove` removed
first. `attempts_at_10.0s` is the evidence of the budget actually in force.

| Run | Config | Wall | proof_info | proof_not_info | flow_not_info | diagnostics | NEW | at 10 s | unproved time |
|---|---|---|---|---|---|---|---|---|---|
| A | default (gpr: level 2, timeout 10) | 134 s | 816 | 62 | 19 | 69 | — | 168 | 1687.03 s |
| B | `--prover=cvc5,z3` | 87 s | 816 | 62 | 19 | 69 | 0 | 115 | 1151.64 s |
| C | `--level=2 --steps=11200 --prover=cvc5,z3` **on the command line** | 54 s | 816 | 62 | 19 | 69 | 0 | **47** | 629.65 s |

<details><summary>commands</summary>

```bash
for t in A-common-default B-common-cvc5z3 C-common-proposed; do
  python3 tools/prove_stats.py --summary /tmp/ev/spark-$t
  python3 tools/prove_stats.py --reconcile /tmp/ev/capture-$t.txt /tmp/ev/spark-$t
done
comm -23 /tmp/ev/keys-<run>.txt /tmp/ev/keys-A-common-default.txt | wc -l   # NEW
```

</details>

**Run C is not the proposal.** A `--steps` on the command line does not remove
the `--timeout=10` the gpr declares: both are handed to gnatprove, and C still
records **47 attempts stopped at exactly 10 s**. C measures "the gpr's timeout
plus a step budget", not "a step budget instead of a timeout". The configured
change was therefore measured on the gpr itself — see §4.

What the rows do establish, without that caveat:

- `cvc5,z3` alone (B) keeps `common`'s proved set exactly (0 NEW) and costs
  87 s instead of 134 s. The saving is one 10 s attempt per timed-out check:
  168 → 115 attempts at the timeout, 1687 → 1152 s of unproved time.
- Adding a step budget on top (C) is faster again (629.65 s), because a check
  that reaches neither proves nor times out now stops at its step budget
  sooner.

## 3. `style` — prover set and proof power

`style` has no `package Prove`, so it runs at gnatprove's defaults (level 1).

| Run | Config | Wall | proof_info | proof_not_info | flow_not_info | diagnostics | NEW | FIXED vs D | at 10 s |
|---|---|---|---|---|---|---|---|---|---|
| D | default | 9 s | 747 | 131 | 19 | 138 | — | — | 0 |
| E | `--prover=cvc5,z3` | 11 s | 812 | 66 | 19 | 73 | 0 | 65 | 0 |
| F | `--level=2 --steps=11200 --prover=cvc5,z3` (command line) | 44 s | 816 | 62 | 19 | 69 | 0 | 69 | 0 |
| G | `--level=2` alone | 68 s | 816 | 62 | 19 | 69 | 0 | 69 | 0 |

<details><summary>commands</summary>

```bash
for t in D-style-default E-style-cvc5z3 F-style-proposed G-style-level2; do
  python3 tools/prove_stats.py --summary /tmp/ev/spark-$t
done
comm -13 /tmp/ev/keys-<run>.txt /tmp/ev/keys-D-style-default.txt | wc -l   # FIXED
```

</details>

E (11 s) buys 65 proofs from the prover set alone. G shows the remaining gap is
proof *power*: `--level=2` alone reaches 816 for 68 s. F does both for 44 s —
the same proof as G, cheaper, because the step budget (still alongside the
absent timeout, see §2's caveat) ends hopeless attempts sooner. Every row
proves more than D; none loses a check.

`style` never records an attempt at 10 s: with no `package Prove` there is no
wall-clock timeout to hit, which is exactly the machine-independence argument
for a step budget.

## 4. The configured change, measured on the gpr

Applied in `build(prove): prove common and style with cvc5,z3 under a step
budget`: `libs/common/aclida_common.gpr` and `libs/style/aclida_style.gpr` both
carry

```ada
   package Prove is
      for Proof_Switches ("Ada") use
        ("--level=2",
         "--steps=11200",
         "--timeout=0",          --  no wall clock: --steps is the only budget
         "--ce-steps=2000",      --  the counterexample search gets a step budget
         "--prover=cvc5,z3",
         "--warnings=continue");
   end Prove;
```

`--timeout=0` and `--ce-steps` are what make 11200 steps the *only* budget; §5
records why they are needed. The cold and warm measurements of this
configuration, and the baseline it produced, are generated by the commands
under the table there.

## 5. Applied configuration

Measured with the switches in the gpr, nothing on the command line.

The block carries **`--timeout=0` and `--ce-steps=2000`** as well as
`--steps=11200 --prover=cvc5,z3`. They are not decoration: with a `--level` set
and no explicit `--timeout`, gnatprove arms a time limit derived from the level
(5 s at level 2 here), and the counterexample search keeps a 10 s limit of its
own unless `--ce-steps` replaces it. The first version of this change omitted
both and still left 49 wall-clock-stopped attempts in `common` cold
(8 CVC5 at 5 s, 41 CVC5_CE at 5 s) — so "step budget only" was false and cached
failures remained machine-dependent.

| Crate | Phase | Wall | proof_info | proof_not_info | diagnostics | attempts CVC5 / Z3 / altergo | timed-out attempts |
|---|---|---|---|---|---|---|---|
| common | cold (empty VC cache, `obj/gnatprove` removed) | **28 s** | 816 | 62 | 69 | 555 / 555 / — | **0** |
| common | first warm (same cache, nothing changed) | **3 s** | 816 | 62 | 69 | 555 / 555 / — | **0** |
| common | second warm | **3 s** | 816 | 62 | 69 | 555 / 555 / — | **0** |
| style | cold | **28 s** | 816 | 62 | 69 | 555 / 555 / — | **0** |
| style | first warm | **4 s** | 816 | 62 | 69 | 555 / 555 / — | **0** |
| style | second warm | **3 s** | 816 | 62 | 69 | 555 / 555 / — | **0** |

<details><summary>commands</summary>

```bash
# cold, then two warm runs against the SAME cache directory
for c in common style; do
  rm -rf /tmp/m3/cache-$c libs/$c/obj/standard/gnatprove
  for phase in cold warm1 warm2; do
    PROOF_CACHE_DIR=/tmp/m3/cache-$c \
      tools/prove.sh $c -- -k --report=statistics
    python3 tools/prove_stats.py --summary --expect-no-timeouts \
      libs/$c/obj/standard/gnatprove     # exit 0 = no attempt hit a wall clock
  done
done
```

`--expect-no-timeouts` exits 1 if any attempt was stopped by a timeout, and
prints the count; it passed for all six runs above and fails on the
pre-`--timeout=0` configuration (`49 attempt(s) stopped by a timeout`).

</details>

Compared with the configuration before this change (§2–§3): `common` cold
**134 s → 28 s** with the same 69 diagnostics, and `style` cold **9 s → 28 s**
while proving **69 more checks** (747 → 816 proved, 138 → 69 diagnostics) —
`style` now runs at `--level=2` for the first time, which is the whole of that
gain.

A warm run is 3-4 s for either crate: the VC cache answers every check, proved
and unproved alike, and only the flow analysis and gnat2why translation run
again.

### Why an earlier revision reported a slow "first warm" run

It reported 24 s / 23 s for the first warm run and 3 s only after an extra
"seed" run. That was an artefact of the harness, not of the cache: each phase
was given its **own** `PROOF_CACHE_DIR`, so the "warm" run started from an
empty cache and was really a second cold one. The cache directory of that run
ended with 297 entries against the cold run's 1077, which is what a
partially-populated second cold cache looks like.

Two things are true and worth separating:

- **The harness bug** explains the 24 s figure; with one cache directory the
  first warm run is 3 s.
- **The timeout was a real second factor.** Under the timeout-armed
  configuration, a re-run in the *same* directory also took 22 s the first time
  and 3 s the second: attempts that hit a wall clock are not stored as
  reusable results, so the first re-run re-runs them. `--timeout=0` removes
  that class of attempt entirely — the first warm run above is already 3 s.

### Baselines

`tools/proof_baseline/common.txt` is unchanged (0 findings moved);
`tools/proof_baseline/style.txt` lost exactly 69 findings, 138 → 69 (each file
also carries two `#` header lines recording the invocation, which is why `wc -l`
says 71). Nothing new appeared in either. The other five crates produce 0 deltas — `reflow`,
`layout` and `docgen` compile `style`'s sources (and `style` compiles
`common`'s), so their unchanged results are the check that the new switches did
not disturb a dependent crate.

`gmake prove-baseline-update CRATE=common` and `... CRATE=style` regenerated
them; before that, `tools/prove_diff.sh common` and `... style` both exited 0
with **0 NEW** (`common`: 0 FIXED, `style`: 69 FIXED).

### CI

Nothing to change. The `prove-flow` job runs
`tools/prove.sh cli -- -k --mode=flow`, a flow-only analysis: it invokes no
prover at all, so `--prover` and `--steps` are inert there. `cli` has no
`package Prove` either, and this change touched only `common` and `style`.


## 6. Run record and correction history

| Run | Crate | Config | Wall | load[1] before → after |
|---|---|---|---|---|
| A | common | default | 134 s | 6.8 → 181.9 |
| B | common | `--prover=cvc5,z3` | 87 s | 181.9 → 151.2 |
| C | common | command-line steps, gpr timeout still active | 54 s | 151.2 → 170.1 |
| D | style | default | 9 s | 170.1 → 146.4 |
| E | style | `--prover=cvc5,z3` | 11 s | 146.4 → 130.1 |
| F | style | command-line level 2 + steps + `cvc5,z3` | 44 s | 130.1 → 142.6 |
| G | style | `--level=2` | 68 s | 142.6 → 180.7 |
| H | common | `--level=2 --timeout=10` (§7) | 129 s | 5.1 → 116.6 |
| I | common | `--level=2 --steps=5600` (§7) | 55 s | 116.6 → 85.2 |
| J | common | `--level=2 --steps=11200` (§7) | 74 s | 85.2 → 116.6 |

Another project was proving on this machine throughout (load[1] 5 → 181), so
wall times are upper bounds and comparable only within their block. The proved
sets, diagnostic sets and step/time sums do not depend on load.

**Corrections this document has carried**, kept short because the numbers above
supersede them:

1. "The default is cvc5 alone" — wrong. It came from counting `proof[]` only,
   which drops the `Always_Terminates` checks in `flow[]`.
2. "759 / 777 / 561 prover attempts" — wrong. Those were counts of the strings
   `"CVC5"`/`"Z3"`/`"altergo"` in the JSON text, which also count entities and
   tree keys; the attempt counts are 555 / 555 / 555, and `--summary` is what
   produces them.
3. "Run C is the proposal" — wrong; the gpr's `--timeout=10` was still active
   (47 attempts at 10 s). The configured change is measured in §4–§5.
4. `--steps=5600` was recommended as "2× the slowest proved check" using a
   per-attempt maximum; the summed figure for the most expensive proved check
   is 3 089 steps, which is the number the budget is derived from.
5. "A step budget removes the wall clock" — wrong. `--level=2` with no explicit
   `--timeout` arms a 5 s limit, and the counterexample search keeps 10 s
   unless `--ce-steps` replaces it, so the applied block needs `--timeout=0`
   and `--ce-steps=2000`. `prove_stats.py --summary --expect-no-timeouts` is
   the check, and it failed on the first version of the block.

## 7. Budget comparison (`common`, default provers)

| Tag | Budget | Wall | proof_not_info | diagnostics | at 10 s | finding set |
|---|---|---|---|---|---|---|
| H | `--timeout=10` | 129 s | 62 | 69 | 168 | baseline |
| I | `--steps=5600` | 55 s | 62 | 69 | 41 | identical (`cmp`) |
| J | `--steps=11200` | 74 s | 62 | 69 | 44 | identical |

```bash
for t in H-timeout10 I-steps5600 J-steps11200; do
  python3 tools/prove_stats.py --summary /tmp/ev/spark-$t
  cmp -s /tmp/ev/keys-H-timeout10.txt /tmp/ev/keys-$t.txt && echo identical
done
```

The step budgets still show 10 s attempts: as in §2, a command-line `--steps`
does not cancel the gpr's `--timeout=10`, so these runs measure the *combined*
budget. What they show is that the proved set is identical and the wall time
halves.

Removing the wall clock needs `--timeout=0` **and** `--ce-steps`, as §5
establishes: with `--timeout=0` alone the counterexample search still stops at
its own 10 s limit (41 such attempts in `common`), and with neither, a level
adds a 5 s limit of its own. Only §5's configuration leaves zero timed-out
attempts, which is what makes a stored failure machine-independent.

## Cost of the expensive checks

`gmake prove-stats` ranks a run's checks by the **sum** of their attempts' time
and the **sum** of their steps, so the two columns are comparable. The most
expensive check in a default `common` run is
`aclida-conversion.adb:463:25`, at 40 s: three provers timing out at 10 s each,
plus a `CVC5_CE` timeout at 10 s on an `introduce_premises` branch of its check
tree — four attempts, not three.

It ranks `proof` only; `flow` checks have no per-check cost to rank (§"Reading
the counts"), and a configuration that loses one shows up in `prove-diff`, not
here.

## 8. `cli` — prover order and step budget

`libs/cli` had no `package Prove` (gnatprove's own defaults). Each candidate
below ran **cold** (its own `PROOF_CACHE_DIR`, `obj/standard/gnatprove` removed
first) on the same crate with the switches of section 4 on the command line,
serially. **One cold sample per candidate.** Other agents were proving on the
machine throughout (load average [1 min] between 12.4 and 22.1 on a 4-core
host, values in the table), so absolute wall times are upper bounds and the
ranking of A against D rests on a single, load-confounded pair: D ran at 13.2
to 17.1 and A at 13.2 to 22.1, so part of the 531 s to 381 s difference may be
load. The proved sets, diagnostics and step sums do not depend on load and are
what decide between the prover sets (A and D against B and C). No quiet-window
second A-versus-D sample was taken.

| Run | Provers | Wall | load[1] before to after | proof_info | proof_not_info | flow_not_info | attempts CVC5 / Z3 / altergo | timed-out attempts | unproved steps |
|---|---|---|---|---|---|---|---|---|---|
| A | default (all three) | 531 s | 13.2 to 22.1 | 953 | 37 | 1 | 1459 / 1459 / 1459 | 0 | 355318 |
| B | `cvc5,z3` | 687 s | 22.1 to 12.4 | 909 | 81 | 1 | 1457 / 1457 / - | 0 | 918808 |
| C | `z3,cvc5` | 530 s | 12.4 to 13.5 | 909 | 81 | 1 | 1457 / 1457 / - | 0 | 911854 |
| D | `altergo,cvc5,z3` | **381 s** | 13.2 to 17.1 | 953 | 37 | 1 | 1459 / 1459 / 1459 | 0 | 355407 |

<details><summary>commands</summary>

```bash
# per candidate: tag in {A-default, B-cvc5z3, C-z3cvc5, D-altergo-cvc5-z3}
rm -rf /tmp/cbench/cache-$tag libs/cli/obj/standard/gnatprove
PROOF_CACHE_DIR=/tmp/cbench/cache-$tag tools/prove.sh cli -- -k --report=statistics \
  --level=2 --steps=11200 --timeout=0 --ce-steps=2000 --warnings=continue [--prover=...]
python3 tools/prove_stats.py --summary --expect-no-timeouts libs/cli/obj/standard/gnatprove
```

</details>

Findings: A and D report the identical 38 diagnostics (`diff` of the sorted
captures is empty); B and C report 82. `cvc5,z3` therefore loses 44 checks that
the third prover proves, unlike `common` and `style` where dropping altergo
cost nothing. The order of `cvc5,z3` does not matter (B and C prove the same
set). Among the orders that keep the full proved set, `altergo,cvc5,z3` was
fastest (381 s against 531 s), because altergo discharges most of the
heap-path checks of Aclida.CLI.Help on its first attempt. Chosen:
`--prover=altergo,cvc5,z3`.

### Step budget

The crate keeps `--steps=11200` like `common` and `style`. Only the two help
files get more. At 11200 the help facade left 4 findings in the cli crate,
among them `Group_Count`'s postcondition with a different sub-goal than the
baseline's (`prove-diff`: 1 NEW). `prove_stats.py --top` on run D lists those
checks at 13 888 to 23 537 steps (`aclida-cli-help.ads` Group_Count
postcondition 23 537; `aclida-cli-help.adb` Entry_At 13 888; the Group_Title
and Entry_Count postconditions 13 2xx). These are **summed** steps over all
attempts of a check, not a per-attempt figure, so they do not by themselves
prove that 11 200 is too small; they only show these checks are the expensive
ones (they read their vectors through the 12 MB heap IR). The choice of 30 000
rests on the experiment: the help unit alone, unmodified, at 11 200 leaves the
Group_Count sub-goal unproved (1 NEW), and at `--steps=30000` it proves it,
leaving 2 findings (the Group_Title and Entry_Count postconditions, both with
the baseline's text), with Group_Count and Entry_At proved.

Applied in `libs/cli/aclida_cli.gpr`: `package Prove` carries `--level=2
--steps=11200 --timeout=0 --ce-steps=2000 --prover=altergo,cvc5,z3
--warnings=continue` for `"Ada"`, plus `for Proof_Switches
("aclida-cli-help.adb")` and `("aclida-cli-help.ads")` with `--steps=30000`.
The file-specific switches apply on top of the language ones. Checks reported
in the help files prove under them (the Group_Count postcondition, reported in
the `.ads`, takes 36 475 summed steps over its attempts); the checks reported
in `spark-containers-parameter_checks.ads` (instantiations of the sparklib
vectors) are unchanged from the baseline.

Whole crate, `tools/prove.sh cli -- -k` with `obj/standard/gnatprove` removed
(VC cache warm for the unchanged VCs): 89 s, 961 proof_info, 34
proof_not_info, 0 timed-out attempts (`--expect-no-timeouts` exit 0);
`gmake prove-diff CRATE=cli`: 0 NEW, 60 FIXED (with the entry-count change of
the next commit). Among the proved checks, only those of the help files appear
above 9 000 summed steps in `prove_stats.py --top`; nothing outside them
needed more than the crate budget.

## Reproduce

```bash
# one cold configuration (the gpr already carries the configured switches)
rm -rf libs/common/obj/standard/gnatprove /tmp/cfg
PROOF_CACHE_DIR=/tmp/cfg tools/prove.sh common -- -k --report=statistics
python3 tools/prove_stats.py --summary libs/common/obj/standard/gnatprove
python3 tools/prove_stats.py --reconcile /tmp/cfg/*/standard/common/last-run.txt \
   libs/common/obj/standard/gnatprove
gmake prove-stats CRATE=common TOP=10
```
