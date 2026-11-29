# Option Occurrence State, Value Source and the No-Copy Registry Queries

* Status: accepted
* Deciders: Project maintainers (human decisions D1–D15, recorded 2026-11-15 in `workflow/t3-8/study.md` § H and § 9b); the cross-review record is in § Considered Options
* Date: 2026-11-15; amended 2026-11-29 (ADR-0044)
* Amended by: ADR-0044 (§ Decisions: the occurrence state, the value source and the multi-occurrence values are stored
  in the arena slot)
* Extends: ADR-0015 (the state and the source are read from the captured handles; no name or index lookup is added), ADR-0029 (the occurrence policy decides which occurrence the state describes)
* Constrained by: ADR-0003 (verification ladder; explicit `SPARK_Mode => Off` boundaries), ADR-0006 (`String_Type` only), ADR-0010 (result types), ADR-0041 (conversion failure as a result)
* Related: ADR-0036 (help extension facade; the `Root_Command.Internal` copy-out seam that this ADR keeps)
* Requirements: FG-1 (`workflow/track2-review-campaign/plan.md:98`), KI-037 (`docs/known-issues.md`), T3-8 and T3-10 (`docs/plans/2026-10-31-track3-spark-prep.md`)

## Context and Problem Statement

The public accessors of the CLI library have two problems. The state of an option occurrence cannot be expressed, and the registry is returned by value. The first is about what an occurrence is and where its value came from; the second is about the size of a return value.

**FG-1: the occurrence state is not expressible.** An option value can be absent, empty (`--opt=`), bare (`--opt` with no value token) or given (`--opt v`). Three accessors disagree:

* `AST.Get_Option_Value` (`libs/cli/src/aclida-cli-parsing-ast.adb:165-177`) returns `""` for absent, empty and bare alike, and returns the first occurrence whatever the occurrence policy. It has no production caller; its 26 call sites are tests.
* The captured `Argument_Access` handle follows the policy: under `Last_Wins` it reports the last occurrence, and a bare occurrence is bound to the declared implicit value.
* The context accessor `Get_Option` returns the first occurrence even under `Last_Wins`, so it disagrees with the handle.

The parser already carries the three states (`Parsed_Option.Has_Value`, `Values`), so the fix does not need a parser change. What is missing is a state on the handle and in the context, and a rule for the source of the bound value.

**KI-037: the registry is copied by value.** `Root.Get_Registry` returns `Command_Registry` by value. The registry is a bounded vector of 256 commands of 100 `Option_Def` each, about 8.9 MB under the `vss` backend. The help path no longer takes that copy: `Root_Command.Internal.Copy_Registry` assigns the registry in place, and the help builder frame measures **38,592 B**, down from 9,108,448 B (GNAT 15.2.1, study § 3). Public callers still copy. `Get_Registry` has no production caller; its 6 call sites (4 test files) are tests, and a caller that passes the result straight into an argument gets a 9,000,016 B temporary. The test scripts still source `tools/stack_limit.sh` to raise the stack limit for the examples. In 47 sampled example invocations under an 8 MiB stack, with the helper not sourced, there is no `STORAGE_ERROR` (45 exit 0; two exit non-zero by design, study § 3.3). That sample does not cover every shipped path, so the helper stays until the test-suite and proof checks pass without it.

The questions this ADR answers:

1. What does a counted option occurrence look like on the handle and in the context, and which occurrence does it describe?
2. Which source (command line, environment, provider, default) produced a bound value, and does a bare command-line occurrence block the lower sources?
3. Which registry access does the public API expose, so that no caller receives a copy of the registry?

## Decision Drivers

* **No ambiguity between absent, empty and bare.** Callers must be able to test the three states without comparing strings.
* **One occurrence rule.** The state, the value and the source describe the same occurrence, the one the occurrence policy selects (last under `Last_Wins`, first under `Repeatable`).
* **Agreement across the accessors.** The handle and the context give the same answer for the same occurrence.
* **No run-time error by design (AoRTE).** The new contracts are provable, or the one unprovable call is a registered boundary.
* **No by-value registry in the public API.** No public function returns or exposes the registry.
* **Framework alignment.** The choices follow the reference frameworks where they agree (`workflow/t3-8/frameworks-presence.md`, commit `7035cdcd`; § Framework alignment).
* **Pre-release.** Public API changes are accepted without a deprecation cycle (AGENTS.md). Commits do not carry `!` or breaking-change footers.

