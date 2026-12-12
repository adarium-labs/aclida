# Technical Specification: Constrained Strings Generic Package

**Requirements:** FUNC-CS-001, FUNC-CS-002, FUNC-CS-003, FUNC-CS-004, FUNC-CS-005, FUNC-CS-006, FUNC-CS-007, FUNC-CS-008, FUNC-CS-009, FUNC-CS-010, FUNC-CS-011, FUNC-CS-012, FUNC-CS-013  
**Date:** 2026-05-19  
**Status:** Implemented (roadmap CONSTRAINED-STRINGS done)
**ADRs:** `docs/adr/0006-generic-string-abstraction.md`, `docs/adr/0009-generic-type-system.md`, `docs/adr/0011-polymorphic-argument-hierarchy.md`, `docs/adr/0015-ban-name-and-index-lookups-in-handlers.md`  
**Predecessors:** `docs/tech-specs/handler-captured-arg-access.md`, `docs/tech-specs/validation-callback-arg-ref.md`

## 1. Overview

`Aclida.CLI.Types.Constrained.Strings` is the string member of the constrained
type family.  It is not a thin wrapper over `Aclida.CLI.Arguments.Get_Value`.
It owns first-class string argument and option types, constructors, typed value
storage, defaults, built-in mainstream string constraints, custom validator
registration, constraint builders, and typed relationship helpers.

The design follows the shape already used by:

* `Aclida.CLI.Types.Constrained.Integers`
* `Aclida.CLI.Types.Constrained.Floats`
* `Aclida.CLI.Types.Constrained.Fixed_Point`
* `Aclida.CLI.Types.Constrained.Modular`
* `Aclida.CLI.Types.Constrained.Enumerations`

The string-specific distinction is the validation vocabulary: ordinary string
validation belongs in the package; regex does not.  Regex matching remains a
custom-validator use case so `aclida_cli` does not choose a regex engine or add
a mandatory regex dependency.

This package is also a stepping stone toward a future API where callers create
arguments and options through constrained packages rather than through
`Aclida.CLI.Arguments.New_Argument` and `New_Option`.  Therefore the string
constructors must cover the current base factory metadata, not just the older
minimal constrained-family constructor subset.

## 2. Scope And Non-Goals

### 2.1 In Scope

* New files:
  * `libs/cli/src/aclida-cli-types-constrained-strings.ads`
  * `libs/cli/src/aclida-cli-types-constrained-strings.adb`
* Empty generic package shell, matching constrained-family naming.
* Derived `String_Argument` and `String_Option` types.
* `Value_Vector` of `Aclida.UTF_8.UTF_8_String` values (ADR-0045: the facade reads and appends UTF-8 text;
  storage is private).
* `Create_Argument` and `Create_Option` overloads returning `Argument_Access`.
* Full constructor coverage for base argument metadata.
* Typed accessors: `Has_Value`, `Value_Count`, `Get_Value`, `Get_Values`,
  `Get_Value_At`.
* Type-level and instance-level custom validators over `Aclida.UTF_8.UTF_8_String`.
* Built-in mainstream string validation.
* Constraint builder and strongly typed relationship helpers over captured
  handles.
* Help/default descriptions for built-in constraints.
* Captured-handle-only runtime API.

### 2.2 Non-Goals

* No regex-specific function such as `Matches_Regex`, `Pattern`, or `Regex`.
* No dependency on a regex crate or runtime regex engine.
* No by-name, by-index, or `Execution_Context` access.
* No source-file migration of existing examples/tests in this phase; that
  belongs to Phase 4/5/6 of the workflow.
* No removal of `Aclida.CLI.Arguments.New_Argument` / `New_Option` in this
  feature.  The constructors are designed to make that later removal possible.

## 3. Package Placement And Naming

The package sits under the existing constrained family:

```text
Aclida.CLI.Types.Constrained.Strings
```

with flat source names:

```text
libs/cli/src/aclida-cli-types-constrained-strings.ads
libs/cli/src/aclida-cli-types-constrained-strings.adb
```

The public names follow the family vocabulary:

* `String_Argument`
* `String_Option`
* `Create_Argument`
* `Create_Option`
* `Has_Value`
* `Value_Count`
* `Get_Value`
* `Get_Values`
* `Get_Value_At`
* `Add_Validator`
* `Set_Type_Validator`
* `Constraint_Builder`
* `Constraints`

