-------------------------------------------------------------------------------
--  aclida_docgen_main (main) - Man page renderer entry point
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  SCHEMA-ONLY TOOL: consumes the Command IR JSON dump document (ADR-0023)
--  and renders groff man(7) pages (ADR-0024).  See REQ-MAN-003 (packaging:
--  binary aclida-doc), FUNC-MAN-003 (standalone external tool), and the
--  tech spec docs/tech-specs/man-page-generation.md.
--
--  UNIT NOTE (specification-phase restructuring): the main procedure lives
--  in THIS file (unit Aclida_Docgen_Main) because the crate's child packages
--  (Aclida_Docgen.Errors, Aclida_Docgen.Options, ...) require unit Aclida_Docgen to
--  be a PACKAGE (a library-level procedure admits no child units).
--
--  The pipeline (tech spec section 1.1):
--    Options.Parse -> help/usage branch -> Writer.Read_Input (stdin
--    default / --input) -> Json_Reader.Read (model + unknown-member
--    warnings; --verbose prints them to stderr) -> Renderer.Render_Tree
--    -> Writer.Write_Pages -> exit-code mapping 0/1/2/3 (section 7.2).
--  Only Writer touches files or streams; every failure is a Result.

with Ada.Command_Line;
with Ada.Environment_Variables;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

with Aclida_Docgen.Json_Reader;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Model;
with Aclida_Docgen.Options;
with Aclida_Docgen.Renderer;
with Aclida_Docgen.Writer;

procedure Aclida_Docgen_Main is

   use Ada.Strings.Unbounded;
   use Aclida_Docgen.Errors;

   Tool_Label : constant String := "aclida-doc";

   ---------------------------------------------------------------------
   --  argv (Ada.Command_Line.Argument_Count already EXCLUDES the program
   --  name; Argument (1 .. Count) are the tokens — the same shape
   --  Options.Parse's test-friendly seam feeds).
   ---------------------------------------------------------------------
   Arg_Count : constant Natural := Ada.Command_Line.Argument_Count;

   Raw_Arguments : Aclida_Docgen.Options.Argument_Array (1 .. Arg_Count) :=
     [others => Ada.Strings.Unbounded.Null_Unbounded_String];

   ---------------------------------------------------------------------
   --  One stderr diagnostic: "aclida-doc: <message>[ at <path>]".
   --  A Usage failure whose message is empty means the FRAMEWORK already
   --  printed its own diagnostic (ADR-0028 dogfooding path); reprinting
   --  would duplicate it, so an empty image is suppressed.
   ---------------------------------------------------------------------
   procedure Report_Error (E : Error_Record) is
      Image : constant String := Diagnostic_Image (E);
   begin
      if Image'Length = 0 then
         return;
      end if;
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Current_Error,
         Tool_Label & ": " & Image);
   end Report_Error;

   procedure Report_Warning (Text : String) is
   begin
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Current_Error,
         "warning: " & Text);
   end Report_Warning;

