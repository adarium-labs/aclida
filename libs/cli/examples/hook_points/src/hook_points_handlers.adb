-------------------------------------------------------------------------------
--  Hook Points Handlers - Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Implementation of all hook procedures and command handlers for the
--  hook_points_example. These are defined at library level to satisfy
--  Ada accessibility requirements for access-to-subprogram types.
--
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;
with Ada.Text_IO;
with String_Types; use String_Types;

package body Hook_Points_Handlers is

   package IO renames Ada.Text_IO;

   --  Read Key from the shared Hook_Context of the current hook point.
   --  Returns Empty_String when no hook wrote it.  @relation(FUNC-HOOK-004)
   function Read_Hook_Context (Hook_Ctx : Hks.Hook_Context; Key : String_Type) return String_Type is
   begin
      for I in 1 .. Natural (Hks.Hook_Context_Vectors.Length (Hook_Ctx)) loop
         declare
            Item : constant Hks.Hook_Context_Entry := Hks.Hook_Context_Vectors.Element (Hook_Ctx, I);
         begin
            if Item.Key = Key then
               return Item.Value;
            end if;
         end;
      end loop;
      return Empty_String;
   end Read_Hook_Context;

   --  Store a metadata value of the run. A new key takes a place only while the store has room
   --  (Metadata_Count < Max_Metadata): a full store is reported on standard error, and the value is not stored.
   procedure Store_Metadata (Context : in out Ctx.Execution_Context; Key : String; Value : String) is
   begin
      if Ctx.Has_Metadata (Context, Key) or else Ctx.Metadata_Count (Context) < Ctx.Max_Metadata then
         Ctx.Set_Metadata (Context, Key, Value);
      else
         IO.Put_Line (IO.Standard_Error, "[metadata] store full, not stored: " & Key);
      end if;
   end Store_Metadata;

   -------------------------------------------------------------------------
   --  (a) On_Initialize_Load_Config
   --  Global lifecycle hook. Guaranteed category: fires before parsing.
   --  Demonstrates: Hook_Context for intra-point data flow, Hook_Continue.
   --  @relation(FUNC-HOOK-006)
   -------------------------------------------------------------------------

   procedure On_Initialize_Load_Config
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("[On_Initialize] Loading configuration...");

      --  Use Hook_Ctx to pass data to later hooks at this same hook point.
      --  Hook_Context is scope-limited: it is cleared between hook points,
      --  so data that must survive into subsequent phases should be stored
      --  in Execution_Context metadata instead.
      if Natural (Hks.Hook_Context_Vectors.Length (Hook_Ctx)) < Hks.Max_Hook_Context_Entries then
         Hks.Hook_Context_Vectors.Append
           (Container => Hook_Ctx,
            New_Item  => (Key => To_String_Type ("config_loaded"), Value => To_String_Type ("true")));
      end if;

      IO.Put_Line ("[On_Initialize] Configuration loaded successfully.");
      Result := Hks.Hook_Types.Hook_Continue;
   end On_Initialize_Load_Config;

   -------------------------------------------------------------------------
   --  (b) On_Finalize_Print_Stats
   --  Global lifecycle hook. Guaranteed category: fires even on error paths.
   --  Demonstrates: reading Execution_Context metadata, Hook_Continue.
   --  @relation(FUNC-HOOK-006)
   -------------------------------------------------------------------------

   procedure On_Finalize_Print_Stats
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      IO.Put_Line ("[On_Finalize] Cleaning up resources...");

      --  Read metadata set by earlier hooks or handlers
      if Ctx.Has_Metadata (Context, "deployments_count") then
         --  XXX(t3): lossy Ada.Text_IO boundary, migrate via T3/T8
         IO.Put_Line
           ("[On_Finalize] Total deployments this session: " & Ctx.Get_Metadata (Context, "deployments_count"));
      end if;

      if Ctx.Has_Metadata (Context, "last_environment") then
         --  XXX(t3): lossy Ada.Text_IO boundary, migrate via T3/T8
         IO.Put_Line ("[On_Finalize] Last environment: " & Ctx.Get_Metadata (Context, "last_environment"));
      end if;

      IO.Put_Line ("[On_Finalize] Shutdown complete.");
      Result := Hks.Hook_Types.Hook_Continue;
   end On_Finalize_Print_Stats;

   -------------------------------------------------------------------------
   --  On_Parse_Error_Log
   --  Global event hook: the command line could not be parsed.
   --  @relation(FUNC-HOOK-006)
   -------------------------------------------------------------------------

   procedure On_Parse_Error_Log
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      IO.Put_Line ("[On_Parse_Error] The command line was rejected");
      Result := Hks.Hook_Types.Hook_Continue;
   end On_Parse_Error_Log;

   -------------------------------------------------------------------------
   --  (c) On_Pre_Handler_Auth_Check
   --  Per-command hook for 'deploy'. Lifecycle category.
   --  Demonstrates: per-command hook registration, Hook_Context for
   --  intra-point communication, Hook_Continue.
   --  @relation(FUNC-HOOK-003)
   -------------------------------------------------------------------------

   procedure On_Pre_Handler_Auth_Check
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
      Environment : constant String :=
        (if Strings.Has_Value (Environment_Arg) then Strings.Get_Value (Environment_Arg) else "");
      --  Only the three documented environments are authorized.  The decision
      --  is published in Hook_Context so the next hook at this point reads it
      --  and can reject the run with Hook_Error (FUNC-HOOK-004).
      Authorized  : constant Boolean :=
        Environment = "production" or else Environment = "staging" or else Environment = "dev";
   begin
      IO.Put_Line ("[On_Pre_Handler] Authentication check...");

      if Natural (Hks.Hook_Context_Vectors.Length (Hook_Ctx)) < Hks.Max_Hook_Context_Entries then
         Hks.Hook_Context_Vectors.Append
           (Container => Hook_Ctx,
            New_Item  =>
              (Key   => To_String_Type ("authenticated"),
               Value => (if Authorized then To_String_Type ("true") else To_String_Type ("false"))));
      end if;

      if Authorized then
         IO.Put_Line ("[On_Pre_Handler] Authentication verified.");
      else
         IO.Put_Line ("[On_Pre_Handler] Authentication failed for environment: " & Environment & ".");
      end if;

      Result := Hks.Hook_Types.Hook_Continue;
   end On_Pre_Handler_Auth_Check;

   -------------------------------------------------------------------------
   --  (d) On_Validation_Success_Log
   --  Global hook that fires after all validation passes.
   --  Demonstrates: Hook_Continue, reading command context.
   --  @relation(FUNC-HOOK-002)
   -------------------------------------------------------------------------

   procedure On_Validation_Success_Log
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result) is
   begin
      --  Log the command path that was validated
      if Ctx.Has_Command (Context) then
         --  XXX(t3): lossy Ada.Text_IO boundary, migrate via T3/T8
         IO.Put_Line ("[On_Validation_Success] Command validated: " & Ctx.Get_Command_Name (Context));
      end if;

      --  Mark that validation logging has occurred via Hook_Context.
      --  Hook_Context data only survives within this hook point; it is
      --  cleared before the next hook point executes (On_Pre_Handler).
      if Natural (Hks.Hook_Context_Vectors.Length (Hook_Ctx)) < Hks.Max_Hook_Context_Entries then
         Hks.Hook_Context_Vectors.Append
           (Container => Hook_Ctx,
            New_Item  => (Key => To_String_Type ("validation_logged"), Value => To_String_Type ("true")));
      end if;

      Result := Hks.Hook_Types.Hook_Continue;
   end On_Validation_Success_Log;

   -------------------------------------------------------------------------
   --  (e) On_Pre_Handler_Dry_Run_Check
   --  Per-command hook for 'deploy'. Lifecycle category.
   --  Demonstrates: Hook_Short_Circuit to skip the remaining On_Pre_Handler
   --  hooks (the handler itself still runs),
   --  Hook_Continue to proceed normally, Execution_Context metadata.
   --  @relation(FUNC-HOOK-004)
   -------------------------------------------------------------------------

   procedure On_Pre_Handler_Dry_Run_Check
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      Authenticated : constant String_Type := Read_Hook_Context (Hook_Ctx, To_String_Type ("authenticated"));
   begin
      --  Read the entry the auth hook wrote at this same hook point: this is
      --  the Hook_Context data flow (FUNC-HOOK-004).
      IO.Put_Line
        ("[On_Pre_Handler] Hook_Context authenticated=" & To_Latin_1 (Authenticated) & " read by the dry-run hook");

      if Authenticated /= To_String_Type ("true") then
         --  A failing authentication is a Hook_Error: it aborts the run at
         --  this Lifecycle point with a diagnostic (FUNC-HOOK-004).
         Ctx.Set_Error
           (Context,
            To_String_Type
              ("authentication rejected for environment '"
               & (if Strings.Has_Value (Environment_Arg) then Strings.Get_Value (Environment_Arg) else "")
               & "'"));
         Result := Hks.Hook_Types.Hook_Error;
         return;
      end if;

      if Args.Get_Flag (Dry_Run_Flag) then
         IO.Put_Line ("[On_Pre_Handler] --dry-run flag set; skipping actual deployment.");
         IO.Put_Line
           ("[On_Pre_Handler] Would deploy to: "
            & (if Strings.Has_Value (Environment_Arg) then Strings.Get_Value (Environment_Arg) else "(unspecified)"));

         --  Set metadata so On_Finalize can report it
         Store_Metadata (Context, "dry_run", "true");
         Ctx.Set_Exit_Code (Context, 0);

         --  Hook_Short_Circuit at a Lifecycle point stops remaining hooks
         --  at this point and proceeds to the next phase.
         Result := Hks.Hook_Types.Hook_Short_Circuit;
      else
         IO.Put_Line ("[On_Pre_Handler] Proceeding with real deployment...");
         Result := Hks.Hook_Types.Hook_Continue;
      end if;
   end On_Pre_Handler_Dry_Run_Check;

   -------------------------------------------------------------------------
   --  On_Post_Handler_Report
   --  Global lifecycle hook that runs after the handler completes.
   --  Demonstrates: reading metadata written by handlers.
   -------------------------------------------------------------------------

   procedure On_Post_Handler_Report
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      IO.Put_Line ("[On_Post_Handler] Post-deployment reporting...");

      if Ctx.Has_Metadata (Context, "deploy_result") then
         --  XXX(t3): lossy Ada.Text_IO boundary, migrate via T3/T8
         IO.Put_Line ("[On_Post_Handler] Deploy result: " & Ctx.Get_Metadata (Context, "deploy_result"));
      end if;

      Result := Hks.Hook_Types.Hook_Continue;
   end On_Post_Handler_Report;

   -------------------------------------------------------------------------
   --  Command Handlers
   -------------------------------------------------------------------------

   --  Handler for 'deploy' command -- the main deployment action
   procedure Handle_Deploy (Context : in out Ctx.Execution_Context) is
   begin
      --  Hook_Short_Circuit skips the remaining On_Pre_Handler hooks, not
      --  the handler: the dry-run hook leaves "dry_run" in the metadata and
      --  the handler honours it.
      if Ctx.Has_Metadata (Context, "dry_run") then
         IO.Put_Line ("[Handler:deploy] Dry run: nothing deployed.");
         return;
      end if;

      IO.Put_Line ("[Handler:deploy] Executing deployment...");

      if Strings.Has_Value (Environment_Arg) then
         IO.Put_Line ("[Handler:deploy] Deploying to: " & Strings.Get_Value (Environment_Arg));
      end if;

      --  Store deployment info in context metadata for later hooks
      Store_Metadata
        (Context,
         "last_environment",
         (if Strings.Has_Value (Environment_Arg) then Strings.Get_Value (Environment_Arg) else "unknown"));

      Store_Metadata (Context, "deploy_result", "success");

      --  Increment deployment counter in metadata
      declare
         --  XXX(t3): lossy Natural'Value boundary, migrate via T3/T4
         Count_Str : constant String :=
           (if Ctx.Has_Metadata (Context, "deployments_count")
            then Ctx.Get_Metadata (Context, "deployments_count")
            else "0");
         New_Count : constant String :=
           Ada.Strings.Fixed.Trim (Natural'Image (Natural'Value (Count_Str) + 1), Ada.Strings.Left);
      begin
         Store_Metadata (Context, "deployments_count", New_Count);
      end;

      IO.Put_Line ("[Handler:deploy] Deployment complete.");
   end Handle_Deploy;

   --  Handler for 'rollback' command
   procedure Handle_Rollback (Context : in out Ctx.Execution_Context) is
   begin
      IO.Put_Line ("[Handler:rollback] Rolling back deployment...");

      if Strings.Has_Value (Environment_Arg) then
         IO.Put_Line ("[Handler:rollback] Rolling back: " & Strings.Get_Value (Environment_Arg));
      end if;

      Store_Metadata (Context, "deploy_result", "rolled_back");

      IO.Put_Line ("[Handler:rollback] Rollback complete.");
   end Handle_Rollback;

   --  Handler for 'status' command
   procedure Handle_Status (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("[Handler:status] Checking deployment status...");

      if Strings.Has_Value (Environment_Arg) then
         IO.Put_Line ("[Handler:status] Status for: " & Strings.Get_Value (Environment_Arg));
      end if;

      IO.Put_Line ("[Handler:status] Status: healthy");
   end Handle_Status;

end Hook_Points_Handlers;
