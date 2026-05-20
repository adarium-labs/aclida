-------------------------------------------------------------------------------
--  Hello World Handler - Captured-Handle Pattern Reference
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package is the CANONICAL REFERENCE for the captured-handle pattern
--  (FUNC-HCAA-001..005, ADR-0015).
--
--  Pattern summary
--  ---------------
--  1. Call a factory (Strings.Create_Argument / Strings.Create_Option /
--     New_Flag) at registration time and CAPTURE the returned handle as a
--     library-level constant.
--  2. Register the handle with the command (Add_Option / Add_Flag).
--  3. Inside the handler body, read parsed state through the CAPTURED HANDLE
--     — never through Ctx.Get_Argument, Ctx.Get_Option, Ctx.Get_Flag, or
--       Ctx.Get_Argument_Ref.
--
--  Three handle kinds demonstrated
--  ---------------------------------
--  Name_Arg      — Argument_Access  from Strings.Create_Argument  (positional)
--                    @relation(FUNC-HCAA-001)
--                    @relation(FUNC-HCAA-002)
--  Greeting_Opt  — Argument_Access  from Strings.Create_Option    (named option)
--                    @relation(FUNC-HCAA-001)
--                    @relation(FUNC-HCAA-002)
--  Excited_Flag  — Flag_Access      from New_Flag                 (boolean flag)
--                    @relation(FUNC-HCAA-001)
--                    @relation(FUNC-HCAA-003)
--
--  Handler identity invariant (FUNC-HCAA-004): the same access object
--  allocated here is the one whose state is mutated by the parser at
--  run-time — no copy, no string-keyed indirection.
--  @relation(FUNC-HCAA-004)
--
--  No name/index lookups (FUNC-HCAA-005, ADR-0015): the handler body
--  contains zero calls to Ctx.Get_Argument, Ctx.Get_Option, Ctx.Get_Flag,
--  or Ctx.Get_Argument_Ref.
--  @relation(FUNC-HCAA-005)
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Hello_World_Handler is

   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   ---------------------------------------------------------------------------
   --  Captured Handles  (Registration Site)
   --
   --  These constants are allocated once at elaboration time and registered
   --  with the Root_Command in hello_world.adb.  The parser writes parsed
   --  values directly into the objects they point to, so the handler can
   --  read them without any context lookup.
   ---------------------------------------------------------------------------

   --  Positional argument: the name to greet.
   --  Optional (arity 0..1); handler falls back to "World" when absent.
   --  @relation(FUNC-HCAA-001)
   Name_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("name"),
        Description => To_String_Type ("Name to greet (default: World)"),
        Arity_In    => Args.Optional_Single_Arity);

   --  Named option: custom greeting prefix (--greeting / -g).
   --  Optional; handler falls back to "Hello" when absent.
   --  @relation(FUNC-HCAA-001)
   Greeting_Opt : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name   => To_String_Type ("greeting"),
        Short_Name  => 'g',
        Description => To_String_Type ("Greeting word to use (default: Hello)"),
        Arity_In    => Args.Optional_Single_Arity);

   --  Boolean flag: add an exclamation mark to the greeting (--excited / -e).
   --  @relation(FUNC-HCAA-001)
   Excited_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("excited"),
        Short_Name  => 'e',
        Description => To_String_Type ("Add exclamation mark to the greeting"));

   ---------------------------------------------------------------------------
   --  Handler
   --
   --  Reads all three handles exclusively — no Ctx lookups.
   --  @relation(FUNC-HCAA-002)
   --  @relation(FUNC-HCAA-003)
   --  @relation(FUNC-HCAA-005)
   ---------------------------------------------------------------------------

   procedure Handle_Greet (Context : in out Ctx.Execution_Context);

end Hello_World_Handler;
