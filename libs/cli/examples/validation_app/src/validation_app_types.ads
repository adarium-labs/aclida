-------------------------------------------------------------------------------
--  Validation App Types - Custom Types with Validators
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This package demonstrates:
--    - Constrained.Integers with custom type (Age: 0..150)
--    - Constrained.Enumerations for roles (User, Admin, Guest)
--    - Custom validators beyond range checking
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.String_Types; use Aclida.String_Types;

package Validation_App_Types is

   ---------------------------------------------------------------------------
   --  Custom Constrained Types
   ---------------------------------------------------------------------------

   --  Age must be 0-150 (validated automatically by Ada type system)
   type Age_Type is range 0 .. 150;

   --  Port must be in valid range (demonstrates another integer type)
   type Port_Number is range 1 .. 65_535;

   --  User roles (validated automatically, shown in help)
   type User_Role is (User, Admin, Guest);

   ---------------------------------------------------------------------------
   --  Typed Option Package Instantiations
   ---------------------------------------------------------------------------

   package Age_Options is new Aclida.CLI.Types.Constrained.Integers
     (T => Age_Type);

   package Port_Options is new Aclida.CLI.Types.Constrained.Integers
     (T => Port_Number);

   package Role_Options is new Aclida.CLI.Types.Constrained.Enumerations
     (T => User_Role);

   ---------------------------------------------------------------------------
   --  Custom Validators
   ---------------------------------------------------------------------------

   --  Custom validator: age must be at least 18 for admin role
   --  (Demonstrates custom validation beyond range checking)
   function Validate_Adult_Age
     (Value : Age_Type)
      return Aclida.CLI.Types.Validation_Result;

   --  Custom validator: port must not be privileged (>1024)
   function Validate_Non_Privileged_Port
     (Value : Port_Number)
      return Aclida.CLI.Types.Validation_Result;

   ---------------------------------------------------------------------------
   --  Option Definitions
   ---------------------------------------------------------------------------

   --  Age option with automatic 0..150 range validation
   --  Note: Custom validator (Validate_Adult_Age) is registered in body
   Age_Option : Aclida.CLI.Arguments.Argument_Access :=
     Age_Options.Create_Option
       (Long_Name   => To_String_Type ("age"),
        Short_Name  => 'a',
        Description => To_String_Type ("User age (must be 18+)"));

   --  Port option with range validation and custom validator for privileged ports
   --  Note: Custom validator (Validate_Non_Privileged_Port) is registered in body
   Port_Option : Aclida.CLI.Arguments.Argument_Access :=
     Port_Options.Create_Option
       (Long_Name   => To_String_Type ("port"),
        Short_Name  => 'p',
        Description => To_String_Type ("Server port (non-privileged)"),
        Default     => 8080);

   ---------------------------------------------------------------------------
   --  Register Custom Validators (call at elaboration)
   ---------------------------------------------------------------------------

   procedure Register_Validators;

   --  Role option with enum validation (shows allowed values in help)
   Role_Option : Aclida.CLI.Arguments.Argument_Access :=
     Role_Options.Create_Option
       (Long_Name   => To_String_Type ("role"),
        Short_Name  => 'r',
        Description => To_String_Type ("User role"),
        Default     => User);

   ---------------------------------------------------------------------------
   --  Deprecated Option Example
   ---------------------------------------------------------------------------

   --  Deprecated flag to demonstrate deprecation display in help
   Old_Verbose_Flag : Aclida.CLI.Arguments.Flag_Access :=
     Aclida.CLI.Arguments.New_Flag
       (Long_Name           => To_String_Type ("old-verbose"),
        Short_Name          => 'V',
        Description         => To_String_Type ("Old verbose mode"),
        Is_Deprecated       => True,
        Deprecation_Message => To_String_Type ("use --verbose instead"));

end Validation_App_Types;
