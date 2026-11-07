-------------------------------------------------------------------------------
--  S1_Context - Execution context and diagnostics (body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body S1_Context
  with SPARK_Mode => Off
is

   use Ada.Strings.Unbounded;

   Reported_List : Diagnostic_List;

   function Error_Diagnostic (Id : String; Text : String) return Diagnostic
   is (Severity_Level => Error, Id => To_Unbounded_String (Id), Text => To_Unbounded_String (Text), others => <>);

   function Create_Context (Command : Command_Id) return Execution_Context
   is (Command => Command, State => (others => <>));

   function Get_Phase (Ctx : Execution_Context) return Execution_Phase
   is (Ctx.State.Phase);

   procedure Set_Phase (Ctx : in out Execution_Context; Phase : Execution_Phase) is
   begin
      Ctx.State.Phase := Phase;
   end Set_Phase;

   function Has_Error (Ctx : Execution_Context) return Boolean
   is (Ctx.State.Phase = Phase_Error);

   procedure Set_Error (Ctx : in out Execution_Context; Message : String) is
   begin
      Ctx.State.Phase := Phase_Error;
      Ctx.State.Error_Msg := To_Unbounded_String (Message);
      Ctx.State.Should_Exit := True;
      if Ctx.State.Exit_Code = 0 then
         Ctx.State.Exit_Code := 1;
      end if;
   end Set_Error;

   function Get_Error_Message (Ctx : Execution_Context) return String
   is (To_String (Ctx.State.Error_Msg));

   function Get_Exit_Code (Ctx : Execution_Context) return Integer
   is (Ctx.State.Exit_Code);

   procedure Set_Exit_Code (Ctx : in out Execution_Context; Exit_Code : Integer) is
   begin
      Ctx.State.Exit_Code := Exit_Code;
   end Set_Exit_Code;

   function Should_Exit (Ctx : Execution_Context) return Boolean
   is (Ctx.State.Should_Exit);

   function Observed (Ctx : Execution_Context) return M.Observed_Outcome
   is (if Has_Error (Ctx) then M.Error
       elsif Ctx.State.Exit_Code /= 0 then M.Nonzero_Exit
       else M.Clean);

   procedure Record_Reported (D : Diagnostic) is
   begin
      Reported_List.Count := Reported_List.Count + 1;
      Reported_List.Items (Reported_List.Count) := D;
   end Record_Reported;

   procedure Report (Ctx : in out Execution_Context; D : Diagnostic) is
   begin
      Record_Reported (D);
      if D.Severity_Level = Error then
         Set_Error (Ctx, To_String (D.Text));
         Set_Exit_Code (Ctx, (if D.Has_Exit_Code then D.Exit_Value else Exit_Usage_Error));
      end if;
   end Report;

   function Reported return Diagnostic_List
   is (Reported_List);

   function Reported_Count return Natural
   is (Reported_List.Count);

   procedure Restore_Reported (List : Diagnostic_List) is
   begin
      Reported_List := List;
   end Restore_Reported;

   procedure Clear_Reported is
   begin
      Reported_List := (others => <>);
   end Clear_Reported;

end S1_Context;
