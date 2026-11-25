-------------------------------------------------------------------------------
--  Aclida_Dump_Feed_Support - Test helper for the command-IR dump feed
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Dump_Feed_Support
--
--  Purpose: Test-only wrapper around Aclida.CLI.Command.Serialization.
--           Add_Dump_Arg for suites that feed valid owners: it checks the
--           outcome of the feed builder and raises when it is a failure, so
--           a refused valid owner fails the test instead of being ignored.
--
--  Requirements Coverage: support package (no requirement of its own).
--
--  External Effects: None.

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Serialization;
with Aclida.CLI.Hooks;

package Aclida_Dump_Feed_Support is

   --  Add one captured-handle feed entry for a valid owner.
   --  @raise Program_Error when the feed refuses Command_Id (a valid owner
   --          must be accepted, Q7 of the P7e study).
   procedure Add_Arg
     (Input      : in out Aclida.CLI.Command.Serialization.Dump_Input;
      Command_Id : Aclida.CLI.Command.Command_Id_Extended;
      Arg        : Aclida.CLI.Arguments.Argument_Access;
      Env_Bound  : Boolean := True;
      Builtin    : Boolean := False);

   --  Add one registered hook for a valid owner.
   --  @raise Program_Error when the feed refuses Command_Id (a valid owner
   --          must be accepted, llr_21.28).
   procedure Add_Hook
     (Input      : in out Aclida.CLI.Command.Serialization.Dump_Input;
      Point      : Aclida.CLI.Hooks.Hook_Point_Name;
      Priority   : Natural;
      Command_Id : Aclida.CLI.Command.Command_Id_Extended);

end Aclida_Dump_Feed_Support;