## 4. Public API Sketch

The package should be generic for family consistency, even though Phase 1 has
no type formal:

```ada
with Ada.Containers;
with Aclida.UTF_8;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Completion;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Validation.Concrete_Effects;

generic
package Aclida.CLI.Types.Constrained.Strings
  with SPARK_Mode => On
is
   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;

   --  Value_Vector is private: the package exposes a facade, not the
   --  SPARK formal container. Elements are Aclida.UTF_8.UTF_8_String.
   type Value_Vector is private;

   package Value_Vectors is
      subtype Vector is Value_Vector;
      function Empty_Vector return Value_Vector;
      function Length (Container : Value_Vector) return Ada.Containers.Count_Type;
      function Is_Empty (Container : Value_Vector) return Boolean;
      function Element (Container : Value_Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
        with Pre => Index <= Natural (Length (Container));
      function First_Element (Container : Value_Vector) return Aclida.UTF_8.UTF_8_String
        with Pre => not Is_Empty (Container);
      function Extended_Index (Index : Positive) return Positive is (Index);
      procedure Append (Container : in out Value_Vector; Item : Aclida.UTF_8.UTF_8_String)
        with Pre => Aclida.UTF_8.Is_Well_Formed (Item);
      procedure Clear (Container : in out Value_Vector);
   end Value_Vectors;

   function "&" (Left : Value_Vector; Right : Aclida.UTF_8.UTF_8_String) return Value_Vector;

   type Type_Validator_Access is access function
     (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result;
   type Validator_Function is access function
     (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result;

   type String_Argument is new Aclida.CLI.Arguments.Argument with private;
   type String_Argument_Access is access all String_Argument'Class;

   type String_Option is new Aclida.CLI.Arguments.Option with private;
   type String_Option_Access is access all String_Option'Class;
```

The spec may also instantiate a `Parse_Results` package if implementation wants
parity with the numeric packages, but string parsing itself cannot fail except
through validation.

## 5. Constructor Design

### 5.1 Constructor Goals

The existing constrained packages expose simple constructor overloads.  For
strings, the constructors must be broader because strings are likely to become
the default non-scalar construction surface if `New_Argument` and `New_Option`
are later removed from `Aclida.CLI.Arguments`.

The constructor parameters should therefore include the base metadata currently
accepted by `New_Argument` / `New_Option`:

| Metadata | Argument | Option | Notes |
|----------|----------|--------|-------|
| `Name` / `Long_Name` | yes | yes | Option may also have `Short_Name`. |
| `Short_Name` | no | yes | Same NUL default as base option. |
| `Description` | yes | yes | Help text. |
| `Arity_In` | yes | yes | Defaults mirror base factories. |
| `Is_Deprecated` | yes | yes | Help/diagnostic metadata. |
| `Deprecation_Message` | yes | yes | Optional message. |
| `Group_ID` | yes | yes | Relationship grouping. |
| `Category` | yes | yes | Help grouping. |
| `Hidden` | yes | yes | Help suppression. |
| `Inheritable` | no | yes | Option-only inheritance. |
| `Value_Hint` | yes | yes | Completion hint. |
| `Completion_Provider` | yes | yes | Custom completion callback. |
| `Env_Name` | yes | yes | Empty means no explicit env name. |
| `Env_Is_Explicit` | yes | yes | Allows constructors to represent derived vs explicit env mapping. |
| `Sensitive` | yes | yes | Redaction. |
| `Allow_Empty_Env` | yes | yes | Empty env behavior. |

### 5.2 Overloads

Recommended overload set:

