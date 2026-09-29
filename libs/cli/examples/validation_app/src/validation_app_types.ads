-------------------------------------------------------------------------------
--  Validation App Types - Custom Types with Validators
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package demonstrates:
--    - Constrained.Integers with custom type (Age: 0..150)
--    - Constrained.Enumerations for roles with configurable CLI/help
--      representations
--    - Custom validators beyond range checking
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Enumerations;
with String_Types; use String_Types;

package Validation_App_Types is

   pragma Elaborate_Body;

   ---------------------------------------------------------------------------
   --  Custom Constrained Types
   ---------------------------------------------------------------------------

   type Age_Type is range 0 .. 150;

   type Port_Number is range 1 .. 65_535;

   --  User roles use Ada-oriented names while CLI/help shows friendlier values.
   type User_Role is (Role_Regular_User_Enum, Role_Administrator_Enum, Role_Guest_Mode_Enum);

   ---------------------------------------------------------------------------
   --  Typed Option Package Instantiations
   ---------------------------------------------------------------------------

   package Age_Options is new Aclida.CLI.Types.Constrained.Integers (T => Age_Type);

   package Port_Options is new Aclida.CLI.Types.Constrained.Integers (T => Port_Number);

   package Role_Options is new Aclida.CLI.Types.Constrained.Enumerations (T => User_Role);

   ---------------------------------------------------------------------------
   --  Custom Validators
   ---------------------------------------------------------------------------

   function Validate_Adult_Age (Value : Age_Type) return Aclida.CLI.Types.Validation_Result;

   function Validate_Non_Privileged_Port (Value : Port_Number) return Aclida.CLI.Types.Validation_Result;

   ---------------------------------------------------------------------------
   --  Option Definitions
   ---------------------------------------------------------------------------

   Age_Option : Aclida.CLI.Arguments.Argument_Access :=
     Age_Options.Create_Option
       (Long_Name   => To_String_Type ("age"),
        Short_Name  => 'a',
        Description => To_String_Type ("User age (must be 18+)"),
        Required    => True);

   Port_Option : Aclida.CLI.Arguments.Argument_Access :=
     Port_Options.Create_Option
       (Long_Name   => To_String_Type ("port"),
        Short_Name  => 'p',
        Description => To_String_Type ("Server port (non-privileged)"),
        Default     => 8080);

   procedure Register_Validators;

   --  Role option demonstrates trimmed and explicit enum representations.
   Role_Option : Aclida.CLI.Arguments.Argument_Access :=
     Role_Options.Create_Option
       (Long_Name   => To_String_Type ("role"),
        Short_Name  => 'r',
        Description => To_String_Type ("User role (custom enum representation demo)"),
        Default     => Role_Regular_User_Enum);

   ---------------------------------------------------------------------------
   --  Deprecated Option Example
   ---------------------------------------------------------------------------

   Old_Verbose_Flag : Aclida.CLI.Arguments.Flag_Access :=
     Aclida.CLI.Arguments.New_Flag
       (Long_Name           => To_String_Type ("old-verbose"),
        Short_Name          => 'V',
        Description         => To_String_Type ("Old verbose mode"),
        Is_Deprecated       => True,
        Deprecation_Message => To_String_Type ("use --verbose instead"));

end Validation_App_Types;
