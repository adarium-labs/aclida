# D-i — polarity-driven involvement (design note, Astra, 2026-11-26)

Status: **accepted by the human 2026-11-26** (study § 0.1). Work moved OUT of P7e to a dedicated lot right after the
closure of KI-048 (plan road-to-1.0.0, lot 1b). D-m (involvement capacity) is fixed in the same lot.
Source: Codex Astra advisor `9791671c` (read-only), after the P7e-9 finding (study § C.2) and Terra `500a5014`.

## Problem

ADR-0030 names in a constraint diagnostic the arguments "that make the condition true". `Collect_Involved` is only
called on the fired rule's condition; `And` collects both sides, `Or` only its true sides, `Not` nothing (null
default); leaves guard on presence; an absent typed leaf is `False`. So an absent option is never named, even when its
absence is what fires the rule (`not (--age < 18)` forbids `--nightclub` → today `'--nightclub' cannot be used here`).
Removing the presence guards alone changes nothing; making `Or` visit false sides would name `--age` in errors caused
only by `--vip` (wrong).

Correction to the initial finding: `Evaluate_With_Blocking` checks the effect for `True` **and `Unknown`**
(`typed_rules.adb:221`, `root_command.adb:8443`). The walk must start from the REAL ternary outcome of the condition,
not always "want true"; otherwise a failed conversion under `Not` would be reported as a false comparison.

## Witness table (F = definitely false)

| Condition | Witness of `True` | Witness of `False` |
|---|---|---|
| `Present(X)` | `X` present | `X` absent |
| `Absent(X)` | `X` absent | `X` present |
| Comparison, range, string predicate on `X` | `X`, by its value | `X` absent when presence is false; else `X` by its value |
| `And(L,R)` | both sides | the sides whose outcome is F |
| `Or(L,R)` | the sides whose outcome is `True` | both sides |
| `Not(X)` | witnesses of `X` for `False` | witnesses of `X` for `True` |
| `Always`, `Never` | none | none |

- `Absent(X)` is already a direct cause; treat `Absent(X)` and `Not(Present(X))` consistently.
- `Unknown` gives no true/false witness (`Not(And(Unknown, False))`: only the second operand explains). At an
  `Unknown` root keep the conversion diagnostic and the effect result without asserting the condition holds. The
  boolean `Evaluate` used by `Or.Collect_Involved` today is not enough: comparisons/ranges look at
  `Conversion_Failed` before presence.
- No `Xor` / `Implies` condition node (`Implies` builds `Present(Source) → Must_Have(Target)`, `Exactly_One` builds
  `Always → Must_Have_Exactly_One`); polarity applies to the condition part.
- String leaves (5 types, `Add_Value_Involvement`) inherit the default `Evaluate_Outcome` (ignores
  `Conversion_Failed`): test the present-without-typed-value path; align with llr_9_val.17 ternary semantics if
  reachable. `String_Equals` with `Negated` keeps its own presence test (not a mechanical `Not(String_Equals)`).

Implementers: concrete_conditions.ads `Present` 146, `Absent` 175, `And` 195, `Or` 230, `Not` 265, `Always` 292,
`Never` 310; typed_constraints.ads `Typed_Comparison_Condition` 139, `Typed_Range_Condition` 179;
types-constrained-strings.adb `String_Equals` 1541, `String_One_Of` 1614, `String_Length` 1713, `String_Pattern` 1844,
`String_Char_Set` 1978; test extensions `Recording_Condition`, `Opaque_Condition`, `Application_Condition`,
`Applied_Condition`, `Opaque_Inner`.

## API (human 2026-11-26: additive primitive; explicit exception to Q7/Q11)

New public primitive on `Condition_Interface` taking a polarity (`True`/`False`) and the context needed for the ternary
outcome. Default body delegates to the existing `Collect_Involved` for `True` and gives no witness for `False`, so
application conditions compile and behave as today. Library leaves and composites override it. Effects keep their own
contract. Do not re-evaluate short-circuited user predicates (evaluation is observable, `Recording_Condition`): reuse
the outcomes of visited nodes; an opaque short-circuited extension gives no witness (state it in the contract).

New role `Role_Absent` (condition-side absence; `Role_Missing` stays the effect-side "add this" role). No
`Role_Value_Mismatch`.

## D-m — involvement capacity (fixed in the same lot)

`MAX_INVOLVED = 16`, `Add` silently drops beyond it, and the root adds the effect after the condition: 16 condition
witnesses can drop the only forbidden target and change the diagnostic. Replace by a collection without arbitrary cap,
deduplicated by (handle, role), iterated directly by the renderer (or a bound derived from the registered arguments
and roles with a provable invariant). Test the 16th AND the 17th contribution followed by an effect. Stored texts in
`String_Type`.

