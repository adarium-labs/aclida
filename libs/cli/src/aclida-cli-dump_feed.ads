-------------------------------------------------------------------------------
--  Aclida.CLI.Dump_Feed - Owner Rule of the Command IR Dump Feed (Private)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Dump_Feed
--
--  Purpose:
--    The owner rule of a captured-handle feed entry of the Command IR dump
--    (llr_21_command_ir_json_dump.27) and the unchecked append that rule
--    guards, for the callers inside the framework that read each owner from
--    the registry they dump.
--
--  Design Notes:
--    A PRIVATE child of Aclida.CLI, like Aclida.CLI.Recording: only the
--    framework (Command.Serialization, Commands.Root_Command) can `with` it,
--    so the application-facing feed API stays Add_Dump_Arg with its result
--    (Q7, human 2026-11-24 / 2026-11-25) and no further public entry point
--    or precondition exists (Q11).  Add_Dump_Arg checks Is_Dump_Owner and
--    appends through Add_Registered_Dump_Arg; the __dump-registry handler
--    appends through Add_Registered_Dump_Arg directly, because the owners it
--    feeds come from the registry of the root it dumps (the dump's Root_Id),
--    so the precondition holds by construction and no failure branch exists.
--
--  SPARK Status: Not Applicable (SPARK_Mode Off, like the serializer whose
--    Dump_Input it appends to).
--
--  Requirements Coverage:
--    @relation(REQ-IRJSON-001)

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Serialization;
with Aclida.CLI.Hooks;

private package Aclida.CLI.Dump_Feed
  with SPARK_Mode => Off
is

   --  True when Command_Id may own a feed entry of the document Input
   --  describes: No_Command (root-scoped metadata), or a command of the tree
   --  the dump walks, that is Input.Root_Id itself or one of its descendants
   --  (llr_21.27, human 2026-11-25).  False for an ID past the registry and
   --  for a registered command outside the subtree of Input.Root_Id.
   --
   --  @relation(REQ-IRJSON-001)
   function Is_Dump_Owner
     (Input : Aclida.CLI.Command.Serialization.Dump_Input; Command_Id : Aclida.CLI.Command.Command_Id_Extended)
      return Boolean;

   --  Append one feed entry whose owner is already known to be valid: no
   --  result, the contract states the owner rule instead.
   --
   --  **Preconditions:**
   --    - Input.Count < Max_Registry_Args (feed capacity not exhausted).
   --    - Is_Dump_Owner (Input, Command_Id).
   --
   --  @relation(REQ-IRJSON-001)
   procedure Add_Registered_Dump_Arg
     (Input      : in out Aclida.CLI.Command.Serialization.Dump_Input;
      Command_Id : Aclida.CLI.Command.Command_Id_Extended;
      Arg        : Aclida.CLI.Arguments.Argument_Access;
      Env_Bound  : Boolean := True;
      Builtin    : Boolean := False)
   with
     Pre =>
       Input.Count < Aclida.CLI.Command.Serialization.Max_Registry_Args and then Is_Dump_Owner (Input, Command_Id);

   --  Append one hook whose owner is already known to be valid (the same
   --  owner rule as Add_Registered_Dump_Arg; llr_21.28).
   --
   --  **Preconditions:**
   --    - Is_Dump_Owner (Input, Command_Id).
   --
   --  @relation(REQ-IRJSON-020)
   procedure Add_Registered_Dump_Hook
     (Input      : in out Aclida.CLI.Command.Serialization.Dump_Input;
      Point      : Aclida.CLI.Hooks.Hook_Point_Name;
      Priority   : Natural;
      Command_Id : Aclida.CLI.Command.Command_Id_Extended)
   with Pre => Is_Dump_Owner (Input, Command_Id);

end Aclida.CLI.Dump_Feed;
