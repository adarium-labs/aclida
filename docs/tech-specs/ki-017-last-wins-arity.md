# Tech Spec — KI-017: `Last_Wins` validates only the surviving occurrence

* Requirements: FUNC-PARSE-024 (amended), FUNC-PARSE-025 (amended, AC20–AC22)
* ADR: 0029 (amended 2026-09-29)
* Status: Draft (maintainer approves at the end of session S1)

## Problem

Step 7.6(b) of `Root_Command.Run_With_Argv` checks the per-occurrence arity
of every entry of the occurrence log, including the entries of a
`Last_Wins` option that a later occurrence replaced: `--pair a --pair b c`
(arity exactly 2) fails on `a` although only `b c` is kept.

## Framework survey

* clap 4: `overrides_with` / `args_override_self` removes the overridden
  matches before `num_args` validation; the value parser runs on every
  occurrence while parsing, so an invalid overridden value still errors.
* picocli: `overwrittenOptionsAllowed` keeps the last value; each value is
  converted on assignment (an invalid overridden value errors too).

## Design

* Step 7.4 (binding) is unchanged: every occurrence is still converted and
  validated when bound (`Bind_Option_Value`), then `Args.Reset` discards the
  earlier values under `Last_Wins`. Conversion errors of a replaced
  occurrence therefore remain reported (maintainer decision).
* Step 7.6(b): for an option whose effective policy
  (`Args.Effective_Occurrences (Reg_Arg, Root_Cmd.Default_Occurrences)`) is
  `Last_Wins`, only the LAST log entry of that option is checked with
  `Ari.Validate_Arity`; `Single` (at most one entry reaches this step) and
  `Repeatable` keep checking every entry.
* No public API change, no new msgid, no `.ads` change.

## Tests

* `Aclida_Option_Arity_Tests.Test_Every_Occurrence_Is_Validated`: the
  `Last_Wins` case becomes "only the surviving occurrence is validated".
* `Aclida_Occurrence_Policy_Tests`: AC20 (replaced short occurrence, no
  error), AC21 (surviving occurrence short, arity error), AC22 (conversion
  error of a replaced occurrence still reported).
