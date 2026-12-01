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
--    - Flag state:  Args.Get_Flag (Verbose_Flag), Args.Get_Flag (Force_Flag)
--    - Typed enum positional: Build_Opts.Has_Value / Get_Value (Build_Target_Arg)
--    - Typed string positional: Strings.Has_Value / Get_Value (Host_Arg)
--    - Typed integer option: Port_Opts.Has_Value / Get_Value (Port_Option)
--    - Unknown parameter collection (FUNC-PARSE-007): iterate and display
--
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;
with Ada.Text_IO;
with Aclida.CLI.Parsing.AST;

package body Advanced_Parsing_Handlers is

   package IO renames Ada.Text_IO;
   package AST renames Aclida.CLI.Parsing.AST;

   --  Integer image without the leading blank of 'Image.
   function Img (N : Integer) return String
   is (Ada.Strings.Fixed.Trim (Integer'Image (N), Ada.Strings.Left));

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

   procedure Handle_Build (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      Verbose : constant Boolean := Args.Get_Flag (Verbose_Flag);
      Target  : constant Advanced_Parsing_Types.Build_Target :=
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

   procedure Handle_Push (Context : in out Ctx.Execution_Context) is
      Force         : constant Boolean := Args.Get_Flag (Force_Flag);
      Verbose       : constant Boolean := Args.Get_Flag (Verbose_Flag);
      Unknown_Count : constant Natural := Ctx.Unknown_Parameter_Count (Context);
   begin
      IO.Put_Line ("=== deploy push ===");
      IO.New_Line;

      if Force then
         IO.Put_Line ("[force] Overwriting existing artifact.");
      end if;

      IO.Put_Line ("-- Unknown Parameter Collection (FUNC-PARSE-007) --");
      IO.Put_Line ("Mode: Collector (unknown options are stored, not rejected)");
      IO.New_Line;

      if Ctx.Has_Unknown_Parameters (Context) then
         IO.Put_Line ("Collected" & Natural'Image (Unknown_Count) & " unknown parameter(s):");
         for I in 1 .. Unknown_Count loop
            declare
               Param : constant AST.Unknown_Parameter := Ctx.Get_Unknown_Parameter (Context, I);
            begin
               IO.Put ("  [" & Img (I) & "] " & (if Param.Is_Long then "--" else "-") & To_Latin_1 (Param.Name));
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

   procedure Handle_Run (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      Verbose     : constant Boolean := Args.Get_Flag (Verbose_Flag);
      Host_Is_Set : constant Boolean := Strings.Has_Value (Host_Arg);
      Host        : constant String_Type :=
        (if Host_Is_Set then To_String_Type (Strings.Get_Value (Host_Arg)) else To_String_Type ("localhost"));
   begin
      IO.Put_Line ("=== deploy run ===");
      IO.New_Line;

      IO.Put_Line ("-- Typed String Positional Argument (<host>) --");
      IO.Put_Line ("Type:   Strings.Create_Argument");
      IO.Put_Line ("Access: Strings.Get_Value (Host_Arg)   -- captured handle");
      IO.Put_Line ("Value:  " & To_Latin_1 (Host) & (if not Host_Is_Set then " (handler default)" else ""));
      IO.New_Line;

      IO.Put_Line ("-- Typed Option Access (--port, Port_Range: 1..65535) --");
      IO.Put_Line ("Access: Port_Opts.Get_Value (Port_Option)   -- captured handle");

      if Port_Opts.Has_Value (Port_Option) then
         declare
            Port_Value : constant Advanced_Parsing_Types.Port_Range := Port_Opts.Get_Value (Port_Option);
         begin
            IO.Put_Line ("Port: " & Img (Integer (Port_Value)));
            IO.New_Line;
            if Verbose then
               IO.Put_Line
                 ("[verbose] Starting server on " & To_Latin_1 (Host) & ":" & Img (Integer (Port_Value)) & "...");
            end if;
            IO.Put_Line ("Server running on http://" & To_Latin_1 (Host) & ":" & Img (Integer (Port_Value)));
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
