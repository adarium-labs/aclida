-------------------------------------------------------------------------------
--  Aclida.CLI.Dump_Feed - Owner Rule of the Command IR Dump Feed (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Dump_Feed
  with SPARK_Mode => Off
is

   package Cmd renames Aclida.CLI.Command;

   --  @relation(REQ-IRJSON-001)
   function Is_Dump_Owner
     (Input : Aclida.CLI.Command.Serialization.Dump_Input; Command_Id : Cmd.Command_Id_Extended) return Boolean is
   begin
      if Command_Id = Cmd.No_Command then
         return True;
      end if;
      if Natural (Command_Id) > Cmd.Command_Count (Input.Registry.Constant_Reference) then
         return False;
      end if;
      declare
         Current : Cmd.Command_Id_Extended := Command_Id;
      begin
         while Current /= Cmd.No_Command and then Current /= Cmd.Command_Id_Extended (Input.Root_Id) loop
            Current := Cmd.Get_Parent_Command (Input.Registry.Constant_Reference, Cmd.Command_Id (Current));
         end loop;
         return Current /= Cmd.No_Command;
      end;
   end Is_Dump_Owner;

   --  @relation(REQ-IRJSON-001)
   procedure Add_Registered_Dump_Arg
     (Input      : in out Aclida.CLI.Command.Serialization.Dump_Input;
      Command_Id : Cmd.Command_Id_Extended;
      Arg        : Aclida.CLI.Arguments.Argument_Access;
      Env_Bound  : Boolean := True;
      Builtin    : Boolean := False) is
   begin
      Input.Count := Input.Count + 1;
      Input.Args (Input.Count) := (Command_Id => Command_Id, Handle => Arg, Env_Bound => Env_Bound, Builtin => Builtin);
   end Add_Registered_Dump_Arg;

   --  @relation(REQ-IRJSON-020)
   procedure Add_Registered_Dump_Hook
     (Input      : in out Aclida.CLI.Command.Serialization.Dump_Input;
      Point      : Aclida.CLI.Hooks.Hook_Point_Name;
      Priority   : Natural;
      Command_Id : Cmd.Command_Id_Extended) is
   begin
      Aclida.CLI.Command.Serialization.Hook_Feed_Vectors.Append
        (Input.Hooks,
         Aclida.CLI.Command.Serialization.Hook_Feed_Entry'
           (Point => Point, Priority => Priority, Command_Id => Command_Id));
   end Add_Registered_Dump_Hook;

end Aclida.CLI.Dump_Feed;
