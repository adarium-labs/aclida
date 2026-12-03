# Unicode Character Database 18.0.0 — case data

Unicode data files used by `tools/ucd/ucd_generator` to generate
`libs/common/src/aclida-utf_8-ucd_case_tables.ads/.adb`. Fetched on 2026-12-03 from the versioned
URLs (never `.../latest/`), unmodified.

| File | Source | SHA-256 |
|---|---|---|
| `UnicodeData.txt` | https://www.unicode.org/Public/18.0.0/ucd/UnicodeData.txt | `0736451de439ae7baf1425136617da495e09ee5afbe6e394374db7009ea08950` |
| `SpecialCasing.txt` | https://www.unicode.org/Public/18.0.0/ucd/SpecialCasing.txt | `8538dea57c184f1ef3783885ea79677b10f6efa06423717157e63712f14d1ad2` |
| `DerivedCoreProperties.txt` | https://www.unicode.org/Public/18.0.0/ucd/DerivedCoreProperties.txt | `09c928886a178fcafd93c29e4bd59073a058e5a100b716d425cb563ab50f68c9` |
| `LICENSE.txt` | https://www.unicode.org/license.txt | `e7a93b009565cfce55919a381437ac4db883e9da2126fa28b91d12732bc53d96` |

Used for: simple upper/lower mappings (`UnicodeData.txt`, fields 12 and 13); unconditional full mappings and the
`Final_Sigma` entry (`SpecialCasing.txt`); `Cased` and `Case_Ignorable` (`DerivedCoreProperties.txt`).

Version: Unicode 18.0.0 (UCD 18.0.0), the version of `Aclida.UTF_8.UNICODE_VERSION` and of the umwi tables
(`tools/ci/siblings.txt`). Keep `data/15.1.0/` for comparison; add a new directory rather than editing these files.
