# GNATprove 16 proof candidates — summary (2026-12-01)

Scope: closing-gate proof line `tools/prove.sh -- -k` (all seven crates, `STRING_TYPE=standard`), run after the
SPARKlib manifest fix `ee553e7d`. Candidates only: `tools/proof_baseline/` is NOT modified (human decision).

## Result

- Full closing-line proof: **RC 0**, every crate proved (`all proved: common style reflow layout aclida_terminal cli docgen`).
  Wall time **1324 s** (common 16 s, style 129 s, reflow 4 s, layout 4 s, aclida_terminal 11 s, cli 1130 s, docgen 30 s).
- `gmake prove-diff`: **RC 2** (make wrapper of `prove_diff.sh` exit 1). Raw text: cli 84 NEW / 83 FIXED, common 26/26, style 26/26
  (text-only suffix changes). After normalisation exactly **one genuine NEW finding** (cli, `aclida-cli-user_code.ads`, see below).
- Flow step (`tools/prove.sh cli -- -k --mode=flow` + `tools/ci/check_prove_flow.sh`): prove.sh **RC 0**, checker **RC 1**
  (`prove flow: FAIL — 1 new finding(s)`: the same `User_Code.World` finding).

| crate | old baseline | new capture | normalised NEW | normalised FIXED | MOVED (text only) | wall |
|---|---|---|---|---|---|---|
| common | 26 | 26 | 0 | 0 | 26 (suffix) | 16 s |
| style | 26 | 26 | 0 | 0 | 26 (suffix) | 129 s |
| reflow | 0 | 0 | 0 | 0 | 0 | 4 s |
| layout | 0 | 0 | 0 | 0 | 0 | 4 s |
| aclida_terminal | 0 | 0 | 0 | 0 | 0 | 11 s |
| cli | 112 | 113 | **1** | 0 | 83 (text) | 1130 s |
| docgen | 0 | 0 | 0 | 0 | 0 | 30 s |

Candidate files: `<crate>.candidate.txt` (same format `prove_diff.sh --update-baseline` writes: `#mode=full`, `#args=-k`, then sorted
findings). Normalised diffs: `<crate>.normalised-diff.txt` (raw gate lines included).

## The one genuine NEW finding (cli)

`cli|aclida-cli-user_code.ads|check|high|User_Code.World is not written in User_Code [reason for check: variable is mentioned in the generated Initializes contract] [possible fix: initialize User_Code.World at declaration]`

- `libs/cli/src/aclida-cli-user_code.ads:30-31` (`package Aclida.CLI.User_Code with SPARK_Mode, Abstract_State => (World with External)`), last changed in `dad9f308` (ADR-0042, 2026-11-04). The baseline (`87bca86f`, 2026-11-30) has no such finding.
- Cause not determined. The cli source changed in 71 commits after the last baseline ratchet (`git log 87bca86f..HEAD -- libs/cli/src`), so a source change is possible; the GNAT 15 capture of 2026-11-29 for cli has no such finding, so a toolchain change is possible too. Settling it needs a GNAT 15 run on the same tree, or a bisect.
- Not fixed (out of scope: no source change to make proofs pass). Human decides: fix the contract or accept the finding in the baseline.

## Normalisation (applied in `/tmp` `normdiff.py`, same key as `tools/prove_findings.sh`: source positions erased, multiset compare)

Strip patterns, in order (all trailing or inline, repeated until stable):
1. ` [provers reached step limit before completing the proof]` and ` [provers reached step and memory limit ...]` — `" \[provers reached [^\]]*\]"`
2. ` [provers gave up before completing the proof]` — `" \[provers gave up [^\]]*\]"`
3. ` (e.g. when ...)` overflow-check example clause, reworded by GNATprove 16 — `" \(e\.g\. when [^)]*\)"`
4. double quotes around identifiers (GNATprove 16 prints `"Options_Equal"`, the baseline prints `Options_Equal`) — `"\""`

Classification of the cli raw differences (84 NEW / 83 FIXED raw):
- overflow checks in `aclida-cli-parsing-lexer.adb` (`Pos + 1`) and `aclida-cli-parsing-parser.{adb,ads}` (`Index + 1`): same checks, example clause and/or `[provers gave up]` suffix changed → MOVED (text).
- `spark-containers-parameter_checks.ads` `postcondition might fail ... Options_Equal` (3 lines): quote marks only → MOVED (text).
- `aclida-cli-user_code.ads` `World is not written` → genuinely NEW (above).
- FIXED after normalisation: none.

## Noise and checks

- `spark_report: error when processing file ./vss-*.spark`: **not observed** in the full run or the flow run.
- `Corrupted ali file ... termicap/lib/gnatprove/termicap-tty.ali: inconsistent spark version`: observed during the first flow probe of
  aclida_terminal (a GNAT 15 ALI left in the termicap sibling). Cleared by `gnatprove --clean` (see deviations); not present in the final runs.
- `tools/ci/check_prove_flow.sh` printed `comm: file 2 is not in sorted order` (4 lines). The baseline and candidate are sorted once
  `#` header lines are removed (`sort -c` clean). Observed, not investigated further.

## Versions

