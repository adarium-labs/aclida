-------------------------------------------------------------------------------
--  Telemetry_Hooks - Hook Bodies Accessing Command Data
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;
with Ada.Text_IO;

with Aclida.CLI.Arguments;
with Aclida.UTF_8;
with String_Types; use String_Types;

with Telemetry_Config;
with Telemetry_Handlers;

package body Telemetry_Hooks is

   package Ctx renames Aclida.CLI.Context;
   package Hks renames Aclida.CLI.Hooks;
   package Args renames Aclida.CLI.Arguments;

   --  -----------------------------------------------------------------------
   --  Helper: format a telemetry event to console (simulated emitter)
   --  -----------------------------------------------------------------------
   procedure Emit_Event (Event_Name : String_Type; Payload : String_Type) is
      use Ada.Text_IO;
   begin
      if Telemetry_Config.Default_Console_Output then
         Put_Line ("[TELEMETRY] " & To_Latin_1 (Event_Name) & " | " & To_Latin_1 (Payload));
      end if;
   end Emit_Event;

   --  -----------------------------------------------------------------------
   --  Helper: read a metadata value from context, returning default if absent
   --  -----------------------------------------------------------------------
   function Get_Meta_Or_Default
     (Context : Ctx.Execution_Context; Key : Aclida.UTF_8.UTF_8_String; Default : Aclida.UTF_8.UTF_8_String)
      return Aclida.UTF_8.UTF_8_String is
   begin
      if Ctx.Has_Metadata (Context, Key) then
         return Ctx.Get_Metadata (Context, Key);
      else
         return Default;
      end if;
   end Get_Meta_Or_Default;

   --  -----------------------------------------------------------------------
   --  Telemetry_On_Post_Handler
   --  -----------------------------------------------------------------------
   --  Reads command identity, execution phase, and -- for the 'deploy'
   --  subcommand -- option/flag values directly from the captured handles
   --  defined in Telemetry_Handlers (FUNC-VCAR-XXX / FUNC-HCAA-005).
   --
   --  This demonstrates that hooks CAN access argument values directly when
   --  the handles are visible.  The Execution_Context metadata is reserved
   --  for framework-level and computed data, not for argument values.
   procedure Telemetry_On_Post_Handler
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      --  XXX(t3): lossy Ada.Text_IO boundary, migrate via T3/T8
      Cmd_Name : constant String := Ctx.Get_Command_Name (Context);
      --  A recorded failure takes precedence: the phase is Phase_Error while one is recorded, also in this hook
      --  (the lifecycle phase is not visible then). Has_Err tells whether a failure is recorded.
      Phase    : constant Ctx.Execution_Phase := Ctx.Get_Phase (Context);
      Has_Err  : constant Boolean := Ctx.Has_Error (Context);

      --  Computed result stored by the handler (not an argument/flag value).
      Deploy_Result : constant Aclida.UTF_8.UTF_8_String := Get_Meta_Or_Default (Context, "deploy_result", "n/a");

      Payload : String_Type;
   begin
      --  Build telemetry payload.  For the deploy command we read
      --  argument/flag values directly from the captured handles.
      if Cmd_Name = "deploy" then
         declare
            --  Read positional argument value through captured handle
            Deploy_Env : constant String_Type :=
              (if Args.Is_Set (Telemetry_Handlers.Environment_Arg)
               then To_String_Type (Args.Get_Value (Telemetry_Handlers.Environment_Arg))
               else To_String_Type ("unknown"));

            --  Read flag values through captured handles
            Deploy_Dry_Run : constant Boolean := Args.Get_Flag (Telemetry_Handlers.Dry_Run_Flag);

            Deploy_Verbose : constant Boolean := Args.Get_Flag (Telemetry_Handlers.Verbose_Flag);
         begin
            Payload :=
              To_String_Type
                ("cmd="
                 & Cmd_Name
                 & " phase="
                 & Ctx.Execution_Phase'Image (Phase)
                 & " error="
                 & Boolean'Image (Has_Err)
                 & " env="
                 & To_Latin_1 (Deploy_Env)
                 & " dry_run="
                 & Boolean'Image (Deploy_Dry_Run)
                 & " verbose="
                 & Boolean'Image (Deploy_Verbose)
                 & " result="
                 & Deploy_Result);
         end;
      else
         Payload :=
           To_String_Type
             ("cmd=" & Cmd_Name & " phase=" & Ctx.Execution_Phase'Image (Phase) & " error=" & Boolean'Image (Has_Err));
      end if;

      Emit_Event (Telemetry_Config.Event_Command_Executed, Payload);

      --  Store a marker in Hook_Context so other hooks at this point know
      --  telemetry was emitted.
      --  Note: Hook_Context is scope-limited to this hook point.
      declare
         Entry_Count : constant Natural := Natural (Hks.Hook_Context_Vectors.Length (Hook_Ctx));
      begin
         if Entry_Count < Hks.Max_Hook_Context_Entries then
            Hks.Hook_Context_Vectors.Append
              (Hook_Ctx, (Key => To_String_Type ("telemetry_emitted"), Value => To_String_Type ("true")));
         end if;
      end;

      Result := Hks.Hook_Types.Hook_Continue;
   end Telemetry_On_Post_Handler;

   --  -----------------------------------------------------------------------
   --  Telemetry_On_Finalize
   --  -----------------------------------------------------------------------
   --  Reads the final exit code and error message from Execution_Context
   --  and emits a "command.finalised" event.
   procedure Telemetry_On_Finalize
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
      Exit_C  : constant Integer := Ctx.Get_Exit_Code (Context);
      Has_Err : constant Boolean := Ctx.Has_Error (Context);
      --  XXX(t3): lossy Ada.Text_IO boundary, migrate via T3/T8
      Err_Msg : constant String :=
        (if Has_Err then To_Latin_1 (To_String_Type (Ctx.Get_Error_Message (Context))) else "");

      Payload : String_Type;
   begin
      Payload :=
        To_String_Type
          ("exit_code="
           & Ada.Strings.Fixed.Trim (Integer'Image (Exit_C), Ada.Strings.Left)
           & " has_error="
           & Boolean'Image (Has_Err)
           & (if Has_Err then " error_msg=""" & Err_Msg & """" else ""));

      Emit_Event (Telemetry_Config.Event_Command_Finalised, Payload);

      Result := Hks.Hook_Types.Hook_Continue;
   end Telemetry_On_Finalize;

   --  -----------------------------------------------------------------------
   --  Telemetry_On_Validation_Success
   --  -----------------------------------------------------------------------
   --  Demonstrates reading command data early in the pipeline (after
   --  validation succeeds, before the handler runs).
   procedure Telemetry_On_Validation_Success
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
      --  XXX(t3): lossy Ada.Text_IO boundary, migrate via T3/T8
      Cmd_Name : constant String := Ctx.Get_Command_Name (Context);
      Payload  : constant String_Type := To_String_Type ("cmd=" & Cmd_Name & " status=validation_ok");
   begin
      Emit_Event (To_String_Type ("command.validation_success"), Payload);
      Result := Hks.Hook_Types.Hook_Continue;
   end Telemetry_On_Validation_Success;

end Telemetry_Hooks;
