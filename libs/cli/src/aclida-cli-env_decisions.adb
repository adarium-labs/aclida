-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Env_Decisions
  with SPARK_Mode
is

   function Binding (Class : Aclida.CLI.Env_Text.Env_Class; Presence_Only, Allow_Empty : Boolean) return Binding_Action
   is
   begin
      case Class is
         when Aclida.CLI.Env_Text.Unset     =>
            return Skip;

         when Aclida.CLI.Env_Text.Empty     =>
            return (if Allow_Empty then Bind else Skip);

         when Aclida.CLI.Env_Text.Present   =>
            return Bind;

         when Aclida.CLI.Env_Text.Oversized =>
            return (if Presence_Only then Bind else Reject_Oversized);
      end case;
   end Binding;

   function Binding_Of_Read
     (Failed : Boolean; Class : Aclida.CLI.Env_Text.Env_Class; Presence_Only, Allow_Empty : Boolean)
      return Binding_Action is
   begin
      if Failed then
         return Reject_Failed;
      end if;
      return Binding (Class, Presence_Only, Allow_Empty);
   end Binding_Of_Read;

   function Cursor_From_Env
     (Class : Aclida.CLI.Env_Text.Env_Class; Text : Aclida.UTF_8.UTF_8_String; Arg_Count : Natural) return Natural
   is
      Default : constant Natural := Arg_Count + 1;
   begin
      if Class /= Aclida.CLI.Env_Text.Present and then Class /= Aclida.CLI.Env_Text.Empty then
         return Default;
      end if;

      declare
         Parsed : constant Aclida.Conversion.Integer_Results.Result := Aclida.Conversion.To_Integer (Text);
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

   function Shell_Name_From_Env
     (Class : Aclida.CLI.Env_Text.Env_Class; Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      if Class = Aclida.CLI.Env_Text.Present or else Class = Aclida.CLI.Env_Text.Empty then
         return Text;
      end if;
      return "";
   end Shell_Name_From_Env;

end Aclida.CLI.Env_Decisions;