- GNATprove FSF 16.1.0; Why3 1.8.2+git; Alt-Ergo 2.6.1; cvc5 1.3.2; Z3 4.15.4 (cache key).
- `.proof-cache` key dir: `FSF_16.1.0_Why3_for_gnatprove_version_1.8.2_git_alt-ergo_Alt-Ergo_version_2.6.1_cvc5_cvc5_version_1.3.2_git_86cecd8_on_z3_Z3_version_4.15.4/` (created earlier; kept). GNAT 15 key dir `FSF_15.0_…` kept.

## Root cause of the earlier blocker (`duplicate project name "SPARKlib"`), fixed in `ee553e7d`

- `termicap` 1.0.1 (pin `a5401a2`, `daafc44`) depends on `sparklib`; its generated `config/termicap_config.gpr` contains
  `with "sparklib.gpr";`. Every crate depending on termicap (style, aclida_terminal, cli; reflow, layout, docgen transitively) therefore
  reaches SPARKlib through termicap as well.
- A crate that also imports SPARKlib directly (`alire.toml` `sparklib = "^16.1.0"`, `config/*_config.gpr` `with "sparklib.gpr"`) reaches
  the same project through two routes. GNATprove 16.1.0 rejects that with `duplicate project name "SPARKlib"`.
- Probes (GNATprove 16 vs 15.1.0, same tree, `--mode=flow`, load phase only):
  - style with the direct dependency: duplicate error at `libs/style/sparklib.gpr:1:01`. Without it: no duplicate, analysis starts.
  - aclida_terminal: duplicate error on the Alire copy with the direct dependency; load passes without it.
  - cli, reflow, layout, docgen: same pattern, load passes after the change.
  - GNATprove 15.1.0 on the duplicate tree: no duplicate error (later SPARK errors come from the 16.1 sources it read).
- The 15-era pin of termicap (`2883ec6`, `sparklib ^15.1.0`) also imported SPARKlib. The duplicate check is therefore a GNATprove 16
  behaviour, not something the repo changed. I did not find a documented GNATprove 16 rule; this is what the probes show.
- Fix: crates that do not use SPARK library units drop the direct `sparklib` dependency (`style`, `reflow`, `layout`); crates that use
  SPARK units (`cli`, `aclida_terminal`) keep them visible through the termicap route; `aclida_terminal` and `docgen` get a
  per-crate `sparklib.gpr` (same content as `libs/style/sparklib.gpr`, `Object_Dir obj/sparklib`) so the termicap route resolves to a
  crate-owned object directory, as the `sparklib_internal.gpr` header instructs (`copy sparklib.gpr.templ as sparklib.gpr`).
  `common` keeps its direct dependency (it is the only SPARKlib importer in its own tree; `docgen` loads with it).
- Commit message note: `ee553e7d` says the cli/aclida_terminal drop their direct dependency; both keep SPARK visibility through termicap.
  The body's first sentence list contradicts itself (it names cli and aclida_terminal in the "do not use SPARK units" group). Not rewritten
  (history is append-only). The manifests and copies are as described above.

## Gates

| gate | command | RC / result |
|---|---|---|
| dev build | `alr -n build` in common, style, reflow, layout, aclida_terminal, cli | 0 / 0 / 0 / 0 / 0 / 0; 0 warnings, 0 errors |
| cli tests | `alr -n build && ./bin/standard/aclida_cli_tests` | build 0, run 0, **2980 / 2980 successful** |
| closing proof | `tools/prove.sh -- -k` | **0**, all crates proved |
| prove-diff | `gmake prove-diff` | **2** (make) / 1 (prove_diff): 1 genuine NEW (cli user_code) + text-only raw differences |
| flow | `tools/prove.sh cli -- -k --mode=flow`; `tools/ci/check_prove_flow.sh prove-flow.txt tools/proof_baseline/cli.txt cli` | prove.sh **0**; checker **1** (same user_code finding) |

## Deviations

- **Sibling artefact cleared.** The first aclida_terminal flow probe read a GNAT 15 ALI (`termicap/lib/gnatprove/termicap-tty.ali`,
  `SPARKVERSION FSF 15.0`). `gnatprove --clean` on aclida_terminal removed termicap's `lib/gnatprove` ALIs (git-ignored sibling output).
  This was gnatprove's own advice; the sibling's source is untouched and the directory is regenerated by the proof runs.
- **cli capture overwritten.** The flow step writes a `--mode=flow` capture over the full cli capture (`.proof-cache/.../cli/last-run.txt`).
  The candidates above were generated from the full capture before that. Re-running `tools/prove.sh cli -- -k` restores it.
- `workflow/gnat16-toolchain/notes.md` is modified by another session and was not staged.
- The gnatprove `--clean` above also removed the probe's `obj/` for aclida_terminal (rebuilt by the full run).

## Open items (need a decision)

1. **cli `User_Code.World` finding** (above): fix or accept in the baseline (human, `gmake signoff` flow applies to baseline changes).
2. **Baseline update**: `tools/proof_baseline/` is unchanged. After decision, `gmake prove-baseline-update` for the crates whose candidate
   changes (cli only, if the finding is accepted; the other six match the current baseline text-wise after normalisation).
3. `ee553e7d` commit message wording (see above).