## Decisions

The numbers are those of the study (§ H). Each decision is recorded once here; the lot that implements it is named in § Consequences.

**Occurrence state (D1, D8, D9, D15)**

* **D1 (FG-1, handle).** Each `Argument_Access` gets a per-occurrence state `Value_State = Absent | Bare | Empty | Given`. It describes the raw occurrence that counts: the last one under `Last_Wins`, the first under `Repeatable`, the same rule as `Get_Value`. `Bare` is an occurrence without a value token, whether or not an implicit value is declared. `Is_Set` and `Get_Value` are unchanged. The state describes the occurrence, not each value of a delimiter-split or multi-implicit-value occurrence. No `Required_Value` function is added in this round.
* **D8 (Q15).** Under `Last_Wins`, a bare occurrence without implicit value resets the option: `State = Bare`, `Is_Set = False`, `Get_Value = ""`.
* **D9 (Q16).** `Flag_Access` also exposes `State`, restricted to `Given | Absent`.
* **D15 (positionals).** A positional argument has `State = Given` when supplied, `Empty` when supplied as `""`, and `Absent` when not supplied. `Bare` cannot occur for a positional. For a positional that takes several values, the state follows the first supplied value.

**Context entries (D2, D10)**

* **D2 (context).** (i) On a `Last_Wins` replacement, the superseded `Ctx.Options` entries of that declaration are removed, so `Get_Option` and `Get_Option_Chain` see the last occurrence. (ii) `Option_Result` carries the same state. This is a public behaviour change, accepted pre-release.
* **D10 (Q13).** A bare occurrence without implicit value is visible in the context: `Found = True`, `Value = ""`, `State = Bare`. For command-line occurrences, `Found` is equivalent to `State /= Absent`.

**Source (D11, D12)**

* **D11 (Q14).** Two orthogonal accessors, not one merged enumeration. `State` describes only the command-line occurrence. `Source` says where the bound value came from. The code already has this axis: `Aclida.CLI.Value_Source.Value_Source = CLI | Environment | Configuration_Provider | Default | Unset`, read by `Get_Value_Source` (`libs/cli/src/aclida-cli-arguments.ads:687`). No new type or accessor is added. `Unset` is the existing name for "no value bound". Flags carry `Source` too. Environment, provider and default values keep `State = Absent`.
* **D12 (Q20).** A command-line occurrence, bare without implicit value included, blocks the environment, provider and default fills. Its result is `State = Bare`, `Is_Set = False`, `Get_Value = ""`, `Source = CLI`. This is a behaviour change. `Source` is `CLI` and not `Unset`, because `Unset` would let the environment fill the occurrence, and keeping `Unset` while checking `State` in the fill guards would split "what decided" from "what was bound" for no gain.

**Context result (D13, Q19)**

* **D13.** The context stays command-line only. Environment, provider and default values are never mirrored into `Ctx.Options`; they are read with their `Source` from the handle through `Get_Value_Source`. `Option_Result` becomes a private type, with public expression functions `On_Command_Line (R) is (State (R) /= Absent)`, `Has_Bound_Value (R)`, `State (R)`, `Source (R)` and `Get_Value (R)` with `Pre => Has_Bound_Value (R)`. The stored `Found` component disappears, since `On_Command_Line` is the `Found` of D10. The fields are private and a `Type_Invariant` rejects inconsistent states, so no illegal combination can be built. Level-aware visibility of environment and provider values is deferred to LEVEL-AWARE-CAPTURED-OPTIONS (ADR-0015).

**Proof and boundary (D14)**

* **D14 (Q21).** `Record_Occurrence` keeps its precondition (`Consistent_Occurrence`). It is not made total. The call from the non-SPARK `Mirror` shim is checked at run time under `-gnata` and is registered as a boundary in `docs/proof/boundaries.md` in lot L4.

**Registry (D3, D4, D5, D6, D7)**

