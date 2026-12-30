-------------------------------------------------------------------------------
--  Aclida_Docgen_Format_Selector_Tests - Unit Tests for the Renderer dispatcher
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Containers;
with Ada.Strings.Unbounded;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Model;
with Aclida_Docgen.Options;
with Aclida_Docgen.Renderer;

package body Aclida_Docgen_Format_Selector_Tests is

   use AUnit.Test_Cases.Registration;
   use Ada.Strings.Unbounded;
   use Aclida_Docgen.Model;
   use Aclida_Docgen.Options;
   use Aclida_Docgen.Renderer;

   package Model renames Aclida_Docgen.Model;
   package Renderer renames Aclida_Docgen.Renderer;

   use type Ada.Containers.Count_Type;
   use type Aclida_Docgen.Options.Output_Format;

   Pinned_Date : constant String := "2026-09-24";

   ---------------------------------------------------------------------------
   --  Fixtures
   ---------------------------------------------------------------------------

   function New_Cmd (Name : String; Description : String := "") return Model.Command_Ptr is
      C : constant Model.Command_Ptr := new Model.Command_Node'(others => <>);
   begin
      C.all.Name := To_Unbounded_String (Name);
      C.all.Description := To_Unbounded_String (Description);
      return C;
   end New_Cmd;

   --  Root "myapp" with a single "install" child: one page per command in
   --  either format.
   function Sample_Document return Model.Document is
      Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root application");
      Child : constant Model.Command_Ptr := New_Cmd ("install", "Install a package");
   begin
      Model.Command_Ptr_Vectors.Append (Root.all.Subcommands, Child);
      return Model.Document'(Root => Root, others => <>);
   end Sample_Document;

   function Tool_Config (Format : Output_Format; Separator : String := "-") return Tool_Options is
      O : Tool_Options := (others => <>);
   begin
      O.Output_Directory := To_Unbounded_String ("out/");
      O.Format := Format;
      O.Separator := To_Unbounded_String (Separator);
      O.Resolved_Date := To_Unbounded_String (Pinned_Date);
      return O;
   end Tool_Config;

   function Render_Ok (D : Model.Document; O : Tool_Options) return Renderer.Page_Vectors.Vector is
      R : constant Renderer.Render_Results.Result := Renderer.Render_Tree (D, O);
   begin
      Assert
        (Renderer.Render_Results.Is_Success (R),
         "Render_Tree must succeed; error was: "
         & (if Renderer.Render_Results.Is_Success (R)
            then ""
            else Aclida_Docgen.Errors.Message_Image (Renderer.Render_Results.Get_Error (R))));
      return Renderer.Render_Results.Get_Value (R);
   end Render_Ok;

   function Body_Of (Pages : Renderer.Page_Vectors.Vector; I : Positive) return String is
   begin
      return To_String (Renderer.Page_Vectors.Element (Pages, I).Body_Text);
   end Body_Of;

   function File_Of (Pages : Renderer.Page_Vectors.Vector; I : Positive) return String is
   begin
      return To_String (Renderer.Page_Vectors.Element (Pages, I).Filename);
   end File_Of;

   function Has (Text : String; Fragment : String) return Boolean
   is (Text'Length >= Fragment'Length
       and then (for some I in Text'First .. Text'Last - Fragment'Length + 1 =>
                   Text (I .. I + Fragment'Length - 1) = Fragment));

   ---------------------------------------------------------------------------
   --  Test case group: dispatcher routing
   ---------------------------------------------------------------------------

   type Routing_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Routing_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Routing_Test_Case);

   --  @relation(FUNC-MKDN-001)
   --  @relation(FUNC-MKDN-003)
   procedure Test_Man_Routing (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-001)
   --  @relation(FUNC-MKDN-003)
   procedure Test_Markdown_Routing (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-006)
   procedure Test_Format_Image_Spellings (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Routing_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Format dispatch: man vs markdown (REQ-MKDN-006)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Routing_Test_Case) is
   begin
      Register_Routine (T, Test_Man_Routing'Access, "Format_Man yields .N filenames and roff bodies");
      Register_Routine (T, Test_Markdown_Routing'Access, "Format_Markdown yields .md filenames and GFM bodies");
      Register_Routine (T, Test_Format_Image_Spellings'Access, "Format_Image pins the --format value spellings");
   end Register_Tests;

   procedure Test_Man_Routing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Pages : constant Renderer.Page_Vectors.Vector := Render_Ok (Sample_Document, Tool_Config (Format_Man));
   begin
      Assert (Renderer.Page_Vectors.Length (Pages) = 2, "one page per non-hidden command");
      Assert (File_Of (Pages, 1) = "myapp.1", "the man root page carries the section suffix");
      Assert (File_Of (Pages, 2) = "myapp-install.1", "the man child page too");
      Assert (Has (Body_Of (Pages, 1), ".TH "), "the man body is roff (.TH emitted)");
      Assert
        (Renderer.Page_Vectors.Element (Pages, 1).Body_Text /= Null_Unbounded_String, "the man page body is non-empty");
   end Test_Man_Routing;

   procedure Test_Markdown_Routing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Pages : constant Renderer.Page_Vectors.Vector := Render_Ok (Sample_Document, Tool_Config (Format_Markdown));
   begin
      Assert (Renderer.Page_Vectors.Length (Pages) = 2, "one page per non-hidden command");
      Assert (File_Of (Pages, 1) = "myapp.md", "the Markdown root page carries the .md suffix");
      Assert (File_Of (Pages, 2) = "myapp-install.md", "the Markdown child page too");
      Assert (Has (Body_Of (Pages, 1), "# `"), "the Markdown body is GFM (code-spanned H1)");
      Assert (Has (Body_Of (Pages, 1), "## Usage"), "the Markdown body carries the Usage section");
      Assert (not Has (Body_Of (Pages, 1), ".TH "), "no roff vocabulary leaks into the Markdown output");
   end Test_Markdown_Routing;

   procedure Test_Format_Image_Spellings (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Format_Image (Format_Man) = "man", "the man value spelling is ""man""");
      Assert (Format_Image (Format_Markdown) = "markdown", "the markdown value spelling is ""markdown""");
      pragma Compile_Time_Error (Default_Format /= Format_Man, "the default format is man (opt-in Markdown)");
   end Test_Format_Image_Spellings;

   ---------------------------------------------------------------------------
   --  Test case group: shared separator + determinism
   ---------------------------------------------------------------------------

   type Shared_Options_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Shared_Options_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Shared_Options_Test_Case);

   --  @relation(REQ-MKDN-006)
   procedure Test_Separator_Applied_To_Both_Formats (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-018)
   procedure Test_Two_Runs_Per_Format_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Shared_Options_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Shared separator and per-format determinism");
   end Name;

   overriding
   procedure Register_Tests (T : in out Shared_Options_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Separator_Applied_To_Both_Formats'Access,
         "--separator applies identically to man and markdown filenames");
      Register_Routine
        (T,
         Test_Two_Runs_Per_Format_Byte_Identical'Access,
         "Two full runs per format are byte-identical (FUNC-MKDN-018)");
   end Register_Tests;

   procedure Test_Separator_Applied_To_Both_Formats (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Man_Pages : constant Renderer.Page_Vectors.Vector := Render_Ok (Sample_Document, Tool_Config (Format_Man, "_"));
      Md_Pages  : constant Renderer.Page_Vectors.Vector :=
        Render_Ok (Sample_Document, Tool_Config (Format_Markdown, "_"));
   begin
      Assert (File_Of (Man_Pages, 2) = "myapp_install.1", "the man filename uses the configured separator");
      Assert (File_Of (Md_Pages, 2) = "myapp_install.md", "the Markdown filename uses the same configured separator");
   end Test_Separator_Applied_To_Both_Formats;

   procedure Test_Two_Runs_Per_Format_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      D : constant Model.Document := Sample_Document;

      procedure Check_Format (Format : Output_Format; Context : String) is
         O      : constant Tool_Options := Tool_Config (Format);
         First  : constant Renderer.Page_Vectors.Vector := Render_Ok (D, O);
         Second : constant Renderer.Page_Vectors.Vector := Render_Ok (D, O);
      begin
         Assert
           (Renderer.Page_Vectors.Length (First) = Renderer.Page_Vectors.Length (Second),
            Context & ": same model -> same page count");
         for I in 1 .. Natural (Renderer.Page_Vectors.Length (First)) loop
            Assert (File_Of (First, I) = File_Of (Second, I), Context & ": deterministic filenames across runs");
            Assert (Body_Of (First, I) = Body_Of (Second, I), Context & ": deterministic page bytes across runs");
         end loop;
      end Check_Format;
   begin
      Check_Format (Format_Man, "man");
      Check_Format (Format_Markdown, "markdown");
   end Test_Two_Runs_Per_Format_Byte_Identical;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Routing_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Shared_Options_Test_Case));
      return Result;
   end Suite;

end Aclida_Docgen_Format_Selector_Tests;
