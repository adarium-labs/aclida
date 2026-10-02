# How To: Validate User Input

This guide shows how to add validation to arguments and options.

## Problem

You want to ensure user input meets specific criteria before your handler runs.

## Solution

Use Aclida's built-in validators or create custom ones.

### Built-in Type Validation

Use Ada types for automatic validation:

```ada
-- Integer with range constraint
.Add_Option (
   Long ("port")
      .Short ('p')
      .Value_Type (Integer_In_Range (1, 65535))
      .Description ("Port number"))

-- Enumeration
type Log_Level is (Debug, Info, Warn, Error);

.Add_Option (
   Long ("log-level")
      .Value_Type (Enum_Type (Log_Level))
      .Default_Value (Info)
      .Description ("Logging level"))
```

### Custom Validators

Create a custom validator function:

```ada
function Is_Valid_Email (Value : String) return Boolean is
   At_Pos : constant Natural := Ada.Strings.Fixed.Index (Value, "@");
begin
   return At_Pos > 1 and At_Pos < Value'Length;
end Is_Valid_Email;

-- Use in command definition
.Add_Option (
   Long ("email")
      .Validate (Is_Valid_Email'Access)
      .Error_Message ("Must be a valid email address")
      .Description ("Contact email"))
```

### Relationship Validation

Validate relationships between options:

```ada
-- Mutually exclusive
.Mutually_Exclusive (("json", "xml", "csv"))

-- Required together
.Required_Together (("username", "password"))

-- Conditional requirement
.Required_If ("output", Is_Present ("save"))
```

### File Path Validation

Validate file paths:

```ada
.Add_Argument (
   Named ("input")
      .Validate (File_Exists)
      .Description ("Input file"))

.Add_Option (
   Long ("output")
      .Short ('o')
      .Validate (Directory_Exists)
      .Description ("Output directory"))
```

## Error Messages

Customize error messages:

```ada
.Add_Option (
   Long ("count")
      .Value_Type (Integer_In_Range (1, 100))
      .Error_Message ("Count must be between 1 and 100")
      .Description ("Number of items"))
```

With suggestions:

```ada
type Format is (JSON, XML, CSV);

-- If user types "jsn", suggests "json"
.Add_Option (
   Long ("format")
      .Value_Type (Enum_Type (Format))
      .Suggest_On_Error (True)
      .Description ("Output format"))
```

## Complete Example

```ada
with Aclida.CLI;        use Aclida.CLI;
with Aclida.Validators; use Aclida.Validators;

procedure Upload is

   function Valid_URL (S : String) return Boolean is
   begin
      return S'Length > 8 and then
             (S (S'First .. S'First + 6) = "http://" or
              S (S'First .. S'First + 7) = "https://");
   end Valid_URL;

   procedure Do_Upload (Ctx : Context) is
   begin
      -- Input is already validated when handler runs
      null;
   end Do_Upload;

   App : constant Command := Create ("upload")
      .Add_Argument (
         Named ("file")
            .Validate (File_Exists)
            .Required
            .Description ("File to upload"))
      .Add_Option (
         Long ("url")
            .Short ('u')
            .Validate (Valid_URL'Access)
            .Required
            .Description ("Upload URL"))
      .Add_Option (
         Long ("retries")
            .Value_Type (Integer_In_Range (0, 10))
            .Default_Value (3)
            .Description ("Number of retries"))
      .Handler (Do_Upload'Access);

begin
   App.Execute;
end Upload;
```

## Declaration Checks on Option Values

Some mistakes in an option declaration are caught before the program runs
(ADR-0031). They concern the arity of one occurrence, delimiters and default
hints.

```ada
package Args renames Aclida.CLI.Arguments;
package Strings is new Aclida.CLI.Types.Constrained.Strings;

Tag : constant Args.Argument_Access :=
  Strings.Create_Option
    (Long_Name    => To_String_Type ("tag"),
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

## See Also

- [Types Reference](../reference/types.md) - Built-in type validators
- [Tutorial: Validation](../tutorials/04-validation.md) - Step-by-step guide