* **D3.** `AST.Get_Option_Value` is deleted. Its 26 test call sites move to tree nodes or to handles. No occurrence-index API is added.
* **D4 (KI-037, T3-10).** Targeted public queries: `Has_Root (Root)`, `Command_Count (Root)` and `Get_Command (Root, Id)` returning one `Command`, together with the existing `Is_Topic_Command`. The registry is never returned or exposed. `Root_Command.Internal` stays the private copy-out seam of the help builder, documented as the only internal path. That is the T3-10 decision; the seam is not absorbed by the new queries.
* **D5.** `Root.Get_Registry` is removed, not deprecated.
* **D6.** Lot L6 moves the test registry locals (125 declarations in 15 test files) to the heap or to the queries. Then `libs/cli/tests/scripts/run-all-backends.sh` and `tools/run_e2e.sh` stop sourcing `tools/stack_limit.sh`, proven with the default 8 MiB stack on the five backends. `tools/prove.sh` keeps its source only if the `libs/cli` GNATprove check under 8 MiB fails (measured in the lot, not assumed).
* **D7.** The 1.94 MB `Section_Group` `Swap` (`help-builder.adb:300, 314`) is fixed in lot L7: sort by index or keep the groups on the heap, with the group order unchanged. **Implemented (lot L7, 2026-11-17):** `Sort_Groups_In_Place` keeps its algorithm and swaps through one heap scratch element (`Swap_Groups`), allocated on the first move and freed on every exit path; the group order is unchanged.
* **D20a (lot L6, human decision 2026-11-16).** `Command_Registry` is default-initialised to the empty registry (`Root_Id := No_Command`), and `Create_Registry` is removed: no public or internal function returns a registry by value.
* **D20b (lot L6).** Tests hold a registry in `Aclida_Registry_Test_Support.Scoped_Registry`, a limited controlled holder that allocates on the heap and frees in `Finalize`. A test declares `Holder : Scoped_Registry; Reg : Command_Registry renames Holder.Ref.all;`. A helper that builds a registry returns the holder, not the registry.

**Optional-value options without implicit values (D16, lot L3b)**

* **D16 (study § H, fifth amendment).** An optional-value option may declare zero implicit values. A bare occurrence of it then binds nothing.
* **D16a (API, option A).** `No_Implicit_Values` is one constant per typed family (six), accepted by the implicit-value overloads C and D. The optional-value fact is stored in its own field, not derived from the implicit count: an option with zero implicit values stays optional, so `--opt next` leaves `next` as an operand. A bare occurrence with no implicit value is exempt from the per-occurrence arity check. `Option_Arity` and `Aclida.CLI.Arity` are unchanged.
* **D16b (`Required`).** `Required => True` is satisfied by presence: a bare zero-implicit occurrence satisfies it although nothing is bound.
* **D16c (`Repeatable`).** `--opt --opt=a` gives the values `[a]` and `State = Bare`. The first occurrence decides the state (D1). A bare zero-implicit occurrence contributes no value.
* **D16d (IR).** `x-aclida-implicit-value` is emitted whenever at least one implicit value is declared, even `""`. An absent member means no implicit value.
* **D16e (context).** The bare zero-implicit occurrence is recorded through `Record_Occurrence` (`State = Bare`, `Has_Value = False`, no text). `Mirror` has no separate `With_Value` path for it.
* **D16f (help).** Help shows the optional-value syntax `[=<X>]` only, with no extra text and no new message.
* **D16g (record).** D16 and D16a–f are recorded here, and ADR-0031 § 2 is marked as amended.
* **D16h (typed accessors, human decision 2026-11-16).** The typed accessors of the six families (`Has_Value`, `Value_Count`, `Get_Value`, `Get_Values`, `Has_Typed_Value`) fall back to the declared default only while no command-line occurrence is counted (`State = Absent`). A bare occurrence with no implicit value gives `Has_Value = False` and `Value_Count = 0`, with no default, as clap does: a default applies to an absent argument only. The decision is centralised in `Aclida.CLI.Arguments.Uses_Declared_Default`. KI-009 is unchanged for absent options, and `Get_Default_Value*` and `Default_Count` keep reporting the declaration.

## Considered Options

### Occurrence state (FG-1)

