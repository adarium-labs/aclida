# T3-6c debt: numeric constrained generics under SPARK

Status: measured (2026-11-13), not fixed. Tracked by the T3-12 item in
`docs/plans/2026-10-31-track3-spark-prep.md`; KI-039 in `docs/known-issues.md`.

## 1. What was measured

The four numeric generics (`Constrained.Integers`, `.Floats`, `.Fixed_Point`,
`.Modular`) are not instantiated by `libs/cli`, so `tools/prove.sh cli` never
analyses them (GNATprove analyses instances only; a generic unit is listed as
"not analyzed"). The T3-6c validator-store change ports them (the store, the
callback-error path) and they compile. To see what their SPARK surface costs,
the draft instantiation unit was added to the library and the full CLI proof
was run once on it:

* unit: `workflow/t3-6/t3-6c-proof-instances.ads.draft` (four library-level
  instances, one per numeric generic, with fixed example formal types);
* command: `tools/prove.sh cli -- -k`, log kept at
  `/tmp/t3-6c-prove-full-2.log` (not durable; the figures below are copied here);
* result: **2 185 findings: 2 051 errors, 134 unproved checks** (the 134 are the
  same as on the library without the draft). Runtime 30 min.

The draft was then removed from the library (commit `b76e1a39`), so the
committed library analyses the Strings and Enumerations families only. Their
legality errors are gone (0 errors in `completion-shells-arguments` and
`root_command`; see `tools/prove_diff.sh cli`: FIXED 14, NEW 0).

## 2. Per-family count (instantiation sites)

Each instance reports its errors at the instantiation line (`proof_instances.ads`)
and at the generic body or spec line that fails. Counts are error lines of the
log that name the file.

| Family / source | Error lines naming it | Notes |
|---|---:|---|
| `Constrained.Integers` (`.adb` 131, `.ads` 14) | 145 | instance at `integers.adb:821` (62 wrappers) |
| `Constrained.Floats` (`.adb` 132, `.ads` 14) | 146 | instance at `floats.adb:857` (62 wrappers) |
| `Constrained.Fixed_Point` (`.adb` 143, `.ads` 14) | 157 | instance at `fixed_point.adb:827` (62); `fixed_point.adb:154` (12) |
| `Constrained.Modular` (`.adb` 131, `.ads` 14) | 145 | instance at `modular.adb:779` (62 wrappers) |
| `Validation.Typed_Constraints` (shared by the four) | 248 | `typed_constraints.ads:140-209` (Typed_Rules instances), `.adb:73-97` |
| `Aclida.Conversion` (shared) | 12 | `aclida-conversion.adb:1134-1137` |
| all lines | 2 051 | includes `violation of aspect SPARK_Mode` (557) propagated from the instance |

## 3. Per cause (message classes, approximate)

Cause lines are the message classes of the log. One source construct can give
several lines, so these are not unique defects.

| Cause | Lines | Sample location | Where |
|---|---:|---|---|
| Tagged extension with an owning component of a non-SPARK type (`Typed_Comparison_Condition`, `Typed_Range_Condition`, `Option_Ref`, `Value_Str`, `Min_Str`, `Max_Str`, `Operator`) | 240 | `validation-typed_constraints.ads:140-209` | `Aclida.CLI.Validation.Typed_Rules` (tagged records) |
| Access allocation in `Create_*` (`memory accessed through objects of access type` E0005; `allocating function not stored in object`; access-type conversion) | 132 | `constrained-integers.ads:182, 206, 230, 248, 267` | `Create_Option`, `Create_Argument`, `Create_Environment_Variable` return fresh access values |
| Function with global outputs (`Result`, `Create_Option`) | 48 | `constrained-integers.ads` (`Create_*`) | same allocation as above |
| Entity declared with `SPARK_Mode => Off` (`Typed_Rule`, `Rule_Node_List`, `Param_Array`, `Vector`) | 45 | `typed_constraints.adb:73-97` | Off dependencies of the typed rules |
| Attribute not in SPARK (`Wide_Wide_Image`, `Integer_Value`, `Fixed_Value`, `Mantissa`) | 16 | `constrained-fixed_point.adb:154` | `Numeric_Conversions` and the fixed-point attributes |
| Type of the argument hierarchy not in SPARK (`Integer_Argument`, `Float_Option`, ...) | 112 | `constrained-*.ads` | tagged derivation of the argument types |
| `violation of aspect SPARK_Mode at line 40` (propagated from the instance) | 557 | `proof_instances.ads:40` | downstream; not an independent cause |

## 4. Reading

* The bulk is the **tagged `Validation.Typed_Rules` layer**, reached from the
  numeric families through the generic `Validation.Typed_Constraints`
  instantiated in their bodies. The Strings and Enumerations families import
  `Typed_Rules` too and prove with 0 legality errors, so the error is specific
  to the numeric instantiation path, not to the rule package alone (not
  investigated further here; T3-12 starts from this). This layer is outside
  T3-6c and is what T3-12 must start with.
* The **access allocation** in `Create_*` is the same pattern as the KI-039
  storage problem that T3-6c solved for the validators; it is not solved for
  the constructors.
* The store change of T3-6c is not the cause: the validator store itself has no
  error in the numeric instances.

## 5. What closes it

T3-12 (`docs/plans/2026-10-31-track3-spark-prep.md`): instantiate the numeric
families in the library (the draft unit is the starting point), then take the
causes of § 3 in order (typed rules, constructors, attributes). The goal is 0
legality errors through the instantiation unit, then the proof of the numeric
bodies. Cost L.
