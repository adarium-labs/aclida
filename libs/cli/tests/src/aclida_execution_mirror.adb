-------------------------------------------------------------------------------
--  Aclida_Execution_Mirror - Mirror check of the observed execution status (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions;
with String_Types; use String_Types;
with Aclida.CLI.Context.Observation;
with Aclida.CLI.Execution_Machine;

package body Aclida_Execution_Mirror is

   package Ctx renames Aclida.CLI.Context;
   package Exec renames Aclida.CLI.Execution;
   package Obs renames Aclida.CLI.Context.Observation;
   package Mach renames Aclida.CLI.Execution_Machine;

   use type Mach.Run_Phase;
   use type Mach.Write_Count;

   procedure Assert_Mirror (Context : Ctx.Execution_Context) is
      Seen     : constant Mach.Observed := Obs.Observe (Context);
      Expected : constant Mach.Run_Phase :=
        (case Ctx.Get_Phase (Context) is
           when Ctx.Phase_Prerequisites => Mach.Phase_Prerequisites,
           when Ctx.Phase_Pre_Hooks     => Mach.Phase_Pre_Hooks,
           when Ctx.Phase_Middleware    => Mach.Phase_Middleware,
           when Ctx.Phase_Handler       => Mach.Phase_Handler,
           when Ctx.Phase_Post_Hooks    => Mach.Phase_Post_Hooks,
           when Ctx.Phase_Completed     => Mach.Phase_Completed,
           when Ctx.Phase_Error         => Mach.Phase_Error,
           when Ctx.Phase_Not_Started
              | Ctx.Phase_Initialize
              | Ctx.Phase_Pre_Parse
              | Ctx.Phase_Post_Parse
              | Ctx.Phase_Validation_Success
              | Ctx.Phase_Validation_Failure
              | Ctx.Phase_Command_Not_Found
              | Ctx.Phase_Parse_Error
              | Ctx.Phase_Finalize      => Mach.Phase_Other);
   begin
      AUnit.Assertions.Assert (Seen.Phase = Expected, "observed phase differs from Get_Phase");
      AUnit.Assertions.Assert
        (Seen.Exit_Code = Ctx.Get_Exit_Code (Context), "observed exit code differs from Get_Exit_Code");
      AUnit.Assertions.Assert
        (Seen.Should_Exit = Ctx.Should_Exit (Context), "observed should-exit differs from Should_Exit");
      AUnit.Assertions.Assert
        (Seen.Writes = Mach.Write_Count (Ctx.Error_Write_Count (Context)),
         "observed write count differs from Error_Write_Count");
      AUnit.Assertions.Assert
        (Seen.Message_Recorded = (Length (To_String_Type (Ctx.Get_Error_Message (Context))) > 0),
         "observed message flag differs from Get_Error_Message");
      AUnit.Assertions.Assert
        (Mach.Has_Error (Seen) = Ctx.Has_Error (Context), "observed error differs from Has_Error");
      AUnit.Assertions.Assert
        (Mach.Has_Failure (Seen) = Ctx.Has_Failure (Context), "observed failure differs from Has_Failure");
   end Assert_Mirror;

   procedure Execute_Checked
     (Engine : Exec.Execution_Engine; Context : in out Ctx.Execution_Context; Result : out Exec.Execution_Result) is
   begin
      Exec.Execute_Command (Engine, Context, Result);
      Assert_Mirror (Context);
   end Execute_Checked;

   function Execute_Checked
     (Engine : Exec.Execution_Engine; Context : in out Ctx.Execution_Context) return Exec.Execution_Result
   is
      Result : constant Exec.Execution_Result := Exec.Execute_Command (Engine, Context);
   begin
      Assert_Mirror (Context);
      return Result;
   end Execute_Checked;

end Aclida_Execution_Mirror;