* **A1, the state on the captured handle (chosen, D1).** Per-occurrence, set once by the binder. Callers test the state; the value and the source keep their accessors.
* **A2, a required-value function (parked, D1).** `Required_Value (Argument_Access)` would return a failure when no value is bound. It answers a different question (is a value present?) and would add a failure for absence where no caller asks for one. A bare occurrence with an implicit value succeeds; without one it fails. Not built in this round.
* **A3, an occurrence-index API (rejected, D3).** It would require a `Pre`-based index into the occurrence list, which the AoRTE driver rules out, and it would duplicate the handle.

### Source and the context result (Q19, Q20)

* **Option (1) of Q19, keep the context as it is.** The bound value of an environment, provider or default entry stays out of the context, and `Option_Result` covers command-line entries only. Accepted in D13 for the context; the source of the other values is read from the handle.
* **Option (2) of Q19, mirror the non-CLI sources into the context.** Rejected for this round. It would change `Found` for those values and require D10 to read `Found ⇔ State /= Absent or Source /= Unset`.
* **Q20 option (1), a bare occurrence does not block the lower sources.** Rejected (D12). It is the behaviour today, and it lets the environment fill an occurrence the user supplied.
* **B, two stored booleans beside the value (the idea of the human review round).** Rejected. It duplicates `State`, and two stored flags can disagree; the private type with a `Type_Invariant` (D13) makes the disagreement unconstructible.
* **C, the private `Option_Result` with derived expression functions (chosen, D13).**

**Cross-review record.** Terra and GLM (neuralwatt/glm-5.3) each ranked option C first and option A second. Gemini could not run (expired key), so it gave no ranking. The review round's option labels are kept with the review record, not in this repository; the ranking is recorded here as the reviewers reported it.

### Optional values without implicit values (D16)

* **A, `No_Implicit_Values` with a stored optional-value fact (chosen, D16a).** One explicit constant per family, accepted by the implicit overloads. The arity minimum of `Option_Arity` is unchanged.
* **B, dedicated overloads without an implicit parameter (rejected).** Three per family, 18 in all. A forgotten `Implicit_Value => …` would compile and silently declare zero implicit values, which removes the ADR-0031 safeguard. B′, which keeps the safeguard, costs the same 18 overloads for no gain over A.
* **C, arity minimum 0 for optional-value options (rejected).** It is not a spelling variant: it changes which attached values are accepted. Step 7.6 validates every occurrence against the one declared arity, so a minimum of 0 would also accept `--pair=a` for `Exactly (2)`. It would also reopen the KI-008 reasoning of ADR-0031 § 1.

### Registry access (KI-037)

* **B1, a generic in-place seam (rejected).** A generic procedure that gives a caller in-place access to the registry. The no-copy result depends on GNAT passing `in` records by reference, which is an implementation choice measured only on GNAT 15.2.1. The seam would also expose the whole registry to every adopter, which D4 rules out.
* **B2, targeted public queries (chosen, D4).** `Has_Root`, `Command_Count`, `Get_Command (Root, Id)` and `Is_Topic_Command`. No registry result is returned, so the frame size does not depend on the compiler's by-reference choice.
* **B3, an access-to-constant view (rejected).** `function Registry_Ref (Root) return access constant Command_Registry`. The reference is invalidated by `Add_Command` and dies with `Root`, and the registry is exposed. Not measured with a spike, since it is rejected on the exposure and lifetime grounds.

### Proof scheme (§ 4 of the study)

The round-2 scheme put the facts into the postcondition of `Record_Occurrence`. That is not enough: a postcondition describes one call, and a later read of the vector element carries no such fact, and the vector is publicly writable. The chosen scheme carries the facts in the type of the stored element:

* `Recorded_Option` is a predicate subtype of `Extended_Option` (`Is_Recorded`), and it is the element type of `Execution_Context.Options`. Every element satisfies the predicate by type.
* `Make_Occurrence` is the one constructor, with the precondition `Consistent_Occurrence`, which excludes every inconsistent combination of (`State`, `Is_Flag`, token presence, token text, continuation).
* `Is_Continuation` is a fact of its own, because `Mirror` records one entry per value and a later entry of an `Empty` occurrence can carry non-empty text.
* `Option_Result` has a `Type_Invariant`: absent means nothing bound, no text and `Source = Unset`; a counted occurrence means `Source = CLI`; `Empty` and `Given` mean bound; `Empty` means empty text; not bound means empty text. `Bare` has no clause on `Bound`, because the entry cannot see whether implicit values were declared. The claim is narrowed to that.

