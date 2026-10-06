-------------------------------------------------------------------------------
--  Aclida_Docgen_Golden_Tests - Golden tree tests (REQ-MAN-006)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  EXPECTED-RED until Phase 6: the fixture dumps and goldens are generated
--  by scripts/regen_fixtures.sh from real producers (see suite .ads).

with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Json_Reader;
with Aclida_Docgen.Options;
with Aclida_Docgen.Renderer;

package body Aclida_Docgen_Golden_Tests is

   use AUnit.Test_Cases.Registration;
   use Ada.Strings.Unbounded;
   use type Aclida_Docgen.Errors.Error_Kind;

   NL : constant Character := ASCII.LF;

   --  The pin date shared with scripts/regen_fixtures.sh (see suite .ads).
   Pinned_Date : constant String := "2026-09-24";

   ---------------------------------------------------------------------------
   --  Fixture path resolution
   ---------------------------------------------------------------------------

   --  Root of the fixture tree: .../libs/docgen/test-data.
   function Test_Data_Dir return String is
      Raw : constant String :=
        (if Ada.Environment_Variables.Exists ("ACLIDA_DOCGEN_TEST_DATA_DIR")
         then Ada.Environment_Variables.Value ("ACLIDA_DOCGEN_TEST_DATA_DIR")
         else "../test-data");
   begin
      if Raw'Length > 1 and then Raw (Raw'Last) = '/' then
         return Raw (Raw'First .. Raw'Last - 1);
      end if;
      return Raw;
   end Test_Data_Dir;

   --  Reads a whole text file LF-faithfully (the producer's single
   --  trailing-newline shape is preserved).
   function Read_File_Text (Path : String) return String is
      F      : Ada.Text_IO.File_Type;
      Buffer : Unbounded_String;
   begin
      Ada.Text_IO.Open (F, Ada.Text_IO.In_File, Path);
      while not Ada.Text_IO.End_Of_File (F) loop
         Append (Buffer, Ada.Text_IO.Get_Line (F) & ASCII.LF);
      end loop;
      Ada.Text_IO.Close (F);
      return To_String (Buffer);
   end Read_File_Text;

   ---------------------------------------------------------------------------
   --  Shared golden-pipeline helper
   ---------------------------------------------------------------------------

   --  Tool options matching scripts/regen_fixtures.sh's man render
   --  invocation: Format_Man + defaults + the pinned date.
   function Golden_Options return Aclida_Docgen.Options.Tool_Options is
      O : Aclida_Docgen.Options.Tool_Options := (others => <>);
   begin
      O.Output_Directory := To_Unbounded_String ("man/");
      O.Format := Aclida_Docgen.Options.Format_Man;
      O.Resolved_Date := To_Unbounded_String (Pinned_Date);
      return O;
   end Golden_Options;

   --  Renders the pinned dump of Producer against the pinned-date options
   --  and byte-compares every page against the golden files.  Each
   --  mismatch (including a missing fixture) is an Assert failure naming
   --  the regen script.
   --  @relation(FUNC-MAN-001)
   --  The fixture is a REAL producer dump consumed end-to-end (reader ->
   --  model -> renderer -> page tree): the umbrella derivation-from-the-
   --  dump-document contract of FUNC-MAN-001 is what this group verifies
   --  byte-for-byte, complementing the detailed facet tags elsewhere.
   procedure Golden_Producer (T : in out AUnit.Test_Cases.Test_Case'Class; Producer : String) is
      pragma Unreferenced (T);
      Dump_Path   : constant String := Test_Data_Dir & "/dumps/" & Producer & ".json";
      Goldens_Dir : constant String := Test_Data_Dir & "/goldens/man/" & Producer;
   begin
      Assert
        (Ada.Directories.Exists (Dump_Path),
         "fixture dump missing: " & Dump_Path & " - run scripts/regen_fixtures.sh (Phase 6) to generate it");
      Assert
        (Ada.Directories.Exists (Goldens_Dir),
         "golden directory missing: " & Goldens_Dir & " - run scripts/regen_fixtures.sh (Phase 6) to generate it");

      declare
         R : constant Aclida_Docgen.Json_Reader.Parser_Results.Result :=
           Aclida_Docgen.Json_Reader.Read (Read_File_Text (Dump_Path));

         --  Guarded diagnostic (Phase 6 adjudication): the assert-message
         --  argument of AUnit's procedure Assert is evaluated EAGERLY;
         --  reading the error variant of a SUCCESS Result misreads the
         --  discriminant-selected storage (harness-side, see
         --  libs/docgen/aclida_docgen.adc) and can raise Constraint_Error on an
         --  invalid garbage field before the boolean argument is even
         --  considered.  The diagnostic functions are therefore evaluated
         --  only on the failure branch.
         function Parse_Diagnostic return String is
         begin
            if Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R) then
               return "the pinned producer dump must parse";
            else
               return
                 "the pinned producer dump must parse; error was: "
                 & Aclida_Docgen.Errors.Message_Image (Aclida_Docgen.Json_Reader.Parser_Results.Get_Error (R))
                 & " at "
                 & Aclida_Docgen.Errors.Path_Image (Aclida_Docgen.Json_Reader.Parser_Results.Get_Error (R));
            end if;
         end Parse_Diagnostic;
      begin
         Assert (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R), Parse_Diagnostic);

         declare
            Render : constant Aclida_Docgen.Renderer.Render_Results.Result :=
              Aclida_Docgen.Renderer.Render_Tree
                (Aclida_Docgen.Json_Reader.Parser_Results.Get_Value (R), Golden_Options);

            function Render_Diagnostic return String is
            begin
               if Aclida_Docgen.Renderer.Render_Results.Is_Success (Render) then
                  return "the pinned producer dump must render";
               else
                  return
                    "the pinned producer dump must render; error was: "
                    & Aclida_Docgen.Errors.Message_Image (Aclida_Docgen.Renderer.Render_Results.Get_Error (Render));
               end if;
            end Render_Diagnostic;
         begin
            Assert (Aclida_Docgen.Renderer.Render_Results.Is_Success (Render), Render_Diagnostic);

            declare
               Pages : constant Aclida_Docgen.Renderer.Page_Vectors.Vector :=
                 Aclida_Docgen.Renderer.Render_Results.Get_Value (Render);

               --  Number of .1/.2/... files in the golden directory.
               function Golden_Page_Count return Natural is
                  Count   : Natural := 0;
                  Search  : Ada.Directories.Search_Type;
                  Entry_C : Ada.Directories.Directory_Entry_Type;
               begin
                  Ada.Directories.Start_Search
                    (Search, Goldens_Dir, "*", Filter => [Ada.Directories.Ordinary_File => True, others => False]);
                  while Ada.Directories.More_Entries (Search) loop
                     Ada.Directories.Get_Next_Entry (Search, Entry_C);
                     Count := Count + 1;
                  end loop;
                  Ada.Directories.End_Search (Search);
                  return Count;
               end Golden_Page_Count;
            begin
               Assert
                 (Natural (Aclida_Docgen.Renderer.Page_Vectors.Length (Pages)) = Golden_Page_Count,
                  "the page set must match the golden directory 1:1 ("
                  & "rendered"
                  & Natural'Image (Natural (Aclida_Docgen.Renderer.Page_Vectors.Length (Pages)))
                  & " golden"
                  & Natural'Image (Golden_Page_Count)
                  & ")");

               for I in 1 .. Natural (Aclida_Docgen.Renderer.Page_Vectors.Length (Pages)) loop
                  declare
                     Page        : constant Aclida_Docgen.Renderer.Page :=
                       Aclida_Docgen.Renderer.Page_Vectors.Element (Pages, I);
                     Name        : constant String := To_String (Page.Filename);
                     Golden_Path : constant String := Goldens_Dir & "/" & Name;
                     Actual      : constant String := To_String (Page.Body_Text);
                  begin
                     Assert (Ada.Directories.Exists (Golden_Path), "golden page missing: " & Golden_Path);
                     Assert
                       (Actual = Read_File_Text (Golden_Path),
                        "GOLDEN MISMATCH for "
                        & Producer
                        & "/"
                        & Name
                        & " (byte drift is always a decision: update goldens ONLY via"
                        & " scripts/regen_fixtures.sh --force with a reviewed commit,"
                        & " REQ-MAN-006)");
                  end;
               end loop;
            end;
         end;
      end;
   end Golden_Producer;

   ---------------------------------------------------------------------------
   --  Test case group: golden pages per pinned producer
   ---------------------------------------------------------------------------

   type Golden_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Golden_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Golden_Test_Case);

   --  @relation(REQ-MAN-006)
   --  @relation(FUNC-MAN-004)
   --  @relation(REQ-MAN-004)
   procedure Test_Golden_Showcase_App (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-006)
   --  @relation(FUNC-MAN-026)
   --  @relation(FUNC-MAN-015)
   procedure Test_Golden_Doc_Producer_Demo (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-006)
   --  @relation(FUNC-MAN-008)
   procedure Test_Golden_Hello_World (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Golden_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Golden tree (EXPECTED-RED until regen_fixtures.sh, REQ-MAN-006)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Golden_Test_Case) is
   begin
      Register_Routine (T, Test_Golden_Showcase_App'Access, "showcase_app dump -> byte-identical golden pages");
      Register_Routine
        (T, Test_Golden_Doc_Producer_Demo'Access, "doc_producer_demo dump -> byte-identical golden pages");
      Register_Routine (T, Test_Golden_Hello_World'Access, "hello_world dump -> byte-identical golden pages");
   end Register_Tests;

   procedure Test_Golden_Showcase_App (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.1
      --  (covers inherited from the suite banner above; review)
   begin
      Golden_Producer (T, "showcase_app");
   end Test_Golden_Showcase_App;

   procedure Test_Golden_Doc_Producer_Demo (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.1
      --  (covers inherited from the suite banner above; review)
   begin
      Golden_Producer (T, "doc_producer_demo");
   end Test_Golden_Doc_Producer_Demo;

   procedure Test_Golden_Hello_World (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.1
      --  (covers inherited from the suite banner above; review)
   begin
      Golden_Producer (T, "hello_world");
   end Test_Golden_Hello_World;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Golden_Test_Case);
      return Result;
   end Suite;

end Aclida_Docgen_Golden_Tests;