```ada
function Create_Argument
  (Name                : Aclida.UTF_8.UTF_8_String;
   Description         : Aclida.UTF_8.UTF_8_String := "";
   Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
   Is_Deprecated       : Boolean := False;
   Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
   Group_ID            : Aclida.UTF_8.UTF_8_String := "";
   Category            : Aclida.CLI.Arguments.Category_Access := null;
   Hidden              : Boolean := False;
   Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
   Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
   Env_Name            : Aclida.UTF_8.UTF_8_String := "";
   Env_Is_Explicit     : Boolean := False;
   Sensitive           : Boolean := False;
   Allow_Empty_Env     : Boolean := False) return Argument_Access;

function Create_Argument (...; Default : Aclida.UTF_8.UTF_8_String) return Argument_Access;
function Create_Argument (...; Defaults : Value_Vector) return Argument_Access;

function Create_Option
  (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
   Short_Name          : Character_Type := Character'Val (0);
   Description         : Aclida.UTF_8.UTF_8_String := "";
   Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Optional_Single_Arity;
   Is_Deprecated       : Boolean := False;
   Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
   Group_ID            : Aclida.UTF_8.UTF_8_String := "";
   Category            : Aclida.CLI.Arguments.Category_Access := null;
   Hidden              : Boolean := False;
   Inheritable         : Boolean := True;
   Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
   Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
   Env_Name            : Aclida.UTF_8.UTF_8_String := "";
   Env_Is_Explicit     : Boolean := False;
   Sensitive           : Boolean := False;
   Allow_Empty_Env     : Boolean := False) return Argument_Access
with Pre => Long_Name /= "" or else Short_Name /= Character'Val (0);

function Create_Option (...; Default : Aclida.UTF_8.UTF_8_String) return Argument_Access;
function Create_Option (...; Defaults : Value_Vector) return Argument_Access;
```

Ada does not support `...`; the implementation must spell out each overload.
The notation above is only to show the family of overloads.

### 5.3 Initialization Strategy

The body should allocate `String_Argument` / `String_Option`, then use existing
property setters where available:

* `Set_Name`
* `Set_Description`
* `Set_Arity`
* `Set_Group_ID`
* `Set_Category`
* `Set_Env_Name`
* `Set_Sensitive`
* `Set_Allow_Empty_Env`
* `Set_Value_Hint`
* `Set_Completion_Provider`
* `Set_Inheritable`

There are no public setters today for deprecation and hidden state; because the
derived types are descendants but not children of `Aclida.CLI.Arguments`, direct
field access is not available.  Implementation has two acceptable options:

1. add targeted base setters for `Is_Deprecated`, `Deprecation_Message`, and
   `Hidden`; or
2. add a base initialization helper intended for derived constrained packages.

The second option is cleaner if all constrained packages will eventually cover
all constructor fields.

## 6. Internal Representation

The private representation mirrors numeric packages but keeps each value as a private
stored `Aclida.UTF_8.UTF_8_String` (the facade reads and appends
`UTF_8_String`; the stored form is not part of the public surface):

```ada
type String_Argument is new Aclida.CLI.Arguments.Argument with record
   Typed_Values   : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
   Default_Values : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
   Constraints    : String_Constraint_Set := Default_String_Constraints;
   Validators     : Validator_Vectors.Vector := Validator_Vectors.Empty_Vector;
   Type_Validator : Type_Validator_Access := null;
end record;

type String_Option is new Aclida.CLI.Arguments.Option with record
   Typed_Values   : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
   Default_Values : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
   Constraints    : String_Constraint_Set := Default_String_Constraints;
   Validators     : Validator_Vectors.Vector := Validator_Vectors.Empty_Vector;
   Type_Validator : Type_Validator_Access := null;
end record;
```

`String_Constraint_Set` is a package-private record representing all built-in
string predicates.  Keeping it private lets the public API evolve without
exposing storage layout.

## 7. Built-In String Validation

### 7.1 Mainstream Predicate Set

The package should support these built-in predicates:

| Predicate | Public operation | Meaning |
|-----------|------------------|---------|
| minimum length | `Min_Length` / `Length_At_Least` | `Code_Point_Length (Value) >= N` |
| maximum length | `Max_Length` / `Length_At_Most` | `Code_Point_Length (Value) <= N` |
| inclusive length range | `Length_In_Range` | `Min <= Code_Point_Length (Value) <= Max` |
| non-empty | `Non_Empty` | value length greater than zero under exact storage semantics |
| allowed values | `One_Of` | value is a member of a configured set |
| forbidden values | `Not_One_Of` | value is not a member of a configured set |
| allowed characters | `Only_Characters` | every character is in the allowed set |
| forbidden characters | `Without_Characters` | no character is in the forbidden set |
| required prefix | `Starts_With` | value begins with prefix |
| required suffix | `Ends_With` | value ends with suffix |
| required substring | `Contains` | value includes substring |

