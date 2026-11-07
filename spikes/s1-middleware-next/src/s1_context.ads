-------------------------------------------------------------------------------
--  S1_Context - Execution context and diagnostics, as in libs/cli (Off)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: S1_Context
--
--  Purpose: The state a middleware, handler or hook sees: the execution
--  context (phase, error message, exit code, should-exit) and the reported
--  diagnostics. The behaviour mirrors libs/cli (aclida-cli-context.adb,
--  aclida-cli-diagnostics.adb): Has_Error is the error phase, Set_Phase moves
--  the phase (and so clears an error), Set_Error sets the phase and the exit
--  code 1 when none is set.
--
--  Design Notes:
--    Reported is package state, as Diagnostics.Reported is in libs/cli. Chain
--    snapshots copy it with the context, and a restore puts both back.
--
--  External Effects: None beyond the package state Reported.
--  Thread Safety:    Not thread-safe (test support).
--  SPARK Status:     Off. The outcome summary is S1_Machine.Observed_Outcome.

with Ada.Strings.Unbounded;
with S1_Machine;

package S1_Context
  with SPARK_Mode => Off
is

   package M renames S1_Machine;

   use type M.Observed_Outcome;

   Exit_Usage_Error : constant Integer := 2;
   Exit_Internal    : constant Integer := 3;

   Max_Commands   : constant := 8;
   Max_Diagnostic : constant := 16;

   subtype Command_Id is Natural range 0 .. Max_Commands;
   No_Command : constant Command_Id := 0;

   type Execution_Phase is
     (Phase_Not_Started,
      Phase_Prerequisites,
      Phase_Pre_Hooks,
      Phase_Middleware,
      Phase_Handler,
      Phase_Post_Hooks,
      Phase_Completed,
      Phase_Error);

   type Context_State is record
      Phase       : Execution_Phase := Phase_Not_Started;
      Error_Msg   : Ada.Strings.Unbounded.Unbounded_String;
      Exit_Code   : Integer := 0;
      Should_Exit : Boolean := False;
   end record;

   type Execution_Context is record
      Command : Command_Id := 1;
      State   : Context_State;
   end record;

   type Severity is (Info, Warning, Error);

   type Diagnostic is record
      Severity_Level : S1_Context.Severity := Info;
      Id             : Ada.Strings.Unbounded.Unbounded_String;
      Text           : Ada.Strings.Unbounded.Unbounded_String;
      Has_Exit_Code  : Boolean := False;
      Exit_Value     : Integer := 0;
   end record;

   --  A copy-by-value list: snapshots copy it with the context.
   type Diagnostic_Array is array (1 .. Max_Diagnostic) of Diagnostic;

   type Diagnostic_List is record
      Count : Natural := 0;
      Items : Diagnostic_Array;
   end record;

   function Error_Diagnostic (Id : String; Text : String) return Diagnostic;

   function Create_Context (Command : Command_Id) return Execution_Context;

   function Get_Phase (Ctx : Execution_Context) return Execution_Phase;
   procedure Set_Phase (Ctx : in out Execution_Context; Phase : Execution_Phase);

   --  Has_Error is the error phase, as in libs/cli.
   function Has_Error (Ctx : Execution_Context) return Boolean;
   procedure Set_Error (Ctx : in out Execution_Context; Message : String);
   function Get_Error_Message (Ctx : Execution_Context) return String;

   function Get_Exit_Code (Ctx : Execution_Context) return Integer;
   procedure Set_Exit_Code (Ctx : in out Execution_Context; Exit_Code : Integer);

   function Should_Exit (Ctx : Execution_Context) return Boolean;

   --  The observed summary the core tracks: Error, else Nonzero_Exit, else Clean.
   function Observed (Ctx : Execution_Context) return M.Observed_Outcome;

   --  Report: records the diagnostic, and an Error diagnostic also sets the
   --  error (libs/cli Ctx.Report).
   procedure Report (Ctx : in out Execution_Context; D : Diagnostic);

   --  The reported diagnostics (package state, as Diagnostics.Reported).
   function Reported return Diagnostic_List;
   function Reported_Count return Natural;
   procedure Restore_Reported (List : Diagnostic_List);
   procedure Clear_Reported;

end S1_Context;
