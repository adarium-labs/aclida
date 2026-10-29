# FG-8 conversion coverage audit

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
