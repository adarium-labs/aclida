-------------------------------------------------------------------------------
--  Hello World Example — Captured-Handle Pattern Reference
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example is the CANONICAL REFERENCE for the captured-handle pattern
--  introduced by FUNC-HCAA-001..005 and mandated by ADR-0015.
--
--  Pattern overview
--  ----------------
--  1. At registration time, factory functions (Create_Argument / Create_Option /
--     New_Flag) return access values.  These are captured as library-level
--     constants in Hello_World_Handler.
--  2. The handles are registered with the Root_Command (Add_Argument / Add_Option / Add_Flag).
--  3. At run-time the parser populates the objects the handles point to.
--  4. Inside the handler body, values are read DIRECTLY through the captured
--     handles — no Ctx.Get_Argument, Ctx.Get_Option, or Ctx.Get_Flag calls.
--
--  Three handle kinds demonstrated
--  ---------------------------------
--  Handler.Name_Arg    — Argument_Access  from Create_Argument  (positional)
--  Handler.Greeting_Opt — Argument_Access from Create_Option    (named --greeting/-g)
--  Handler.Excited_Flag — Flag_Access     from New_Flag      (--excited/-e)
--
--  Requirements: FUNC-HCAA-001, FUNC-HCAA-002, FUNC-HCAA-003,
--                FUNC-HCAA-004, FUNC-HCAA-005
--  ADR: docs/adr/0015-ban-name-and-index-lookups-in-handlers.md
--
--  Usage:
--    hello_world                            -> "Hello, World."
--    hello_world Alice                      -> "Hello, Alice."
--    hello_world Alice --excited            -> "Hello, Alice!"
--    hello_world Alice --greeting Hi        -> "Hi, Alice."
--    hello_world Alice -g Hi -e             -> "Hi, Alice!"
--    hello_world --help                     -> auto-generated help
--    hello_world --version                  -> prints version
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Commands.Root_Command;
with Hello_World_Handler;

procedure Hello_World is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Handler renames Hello_World_Handler;

   use String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("hello_world"),
        --  UTF-8 source text: decoded, not read as Latin-1 by To_String_Type
        Description =>
          Get_Value_Or
            (From_UTF_8 (String'("Captured-handle pattern reference — greet a name")),
             To_String_Type ("Captured-handle pattern reference - greet a name")),
        Handler     => Handler.Handle_Greet'Access);

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("2.0.0"));

   --  Direct mode: positional tokens are argument values, not subcommand names.
   --  Required when the root command takes positional arguments directly.
   Root.Set_Direct_Mode (App);
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Register Captured Handles
   --
   --  Each factory was already called in Hello_World_Handler (library-level
   --  constants).  We register the SAME handles here so the parser writes
   --  parsed values into the objects pointed to by Handler.Name_Arg,
   --  Handler.Greeting_Opt, and Handler.Excited_Flag.
   --
   --  FUNC-HCAA-004: registration handle == execution handle (same access).
   ---------------------------------------------------------------------------

   --  Positional argument: [name]
   Root.Add_Argument (App, Handler.Name_Arg);

   --  Named option: --greeting / -g
   Root.Add_Option (App, Handler.Greeting_Opt);

   --  Boolean flag: --excited / -e
   Root.Add_Flag (App, Handler.Excited_Flag);

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Hello_World;
