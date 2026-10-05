# Tech Spec — KI-016: declaration checks at registration

* Requirements: FUNC-PARSE-028 (new, Draft), FUNC-PARSE-027 (amended:
  "Consistent spellings", AC8), REQ-IRJSON-001 (comment: feed capacity 70)
* Status: Draft (maintainer approves at the end of session S1)

## Problem

A same-named option/flag pair with different token shapes was reported only
by `Run` (`Internal error: conflicting declarations …`, `Exit_Internal`),
and a registration past the 64-entry `Custom_Args` table was dropped
silently (the built-ins added by `Run` could be lost the same way).

## Framework survey

* clap: `debug_assert` on the command tree at build time
  (`Command::debug_assert`, panics on duplicate/conflicting args in debug
  builds) — a programming-error check, not a user error.
* picocli: `DuplicateOptionAnnotationsException` when the model is built.

Both reject at declaration time, as a developer error.

## Design (maintainer decisions 2026-09-29)

* Precondition, not a registration status; no exception in the body.
* Public: `MAX_DECLARATIONS : constant := 64`,
  `Has_Declaration_Capacity (Root)` (`User_Count < MAX_DECLARATIONS`),
  `Has_Conflicting_Declaration (Root, Arg)` (any registered entry for which
  `Spellings_Conflict` holds; False for a positional).
* Pre: `Add_Argument` (2 overloads) capacity; `Add_Flag` (2) `Flag /= null`
  and capacity and no conflict; `Add_Option` (2) capacity and no conflict.
* Private: `BUILTIN_DECLARATIONS : constant := 6` (help path, completion
  shell, `--install`, `__complete` words, shortcut add/remove);
  `Max_Custom_Args = MAX_DECLARATIONS + BUILTIN_DECLARATIONS`;
  `Custom_Args_Record.User_Count` counts application registrations only.
  Built-ins keep their defensive `Count < Max_Custom_Args` test.
* `Spellings_Conflict (A, B)` is extracted from `Build_Option_Definitions`,
  which keeps the run-time guard (assertions disabled, built-in clashes).
* `Command.Serialization.Max_Registry_Args` follows `Max_Custom_Args` (70).

## Tests

`Aclida_Declaration_Checks_Tests` (AC1–AC4); the old run-time AC8 test of
`Aclida_Option_Level_Binding_Tests` is replaced by AC1.
