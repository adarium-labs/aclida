# Tech Spec — KI-024 (S1b part): duplicate positional names

* Requirement: FUNC-PARSE-028 (amended, AC5, Draft)
* Status: Draft (maintainer approves at the end of S1b)

## Scope

Maintainer decision (2026-09-29): S1b rejects two positionals of the same
name on one command. The clash between a user option and the built-in
`--help` / `--version` is deferred to S4 with KI-026: parsing is flat (one
token shape per spelling), so "`--version` root-only" needs per-level
lexing.

## Design

* Public predicate `Has_Duplicate_Argument (Root, Command_Id, Arg)` and a
  root-level overload `Has_Duplicate_Argument (Root, Arg)`: True when `Arg`
  is a positional and a positional of the same name is registered on that
  command; False for an option or flag.
* Precondition of both `Add_Argument` overloads:
  `Has_Declaration_Capacity (Root) and then not Has_Duplicate_Argument (…)`.
* Positionals registered through `Add_Option` (seen in `git_like_app`) are
  not checked; that example is fixed with KI-031 in S2.

## Tests

`Aclida_Declaration_Checks_Tests.Test_AC5_Duplicate_Positional_Rejected`.
