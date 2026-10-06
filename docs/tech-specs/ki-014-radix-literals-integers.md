# Tech Spec — KI-014: radix literals for integer and modular values

* Requirement: FUNC-VAL-016 (new, Draft)
* ADR: 0021 (Radix_Literals front end) — applied to integer kinds
* Status: Draft (maintainer approves at the end of session S1)

## Problem

`Aclida.CLI.Types.Constrained.Integers` / `.Modular` parse with
`T'Wide_Wide_Value` (via `Numeric_Conversions`): Ada based literals pass,
C-style prefixes do not (`--checksum 0xCAFEBABE` → `Invalid modular value`),
while floats and fixed-point already use `Aclida.Conversion`.

## Framework survey

* clap: `value_parser!(u32)` is decimal only; hex needs a custom parser
  (`u32::from_str_radix`).
* click: `IntParamType` decimal; `int(x, 0)` recipes for prefixes.
* picocli: `Integer.decode` accepts `0x`/`#`/`0` prefixes for numeric types.

Accepting prefixes by default (picocli-like) is the maintainer decision
(Q-014-1).

## Design (maintainer decisions 2026-09-29)

* `Aclida.Conversion` (libs/common) gains two generics,
  `Signed_Conversion (Integer_Type is range <>)` and
  `Modular_Conversion (Modular_Type is mod <>)`, returning
  `Aclida.Results` values, exception-free.
* Shared body helper `Parse_Integer_Literal`: trims leading/trailing spaces
  (T'Value tolerance), `Radix_Literals.Parse`, then folds every Vaton integer
  kind (`Integer`, `Long_Integer`, `Long_Long_Integer`, `Big_Integer`) into a
  `Big_Integer`; real kinds are `Not_An_Integer` (`1e3`, `8.0` rejected).
* Exact range check with `Big_Integers.In_Range` against `T'First/T'Last`
  through `Signed_Conversions` / `Unsigned_Conversions`, so a `mod 2**64`
  type covers its full range and a negative literal never wraps.
* The two CLI bodies instantiate the generic and route their three
  `Try_Value` call sites (option, argument, environment variable) through it;
  environment and provider values reach the same `Add_Value_From_String`.
  `Numeric_Conversions` keeps `Image` (help stays decimal).
* Diagnostics unchanged (`Invalid integer/modular value`).

## Tests

* libs/common: `Generic_Integer_Test_Case` (forms, ranges, mod 2**64,
  non-integers, spaces).
* libs/cli: `Aclida_Radix_Literal_Tests` (FUNC-VAL-016 AC1–AC10).
