-------------------------------------------------------------------------------
--  Execution_Context_Negative_Get_Option - Must NOT compile (A40)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Application-style negative probe: only the shipped aclida_cli library is
--  `with`ed, then the execution context is asked for an option by plain name
--  through the removed two-argument `Get_Option (Ctx, Name)`.  FUNC-ECN-004
--  removed that accessor in favour of captured handles (or the retained
--  strategized overload), so the compiler must reject the call
--  (llr_6_execution_context_narrow.4).

with Aclida.CLI.Command;
with Aclida.CLI.Context;
with String_Types; use String_Types;

procedure Execution_Context_Negative_Get_Option is
   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;

   Path    : Cmd.Command_Path (Cmd.Max_Path_Depth);
   Context : Ctx.Execution_Context;
   Result  : Ctx.Option_Result;
begin
   Cmd.Path_Vectors.Append (Path, Cmd.Command_Id'First);
   Context := Ctx.Create_Context (Cmd.Command_Id'First, Path);

   --  The removed name-based accessor: exactly two arguments, no Strategy.
   Result := Ctx.Get_Option (Context, To_String_Type ("output"));
   pragma Unreferenced (Result);

   --@covers llr_6_execution_context_narrow.4
   null;
end Execution_Context_Negative_Get_Option;
