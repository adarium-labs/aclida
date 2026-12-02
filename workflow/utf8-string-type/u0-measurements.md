# utf8-string-type U0 — measurements (T1)

Raw numbers of lot U0 task T1, for the design note (`u0-design.md`) and the forum reply (`forum-draft.md`). Every
number below is copied from a log named next to it. Logs under `/tmp/u0-logs/` are local to the machine that ran
them; the summary lines are pasted here.

## 1. Environment

| Item | Value (command) |
|---|---|
| GNATprove | `FSF 16.1.0`, `Why3 for gnatprove version 1.8.2+git` (`alr exec -- gnatprove --version` in `libs/common`) |
| Provers | `Alt-Ergo version 2.6.1`, `cvc5 version 1.3.2 [git 86cecd8]`, `Z3 version 4.15.4 - 64 bit` (same command) |
| Compiler | `GNAT 16.1.0` (`alr exec -- gnat --version`), `alr 2.1.0` |
| sparklib | `sparklib_16.1.0` (Alire release `sparklib_16.1.0_6d13c714`) |
| Machine | Linux `7.0.14-11-pve`, `nproc` = 8, 16 GiB RAM, shared with other sessions (every run under `flock /tmp/aclida-heavy.lock`) |
| Crate proof switches (`libs/common/aclida_common.gpr`) | `--level=2 --steps=11200 --timeout=0 --ce-steps=2000 --prover=cvc5,z3 --warnings=continue` |

Wall-clock times include gnatprove's start-up and flow analysis of the unit and its closure, and depend on the VC
cache (`.proof-cache/`): a run marked *cached* replayed some results.

## 2. The new Aclida units

Command, per unit, no VC cache and forced re-analysis (`/tmp/u0-gen/measure.sh`, run under the machine lock on
HEAD `d86a223a`):

```sh
PROOF_CACHE=off tools/prove.sh --unit libs/common/src/<unit>.adb common -- -f --report=statistics
```

Counts come from the unit's `.spark` file (`proof` and `flow` entries); "max steps / max time" is the largest value
over the attempts that returned Valid, per prover. `Wall` is the whole `tools/prove.sh` call.

| Unit | Proof checks | Proved | Unproved | Flow checks | CVC5 max | Z3 max | Alt-Ergo max | Wall |
|---|---|---|---|---|---|---|---|---|
| `aclida-utf_8.adb` (+ `.ads`) | 236 | 236 | **0** | 24 | 306 steps, 0.17 s | 5,373 steps, 3.13 s | — | 30.3 s |
| `aclida-utf_8_storage.adb` (+ `.ads`) | 42 | 42 | **0** | 12 | 309 steps, 0.18 s | 1 step, 0.03 s | — | 19.0 s |
| `aclida-utf_8-sparklib_bridge.adb` (+ `.ads`) | 45 | 45 | **0** | 10 | 605 steps, 0.23 s | 1 step, 0.04 s | — | 21.3 s |
| `aclida-utf_8-vendored_sparklib-unicode-utf_8.adb` (+ `.ads`), per-file switches § 3 | 855 | 855 | **0** | 94 | 39,101 steps, 24.70 s | 19,039 steps, 1.92 s | 24,912 steps, 1.57 s | 157.6 s |

`tools/prove.sh` summary line of each run: `ok common (30s) 0 finding(s): 0 error(s), 0 unproved check(s)`, then
`(18s)`, `(20s)`, `(157s)` with the same counts. `Lemma_Equivalent_To_SPARKlib` is proved in both directions from the
vendored package's public contracts (cursor walk and `Validate`); `Is_Valid_UTF_8` did not need to become an
expression function. The three spec-only vendored units (`aclida-utf_8-vendored_sparklib.ads`, `-unicode.ads`,
`-unicode-models.ads`) report `0 finding(s)` under `gmake prove-unit`.

Crate gate: `tools/prove.sh common` then `gmake prove-diff CRATE=common`:

```text
prove_diff: common: 26 finding(s) now (0 error(s), 26 unproved check(s)), 26 in the baseline
prove_diff: ok — no new finding in common
```

## 3. The three open checks of the study's run

The study (§ 3) measured the upstream units with a demo client, `--level=2 -j4`: 3 unproved, the 2 client literal
predicate checks and the `To_Byte_Span` postcondition.