Names should be finalized during `.ads` implementation for Ada readability.
Avoid abbreviations.

### 7.2 Regex Policy

No built-in regex operation is allowed in this feature.  Examples and docs
should show regex through `Add_Validator` or `Set_Type_Validator` only:

```ada
function Matches_Email_Pattern (Value : Aclida.UTF_8.UTF_8_String) return Validation_Result is
begin
   --  Application-owned regex engine/policy here.
end Matches_Email_Pattern;

Email_Arg : Argument_Access := Strings.Create_Option (...);
Strings.Add_Validator (Email_Arg, Matches_Email_Pattern'Access);
```

This keeps `aclida_cli` independent of regex dependencies while preserving
full extensibility.

### 7.3 Validation Order

Validation should be deterministic:

1. arity/default resolution from the base parser,
2. built-in string constraints,
3. type-level validator, if set,
4. instance validators in registration order.

All validation failures return through `Validation_Result` and the existing
error formatting pipeline; library code must not use exceptions for normal
validation failures.

## 8. Typed Accessors

The value access API mirrors the family:

```ada
function Has_Value (Arg : Argument_Access) return Boolean;
function Value_Count (Arg : Argument_Access) return Natural;

function Get_Value (Arg : Argument_Access) return Aclida.UTF_8.UTF_8_String
  with Pre => Has_Value (Arg);

function Get_Values (Arg : Argument_Access) return Value_Vector;

function Get_Value_At (Arg : Argument_Access; Index : Positive) return Aclida.UTF_8.UTF_8_String
  with Pre => Index <= Value_Count (Arg);
```

These functions must downcast only to `String_Argument` / `String_Option`.
Passing an unrelated constrained argument is a programmer error; the precondition
and body should follow the existing constrained-family approach.

## 9. Constraint Builder And Relationship Helpers

### 9.1 Builder

`Constraint_Builder` holds a captured `Argument_Access` and creates condition
objects for validation rules.  It should support:

* `Equals`
* `Not_Equals`
* `One_Of`
* `Not_One_Of`
* `Length_Less_Than`
* `Length_Less_Or_Equal`
* `Length_Greater_Than`
* `Length_Greater_Or_Equal`
* `Length_In_Range`
* `Starts_With`
* `Ends_With`
* `Contains`
* `Only_Characters`
* `Without_Characters`

No `Matches` / `Matches_Regex` builder operation should exist.

### 9.2 Relationship Helpers

The package should provide convenience helpers returning `Typed_Rule`, with
`Requires` and `Forbids` variants for the common builder predicates:

* `When_Value_Requires` / `When_Value_Forbids`
* `When_Not_Value_Requires` / `When_Not_Value_Forbids`
* `When_One_Of_Requires` / `When_One_Of_Forbids`
* `When_Length_Less_Than_Requires` / `Forbids`
* `When_Length_Greater_Than_Requires` / `Forbids`
* `When_Length_In_Range_Requires` / `Forbids`
* `When_Starts_With_Requires` / `Forbids`
* `When_Ends_With_Requires` / `Forbids`
* `When_Contains_Requires` / `Forbids`

The length comparisons of the builder and of the relationship helpers count Unicode code points, the same unit as the built-in length checks above (KI-046 H, 2026-11-18). Storage units differ per back end: bytes on `standard`, code units on the others.
The allowed and forbidden character sets (`Only_Characters`, `Without_Characters`
and their helpers) compare Unicode code points too: a multibyte character is one
member of a set, and the messages that list the set show whole characters
(KI-046 H, 2026-11-18). Prefix, suffix and substring checks compare storage units,
which gives the same result on valid text, because both operands are well formed.

This mirrors numeric `When_Less_Than_Requires` and enumeration
`When_Value_Requires`, but with string-appropriate predicate names.

## 10. Help Text And Defaults

The package must override:

* `Is_Set`
* `Add_Value_From_String`
* `Reset`
* `Validate`
* `Get_Allowed_Values_Description`
* `Get_Default_Value_As_String`

`Get_Allowed_Values_Description` should summarize active built-in constraints.
Examples:

* `[length 3..32]`
* `[one of: json, yaml, toml]`
* `[starts with: svc-]`
* `[characters: alphanumeric, '-', '_']`

The exact phrasing can be refined during implementation, but it must be stable
and deterministic.

