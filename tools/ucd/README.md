# tools/ucd — generated Unicode case tables

`libs/common/src/aclida-utf_8-ucd_case_tables.ads/.adb` (unit `Aclida.UTF_8.UCD_Case_Tables`) are generated from the
Unicode Character Database (UCD) files in `data/<version>/` by `ucd_generator`. They are committed. Do not edit them by
hand. Ported from the `anystring` crate (see `libs/common/src/aclida-utf_8-anystrings_provenance.README.md`).

They provide:

- the simple lower-case and upper-case mappings (`UnicodeData.txt`, fields 12 and 13), used by `Simple_Lower` and
  `Simple_Upper` (`Aclida.UTF_8.Simple_Case`);
- the full lower-case and upper-case mappings (`SpecialCasing.txt`, unconditional entries), used by the full mapping of
  `Aclida.UTF_8.Case_Mapping`;
- the `Final_Sigma` entry and the `Cased` and `Case_Ignorable` properties (`DerivedCoreProperties.txt`), used for the
  Final_Sigma rule.

The tables are root locale only. The language-specific `SpecialCasing` conditions (`lt`, `tr`, `az`) are not generated.

The current version is **Unicode 18.0.0**, the same as `Aclida.UTF_8.UNICODE_VERSION` and the umwi tables. The gate
`tools/check_unicode_version.sh` fails when they differ.

## Layout

| Path | What |
|---|---|
| `alire.toml`, `ucd_generator.gpr` | the generator as an Alire crate with no dependencies (`alr build`) |
| `src/ucd_generator.adb` | parses the UCD files and writes the two generated files |
| `regenerate.sh` | builds the generator and regenerates `libs/common/src/` for a data version (default 18.0.0) |
| `data/15.1.0/` | UnicodeData, SpecialCasing, DerivedCoreProperties (unmodified), the Unicode License v3 and a README with source URLs |
| `data/18.0.0/` | the same files for Unicode 18.0.0, fetched from the versioned URL, with SHA-256 hashes in its README |

## Regenerating

```sh
tools/ucd/regenerate.sh            # VERSION defaults to 18.0.0
tools/ucd/regenerate.sh 15.1.0     # another data directory
```

The script runs `alr build` in `tools/ucd` (the Alire toolchain) and then the generator. The output is deterministic:
after regenerating unchanged data, `git diff --exit-code libs/common/src/aclida-utf_8-ucd_case_tables.ads` and
`.adb` must be clean.

The generator checks that every table is strictly ascending (it sorts the `SpecialCasing` tables, which are grouped by
script) and that there is exactly one `Final_Sigma` entry. It stops with an error otherwise.

## Changing the Unicode version

1. Fetch `UnicodeData.txt`, `SpecialCasing.txt` and `DerivedCoreProperties.txt` from the **versioned** URL
   `https://www.unicode.org/Public/<version>/ucd/` (never `.../latest/`) into `data/<version>/`, and
   `https://www.unicode.org/license.txt` as `LICENSE.txt`. Write a README there like `data/18.0.0/README.md`.
2. Run `tools/ucd/regenerate.sh <version>`. The version is taken from the directory name and written into the generated
   files.
3. Update `Aclida.UTF_8.UNICODE_VERSION` and the umwi record in `tools/ci/siblings.txt`, or the gate
   `tools/check_unicode_version.sh` fails.
4. Run the gate: build `libs/common` and `libs/style`, the tests, and `tools/prove.sh` on the proved units.

Keep the old `data/` directories; do not overwrite them.

## Verification

- **15.1.0** (earlier, against the VSS 26.2 tables, a dependency of anystrings' vss backend only): for every scalar value
  outside the surrogates, the generated simple and full mappings equal VSS's `Get_Simple_Lowercase_Mapping`,
  `Get_Simple_Uppercase_Mapping`, `Get_Lowercase_Mapping` and `Get_Uppercase_Mapping`, and the full transform equals
  VSS's `To_Lowercase` and `To_Uppercase` on strings with word-final, initial and isolated capital sigma. No difference
  was found after the table sort in the generator was fixed.
- **18.0.0**: the six tables were checked against an independent parse of the raw `UnicodeData.txt`,
  `SpecialCasing.txt` and `DerivedCoreProperties.txt` (entry counts and entries). See
  `workflow/utf8-string-type/u2-ucd-18-diff.md`.
