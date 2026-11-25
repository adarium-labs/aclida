-------------------------------------------------------------------------------
--  Aclida_Dump_Feed_Support - Test helper for the command-IR dump feed
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida_Dump_Feed_Support is

   procedure Add_Arg
     (Input      : in out Aclida.CLI.Command.Serialization.Dump_Input;
      Command_Id : Aclida.CLI.Command.Command_Id_Extended;
      Arg        : Aclida.CLI.Arguments.Argument_Access;
      Env_Bound  : Boolean := True;
      Builtin    : Boolean := False)
   is
      Status : Aclida.CLI.Command.Serialization.Feed_Result;
   begin
      Aclida.CLI.Command.Serialization.Add_Dump_Arg
        (Input, Command_Id, Arg, Status, Env_Bound => Env_Bound, Builtin => Builtin);
      if not Aclida.CLI.Command.Serialization.Feed_Results.Is_Ok (Status) then
         raise Program_Error with "dump feed refused a valid command owner";
      end if;
   end Add_Arg;

   procedure Add_Hook
     (Input      : in out Aclida.CLI.Command.Serialization.Dump_Input;
      Point      : Aclida.CLI.Hooks.Hook_Point_Name;
      Priority   : Natural;
      Command_Id : Aclida.CLI.Command.Command_Id_Extended)
   is
      Status : Aclida.CLI.Command.Serialization.Feed_Result;
   begin
      Aclida.CLI.Command.Serialization.Add_Dump_Hook (Input, Point, Priority, Command_Id, Status);
      if not Aclida.CLI.Command.Serialization.Feed_Results.Is_Ok (Status) then
         raise Program_Error with "dump feed refused a valid hook owner";
      end if;
   end Add_Hook;

end Aclida_Dump_Feed_Support;
