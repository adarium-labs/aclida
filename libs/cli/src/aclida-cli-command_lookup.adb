-------------------------------------------------------------------------------
--  Aclida.CLI.Command_Lookup - Byte-Level Command Name Lookup (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8.Case_Mapping;

package body Aclida.CLI.Command_Lookup
  with SPARK_Mode => On
is

   package Cmd renames Aclida.CLI.Command;

   function Same_Name (Declared : Aclida.UTF_8.UTF_8_String; Name : Aclida.UTF_8.UTF_8_String) return Boolean is
   begin
      return Aclida.UTF_8.Case_Mapping.Simple_Lower (Declared) = Aclida.UTF_8.Case_Mapping.Simple_Lower (Name);
   end Same_Name;

   --  Primary name first, then aliases, case-insensitively.
   function Named_Like
     (Registry : Cmd.Command_Registry; Sub_Id : Cmd.Command_Id; Name : Aclida.UTF_8.UTF_8_String) return Boolean
   is
      Sub : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
   begin
      if Same_Name (Cmd.Get_Name (Sub), Name) then
         return True;
      end if;

      for Index in 1 .. Cmd.Alias_Count (Sub) loop
         if Same_Name (Cmd.Get_Alias (Sub, Index), Name) then
            return True;
         end if;
      end loop;

      return False;
   end Named_Like;

   function Find_Subcommand_Text
     (Registry : Cmd.Command_Registry; Parent_Id : Cmd.Command_Id; Name : Aclida.UTF_8.UTF_8_String)
      return Cmd.Command_Id_Extended
   is
      Parent : constant Cmd.Command := Cmd.Get_Command (Registry, Parent_Id);
      Sub_Id : Cmd.Command_Id;
   begin
      for Index in 1 .. Cmd.Subcommand_Count (Parent) loop
         Sub_Id := Cmd.Get_Subcommand_Id (Parent, Index);

         if Named_Like (Registry, Sub_Id, Name) then
            return Cmd.Command_Id_Extended (Sub_Id);
         end if;
      end loop;

      return Cmd.No_Command;
   end Find_Subcommand_Text;

end Aclida.CLI.Command_Lookup;