begin
   if Arg_Count > 0 then
      for I in 1 .. Arg_Count loop
         Raw_Arguments (I) :=
           To_Unbounded_String (Ada.Command_Line.Argument (I));
      end loop;
   end if;

   ---------------------------------------------------------------------
   --  1. Option parse + the --help branch (exit 0).
   ---------------------------------------------------------------------
   declare
      Epoch_Value : constant String :=
        (if Ada.Environment_Variables.Exists ("SOURCE_DATE_EPOCH")
         then Ada.Environment_Variables.Value ("SOURCE_DATE_EPOCH")
         else "");
      Parsed : constant Aclida_Docgen.Options.Options_Results.Result :=
        Aclida_Docgen.Options.Parse (Raw_Arguments, Epoch_Value);
   begin
      if Aclida_Docgen.Options.Options_Results.Is_Failure (Parsed) then
         Report_Error
           (Aclida_Docgen.Options.Options_Results.Get_Error (Parsed));
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status'(1));
         return;
      end if;

      declare
         Tool_Options : constant Aclida_Docgen.Options.Tool_Options :=
           Aclida_Docgen.Options.Options_Results.Get_Value (Parsed);
      begin
         --  Framework early exit (-h, --version, help / version /
         --  completion subcommands): its output is already written.
         if Tool_Options.Early_Exit then
            Ada.Command_Line.Set_Exit_Status
              (Ada.Command_Line.Exit_Status'(0));
            return;
         end if;

         if Tool_Options.Help_Requested then
            Ada.Text_IO.Put (Aclida_Docgen.Options.Usage_Text);
            Ada.Command_Line.Set_Exit_Status
              (Ada.Command_Line.Exit_Status'(0));
            return;
         end if;

         -----------------------------------------------------------------
         --  2. Read the dump document (stdin default / --input FILE).
         -----------------------------------------------------------------
         declare
            Input : constant Aclida_Docgen.Writer.Read_Results.Result :=
              Aclida_Docgen.Writer.Read_Input
                (To_String (Tool_Options.Input_Path));
         begin
            if Aclida_Docgen.Writer.Read_Results.Is_Failure (Input) then
               Report_Error
                 (Aclida_Docgen.Writer.Read_Results.Get_Error (Input));
               Ada.Command_Line.Set_Exit_Status
                 (Ada.Command_Line.Exit_Status'(1));
               return;
            end if;

            -------------------------------------------------------------
            --  3. Strict reader (invalid dump = exit 2).
            -------------------------------------------------------------
            declare
               Read_Result : constant
                 Aclida_Docgen.Json_Reader.Parser_Results.Result :=
                 Aclida_Docgen.Json_Reader.Read
                   (To_String
                      (Aclida_Docgen.Writer.Read_Results.Get_Value (Input)));
            begin
               if Aclida_Docgen.Json_Reader.Parser_Results.Is_Failure
                    (Read_Result)
               then
                  Report_Error
                    (Aclida_Docgen.Json_Reader.Parser_Results.Get_Error
                       (Read_Result));
                  Ada.Command_Line.Set_Exit_Status
                    (Ada.Command_Line.Exit_Status'(2));
                  return;
               end if;

               declare
                  Dump_Model : constant Aclida_Docgen.Model.Document :=
                    Aclida_Docgen.Json_Reader.Parser_Results.Get_Value
                      (Read_Result);
               begin
                  ---------------------------------------------------------
                  --  --verbose: surface the tolerated-content warnings
                  --  gathered by the reader (tech spec sections 3.5/4.7).
                  ---------------------------------------------------------
                  if Tool_Options.Verbose then
                     for Warning of Dump_Model.Unknown_Member_Warnings loop
                        Report_Warning (To_String (Warning));
                     end loop;
                  end if;

                  ---------------------------------------------------------
                  --  4. Render (invalid tree invariants = exit 2).
                  ---------------------------------------------------------
                  declare
                     Render_Result : constant
                       Aclida_Docgen.Renderer.Render_Results.Result :=
                       Aclida_Docgen.Renderer.Render_Tree
                         (Dump_Model, Tool_Options);
                  begin
                     if Aclida_Docgen.Renderer.Render_Results.Is_Failure
                          (Render_Result)
                     then
                        Report_Error
                          (Aclida_Docgen.Renderer.Render_Results.Get_Error
                             (Render_Result));
                        Ada.Command_Line.Set_Exit_Status
                          (Ada.Command_Line.Exit_Status'(2));
                        return;
                     end if;

                     -------------------------------------------------------
                     --  5. Write the pages (I/O failures = exit 3).
                     -------------------------------------------------------
                     declare
                        Write_Result : constant
                          Aclida_Docgen.Writer.Write_Results.Result :=
                          Aclida_Docgen.Writer.Write_Pages
                            (Tool_Options,
                             Aclida_Docgen.Renderer.Render_Results.Get_Value
                               (Render_Result));
                     begin
                        if Aclida_Docgen.Writer.Write_Results.Is_Failure
                             (Write_Result)
                        then
                           Report_Error
                             (Aclida_Docgen.Writer.Write_Results.Get_Error
                                (Write_Result));
                           Ada.Command_Line.Set_Exit_Status
                             (Ada.Command_Line.Exit_Status'(3));
                           return;
                        end if;

                        Ada.Command_Line.Set_Exit_Status
                          (Ada.Command_Line.Exit_Status'(0));
                     end;
                  end;
               end;
            end;
         end;
      end;
   end;
end Aclida_Docgen_Main;