## Rendering (root_command, SPARK Off)

| Rule and invocation | Proposed line | Spans |
|---|---|---|
| `Not(age < 18)` forbids `nightclub`, `app --nightclub` | `error: when '--age' is absent, '--nightclub' cannot be used` | primary on `--nightclub` |
| same, `app --age 30 --nightclub` | `error: when not ('--age' < '18'), '--nightclub' cannot be used` | primary `--nightclub`, secondary `30` |
| `Not(Present(config))` requires `profile`, `app` | `error: when '--config' is absent, '--profile' is required` | one primary insertion for `--profile` |
| `Not(Present(a) and Present(b))` forbids `publish`, `app --a --publish` | `error: when '--b' is absent, '--publish' cannot be used` | primary `--publish`; `--a` does not explain the false `And` |
| `Or(age < 18, vip)` forbids `nightclub`, `--vip --nightclub` | unchanged: `'--nightclub' cannot be used with '--vip'` | unchanged |

- Keep the structure up to text production (a list of names cannot rebuild a negation). Never restate the rule as
  "both must be absent". Fix `Rule_Text.Implied`: `Present(X) and Not(X < 18)` must not elide `Present(X)`.
- Effects: `Must_Not_Have` primary on first forbidden in argv order (D-c), others + locatable witnesses secondary;
  `Must_Have` / `Must_Have_One` one insertion per rule, insertion primary for value / absence-only causes (D-d);
  `Must_Have_Exactly_One` conflict list excludes condition witnesses; `Fail` follows D-e
  (`when {0}, the command line is not allowed`), absence-only `Fail` may have no span; `And_Effect` / `Or_Effect`
  keep the failed effect's structure; `With_Message` keeps the custom line, primary computed independently of
  `Condition_Shown` (D-d), absent cause not named by the custom text → factual note.
- A true absence has no span and no provider note; an environment value is present WITHOUT token (keeps its name and
  provenance, `Typed_Name_Of`). Filter primary candidates before ranking (`Last_Token_Of = 0` = no token). Value span
  builder for every value operand, secondary included.

Catalogue: reuse (context `error`) `'{0}' is absent`, `not ({0})`, `when {0}, {1} cannot be used`,
`when {0}, {1} is required` (+ plural, `one of`). Pass an UNQUOTED name to `'{0}' is absent` (`Typed_Name_Of` already
quotes). NEW msgid: `'{0}' is absent` in context `note` (With_Message factual note; one note per witness). A
translatable conjunction pattern only if the main line synthesises conjunctions. `regen_pot.sh` then `--check`.

## Frameworks

All name the argument to provide or the arguments actually in conflict; none names an absent argument as the cause
(clap `required_unless_present` validator.rs:302/312/369 adds the REQUIRED id, the cause stays implicit; cobra
flag_groups.go:161/183/204; picocli CommandLine.java:10859-10873; cliffy depends/conflicts tests; oclif
dependsOn/exclusive; commander command.js:2004/2027/2115; click core.py:2436; optparse-applicative Extra.hs:246).
Aclida-specific improvement.

## Requirements, verification, split (3.5-6 d)

1. Contract (0.5-1 d): llr_9_val.4 (positive and negative witnesses, same criterion for comparison and range),
   llr_9_val.17 (Unknown and short-circuit), llr_15_diagnostics.7 (text, absent cause, With_Message), ADR-0030
   amendment (incl. its promise on extensions); validate-reqs, trace-check.
2. Evaluation and collection (1.5-2.5 d): polarity, ternary outcomes, double negation, 5 string leaves, opaque
   extensions, condition/effect separation, capacity (D-m); unit tests, stmt+mcdc of the new branches.
3. Rendering and integration (1.5-2.5 d): `Root.Run` tests with exact output/spans/help, `.pot`, public reference,
   CHANGELOG `[Unreleased]`, standard + wide + uxstring, e2e, ratchet.

Discriminating acceptance tests: the two `Root.Run` cases under `Not`; `Or` with `--vip` only still omits `--age`;
`Not(And(Unknown, False))`; `Unknown` root with failed effect; direct `Absent`; double negation; declared default;
environment value without token; `With_Message` with primary insertion; two forbidden in reverse order; the 17th
contribution followed by an effect; an extension with counted evaluation (short-circuit). Keep positive-exclusion and
unconditional-forbid outputs as non-regression witnesses.

Proof: root is Off; condition interfaces, concrete conditions and typed constraints are `SPARK Status: N/A`; strings
spec On / body Off. Oracle: coverage of Off bodies, no regression of proved targets, AoRTE proof of any new On unit.
No clamp, no Assume, no capacity guard that silently drops a target.
