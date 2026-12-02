# Vendored SPARKlib UTF-8 units

The five files `aclida-utf_8-vendored_sparklib*.ad[sb]` in this directory are a private, renamed, minimal copy of the
SPARKlib UTF-8 package (ADR-0045 § 8, option L3; decision A1 of `workflow/utf8-string-type/questions.md`).

| | |
|---|---|
| Upstream | <https://github.com/AdaCore/SPARKlib>, directory `src/full/` |
| Commit | `82358bd0dff6d56a935e502405ff67ab188dd7f2` (2026-11-27, "Merge branch 'mr/kanig/wave-sparklib-output-20261127' into 'master'") |
| Licence | Apache-2.0 WITH LLVM-exception, Copyright (C) 2026, AdaCore (headers kept in each file) |
| Patch | `aclida-utf_8-vendored_sparklib.patch` (this directory) |

## Units

| Upstream unit (file) | Vendored unit (file) |
|---|---|
| `SPARK.Strings` (`spark-strings.ads`) | `Aclida.UTF_8.Vendored_SPARKlib` (`aclida-utf_8-vendored_sparklib.ads`), **private** |
| `SPARK.Strings.Unicode` (`spark-strings-unicode.ads`) | `Aclida.UTF_8.Vendored_SPARKlib.Unicode` |
| `SPARK.Strings.Unicode.Models` (`spark-strings-unicode-models.ads`) | `Aclida.UTF_8.Vendored_SPARKlib.Unicode.Models` |
| `SPARK.Strings.Unicode.UTF_8` (`spark-strings-unicode-utf_8.ad[sb]`) | `Aclida.UTF_8.Vendored_SPARKlib.Unicode.UTF_8` |

These are the four units missing from the released `sparklib 16.1.0`. The other units they use (`SPARK.Big_Integers`,
`SPARK.Containers.Functional.Infinite_Sequences` and their closure) come from `sparklib 16.1.0`; at commit
`82358bd0` they differ from 16.1.0 only in copyright years and comment underlines, so no other unit is vendored.

`Aclida.UTF_8.Vendored_SPARKlib` is a private child of `Aclida.UTF_8`, so only the private bridge
`Aclida.UTF_8.SPARKlib_Bridge` and the bodies of `Aclida.UTF_8` can name these units. No public spec depends on them.

## Changes (all in the patch file)

1. **Rename.** `SPARK.Strings` becomes `Aclida.UTF_8.Vendored_SPARKlib` in every unit name and qualified name, and the
   root of the copy is declared `private package`.
2. **`Body_Mode` → `On`.** `pragma SPARK_Mode (SPARKlib_Config.Body_Mode)` in the private part of the UTF-8 spec and
   `SPARK_Mode => SPARKlib_Config.Body_Mode` on its body become `On`: GNAT 16.1.0 rejects the selected name
   ("argument for pragma SPARK_MODE must be identifier").
3. **`with SPARKlib_Config;` removed** from the UTF-8 spec (extra required by GNAT 16.1.0): after change 2 the unit is
   no longer referenced, `-gnatwa -gnatwe` makes the unused `with` an error, and `sparklib 16.1.0` ships no
   `SPARKlib_Config` unit.
4. **Proof hint `Lemma_Shifted_Same_Bytes`** (extra required by GNATprove 16.1.0 under the renamed names): a new
   ghost (`Static`) lemma in the body, called once in `Lemma_Rebased_Valid_Range` before its recursive call. Its
   postcondition is the shifted `Same_Bytes` precondition of that call; a ghost loop proves it index by index. Upstream
   proves that precondition with Alt-Ergo (52,781 steps in the measured run of study § 3); after the rename no prover
   closed it within any budget tried (up to 400,000 steps, or 60 s per prover with CVC5, Z3 and Alt-Ergo), and the
   same loop written inside `Lemma_Rebased_Valid_Range` made that lemma's other checks fail. It changes no executable
   code. Evidence: `workflow/utf8-string-type/u0-measurements.md` § 3.

5. **`--!format off` marker** (2 comment lines at the top of each of the five files; extra required by the project
   gate, not by GNAT): `gmake format` and the pre-review FORMAT check run `gnatformat -w 120` on every Ada source
   under `libs/`, which would reflow AdaCore's 79-column layout and turn every future upstream diff into noise.

The unit is proved with a per-file budget, `--steps=100000 --prover=cvc5,z3,altergo` (`libs/common/aclida_common.gpr`),
instead of the crate's `--steps=11200 --prover=cvc5,z3`: the postconditions of `To_Byte_Span` and `Next` need the
steps, an assertion of `Lemma_Rebased_Valid_Range` needs Alt-Ergo. This is not a source change.

## Reproducing the copy

```sh
git clone https://github.com/AdaCore/SPARKlib sparklib && git -C sparklib checkout 82358bd0
mkdir copy && cd copy && git init -q
cp ../sparklib/src/full/spark-strings.ads ../sparklib/src/full/spark-strings-unicode.ads \
   ../sparklib/src/full/spark-strings-unicode-models.ads ../sparklib/src/full/spark-strings-unicode-utf_8.ad[sb] .
git apply <aclida>/libs/common/src/aclida-utf_8-vendored_sparklib.patch
```

The result is byte-identical to the five vendored files.

## Coverage exclusion

The four vendored units with statements (`aclida-utf_8-vendored_sparklib-unicode-utf_8.adb`, `-unicode-utf_8.ads`,
`-unicode-models.ads`, `-unicode.ads`) are excluded from the gnatcov coverage run: `COVERAGE_EXCLUDED_SOURCES` in the
`Makefile` passes them to `gnatcov instrument --excluded-source-files` and to `tools/check_coverage.py --exclude`.
This is deactivated third-party code: its only caller is a Ghost lemma (`Aclida.UTF_8.SPARKlib_Bridge`), so no
executable path reaches it. Its correctness rests on the proof gate of `common` and on the provenance recorded above.
The exclusion is temporary (human decision A-U0-cov, 2026-12-02) and is removed with the copy. The baseline
`tools/coverage_baseline.json` does not list these files.

## Removal

When an Alire `sparklib` release ships these units, also delete the coverage exclusion (`COVERAGE_EXCLUDED_SOURCES`
in the `Makefile`), and delete the five files, this README and the patch, and point
`Aclida.UTF_8.SPARKlib_Bridge` at `SPARK.Strings.Unicode.UTF_8`. Nothing else changes.
