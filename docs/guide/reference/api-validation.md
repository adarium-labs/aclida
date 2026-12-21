# Validation API Reference

The validators, rules and evaluation rules of `aclida_cli`. Task-oriented
steps and a complete program are in
[How To: Validate User Input](../how-to/validate-input.md).

| Package | File | Role |
|---------|------|------|
| `Aclida.CLI.Types` | `libs/cli/src/aclida-cli-types.ads` | `Validation_Result`, `Validation_Success`, `Validation_Failure` |
| `Aclida.CLI.Types.Constrained.*` | `libs/cli/src/aclida-cli-types-constrained-*.ads` | typed factories, `Add_Validator`, value-driven `When_*` helpers |
| `Aclida.CLI.Validation` | `libs/cli/src/aclida-cli-validation.ads` | string checks, `Validator_Chain` |
| `Aclida.CLI.Validation.Typed_Relationships` | `libs/cli/src/aclida-cli-validation-typed_relationships.ads` | relationship helpers |
| `Aclida.CLI.Validation.Typed_Rules` | `libs/cli/src/aclida-cli-validation-typed_rules.ads` | `Typed_Rule`, `Rule`, modifiers |
| `Aclida.CLI.Validation.Concrete_Conditions` / `Concrete_Effects` | `libs/cli/src/aclida-cli-validation-concrete_*.ads` | conditions and effects |

## Validation Layers and Outcome

Aclida validates in three layers, all after parsing and before the handler:

1. **Types.** A typed factory (`Aclida.CLI.Types.Constrained.Integers`,
   `Enumerations`, `Floats`, ...) converts the text and checks the range of
   the Ada type. Constrained strings also check length, character set,
   prefix and suffix. Length bounds (`Min_Length`, `Max_Length`, the length
   range) count Unicode code points, so `été` has length 3.
2. **Value validators.** A function attached to one argument with
   `Add_Validator` checks one value.
3. **Rules.** A `Typed_Rule`, built from captured handles and registered with
   `Root.Add_Constraint`, checks the presence and the values of several
   arguments together.

A failing type check, value validator, or rule of severity error or fatal is
a usage error: the run prints the diagnostics on standard error and returns
`2` (`Exit_Usage_Error`, or `64` under `Style_Sysexits`); the handler does
not run. A rule marked `As_Warning` does not block: when only warnings fail,
the run prints them as `warning:` diagnostics, then runs the handler, and the
exit status is the handler's (llr_9_val.16).

## Value Validators

A validator returns an `Aclida.CLI.Types.Validation_Result`
(`Validation_Success`, or `Validation_Failure (Message)`). It never raises:
failures are result values (Track 2 A34; `Validate` on an argument returns the
same type).

```ada
--  In the constrained generic instance (here Integers (T => Port_Number))
type Validator_Function is access function (Value : T) return Validation_Result;
procedure Add_Validator (Arg : Argument_Access; Validator : not null Validator_Function);
```

The `Strings` instance takes `access function (Value : Aclida.UTF_8.UTF_8_String)`. The
message of a failure is application text: it is shown as the error message
and goes through the translation seam.

`Aclida.CLI.Validation` also has reusable string checks (`Not_Empty`,
`Not_Blank`, `Max_Length`, `Min_Length`, `Alphanumeric_Only`,
`Letters_Only`, `Digits_Only`, `Matches_Pattern`) and a `Validator_Chain`
(`Create_Chain`, `Add_String_Validator`, `Validate_All`,
`Validate_First_Failure`) that bundles several of them for application code
and unit tests. A chain is not attached to an argument: arguments take
validators through `Add_Validator`.

`Validate_All` collects the failures in an `Aggregate_Result`, read with
`Get_Error` or `Get_All_Errors` (the messages joined by LF). A message longer
than 64 KiB (`MAX_ERROR_MESSAGE`, 65 536 octets) is cut when it is added
(`Add_Error`, `Add_Result`, `Validate_All`): it keeps its longest complete UTF-8
prefix, then the marker `" [truncated]"`, within the 65 536 octets.

