-------------------------------------------------------------------------------
--  Showcase App Args — Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Elaboration-time wiring:
--    * Attach a custom instance-level validator to Install_Port_Opt
--    * Attach a type-level validator (no leading/trailing space) to every
--      string argument that benefits from it
--    * Attach built-in string constraints to Tag_Name_Arg:
--        Length_In_Range(3..32) + Allow_Only_Characters(a-z 0-9 -) + Require_Prefix("svc-")
--
-------------------------------------------------------------------------------

package body Showcase_App_Args is

   package S renames T.Strings_Pkg;

begin
   ----------------------------------------------------------------------------
   --  Custom validators
   ----------------------------------------------------------------------------

   T.Port_Numbers.Add_Validator
     (Install_Port_Opt, T.Validate_Non_Privileged_Port'Access);

   S.Set_Type_Validator
     (Install_Host_Opt, T.Validate_No_Whitespace'Access);

   S.Set_Type_Validator
     (Install_Package_Arg, T.Validate_No_Whitespace'Access);

   ----------------------------------------------------------------------------
   --  Built-in string constraints on Tag_Name_Arg
   ----------------------------------------------------------------------------

   S.Length_In_Range (Tag_Name_Arg, Min => 3, Max => 32);
   S.Allow_Only_Characters
     (Tag_Name_Arg,
      S.Alphanumeric_Characters (Case_Sensitive => S.Lowercase)
        & To_String_Type ("-"));
   S.Require_Prefix (Tag_Name_Arg, To_String_Type ("svc-"));

end Showcase_App_Args;
