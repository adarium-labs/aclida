# Radix_Literals as Multi-Radix Front-End to Vaton

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-07-21
* Amends: ADR-0008 (integration path)

## Context and Problem Statement

ADR-0008 selected Vaton for SPARK-proven ASCII-to-number conversion. Vaton's
scope is intentionally narrow: it consumes decimal digit runs and produces a
`Vaton.Number` narrowed to the smallest fitting standard type. It does **not**
recognise C-style radix prefixes (`0x`, `0o`, `0b`) or Ada-style based
literals (`16#FF#`, `16#FF#E2`).

CLI tooling in this ecosystem routinely accepts numeric arguments in multiple
bases -- addresses, permission masks, bitfields, offsets. Requiring users to
convert every value to decimal before invocation, or forcing Aclida to grow
a bespoke radix parser, both erode the "safe by default" story that motivated
ADR-0008 in the first place.

How should Aclida gain multi-radix parsing without giving up Vaton's
verified value construction?

## Decision Drivers

* Preserve Vaton's SPARK guarantees for the value-construction path
* Match user expectations from other CLI ecosystems (clap-rs, click, cobra all accept `0x`)
* Keep `Aclida.Conversion`'s public API stable so downstream callers do not change
* Avoid duplicating radix parsing inside Aclida
* Support Ada-native based literals (`16#FF#`) for parity with Ada's own lexer

## Considered Options

* Grow a hand-rolled radix front-end inside `Aclida.Conversion`
* Extend Vaton upstream to recognise non-decimal literals
* Adopt the `radix_literals` library as a front-end layered on Vaton
* Accept the status quo (decimal-only) and document the limitation

## Decision Outcome

Chosen option: "Adopt the `radix_literals` library as a front-end layered on
Vaton", because it delivers the desired user-visible behaviour with a
one-line change in `Aclida.Conversion.Parse_String` and reuses Vaton's
verified value construction unchanged.

`Radix_Literals.Parse` owns sign handling, radix detection, digit
validation, underscore rules, and Ada based-literal parsing, then delegates
to `Vaton.Append` / `Vaton.To_Number` for the actual number construction.
Its return type is `Radix_Literals.Parse_Result`, whose `Ok` variant carries
a `Vaton.Number` -- so the existing `Vaton.Number_Kind` dispatch in the
`To_Integer` / `To_Long_Integer` / `To_Float` / ... functions works without
modification.

### Positive Consequences

* Every existing `Aclida.Conversion` caller silently gains `0x`, `0o`, `0b`,
  and `16#..#` support with no API break.
* Radix parsing lives in a focused, independently maintained library rather
  than as ad-hoc code in Aclida.
* The two-layer error model of `Radix_Literals` (syntax errors carry a
  1-based position, `Storage_Exhausted` is flagged as internal) is available
  to future callers that want richer diagnostics; existing callers see the
  same "failure" outcome via `Vaton.NaN` folding.
* Vaton stays as the single source of truth for value construction and
  smallest-type selection -- its SPARK proofs are unaffected.

### Negative Consequences

* One more direct dependency in `libs/common/alire.toml` and
  `aclida_common.gpr`.
* `radix_literals` v0.1.0 is not yet published on Alire; we consume it via a
  filesystem pin (`path = "../../../radix_literals"`) following the same
  convention already used for `anystrings`. This must be replaced with a
  registry version before Aclida ships publicly.
* Fixed-point conversion still goes through `To_Long_Float`, so based
  real literals (`16#F.8#`) are not accepted -- `radix_literals` v0.1.0
  explicitly excludes them.
* Modular targets are not covered by `Radix_Literals.Integers`; Aclida's
  own modular conversion continues to route through the general-purpose
  `Vaton.Number` path.

## Pros and Cons of the Options

### Hand-rolled radix front-end

* Good, because zero new external dependencies.
* Bad, because it duplicates work already done in `radix_literals`.
* Bad, because we would own the correctness and edge-case burden for hex,
  octal, binary, and Ada-based literals forever.

### Extend Vaton upstream

* Good, because it consolidates all numeric parsing behind a single
  SPARK-verified interface.
* Bad, because Vaton has an explicit non-goal here -- the maintainer already
  documented that radix parsing belongs in a front-end.
* Bad, because we cannot control the timeline of an upstream change.

### `radix_literals` front-end (chosen)

* Good, because the library was written explicitly to fill this gap
  ("the missing front-end that `vaton` explicitly does not cover").
* Good, because it returns `Vaton.Number` directly, so no adapter code is
  needed inside `Aclida.Conversion`.
* Good, because Vaton stays a transitive dependency -- no dep graph churn.
* Bad, because it is currently unreleased (v0.1.0, filesystem pin).

### Accept decimal-only

* Good, because zero code change.
* Bad, because it forces users to pre-convert every non-decimal value.
* Bad, because it puts Aclida behind clap-rs / click / cobra on a very
  visible ergonomic point.

## Integration Details

`Aclida.Conversion.Parse_String` now calls `Radix_Literals.Parse` on the
UTF-8 byte view of the caller's `String_Type` and folds any non-`Ok`
outcome into `(Kind => Vaton.NaN)` so downstream discriminant dispatch and
error signalling are unchanged.

`libs/common/src/aclida-conversion.adb` is the only unit that `with`s
`Vaton` and `Radix_Literals`; `vaton` stays a direct dependency because that
body names `Vaton.Number_Kind` and its literals when dispatching on the parsed
value. Two crates compile that unit: `aclida_common`, and `aclida_style`,
whose project compiles `../common/src` as one of its source directories
(`libs/style/aclida_style.gpr`, `Source_Dirs`). The dependency rule is
therefore:

* `aclida_common` and `aclida_style` declare both `vaton` and
  `radix_literals` in their `alire.toml`;
* every other crate gets them transitively and does not declare them:
  `aclida_cli`, `aclida_terminal`, `aclida_layout` and `aclida_reflow`
  through `aclida_style`, `aclida_docgen` through `aclida_common` and
  `aclida_cli`.

## Links

* `radix_literals` README (design motivation): local-only reference, the
  `README.md` of the `radix_literals` checkout pinned at
  `path = "../../../radix_literals"` from `libs/common/alire.toml`
  (upstream `https://github.com/adarium-labs/radix_literals`)
* Depends on: ADR-0008 (Vaton Integration)
* Depends on: ADR-0003 (SPARK Gold Target)
* Related to: FUNC-VAL-001, FUNC-VAL-006, FUNC-VAL-007