Lengths count Unicode code points. In
`Matches_Pattern`, `*` matches any sequence of code points and `?` matches
exactly one code point, so `é` and `😀` each match `?`. Literal letters match
without regard to ASCII case.

## Relationship Rules

`Aclida.CLI.Validation.Typed_Relationships` builds the common rules from
handles (`Argument_Access_Array` is an array of `Argument_Access`; widen a
`Flag_Access` with `Aclida.CLI.Arguments.To_Argument_Access`):

| Helper | Rule |
|--------|------|
| `Mutually_Exclusive (Args)` | at most one of them |
| `At_Least_One (Args)` | one or more of them |
| `Exactly_One (Args)` | exactly one of them |
| `Co_Occurring (Args)` | all of them or none |
| `Requires (Source, Target)`, `Requires (Source, Targets)` | when `Source` is present, the targets must be present |
| `Implies (Source, Target)` | alias of the single-target `Requires` |
| `Conflicts (Arg1, Arg2)` | not both |

Each constrained generic adds value-driven helpers that test the value of one
argument and require or forbid others, for example
`When_Value_Requires`, `When_Value_Forbids`, `When_Less_Than_Forbids`,
`When_In_Range_Requires` (numbers), `When_Starts_With_Requires`,
`When_Length_Greater_Than_Forbids` (strings). Fragment from
`libs/cli/examples/relationships_demo/src/relationships_demo.adb`:

```ada
Root.Add_Constraint
  (App,
   Types.Age_Options.When_Less_Than_Forbids (Types.Age_Option, 18, [Args.Argument_Access (Handler.Nightclub_Flag)]));
```

A rule that no helper covers is a condition and an effect
(`Aclida.CLI.Validation.Typed_Rules.Rule (Cond, Eff)`). Conditions come from
`Aclida.CLI.Validation.Concrete_Conditions` (`Present`, `Absent`, `Always`,
`Never`, `Make_And_Condition`, `Make_Or_Condition`, `Make_Not_Condition`),
effects from `Aclida.CLI.Validation.Concrete_Effects` (`Must_Have`,
`Must_Not_Have`, `Must_Have_One`, `Must_Have_Exactly_One`,
`Fail_With_Message`, `Make_And_Effect`, `Make_Or_Effect`). Fragment from
`libs/cli/examples/relationships_demo/src/relationships_demo_vcar.adb`
(`CC`, `CE` and `TR` rename those two packages and `Typed_Rules`):

```ada
Ssl_Present_Cond : constant CC.Condition_Interface_Ref := CC.Present (Ssl_Flag);
Ssl_Requires_Cert_And_Key : constant CE.Effect_Interface_Ref := CE.Must_Have ([Cert_Flag, Key_Flag]);
Ssl_Rule : constant TR.Typed_Rule := TR.Rule (Cond => Ssl_Present_Cond, Eff => Ssl_Requires_Cert_And_Key);
...
Root.Add_Constraint (App, Ssl_Rule);
```

A rule takes these modifiers (`Aclida.CLI.Validation.Typed_Rules`):

- `With_Message (R, Msg)` replaces the generated message.
- `With_Id (R, Id)` names the rule for debugging.
- `As_Warning (R)` reports the failure without blocking the handler.
- `As_Fatal (R)` stops the evaluation at this rule when it fails.

`Root.Add_Constraint (Root, Rule)` makes the rule global.
`Root.Add_Constraint (Root, Command_Id, Rule, Inheritable)` scopes it to a
command and, by default, its descendants (ADR-0034).

## Evaluation: Collected by Default, Stopped by a Fatal Rule

The rules are evaluated in the order they were added, and **every** failure
is collected and reported together (ADR-0030, llr_9_val.17). The evaluation
stops early only at a blocking failure: a rule marked `As_Fatal`, or a rule
whose value-dependent condition read an argument whose value failed
conversion. The failures collected before it are reported with it; the rules
after it are not evaluated.