**Spike (2026-11-15, not committed, under `/tmp`).** GNATprove 15.1.0 with GNAT 15.2.1, level 2, provers cvc5, z3 and altergo, timeout 30 s: every check in the spike units was proved, including the invariant at both return paths of the lookup, the predicate at the constructor return and at `Append`, the `Record_Occurrence` precondition at a SPARK caller, and the loop invariants of `Remove_Entries`. Three negative controls fail as expected: appending a hand-built entry with `Occurrence = Empty` and no value fails the predicate check; the round-2 shape fails the invariant check, which reproduces the round-2 defect; removing the `Is_Continuation` skip fails the invariant check. The three unproved checks of the run are in sparklib's own `float_arithmetic` lemmas.

**Limits of the spike.** The spike models `String_Type` with a record that has a `Length` component, and it does not model the `Hold` or ownership shape of the `vss` backend. Lot L4 re-runs the proof on the real units, and its gate is "no new unproved checks" on the diff against the baseline. The invariant check is discharged with the body-local `To_Option_Result` and `Find_Option_At_Level` (no contract, no visible declaration); a contract or a visible declaration on either moves the check to its return and needs a postcondition, so L4 keeps both body-local.

## Framework alignment

Source: `workflow/t3-8/frameworks-presence.md` (commit `7035cdcd`). Its `[inferred]` and `[unverified]` marks are carried over.

* **Bare token presence.** Every surveyed framework that accepts a bare token reports it as present: clap `contains_id`, picocli `hasMatchedOption`, click `COMMANDLINE`, commander `'cli'`. D10 matches the majority. No framework has a `Bare` state; Aclida keeps `State` as an explicit axis, because a framework that uses `Value = ""` for a bare token collides it with `Empty`.
* **Bare without implicit value.** clap reports presence with no value unless `default_missing_value` is declared. D8 and D10 keep the same split: presence in the context, no bound value in the handle. click errors when a default is set; that discrepancy is unverified in the survey and Aclida has no such error case.
* **Source.** A separate axis in clap (`value_source`), click (`ParameterSource`) and commander (`getOptionValueSource`). `Aclida.CLI.Value_Source` has the same shape, and D11 adopts it under its own name.
* **Repeated options.** Last wins is the majority for repeated scalars. Aclida's `Single` rejects a repeat, as clap's and picocli's defaults do.
* **Environment after a bare occurrence.** Commander's environment never overrides `'cli'` (`command.js:1978-1998`), and clap registers the bare occurrence with source `CommandLine` (`parser.rs:1524-1529`). D12 follows them.
* **Non-CLI values in the context.** The survey recommends keeping environment and provider values out of the presence result. D13 does the same.
* **Zero implicit values.** clap accepts `num_args(0..=1)` without `default_missing_value`: the option is present with no value, and `Required` is satisfied by presence. picocli (`arity = "0..1"`) gives the empty string, click gives `None` and commander gives `true`. D16b, D16c and D8 follow clap's convention, the only one of the four that fits Aclida's `Value_State` without a sentinel. D16d marks the declared implicit value in the IR, so `""` and absence stay apart.

## Consequences

**Positive (once lots L2 to L5 land)**

* A caller can tell absent, empty, bare and given apart without string comparison, on both the handle and the context, and the two agree on the occurrence.
* The source of a bound value is explicit, and a supplied command-line occurrence is no longer overridden by the environment.
* No public function returns or exposes the registry.
* The occurrence invariant of the context entries and of `Option_Result` is proved by GNATprove for every input that satisfies the `Pre`, subject to the L4 re-proof on the real units.

**Negative**

