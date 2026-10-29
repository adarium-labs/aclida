# FG-8 conversion coverage audit

## Initial coverage fix

The fresh x86_64 `all-coverage` run at `8b6faa3` reports **40** non-exempted
violations in `aclida-conversion.adb`, rather than the task packet's 28.
The focused fixed-code run reports **14**, all outside `Round_Rational`.
No baseline or coverage exemption was changed.

The table uses **original** source line numbers and the exact obligation kinds
from GNATcoverage's text report. A grouped row applies to every listed line.

| Original lines | x86_64 obligations | Resolution |
|---|---|---|
| 234, 236, 237, 239 | Statements not executed | Test: exact half-subnormal and signed gradual underflow execute `Smallest_Subnormal`. |
| 272; 273, 274 | Decision TRUE absent; statements not executed | Test: a 50-place rational zero. Remove the impossible negative-integer-zero choice with `Assert (not Negative)`. Machine zeros retain the direct signed conversion. |
| 292; 293, 294 | Decision TRUE absent; statements not executed | Restructure: reject `Exponent >= Emax` in one place. The existing exact `2**128` overflow test exercises the rejection. Assert `Exponent < Emax` afterwards. |
| 308 | Decision FALSE absent | Remove the redundant top-exponent block. Its entry required `Exponent = Emax`; the asserted target relation `Emax > Mantissa` made this decision always TRUE. |
| 310 | Decision FALSE absent | Remove the same block: a magnitude in binade `Emax` necessarily exceeds `(2**Mantissa - 1) * 2**(Emax - Mantissa)`. The consolidated early rejection enforces the bound. |
| 320; 324, 325, 327, 328, 329, 331, 334 | Decision TRUE absent; statements not executed | Test: exact halfway, values above halfway of both signs, negative underflow, and odd/even subnormal ties. Correct the grid to `2**(Smallest_Normal - Mantissa + 1)` and precision to `Mantissa + Exponent - Smallest_Normal`. |
| 352; 353, 354 | Decision TRUE absent; statements not executed | Remove the impossible carry check at `Exponent = Emax`, after the consolidated rejection; assert `Exponent < Emax`. A carry from the actual top binade (`Emax - 1`) still reaches the subsequent range check. |
| 383 | MC/DC independent influence pair absent | Test: exact Float/Long_Float `Last`, its `Adjacent` predecessor, and `Last + 1`. The predecessor makes this condition FALSE independently of the top-scale condition. |
| 384 | MC/DC independent influence pair absent | Remove the redundant precision condition; assert `Precision = Mantissa` and `Exponent = Emax - 1` at that top scale and mantissa. |
| 390 | Decision TRUE absent | Remove the unreachable nonnegative scaling alternative: `Emax > Mantissa` fixes the top-binade divisor to `Den * 2**(Emax - Mantissa)`. |

The 14 retained x86_64 obligations are pre-existing debt, within the allowed
15-violation baseline: statements at 88, 440, 499, 526, 615, 706, 712, 721;
decision outcomes TRUE at 498 and 525, FALSE at 678; and MC/DC conditions at
502, 529, 667. They belong to integer-kind dispatch, invalid-format handling,
modular conversion, fixed-point dispatch, and the Long_Long_Float range-error
return. No new rounding obligation is left untestable or exempted.

## Platform comparison

On x86_64, Long_Long_Float has a 64-bit mantissa and Machine_Emax 16384;
on native arm64 it has a 53-bit mantissa and Machine_Emax 1024. Vaton's choice
of machine versus big-number representation therefore changes the paths.

The archived native common-suite baseline XML has 29 violations: unlike
x86_64 it already exercises `Smallest_Subnormal`, the `Precision <= 0` block,
and the early large-exponent rejection. It misses the FALSE result at 328,
the negative-zero-underflow sign at 329, and the nonzero-subnormal statement
at 331. The new tests cover these outcomes on both platforms.

The fresh native full-coverage result is **15** and its unrestricted coverage
gate passes. Native additionally misses the machine Long_Long_Float dispatch
at original lines 449 and 724; x86_64 additionally misses the Long_Long_Float
range-error return at 615. The other 13 retained obligations are shared.

Native GNATprove 15.1.0 (`-u aclida-conversion.adb --level=2 --report=all`)
proves all eight restructuring assertions in each of the three generic
instantiations: 24 proved assertions. Other checks in the unit remain
unproved; this is not a claim of blanket AoRTE proof.

## Correctness regression exposed by the tests

