-------------------------------------------------------------------------------
--  Aclida CLI - Constrained Strings Demo
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Constrained_Strings_Demo_Types
--
--  Purpose:
--    Centralises the Aclida.CLI.Types.Constrained.Strings instantiation and
--    defines all captured argument/option handles used by the demo.  Two
--    command scenarios are modelled:
--
--    Scenario A — "register" command
--      username  : positional argument, 3..32 chars, alphanumeric + '-' only
--      email     : option --email/-e, custom validator simulating email check
--      format    : option --format/-f, allowed values: json, yaml, text
--
--    Scenario B — "tag" command
--      name      : positional argument, must start with "svc-"
--      output    : option --output/-o, must end with ".log" suffix
--
--  Responsibilities:
--    * Declare the Strings generic package instantiation (FUNC-CS-001)
--    * Expose captured Argument_Access handles for each argument/option
--    * Register built-in string constraints on each handle (FUNC-CS-005)
--    * Attach custom instance-level validators (FUNC-CS-007)
--    * Provide procedure Register_All to call at elaboration
--
--  External Effects: None
--  Thread Safety:    Not thread-safe
--  SPARK Status:     Not Applicable (example code)

with Aclida.CLI.Arguments;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Constrained_Strings_Demo_Types is

   ---------------------------------------------------------------------------
   --  Strings package instantiation                                @relation(FUNC-CS-001)
   ---------------------------------------------------------------------------

   --  The generic formal list is empty (Phase 1); instantiation is trivial.
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   ---------------------------------------------------------------------------
   --  Re-export for convenience
   ---------------------------------------------------------------------------

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;

   ---------------------------------------------------------------------------
   --  Scenario A — "register" command handles                      @relation(FUNC-CS-003)
   ---------------------------------------------------------------------------

   --  Positional string argument: username
   --    • length 3..32 (FUNC-CS-005: inclusive length range)
   --    • only alphanumeric chars + '-' (FUNC-CS-005: allowed character set)
   --  Note: Built-in constraints are registered in Register_All below.
   Username_Arg : Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("username"),
        Description => To_String_Type ("Account username"));

   --  Option --email / -e: email address
   --    • custom validator attached via Add_Validator (regex-like check)
   --    • demonstrates FUNC-CS-006: no built-in regex, validator provides it
   Email_Option : Argument_Access :=
     Strings.Create_Option
       (Long_Name   => To_String_Type ("email"),
        Short_Name  => 'e',
        Description => To_String_Type ("Account e-mail address"),
        Sensitive   => False);

   --  Option --format / -f: output format with default "text"
   --    • allowed values: json, yaml, text (FUNC-CS-005: allowed value set)
   Format_Option : Argument_Access :=
     Strings.Create_Option
       (Long_Name   => To_String_Type ("format"),
        Short_Name  => 'f',
        Description => To_String_Type ("Output format"),
        Default     => To_String_Type ("text"));

   ---------------------------------------------------------------------------
   --  Scenario B — "tag" command handles                           @relation(FUNC-CS-003)
   ---------------------------------------------------------------------------

   --  Positional string argument: service tag name
   --    • must start with "svc-" (FUNC-CS-005: required prefix)
   --    • non-empty enforced (FUNC-CS-005: Require_Non_Empty)
   Tag_Name_Arg : Argument_Access :=
     Strings.Create_Argument
       (Name => To_String_Type ("name"), Description => To_String_Type ("Service tag name (must begin with 'svc-')"));

   --  Option --output / -o: log file path
   --    • must end with ".log" (FUNC-CS-005: required suffix)
   --    • must contain a directory separator "/" (FUNC-CS-005: substring)
   Output_Option : Argument_Access :=
     Strings.Create_Option
       (Long_Name   => To_String_Type ("output"),
        Short_Name  => 'o',
        Description => To_String_Type ("Output log file path (e.g., /tmp/run.log)"),
        Default     => To_String_Type ("/tmp/svc.log"));

   ---------------------------------------------------------------------------
   --  Custom Validators                                            @relation(FUNC-CS-007)
   ---------------------------------------------------------------------------

   --  Simulated e-mail pattern validator.
   --
   --  A real application would use its preferred regex engine here.
   --  Aclida.CLI.Types.Constrained.Strings exposes no built-in regex
   --  operation (FUNC-CS-006), so the validator is application-owned.
   --
   --  This implementation performs a simple structural check:
   --    - must contain exactly one '@'
   --    - local part and domain must be non-empty
   --    - domain must contain at least one '.'
   function Validate_Email_Pattern (Value : String_Type) return Aclida.CLI.Types.Validation_Result;

   --  Type-level validator: all instances of the Strings instantiation that
   --  use Set_Type_Validator will share this policy.  Here we demonstrate
   --  that values must not begin with a space or end with a space.
   --
   --  This is deliberately trivial; real usage would encode a project-wide
   --  policy such as "no control characters".
   function Validate_No_Leading_Or_Trailing_Space (Value : String_Type) return Aclida.CLI.Types.Validation_Result;

   ---------------------------------------------------------------------------
   --  Initialisation
   ---------------------------------------------------------------------------

   --  Registers all built-in string constraints on the handles declared above
   --  and attaches custom validators.  Must be called before adding handles
   --  to commands.
   --
   --  Built-in predicates registered here (FUNC-CS-005):
   --    Username_Arg  : Length_In_Range (3, 32), Allow_Only_Characters
   --    Email_Option  : Require_Non_Empty + custom validator
   --    Format_Option : Allow_Values ("json", "yaml", "text")
   --    Tag_Name_Arg  : Require_Prefix ("svc-"), Require_Non_Empty
   --    Output_Option : Require_Suffix (".log"), Require_Substring ("/")
   procedure Register_All;

end Constrained_Strings_Demo_Types;