* Public API changes, accepted pre-release without a deprecation cycle: `AST.Get_Option_Value` is deleted (L2), `Root.Get_Registry` is removed (L5), `Context.Add_Option` is replaced by `Record_Occurrence` (L4), `Option_Result` becomes private (L4; 21 `Has_Value` call sites move to `On_Command_Line` or `Has_Bound_Value`), `Get_Option` and `Get_Option_Chain` see the last occurrence under `Last_Wins` (L4), and a bare command-line occurrence blocks the environment, provider and default fills (L3).
* The shim `Mirror` in `root_command.adb` is not SPARK; its call to `Record_Occurrence` is checked at run time (D14), and the five-backend suite is the check on it, not a proof.
* About 107 test lines in the context and conflict-resolution tests (`aclida_conflict_resolution_tests.adb`, `aclida_execution_context_narrow_tests.adb`, and others) pin the first-occurrence behaviour; they are rewritten, not only extended (study § 4).
* Level-aware visibility of environment and provider values in the context is not provided by this ADR (LEVEL-AWARE-CAPTURED-OPTIONS).

**Status of KI-037.** The help path is fixed and the public `Get_Registry` still exists. KI-037 stays open until lots L5 and L6 land, and `tools/stack_limit.sh` is removed from the test scripts in L6.

**Changelog.** Each lot that changes behaviour (L3, L4, L5) writes its own CHANGELOG note, without `!` or breaking-change markers.

**Lots.** L1 (this ADR, KI-037 text, documentation comments) changes no code. L2 deletes `AST.Get_Option_Value`. L3 adds `State` and makes `Source` occurrence-exact. L4 adds the private context result and the proved entry type. L5 adds the targeted queries and removes `Get_Registry`. L6 removes the test-side stack helper. L7 fixes the `Section_Group` swap. The order is L1 to L7; each lot runs the common gates of `libs/cli` and the five backends.

**L3b (D16, after L4).** An optional-value option may declare no implicit value. Its bare occurrence binds nothing, satisfies `Required`, blocks the lower sources, and is recorded in the context as `Bare`. The factories gain `No_Implicit_Values`, the optional-value fact is stored, and the IR emits `x-aclida-implicit-value` for every declared implicit value. The public change is accepted pre-release, without a `!` marker.

**Requirements.** This ADR changes no requirement. The requirement changes belong to the lots that change the behaviour (L3, L5), and they are listed in `workflow/t3-8/study.md` § 8.

## Amended 2026-11-29 (ADR-0044): where the occurrence state is stored

The decisions D1–D16h keep their semantics: `State`, `Source`, the `Last_Wins` / `Repeatable` rule, the bare
occurrence without implicit value and the default fallback are unchanged. What moves is the storage (KI-051,
[ADR-0044](0044-root-ownership-argument-arena-opaque-handles.md) § 3):

* The per-occurrence state, the value source and the parsed values, the multi-occurrence lists included (one vector
  per slot), are stored in the **arena slot** of the argument, in its family's representation, not in the argument
  object.
* D1, D9 and D15 read the state through the handle and the view: `State (Values, H)`, `Source (Values, H)`, and the
  typed accessors `Has_Value (Values, H)`, `Get_Value (Values, H)` (D16h). The context result of D13 is unchanged.
* D14 (`Record_Occurrence` precondition) applies to the slot update in the arena.

## Links

* Extends [ADR-0015](0015-ban-name-and-index-lookups-in-handlers.md): captured handles, no name or index lookup
* Extends [ADR-0029](0029-option-occurrence-policy.md): the occurrence policy selects the occurrence that the state describes
* Related [ADR-0036](0036-help-extension-pull-facade.md): the help builder and the `Root_Command.Internal` copy-out seam, kept as the T3-10 decision
* Constrained by [ADR-0003](0003-spark-gold-target.md), [ADR-0006](0006-generic-string-abstraction.md), [ADR-0010](0010-functional-result-types.md), [ADR-0041](0041-value-conversion-failure-as-result.md)
* Study and evidence: `workflow/t3-8/study.md` (§ H decisions, § 3 measurements, § 4 contracts and proof scheme, § 5 registry options, § 8 lots, § 10 framework alignment); `workflow/t3-8/frameworks-presence.md`
* Known issues: KI-037 in [`docs/known-issues.md`](../known-issues.md)
* Boundary register: [`docs/proof/boundaries.md`](../proof/boundaries.md) (entry for the `Record_Occurrence` shim call, added in L4)
