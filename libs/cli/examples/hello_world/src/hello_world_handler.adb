-------------------------------------------------------------------------------
--  Hello World Handler - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Handler body for the captured-handle pattern reference example.
--  This procedure contains ZERO calls to Ctx.Get_Argument, Ctx.Get_Option,
--  Ctx.Get_Flag, or Ctx.Get_Argument_Ref (FUNC-HCAA-005, ADR-0015).
--
-------------------------------------------------------------------------------

with Ada.Text_IO;

package body Hello_World_Handler is

   package IO renames Ada.Text_IO;

   ---------------------------------------------------------------------------
   --  Handle_Greet
   --
   --  Reads the three captured handles and prints a greeting.
   --
   --  Handle kinds used
   --  ------------------
   --  Name_Arg     : Argument_Access (positional)  — Strings.Has_Value + Get_Value
   --  Greeting_Opt : Argument_Access (named option) — Strings.Has_Value + Get_Value
   --  Excited_Flag : Flag_Access     (boolean flag) — Get_Flag
   --
   --  @relation(FUNC-HCAA-002)
   --  @relation(FUNC-HCAA-003)
   --  @relation(FUNC-HCAA-005)
   ---------------------------------------------------------------------------

   procedure Handle_Greet (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      --  Resolve the greeting word from the captured option handle.
      --  No context lookup — read directly through Greeting_Opt.
      Greeting : constant String :=
        (if Strings.Has_Value (Greeting_Opt) then To_Latin_1 (Strings.Get_Value (Greeting_Opt)) else "Hello");

      --  Resolve the name from the captured positional handle.
      --  No context lookup — read directly through Name_Arg.
      Name : constant String :=
        (if Strings.Has_Value (Name_Arg) then To_Latin_1 (Strings.Get_Value (Name_Arg)) else "World");

      --  Read the exclamation flag from the captured flag handle.
      --  No context lookup -- read directly through Excited_Flag.
      Punctuation : constant String := (if Args.Get_Flag (Excited_Flag) then "!" else ".");

   begin
      IO.Put_Line (Greeting & ", " & Name & Punctuation);
   end Handle_Greet;

end Hello_World_Handler;