The old decimal `7.0064923216240853546186479164496e-46` is slightly **above**
`2**(-150)`, rather than exactly halfway to Float's smallest subnormal.
It remains tested, with the correct smallest-subnormal result. The exact tie
is now generated as `5**150 * 10**(-150)` and must round to zero. Separate
`1.5` and `2.5` subnormal-unit ties must both round to two subnormal units.
This exposes and fixes the former one-bit-too-fine subnormal grid.

## Evidence

Logs are under `/tmp/act-logs/`: `x86-coverage-all-before.log`,
`x86-coverage-after.log`, `x86-coverage-all-after.log`,
`native-coverage-all.log`, and `native-check-coverage.log`.
The x86 baseline and fixed focused results used the same retained act runner
container and GNATcoverage 26.2.1. The full workflow remains the release gate.

## Bounded-scaling re-review (2026-10-29)

The re-review found exponent-sized powers remaining in the initial fix.
Exponent comparison now right-divides the larger operand in chunks of at
most `Machine_Mantissa + 2` bits, retaining a sticky bit. Rounding uses
binary long division; comparing `R` with `Den - R` avoids doubling a large
remainder. Exact values above `'Last` are rejected from the unrounded
quotient and sticky bit. No denominator/mantissa product is constructed.
This also fixes a reachable capacity failure independent of the extended
top binade: left-scaling a maximum-width near-one numerator by the mantissa
width exceeded GNAT's limit, even though both original operands were valid.

For x86_64 Long_Long_Float, every constructed power has at most **67 bits**,
the rounded mantissa at most **65 bits**, and working integers stay within
the larger input width (at most **6,432 bits** on this runtime) or that
mantissa bound. The exponent is never used to materialize a power of two.

Both native arm64 and act x86_64 boundary probes construct `2**6431`
successfully and observe `Storage_Error` constructing `2**6432` in GNAT's
runtime. Its limit is 201 32-bit limbs. Thus neither the requested
`10**5000`/`2**20000` fixtures nor x86_64's 16,384-bit extended `'Last` can
exist as valid Big_Reals. [KI-043](../known-issues.md#ki-043--gnat-bignum-capacity-and-extended-floating-inputs)
records this accepted limitation and the public parser's allocation guard.

Direct valid-rational tests use 6,432-bit binary operands and up to 1,901-digit
decimal operands. Every float type checks ratios rounding exactly to 10,
1 and 0.5. All three types test exact `'Last`, its predecessor, `'Last + 1`,
an overflow carry and the middle of the top binade on arm64; Float and
Long_Float do so on x86_64. The extended x86_64 top binade is skipped before
fixture construction because it exceeds the measured runtime capacity.
The maximum-width `2**6431` and its reciprocal additionally exercise large
positive/negative exact scales in x86_64 Long_Long_Float; arm64 checks the
defined range failure and gradual underflow instead.

The public string overloads test `1e5000`, `1e-5000`, a 5,000-digit
mantissa, an overflowing exponent spelling and positive/negative oversized
based exponents for all three targets. Every case must return the existing
invalid-number-format result without an exception. Uppercase radix prefixes
and a hexadecimal `E` digit remain covered as valid values.

The final focused act gates pass: `unit-tests` in 489 seconds and `report`
in 2,036 seconds. The x86_64 conversion result is **14** violations; native
common-suite coverage remains **15**. Neither platform leaves an obligation
in the new parser guard or rational rounding algorithm. The unrestricted
x86_64 gate measures all 180 expected sources and finds no file grown.

The retained obligations use the final source lines below; they are existing
debt within the unchanged baseline, rather than new exemptions.

| Platform | Kind | Final lines |
|---|---|---|
| Both | Statement not executed | 140, 502, 561, 588, 822, 828, 837 |
| Both | Decision TRUE absent | 560, 587 |
| Both | Decision FALSE absent | 794 |
| Both | MC/DC independent influence pair absent | 564, 591, 783 |
| x86_64 only | Statement not executed (string LLF range-error return) | 677 |
| arm64 only | Statement not executed (machine LLF dispatch) | 511, 840 |

Evidence: `/tmp/act-logs/review-native-conversion.xml`,
`review-focused-conversion-x86.xml`, `bignum-bound.log`,
`bignum-bound-x86.log`, and the new focused/full act logs.

The parser budget has explicit counter bounds as loop invariants. Focused
GNATprove runs prove all of its arithmetic checks, the rational denominator
preconditions and division checks, and the selected mantissa initialization
checks (`review-guard-proof.log`, `review-round-contract-proof.log`). The
mantissa is initialized before error returns. The complete unit retains
other unproved checks; these results are not a blanket AoRTE proof claim.
