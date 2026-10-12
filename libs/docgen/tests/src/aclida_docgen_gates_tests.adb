-------------------------------------------------------------------------------
--  Aclida_Docgen_Gates_Tests - Tool-crate obligation gates (REQ-MAN-002/003/005)
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Directories;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.OS_Lib;
with AUnit.Test_Cases;
use AUnit.Test_Cases.Registration;
with AUnit.Assertions;      use AUnit.Assertions;

package body Aclida_Docgen_Gates_Tests is

   Crate_Name_Marker : constant String := "name = ""aclida_docgen""";
   Binary_Marker     : constant String := """aclida-doc""";
   Cli_Project       : constant String := "aclida_cli";

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   --  Whole-file text (crate files are small; the marker assertions need
   --  exact substrings, so Get_Line + LF re-join is sufficient).
   function Read_Small_File (Path : String) return String is
      F      : Ada.Text_IO.File_Type;
      Buffer : Unbounded_String;
      Line   : String (1 .. 512);
      Len    : Natural;
   begin
      Ada.Text_IO.Open (F, Ada.Text_IO.In_File, Path);
      while not Ada.Text_IO.End_Of_File (F) loop
         Ada.Text_IO.Get_Line (F, Line, Len);
         Append (Buffer, Line (1 .. Len) & ASCII.LF);
      end loop;
      Ada.Text_IO.Close (F);
      return To_String (Buffer);
   end Read_Small_File;

   function Contains (Text, Fragment : String) return Boolean is
   begin
      if Text'Length < Fragment'Length then
         return False;
      end if;
      for I in Text'First .. Text'Last - Fragment'Length + 1 loop
         if Text (I .. I + Fragment'Length - 1) = Fragment then
            return True;
         end if;
      end loop;
      return False;
   end Contains;

   ---------------------------------------------------------------------------
   --  Test-case group declarations (spec, then bodies at the end)
   ---------------------------------------------------------------------------

   type Coupling_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Coupling_Test_Case) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Coupling_Test_Case);

   --  @relation(REQ-MAN-002)
   --  @relation(REQ-MKDN-001)
   procedure Test_Gpr_Withs_Cli (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(REQ-MAN-002)
   --  @relation(REQ-MKDN-001)
   procedure Test_Data_Path_Never_Withs_Cli (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  @relation(REQ-MAN-003)
   --  @relation(REQ-MKDN-001)
   procedure Test_Manifest_Dependency_Family (T : in out AUnit.Test_Cases.Test_Case'Class);

   type Packaging_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Packaging_Test_Case) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Packaging_Test_Case);

   --  @relation(REQ-MAN-003)
   procedure Test_Binary_Target_Is_Aclida_Docgen (T : in out AUnit.Test_Cases.Test_Case'Class);

   type Gate_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Gate_Test_Case) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Gate_Test_Case);

   --  @relation(REQ-MAN-005)
   procedure Test_Groff_Gate_Runs_Green (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-003)
   procedure Test_Markdown_Lint_Gate_Runs_Green (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Bodies
   ---------------------------------------------------------------------------

   function Name (T : Coupling_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Coupling discipline: one-way edge, schema-only data path (REQ-MAN-002)");
   end Name;

   procedure Register_Tests (T : in out Coupling_Test_Case) is
   begin
      Register_Routine
        (T, Test_Gpr_Withs_Cli'Access, "aclida_docgen.gpr withs the aclida_cli project (dogfooding, ADR-0028)");
      Register_Routine
        (T,
         Test_Data_Path_Never_Withs_Cli'Access,
         "only the CLI surface units with Aclida.CLI.* (reader/model/renderers/writer stay CLI-free)");
      Register_Routine
        (T,
         Test_Manifest_Dependency_Family'Access,
         "alire.toml declares the aclida_cli dependency (own crate + libs/cli)");
   end Register_Tests;

   procedure Test_Gpr_Withs_Cli (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      --  Strip comment lines first: the gpr's own guidance comment names
      --  aclida_cli in prose; the obligation concerns IMPORTS (with
      --  clauses), so only code lines may satisfy it.
      Gpr_Text : constant String := Read_Small_File ("../aclida_docgen.gpr");
      Code     : Unbounded_String;
      Line     : String (1 .. 512);
      Len      : Natural;
      Pos      : Natural := Gpr_Text'First;
   begin
      while Pos <= Gpr_Text'Last loop
         Len := 0;
         while Pos <= Gpr_Text'Last and then Gpr_Text (Pos) /= ASCII.LF loop
            Len := Len + 1;
            Line (Len) := Gpr_Text (Pos);
            Pos := Pos + 1;
         end loop;
         Pos := Pos + 1;  --  skip the LF
         --  Comment detection trims leading blanks: the gpr's comments are
         --  usually indented ("   --  ...") and prose names the project;
         --  only with-clause lines count for the obligation.
         declare
            First_Non_Blank : Natural := 0;
         begin
            for J in 1 .. Len loop
               if First_Non_Blank = 0 and then Line (J) /= ' ' and then Line (J) /= ASCII.HT then
                  First_Non_Blank := J;
               end if;
            end loop;
            if First_Non_Blank = 0
              or else (First_Non_Blank < Len
                       and then Line (First_Non_Blank) = '-'
                       and then Line (First_Non_Blank + 1) = '-')
            then
               null;  --  blank or comment line: drop

            else
               Append (Code, Line (1 .. Len) & ASCII.LF);
            end if;
         end;
      end loop;
      Assert
        (Contains (To_String (Code), Cli_Project),
         "aclida_docgen.gpr withs the aclida_cli project (dogfooding, ADR-0028;"
         & " the one-way arrow is enforced by scripts/check_no_coupling.sh in CI)");
   end Test_Gpr_Withs_Cli;

   procedure Test_Data_Path_Never_Withs_Cli (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      use Ada.Directories;

      --  The command-line surface units, the only ones allowed to with
      --  Aclida.CLI.* (REQ-MAN-002 as amended by ADR-0028).
      function Is_Cli_Surface (File : String) return Boolean
      is (File = "aclida_docgen-options.ads"
          or else File = "aclida_docgen-options.adb"
          or else File = "aclida_docgen-command.ads"
          or else File = "aclida_docgen-command.adb"
          or else File = "aclida_docgen-command_handlers.ads"
          or else File = "aclida_docgen-command_handlers.adb");

      Search  : Search_Type;
      Item    : Directory_Entry_Type;
      Checked : Natural := 0;
   begin
      --  Source-level twin of scripts/check_no_coupling.sh layer 4 (ALI
      --  level, CI): every other crate source stays schema-only.
      Start_Search (Search, "../src", "*.ad?", [Ordinary_File => True, others => False]);
      while More_Entries (Search) loop
         Get_Next_Entry (Search, Item);
         if not Is_Cli_Surface (Simple_Name (Item)) then
            Checked := Checked + 1;
            Assert
              (not Contains (Read_Small_File (Full_Name (Item)), "with Aclida.CLI"),
               Simple_Name (Item) & " is a data-path unit and must not with Aclida.CLI.*");
         end if;
      end loop;
      End_Search (Search);
      Assert (Checked > 0, "the data-path sources under ../src were found and scanned");
   end Test_Data_Path_Never_Withs_Cli;

   procedure Test_Manifest_Dependency_Family (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Manifest : constant String := Read_Small_File ("../alire.toml");
   begin
      Assert
        (Contains (Manifest, Crate_Name_Marker), "the tool is its own alire crate named aclida_docgen (REQ-MAN-003)");
      Assert
        (Contains (Manifest, "aclida_common"), "the tool depends on aclida_common (libs/common Result/container seam)");
      --  Dogfooding dependency (ADR-0028): the one-way docgen -> cli edge
      --  is a declared manifest dependency.
      Assert
        (Contains (Manifest, "aclida_cli"), "the tool crate declares the aclida_cli dependency (dogfooding, ADR-0028)");
   end Test_Manifest_Dependency_Family;

   function Name (T : Packaging_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Standalone-crate packaging facts (REQ-MAN-003)");
   end Name;

   procedure Register_Tests (T : in out Packaging_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Binary_Target_Is_Aclida_Docgen'Access,
         "the gpr maps the main to the binary name aclida-doc (pipe-recipe name)");
   end Register_Tests;

   procedure Test_Binary_Target_Is_Aclida_Docgen (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Gpr_Text : constant String := Read_Small_File ("../aclida_docgen.gpr");
   begin
      Assert
        (Contains (Gpr_Text, "for Main use (""aclida_docgen_main.adb"");"),
         "the crate builds the aclida_docgen_main tool main");
      Assert
        (Contains (Gpr_Text, "for Executable (""aclida_docgen_main.adb"") use " & Binary_Marker),
         "the built binary is named aclida-doc (appears verbatim in the pipe recipe)");
   end Test_Binary_Target_Is_Aclida_Docgen;

   function Name (T : Gate_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Parse-validity gate machinery runs (REQ-MAN-005)");
   end Name;

   procedure Register_Tests (T : in out Gate_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Groff_Gate_Runs_Green'Access,
         "scripts/groff_gate.sh runs green (probe order + graceful skip live inside)");
      Register_Routine
        (T,
         Test_Markdown_Lint_Gate_Runs_Green'Access,
         "scripts/markdown_lint.sh runs green (visible skip when no linter, REQ-MKDN-003)");
   end Register_Tests;

   procedure Test_Groff_Gate_Runs_Green (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      --  Spawn requires a resolvable program: use the platform-standard
      --  absolute bash path (macOS/Linux CI both provide /bin/bash).
      Gate_Script : constant GNAT.OS_Lib.String_Access := new String'("../scripts/groff_gate.sh");
      Gate_Args   : constant GNAT.OS_Lib.Argument_List := [1 => Gate_Script];
      Return_Code : constant Integer := GNAT.OS_Lib.Spawn ("/bin/bash", Gate_Args);
   begin
      --  The script embeds the REQ-MAN-005 semantics: formatter probe order
      --  (groff -> mandoc -> capability-checked man), VISIBLE skip with exit 0
      --  when no formatter exists, non-zero exit only on real parse failures,
      --  style-only findings tolerated (printed, never fatal).  Spawn's status
      --  is the child's OS status; 0 = gate passed.
      Assert
        (Return_Code = 0,
         "groff_gate.sh runs green from the suite (formatter absent = visible skip,"
         & " not a silent pass; style findings tolerated per REQ-MAN-005 scope)");
   end Test_Groff_Gate_Runs_Green;

   procedure Test_Markdown_Lint_Gate_Runs_Green (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      --  scripts/markdown_lint.sh is the REQ-MKDN-003 gate (Phase 6): it
      --  probes markdownlint-cli2 -> markdownlint -> mdl, prints a VISIBLE
      --  skip and exits 0 when none is installed, and escalates the skip to
      --  a failure under ACLIDA_DOCGEN_STRICT=1.  Until Phase 6 lands the
      --  script, this test is EXPECTED-RED (bash returns 127).
      Gate_Script : constant GNAT.OS_Lib.String_Access := new String'("../scripts/markdown_lint.sh");
      Gate_Args   : constant GNAT.OS_Lib.Argument_List := [1 => Gate_Script];
      Return_Code : constant Integer := GNAT.OS_Lib.Spawn ("/bin/bash", Gate_Args);
   begin
      Assert
        (Return_Code = 0,
         "markdown_lint.sh runs green from the suite (linter absent = visible skip,"
         & " not a silent pass; structural findings only, REQ-MKDN-003)");
   end Test_Markdown_Lint_Gate_Runs_Green;

   ---------------------------------------------------------------------------
   --  Suite assembly
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Coupling_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Packaging_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Gate_Test_Case));
      return Result;
   end Suite;

end Aclida_Docgen_Gates_Tests;