## 11. SPARK Strategy

The spec should use `SPARK_Mode => On` and contracts for accessors and builder
inputs.  The body may use `SPARK_Mode (Off)` where current tagged dispatch,
access types, formal vectors, or string operations block proof.

This is candidate-level SPARK, not a proof campaign.  Normal validation errors
still flow through `Validation_Result`, not exceptions.

## 12. Framework Survey

### clap

Clap treats string values as normal typed values and layers validation through
value parsers, possible values, and custom parsers.  This supports a full string
package with built-in allowed-value and length-style helpers, while still
keeping custom validators available.

### click

Click's `STRING` type is the default, but common string policies are expressed
through parameter types, choices, path validators, and callbacks.  This maps to
Aclida's built-in mainstream predicates plus custom validators for anything
application-specific.

### cobra / pflag

Cobra uses pflag string variables and expects validation in custom logic.  Its
by-name lookup style is explicitly not adopted, but its separation between
storage and validation supports Aclida's `Validate` override plus validators.

### picocli

Picocli binds directly into typed fields and commonly combines field binding
with annotations or Bean Validation constraints such as size and pattern.  This
is the strongest precedent for first-class string construction rather than a
thin accessor.  Aclida adopts the binding/handle idea but keeps regex in custom
validators.

### optparse-applicative

Optparse-applicative composes typed parsers returning structured values; custom
readers express special validation.  This supports Aclida's constrained package
as the construction surface and custom validators as the escape hatch.

### Survey Synthesis

Mainstream string constraints are common enough to deserve first-class support:
length, choices, character policy, prefix/suffix, and containment.  Regex is
powerful but dependency- and policy-heavy, so it remains in custom validators.

## 13. Risks And Decisions

| Topic | Decision |
|-------|----------|
| Thin wrapper vs full package | Full package.  User rejected thin wrapper; requirements now require parity with constrained family. |
| `String_Argument` / `String_Option` | Required.  Even though base `Argument` stores strings, the constrained package needs its own validation/default/constraint state. |
| Constructor breadth | Broader than current numeric packages to anticipate eventual base factory removal. |
| Regex | No built-in regex function; custom validators only. |
| Default vector overload | Required for multi-value arity parity. |
| Existing constrained packages with narrower constructors | Not changed by this feature, but the string design exposes a pattern that may later be backported. |
| Base metadata without setters | Add base setters or initialization helper during implementation if needed. |

## 14. Traceability

| Requirement | Design coverage |
|-------------|-----------------|
| FUNC-CS-001 | §§1, 3, 4 define the full constrained package. |
| FUNC-CS-002 | §§4, 6 require derived string argument/option types. |
| FUNC-CS-003 | §5 defines broad constructor metadata coverage. |
| FUNC-CS-004 | §§5.2, 6, 8 define defaults and value vectors. |
| FUNC-CS-005 | §7 defines mainstream built-in string validation. |
| FUNC-CS-006 | §7.2 excludes built-in regex and routes regex to custom validators. |
| FUNC-CS-007 | §7.3 defines validator types, registration, and order. |
| FUNC-CS-008 | §9.1 defines the string constraint builder. |
| FUNC-CS-009 | §9.2 defines relationship helpers. |
| FUNC-CS-010 | §§2.2, 8, 9 require captured-handle-only runtime APIs. |
| FUNC-CS-011 | §10 defines help/default descriptions. |
| FUNC-CS-012 | §11 defines SPARK candidate posture. |
| FUNC-CS-013 | §§1, 3, 4, 7, 11 provide package header content requirements. |

## 15. Links

* Requirements: `docs/requirements/02-functional/cli/constrained-strings.sdoc`
* Family precedents:
  * `libs/cli/src/aclida-cli-types-constrained.ads`
  * `libs/cli/src/aclida-cli-types-constrained-integers.ads`
  * `libs/cli/src/aclida-cli-types-constrained-floats.ads`
  * `libs/cli/src/aclida-cli-types-constrained-enumerations.ads`
* Base argument metadata: `libs/cli/src/aclida-cli-arguments.ads`
* Validation requirements: `docs/requirements/02-functional/cli/val.sdoc`
* Captured-handle requirements: `docs/requirements/02-functional/cli/handler-captured-arg-access.sdoc`
