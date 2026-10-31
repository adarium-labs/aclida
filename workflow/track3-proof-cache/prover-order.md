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
change is measured on the gpr itself, in the commit that applies it.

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

## 4. The configured change

The gpr change (`--level=2 --steps=11200 --timeout=0 --ce-steps=2000
--prover=cvc5,z3` for both crates) and its measurement are in the commit that
applies it. This commit only adds the tool and the measurements of the
configurations that existed before it.

## 5. Run record and correction history

| Run | Crate | Config | Wall | load[1] before → after |
|---|---|---|---|---|
| A | common | default | 134 s | 6.8 → 181.9 |
| B | common | `--prover=cvc5,z3` | 87 s | 181.9 → 151.2 |
| C | common | command-line steps, gpr timeout still active | 54 s | 151.2 → 170.1 |
| D | style | default | 9 s | 170.1 → 146.4 |
| E | style | `--prover=cvc5,z3` | 11 s | 146.4 → 130.1 |
| F | style | command-line level 2 + steps + `cvc5,z3` | 44 s | 130.1 → 142.6 |
| G | style | `--level=2` | 68 s | 142.6 → 180.7 |
| H | common | `--level=2 --timeout=10` (§6) | 129 s | 5.1 → 116.6 |
| I | common | `--level=2 --steps=5600` (§6) | 55 s | 116.6 → 85.2 |
| J | common | `--level=2 --steps=11200` (§6) | 74 s | 85.2 → 116.6 |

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
   (47 attempts at 10 s). The configured change is measured in the commit that
   applies it.
4. `--steps=5600` was recommended as "2× the slowest proved check" using a
   per-attempt maximum; the summed figure for the most expensive proved check
   is 3 089 steps, which is the number the budget is derived from.
5. "A step budget removes the wall clock" — wrong. `--level=2` with no explicit
   `--timeout` arms a 5 s limit, and the counterexample search keeps 10 s
   unless `--ce-steps` replaces it, so a step-budget-only block needs
   `--timeout=0` and `--ce-steps=2000`. `prove_stats.py --summary
   --expect-no-timeouts` is the check for that claim; it is exercised in the
   commit that applies the configuration.

## 6. Budget comparison (`common`, default provers)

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

Removing the wall clock needs `--timeout=0` **and** `--ce-steps`: with `--timeout=0` alone the counterexample search still stops at
its own 10 s limit (41 such attempts in `common`), and with neither, a level
adds a 5 s limit of its own. Only a configuration with both leaves zero
timed-out attempts, which is what makes a stored failure machine-independent.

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
