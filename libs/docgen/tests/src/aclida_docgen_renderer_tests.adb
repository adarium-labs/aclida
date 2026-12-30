-------------------------------------------------------------------------------
--  Aclida_Docgen_Renderer_Tests - Unit Tests for Aclida_Docgen.Renderer
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Model-building helpers build valid trees; every render pins Resolved_Date
--  to "2026-09-24" so byte expectations are stable (a different date is a
--  DIFFERENT metadata input, which legitimately changes the .TH field only).

with Ada.Containers;
with Ada.Strings.Unbounded;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Man_Renderer;
with Aclida_Docgen.Model;
with Aclida_Docgen.Options;
with Aclida_Docgen.Renderer;

package body Aclida_Docgen_Renderer_Tests is

   use AUnit.Test_Cases.Registration;
   use Ada.Strings.Unbounded;
   use Aclida_Docgen.Model;
   use Aclida_Docgen.Options;
   use Aclida_Docgen.Renderer;
   use Aclida_Docgen.Man_Renderer;
   use type Aclida_Docgen.Errors.Error_Kind;
   use type Ada.Containers.Count_Type;

   --  Local aliases for the child units referenced with dotted prefixes
   --  below.  A bare `with Aclida_Docgen.Model;` exposes only the compound
   --  name, so the simple name `Model` is not directly visible on its own;
   --  the renames make the `Model.` / `Renderer.` prefix style legal.
   package Model renames Aclida_Docgen.Model;
   package Renderer renames Aclida_Docgen.Renderer;
   package Man_Renderer renames Aclida_Docgen.Man_Renderer;

   NL : constant Character := ASCII.LF;

   Pinned_Date : constant String := "2026-09-24";

   ---------------------------------------------------------------------------
   --  Page-text helpers (roff comment escape + quoted fields)
   ---------------------------------------------------------------------------

   --  The roff comment escape: three characters "." + backslash + quote.
   --  The tech spec (section 4.5/section-order block + the section 4.6
   --  sample) pins the banner line as ".\" Generated from ...", matching
   --  the workbench man.ts goldens; Phase 6 adjudication corrected the
   --  Phase 4 draft's single-quote-char pin.
   Roff_Comment_Lead : constant String := "." & '\' & '"';

   --  Quote-wraps S for the .TH quoted-field shape.
   function Qt (S : String) return String
   is ('"' & S & '"');

   ---------------------------------------------------------------------------
   --  Model-building helpers (test-side; tech spec section 10.2 group 2)
   ---------------------------------------------------------------------------

   --  New command node with the documented defaults.
   function New_Cmd (Name : String; Description : String := "") return Model.Command_Ptr is
      C : constant Model.Command_Ptr := new Model.Command_Node'(others => <>);
   begin
      C.all.Name := To_Unbounded_String (Name);
      C.all.Description := To_Unbounded_String (Description);
      return C;
   end New_Cmd;

   --  Minimal option node (long name + optional short alias/description).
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

   --  Adds one declared exit code (dump exitCodes[], declaration order).
   procedure Add_Exit (C : Model.Command_Ptr; Code : Natural; Description : String) is
   begin
      Model.Exit_Code_Vectors.Append (C.all.Exit_Codes, Model.Exit_Code_Node'(Code, To_Unbounded_String (Description)));
   end Add_Exit;

   --  Document with optional info.title / info.version facets.
   function Doc_Of (Root : Model.Command_Ptr; Title : String := ""; Version : String := "") return Model.Document is
      D : Model.Document := (Root => Root, others => <>);
   begin
      if Title /= "" then
         D.Title := To_Unbounded_String (Title);
      end if;
      if Version /= "" then
         D.Version := To_Unbounded_String (Version);
      end if;
      return D;
   end Doc_Of;

   --  Validated tool options with the pinned date (renderer-local twin of
   --  the Options.Parse defaults).
   function Base_Options
     (Section : Aclida_Docgen.Options.Section_Number := 1; Separator : String := "-")
      return Aclida_Docgen.Options.Tool_Options
   is
      O : Aclida_Docgen.Options.Tool_Options := (others => <>);
   begin
      O.Output_Directory := To_Unbounded_String ("man/");
      O.Section := Section;
      O.Separator := To_Unbounded_String (Separator);
      O.Resolved_Date := To_Unbounded_String (Pinned_Date);
      return O;
   end Base_Options;

   --  Renders and asserts success (returns the page vector).
   function Render_Ok
     (D : Model.Document; O : Aclida_Docgen.Options.Tool_Options := Base_Options) return Renderer.Page_Vectors.Vector
   is
      R : constant Renderer.Render_Results.Result := Man_Renderer.Render_Man_Tree (D, O);
   begin
      Assert
        (Renderer.Render_Results.Is_Success (R),
         "Render_Man_Tree must succeed; error was: "
         & (if Renderer.Render_Results.Is_Success (R)
            then ""
            else Aclida_Docgen.Errors.Message_Image (Renderer.Render_Results.Get_Error (R))));
      return Renderer.Render_Results.Get_Value (R);
   end Render_Ok;

   --  Renders and asserts a K_Invalid_Dump failure.
   procedure Render_Must_Fail (D : Model.Document; O : Aclida_Docgen.Options.Tool_Options := Base_Options; Msg : String)
   is
      R : constant Renderer.Render_Results.Result := Man_Renderer.Render_Man_Tree (D, O);
   begin
      Assert (not Renderer.Render_Results.Is_Success (R), Msg);
      Assert
        (Renderer.Render_Results.Get_Error (R).Kind = Aclida_Docgen.Errors.K_Invalid_Dump,
         Msg & " (renderer failures carry Kind K_Invalid_Dump / exit 2)");
   end Render_Must_Fail;

   --  Body text of page I.
   function Body_Of (Pages : Renderer.Page_Vectors.Vector; I : Positive) return String is
   begin
      return To_String (Renderer.Page_Vectors.Element (Pages, I).Body_Text);
   end Body_Of;

   --  Filename of page I.
   function File_Of (Pages : Renderer.Page_Vectors.Vector; I : Positive) return String is
   begin
      return To_String (Renderer.Page_Vectors.Element (Pages, I).Filename);
   end File_Of;

   ---------------------------------------------------------------------------
   --  Page-inspection helpers
   ---------------------------------------------------------------------------

   --  Character position of the first occurrence of Fragment, or 0.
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

   --  True when Fragment occurs in Text.
   function Has (Text : String; Fragment : String) return Boolean
   is (Contains_Position (Text, Fragment) > 0);

   --  Character position of the first ".SH <Heading>" line, or 0.
   function Section_Pos (Text : String; Heading : String) return Natural is
      Pattern : constant String := ".SH " & Heading;
   begin
      if Text'Length < Pattern'Length then
         return 0;
      end if;
      for I in Text'First .. Text'Last - Pattern'Length + 1 loop
         if Text (I .. I + Pattern'Length - 1) = Pattern and then (I = Text'First or else Text (I - 1) = ASCII.LF) then
            return I;
         end if;
      end loop;
      return 0;
   end Section_Pos;

   --  True when the page carries the ".SH <Heading>" section.
   function Has_Section (Text : String; Heading : String) return Boolean
   is (Section_Pos (Text, Heading) > 0);

   --  First NL-terminated line starting at Position, or "" past the end.
   function Line_At (Text : String; Position : Positive) return String is
   begin
      for I in Position .. Text'Last loop
         if Text (I) = ASCII.LF then
            return Text (Position .. I - 1);
         end if;
      end loop;
      return Text (Position .. Text'Last);
   end Line_At;

   --  The first line of Text that starts with Prefix, or "" when none.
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

   --  Number of (possibly overlapping) occurrences of Fragment in Text.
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

   ---------------------------------------------------------------------------
   --  Test case group: Minimal root-only page (byte-exact pins)
   ---------------------------------------------------------------------------

   type Minimal_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Minimal_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Minimal_Test_Case);

   --  @relation(FUNC-MAN-004)
   --  @relation(FUNC-MAN-012)
   --  @relation(FUNC-MAN-015)
   --  @relation(REQ-MAN-004)
   procedure Test_Minimal_Root_Page_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-005)
   procedure Test_Name_Falls_Back_To_Info_Title (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-005)
   procedure Test_Empty_Name_Line_Is_Invalid_Dump (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Minimal_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Minimal root-only page (byte-exact section 4.5/4.3 pins)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Minimal_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Minimal_Root_Page_Bytes'Access,
         "Root page bytes: banner, .TH defaults, NAME, bare SYNOPSIS, no extras");
      Register_Routine
        (T,
         Test_Name_Falls_Back_To_Info_Title'Access,
         "NAME text falls back to info.title when the description is unset");
      Register_Routine
        (T,
         Test_Empty_Name_Line_Is_Invalid_Dump'Access,
         "A NAME line that would come out empty is a K_Invalid_Dump failure");
   end Register_Tests;

   procedure Test_Minimal_Root_Page_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Page_Text : constant String :=
        Body_Of (Render_Ok (Doc_Of (New_Cmd ("myapp", "Test application"), Title => "app", Version => "0.1.0")), 1);
      Expected  : constant String :=
        Roff_Comment_Lead
        & " Generated from the Command IR JSON dump by aclida-doc; do not edit."
        & NL
        & ".TH MYAPP 1 "
        & Qt (Pinned_Date)
        & " "
        & Qt ("app 0.1.0")
        & " "
        & Qt ("app")
        & NL
        & ".SH NAME"
        & NL
        & "myapp \- Test application"
        & NL
        & ".SH SYNOPSIS"
        & NL
        & "myapp"
        & NL
        & ".SH DESCRIPTION"
        & NL
        & "Test application"
        & NL;
   begin
      Assert
        (Page_Text = Expected, "root-only page is exactly banner + .TH(defaults) + NAME + bare SYNOPSIS + DESCRIPTION");
      Assert (not Has_Section (Page_Text, "OPTIONS"), "no facets -> no optional sections (no empty heads)");
      Assert (not Has_Section (Page_Text, "SEE ALSO"), "no refs -> no SEE ALSO on the root");
      Assert
        (Page_Text (Page_Text'Last) = ASCII.LF and then Page_Text (Page_Text'Last - 1) /= ASCII.LF,
         "the page body ends with exactly one LF");
   end Test_Minimal_Root_Page_Bytes;

   procedure Test_Name_Falls_Back_To_Info_Title (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Page_Text : constant String := Body_Of (Render_Ok (Doc_Of (New_Cmd ("myapp"), Title => "Fallback App")), 1);
   begin
      Assert
        (Has (Page_Text, "myapp \- Fallback App" & NL),
         "NAME text falls back to info.title (never an empty NAME line)");
   end Test_Name_Falls_Back_To_Info_Title;

   procedure Test_Empty_Name_Line_Is_Invalid_Dump (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
   begin
      Render_Must_Fail
        (Doc_Of (New_Cmd ("myapp")), Msg => "no description and no info.title: the NAME line would be empty");
   end Test_Empty_Name_Line_Is_Invalid_Dump;

   ---------------------------------------------------------------------------
   --  Test case group: Section order and layout
   ---------------------------------------------------------------------------

   type Order_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Order_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Order_Test_Case);

   --  @relation(FUNC-MAN-008)
   procedure Test_Mandatory_Sections_Lead_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-023)
   --  @relation(FUNC-MAN-024)
   procedure Test_Section_Order_Table_And_Headings (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Order_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Fixed section order (FUNC-MAN-008/023) and heading images");
   end Name;

   overriding
   procedure Register_Tests (T : in out Order_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Mandatory_Sections_Lead_In_Order'Access,
         "NAME < SYNOPSIS < DESCRIPTION < OPTIONS < ENVIRONMENT < EXIT STATUS");
      Register_Routine
        (T,
         Test_Section_Order_Table_And_Headings'Access,
         "Section_Order is the documented 16-position table; Is_Mandatory the four");
   end Register_Tests;

   procedure Test_Mandatory_Sections_Lead_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("myapp", "Root");
   begin
      declare
         O : Model.Option_Node := Opt ("--flag", "-f", "A flag");
      begin
         --  Optional-band content: an env-backed option gives the page a
         --  real ENVIRONMENT section and a declared exit code gives a real
         --  EXIT STATUS section, so the band-order comparisons below check
         --  actual positions (Phase 6 adjudication: the original draft
         --  compared against an absent ENVIRONMENT, whose Section_Pos
         --  sentinel is 0; Phase 4 bug, phases unchanged).
         O.Has_Env := True;
         O.Env_Name := To_Unbounded_String ("MYAPP_FLAG");
         Add_Opt (Root, O);
      end;
      Add_Exit (Root, 0, "Ok");
      D_Ecl :
      declare
         D : Model.Document := Doc_Of (Root, Title => "app");
      begin
         D.Authors.Append (To_Unbounded_String ("Ada Lovelace"));
         declare
            Page_Text : constant String := Body_Of (Render_Ok (D), 1);
         begin
            Assert (Section_Pos (Page_Text, "NAME") < Section_Pos (Page_Text, "SYNOPSIS"), "NAME precedes SYNOPSIS");
            Assert
              (Section_Pos (Page_Text, "SYNOPSIS") < Section_Pos (Page_Text, "DESCRIPTION"),
               "SYNOPSIS precedes DESCRIPTION");
            Assert
              (Section_Pos (Page_Text, "DESCRIPTION") < Section_Pos (Page_Text, "OPTIONS"),
               "DESCRIPTION precedes OPTIONS");
            Assert
              (Section_Pos (Page_Text, "OPTIONS") < Section_Pos (Page_Text, "ENVIRONMENT"),
               "OPTIONS precede the optional band");
            Assert
              (Section_Pos (Page_Text, "ENVIRONMENT") < Section_Pos (Page_Text, "EXIT STATUS"),
               "optional band order: ENVIRONMENT < EXIT STATUS");
            Assert (not Has_Section (Page_Text, "SEE ALSO"), "SEE ALSO absent when the combined set is empty");
            Assert
              (Has (Page_Text (Section_Pos (Page_Text, "AUTHORS") .. Page_Text'Last), "Ada Lovelace"),
               "AUTHORS facet content rendered on the root page");
         end;
      end D_Ecl;
   end Test_Mandatory_Sections_Lead_In_Order;

   procedure Test_Section_Order_Table_And_Headings (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
   begin
      pragma
        Compile_Time_Error
          (not (Section_Order (H_Name) = 1 and then Section_Order (H_See_Also) = 22),
           "the table pins NAME=1 .. SEE ALSO=22 in the documented assembly order");
      pragma
        Compile_Time_Error
          (not (Section_Order (H_Options_Inherited) = 5
                and then Section_Order (H_Arguments) = 6
                and then Section_Order (H_Constraints) = 7
                and then Section_Order (H_Subcommands) = 8
                and then Section_Order (H_Shortcuts) = 9
                and then Section_Order (H_Environment) = 10
                and then Section_Order (H_Files) = 11
                and then Section_Order (H_Examples) = 12
                and then Section_Order (H_Exit_Status) = 13
                and then Section_Order (H_Standards) = 14
                and then Section_Order (H_History) = 15
                and then Section_Order (H_Notes) = 16
                and then Section_Order (H_Bugs) = 17
                and then Section_Order (H_Custom_Sections) = 18
                and then Section_Order (H_Metadata) = 19
                and then Section_Order (H_Authors) = 20
                and then Section_Order (H_Copyright) = 21),
           "the optional band keeps the man-pages(7) canonical listing (REQ-MAN-015, REQ-MAN-017 order)");
      for Kind in Heading_Kind loop
         if Kind /= Heading_Kind'First then
            Assert
              (Section_Order (Kind) = Section_Order (Heading_Kind'Pred (Kind)) + 1,
               "declaration order is the assembly order");
         end if;
      end loop;
      Assert
        (Is_Mandatory (H_Name)
         and Is_Mandatory (H_Synopsis)
         and Is_Mandatory (H_Description)
         and Is_Mandatory (H_Options),
         "the four mandatory sections cannot be suppressed or reordered (FUNC-MAN-023)");
      Assert (not Is_Mandatory (H_Authors) and not Is_Mandatory (H_See_Also), "optional sections are suppressible");
      Assert (Heading_Image (H_Name) = "NAME", "heading vocabulary originates here (FUNC-MAN-024)");
      Assert
        (Heading_Image (H_Options_Inherited) = "OPTIONS INHERITED FROM PARENT COMMANDS",
         "heading vocabulary: the inherited-options heading");
      Assert (Heading_Image (H_Exit_Status) = "EXIT STATUS", "heading vocabulary: EXIT STATUS");
   end Test_Section_Order_Table_And_Headings;

   ---------------------------------------------------------------------------
   --  Test case group: SUBCOMMANDS vs SEE ALSO (gate layout, FUNC-MAN-010/019)
   ---------------------------------------------------------------------------

   type Refs_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Refs_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Refs_Test_Case);

   --  @relation(FUNC-MAN-010)
   procedure Test_Subcommands_Dedicated_Section (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-019)
   --  @relation(REQ-MAN-008)
   procedure Test_See_Also_Parent_Siblings_Sorted (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Refs_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("SUBCOMMANDS vs SEE ALSO (gate layout, no duplication)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Refs_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Subcommands_Dedicated_Section'Access,
         "Per-child .BR refs in registration order inside .SH SUBCOMMANDS");
      Register_Routine
        (T,
         Test_See_Also_Parent_Siblings_Sorted'Access,
         "SEE ALSO = parent + siblings, sorted, comma-joined, NO child refs");
   end Register_Tests;

   --  Shared tree: myapp -> (install -> dry-run, config).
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

   procedure Test_Subcommands_Dedicated_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Pages        : constant Renderer.Page_Vectors.Vector := Render_Ok (Ref_Tree);
      Root_Page    : constant String := Body_Of (Pages, 1);
      Install_Page : constant String := Body_Of (Pages, 2);
   begin
      Assert (Has_Section (Root_Page, "SUBCOMMANDS"), "the root carries .SH SUBCOMMANDS");
      Assert
        (Has (Root_Page, ".BR myapp\-install (1)"),
         "child refs appear in SUBCOMMANDS with the qualified, escaped page name (section 4.8)");
      Assert
        (Contains_Position (Root_Page, "Install a package") < Contains_Position (Root_Page, "Edit configuration"),
         "registration order: install listed before config");
      Assert (not Has_Section (Root_Page, "SEE ALSO"), "root page has no parent/sibling/extras: SEE ALSO omitted");
      Assert (Has_Section (Install_Page, "SUBCOMMANDS"), "install carries its own .SH SUBCOMMANDS for dry-run");
      Assert
        (Has (Install_Page, ".BR myapp\-install\-dry\-run (1)"),
         "the install page references dry-run with the deeper chain");
   end Test_Subcommands_Dedicated_Section;

   procedure Test_See_Also_Parent_Siblings_Sorted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Pages        : constant Renderer.Page_Vectors.Vector := Render_Ok (Ref_Tree);
      Install_Page : constant String := Body_Of (Pages, 2);
      Config_Page  : constant String := Body_Of (Pages, 3);
      Dry_Run_Page : constant String := Body_Of (Pages, 4);
   begin
      Assert (Has_Section (Install_Page, "SEE ALSO"), "install has SEE ALSO (parent + sibling)");
      declare
         See_Also_Slice : constant String :=
           Install_Page (Contains_Position (Install_Page, ".SH SEE ALSO") .. Install_Page'Last);
      begin
         Assert
           (First_Line_With (See_Also_Slice, ".BR ") = ".BR myapp (1), myapp\-config (1)",
            "the joined .BR line is alphabetically sorted and comma-separated");
         Assert
           (not Has (See_Also_Slice, "dry-run"), "CHILD refs never appear in SEE ALSO (dedup rule with SUBCOMMANDS)");
      end;
      Assert (Has (Config_Page, "install (1)"), "config's SEE ALSO references its sibling install");
      Assert (Has (Config_Page, ".BR myapp (1)"), "config's SEE ALSO references its parent");
      Assert
        (Has (Dry_Run_Page, "myapp\-install (1)"), "dry-run's SEE ALSO references its parent install (escaped token)");
   end Test_See_Also_Parent_Siblings_Sorted;

   ---------------------------------------------------------------------------
   --  Test case group: SYNOPSIS conventions (FUNC-MAN-006)
   ---------------------------------------------------------------------------

   type Synopsis_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Synopsis_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Synopsis_Test_Case);

   --  @relation(FUNC-MAN-006)
   procedure Test_Synopsis_Placeholders (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-006)
   procedure Test_Direct_Mode_Suppresses_Options_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-006)
   --  @relation(FUNC-MAN-008)
   procedure Test_Option_Value_Placeholders (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Synopsis_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("SYNOPSIS conventions (FUNC-MAN-006)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Synopsis_Test_Case) is
   begin
      Register_Routine
        (T, Test_Synopsis_Placeholders'Access, "[COMMAND]/[OPTIONS] placeholders + positional brackets/ellipsis");
      Register_Routine
        (T,
         Test_Direct_Mode_Suppresses_Options_Placeholder'Access,
         "parsingMode = direct suppresses [OPTIONS] in the SYNOPSIS");
      Register_Routine
        (T, Test_Option_Value_Placeholders'Access, "Value holders render \\fIVALUE\\fR; variadic adds the ellipsis");
   end Register_Tests;

   procedure Test_Synopsis_Placeholders (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
   begin
      declare
         Root_Flagged : constant Model.Command_Ptr := New_Cmd ("app", "Root");
         D            : constant Model.Document := Doc_Of (Root_Flagged, Title => "app");
      begin
         Add_Opt (Root_Flagged, Opt ("--all", "", "Do everything"));
         declare
            Page_Flagged : constant String := Body_Of (Render_Ok (D), 1);
         begin
            Assert
              (Has (Page_Flagged, ".SH SYNOPSIS" & NL & "app [\fIOPTIONS\fR]" & NL),
               "[OPTIONS] appended when the page has visible options and is not direct");
         end;
      end;
      declare
         Root_Tree : constant Model.Command_Ptr := New_Cmd ("app", "Root");
         D         : constant Model.Document := Doc_Of (Root_Tree, Title => "app");
      begin
         Add_Sub (Root_Tree, New_Cmd ("serve", "Serve"));
         declare
            Page_Tree : constant String := Body_Of (Render_Ok (D), 1);
         begin
            Assert
              (Has (Page_Tree, ".SH SYNOPSIS" & NL & "app [\fICOMMAND\fR]" & NL),
               "[COMMAND] appended when non-hidden subcommands exist");
         end;
      end;
      declare
         Root_Args : constant Model.Command_Ptr := New_Cmd ("app", "Root");
         Target    : Model.Argument_Node := (others => <>);
         Paths     : Model.Argument_Node := (others => <>);
      begin
         Target.Name := To_Unbounded_String ("target");
         Target.Required := True;
         Target.Arity_Min := 1;
         Target.Arity_Max := 1;
         Model.Argument_Vectors.Append (Root_Args.all.Arguments, Target);
         Paths.Name := To_Unbounded_String ("paths");
         Paths.Arity_Min := 0;
         Paths.Arity_Max := 8;
         Model.Argument_Vectors.Append (Root_Args.all.Arguments, Paths);
         declare
            Page_Args : constant String := Body_Of (Render_Ok (Doc_Of (Root_Args, Title => "app")), 1);
         begin
            Assert
              (Has (Page_Args, "\fITARGET\fR [\fIPATHS\fR]..."),
               "required positional unbracketed; optional bracketed; variadic ... outside");
            Assert (Has_Section (Page_Args, "ARGUMENTS"), "declared positionals produce the ARGUMENTS section");
         end;
      end;
   end Test_Synopsis_Placeholders;

   procedure Test_Direct_Mode_Suppresses_Options_Placeholder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : constant Model.Document := Doc_Of (Root, Title => "app");
   begin
      Root.all.Mode_Is_Direct := True;
      Add_Opt (Root, Opt ("--flag", "", "Flag"));
      Assert
        (Has (Body_Of (Render_Ok (D), 1), ".SH SYNOPSIS" & NL & "app" & NL),
         "direct-mode pages keep their options out of the SYNOPSIS (no [OPTIONS])");
   end Test_Direct_Mode_Suppresses_Options_Placeholder;

   procedure Test_Option_Value_Placeholders (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root     : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D        : constant Model.Document := Doc_Of (Root, Title => "app");
      Single   : Model.Option_Node := Opt ("--take", "-t", "Take a value");
      Variadic : Model.Option_Node := Opt ("--files", "-F", "Take many values");
   begin
      Single.Has_Value := True;
      Single.Value_Max := 1;
      Variadic.Has_Value := True;
      Variadic.Value_Max := 2;
      Add_Opt (Root, Single);
      Add_Opt (Root, Variadic);
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert
           (Has (Page_Text, "\fB\-t, \-\-take\fR \fI<VALUE>\fR" & NL),
            "a single-value holder renders \\fIVALUE\\fR without the ellipsis");
         Assert
           (Has (Page_Text, "\fB\-F, \-\-files\fR \fI<VALUE>\fR..." & NL),
            "a variadic holder (Value_Max > 1) renders \\fIVALUE\\fR...");
      end;
   end Test_Option_Value_Placeholders;

   ---------------------------------------------------------------------------
   --  Test case group: OPTIONS rendering (FUNC-MAN-008, section 4.3)
   ---------------------------------------------------------------------------

   type Options_Render_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Options_Render_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Options_Render_Test_Case);

   --  @relation(FUNC-MAN-008)
   --  @relation(REQ-MAN-009)
   procedure Test_Annotation_Fixed_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-008)
   procedure Test_Deprecated_Marking (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-008)
   procedure Test_Deprecated_Command_Marking (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-008)
   procedure Test_Default_Value_Display (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-008)
   procedure Test_Category_Grouping_First_Encounter (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-008)
   procedure Test_Hidden_Options_Filtered (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-009)
   procedure Test_Repeatable_Option_Entry (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-009)
   procedure Test_Repeatable_Required_Option_Entry (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-009)
   procedure Test_Repeatable_Flag_Entry (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-017) @relation(REQ-IRJSON-016)
   procedure Test_Examples_Section (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-009)
   procedure Test_Last_Wins_And_Variadic_Occurrence_Rendering (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-010)
   procedure Test_Default_Hint_Renders_As_Default (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-010)
   procedure Test_Optional_Value_Head (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-010)
   procedure Test_Delimiter_Annotation_Position (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-010)
   procedure Test_Value_Surface_Absent_Renders_As_Before (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Options_Render_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("OPTIONS rendering: heads, annotations, categories (FUNC-MAN-008)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Options_Render_Test_Case) is
   begin
      Register_Routine
        (T, Test_Annotation_Fixed_Order'Access, "Required/default/env/sensitive/deprecated in the pinned order");
      Register_Routine (T, Test_Deprecated_Marking'Access, "Deprecated: <message> as its own paragraph");
      Register_Routine
        (T, Test_Deprecated_Command_Marking'Access, "A deprecated command appends [deprecated] or the message line");
      Register_Routine (T, Test_Default_Value_Display'Access, "[default: <x>] annotation from x-aclida-default");
      Register_Routine
        (T,
         Test_Category_Grouping_First_Encounter'Access,
         "First-encounter .SS groups; the default group stays unheaded");
      Register_Routine (T, Test_Hidden_Options_Filtered'Access, "Hidden options are excluded from OPTIONS");
      Register_Routine
        (T, Test_Repeatable_Option_Entry'Access, "A repeatable option renders <X>... and (optional, repeatable)");
      Register_Routine
        (T,
         Test_Repeatable_Required_Option_Entry'Access,
         "A required repeatable option renders (repeatable) without optional");
      Register_Routine
        (T, Test_Repeatable_Flag_Entry'Access, "A repeatable flag renders the note only (no placeholder)");
      Register_Routine (T, Test_Examples_Section'Access, "EXAMPLES: bold command line, then its caption");
      Register_Routine
        (T,
         Test_Last_Wins_And_Variadic_Occurrence_Rendering'Access,
         "Last-wins/Single carry no indicator; variadic keeps multiple values");
      Register_Routine
        (T,
         Test_Default_Hint_Renders_As_Default'Access,
         "x-aclida-default-hint renders [default: <hint>] where a default would (REQ-MAN-010 AC-1)");
      Register_Routine
        (T,
         Test_Optional_Value_Head'Access,
         "An optional value renders [=\fI<META>\fR] glued to the name, ... inside (REQ-MAN-010 AC-2)");
      Register_Routine
        (T,
         Test_Delimiter_Annotation_Position'Access,
         "(values separated by ...) right after the arity token, before the default (AC-3)");
      Register_Routine
        (T,
         Test_Value_Surface_Absent_Renders_As_Before'Access,
         "Without the value surface facets an entry renders as before (REQ-MAN-010 AC-4)");
   end Register_Tests;

   procedure Test_Annotation_Fixed_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : constant Model.Document := Doc_Of (Root, Title => "app");
      O    : Model.Option_Node := Opt ("--token", "-t", "Use the token");
   begin
      O.Required := True;
      O.Has_Value := True;
      O.Value_Max := 1;
      O.Default_Value := To_Unbounded_String ("stable");
      O.Has_Env := True;
      O.Env_Name := To_Unbounded_String ("DEMO_TOKEN");
      O.Sensitive := True;
      O.Deprecated := True;
      Add_Opt (Root, O);
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert
           (Has (Page_Text, "Use the token [default: stable] [env: DEMO_TOKEN, sensitive]" & " (deprecated)"),
            "one bracketed annotation line in the fixed order: required, default, env, sensitive," & " deprecated");
      end;
   end Test_Annotation_Fixed_Order;

   procedure Test_Deprecated_Marking (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : constant Model.Document := Doc_Of (Root, Title => "app");
      O    : Model.Option_Node := Opt ("--old", "", "The old way");
   begin
      O.Deprecated := True;
      O.Deprecation_Message := To_Unbounded_String ("Use --new instead");
      Add_Opt (Root, O);
      Assert
        (Has (Body_Of (Render_Ok (D), 1), "(DEPRECATED: Use \-\-new instead) The old way"),
         "an option deprecation message becomes its own Deprecated: paragraph");
   end Test_Deprecated_Marking;

   procedure Test_Deprecated_Command_Marking (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
   begin
      declare
         Root    : constant Model.Command_Ptr := New_Cmd ("app", "Root");
         Old_Cmd : constant Model.Command_Ptr := New_Cmd ("old", "The old way");
         D       : constant Model.Document := Doc_Of (Root, Title => "app");
      begin
         Old_Cmd.all.Deprecated := True;
         Old_Cmd.all.Deprecation_Message := To_Unbounded_String ("Use new instead");
         Add_Sub (Root, Old_Cmd);
         Assert
           (Has (Body_Of (Render_Ok (D), 2), "Deprecated: Use new instead"),
            "a deprecated command's message marks the DESCRIPTION");
      end;
      declare
         Root    : constant Model.Command_Ptr := New_Cmd ("app", "Root");
         Old_Cmd : constant Model.Command_Ptr := New_Cmd ("old", "The old way");
         D       : constant Model.Document := Doc_Of (Root, Title => "app");
      begin
         Old_Cmd.all.Deprecated := True;
         Add_Sub (Root, Old_Cmd);
         Assert
           (Has (Body_Of (Render_Ok (D), 2), "[deprecated]"),
            "without a message the bare [deprecated] marker is appended");
      end;
   end Test_Deprecated_Command_Marking;

   procedure Test_Default_Value_Display (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : constant Model.Document := Doc_Of (Root, Title => "app");
      O    : Model.Option_Node := Opt ("--level", "", "Verbosity");
   begin
      O.Default_Value := To_Unbounded_String ("info");
      Add_Opt (Root, O);
      Assert
        (Has (Body_Of (Render_Ok (D), 1), "[default: info]"),
         "x-aclida-default becomes the [default: <x>] annotation (verbatim)");
   end Test_Default_Value_Display;

   procedure Test_Category_Grouping_First_Encounter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root        : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D           : constant Model.Document := Doc_Of (Root, Title => "app");
      Categorized : Model.Option_Node := Opt ("--special", "", "Special option");
      Second_Cat  : Model.Option_Node := Opt ("--special2", "", "Another special");
   begin
      Categorized.Category_Name := To_Unbounded_String ("Output options");
      Second_Cat.Category_Name := To_Unbounded_String ("Output options");
      Add_Opt (Root, Opt ("--plain", "", "Plain option"));
      Add_Opt (Root, Categorized);
      Add_Opt (Root, Second_Cat);
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert (not Has (Page_Text, ".SS ""Other options"""), "the uncategorised default group gets NO .SS head");
         Assert (Has (Page_Text, ".SS ""Output options"""), "first-encounter categories get one .SS group head");
         Assert
           (Contains_Position (Page_Text, "\fB\-\-[no-]plain\fR")
            < Contains_Position (Page_Text, ".SS ""Output options"""),
            "the unheaded default group comes first (dump order)");
         Assert
           (Contains_Position (Page_Text, ".SS ""Output options""")
            < Contains_Position (Page_Text, "\fB\-\-[no-]special\fR"),
            "the .SS head precedes its group's entries");
      end;
   end Test_Category_Grouping_First_Encounter;

   procedure Test_Hidden_Options_Filtered (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root       : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D          : constant Model.Document := Doc_Of (Root, Title => "app");
      Hidden_Opt : Model.Option_Node := Opt ("--secret", "", "Internal");
   begin
      Hidden_Opt.Hidden := True;
      Add_Opt (Root, Hidden_Opt);
      Add_Opt (Root, Opt ("--visible", "", "Public"));
      Assert (not Has (Body_Of (Render_Ok (D), 1), "--secret"), "hidden options never reach OPTIONS");
   end Test_Hidden_Options_Filtered;

   --  Single-valued option carrying the holder placeholder TAG.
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

   procedure Test_Repeatable_Option_Entry (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : constant Model.Document := Doc_Of (Root, Title => "app");
      O    : Model.Option_Node := Value_Opt ("--tag", "-g", "Additional tag");
   begin
      O.Occurrences := Model.Policy_Repeatable;
      Add_Opt (Root, O);
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert
           (Has (Page_Text, "\fB\-g, \-\-tag\fR \fI<TAG>\fR..." & NL),
            "a repeatable option's placeholder carries the ASCII ... suffix (AC-1)");
         Assert
           (Has (Page_Text, "Additional tag (optional, repeatable)" & NL),
            "the Arity token gains ', repeatable' (AC-1)");
      end;
   end Test_Repeatable_Option_Entry;

   procedure Test_Repeatable_Required_Option_Entry (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : constant Model.Document := Doc_Of (Root, Title => "app");
      O    : Model.Option_Node := Value_Opt ("--tag", "", "Additional tag");
   begin
      O.Occurrences := Model.Policy_Repeatable;
      O.Required := True;
      Add_Opt (Root, O);
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert
           (Has (Page_Text, "\fB\-\-tag\fR \fI<TAG>\fR..." & NL), "a required repeatable option keeps the ... suffix");
         Assert
           (Has (Page_Text, "Additional tag (repeatable)" & NL),
            "a required repeatable option renders (repeatable) (AC-2)");
         Assert (not Has (Page_Text, "optional"), "a required option never carries the optional token (AC-2)");
      end;
   end Test_Repeatable_Required_Option_Entry;

   procedure Test_Repeatable_Flag_Entry (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : constant Model.Document := Doc_Of (Root, Title => "app");
      O    : Model.Option_Node := Opt ("--debug", "-d", "Increase debug verbosity");
      Help : Model.Option_Node := Opt ("--help", "-h", "Display this help message and exit");
   begin
      O.Occurrences := Model.Policy_Repeatable;
      Add_Opt (Root, O);
      Help.No_Negation := True;
      Add_Opt (Root, Help);
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert
           (Has (Page_Text, "\fB\-h, \-\-help\fR" & NL & "Display this help message and exit" & NL),
            "a no-negation flag renders without [no-] and without optional (AC-7)");
         Assert
           (Has (Page_Text, "\fB\-d, \-\-[no-]debug\fR" & NL),
            "a repeatable flag renders no placeholder and no ... suffix (AC-3)");
         Assert
           (Has (Page_Text, "Increase debug verbosity (repeatable)" & NL),
            "a repeatable flag carries the repeatable note and no optional token (AC-3)");
      end;
   end Test_Repeatable_Flag_Entry;

   procedure Test_Examples_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : constant Model.Document := Doc_Of (Root, Title => "app");
   begin
      Model.Example_Vectors.Append
        (Root.all.Examples,
         Model.Example_Node'
           (Command     => To_Unbounded_String ("eval ""$(app completion bash)"""),
            Description => To_Unbounded_String ("Enable completions")));
      Model.Example_Vectors.Append
        (Root.all.Examples,
         Model.Example_Node'
           (Command => To_Unbounded_String ("app run --fast"), Description => To_Unbounded_String ("")));
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert
           (Has
              (Page_Text,
               ".SH EXAMPLES"
               & NL
               & ".TP"
               & NL
               & "\fBeval ""$(app completion bash)""\fR"
               & NL
               & "Enable completions"
               & NL
               & ".TP"
               & NL
               & "\fBapp run \-\-fast\fR"
               & NL),
            "EXAMPLES section, got" & NL & Page_Text);
      end;
   end Test_Examples_Section;

   procedure Test_Last_Wins_And_Variadic_Occurrence_Rendering (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root      : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D         : constant Model.Document := Doc_Of (Root, Title => "app");
      Last_Wins : Model.Option_Node := Value_Opt ("--mode", "", "Pick a mode");
      Variadic  : constant Model.Option_Node := Value_Opt ("--files", "", "Many files", Maximum => 3);
      Both      : Model.Option_Node := Value_Opt ("--pairs", "", "Many pairs", Maximum => 2);
   begin
      Last_Wins.Occurrences := Model.Policy_Last_Wins;
      Both.Occurrences := Model.Policy_Repeatable;
      Add_Opt (Root, Last_Wins);
      Add_Opt (Root, Opt ("--plain", "", "Plain flag"));
      Add_Opt (Root, Variadic);
      Add_Opt (Root, Both);
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert
           (Has (Page_Text, "\fB\-\-mode\fR \fI<TAG>\fR" & NL & "Pick a mode (optional)" & NL),
            "a last-wins option renders no indicator (AC-4)");
         Assert
           (Has (Page_Text, "Plain flag" & NL), "a Single flag renders no indicator, no optional token (AC-3, AC-4)");
         Assert
           (Has (Page_Text, "\fB\-\-files\fR \fI<TAG>\fR..." & NL & "Many files (optional, multiple values)" & NL),
            "a variadic, non-repeatable option keeps its rendering (AC-5)");
         Assert
           (Has
              (Page_Text,
               "\fB\-\-pairs\fR \fI<TAG>\fR..." & NL & "Many pairs (optional, multiple values, repeatable)" & NL),
            "variadic AND repeatable: one ... suffix, both notes");
      end;
   end Test_Last_Wins_And_Variadic_Occurrence_Rendering;

   procedure Test_Default_Hint_Renders_As_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root   : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D      : constant Model.Document := Doc_Of (Root, Title => "app");
      Source : Model.Option_Node := Value_Opt ("--source", "", "Override the source");
      Fast   : Model.Option_Node := Opt ("--fast", "", "Fast mode");
      Both   : Model.Option_Node := Value_Opt ("--level", "", "Log level");
   begin
      Source.Placeholder := To_Unbounded_String ("SOURCE");
      Source.Default_Hint := To_Unbounded_String ("<title> <version>");
      Source.Has_Env := True;
      Source.Env_Name := To_Unbounded_String ("APP_SOURCE");
      Fast.Default_Hint := To_Unbounded_String ("auto-detected");
      Both.Placeholder := To_Unbounded_String ("LEVEL");
      Both.Default_Value := To_Unbounded_String ("info");
      Both.Default_Hint := To_Unbounded_String ("from the profile");
      Add_Opt (Root, Source);
      Add_Opt (Root, Fast);
      Add_Opt (Root, Both);
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert
           (Has
              (Page_Text,
               "\fB\-\-source\fR \fI<SOURCE>\fR"
               & NL
               & "Override the source (optional) [default: <title> <version>] [env: APP_SOURCE]"
               & NL),
            "REQ-MAN-010 AC-1: the hint renders [default: <title> <version>] at the default's place (after the"
            & " arity token, before env), got"
            & NL
            & Page_Text);
         Assert
           (Has (Page_Text, "Fast mode [default: auto\-detected]" & NL),
            "REQ-MAN-010 AC-1: a flag hint renders [default: <hint>] ROFF-escaped (FUNC-MAN-013 hyphen rule)");
         Assert
           (Has (Page_Text, "Log level (optional) [default: info]" & NL),
            "REQ-MAN-010: x-aclida-default wins over the hint when both are present");
         Assert
           (not Has (Page_Text, "from the profile"), "REQ-MAN-010: the hint is not rendered next to a real default");
      end;
   end Test_Default_Hint_Renders_As_Default;

   procedure Test_Optional_Value_Head (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D     : constant Model.Document := Doc_Of (Root, Title => "app");
      Color : Model.Option_Node := Value_Opt ("--color", "-c", "Colourise output");
      Tags  : Model.Option_Node := Value_Opt ("--tags", "", "Tags to apply", Maximum => 3);
      Label : Model.Option_Node := Value_Opt ("--label", "", "Labels to add");
   begin
      Color.Placeholder := To_Unbounded_String ("WHEN");
      Color.Value_Optional := True;
      Color.Implicit_Value := To_Unbounded_String ("always");
      Tags.Placeholder := To_Unbounded_String ("TAGS");
      Tags.Value_Optional := True;
      Tags.Implicit_Value := To_Unbounded_String ("a b");
      Label.Placeholder := To_Unbounded_String ("LABEL");
      Label.Value_Optional := True;
      Label.Occurrences := Model.Policy_Repeatable;
      Add_Opt (Root, Color);
      Add_Opt (Root, Tags);
      Add_Opt (Root, Label);
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert
           (Has (Page_Text, "\fB\-c, \-\-color\fR[=\fI<WHEN>\fR]" & NL & "Colourise output (optional)" & NL),
            "REQ-MAN-010 AC-2: the optional value renders [=\\fI<WHEN>\\fR] glued to the last spelling, got"
            & NL
            & Page_Text);
         Assert
           (Has (Page_Text, "\fB\-\-tags\fR[=\fI<TAGS>\fR...]" & NL),
            "REQ-MAN-010 AC-2: a variadic optional value carries the ... inside the brackets");
         Assert
           (Has (Page_Text, "\fB\-\-label\fR[=\fI<LABEL>\fR...]" & NL),
            "REQ-MAN-010 AC-2: a repeatable optional value carries the ... inside the brackets");
         Assert
           (not Has (Page_Text, "\fI<WHEN>\fR]...") and then not Has (Page_Text, "\fR \fI<WHEN>"),
            "REQ-MAN-010 AC-2: no space before the bracket, no ... outside it");
         Assert (not Has (Page_Text, "always"), "REQ-MAN-010: the implicit value is not rendered");
      end;
   end Test_Optional_Value_Head;

   procedure Test_Delimiter_Annotation_Position (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root    : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D       : constant Model.Document := Doc_Of (Root, Title => "app");
      Exclude : Model.Option_Node := Value_Opt ("--exclude", "", "Exclude globs", Maximum => 65535);
      Section : Model.Option_Node := Value_Opt ("--no-section", "", "Suppress a section", Maximum => 65535);
      Tag     : Model.Option_Node := Value_Opt ("--tag", "", "Tags", Maximum => 65535);
      Range_O : Model.Option_Node := Value_Opt ("--range", "", "Bounds", Maximum => 2);
      Words   : Model.Option_Node := Value_Opt ("--word", "", "Words", Maximum => 65535);
   begin
      Exclude.Placeholder := To_Unbounded_String ("EXCLUDE");
      Exclude.Delimiters := To_Unbounded_String (",;");
      Exclude.Default_Value := To_Unbounded_String ("tmp");
      Section.Placeholder := To_Unbounded_String ("NO_SECTION");
      Section.Delimiters := To_Unbounded_String (",");
      Section.Occurrences := Model.Policy_Repeatable;
      Tag.Delimiters := To_Unbounded_String (",;:");
      Tag.Required := True;
      Range_O.Delimiters := To_Unbounded_String ("-");
      Words.Placeholder := To_Unbounded_String ("WORD");
      Words.Delimiters := To_Unbounded_String (",");
      Words.Word_Capture_Variadic := True;
      Add_Opt (Root, Exclude);
      Add_Opt (Root, Section);
      Add_Opt (Root, Tag);
      Add_Opt (Root, Range_O);
      Add_Opt (Root, Words);
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert
           (Has
              (Page_Text,
               "Exclude globs (optional, multiple values) (values separated by ',' or ';') [default: tmp]" & NL),
            "REQ-MAN-010 AC-3: canonical then alternative, after the arity token and before the default, got"
            & NL
            & Page_Text);
         Assert
           (Has
              (Page_Text, "Suppress a section (optional, multiple values, repeatable) (values separated by ',')" & NL),
            "REQ-MAN-010 AC-3: one delimiter renders (values separated by ','), after the repeatable token");
         Assert
           (Has (Page_Text, "Tags (multiple values) (values separated by ',', ';' or ':')" & NL),
            "REQ-MAN-010: three delimiters join with the help's wording (', ' then ' or ')");
         Assert
           (Has (Page_Text, "(values separated by '\-')"),
            "REQ-MAN-010: the quoted delimiter characters are ROFF-escaped");
         Assert
           (Has (Page_Text, "\fB\-\-word\fR \fI<WORD>\fR..." & NL),
            "REQ-MAN-010: the variadic word capture has no rendering effect on the placeholder");
      end;
   end Test_Delimiter_Annotation_Position;

   procedure Test_Value_Surface_Absent_Renders_As_Before (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D     : constant Model.Document := Doc_Of (Root, Title => "app");
      Level : Model.Option_Node := Value_Opt ("--level", "-l", "Log level");
   begin
      Level.Placeholder := To_Unbounded_String ("LEVEL");
      Add_Opt (Root, Level);
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert
           (Has (Page_Text, "\fB\-l, \-\-level\fR \fI<LEVEL>\fR" & NL & "Log level (optional)" & NL),
            "REQ-MAN-010 AC-4: a plain value option keeps its head and tail");
         Assert
           (not Has (Page_Text, "[=")
            and then not Has (Page_Text, "separated by")
            and then not Has (Page_Text, "[default:"),
            "REQ-MAN-010 AC-4: no bracketed value, no delimiter annotation, no default without the facets");
      end;
   end Test_Value_Surface_Absent_Renders_As_Before;

   ---------------------------------------------------------------------------
   --  Test case group: Inherited options (FUNC-MAN-026)
   ---------------------------------------------------------------------------

   type Inherited_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Inherited_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Inherited_Test_Case);

   --  @relation(FUNC-MAN-026)
   procedure Test_Inherited_Derivation_Nearest_Wins (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-026)
   procedure Test_Root_Has_No_Inherited_Section (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-026)
   --  @relation(REQ-IRJSON-017)
   procedure Test_Non_Inheritable_Option_Not_Inherited (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-010)
   --  @relation(FUNC-MAN-026)
   procedure Test_Inherited_Value_Surface (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Inherited_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Inherited options (FUNC-MAN-026, dump-tree walk)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Inherited_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Inherited_Derivation_Nearest_Wins'Access,
         "Chain-walk nearest-first, name-dedup nearest wins, own options dropped");
      Register_Routine
        (T,
         Test_Root_Has_No_Inherited_Section'Access,
         "The root never carries the inherited section; local OPTIONS lead");
      Register_Routine
        (T,
         Test_Non_Inheritable_Option_Not_Inherited'Access,
         "An x-aclida-inheritable: false ancestor option is not inherited (KI-038)");
      Register_Routine
        (T,
         Test_Inherited_Value_Surface'Access,
         "Inherited entries carry the default hint, optional value and delimiters (REQ-MAN-010)");
   end Register_Tests;

   --  Tree: root(--global-cfg, --verbose) -> mid(--verbose, --mid) -> leaf(--leaf, --verbose).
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

   --  Leaf page of Inherited_Tree (root, mid, leaf order -> page 3).
   function Leaf_Page_Of return String is
      Pages : constant Renderer.Page_Vectors.Vector := Render_Ok (Inherited_Tree);
   begin
      return Body_Of (Pages, 3);
   end Leaf_Page_Of;

   procedure Test_Inherited_Derivation_Nearest_Wins (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Leaf_Page       : constant String := Leaf_Page_Of;
      Inherited_Pos   : constant Natural := Section_Pos (Leaf_Page, "OPTIONS INHERITED FROM PARENT COMMANDS");
      Inherited_Slice : constant String := Leaf_Page (Inherited_Pos .. Leaf_Page'Last);
   begin
      Assert (Inherited_Pos > 0, "the leaf page derives inherited options from the tree walk");
      Assert
        (Has (Inherited_Slice, "\fB\-\-[no-]mid\fR"), "the nearest ancestor's --mid is listed (flag negation form)");
      Assert (Has (Inherited_Slice, "\fB\-\-[no-]global-cfg\fR"), "the transitive ancestor's --global-cfg is listed");
      Assert
        (Contains_Position (Inherited_Slice, "\fB\-\-[no-]mid\fR")
         < Contains_Position (Inherited_Slice, "\fB\-\-[no-]global-cfg\fR"),
         "nearest-ancestor-first order: mid's entries before the root's");
      Assert
        (Count_Occurrences (Inherited_Slice, "\fB\-\-[no-]mid\fR") = 1,
         "name-dedup leaves ONE entry per inherited option name");
   end Test_Inherited_Derivation_Nearest_Wins;

   procedure Test_Root_Has_No_Inherited_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Pages     : constant Renderer.Page_Vectors.Vector := Render_Ok (Inherited_Tree);
      Root_Page : constant String := Body_Of (Pages, 1);
      Leaf_Page : constant String := Body_Of (Pages, 3);
   begin
      Assert
        (not Has_Section (Root_Page, "OPTIONS INHERITED FROM PARENT COMMANDS"),
         "the root has no ancestors: no inherited section");
      Assert
        (Section_Pos (Leaf_Page, "OPTIONS") < Section_Pos (Leaf_Page, "OPTIONS INHERITED FROM PARENT COMMANDS"),
         "local OPTIONS precede the inherited section (fixed order, section 4.3)");
      Assert (Section_Pos (Leaf_Page, "OPTIONS") > 0, "the leaf carries a local OPTIONS section");
   end Test_Root_Has_No_Inherited_Section;

   --  Tree: root(--shared, --root-only [not inheritable]) -> leaf(--leaf).
   procedure Test_Non_Inheritable_Option_Not_Inherited (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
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
         Pages     : constant Renderer.Page_Vectors.Vector := Render_Ok (Doc_Of (Root, Title => "app"));
         Root_Page : constant String := Body_Of (Pages, 1);
         Leaf_Page : constant String := Body_Of (Pages, 2);
      begin
         Assert (Has (Leaf_Page, "\fB\-\-[no-]shared\fR"), "an inheritable ancestor option is inherited");
         Assert (not Has (Leaf_Page, "root-only"), "a non-inheritable ancestor option is not inherited");
         Assert (Has (Root_Page, "\fB\-\-[no-]root-only\fR"), "it stays on its own command's page");
      end;
   end Test_Non_Inheritable_Option_Not_Inherited;

   --  Tree: root(--manual [hint], --color [optional value], --exclude
   --  [delimiters]) -> leaf(--leaf).
   procedure Test_Inherited_Value_Surface (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root    : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      Leaf    : constant Model.Command_Ptr := New_Cmd ("leaf", "Leaf level");
      Manual  : Model.Option_Node := Opt ("--manual", "", "Override the manual");
      Color   : Model.Option_Node := Opt ("--color", "", "Colourise output");
      Exclude : Model.Option_Node := Opt ("--exclude", "", "Exclude globs");
   begin
      Manual.Has_Value := True;
      Manual.Value_Max := 1;
      Manual.Placeholder := To_Unbounded_String ("MANUAL");
      Manual.Default_Hint := To_Unbounded_String ("<title>");
      Color.Has_Value := True;
      Color.Value_Max := 1;
      Color.Placeholder := To_Unbounded_String ("WHEN");
      Color.Value_Optional := True;
      Exclude.Has_Value := True;
      Exclude.Value_Max := 65535;
      Exclude.Placeholder := To_Unbounded_String ("EXCLUDE");
      Exclude.Delimiters := To_Unbounded_String (",;");
      Add_Opt (Root, Manual);
      Add_Opt (Root, Color);
      Add_Opt (Root, Exclude);
      Add_Opt (Leaf, Opt ("--leaf", "", "Leaf only"));
      Add_Sub (Root, Leaf);
      declare
         Leaf_Page     : constant String := Body_Of (Render_Ok (Doc_Of (Root, Title => "app")), 2);
         Inherited_Pos : constant Natural := Section_Pos (Leaf_Page, "OPTIONS INHERITED FROM PARENT COMMANDS");
      begin
         Assert (Inherited_Pos > 0, "the leaf page carries the inherited section");
         declare
            Slice : constant String := Leaf_Page (Inherited_Pos .. Leaf_Page'Last);
         begin
            Assert
              (Has (Slice, "Override the manual (optional) [default: <title>]" & NL),
               "REQ-MAN-010 AC-1: an inherited entry renders its hint as [default: <hint>], got" & NL & Slice);
            Assert
              (Has (Slice, "\fB\-\-color\fR[=\fI<WHEN>\fR]" & NL),
               "REQ-MAN-010 AC-2: an inherited optional value keeps its bracketed head");
            Assert
              (Has (Slice, "Exclude globs (optional, multiple values) (values separated by ',' or ';')" & NL),
               "REQ-MAN-010 AC-3: an inherited entry keeps its delimiter annotation");
         end;
      end;
   end Test_Inherited_Value_Surface;

   ---------------------------------------------------------------------------
   --  Test case group: ENVIRONMENT (FUNC-MAN-016 + REQ-MAN-007)
   ---------------------------------------------------------------------------

   type Environment_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Environment_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Environment_Test_Case);

   --  @relation(FUNC-MAN-016)
   --  @relation(REQ-MAN-007)
   procedure Test_Env_Names_Verbatim (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-016)
   procedure Test_Env_Names_Fallback_Entries (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-010)
   --  @relation(FUNC-MAN-016)
   procedure Test_Env_Entity_Default_Hint (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Environment_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("ENVIRONMENT fidelity (FUNC-MAN-016 + REQ-MAN-007)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Environment_Test_Case) is
   begin
      Register_Routine
        (T, Test_Env_Names_Verbatim'Access, "Names carried VERBATIM (never re-derived/re-cased/re-prefixed) + note");
      Register_Routine
        (T, Test_Env_Names_Fallback_Entries'Access, "envNames roll-up entries not covered by options append verbatim");
      Register_Routine
        (T,
         Test_Env_Entity_Default_Hint'Access,
         "A standalone environment entry renders its hint as [default: <hint>] (REQ-MAN-010 AC-1)");
   end Register_Tests;

   procedure Test_Env_Names_Verbatim (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : constant Model.Document := Doc_Of (Root, Title => "app");
      O    : Model.Option_Node := Opt ("--token", "-t", "Use the token");
   begin
      O.Has_Value := True;
      O.Has_Env := True;
      O.Env_Name := To_Unbounded_String ("myApp_VerbatimEnv");
      O.Env_Allow_Empty := True;
      O.Sensitive := True;
      Add_Opt (Root, O);
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert (Has_Section (Page_Text, "ENVIRONMENT"), "env facets present -> ENVIRONMENT exists");
         Assert
           (Has (Page_Text, "\fBmyApp_VerbatimEnv\fR"),
            "the mixed-case name is EXACTLY what x-aclida-env carried (REQ-MAN-007)");
         Assert
           (not Has (Page_Text, "MYAPP") and not Has (Page_Text, "APP_"),
            "no re-prefixing, no re-casing: no derived name variants anywhere");
         Assert
           (Has (Page_Text, "Read as the fallback value for \fB\-\-token\fR."), "the documented binding body line");
         Assert (Has (Page_Text, " Empty values allowed."), "x-aclida-env-allow-empty adds the documented note");
      end;
   end Test_Env_Names_Verbatim;

   procedure Test_Env_Names_Fallback_Entries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : constant Model.Document := Doc_Of (Root, Title => "app");
      O    : Model.Option_Node := Opt ("--mode", "", "Run mode");
   begin
      O.Has_Env := True;
      O.Env_Name := To_Unbounded_String ("APP_MODE");
      Add_Opt (Root, O);
      Model.String_Vectors.Append (Root.all.Env_Names, To_Unbounded_String ("APP_MODE"));
      Model.String_Vectors.Append (Root.all.Env_Names, To_Unbounded_String ("APP_STANDALONE"));
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert
           (Has (Page_Text, "\fBAPP_MODE\fR") and then Has (Page_Text, "\fBAPP_STANDALONE\fR"),
            "option-bound and roll-up names both render (verbatim)");
         Assert
           (Contains_Position (Page_Text, "\fBAPP_MODE\fR") < Contains_Position (Page_Text, "\fBAPP_STANDALONE\fR"),
            "option entries come first; uncovered envNames append after");
      end;
      declare
         Page_Text : constant String := Body_Of (Render_Ok (Doc_Of (New_Cmd ("app", "Root"), Title => "app")), 1);
      begin
         Assert
           (not Has_Section (Page_Text, "ENVIRONMENT"),
            "presence follows the document: no env facets -> no ENVIRONMENT section");
      end;
   end Test_Env_Names_Fallback_Entries;

   procedure Test_Env_Entity_Default_Hint (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root     : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D        : constant Model.Document := Doc_Of (Root, Title => "app");
      Hinted   : Model.Environment_Node := (others => <>);
      Defaults : Model.Environment_Node := (others => <>);
   begin
      Hinted.Name := To_Unbounded_String ("APP_MANUAL");
      Hinted.Description := To_Unbounded_String ("Manual name");
      Hinted.Default_Hint := To_Unbounded_String ("<title> <version>");
      Defaults.Name := To_Unbounded_String ("APP_HOME");
      Defaults.Description := To_Unbounded_String ("Home directory");
      Defaults.Default := To_Unbounded_String ("/tmp");
      Defaults.Default_Hint := To_Unbounded_String ("the user home");
      Model.Environment_Vectors.Append (Root.all.Environments, Hinted);
      Model.Environment_Vectors.Append (Root.all.Environments, Defaults);
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert
           (Has (Page_Text, "\fBAPP_MANUAL\fR" & NL & "Manual name [default: <title> <version>]" & NL),
            "REQ-MAN-010 AC-1: the ENVIRONMENT entry renders its hint as [default: <hint>], got" & NL & Page_Text);
         Assert
           (Has (Page_Text, "Home directory [default: /tmp]" & NL),
            "REQ-MAN-010: an entry's x-aclida-default wins over its hint");
         Assert (not Has (Page_Text, "the user home"), "REQ-MAN-010: the hint is not rendered next to a real default");
      end;
   end Test_Env_Entity_Default_Hint;

   ---------------------------------------------------------------------------
   --  Test case group: EXIT STATUS + AUTHORS facts (REQ-MAN-008)
   ---------------------------------------------------------------------------

   type Facts_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Facts_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Facts_Test_Case);

   --  @relation(FUNC-MAN-018)
   --  @relation(FUNC-MAN-025)
   --  @relation(REQ-MAN-008)
   procedure Test_Exit_Status_Declaration_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-020)
   procedure Test_Authors_Root_Only_Section (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Facts_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("EXIT STATUS / AUTHORS facts-only rendering (REQ-MAN-008)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Facts_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Exit_Status_Declaration_Order'Access,
         "Declared (code, description) pairs in declaration order; absent = omitted");
      Register_Routine
        (T, Test_Authors_Root_Only_Section'Access, "AUTHORS on the root page only, registration order, .PP-joined");
   end Register_Tests;

   procedure Test_Exit_Status_Declaration_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : constant Model.Document := Doc_Of (Root, Title => "app");
   begin
      Add_Exit (Root, 65, "Target not found");
      Add_Exit (Root, 0, "Install completed");
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D), 1);
      begin
         Assert (Has_Section (Page_Text, "EXIT STATUS"), "declared exit codes -> EXIT STATUS");
         Assert
           (Contains_Position (Page_Text, ".B 65") < Contains_Position (Page_Text, ".B 0"),
            "declaration order is preserved (65 was declared before 0)");
         Assert
           (Has (Page_Text, "Target not found") and Has (Page_Text, "Install completed"),
            "the descriptions come from the facet verbatim");
      end;
      declare
         Page_Text : constant String := Body_Of (Render_Ok (Doc_Of (New_Cmd ("app", "Root"), Title => "app")), 1);
      begin
         Assert
           (not Has_Section (Page_Text, "EXIT STATUS"),
            "no exitCodes facet -> section omitted entirely (facts only, no invention)");
      end;
   end Test_Exit_Status_Declaration_Order;

   procedure Test_Authors_Root_Only_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : Model.Document := Doc_Of (Root, Title => "app");
   begin
      D.Authors.Append (To_Unbounded_String ("Ada Lovelace"));
      D.Authors.Append (To_Unbounded_String ("Grace Hopper"));
      Add_Sub (Root, New_Cmd ("child", "Child"));
      declare
         Pages : constant Renderer.Page_Vectors.Vector := Render_Ok (D);
      begin
         Assert (Has_Section (Body_Of (Pages, 1), "AUTHORS"), "AUTHORS present on the root page");
         Assert
           (Has (Body_Of (Pages, 1), "Ada Lovelace" & NL & ".PP" & NL & "Grace Hopper"),
            "authors render in registration order, .PP-joined (section 4.8)");
         Assert (not Has_Section (Body_Of (Pages, 2), "AUTHORS"), "subcommand pages omit AUTHORS (root facet only)");
      end;
   end Test_Authors_Root_Only_Section;

   ---------------------------------------------------------------------------
   --  Test case group: Topic pages (REQ-MAN-006)
   ---------------------------------------------------------------------------

   type Topic_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Topic_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Topic_Test_Case);

   --  @relation(REQ-MAN-006)
   --  @relation(FUNC-MAN-004)
   procedure Test_Topic_Runs_Through_Same_Pipeline (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Topic_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Topic pages are first-class (REQ-MAN-006 gate reading)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Topic_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Topic_Runs_Through_Same_Pipeline'Access,
         "A parsingMode=topic command renders a page with longDescription body");
   end Register_Tests;

   procedure Test_Topic_Runs_Through_Same_Pipeline (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root      : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      Topic_Cmd : constant Model.Command_Ptr := New_Cmd ("basics", "Basics topic");
      D         : constant Model.Document := Doc_Of (Root, Title => "app");
   begin
      Topic_Cmd.all.Mode_Is_Topic := True;
      Topic_Cmd.all.Long_Description := To_Unbounded_String ("Topic body." & NL & NL & "Second paragraph.");
      Add_Sub (Root, Topic_Cmd);
      declare
         Pages : constant Renderer.Page_Vectors.Vector := Render_Ok (D);
      begin
         Assert (Renderer.Page_Vectors.Length (Pages) = 2, "topics are first-class pages");
         Assert
           (Has (Body_Of (Pages, 2), "Topic body." & NL & ".PP" & NL & "Second paragraph."),
            "longDescription is the DESCRIPTION body (the help pipeline's verbatim text)");
         Assert
           (not Has_Section (Body_Of (Pages, 2), "OPTIONS"),
            "topics declare no options -> no OPTIONS section (no special-casing)");
         Assert
           (not Has_Section (Body_Of (Pages, 2), "SUBCOMMANDS"),
            "topics declare no subcommands -> no SUBCOMMANDS section");
      end;
   end Test_Topic_Runs_Through_Same_Pipeline;

   ---------------------------------------------------------------------------
   --  Test case group: Suppression, hidden exclusion, collisions, determinism
   ---------------------------------------------------------------------------

   type Behaviour_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Behaviour_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Behaviour_Test_Case);

   --  @relation(FUNC-MAN-023)
   procedure Test_Suppression_Of_Optional_Sections (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-004)
   procedure Test_Hidden_Commands_Excluded (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-004)
   procedure Test_Filename_Collision_Is_Invalid_Dump (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-015)
   procedure Test_Two_Runs_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-004)
   procedure Test_Unicode_Content_Stays_Pure_Ascii (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Behaviour_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Suppression, hidden exclusion, collisions, determinism, purity");
   end Name;

   overriding
   procedure Register_Tests (T : in out Behaviour_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Suppression_Of_Optional_Sections'Access,
         "Suppressed optional sections never appear (mandatory unaffected)");
      Register_Routine
        (T, Test_Hidden_Commands_Excluded'Access, "Hidden commands are excluded from generation (FUNC-MAN-004)");
      Register_Routine
        (T,
         Test_Filename_Collision_Is_Invalid_Dump'Access,
         "Two distinct commands with one derived filename fail (exit-2 class)");
      Register_Routine
        (T, Test_Two_Runs_Byte_Identical'Access, "Determinism: two renders over the same model are byte-identical");
      Register_Routine
        (T, Test_Unicode_Content_Stays_Pure_Ascii'Access, "Rendered pages stay pure ASCII with \[uXXXX] protection");
   end Register_Tests;

   procedure Test_Suppression_Of_Optional_Sections (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : Model.Document := Doc_Of (Root, Title => "app");
      O    : Model.Option_Node := Opt ("--flag", "", "Flag");
      Opts : Aclida_Docgen.Options.Tool_Options := Base_Options;
   begin
      O.Has_Env := True;
      O.Env_Name := To_Unbounded_String ("APP_FLAG");
      Add_Opt (Root, O);
      D.Authors.Append (To_Unbounded_String ("Ada Lovelace"));
      Opts.Suppress_Section (Aclida_Docgen.Options.Sec_Environment) := True;
      Opts.Suppress_Section (Aclida_Docgen.Options.Sec_Authors) := True;
      declare
         Page_Text : constant String := Body_Of (Render_Ok (D, Opts), 1);
      begin
         Assert (not Has_Section (Page_Text, "ENVIRONMENT"), "suppressed ENVIRONMENT omitted");
         Assert (not Has_Section (Page_Text, "AUTHORS"), "suppressed AUTHORS omitted");
         Assert (Has_Section (Page_Text, "OPTIONS"), "a mandatory section is NEVER affected by --no-section");
      end;
   end Test_Suppression_Of_Optional_Sections;

   procedure Test_Hidden_Commands_Excluded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root   : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      Secret : constant Model.Command_Ptr := New_Cmd ("secret", "Hidden command");
      D      : constant Model.Document := Doc_Of (Root, Title => "app");
   begin
      Secret.all.Hidden := True;
      Add_Sub (Root, Secret);
      Add_Sub (Root, New_Cmd ("open", "Visible command"));
      declare
         Pages : constant Renderer.Page_Vectors.Vector := Render_Ok (D);
      begin
         Assert (Renderer.Page_Vectors.Length (Pages) = 2, "hidden commands produce NO page (root + open)");
         Assert
           (not Has (Body_Of (Pages, 1), "secret"), "the hidden command is unlisted anywhere (SUBCOMMANDS/SEE ALSO)");
      end;
   end Test_Hidden_Commands_Excluded;

   procedure Test_Filename_Collision_Is_Invalid_Dump (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D    : constant Model.Document := Doc_Of (Root, Title => "app");
      A    : constant Model.Command_Ptr := New_Cmd ("a", "A");
      B    : constant Model.Command_Ptr := New_Cmd ("b", "B");
      AB   : constant Model.Command_Ptr := New_Cmd ("a-b", "Direct hyphenated child");
   begin
      Add_Sub (A, B);
      Add_Sub (Root, A);
      Add_Sub (Root, AB);
      Render_Must_Fail
        (D,
         Msg =>
           "the chain [app,a,b] and the child [a-b] both derive app-a-b:"
           & " a collision is a K_Invalid_Dump failure (exit 2)");
   end Test_Filename_Collision_Is_Invalid_Dump;

   procedure Test_Two_Runs_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      D      : constant Model.Document := Ref_Tree;
      First  : constant Renderer.Page_Vectors.Vector := Render_Ok (D);
      Second : constant Renderer.Page_Vectors.Vector := Render_Ok (D);
   begin
      Assert
        (Renderer.Page_Vectors.Length (First) = Renderer.Page_Vectors.Length (Second), "same model -> same page count");
      for I in 1 .. Natural (Renderer.Page_Vectors.Length (First)) loop
         Assert (File_Of (First, I) = File_Of (Second, I), "deterministic filenames across runs");
         Assert (Body_Of (First, I) = Body_Of (Second, I), "deterministic page bytes across runs (FUNC-MAN-015)");
      end loop;
   end Test_Two_Runs_Byte_Identical;

   procedure Test_Unicode_Content_Stays_Pure_Ascii (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      --  Model text is decoded UTF-8 (section 3.2): the man renderer is the
      --  side that re-encodes it to \[uXXXX].
      E_Acute  : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Grinning : constant String :=
        Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#);
      Root     : constant Model.Command_Ptr := New_Cmd ("myapp", "caf" & E_Acute & "ping " & Grinning);
      D        : constant Model.Document := Doc_Of (Root, Title => "app");
      Pages    : constant Renderer.Page_Vectors.Vector := Render_Ok (D);
   begin
      Assert
        (Man_Renderer.Is_Pure_ASCII (Pages),
         "the whole page set passes the Man_Renderer.Is_Pure_ASCII contract (REQ-MAN-004)");
      Assert
        (Has (Body_Of (Pages, 1), "caf\[u00e9]ping \[u1f600]"),
         "decoded UTF-8 model text is re-encoded to \[uXXXX] on the man side");
   end Test_Unicode_Content_Stays_Pure_Ascii;

   ---------------------------------------------------------------------------
   --  Test case group: SEE ALSO caller extras (FUNC-MAN-019)
   ---------------------------------------------------------------------------

   type Extras_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Extras_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Extras_Test_Case);

   --  @relation(FUNC-MAN-019)
   procedure Test_Extras_Merge_Dedupe_And_Sort (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Extras_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("SEE ALSO caller extras (FUNC-MAN-019)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Extras_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Extras_Merge_Dedupe_And_Sort'Access,
         "Extras merge with auto refs, dedupe by name+section, sort alphabetically");
   end Register_Tests;

   procedure Test_Extras_Merge_Dedupe_And_Sort (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root  : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      D     : constant Model.Document := Doc_Of (Root, Title => "app");
      Opts  : Tool_Options := Base_Options;
      Extra : Page_Reference;
   begin
      Add_Sub (Root, New_Cmd ("sib", "Sibling"));
      Extra.Name := To_Unbounded_String ("git");
      Extra.Section := 1;
      Page_Reference_Vectors.Append (Opts.See_Also_Extras, Extra);
      Extra.Name := To_Unbounded_String ("aclida-doc");
      Extra.Section := 1;
      Page_Reference_Vectors.Append (Opts.See_Also_Extras, Extra);
      Extra.Name := To_Unbounded_String ("app");
      Extra.Section := 1;
      Page_Reference_Vectors.Append (Opts.See_Also_Extras, Extra);
      declare
         Sib_Page : constant String := Body_Of (Render_Ok (D, Opts), 2);
         --  Auto set for sib: parent "app (1)".  Extras: git, aclida-doc, app (dedupes).
         --  Sorted: aclida-doc, app, git.
      begin
         Assert
           (First_Line_With (Sib_Page, ".BR ") = ".BR aclida\-doc (1), app (1), git (1)",
            "merged set sorted alphabetically as one comma-joined .BR line");
         Assert
           (Count_Occurrences (Sib_Page, "app (1)") = 1,
            "extras dedupe against auto entries by name+section (one app ref)");
      end;
   end Test_Extras_Merge_Dedupe_And_Sort;

   ---------------------------------------------------------------------------
   --  Test case group: Model tree helpers
   ---------------------------------------------------------------------------

   type Helpers_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Helpers_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Helpers_Test_Case);

   --  @relation(FUNC-MAN-026)
   --  @relation(FUNC-MAN-004)
   procedure Test_Chain_Of_Walks_The_Tree (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-004)
   --  @relation(FUNC-MAN-010)
   procedure Test_Visible_Subcommands_Filters_Hidden (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-006)
   --  @relation(FUNC-MAN-008)
   procedure Test_Placeholder_Derivation (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Helpers_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Model tree helpers (Chain_Of, Visible_Subcommands, placeholders)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Helpers_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Chain_Of_Walks_The_Tree'Access,
         "Chain_Of returns root..node (root first, node last); unreachable -> empty");
      Register_Routine
        (T,
         Test_Visible_Subcommands_Filters_Hidden'Access,
         "Visible_Subcommands keeps order and drops hidden children");
      Register_Routine (T, Test_Placeholder_Derivation'Access, "Strip/upper/VALUE-fallback placeholder derivation");
   end Register_Tests;

   procedure Test_Chain_Of_Walks_The_Tree (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Tree       : constant Model.Document := Inherited_Tree;
      Mid        : constant Model.Command_Ptr := Model.Command_Ptr_Vectors.Element (Tree.Root.all.Subcommands, 1);
      Leaf       : constant Model.Command_Ptr := Model.Command_Ptr_Vectors.Element (Mid.all.Subcommands, 1);
      Chain      : constant Model.Command_Ptr_Vectors.Vector := Model.Chain_Of (Tree, Leaf);
      Orphan_Doc : constant Model.Document := Doc_Of (New_Cmd ("other", "Other"));
   begin
      Assert (Model.Command_Ptr_Vectors.Length (Chain) = 3, "root -> mid -> leaf chain length");
      Assert
        (Model.Command_Ptr_Vectors.Element (Chain, 1).all.Name = "app"
         and then Model.Command_Ptr_Vectors.Element (Chain, 2).all.Name = "mid"
         and then Model.Command_Ptr_Vectors.Element (Chain, 3).all.Name = "leaf",
         "the ancestor chain is root-first, node-last");
      Assert
        (Model.Command_Ptr_Vectors.Length (Model.Chain_Of (Orphan_Doc, Leaf)) = 0,
         "a node not reachable from the document's root yields an empty chain");
   end Test_Chain_Of_Walks_The_Tree;

   procedure Test_Visible_Subcommands_Filters_Hidden (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Root    : constant Model.Command_Ptr := New_Cmd ("app", "Root");
      First   : constant Model.Command_Ptr := New_Cmd ("first", "First");
      Hidden  : constant Model.Command_Ptr := New_Cmd ("hidden", "Hidden");
      Second  : constant Model.Command_Ptr := New_Cmd ("second", "Second");
      Visible : Model.Command_Ptr_Vectors.Vector;
   begin
      Model.Command_Ptr_Vectors.Append (Root.all.Subcommands, First);
      Model.Command_Ptr_Vectors.Append (Root.all.Subcommands, Hidden);
      Model.Command_Ptr_Vectors.Append (Root.all.Subcommands, Second);
      Visible := Model.Visible_Subcommands (Root);
      Assert (Model.Command_Ptr_Vectors.Length (Visible) = 3, "all children visible before hiding");
      Hidden.all.Hidden := True;
      Visible := Model.Visible_Subcommands (Root);
      Assert (Model.Command_Ptr_Vectors.Length (Visible) = 2, "the hidden child is dropped");
      Assert
        (Model.Command_Ptr_Vectors.Element (Visible, 1).all.Name = "first"
         and then Model.Command_Ptr_Vectors.Element (Visible, 2).all.Name = "second",
         "registration order is preserved among the visible children");
   end Test_Visible_Subcommands_Filters_Hidden;

   procedure Test_Placeholder_Derivation (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.4
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      Value_Holder : Model.Option_Node := Opt ("--take", "", "");
      Pos_Name     : Model.Argument_Node := (others => <>);
      Pos_Mixed    : Model.Argument_Node := (others => <>);
      Pos_Blank    : Model.Argument_Node := (others => <>);
   begin
      Value_Holder.Has_Value := True;
      Assert
        (To_String (Option_Value_Placeholder (Value_Holder)) = "VALUE",
         "the producer's VALUE holder name upper-cases to itself");
      Pos_Name.Name := To_Unbounded_String ("paths");
      Assert (To_String (Argument_Placeholder (Pos_Name)) = "PATHS", "positional names upper-case into placeholders");
      Pos_Mixed.Name := To_Unbounded_String ("user-path");
      Assert
        (To_String (Argument_Placeholder (Pos_Mixed)) = "USERPATH", "non-name characters strip before upper-casing");
      Pos_Blank.Name := To_Unbounded_String ("");
      Assert (To_String (Argument_Placeholder (Pos_Blank)) = "VALUE", "an empty name falls back to VALUE");
   end Test_Placeholder_Derivation;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Minimal_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Order_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Refs_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Synopsis_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Options_Render_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Inherited_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Environment_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Facts_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Topic_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Behaviour_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Extras_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Helpers_Test_Case));
      return Result;
   end Suite;

end Aclida_Docgen_Renderer_Tests;
