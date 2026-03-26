-------------------------------------------------------------------------------
--  Advanced Parsing Handlers - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------
--
--  Demonstrates Sprint 2 handler patterns:
--    - Unknown parameter collection: iterate and display collected unknowns
--    - Typed option access: type-safe integer port value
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
      IO.Put_Line ("   build   Build the application artifact");
      IO.Put_Line ("   push    Push artifact to registry");
      IO.Put_Line ("   run     Run the application locally");
      IO.New_Line;
      IO.Put_Line ("Run 'deploy <command> --help' for command help.");
   end Handle_Root;

   ---------------------------------------------------------------------------
   --  Build Handler
   ---------------------------------------------------------------------------

   procedure Handle_Build (Context : in out Ctx.Execution_Context) is
      Verbose : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("verbose"));
   begin
      IO.Put_Line ("=== deploy build ===");
      if Verbose then
         IO.Put_Line ("[verbose] Starting build...");
      end if;
      IO.Put_Line ("Building artifact... done.");
   end Handle_Build;

   ---------------------------------------------------------------------------
   --  Push Handler - Unknown Parameter Collection Demo (FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   procedure Handle_Push (Context : in out Ctx.Execution_Context) is
      Force_Flag : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("force"));
      Verbose    : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("verbose"));

      Unknown_Count : constant Natural :=
        Ctx.Unknown_Parameter_Count (Context);
   begin
      IO.Put_Line ("=== deploy push ===");
      IO.New_Line;

      if Force_Flag then
         IO.Put_Line ("[force] Overwriting existing artifact.");
      end if;

      --  Show unknown parameter collection in action
      IO.Put_Line ("-- Unknown Parameter Collection (FUNC-PARSE-007) --");
      IO.Put_Line
        ("Mode: Collector (unknown options are stored, not rejected)");
      IO.New_Line;

      if Ctx.Has_Unknown_Parameters (Context) then
         IO.Put_Line
           ("Collected"
            & Natural'Image (Unknown_Count)
            & " unknown parameter(s):");
         for I in 1 .. Unknown_Count loop
            declare
               Param : constant AST.Unknown_Parameter :=
                 Ctx.Get_Unknown_Parameter (Context, I);
            begin
               IO.Put
                 ("  ["
                  & Natural'Image (I)
                  & "] "
                  & (if Param.Is_Long then "--" else "-")
                  & To_Latin_1 (Param.Name));
               if Length (Param.Value) > 0 then
                  IO.Put ("=" & To_Latin_1 (Param.Value));
               end if;
               IO.New_Line;
            end;
         end loop;
         IO.New_Line;
         IO.Put_Line
           ("These can be forwarded to external tools (e.g., docker push).");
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
   --  Run Handler - Typed Option Access Demo
   ---------------------------------------------------------------------------

   procedure Handle_Run (Context : in out Ctx.Execution_Context) is
      Verbose : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("verbose"));

      --  Get typed argument reference for port option
      Port_Ref : constant Aclida.CLI.Arguments.Argument_Access :=
        Ctx.Get_Argument_Ref (Context, To_String_Type ("port"));
   begin
      IO.Put_Line ("=== deploy run ===");
      IO.New_Line;

      IO.Put_Line ("-- Typed Option Access (Port_Range: 1..65535) --");

      if Port_Ref /= null and then Port_Opts.Has_Value (Port_Ref) then
         declare
            Port_Value : constant Advanced_Parsing_Types.Port_Range :=
              Port_Opts.Get_Value (Port_Ref);
         begin
            IO.Put_Line
              ("Port:" & Advanced_Parsing_Types.Port_Range'Image (Port_Value));
            if Verbose then
               IO.Put_Line
                 ("[verbose] Starting server on port"
                  & Advanced_Parsing_Types.Port_Range'Image (Port_Value)
                  & "...");
            end if;
            IO.Put_Line
              ("Server running on http://localhost:"
               & Advanced_Parsing_Types.Port_Range'Image (Port_Value));
         end;
      else
         IO.Put_Line ("Port: 8080 (default)");
         if Verbose then
            IO.Put_Line ("[verbose] Starting server on port 8080...");
         end if;
         IO.Put_Line ("Server running on http://localhost:8080");
      end if;
   end Handle_Run;

end Advanced_Parsing_Handlers;
