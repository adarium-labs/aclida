-------------------------------------------------------------------------------
--  Aclida_Docgen_Markdown_Renderer_Tests - Unit Tests for Markdown_Renderer
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Model-building helpers build valid trees; every render pins Resolved_Date
--  to "2026-09-24" and Format = Format_Markdown.  Structural helpers locate
--  section headings and table rows so expectations state the assembly rules
--  without over-pinning incidental blank-line placement.

with Ada.Containers;
with Ada.Strings.Unbounded;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Markdown;
with Aclida_Docgen.Markdown_Renderer;
with Aclida_Docgen.Model;
with Aclida_Docgen.Options;
with Aclida_Docgen.Renderer;

package body Aclida_Docgen_Markdown_Renderer_Tests is

   use AUnit.Test_Cases.Registration;
   use Ada.Strings.Unbounded;
   use Aclida_Docgen.Model;
   use Aclida_Docgen.Options;
   use Aclida_Docgen.Renderer;
   use Aclida_Docgen.Markdown_Renderer;

   package Model renames Aclida_Docgen.Model;
   package Renderer renames Aclida_Docgen.Renderer;
   package Markdown renames Aclida_Docgen.Markdown;
   package Markdown_Renderer renames Aclida_Docgen.Markdown_Renderer;

   use type Aclida_Docgen.Errors.Error_Kind;
   use type Ada.Containers.Count_Type;

   NL : constant Character := ASCII.LF;

   Pinned_Date : constant String := "2026-09-24";

   --  U+2026 HORIZONTAL ELLIPSIS (UTF-8 E2 80 A6): the generator must never
   --  emit it as its own punctuation (FUNC-MKDN-006's ASCII scope note).
   Unicode_Ellipsis : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);

   --  Decoded UTF-8 fixtures for the losslessness test (REQ-MKDN-005).
   E_Acute  : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
   Grinning : constant String :=
     Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#);

   ---------------------------------------------------------------------------
   --  Model-building helpers (test-side; tech spec section 10.2 group 5)
   ---------------------------------------------------------------------------

   function New_Cmd (Name : String; Description : String := "") return Model.Command_Ptr is
      C : constant Model.Command_Ptr := new Model.Command_Node'(others => <>);
   begin
      C.all.Name := To_Unbounded_String (Name);
      C.all.Description := To_Unbounded_String (Description);
      return C;
   end New_Cmd;

   function Opt (Long_Name : String; Short_Alias : String := ""; Description : String := "") return Model.Option_Node is
      O : Model.Option_Node := (others => <>);
   begin
      O.Name := To_Unbounded_String (Long_Name);
      O.Description := To_Unbounded_String (Description);
      if Short_Alias /= "" then
         Model.String_Vectors.Append (O.Aliases, To_Unbounded_String (Short_Alias));
      end if;
      return O;
   end Opt;

   procedure Add_Opt (C : Model.Command_Ptr; O : Model.Option_Node) is
   begin
      Model.Option_Vectors.Append (C.all.Options, O);
   end Add_Opt;

   procedure Add_Sub (Parent : Model.Command_Ptr; Child : Model.Command_Ptr) is
   begin
      Model.Command_Ptr_Vectors.Append (Parent.all.Subcommands, Child);
   end Add_Sub;

   procedure Add_Exit (C : Model.Command_Ptr; Code : Natural; Description : String) is
   begin
      Model.Exit_Code_Vectors.Append (C.all.Exit_Codes, Model.Exit_Code_Node'(Code, To_Unbounded_String (Description)));
   end Add_Exit;

   procedure Add_Arg (C : Model.Command_Ptr; A : Model.Argument_Node) is
   begin
      Model.Argument_Vectors.Append (C.all.Arguments, A);
   end Add_Arg;

   function Doc_Of
     (Root : Model.Command_Ptr; Title : String := ""; Summary : String := ""; Version : String := "")
      return Model.Document
   is
      D : Model.Document := (Root => Root, others => <>);
   begin
      if Title /= "" then
         D.Title := To_Unbounded_String (Title);
      end if;
      if Summary /= "" then
         D.Summary := To_Unbounded_String (Summary);
      end if;
      if Version /= "" then
         D.Version := To_Unbounded_String (Version);
      end if;
      return D;
   end Doc_Of;

   --  Validated tool options selecting the Markdown renderer.
   function Md_Options (Separator : String := "-") return Tool_Options is
      O : Tool_Options := (others => <>);
   begin
      O.Output_Directory := To_Unbounded_String ("docs/");
      O.Format := Format_Markdown;
      O.Separator := To_Unbounded_String (Separator);
      O.Resolved_Date := To_Unbounded_String (Pinned_Date);
      return O;
   end Md_Options;

   function Render_Md_Ok (D : Model.Document; O : Tool_Options := Md_Options) return Renderer.Page_Vectors.Vector is
      R : constant Renderer.Render_Results.Result := Markdown_Renderer.Render_Markdown_Tree (D, O);
   begin
      Assert
        (Renderer.Render_Results.Is_Success (R),
         "Render_Markdown_Tree must succeed; error was: "
         & Aclida_Docgen.Errors.Message_Image (Renderer.Render_Results.Get_Error (R)));
      return Renderer.Render_Results.Get_Value (R);
   end Render_Md_Ok;

   procedure Render_Md_Must_Fail (D : Model.Document; O : Tool_Options := Md_Options; Msg : String) is
      R : constant Renderer.Render_Results.Result := Markdown_Renderer.Render_Markdown_Tree (D, O);
   begin
      Assert (not Renderer.Render_Results.Is_Success (R), Msg);
      Assert
        (Renderer.Render_Results.Get_Error (R).Kind = Aclida_Docgen.Errors.K_Invalid_Dump,
         Msg & " (renderer failures carry Kind K_Invalid_Dump / exit 2)");
   end Render_Md_Must_Fail;

   function Body_Of (Pages : Renderer.Page_Vectors.Vector; I : Positive) return String is
   begin
      return To_String (Renderer.Page_Vectors.Element (Pages, I).Body_Text);
   end Body_Of;

   function File_Of (Pages : Renderer.Page_Vectors.Vector; I : Positive) return String is
   begin
      return To_String (Renderer.Page_Vectors.Element (Pages, I).Filename);
   end File_Of;

   ---------------------------------------------------------------------------
   --  Page-inspection helpers
   ---------------------------------------------------------------------------

   function Contains_Position (Text : String; Fragment : String) return Natural is
   begin
      if Text'Length < Fragment'Length then
         return 0;
      end if;
      for I in Text'First .. Text'Last - Fragment'Length + 1 loop
         if Text (I .. I + Fragment'Length - 1) = Fragment then
            return I;
         end if;
      end loop;
      return 0;
   end Contains_Position;

   function Has (Text : String; Fragment : String) return Boolean
   is (Contains_Position (Text, Fragment) > 0);

   function Count_Occurrences (Text : String; Fragment : String) return Natural is
      Total : Natural := 0;
   begin
      if Fragment'Length = 0 or else Text'Length < Fragment'Length then
         return 0;
      end if;
      for I in Text'First .. Text'Last - Fragment'Length + 1 loop
         if Text (I .. I + Fragment'Length - 1) = Fragment then
            Total := Total + 1;
         end if;
      end loop;
      return Total;
   end Count_Occurrences;

   function Line_At (Text : String; Position : Positive) return String is
   begin
      for I in Position .. Text'Last loop
         if Text (I) = ASCII.LF then
            return Text (Position .. I - 1);
         end if;
      end loop;
      return Text (Position .. Text'Last);
   end Line_At;

   function First_Line_With (Text : String; Prefix : String) return String is
      Position : Positive := Text'First;
   begin
      while Position <= Text'Last loop
         declare
            This_Line : constant String := Line_At (Text, Position);
         begin
            if This_Line'Length >= Prefix'Length
              and then This_Line (This_Line'First .. This_Line'First + Prefix'Length - 1) = Prefix
            then
               return This_Line;
            end if;
         end;
         Position := Position + Line_At (Text, Position)'Length + 1;
      end loop;
      return "";
   end First_Line_With;

   --  Position of the exact "## <Heading>" section line, or 0.
   function Heading_Pos (Text : String; Heading : String) return Natural is
      Pattern : constant String := "## " & Heading;
   begin
      if Text'Length < Pattern'Length then
         return 0;
      end if;
      for I in Text'First .. Text'Last - Pattern'Length + 1 loop
         if Text (I .. I + Pattern'Length - 1) = Pattern
           and then (I = Text'First or else Text (I - 1) = ASCII.LF)
           and then (I + Pattern'Length > Text'Last or else Text (I + Pattern'Length) = ASCII.LF)
         then
            return I;
         end if;
      end loop;
      return 0;
   end Heading_Pos;

   function Has_Heading (Text : String; Heading : String) return Boolean
   is (Heading_Pos (Text, Heading) > 0);

   function Has_Table_Row (Text : String; Left : String; Right : String) return Boolean
   is (Has (Text, "| " & Left & " | " & Right & " |"));

   ---------------------------------------------------------------------------
   --  Test case group: Header / H1 rules (FUNC-MKDN-005)
   ---------------------------------------------------------------------------

   type Header_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Header_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Header_Test_Case);

   --  @relation(FUNC-MKDN-005)
   procedure Test_Root_H1_From_Title (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-005)
   procedure Test_Root_H1_Fallback_To_Root_Name (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-005)
   procedure Test_NonRoot_H1_Qualified (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-005)
   procedure Test_Summary_Version_Authors (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-005)
   procedure Test_Absent_Header_Fields_Omitted (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-018)
   procedure Test_Banner_First_Line (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Header_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Header and H1 rules (FUNC-MKDN-005)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Header_Test_Case) is
   begin
      Register_Routine (T, Test_Root_H1_From_Title'Access, "Root page H1 is the code-spanned info.title");
      Register_Routine
        (T, Test_Root_H1_Fallback_To_Root_Name'Access, "Root page H1 falls back to the root command name");
      Register_Routine
        (T, Test_NonRoot_H1_Qualified'Access, "Non-root page H1 is the code-spanned qualified command name");
      Register_Routine
        (T, Test_Summary_Version_Authors'Access, "Summary, Version <v> and Authors paragraphs render in order");
      Register_Routine
        (T, Test_Absent_Header_Fields_Omitted'Access, "Absent identity fields are omitted, never fabricated");
      Register_Routine (T, Test_Banner_First_Line'Access, "The first line is the fixed HTML-comment banner");
   end Register_Tests;

   procedure Test_Root_H1_From_Title (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "My App")), 1);
   begin
      Assert (Has (Page, "# `My App`" & NL), "the root H1 is the code-spanned info.title");
   end Test_Root_H1_From_Title;

   procedure Test_Root_H1_Fallback_To_Root_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root)), 1);
   begin
      Assert (Has (Page, "# `myapp`" & NL), "without info.title the H1 falls back to the root command name");
   end Test_Root_H1_Fallback_To_Root_Name;

   procedure Test_NonRoot_H1_Qualified (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Child : constant Model.Command_Ptr := New_Cmd ("install", "Install a package");
   begin
      Add_Sub (Root, Child);
      declare
         Pages : constant Renderer.Page_Vectors.Vector := Render_Md_Ok (Doc_Of (Root, Title => "myapp"));
      begin
         Assert
           (Has (Body_Of (Pages, 2), "# `myapp install`" & NL),
            "a non-root page H1 is the code-spanned qualified command name");
      end;
   end Test_NonRoot_H1_Qualified;

   procedure Test_Summary_Version_Authors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root description");
      D    : Model.Document := Doc_Of (Root, Title => "myapp", Summary => "Test application", Version => "1.2.0");
   begin
      D.Authors.Append (To_Unbounded_String ("Ada Lovelace"));
      D.Authors.Append (To_Unbounded_String ("Grace Hopper"));
      declare
         Page : constant String := Body_Of (Render_Md_Ok (D), 1);
      begin
         Assert (Has (Page, "Test application"), "the summary paragraph comes from info.summary");
         Assert (Has (Page, "Version 1.2.0"), "the version paragraph is 'Version <v>'");
         Assert
           (Has (Page, "Authors: Ada Lovelace, Grace Hopper"), "authors render comma-joined in registration order");
         Assert
           (Contains_Position (Page, "Test application") < Contains_Position (Page, "Version 1.2.0"),
            "the summary precedes the version paragraph");
      end;
   end Test_Summary_Version_Authors;

   procedure Test_Absent_Header_Fields_Omitted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
   begin
      Assert (not Has (Page, "Version "), "no info.version -> no version paragraph");
      Assert (not Has (Page, "Authors:"), "no x-aclida-authors facet -> no authors paragraph");
   end Test_Absent_Header_Fields_Omitted;

   procedure Test_Banner_First_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
   begin
      Assert
        (Page'Length >= Markdown.Banner_Text'Length
         and then Page (Page'First .. Page'First + Markdown.Banner_Text'Length - 1) = Markdown.Banner_Text,
         "the page begins with the fixed HTML-comment banner (no timestamp)");
   end Test_Banner_First_Line;

   ---------------------------------------------------------------------------
   --  Test case group: Usage (FUNC-MKDN-006)
   ---------------------------------------------------------------------------

   type Usage_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Usage_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Usage_Test_Case);

   --  @relation(FUNC-MKDN-006)
   procedure Test_Usage_Always_Present (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-006)
   procedure Test_Usage_Command_And_Options_Placeholders (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-006)
   procedure Test_Usage_Direct_Mode_Suppresses_Options (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-006)
   procedure Test_Usage_Positional_Grammar (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-006)
   procedure Test_Usage_Ascii_Ellipsis (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Usage_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Usage section grammar (FUNC-MKDN-006)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Usage_Test_Case) is
   begin
      Register_Routine (T, Test_Usage_Always_Present'Access, "Every page carries '## Usage' with a bare fenced block");
      Register_Routine
        (T, Test_Usage_Command_And_Options_Placeholders'Access, "[COMMAND] and [OPTIONS] appear per the facets");
      Register_Routine
        (T, Test_Usage_Direct_Mode_Suppresses_Options'Access, "parsingMode = direct suppresses [OPTIONS]");
      Register_Routine
        (T, Test_Usage_Positional_Grammar'Access, "Required/optional/variadic positionals use <NAME>/[NAME]/...");
      Register_Routine (T, Test_Usage_Ascii_Ellipsis'Access, "The generator's ellipsis is ASCII '...', never U+2026");
   end Register_Tests;

   procedure Test_Usage_Always_Present (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
   begin
      Assert (Has_Heading (Page, "Usage"), "Usage is unconditional (every command)");
      Assert (Has (Page, "```" & NL & "myapp" & NL & "```"), "the invocation lives in a bare fenced code block");
   end Test_Usage_Always_Present;

   procedure Test_Usage_Command_And_Options_Placeholders (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
   begin
      Add_Opt (Root, Opt ("--verbose", "-v", "Verbose"));
      Add_Sub (Root, New_Cmd ("serve", "Serve"));
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has (Page, "[COMMAND]"), "[COMMAND] appears when non-hidden subcommands exist");
         Assert (Has (Page, "[OPTIONS]"), "[OPTIONS] appears when visible options exist and mode is not direct");
      end;
   end Test_Usage_Command_And_Options_Placeholders;

   procedure Test_Usage_Direct_Mode_Suppresses_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
   begin
      Root.all.Mode_Is_Direct := True;
      Add_Opt (Root, Opt ("--verbose", "-v", "Verbose"));
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (not Has (Page, "[OPTIONS]"), "direct-mode pages keep [OPTIONS] out of the Usage fence");
      end;
   end Test_Usage_Direct_Mode_Suppresses_Options;

   procedure Test_Usage_Positional_Grammar (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root   : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Target : Model.Argument_Node := (others => <>);
      Paths  : Model.Argument_Node := (others => <>);
   begin
      Target.Name := To_Unbounded_String ("target");
      Target.Required := True;
      Target.Arity_Min := 1;
      Target.Arity_Max := 1;
      Add_Arg (Root, Target);
      Paths.Name := To_Unbounded_String ("paths");
      Paths.Arity_Min := 0;
      Paths.Arity_Max := 8;
      Add_Arg (Root, Paths);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has (Page, "<TARGET>"), "a required positional renders as <NAME>");
         Assert (Has (Page, "[PATHS]"), "an optional positional renders as [NAME]");
         Assert (Has (Page, "..."), "a variadic positional carries a trailing ...");
      end;
   end Test_Usage_Positional_Grammar;

   procedure Test_Usage_Ascii_Ellipsis (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Paths : Model.Argument_Node := (others => <>);
   begin
      Paths.Name := To_Unbounded_String ("paths");
      Paths.Arity_Min := 0;
      Paths.Arity_Max := 8;
      Add_Arg (Root, Paths);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has (Page, "..."), "the generator's ellipsis is three ASCII full stops");
         Assert (not Has (Page, Unicode_Ellipsis), "the generator never emits U+2026 as its own punctuation");
      end;
   end Test_Usage_Ascii_Ellipsis;

   ---------------------------------------------------------------------------
   --  Test case group: Options (FUNC-MKDN-008)
   ---------------------------------------------------------------------------

   type Options_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Options_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Options_Test_Case);

   --  @relation(FUNC-MKDN-008)
   procedure Test_Options_Table_Shape (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-008)
   procedure Test_Option_Cell_Spellings_And_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-008)
   procedure Test_Annotation_Fixed_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-008)
   procedure Test_Category_Group_Label (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-008)
   procedure Test_Hidden_Options_Filtered (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-016)
   procedure Test_Escaped_Pipe_In_Cell (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-008)
   procedure Test_Repeatable_Option_Row (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-008)
   procedure Test_Repeatable_Required_Option_Row (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-008)
   procedure Test_Repeatable_Flag_Row (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-008)
   procedure Test_Last_Wins_And_Variadic_Occurrence_Rows (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-007)
   --  @relation(FUNC-MKDN-016)
   procedure Test_Default_Hint_Part_Escaped (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-007)
   --  @relation(FUNC-MKDN-016)
   procedure Test_Default_Text_Escaped (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-007)
   procedure Test_Optional_Value_Cell (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-007)
   procedure Test_Delimiter_Part_Position (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-007)
   procedure Test_Value_Surface_Absent_Rows_As_Before (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-008)
   procedure Test_Negatable_Flag_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Options_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Options table, spellings, annotations (FUNC-MKDN-008)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Options_Test_Case) is
   begin
      Register_Routine
        (T, Test_Options_Table_Shape'Access, "The Options section is a GFM '| Option | Description |' table");
      Register_Routine
        (T,
         Test_Option_Cell_Spellings_And_Placeholder'Access,
         "Option cells code-span the joined spellings plus the value placeholder");
      Register_Routine
        (T, Test_Annotation_Fixed_Order'Access, "required; default; allowed; env; sensitive; deprecated in that order");
      Register_Routine (T, Test_Category_Group_Label'Access, "A first-encounter category group gets a bold label");
      Register_Routine (T, Test_Hidden_Options_Filtered'Access, "Hidden options never reach the table");
      Register_Routine (T, Test_Escaped_Pipe_In_Cell'Access, "A pipe in a description is escaped as \\|");
      Register_Routine
        (T, Test_Repeatable_Option_Row'Access, "A repeatable option renders PLACEHOLDER... and the repeatable part");
      Register_Routine
        (T, Test_Repeatable_Required_Option_Row'Access, "A required repeatable option renders (required; repeatable)");
      Register_Routine (T, Test_Repeatable_Flag_Row'Access, "A repeatable flag renders the repeatable part only");
      Register_Routine
        (T,
         Test_Last_Wins_And_Variadic_Occurrence_Rows'Access,
         "Last-wins/Single carry no indicator; variadic keeps its ... suffix");
      Register_Routine
        (T,
         Test_Default_Hint_Part_Escaped'Access,
         "x-aclida-default-hint renders the escaped (default: <hint>) part (REQ-MKDN-007 AC-1)");
      Register_Routine
        (T, Test_Default_Text_Escaped'Access, "The default text is escaped like the cell text (tech spec R7)");
      Register_Routine
        (T,
         Test_Optional_Value_Cell'Access,
         "An optional value renders --name[=META] with ... inside the brackets (REQ-MKDN-007 AC-2)");
      Register_Routine
        (T,
         Test_Delimiter_Part_Position'Access,
         "values separated by ... after repeatable, before default (REQ-MKDN-007 AC-3)");
      Register_Routine
        (T,
         Test_Value_Surface_Absent_Rows_As_Before'Access,
         "Without the value surface facets a row renders as before (REQ-MKDN-007 AC-4)");
      Register_Routine
        (T,
         Test_Negatable_Flag_Spelling'Access,
         "A negatable flag renders --[no-]name; x-aclida-no-negation and valued options do not");
   end Register_Tests;

   procedure Test_Options_Table_Shape (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
   begin
      Add_Opt (Root, Opt ("--verbose", "-v", "Increase verbosity"));
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has_Heading (Page, "Options"), "the Options section is present");
         Assert
           (Has (Page, "| Option | Description |" & NL & "| --- | --- |" & NL),
            "the header row and delimiter match the GFM table shape");
      end;
   end Test_Options_Table_Shape;

   procedure Test_Option_Cell_Spellings_And_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
   begin
      Add_Opt (Root, Opt ("--verbose", "-v", "Increase verbosity"));
      Add_Opt (Root, Opt ("--target", "-t", "Snapshot target"));
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert
           (Has_Table_Row (Page, "`--[no-]verbose, -v`", "Increase verbosity"),
            "a flag cell code-spans the comma-joined long and short spellings");
         Assert (Has (Page, "`--[no-]target, -t`"), "the second flag's spellings are code-spanned");
      end;
   end Test_Option_Cell_Spellings_And_Placeholder;

   procedure Test_Negatable_Flag_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root   : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Help   : Model.Option_Node := Opt ("--help", "-h", "Print help");
      Target : Model.Option_Node := Opt ("--target", "-t", "Snapshot target");
   begin
      Add_Opt (Root, Opt ("--color", "-c", "Colour the output"));
      Help.No_Negation := True;
      Add_Opt (Root, Help);
      Target.Has_Value := True;
      Target.Value_Max := 1;
      Target.Placeholder := To_Unbounded_String ("TARGET");
      Add_Opt (Root, Target);
      Add_Opt (Root, Opt ("-q", "", "Short-only flag"));
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert
           (Has_Table_Row (Page, "`--[no-]color, -c`", "Colour the output"),
            "a negatable flag renders the help's --[no-]name spelling, got" & NL & Page);
         Assert (Has_Table_Row (Page, "`--help, -h`", "Print help"), "x-aclida-no-negation keeps the plain spelling");
         Assert (Has (Page, "`--target, -t TARGET`"), "a valued option is never negation-wrapped");
         Assert (Has (Page, "`-q`"), "a short-only flag passes through unchanged");
      end;
   end Test_Negatable_Flag_Spelling;

   procedure Test_Annotation_Fixed_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      O    : Model.Option_Node := Opt ("--token", "-t", "Use the token");
   begin
      O.Required := True;
      O.Has_Value := True;
      O.Value_Max := 1;
      O.Placeholder := To_Unbounded_String ("VALUE");
      O.Default_Value := To_Unbounded_String ("stable");
      O.Has_Allowed := True;
      O.Allowed_Text := To_Unbounded_String ("1 .. 3");
      O.Has_Env := True;
      O.Env_Name := To_Unbounded_String ("DEMO_TOKEN");
      O.Sensitive := True;
      O.Deprecated := True;
      O.Deprecation_Message := To_Unbounded_String ("Use --new");
      Add_Opt (Root, O);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
         Row  : constant String :=
           "| `--token, -t VALUE` | Use the token (required; default: stable; allowed: 1 .. 3;"
           & " env: DEMO\_TOKEN; sensitive value; deprecated: Use --new) |";
      begin
         Assert (Has (Page, Row), "the description cell carries the fixed annotation tail in canonical order");
      end;
   end Test_Annotation_Fixed_Order;

   procedure Test_Category_Group_Label (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root        : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Categorized : Model.Option_Node := Opt ("--special", "", "Special option");
   begin
      Categorized.Category_Name := To_Unbounded_String ("Output options");
      Add_Opt (Root, Opt ("--plain", "", "Plain option"));
      Add_Opt (Root, Categorized);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has (Page, "**Output options**"), "a first-encounter category group gets a bold label");
         Assert
           (Contains_Position (Page, "**Output options**") < Contains_Position (Page, "`--[no-]special`"),
            "the bold label precedes its group's entries");
      end;
   end Test_Category_Group_Label;

   procedure Test_Hidden_Options_Filtered (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root       : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Hidden_Opt : Model.Option_Node := Opt ("--secret", "", "Internal");
   begin
      Hidden_Opt.Hidden := True;
      Add_Opt (Root, Hidden_Opt);
      Add_Opt (Root, Opt ("--visible", "", "Public"));
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (not Has (Page, "--secret"), "hidden options never reach the Options table");
      end;
   end Test_Hidden_Options_Filtered;

   procedure Test_Escaped_Pipe_In_Cell (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
   begin
      Add_Opt (Root, Opt ("--mode", "", "Either a | b"));
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has (Page, "Either a \| b"), "a pipe in a table cell is escaped so the table structure survives");
      end;
   end Test_Escaped_Pipe_In_Cell;

   --  Value option carrying the holder placeholder TAG.
   function Value_Opt
     (Long_Name : String; Short_Alias : String; Description : String; Maximum : Natural := 1) return Model.Option_Node
   is
      O : Model.Option_Node := Opt (Long_Name, Short_Alias, Description);
   begin
      O.Has_Value := True;
      O.Value_Max := Maximum;
      O.Placeholder := To_Unbounded_String ("TAG");
      return O;
   end Value_Opt;

   procedure Test_Repeatable_Option_Row (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      O    : Model.Option_Node := Value_Opt ("--tag", "-g", "Additional tag");
   begin
      O.Occurrences := Model.Policy_Repeatable;
      Add_Opt (Root, O);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert
           (Has_Table_Row (Page, "`--tag, -g TAG...`", "Additional tag (repeatable)"),
            "a repeatable option renders TAG... plus the repeatable part (AC-1)");
      end;
   end Test_Repeatable_Option_Row;

   procedure Test_Repeatable_Required_Option_Row (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      O    : Model.Option_Node := Value_Opt ("--tag", "", "Additional tag");
   begin
      O.Occurrences := Model.Policy_Repeatable;
      O.Required := True;
      O.Default_Value := To_Unbounded_String ("none");
      Add_Opt (Root, O);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert
           (Has_Table_Row (Page, "`--tag TAG...`", "Additional tag (required; repeatable; default: none)"),
            "repeatable follows required and precedes default (AC-2)");
      end;
   end Test_Repeatable_Required_Option_Row;

   procedure Test_Repeatable_Flag_Row (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      O    : Model.Option_Node := Opt ("--debug", "-d", "Increase debug verbosity");
   begin
      O.Occurrences := Model.Policy_Repeatable;
      Add_Opt (Root, O);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert
           (Has_Table_Row (Page, "`--[no-]debug, -d`", "Increase debug verbosity (repeatable)"),
            "a repeatable flag carries the part only, no placeholder or ... (AC-3)");
      end;
   end Test_Repeatable_Flag_Row;

   procedure Test_Last_Wins_And_Variadic_Occurrence_Rows (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root      : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Last_Wins : Model.Option_Node := Value_Opt ("--mode", "", "Pick a mode");
      Both      : Model.Option_Node := Value_Opt ("--pairs", "", "Many pairs", Maximum => 2);
   begin
      Last_Wins.Occurrences := Model.Policy_Last_Wins;
      Both.Occurrences := Model.Policy_Repeatable;
      Add_Opt (Root, Last_Wins);
      Add_Opt (Root, Opt ("--plain", "", "Plain flag"));
      Add_Opt (Root, Value_Opt ("--files", "", "Many files", Maximum => 3));
      Add_Opt (Root, Both);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has_Table_Row (Page, "`--mode TAG`", "Pick a mode"), "a last-wins option renders no indicator (AC-4)");
         Assert (Has_Table_Row (Page, "`--[no-]plain`", "Plain flag"), "a Single flag renders no indicator (AC-4)");
         Assert
           (Has_Table_Row (Page, "`--files TAG...`", "Many files"),
            "a variadic, non-repeatable option keeps one ... and no part (AC-5)");
         Assert
           (Has_Table_Row (Page, "`--pairs TAG...`", "Many pairs (repeatable)"),
            "variadic AND repeatable: one ... suffix plus the repeatable part");
      end;
   end Test_Last_Wins_And_Variadic_Occurrence_Rows;

   procedure Test_Default_Hint_Part_Escaped (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root   : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Source : Model.Option_Node := Value_Opt ("--source", "", "Override the source");
      Manual : Model.Option_Node := Value_Opt ("--manual", "", "Override the manual");
      Fast   : Model.Option_Node := Opt ("--fast", "", "Fast mode");
      Both   : Model.Option_Node := Value_Opt ("--level", "", "Log level");
   begin
      Source.Placeholder := To_Unbounded_String ("SOURCE");
      Source.Default_Hint := To_Unbounded_String ("<title> <version>");
      Manual.Placeholder := To_Unbounded_String ("MANUAL");
      Manual.Default_Hint := To_Unbounded_String ("<title>");
      Manual.Has_Env := True;
      Manual.Env_Name := To_Unbounded_String ("APP_MANUAL");
      Fast.Default_Hint := To_Unbounded_String ("auto-detected");
      Both.Placeholder := To_Unbounded_String ("LEVEL");
      Both.Default_Value := To_Unbounded_String ("info");
      Both.Default_Hint := To_Unbounded_String ("from the profile");
      Add_Opt (Root, Source);
      Add_Opt (Root, Manual);
      Add_Opt (Root, Fast);
      Add_Opt (Root, Both);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert
           (Has_Table_Row (Page, "`--source SOURCE`", "Override the source (default: \<title\> \<version\>)"),
            "REQ-MKDN-007 AC-1: the hint renders (default: <hint>) escaped per FUNC-MKDN-016, got" & NL & Page);
         Assert
           (Has_Table_Row (Page, "`--manual MANUAL`", "Override the manual (default: \<title\>; env: APP\_MANUAL)"),
            "REQ-MKDN-007 AC-1: the hint takes the default's place in the part order (before env)");
         Assert
           (Has_Table_Row (Page, "`--[no-]fast`", "Fast mode (default: auto-detected)"),
            "REQ-MKDN-007 AC-1: a flag hint renders the default part too");
         Assert
           (Has_Table_Row (Page, "`--level LEVEL`", "Log level (default: info)"),
            "REQ-MKDN-007: x-aclida-default wins over the hint when both are present");
         Assert (not Has (Page, "from the profile"), "REQ-MKDN-007: the hint is not rendered next to a real default");
         Assert (not Has (Page, "<title>"), "REQ-MKDN-007 AC-1: the hint never reaches the page as raw HTML");
      end;
   end Test_Default_Hint_Part_Escaped;

   procedure Test_Default_Text_Escaped (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Glob  : Model.Option_Node := Value_Opt ("--glob", "", "File pattern");
      Plain : Model.Option_Node := Value_Opt ("--home", "", "Home directory");
   begin
      Glob.Placeholder := To_Unbounded_String ("GLOB");
      Glob.Default_Value := To_Unbounded_String ("src/*.adb|<none>");
      Plain.Placeholder := To_Unbounded_String ("HOME");
      Plain.Default_Value := To_Unbounded_String ("/tmp");
      Add_Opt (Root, Glob);
      Add_Opt (Root, Plain);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert
           (Has_Table_Row (Page, "`--glob GLOB`", "File pattern (default: src/\*.adb\|\<none\>)"),
            "tech spec R7 / REQ-MKDN-007: the default text goes through Escape_Table_Cell, got" & NL & Page);
         Assert
           (Has_Table_Row (Page, "`--home HOME`", "Home directory (default: /tmp)"),
            "REQ-MKDN-007 AC-4: a default without special characters renders unchanged");
      end;
   end Test_Default_Text_Escaped;

   procedure Test_Optional_Value_Cell (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Color : Model.Option_Node := Value_Opt ("--color", "", "Colourise output");
      Tags  : Model.Option_Node := Value_Opt ("--tags", "", "Tags to apply", Maximum => 3);
      Label : Model.Option_Node := Value_Opt ("--label", "", "Labels to add");
   begin
      Color.Placeholder := To_Unbounded_String ("WHEN");
      Color.Value_Optional := True;
      Color.Implicit_Value := To_Unbounded_String ("always");
      Tags.Placeholder := To_Unbounded_String ("TAGS");
      Tags.Value_Optional := True;
      Label.Placeholder := To_Unbounded_String ("LABEL");
      Label.Value_Optional := True;
      Label.Occurrences := Model.Policy_Repeatable;
      Add_Opt (Root, Color);
      Add_Opt (Root, Tags);
      Add_Opt (Root, Label);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert
           (Has_Table_Row (Page, "`--color[=WHEN]`", "Colourise output"),
            "REQ-MKDN-007 AC-2: the optional value renders --color[=WHEN] in the code-span cell, got" & NL & Page);
         Assert
           (Has_Table_Row (Page, "`--tags[=TAGS...]`", "Tags to apply"),
            "REQ-MKDN-007 AC-2: a variadic optional value carries the ... inside the brackets");
         Assert
           (Has_Table_Row (Page, "`--label[=LABEL...]`", "Labels to add (repeatable)"),
            "REQ-MKDN-007 AC-2: a repeatable optional value carries the ... inside the brackets");
         Assert (not Has (Page, "always"), "REQ-MKDN-007: the implicit value is not rendered");
      end;
   end Test_Optional_Value_Cell;

   procedure Test_Delimiter_Part_Position (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root    : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Exclude : Model.Option_Node := Value_Opt ("--exclude", "", "Exclude globs", Maximum => 65535);
      Section : Model.Option_Node := Value_Opt ("--no-section", "", "Suppress a section", Maximum => 65535);
      Tag     : Model.Option_Node := Value_Opt ("--tag", "", "Tags", Maximum => 65535);
      Words   : Model.Option_Node := Value_Opt ("--word", "", "Words", Maximum => 65535);
   begin
      Exclude.Placeholder := To_Unbounded_String ("EXCLUDE");
      Exclude.Delimiters := To_Unbounded_String (",;");
      Exclude.Occurrences := Model.Policy_Repeatable;
      Exclude.Default_Value := To_Unbounded_String ("tmp");
      Section.Placeholder := To_Unbounded_String ("NO_SECTION");
      Section.Delimiters := To_Unbounded_String (",");
      Tag.Delimiters := To_Unbounded_String (",;:");
      Tag.Required := True;
      Words.Placeholder := To_Unbounded_String ("WORD");
      Words.Delimiters := To_Unbounded_String (",");
      Words.Word_Capture_Variadic := True;
      Add_Opt (Root, Exclude);
      Add_Opt (Root, Section);
      Add_Opt (Root, Tag);
      Add_Opt (Root, Words);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert
           (Has_Table_Row
              (Page,
               "`--exclude EXCLUDE...`",
               "Exclude globs (repeatable; values separated by ',' or ';'; default: tmp)"),
            "REQ-MKDN-007 AC-3: the part follows repeatable and precedes default, got" & NL & Page);
         Assert
           (Has_Table_Row (Page, "`--no-section NO_SECTION...`", "Suppress a section (values separated by ',')"),
            "REQ-MKDN-007: one delimiter renders values separated by ','");
         Assert
           (Has_Table_Row (Page, "`--tag TAG...`", "Tags (required; values separated by ',', ';' or ':')"),
            "REQ-MKDN-007: three delimiters join with the help's wording, after required");
         Assert
           (Has (Page, "`--word WORD...`"),
            "REQ-MKDN-007: the variadic word capture has no rendering effect on the placeholder");
      end;
   end Test_Delimiter_Part_Position;

   procedure Test_Value_Surface_Absent_Rows_As_Before (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Level : Model.Option_Node := Value_Opt ("--level", "-l", "Log level");
   begin
      Level.Placeholder := To_Unbounded_String ("LEVEL");
      Add_Opt (Root, Level);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert
           (Has_Table_Row (Page, "`--level, -l LEVEL`", "Log level"),
            "REQ-MKDN-007 AC-4: a plain value option keeps its cell and description");
         Assert
           (not Has (Page, "[=") and then not Has (Page, "separated by") and then not Has (Page, "default:"),
            "REQ-MKDN-007 AC-4: no bracketed value, no delimiter part, no default without the facets");
      end;
   end Test_Value_Surface_Absent_Rows_As_Before;

   ---------------------------------------------------------------------------
   --  Test case group: Inherited options (FUNC-MKDN-015)
   ---------------------------------------------------------------------------

   type Inherited_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Inherited_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Inherited_Test_Case);

   --  @relation(FUNC-MKDN-015)
   procedure Test_Inherited_Derivation_Nearest_Wins (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-015)
   procedure Test_Root_Has_No_Inherited_Section (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-015)
   --  @relation(REQ-IRJSON-017)
   procedure Test_Non_Inheritable_Option_Not_Inherited (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-007)
   --  @relation(FUNC-MKDN-015)
   procedure Test_Inherited_Value_Surface (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Inherited_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Inherited options derivation (FUNC-MKDN-015)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Inherited_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Inherited_Derivation_Nearest_Wins'Access,
         "Chain walk, name-dedup nearest wins, the page's own names dropped");
      Register_Routine
        (T, Test_Root_Has_No_Inherited_Section'Access, "The root page never carries the inherited section");
      Register_Routine
        (T,
         Test_Non_Inheritable_Option_Not_Inherited'Access,
         "An x-aclida-inheritable: false ancestor option is not inherited (KI-038)");
      Register_Routine
        (T,
         Test_Inherited_Value_Surface'Access,
         "Inherited rows carry the default hint, optional value and delimiters (REQ-MKDN-007)");
   end Register_Tests;

   --  Tree: root(--global-cfg, --verbose) -> mid(--verbose, --mid) ->
   --  leaf(--leaf, --verbose).
   function Inherited_Tree return Model.Document is
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      Mid  : constant Model.Command_Ptr := New_Cmd ("mid", "Mid level");
      Leaf : constant Model.Command_Ptr := New_Cmd ("leaf", "Leaf level");
   begin
      Add_Opt (Root, Opt ("--global-cfg", "", "Global configuration"));
      Add_Opt (Root, Opt ("--verbose", "", "Root verbose"));
      Add_Opt (Mid, Opt ("--verbose", "", "Mid verbose (nearest)"));
      Add_Opt (Mid, Opt ("--mid", "", "Mid only"));
      Add_Opt (Leaf, Opt ("--leaf", "", "Leaf only"));
      Add_Opt (Leaf, Opt ("--verbose", "", "Leaf verbose (own)"));
      Add_Sub (Root, Mid);
      Add_Sub (Mid, Leaf);
      return Doc_Of (Root, Title => "app");
   end Inherited_Tree;

   procedure Test_Inherited_Derivation_Nearest_Wins (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Pages     : constant Renderer.Page_Vectors.Vector := Render_Md_Ok (Inherited_Tree);
      Leaf_Page : constant String := Body_Of (Pages, 3);
      Pos       : constant Natural := Heading_Pos (Leaf_Page, "Options inherited from parent commands");
      Slice     : constant String := Leaf_Page (Pos .. Leaf_Page'Last);
   begin
      Assert (Pos > 0, "the leaf derives the inherited section from the dump-tree walk");
      Assert (Has (Slice, "`--[no-]mid`"), "the nearest ancestor's --mid is listed");
      Assert (Has (Slice, "`--[no-]global-cfg`"), "the transitive ancestor's --global-cfg is listed");
      Assert
        (Contains_Position (Slice, "`--[no-]mid`") < Contains_Position (Slice, "`--[no-]global-cfg`"),
         "nearest-ancestor-first ordering");
      Assert (not Has (Slice, "`--[no-]verbose`"), "the page's own --verbose (and its duplicates) are dropped");
      Assert (Count_Occurrences (Slice, "`--[no-]mid`") = 1, "name-dedup leaves one entry per name");
   end Test_Inherited_Derivation_Nearest_Wins;

   procedure Test_Root_Has_No_Inherited_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Pages     : constant Renderer.Page_Vectors.Vector := Render_Md_Ok (Inherited_Tree);
      Root_Page : constant String := Body_Of (Pages, 1);
      Leaf_Page : constant String := Body_Of (Pages, 3);
   begin
      Assert
        (not Has_Heading (Root_Page, "Options inherited from parent commands"),
         "the root has no ancestors: no inherited section");
      Assert
        (Heading_Pos (Leaf_Page, "Options") < Heading_Pos (Leaf_Page, "Options inherited from parent commands"),
         "local Options precede the inherited section (fixed order)");
   end Test_Root_Has_No_Inherited_Section;

   --  Tree: root(--shared, --root-only [not inheritable]) -> leaf(--leaf).
   procedure Test_Non_Inheritable_Option_Not_Inherited (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root      : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      Leaf      : constant Model.Command_Ptr := New_Cmd ("leaf", "Leaf level");
      Root_Only : Model.Option_Node := Opt ("--root-only", "", "Root only");
   begin
      Root_Only.Inheritable := False;
      Add_Opt (Root, Opt ("--shared", "", "Shared"));
      Add_Opt (Root, Root_Only);
      Add_Opt (Leaf, Opt ("--leaf", "", "Leaf only"));
      Add_Sub (Root, Leaf);
      declare
         Pages     : constant Renderer.Page_Vectors.Vector := Render_Md_Ok (Doc_Of (Root, Title => "app"));
         Root_Page : constant String := Body_Of (Pages, 1);
         Leaf_Page : constant String := Body_Of (Pages, 2);
      begin
         Assert (Has (Leaf_Page, "`--[no-]shared`"), "an inheritable ancestor option is inherited");
         Assert (not Has (Leaf_Page, "root-only"), "a non-inheritable ancestor option is not inherited");
         Assert (Has (Root_Page, "`--[no-]root-only`"), "it stays on its own command's page");
      end;
   end Test_Non_Inheritable_Option_Not_Inherited;

   --  Tree: root(--manual [hint], --color [optional value], --exclude
   --  [delimiters]) -> leaf(--leaf).
   procedure Test_Inherited_Value_Surface (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root    : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      Leaf    : constant Model.Command_Ptr := New_Cmd ("leaf", "Leaf level");
      Manual  : Model.Option_Node := Value_Opt ("--manual", "", "Override the manual");
      Color   : Model.Option_Node := Value_Opt ("--color", "", "Colourise output");
      Exclude : Model.Option_Node := Value_Opt ("--exclude", "", "Exclude globs", Maximum => 65535);
   begin
      Manual.Placeholder := To_Unbounded_String ("MANUAL");
      Manual.Default_Hint := To_Unbounded_String ("<title>");
      Color.Placeholder := To_Unbounded_String ("WHEN");
      Color.Value_Optional := True;
      Exclude.Placeholder := To_Unbounded_String ("EXCLUDE");
      Exclude.Delimiters := To_Unbounded_String (",;");
      Add_Opt (Root, Manual);
      Add_Opt (Root, Color);
      Add_Opt (Root, Exclude);
      Add_Opt (Leaf, Opt ("--leaf", "", "Leaf only"));
      Add_Sub (Root, Leaf);
      declare
         Leaf_Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "app")), 2);
         Pos       : constant Natural := Heading_Pos (Leaf_Page, "Options inherited from parent commands");
      begin
         Assert (Pos > 0, "the leaf page carries the inherited section");
         declare
            Slice : constant String := Leaf_Page (Pos .. Leaf_Page'Last);
         begin
            Assert
              (Has_Table_Row (Slice, "`--manual MANUAL`", "Override the manual (default: \<title\>)"),
               "REQ-MKDN-007 AC-1: an inherited row renders its escaped hint, got" & NL & Slice);
            Assert
              (Has_Table_Row (Slice, "`--color[=WHEN]`", "Colourise output"),
               "REQ-MKDN-007 AC-2: an inherited optional value keeps its bracketed cell");
            Assert
              (Has_Table_Row (Slice, "`--exclude EXCLUDE...`", "Exclude globs (values separated by ',' or ';')"),
               "REQ-MKDN-007 AC-3: an inherited row keeps its delimiter part");
         end;
      end;
   end Test_Inherited_Value_Surface;

   ---------------------------------------------------------------------------
   --  Test case group: Arguments (FUNC-MKDN-009)
   ---------------------------------------------------------------------------

   type Arguments_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Arguments_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Arguments_Test_Case);

   --  @relation(FUNC-MKDN-009)
   procedure Test_Arguments_Table (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-009)
   procedure Test_Argument_Variadic_And_Env (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-009)
   procedure Test_Argument_Kind_When_Present (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-019)
   procedure Test_Arguments_Omitted_When_None (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Arguments_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Arguments table and annotations (FUNC-MKDN-009)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Arguments_Test_Case) is
   begin
      Register_Routine
        (T, Test_Arguments_Table'Access, "The Arguments section is a GFM '| Argument | Description |' table");
      Register_Routine
        (T, Test_Argument_Variadic_And_Env'Access, "Variadic and env annotations render from the facets present");
      Register_Routine
        (T, Test_Argument_Kind_When_Present'Access, "A positional kind/type renders only when the dump carries one");
      Register_Routine (T, Test_Arguments_Omitted_When_None'Access, "No positionals -> no Arguments heading");
   end Register_Tests;

   procedure Test_Arguments_Table (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root   : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Target : Model.Argument_Node := (others => <>);
   begin
      Target.Name := To_Unbounded_String ("target");
      Target.Description := To_Unbounded_String ("Snapshot target");
      Target.Required := True;
      Target.Arity_Min := 1;
      Target.Arity_Max := 1;
      Add_Arg (Root, Target);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has_Heading (Page, "Arguments"), "the Arguments section is present");
         Assert
           (Has (Page, "| Argument | Description |" & NL & "| --- | --- |" & NL),
            "the Arguments table header matches the GFM shape");
         Assert
           (Has_Table_Row (Page, "`target`", "Snapshot target (required)"),
            "the row code-spans the name and carries the required annotation");
      end;
   end Test_Arguments_Table;

   procedure Test_Argument_Variadic_And_Env (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Paths : Model.Argument_Node := (others => <>);
   begin
      Paths.Name := To_Unbounded_String ("paths");
      Paths.Description := To_Unbounded_String ("Input paths");
      Paths.Arity_Min := 0;
      Paths.Arity_Max := 8;
      Paths.Has_Env := True;
      Paths.Env_Name := To_Unbounded_String ("TARGET_ENV");
      Add_Arg (Root, Paths);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert
           (Has_Table_Row (Page, "`paths`", "Input paths (variadic; env: TARGET\_ENV)"),
            "variadic and env annotations render from the facets present");
      end;
   end Test_Argument_Variadic_And_Env;

   procedure Test_Argument_Kind_When_Present (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root     : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      File_Arg : Model.Argument_Node := (others => <>);
   begin
      File_Arg.Name := To_Unbounded_String ("file");
      File_Arg.Description := To_Unbounded_String ("Input file");
      File_Arg.Has_Kind := True;
      File_Arg.Kind := To_Unbounded_String ("path");
      Add_Arg (Root, File_Arg);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has (Page, "path"), "a positional kind/type facet is rendered when the dump carries one");
      end;
   end Test_Argument_Kind_When_Present;

   procedure Test_Arguments_Omitted_When_None (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
   begin
      Assert (not Has_Heading (Page, "Arguments"), "no positionals -> no Arguments heading");
   end Test_Arguments_Omitted_When_None;

   ---------------------------------------------------------------------------
   --  Test case group: Commands (FUNC-MKDN-010/013)
   ---------------------------------------------------------------------------

   type Commands_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Commands_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Commands_Test_Case);

   --  @relation(FUNC-MKDN-010)
   procedure Test_Commands_Table_Links (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-010)
   --  @relation(FUNC-MKDN-013)
   procedure Test_Commands_Aliases_And_Topic (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-010)
   procedure Test_Commands_Category_Grouping (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-019)
   procedure Test_Commands_Omitted_When_None (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Commands_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Commands table, links, aliases, topics (FUNC-MKDN-010/013)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Commands_Test_Case) is
   begin
      Register_Routine
        (T, Test_Commands_Table_Links'Access, "Rows link the child page by relative .md path with a code-spanned name");
      Register_Routine (T, Test_Commands_Aliases_And_Topic'Access, "(aliases: a, b) and (topic) markers are appended");
      Register_Routine (T, Test_Commands_Category_Grouping'Access, "A child category produces a bold group label");
      Register_Routine (T, Test_Commands_Omitted_When_None'Access, "No visible children -> no Commands heading");
   end Register_Tests;

   procedure Test_Commands_Table_Links (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Child : constant Model.Command_Ptr := New_Cmd ("install", "Install a package");
   begin
      Add_Sub (Root, Child);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has_Heading (Page, "Commands"), "the Commands section is present");
         Assert
           (Has (Page, "| Command | Description |" & NL & "| --- | --- |" & NL),
            "the Commands table header matches the GFM shape");
         Assert
           (Has_Table_Row (Page, "[`myapp install`](myapp-install.md)", "Install a package"),
            "the row links the relative .md page and code-spans the qualified name");
      end;
   end Test_Commands_Table_Links;

   procedure Test_Commands_Aliases_And_Topic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Child : constant Model.Command_Ptr := New_Cmd ("install", "Install a package");
   begin
      Child.all.Aliases.Append (To_Unbounded_String ("i"));
      Child.all.Aliases.Append (To_Unbounded_String ("ins"));
      Child.all.Mode_Is_Topic := True;
      Add_Sub (Root, Child);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has (Page, "(aliases: i, ins)"), "aliases render as (aliases: a, b)");
         Assert (Has (Page, "(topic)"), "a topic command is marked (topic) in the Commands table");
      end;
   end Test_Commands_Aliases_And_Topic;

   procedure Test_Commands_Category_Grouping (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Child : constant Model.Command_Ptr := New_Cmd ("install", "Install a package");
   begin
      Child.all.Category_Name := To_Unbounded_String ("Core");
      Add_Sub (Root, Child);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has (Page, "**Core**"), "a child's first category entry groups its Commands row");
      end;
   end Test_Commands_Category_Grouping;

   procedure Test_Commands_Omitted_When_None (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
   begin
      Assert (not Has_Heading (Page, "Commands"), "no visible children -> no Commands heading");
   end Test_Commands_Omitted_When_None;

   ---------------------------------------------------------------------------
   --  Test case group: Environment (FUNC-MKDN-012)
   ---------------------------------------------------------------------------

   type Environment_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Environment_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Environment_Test_Case);

   --  @relation(FUNC-MKDN-012)
   procedure Test_Environment_Order_And_Verbatim (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-019)
   procedure Test_Environment_Omitted_When_None (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MKDN-007)
   --  @relation(FUNC-MKDN-012)
   procedure Test_Environment_Entity_Default_Hint (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Environment_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Environment table ordering and fidelity (FUNC-MKDN-012)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Environment_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Environment_Order_And_Verbatim'Access,
         "Entities, then option-bound, then roll-up names; names VERBATIM");
      Register_Routine (T, Test_Environment_Omitted_When_None'Access, "No env facets -> no Environment heading");
      Register_Routine
        (T,
         Test_Environment_Entity_Default_Hint'Access,
         "A standalone environment entry renders its escaped hint as the default part (REQ-MKDN-007 AC-1)");
   end Register_Tests;

   procedure Test_Environment_Order_And_Verbatim (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root   : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Entity : Model.Environment_Node := (others => <>);
      Bound  : Model.Option_Node := Opt ("--target", "-t", "Snapshot target");
   begin
      Entity.Name := To_Unbounded_String ("APP_HOME");
      Entity.Description := To_Unbounded_String ("Application home");
      Entity.Default := To_Unbounded_String ("/tmp");
      Model.Environment_Vectors.Append (Root.all.Environments, Entity);
      Bound.Has_Value := True;
      Bound.Value_Max := 1;
      Bound.Has_Env := True;
      Bound.Env_Name := To_Unbounded_String ("myApp_VerbatimEnv");
      Bound.Env_Allow_Empty := True;
      Add_Opt (Root, Bound);
      Root.all.Env_Names.Append (To_Unbounded_String ("STANDALONE"));
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has_Heading (Page, "Environment"), "env facets -> Environment section");
         Assert
           (Has (Page, "| Variable | Effect |" & NL & "| --- | --- |" & NL),
            "the Environment table header matches the GFM shape");
         Assert (Has (Page, "`APP_HOME`"), "the root standalone entity is listed");
         Assert
           (Has (Page, "Application home (default: /tmp)"), "the entity effect carries its description and default");
         Assert
           (Has (Page, "`myApp_VerbatimEnv`"), "the effective name is carried VERBATIM (never re-cased/re-prefixed)");
         Assert
           (not Has (Page, "MYAPP_") and not Has (Page, "MYAPP_VERBATIMENV"),
            "no re-prefixing or re-casing of effective names anywhere");
         Assert
           (Has (Page, "Read as the fallback value for `--target`."),
            "the option-bound effect uses the documented binding body");
         Assert (Has (Page, " Empty values allowed."), "x-aclida-env-allow-empty adds the documented note");
         Assert (Has (Page, "`STANDALONE`"), "uncovered envNames roll-up names are listed");
         Assert
           (Contains_Position (Page, "`APP_HOME`") < Contains_Position (Page, "`myApp_VerbatimEnv`"),
            "root entities come before option-bound entries");
         Assert
           (Contains_Position (Page, "`myApp_VerbatimEnv`") < Contains_Position (Page, "`STANDALONE`"),
            "roll-up names append after the option-bound entries");
      end;
   end Test_Environment_Order_And_Verbatim;

   procedure Test_Environment_Omitted_When_None (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
   begin
      Assert (not Has_Heading (Page, "Environment"), "no env facets -> no Environment heading");
   end Test_Environment_Omitted_When_None;

   procedure Test_Environment_Entity_Default_Hint (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root     : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Hinted   : Model.Environment_Node := (others => <>);
      Defaults : Model.Environment_Node := (others => <>);
   begin
      Hinted.Name := To_Unbounded_String ("APP_MANUAL");
      Hinted.Description := To_Unbounded_String ("Manual name");
      Hinted.Default_Hint := To_Unbounded_String ("<title>");
      Defaults.Name := To_Unbounded_String ("APP_HOME");
      Defaults.Description := To_Unbounded_String ("Home directory");
      Defaults.Default := To_Unbounded_String ("/tmp");
      Defaults.Default_Hint := To_Unbounded_String ("the user home");
      Model.Environment_Vectors.Append (Root.all.Environments, Hinted);
      Model.Environment_Vectors.Append (Root.all.Environments, Defaults);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert
           (Has_Table_Row (Page, "`APP_MANUAL`", "Manual name (default: \<title\>)"),
            "REQ-MKDN-007 AC-1: the environment entry renders its escaped hint, got" & NL & Page);
         Assert
           (Has_Table_Row (Page, "`APP_HOME`", "Home directory (default: /tmp)"),
            "REQ-MKDN-007: an entry's x-aclida-default wins over its hint");
         Assert (not Has (Page, "the user home"), "REQ-MKDN-007: the hint is not rendered next to a real default");
      end;
   end Test_Environment_Entity_Default_Hint;

   ---------------------------------------------------------------------------
   --  Test case group: Exit status (FUNC-MKDN-011)
   ---------------------------------------------------------------------------

   type Exit_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Exit_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Exit_Test_Case);

   --  @relation(FUNC-MKDN-011)
   procedure Test_Exit_Status_Declaration_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-019)
   procedure Test_Exit_Status_Omitted_When_None (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-HELP-019) @relation(REQ-IRJSON-016)
   procedure Test_Examples_Table (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Exit_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Exit status table (FUNC-MKDN-011)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Exit_Test_Case) is
   begin
      Register_Routine
        (T, Test_Exit_Status_Declaration_Order'Access, "Declared (code, meaning) pairs render in declaration order");
      Register_Routine
        (T, Test_Exit_Status_Omitted_When_None'Access, "No exitCodes facet -> no Exit status heading (facts only)");
      Register_Routine (T, Test_Examples_Table'Access, "Examples table: code-spanned command, caption, before Exit");
   end Register_Tests;

   procedure Test_Examples_Table (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
   begin
      Model.Example_Vectors.Append
        (Root.all.Examples,
         Model.Example_Node'
           (Command => To_Unbounded_String ("myapp list | wc -l"), Description => To_Unbounded_String ("Count")));
      Add_Exit (Root, 0, "Success");
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has_Heading (Page, "Examples"), "declared examples -> Examples, got" & NL & Page);
         Assert
           (Has
              (Page,
               "| Example | Description |" & NL & "| --- | --- |" & NL & "| `myapp list \| wc -l` | Count |" & NL),
            "one row, the pipe escaped for the table, got" & NL & Page);
         Assert
           (Contains_Position (Page, "Examples") < Contains_Position (Page, "Exit status"),
            "Examples comes before Exit status");
      end;
   end Test_Examples_Table;

   procedure Test_Exit_Status_Declaration_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
   begin
      Add_Exit (Root, 65, "Target not found");
      Add_Exit (Root, 0, "Install completed");
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
      begin
         Assert (Has_Heading (Page, "Exit status"), "declared exit codes -> Exit status");
         Assert
           (Has (Page, "| Code | Meaning |" & NL & "| --- | --- |" & NL),
            "the Exit status table header matches the GFM shape");
         Assert
           (Contains_Position (Page, "| 65 | Target not found |")
            < Contains_Position (Page, "| 0 | Install completed |"),
            "declaration order is preserved (65 was declared before 0)");
      end;
   end Test_Exit_Status_Declaration_Order;

   procedure Test_Exit_Status_Omitted_When_None (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
   begin
      Assert
        (not Has_Heading (Page, "Exit status"),
         "no exitCodes facet -> section omitted entirely (no invented defaults)");
   end Test_Exit_Status_Omitted_When_None;

   ---------------------------------------------------------------------------
   --  Test case group: See also (FUNC-MKDN-014)
   ---------------------------------------------------------------------------

   type See_Also_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : See_Also_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out See_Also_Test_Case);

   --  @relation(FUNC-MKDN-014)
   procedure Test_See_Also_Parent_Then_Siblings (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-014)
   procedure Test_See_Also_No_Child_Duplication (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : See_Also_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("See also cross-links (FUNC-MKDN-014)");
   end Name;

   overriding
   procedure Register_Tests (T : in out See_Also_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_See_Also_Parent_Then_Siblings'Access,
         "Parent first, then siblings in registration order, as relative links");
      Register_Routine
        (T,
         Test_See_Also_No_Child_Duplication'Access,
         "Children are linked from Commands and never repeated in See also");
   end Register_Tests;

   --  Tree: myapp -> (install -> dry-run, config).
   function Ref_Tree return Model.Document is
      Root    : constant Model.Command_Ptr := New_Cmd ("myapp", "Root application");
      Install : constant Model.Command_Ptr := New_Cmd ("install", "Install a package");
      Dry_Run : constant Model.Command_Ptr := New_Cmd ("dry-run", "Preview the install plan");
      Config  : constant Model.Command_Ptr := New_Cmd ("config", "Edit configuration");
   begin
      Add_Sub (Root, Install);
      Add_Sub (Root, Config);
      Add_Sub (Install, Dry_Run);
      return Doc_Of (Root, Title => "myapp", Version => "0.1.0");
   end Ref_Tree;

   procedure Test_See_Also_Parent_Then_Siblings (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Pages        : constant Renderer.Page_Vectors.Vector := Render_Md_Ok (Ref_Tree);
      Install_Page : constant String := Body_Of (Pages, 2);
      Pos          : constant Natural := Heading_Pos (Install_Page, "See also");
      Slice        : constant String := Install_Page (Pos .. Install_Page'Last);
   begin
      Assert (Pos > 0, "install has a See also section (parent + sibling)");
      Assert (Has (Slice, "- [`myapp`](myapp.md)"), "the parent link comes first");
      Assert (Has (Slice, "- [`myapp config`](myapp-config.md)"), "the sibling link uses the relative .md path");
      Assert (Contains_Position (Slice, "`myapp`") < Contains_Position (Slice, "config"), "parent precedes siblings");
      Assert (not Has (Slice, "dry-run"), "child commands are linked from Commands, never repeated in See also");
   end Test_See_Also_Parent_Then_Siblings;

   procedure Test_See_Also_No_Child_Duplication (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Pages     : constant Renderer.Page_Vectors.Vector := Render_Md_Ok (Ref_Tree);
      Root_Page : constant String := Body_Of (Pages, 1);
   begin
      Assert
        (not Has_Heading (Root_Page, "See also"),
         "the root has no parent/siblings: See also omitted (children live in Commands)");
      Assert (Has_Heading (Root_Page, "Commands"), "the root lists its children in Commands");
   end Test_See_Also_No_Child_Duplication;

   ---------------------------------------------------------------------------
   --  Test case group: Description + topics + omission (FUNC-MKDN-007/013/019)
   ---------------------------------------------------------------------------

   type Content_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Content_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Content_Test_Case);

   --  @relation(FUNC-MKDN-007)
   procedure Test_Description_Prefers_Long (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-007)
   procedure Test_Description_Fallback_Short (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-007)
   procedure Test_Deprecated_Command_Marking (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-013)
   procedure Test_Topic_First_Class_Page (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-017)
   --  @relation(REQ-MKDN-005)
   procedure Test_Non_Ascii_Lossless (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-019)
   procedure Test_Conditional_Omission (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Content_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Description, deprecation, topics, omission (FUNC-MKDN-007/013/019)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Content_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Description_Prefers_Long'Access,
         "longDescription is preferred over description in the Description body");
      Register_Routine
        (T, Test_Description_Fallback_Short'Access, "description is the fallback when longDescription is absent");
      Register_Routine
        (T, Test_Deprecated_Command_Marking'Access, "**Deprecated:** <msg> / **Deprecated.** paragraphs");
      Register_Routine
        (T, Test_Topic_First_Class_Page'Access, "A topic command is a first-class page through the same pipeline");
      Register_Routine
        (T, Test_Non_Ascii_Lossless'Access, "Non-ASCII content is emitted as raw UTF-8 bytes (single golden set)");
      Register_Routine
        (T, Test_Conditional_Omission'Access, "Absent facets omit whole sections; only Usage is unconditional");
   end Register_Tests;

   procedure Test_Description_Prefers_Long (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Child : constant Model.Command_Ptr := New_Cmd ("install", "Short summary");
   begin
      Child.all.Long_Description := To_Unbounded_String ("Long-form body text.");
      Add_Sub (Root, Child);
      declare
         Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 2);
      begin
         Assert (Has_Heading (Page, "Description"), "the Description section is present");
         Assert (Has (Page, "Long-form body text."), "the long description is rendered");
         Assert
           (Contains_Position (Page, "Long-form body text.") > Contains_Position (Page, "## Description"),
            "the long body lives inside the Description section");
      end;
   end Test_Description_Prefers_Long;

   procedure Test_Description_Fallback_Short (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Child : constant Model.Command_Ptr := New_Cmd ("install", "Short summary");
   begin
      Add_Sub (Root, Child);
      declare
         Page       : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 2);
         Desc_Pos   : constant Natural := Heading_Pos (Page, "Description");
         Desc_Slice : constant String := Page (Desc_Pos .. Page'Last);
      begin
         Assert (Desc_Pos > 0, "the Description section is present");
         Assert
           (Has (Desc_Slice, "Short summary"),
            "the short description is the Description body when longDescription is absent");
      end;
   end Test_Description_Fallback_Short;

   procedure Test_Deprecated_Command_Marking (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      declare
         Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
         Child : constant Model.Command_Ptr := New_Cmd ("old", "The old way");
      begin
         Child.all.Deprecated := True;
         Child.all.Deprecation_Message := To_Unbounded_String ("Use new instead");
         Add_Sub (Root, Child);
         declare
            Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 2);
         begin
            Assert
              (Has (Page, "**Deprecated:** Use new instead"), "a deprecated command appends the message paragraph");
         end;
      end;
      declare
         Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
         Child : constant Model.Command_Ptr := New_Cmd ("old", "The old way");
      begin
         Child.all.Deprecated := True;
         Add_Sub (Root, Child);
         declare
            Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 2);
         begin
            Assert (Has (Page, "**Deprecated.**"), "without a message the bare marker is appended");
         end;
      end;
   end Test_Deprecated_Command_Marking;

   procedure Test_Topic_First_Class_Page (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Topic : constant Model.Command_Ptr := New_Cmd ("basics", "Basics topic");
   begin
      Topic.all.Mode_Is_Topic := True;
      Topic.all.Long_Description := To_Unbounded_String ("Topic body.");
      Add_Sub (Root, Topic);
      declare
         Pages : constant Renderer.Page_Vectors.Vector := Render_Md_Ok (Doc_Of (Root, Title => "myapp"));
      begin
         Assert (Renderer.Page_Vectors.Length (Pages) = 2, "topics are first-class pages");
         Assert (Has (Body_Of (Pages, 2), "# `myapp basics`" & NL), "the topic page carries its own qualified H1");
         Assert (Has (Body_Of (Pages, 2), "Topic body."), "the long description is the body");
         Assert (not Has_Heading (Body_Of (Pages, 2), "Options"), "topics declare no options -> no Options section");
         Assert
           (not Has_Heading (Body_Of (Pages, 2), "Arguments"), "topics declare no positionals -> no Arguments section");
         Assert
           (not Has_Heading (Body_Of (Pages, 2), "Commands"), "topics declare no subcommands -> no Commands section");
      end;
   end Test_Topic_First_Class_Page;

   procedure Test_Non_Ascii_Lossless (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "caf" & E_Acute & " " & Grinning);
      Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root, Title => "myapp")), 1);
   begin
      Assert (Has (Page, "caf" & E_Acute), "the BMP scalar is emitted as its raw UTF-8 bytes");
      Assert (Has (Page, Grinning), "the astral scalar is emitted as its raw UTF-8 bytes");
      Assert (not Has (Page, "\[u00e9]"), "the Markdown renderer never emits roff \[uXXXX] escapes (FUNC-MKDN-017)");
      Assert (not Has (Page, "\[u1f600]"), "no roff escape for the astral scalar either");
   end Test_Non_Ascii_Lossless;

   procedure Test_Conditional_Omission (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp");
      Page : constant String := Body_Of (Render_Md_Ok (Doc_Of (Root)), 1);
   begin
      Assert (Has_Heading (Page, "Usage"), "only Usage is unconditional");
      Assert (not Has_Heading (Page, "Description"), "no description -> no Description heading");
      Assert (not Has_Heading (Page, "Options"), "no options -> no Options heading");
      Assert (not Has_Heading (Page, "Options inherited from parent commands"), "no ancestors -> no inherited heading");
      Assert (not Has_Heading (Page, "Arguments"), "no positionals -> no Arguments heading");
      Assert (not Has_Heading (Page, "Commands"), "no children -> no Commands heading");
      Assert (not Has_Heading (Page, "Environment"), "no env facets -> no Environment heading");
      Assert (not Has_Heading (Page, "Examples"), "no examples -> no Examples heading");
      Assert (not Has_Heading (Page, "Exit status"), "no exit codes -> no Exit status heading");
      Assert (not Has_Heading (Page, "See also"), "no refs -> no See also heading");
   end Test_Conditional_Omission;

   ---------------------------------------------------------------------------
   --  Test case group: Behaviour, filenames, catalogue
   ---------------------------------------------------------------------------

   type Behaviour_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Behaviour_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Behaviour_Test_Case);

   --  @relation(FUNC-MKDN-010)
   --  @relation(FUNC-MKDN-014)
   procedure Test_Markdown_Filenames (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-004)
   procedure Test_Hidden_Commands_Excluded (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-004)
   procedure Test_Filename_Collision_Is_Invalid_Dump (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-018)
   procedure Test_Two_Runs_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-002)
   procedure Test_Section_Order_Table_And_Headings (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Behaviour_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Filenames, hidden exclusion, determinism, catalogue");
   end Name;

   overriding
   procedure Register_Tests (T : in out Behaviour_Test_Case) is
   begin
      Register_Routine
        (T, Test_Markdown_Filenames'Access, "Page filenames use the shared builder with the .md extension");
      Register_Routine (T, Test_Hidden_Commands_Excluded'Access, "Hidden commands are excluded from generation");
      Register_Routine
        (T,
         Test_Filename_Collision_Is_Invalid_Dump'Access,
         "Two distinct commands with one derived filename fail (exit-2 class)");
      Register_Routine (T, Test_Two_Runs_Byte_Identical'Access, "Two renders over the same model are byte-identical");
      Register_Routine
        (T,
         Test_Section_Order_Table_And_Headings'Access,
         "Section_Order / Is_Mandatory / Heading_Image pin the section catalogue");
   end Register_Tests;

   procedure Test_Markdown_Filenames (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Child : constant Model.Command_Ptr := New_Cmd ("install", "Install a package");
   begin
      Add_Sub (Root, Child);
      declare
         Pages : constant Renderer.Page_Vectors.Vector := Render_Md_Ok (Doc_Of (Root, Title => "myapp"));
      begin
         Assert (File_Of (Pages, 1) = "myapp.md", "the root page filename is <name>.md");
         Assert
           (File_Of (Pages, 2) = "myapp-install.md", "the child page filename is <root>-<child>.md (shared builder)");
      end;
   end Test_Markdown_Filenames;

   procedure Test_Hidden_Commands_Excluded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root   : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
      Secret : constant Model.Command_Ptr := New_Cmd ("secret", "Hidden command");
   begin
      Secret.all.Hidden := True;
      Add_Sub (Root, Secret);
      Add_Sub (Root, New_Cmd ("open", "Visible command"));
      declare
         Pages : constant Renderer.Page_Vectors.Vector := Render_Md_Ok (Doc_Of (Root, Title => "myapp"));
      begin
         Assert (Renderer.Page_Vectors.Length (Pages) = 2, "hidden commands produce no page (root + open)");
         Assert (not Has (Body_Of (Pages, 1), "secret"), "the hidden command is unlisted anywhere");
      end;
   end Test_Hidden_Commands_Excluded;

   procedure Test_Filename_Collision_Is_Invalid_Dump (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : Model.Document := Doc_Of (Root, Title => "app");
      A    : constant Model.Command_Ptr := New_Cmd ("a", "A");
      B    : constant Model.Command_Ptr := New_Cmd ("b", "B");
      AB   : constant Model.Command_Ptr := New_Cmd ("a-b", "Direct hyphenated child");
   begin
      Add_Sub (A, B);
      Add_Sub (Root, A);
      Add_Sub (Root, AB);
      Render_Md_Must_Fail
        (D,
         Msg =>
           "the chain [app,a,b] and the child [a-b] both derive app-a-b.md:"
           & " a collision is a K_Invalid_Dump failure (exit 2)");
   end Test_Filename_Collision_Is_Invalid_Dump;

   procedure Test_Two_Runs_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      D      : constant Model.Document := Ref_Tree;
      First  : constant Renderer.Page_Vectors.Vector := Render_Md_Ok (D);
      Second : constant Renderer.Page_Vectors.Vector := Render_Md_Ok (D);
   begin
      Assert
        (Renderer.Page_Vectors.Length (First) = Renderer.Page_Vectors.Length (Second), "same model -> same page count");
      for I in 1 .. Natural (Renderer.Page_Vectors.Length (First)) loop
         Assert (File_Of (First, I) = File_Of (Second, I), "deterministic filenames across runs");
         Assert (Body_Of (First, I) = Body_Of (Second, I), "deterministic page bytes across runs (FUNC-MKDN-018)");
      end loop;
   end Test_Two_Runs_Byte_Identical;

   procedure Test_Section_Order_Table_And_Headings (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert
        (Markdown_Renderer.Section_Order (Markdown_Renderer.H_Usage) = 1
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_See_Also) = 20,
         "the table pins Usage=1 .. See also=20 in the documented assembly order");
      Assert
        (Markdown_Renderer.Section_Order (Markdown_Renderer.H_Options) = 3
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_Options_Inherited) = 4
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_Arguments) = 5
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_Constraints) = 6
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_Commands) = 7
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_Shortcuts) = 8
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_Environment) = 9
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_Files) = 10
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_Examples) = 11
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_Exit_Status) = 12
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_Standards) = 13
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_History) = 14
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_Notes) = 15
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_Bugs) = 16
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_Custom_Sections) = 17
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_Metadata) = 18
         and then Markdown_Renderer.Section_Order (Markdown_Renderer.H_License) = 19,
         "the optional band keeps the fixed section 4.3 order (REQ-MKDN-011, REQ-MKDN-013 order)");
      Assert (Markdown_Renderer.Is_Mandatory (Markdown_Renderer.H_Usage), "Usage is the single unconditional section");
      Assert
        (not Markdown_Renderer.Is_Mandatory (Markdown_Renderer.H_Options)
         and then not Markdown_Renderer.Is_Mandatory (Markdown_Renderer.H_See_Also),
         "every other section is conditional (FUNC-MKDN-019)");
      Assert
        (Markdown_Renderer.Heading_Image (Markdown_Renderer.H_Usage) = "Usage", "heading vocabulary originates here");
      Assert
        (Markdown_Renderer.Heading_Image (Markdown_Renderer.H_Options_Inherited)
         = "Options inherited from parent commands",
         "heading vocabulary: the inherited-options heading");
      Assert
        (Markdown_Renderer.Heading_Image (Markdown_Renderer.H_Exit_Status) = "Exit status",
         "heading vocabulary: Exit status");
   end Test_Section_Order_Table_And_Headings;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Header_Test_Case);
      Result.Add_Test (new Usage_Test_Case);
      Result.Add_Test (new Options_Test_Case);
      Result.Add_Test (new Inherited_Test_Case);
      Result.Add_Test (new Arguments_Test_Case);
      Result.Add_Test (new Commands_Test_Case);
      Result.Add_Test (new Environment_Test_Case);
      Result.Add_Test (new Exit_Test_Case);
      Result.Add_Test (new See_Also_Test_Case);
      Result.Add_Test (new Content_Test_Case);
      Result.Add_Test (new Behaviour_Test_Case);
      return Result;
   end Suite;

end Aclida_Docgen_Markdown_Renderer_Tests;