A warning rule never stops the evaluation and never blocks the handler. With
the complete example of [Validate User Input](../how-to/validate-input.md#complete-example) plus this registration (fragment):

```ada
Root.Add_Constraint (App, Rules.As_Warning (Rel.Conflicts (Staging, Yaml)));
```

a run that breaks only that rule prints the warning, runs the handler and
exits with 0 (checked with `bbt --exact_match`):

```text
$ ./bin/validate_input --staging --yaml; echo "exit: $?"
warning: options '--staging', '--yaml' cannot be used together
  |
  | deploy --staging --yaml
  |        --------- ^^^^^^
  |        |
  |        cannot be used with this
deploying on port 8080
exit: 0
```

## Sensitive Values

Declare a secret with `Sensitive => True` on its factory. The value is then
kept out of every diagnostic: the quoted command line shows `***` in place of
the value, with the spans kept. A validator failure on a sensitive argument
does not show the validator's message, which could repeat the value; the run
prints a generic message instead (see the `--token` run in [Validate User Input](../how-to/validate-input.md#complete-example)). The known limits
are listed under KI-041 in [Known Issues](../../known-issues.md).

Matching a sensitive value in a translator parameter or a failure message is
case-insensitive. It uses a length-preserving simple lower-case mapping: a
code point is lowered only when its UTF-8 byte length is unchanged, otherwise
it is compared as itself. For example, U+0130 (`İ`) stays `İ`, so `İstanbul`
does not match `istanbul`. In a translator parameter the value must be a
whole word: the character next to it must not be an ASCII letter or digit
(the start or end of the text counts as a delimiter). This is checked on a
side only when the value's own edge character on that side is an ASCII letter
or digit, so `-x-` is masked in `-x-d`, and a value with no ASCII letter
or digit at either edge is masked wherever it occurs. In a failure message every
occurrence is masked, with no word boundary.

## Declaration Checks

Some mistakes in an option declaration are caught before the program runs
(ADR-0031). They concern the arity of one occurrence, delimiters and default
hints. Fragment (not a complete program):

```ada
package Args renames Aclida.CLI.Arguments;
package Strings is new Aclida.CLI.Types.Constrained.Strings;

Tag : constant Args.Argument_Access :=
  Strings.Create_Option
    (Long_Name    => "tag",
     Arity_In     => Args.One_Plus,          --  no "with Aclida.CLI.Arity" needed
     Delimiters   => ",;",                   --  a literal: --tag a,b;c
     Default_Hint => "all tags");            --  shown as [default: all tags]
```

- **Option arities.** An option occurrence takes at least one value.
  `Optional`, `Any_Count` and `At_Most` exist only for positional
  arguments, so `Arity_In => Aclida.CLI.Arity.Optional` on an option does not
  compile. GNAT reports `expected type "Option_Arity"` / `found type
  "Arity"`. For `--color` / `--color=never`, declare the option with
  `Create_Optional_Value_Option` instead. `Args.Exactly`, `Args.At_Least`,
  `Args.In_Range` and `Args.One_Plus` are the option arities.
- **Delimiters.** `Delimiters => ",;"` takes a string literal: the first
  character is canonical, the others are alternatives. Text known only at run
  time goes through `Args.Delimiters (S)`. A delimited option needs an arity
  maximum greater than 1, usually `Arity_In => Args.One_Plus`.
- **Default hints.** `Default_Hint => "<title> <version>"` also takes a
  literal (`Args.Hint (S)` for runtime text). It is display-only and is
  always the last parameter of the factory.
- **Rule violations.** A declaration that breaks a rule (delimiters with a
  single-value arity, `Word_Capture => Args.Variadic` without delimiters,
  `Required => True` with a default or a default hint, and so on) fails the
  factory precondition with an `Assertion_Error` whose message names the rule
  and the fix, for example:

  ```text
  Create_Option: Delimiters need an arity maximum > 1 (use Arity_In => Args.One_Plus)
  ```

  Under SPARK, the same preconditions are proof obligations of the caller.

