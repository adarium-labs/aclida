-------------------------------------------------------------------------------
--  Advanced Parsing Handlers - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Demonstrates handler patterns for:
--    - Unknown parameter collection (FUNC-PARSE-007): iterate and display
--    - Typed option access: type-safe integer port value (Handle_Run)
--    - Typed enum positional argument: Build_Target via Get_Argument_Ref
--      then Build_Target_Options.Get_Value (Handle_Build)
--    - String positional argument: host via Get_Argument by name (Handle_Run)
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Aclida.CLI.Arguments;
with Aclida.CLI.Parsing.AST;
with Advanced_Parsing_Types;

package body Advanced_Parsing_Handlers is

   package IO renames Ada.Text_IO;
   package Args renames Aclida.CLI.Arguments;
   package AST renames Aclida.CLI.Parsing.AST;
   package Port_Opts renames Advanced_Parsing_Types.Port_Options;
   package Build_Opts renames Advanced_Parsing_Types.Build_Target_Options;

   use type Args.Argument_Access;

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
      Verbose : constant Boolean := Ctx.Get_Flag (Context, To_String_Type ("verbose"));

      --  Typed enum positional argument access:
      --    1. Get_Argument_Ref returns the Argument_Access registered for "target"
      --    2. Build_Opts.Get_Value performs the type-safe conversion to Build_Target
      --  If no value was provided the default (Application) is already stored.
      Target_Ref : constant Args.Argument_Access := Ctx.Get_Argument_Ref (Context, To_String_Type ("target"));

      Target : constant Advanced_Parsing_Types.Build_Target :=
        (if Target_Ref /= null and then Build_Opts.Has_Value (Target_Ref)
         then Build_Opts.Get_Value (Target_Ref)
         else Advanced_Parsing_Types.Application);
   begin
      IO.Put_Line ("=== deploy build ===");
      IO.New_Line;

      IO.Put_Line ("-- Typed Enum Positional Argument (<target>) --");
      IO.Put_Line ("Allowed values: application, docker, archive");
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
      Force_Flag : constant Boolean := Ctx.Get_Flag (Context, To_String_Type ("force"));
      Verbose    : constant Boolean := Ctx.Get_Flag (Context, To_String_Type ("verbose"));

      Unknown_Count : constant Natural := Ctx.Unknown_Parameter_Count (Context);
   begin
      IO.Put_Line ("=== deploy push ===");
      IO.New_Line;

      if Force_Flag then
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
      Verbose : constant Boolean := Ctx.Get_Flag (Context, To_String_Type ("verbose"));

      --  String (untyped) positional argument access:
      --    Get_Argument by name returns Argument_Result (Found + Value).
      --    The value is a raw String_Type — no automatic conversion.
      --    Default falls back to "localhost" in the handler when not provided.
      Host_Result : constant Ctx.Argument_Result := Ctx.Get_Argument (Context, To_String_Type ("host"));

      Host : constant String_Type := (if Host_Result.Found then Host_Result.Value else To_String_Type ("localhost"));

      --  Typed integer option access (existing demo)
      Port_Ref : constant Args.Argument_Access := Ctx.Get_Argument_Ref (Context, To_String_Type ("port"));
   begin
      IO.Put_Line ("=== deploy run ===");
      IO.New_Line;

      --  Show string positional arg
      IO.Put_Line ("-- String Positional Argument (<host>) --");
      IO.Put_Line ("Type:  String (untyped via New_Argument)");
      IO.Put_Line ("Value: " & To_Latin_1 (Host) & (if not Host_Result.Found then " (handler default)" else ""));
      IO.New_Line;

      --  Show typed integer option
      IO.Put_Line ("-- Typed Option Access (--port, Port_Range: 1..65535) --");

      if Port_Ref /= null and then Port_Opts.Has_Value (Port_Ref) then
         declare
            Port_Value : constant Advanced_Parsing_Types.Port_Range := Port_Opts.Get_Value (Port_Ref);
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
