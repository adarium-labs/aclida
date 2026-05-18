-------------------------------------------------------------------------------
--  Advanced Parsing Handlers - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Demonstrates handler patterns using the CAPTURED-HANDLE approach
--  (FUNC-HCAA-001..005):
--
--    - Flag state:  Verbose_Flag.Is_Set, Force_Flag.Is_Set
--    - Typed enum positional: Build_Opts.Has_Value / Get_Value (Build_Target_Arg)
--    - String positional: Host_Arg.Is_Set / Args.Get_Value (Host_Arg)
--    - Typed integer option: Port_Opts.Has_Value / Get_Value (Port_Option)
--    - Unknown parameter collection (FUNC-PARSE-007): iterate and display
--
--  No by-name context lookup (Ctx.Get_Flag / Ctx.Get_Argument /
--  Ctx.Get_Argument_Ref) is used anywhere in this file.
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Aclida.CLI.Arguments;
with Aclida.CLI.Parsing.AST;
with Advanced_Parsing_Types;

package body Advanced_Parsing_Handlers is

   package IO renames Ada.Text_IO;
   package AST renames Aclida.CLI.Parsing.AST;

   ---------------------------------------------------------------------------
   --  Root Handler
   ---------------------------------------------------------------------------

   procedure Handle_Root (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("deploy - a package deployment tool");
      IO.New_Line;
      IO.Put_Line ("Usage: deploy <command> [options]");
      IO.New_Line;
      IO.Put_Line ("Commands:");
      IO.Put_Line ("   build [target]   Build the application artifact");
      IO.Put_Line ("   push             Push artifact to registry");
      IO.Put_Line ("   run [host]       Run the application locally");
      IO.New_Line;
      IO.Put_Line ("Run 'deploy <command> --help' for command help.");
   end Handle_Root;

   ---------------------------------------------------------------------------
   --  Build Handler - Typed Enum Positional Argument Demo
   ---------------------------------------------------------------------------

   procedure Handle_Build (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      --  Read verbose flag through captured handle — no Ctx.Get_Flag call.
      --  @relation(FUNC-HCAA-003)
      Verbose : constant Boolean := Verbose_Flag.Is_Set;

      --  Typed enum positional argument access via captured handle:
      --    Build_Opts.Has_Value checks whether a value was parsed or defaulted.
      --    Build_Opts.Get_Value converts the stored token to Build_Target.
      --  If no value was provided, the default (Application) is already stored.
      --  @relation(FUNC-HCAA-002)
      Target : constant Advanced_Parsing_Types.Build_Target :=
        (if Build_Opts.Has_Value (Build_Target_Arg)
         then Build_Opts.Get_Value (Build_Target_Arg)
         else Advanced_Parsing_Types.Application);
   begin
      IO.Put_Line ("=== deploy build ===");
      IO.New_Line;

      IO.Put_Line ("-- Typed Enum Positional Argument (<target>) --");
      IO.Put_Line ("Allowed values: application, docker, archive");
      IO.Put_Line ("Access:         Build_Opts.Get_Value (Build_Target_Arg)");
      IO.Put_Line ("Value:          " & Advanced_Parsing_Types.Build_Target'Image (Target));
      IO.New_Line;

      if Verbose then
         IO.Put_Line ("[verbose] Starting build for target: " & Advanced_Parsing_Types.Build_Target'Image (Target));
      end if;

      case Target is
         when Advanced_Parsing_Types.Application =>
            IO.Put_Line ("Building application binary... done.");

         when Advanced_Parsing_Types.Docker      =>
            IO.Put_Line ("Building Docker image... done.");

         when Advanced_Parsing_Types.Archive     =>
            IO.Put_Line ("Building release archive... done.");
      end case;
   end Handle_Build;

   ---------------------------------------------------------------------------
   --  Push Handler - Unknown Parameter Collection Demo (FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   procedure Handle_Push (Context : in out Ctx.Execution_Context) is
      --  Read flags through captured handles.
      --  @relation(FUNC-HCAA-003)
      Force   : constant Boolean := Force_Flag.Is_Set;
      Verbose : constant Boolean := Verbose_Flag.Is_Set;

      Unknown_Count : constant Natural := Ctx.Unknown_Parameter_Count (Context);
   begin
      IO.Put_Line ("=== deploy push ===");
      IO.New_Line;

      if Force then
         IO.Put_Line ("[force] Overwriting existing artifact.");
      end if;

      --  Show unknown parameter collection in action
      IO.Put_Line ("-- Unknown Parameter Collection (FUNC-PARSE-007) --");
      IO.Put_Line ("Mode: Collector (unknown options are stored, not rejected)");
      IO.New_Line;

      if Ctx.Has_Unknown_Parameters (Context) then
         IO.Put_Line ("Collected" & Natural'Image (Unknown_Count) & " unknown parameter(s):");
         for I in 1 .. Unknown_Count loop
            declare
               Param : constant AST.Unknown_Parameter := Ctx.Get_Unknown_Parameter (Context, I);
            begin
               IO.Put
                 ("  [" & Natural'Image (I) & "] " & (if Param.Is_Long then "--" else "-") & To_Latin_1 (Param.Name));
               if Length (Param.Value) > 0 then
                  IO.Put ("=" & To_Latin_1 (Param.Value));
               end if;
               IO.New_Line;
            end;
         end loop;
         IO.New_Line;
         IO.Put_Line ("These can be forwarded to external tools (e.g., docker push).");
      else
         IO.Put_Line ("No unknown parameters collected.");
      end if;

      IO.New_Line;
      if Verbose then
         IO.Put_Line ("[verbose] Pushing artifact...");
      end if;
      IO.Put_Line ("Pushing artifact to registry... done.");
   end Handle_Push;

   ---------------------------------------------------------------------------
   --  Run Handler - String Positional Arg + Typed Integer Option Demo
   ---------------------------------------------------------------------------

   procedure Handle_Run (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      --  Read verbose flag through captured handle.
      --  @relation(FUNC-HCAA-003)
      Verbose : constant Boolean := Verbose_Flag.Is_Set;

      --  String (untyped) positional argument access via captured handle:
      --    Host_Arg.Is_Set returns True when a value was parsed on the CLI.
      --    Args.Get_Value returns the raw String_Type — no automatic conversion.
      --    Default falls back to "localhost" in the handler when not provided.
      --  @relation(FUNC-HCAA-002)
      Host_Is_Set : constant Boolean := Host_Arg.Is_Set;
      Host        : constant String_Type :=
        (if Host_Is_Set then Args.Get_Value (Host_Arg) else To_String_Type ("localhost"));
   begin
      IO.Put_Line ("=== deploy run ===");
      IO.New_Line;

      --  Show string positional arg
      IO.Put_Line ("-- String Positional Argument (<host>) --");
      IO.Put_Line ("Type:   String (untyped via New_Argument)");
      IO.Put_Line ("Access: Args.Get_Value (Host_Arg)   -- captured handle");
      IO.Put_Line ("Value:  " & To_Latin_1 (Host) & (if not Host_Is_Set then " (handler default)" else ""));
      IO.New_Line;

      --  Show typed integer option via captured handle
      IO.Put_Line ("-- Typed Option Access (--port, Port_Range: 1..65535) --");
      IO.Put_Line ("Access: Port_Opts.Get_Value (Port_Option)   -- captured handle");

      if Port_Opts.Has_Value (Port_Option) then
         declare
            Port_Value : constant Advanced_Parsing_Types.Port_Range := Port_Opts.Get_Value (Port_Option);
         begin
            IO.Put_Line ("Port:" & Advanced_Parsing_Types.Port_Range'Image (Port_Value));
            IO.New_Line;
            if Verbose then
               IO.Put_Line
                 ("[verbose] Starting server on "
                  & To_Latin_1 (Host)
                  & ":"
                  & Advanced_Parsing_Types.Port_Range'Image (Port_Value)
                  & "...");
            end if;
            IO.Put_Line
              ("Server running on http://"
               & To_Latin_1 (Host)
               & ":"
               & Advanced_Parsing_Types.Port_Range'Image (Port_Value));
         end;
      else
         IO.Put_Line ("Port: 8080 (default)");
         IO.New_Line;
         if Verbose then
            IO.Put_Line ("[verbose] Starting server on " & To_Latin_1 (Host) & ":8080...");
         end if;
         IO.Put_Line ("Server running on http://" & To_Latin_1 (Host) & ":8080");
      end if;
   end Handle_Run;

end Advanced_Parsing_Handlers;