* **2 client literal checks**: closed by design, Aclida's predicate is a visible expression function. Measured in § 4.
* **`To_Byte_Span` postcondition**: closed by a per-file step budget. Decision taken in U0 (ADR-0045 § 8 lists "a
  per-unit proof level or timeout for the vendored unit" as an option): `--steps=100000 --prover=cvc5,z3,altergo` for
  the vendored UTF-8 unit only (`libs/common/aclida_common.gpr`, precedent `libs/cli/aclida_cli.gpr:116`). A step
  budget, not a timeout, so the result does not depend on the machine.

The renamed copy proved under the crate's switches showed one more check open than upstream, which a proof hint
closes (the README of the copy, change 4). Runs on the vendored unit, `tools/prove.sh --unit
libs/common/src/aclida-utf_8-vendored_sparklib-unicode-utf_8.adb common -- <extra>` (the extra switches override the
crate's). Line numbers are those of the file at the time of the run (before the 2-line `--!format off` marker).
*cached*: the VC cache replayed some results.

| Run | Extra switches | Source | Unproved checks (file:line, kind) | `tools/prove.sh` time |
|---|---|---|---|---|
| 1 | none (crate: `--steps=11200 --prover=cvc5,z3`) | README changes 1–3 (rename, Body_Mode, `with` removed) | `adb:805` assertion, `adb:807` precondition, `ads:350` postcondition (`To_Byte_Span`), `ads:446` postcondition (`Next`, `Is_Valid_Cursor`) | 94 s |
| 2 | `--steps=30000` | idem | `adb:805` (memory limit), `adb:807`, `ads:350` | 61 s |
| 3 | `--steps=100000` | idem | `adb:805` (memory limit), `adb:807` | 61 s |
| a | `--steps=100000 --prover=cvc5,z3,altergo` | idem | `adb:807` | 23 s, cached |
| b | `--level=3 --steps=100000 --prover=cvc5,z3` | idem | `adb:807` | 14 s, cached |
| c | `--steps=400000 --prover=cvc5,z3,altergo` | idem | `adb:807` | 75 s |
| d | `--level=4 --timeout=0 --steps=400000 --prover=cvc5,z3,altergo` | idem | `adb:807` | 16 s, cached |
| e | `--steps=400000 --prover=cvc5,z3,altergo`, `PROOF_CACHE=off` | idem | `adb:807`: CVC5 Unknown at 415 steps, Z3 step limit 400,005 (36.96 s), Alt-Ergo step limit 400,002 (62.75 s) | 80 s |
| f | `--level=2 --steps=0 --timeout=60 --prover=cvc5,z3,altergo`, `PROOF_CACHE=off` | idem | `adb:807`: Z3 Timeout 60 s, Alt-Ergo Timeout 60 s | 76 s |
| g | `--steps=100000` | + `pragma Assert (Same_Bytes (…shifted…))` before the recursive call | `adb:206` postcondition, `adb:810` the new assertion | 46 s |
| h | `--steps=100000` | + the shift as a ghost loop inside `Lemma_Rebased_Valid_Range` | 9 checks of that lemma, overflow checks included (step and memory limits) | 64 s |
| i | `--steps=100000 --prover=cvc5,z3,altergo` | + separate ghost lemma `Lemma_Shifted_Same_Bytes` (final) | **none** | 68 s |

`adb:807` is the `Same_Bytes` precondition of the recursive call in `Lemma_Rebased_Valid_Range`. In the study's run
of the upstream names the same check was proved by Alt-Ergo in 52,781 steps (`spark-strings-unicode-utf_8.spark`,
check tree of line 807); runs e and f show it out of reach here at much larger budgets. Not investigated further; the
source differs only by the rename, so the likely cause is a different VC (symbol names, hence prover search order),
not the budget. Run i's switches are the per-file switches now in `aclida_common.gpr`; the final unit then proves under
`gmake prove-unit` with no extra switch (§ 2).

## 4. Client literals

**Removed after measurement (human decision 2026-12-02):** the probe units and their `-gnatWb` switches are no longer in
`libs/common` (`u0-design.md`); the results below are the record, and the commands no longer apply to main.

Probe: `libs/common/src/aclida-utf_8-literal_probe.ad[sb]` since T5 (a public child of `Aclida.UTF_8`; it was the
standalone crate `workflow/utf8-string-type/u0-literal-probe/` at `d86a223a`, measured there with the crate switches of
`libs/common`, copied). Each procedure passes one literal to `procedure Consume (Text : Aclida.UTF_8.UTF_8_String)`;
GNATprove must prove the predicate check at the call. No ASCII fast path was needed: the predicate is the one of § 2.

Command at `d86a223a` (`/tmp/u0-gen/measure.sh`):

```sh
cd workflow/utf8-string-type/u0-literal-probe
alr -n exec -- gnatprove -P literal_probe.gpr --no-subprojects --report=statistics -j1 --output-header -f
python3 -I extract.py obj/gnatprove/literal_probe.spark
```

Command after T5 (2026-12-02, machine lock held):

```sh
gmake prove-unit UNIT=libs/common/src/aclida-utf_8-literal_probe.ads
grep -A10 "in unit aclida-utf_8-literal_probe" libs/common/obj/standard/gnatprove/gnatprove.out
```

Differences after the move (all of them stated):

* The non-ASCII literals (`"é→日本"`, the mixed 200-octet piece) are compiled with `-gnatWb` (per-file switch in
  `aclida_common.gpr` and `aclida_style.gpr`): the crate's `Charset utf-8` makes the compiler read `-gnatW8`, which rejects
  U+2192 or CJK in a `String` literal. The octets are the same (11 octets for `"é→日本"`).
* `Concatenation_Unaided` is not kept in the proved unit: it is the negative case, and it stays unproved (`not proved,
  4 checks out of 5 proved`, the same result as the table above, reproduced after the move, `gnatprove.out` of
  `libs/common`). A proved unit has 0 unproved checks, and no baseline entry is added for a probe.
* Per-subprogram checks after the move: `Short_ASCII`, `Non_ASCII`, `ASCII_200_One_Line`, `ASCII_200_Pieces`,
  `Mixed_200_Pieces` "proved (2 checks)" each; `Concatenation_With_Lemma` "proved (6 checks)". Same as above.

`gnatprove.out` header: `Proof_Switches attribute: Ada: --level=2 --steps=11200 --timeout=0 --ce-steps=2000
--prover=cvc5,z3 --warnings=continue`. Total wall time of the command: 53.6 s (it re-analyses the closure's specs).

| Case | Literal | Octets | Predicate check | Prover attempts (result / steps / time) |
|---|---|---|---|---|
| (a) short ASCII | `"Prints the tree"` | 15 | **proved** | CVC5 Valid / 29 / 0.09 s |
| (b) non-ASCII | `"é→日本"` (2 + 3 + 3 + 3 octets) | 11 | **proved** | CVC5 Unknown / 1 / 0.04 s; Z3 Valid / 316 / 0.20 s |
| (c) 200-octet ASCII, one source line | help text | 200 | **proved** | CVC5 step limit / 11,225 / 2.11 s; Z3 Valid / 1 / 0.03 s |
| (c) 200-octet ASCII, 4 static pieces joined by `&` | same text | 200 | **proved** | CVC5 step limit / 11,225 / 1.79 s; Z3 Valid / 1 / 0.07 s |
| (c') 200-octet mixed, 5 static pieces | ASCII + `é`, `→`, CJK, Greek, `🙂` | 200 | **proved** | CVC5 Unknown / 6,742 / 1.52 s; Z3 Valid / 4,371 / 1.81 s |
| `Left & Right`, two `UTF_8_String` parameters, unaided | — | — | **not proved** | CVC5 Unknown / 1 / 0.04 s; Z3 step limit / 11,204 / 1.98 s |
| `Left & Right` after `Lemma_Concatenation (Left, Right)` | — | — | **proved** | CVC5 Valid / 1 / 0.02 s |

Per-subprogram lines of `gnatprove.out`: `Short_ASCII`, `Non_ASCII`, `ASCII_200_One_Line`, `ASCII_200_Pieces`,
`Mixed_200_Pieces`: "proved (2 checks)" each (predicate + range check); `Concatenation_With_Lemma`: "proved (6
checks)"; `Concatenation_Unaided`: "not proved, 4 checks out of 5 proved". The step counts are identical in the three
probe runs made (the first gate run and two forced runs without cache); only the times vary.

Observations for the forum reply:

* With CVC5 alone, the two 200-octet literals and the non-ASCII literal would not prove at this budget; Z3 proves them
  (the ASCII ones in 1 step).
* A concatenation of two `UTF_8_String` values needs the ghost call `Lemma_Concatenation`; the prover does not find it
  unaided. A concatenation of static literals is folded into one literal and needs nothing.

## 5. T2b: `Aclida.UTF_8.Substitution` (U+FFFD substitution of maximal subparts)

Command, per unit, no VC cache and forced re-analysis (`/tmp/u0-gen/t2b-gates.sh`, run under the machine lock on the
T2b sources before their commit; logs `/tmp/t2b-logs/gate-measure-*.log`):

```sh
PROOF_CACHE=off tools/prove.sh --unit libs/common/src/<unit>.adb common -- -f --report=statistics
```

| Unit | Proof checks | Proved | Unproved | Flow checks | CVC5 max | Z3 max | Wall |
|---|---|---|---|---|---|---|---|
| `aclida-utf_8-substitution.adb` (+ `.ads`) | 56 | 56 | **0** | 14 | 295 steps, 0.13 s | 1 step, 0.03 s | 19.6 s |
| `aclida-utf_8.adb` (+ `.ads`, with the new `Lemma_Single_Sequence`) | 244 | 244 | **0** | 26 | 306 steps, 0.17 s | 5,373 steps, 3.23 s | 30.5 s |

`tools/prove.sh` summary lines: `ok common (19s) 0 finding(s): 0 error(s), 0 unproved check(s)` and `ok common
(31s) …` with the same counts. Crate switches only, no per-file switch. Crate gate after T2b: `prove_diff: common:
26 finding(s) now (0 error(s), 26 unproved check(s)), 26 in the baseline` / `prove_diff: ok — no new finding in
common`.

One full `tools/prove.sh common` run hung in GNATprove's phase 1: the `gprbuild … --subdirs=gnatprove/phase1 …
-cargs:Ada -gnatc` process ran at 100 % CPU for 14 min with no child process and no file written after 01:16:45. It was
killed; the re-run finished in 17 s with the result above. Not reproduced, cause unknown.

