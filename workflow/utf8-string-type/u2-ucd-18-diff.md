# U2 — case tables: UCD 15.1.0 → 18.0.0 diff

Sub-lot U2 (decision A2): `libs/common/src/aclida-utf_8-ucd_case_tables.ads/.adb` regenerated from the Unicode 18.0.0
files (`tools/ucd/data/18.0.0`, fetched from `https://www.unicode.org/Public/18.0.0/ucd/`, SHA-256 in its README).
Old tables: the 15.1.0 generation of the same generator (`tools/ucd/data/15.1.0`, byte-identical to the anystring
`src/anystrings_ucd_case.adb` after the unit rename).

Method: both generated bodies parsed back into code-point maps and sets; a change is a code point present in both
with a different mapping. The count is per code point, so the spans of the two property tables are counted per code
point. The first 20 examples are listed per table, in code point order (added, then changed, then removed).

## Counts

| Table | 15.1.0 | 18.0.0 | added | changed | removed |
|---|---:|---:|---:|---:|---:|
| `Simple_Lower_Table` (UnicodeData field 13) | 1433 | 1508 | 75 | 0 | 0 |
| `Simple_Upper_Table` (UnicodeData field 12) | 1450 | 1525 | 75 | 0 | 0 |
| `Special_Lower_Table` (SpecialCasing, unconditional) | 103 | 104 | 1 | 0 | 0 |
| `Special_Upper_Table` (SpecialCasing, unconditional) | 103 | 104 | 1 | 0 | 0 |
| `Cased_Table` (code points, DerivedCoreProperties) | 4526 | 4797 | 272 | — | 1 |
| `Case_Ignorable_Table` (code points) | 2707 | 2890 | 184 | — | 1 |

No simple or special mapping of a code point present in 15.1.0 changed in 18.0.0. The 15.1.0 → 18.0.0 difference is
therefore additions of cased letters, plus two properties that left a code point (`Cased` for U+0295, `Case_Ignorable`
for U+1171E, both checked in `DerivedCoreProperties.txt` of 18.0.0).

The range is cumulative from 15.1.0. `DerivedAge.txt` is not vendored, so the additions cannot be attributed to
Unicode 16.0, 17.0 or 18.0 from these files. Several (for example U+10D50–U+10D65, Garay) are from the versions after
15.1.0.

## Examples (added or removed, first 20 per table)

Simple lower (`Simple_Lower_Table`): `U+1C89 -> U+1C8A`, `U+A7CB -> U+0264`, `U+A7CC -> U+A7CD`, `U+A7CE -> U+A7CF`,
`U+A7D2 -> U+A7D3`, `U+A7D4 -> U+A7D5`, `U+A7DA -> U+A7DB`, `U+A7DC -> U+019B`, `U+A7DD -> U+0277`, `U+A7E2 -> U+027C`,
`U+AB6C -> U+AB4B`, `U+AB6D -> U+AB4C`, `U+10D50 -> U+10D70`, `U+10D51 -> U+10D71`, `U+10D52 -> U+10D72`,
`U+10D53 -> U+10D73`, `U+10D54 -> U+10D74`, `U+10D55 -> U+10D75`, `U+10D56 -> U+10D76`, `U+10D57 -> U+10D77`
(each `(none) -> target`).

Simple upper (`Simple_Upper_Table`): the inverses, for example `U+019B -> U+A7DC`, `U+0264 -> U+A7CB`,
`U+0277 -> U+A7DD`, `U+027C -> U+A7E2`, `U+1C8A -> U+1C89`, `U+A7CD -> U+A7CC`, `U+AB4B -> U+AB6C`, `U+10D70 -> U+10D50`.

Special upper (`Special_Upper_Table`): `U+1DF95 -> U+0053 U+0053` (added); `Special_Lower_Table` adds `U+1DF95 -> U+1DF95`.

`Cased_Table`: removed `U+0295`; added `U+0558, U+058B, U+058C, U+1C89, U+1C8A, U+209D, U+209E, U+209F, U+A7CB, …`
(272 in all; full list in the generated comparison).

`Case_Ignorable_Table`: removed `U+1171E`; added `U+0558, U+058B, U+058C, U+05C8, U+05C9, U+0897, …` (184 in all).

## Verification of the generated tables

- `tools/ucd/bin/ucd_generator` regenerates the 15.1.0 bodies byte-identically to anystring's committed file (after
  the unit rename), before the change to bracket aggregates.
- An independent Python check re-parsed the raw 18.0.0 `UnicodeData.txt`, `SpecialCasing.txt` (unconditional entries)
  and `DerivedCoreProperties.txt`, and matched the six generated tables exactly: 1508, 1525, 104, 104, 4797, 2890 entries.
  This check is not committed; it lives in the run history of this sub-lot.
