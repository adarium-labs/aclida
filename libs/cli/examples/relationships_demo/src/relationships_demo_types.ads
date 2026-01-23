-------------------------------------------------------------------------------
--  Relationships Demo Types - Type Definitions for Extended Rules Demo
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This package defines the custom types and typed option instantiations
--  for demonstrating extended relationship rules:
--    - Login_Method enum for Requires_If_All demo
--    - Age integer for custom validator demo
--    - Mode enum for Conflicts_If demo
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.String_Types; use Aclida.String_Types;

package Relationships_Demo_Types is

   ---------------------------------------------------------------------------
   --  Custom Types with Constraints
   ---------------------------------------------------------------------------

   --  Login method: for Requires_If_All demo
   --  If Basic, then --username and --password are required
   type Login_Method is (None, Basic, Bearer, OAuth);

   --  Access mode: for Conflicts_If demo
   --  If Restricted, then --admin flag is forbidden
   type Access_Mode is (Normal, Restricted, Admin_Only);

   --  Age: for custom validator demo
   --  If age < 18, certain options are forbidden
   subtype Age_Range is Natural range 0 .. 150;

   ---------------------------------------------------------------------------
   --  Typed Option Package Instantiations
   ---------------------------------------------------------------------------

   --  Enumeration option package for Login_Method
   package Login_Method_Options is new Aclida.CLI.Types.Constrained.Enumerations
     (T => Login_Method);

   --  Enumeration option package for Access_Mode
   package Access_Mode_Options is new Aclida.CLI.Types.Constrained.Enumerations
     (T => Access_Mode);

   --  Integer option package for Age
   package Age_Options is new Aclida.CLI.Types.Constrained.Integers
     (T => Age_Range);

   ---------------------------------------------------------------------------
   --  Option Definitions (shared between main and handler)
   ---------------------------------------------------------------------------

   --  Login method option for Requires_If_All demo
   --  If --login-method=Basic, then --username and --password are required
   Login_Method_Option : Aclida.CLI.Arguments.Argument_Access :=
     Login_Method_Options.Create_Option
       (Long_Name   => To_String_Type ("login-method"),
        Short_Name  => 'l',
        Description => To_String_Type ("Authentication method"),
        Default     => None);

   --  Mode option for Conflicts_If demo
   --  If --mode=Restricted, then --admin is forbidden
   Mode_Option : Aclida.CLI.Arguments.Argument_Access :=
      Access_Mode_Options.Create_Option
        (Long_Name   => To_String_Type ("mode"),
         Short_Name  => 'm',
         Description => To_String_Type ("Access mode"),
         Default     => Normal);

   --  Age option for custom validator demo
   --  If age < 18, --nightclub is forbidden
   Age_Option : Aclida.CLI.Arguments.Argument_Access :=
     Age_Options.Create_Option
       (Long_Name   => To_String_Type ("age"),
        Short_Name  => 'a',
        Description => To_String_Type ("User age (for age-restricted features)"),
        Default     => 0);

end Relationships_Demo_Types;
