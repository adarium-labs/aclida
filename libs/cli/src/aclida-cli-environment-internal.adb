-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Env_Text;
with Aclida.CLI.Ingress;
with Aclida.Conversion;

package body Aclida.CLI.Environment.Internal
  with SPARK_Mode => Off
is

   function Read_With_Limit (Name : String_Type; Limit : Natural) return Env_Reading is
      Key   : constant String := String_Types.To_UTF_8 (Name);
      Class : constant Aclida.CLI.Env_Text.Env_Class := Aclida.CLI.Env_Text.Classify (Key, Limit);
   begin
      case Class is
         when Aclida.CLI.Env_Text.Unset     =>
            return (Source => Unset, Value => Empty_String);

         when Aclida.CLI.Env_Text.Empty     =>
            return (Source => Empty, Value => Empty_String);

         when Aclida.CLI.Env_Text.Oversized =>
            return (Source => Oversized, Value => Empty_String);

         when Aclida.CLI.Env_Text.Present   =>
            return (Source => Present, Value => Aclida.CLI.Env_Text.Value (Key, Limit));
      end case;
   end Read_With_Limit;

   function Binding (Source : Env_Source; Presence_Only, Allow_Empty : Boolean) return Binding_Action is
   begin
      case Source is
         when Unset     =>
            return Skip;

         when Empty     =>
            return (if Allow_Empty then Bind else Skip);

         when Present   =>
            return Bind;

         when Oversized =>
            return (if Presence_Only then Bind else Reject_Oversized);
      end case;
   end Binding;

   function Cursor_From_Env (Reading : Env_Reading; Arg_Count : Natural) return Natural is
      Default : constant Natural := Arg_Count + 1;
   begin
      if Reading.Source /= Present and then Reading.Source /= Empty then
         return Default;
      end if;

      declare
         Parsed : constant Aclida.Conversion.Integer_Results.Result :=
           Aclida.CLI.Ingress.Cursor_Value (Reading.Value, Aclida.CLI.Ingress.Argv_Limit);
      begin
         if Aclida.Conversion.Integer_Results.Is_Success (Parsed)
           and then Aclida.Conversion.Integer_Results.Get_Value (Parsed) >= 0
           and then Aclida.Conversion.Integer_Results.Get_Value (Parsed) <= Arg_Count
         then
            return Aclida.Conversion.Integer_Results.Get_Value (Parsed) + 1;
         end if;
      end;
      return Default;
   end Cursor_From_Env;

   function Shell_Name_From_Env (Reading : Env_Reading) return String_Type is
   begin
      if Reading.Source = Present or else Reading.Source = Empty then
         return Reading.Value;
      end if;
      return Empty_String;
   end Shell_Name_From_Env;

   function Oversized_Diagnostic return Aclida.CLI.Diagnostics.Diagnostic is
   begin
      return Aclida.CLI.Diagnostics.Error ("invalid-env-value", To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
   end Oversized_Diagnostic;

end Aclida.CLI.Environment.Internal;
