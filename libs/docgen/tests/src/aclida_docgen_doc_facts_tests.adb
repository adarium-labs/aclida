-------------------------------------------------------------------------------
--  Aclida_Docgen_Doc_Facts_Tests - documentation facts in the IR (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Containers;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Json_Reader;
with Aclida_Docgen.Man_Renderer;
with Aclida_Docgen.Markdown_Renderer;
with Aclida_Docgen.Model;
with Aclida_Docgen.Options;
with Aclida_Docgen.Renderer;

package body Aclida_Docgen_Doc_Facts_Tests is

   use AUnit.Test_Cases.Registration;
   use Ada.Strings.Unbounded;
   use type Ada.Containers.Count_Type;

   package Model renames Aclida_Docgen.Model;
   package Reader renames Aclida_Docgen.Json_Reader;
   package Renderer renames Aclida_Docgen.Renderer;
   package Opts renames Aclida_Docgen.Options;

   NL : constant Character := ASCII.LF;

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   --  JSON written with single quotes: every ' becomes a double quote (no
   --  text of these documents contains an apostrophe).
   function Q (S : String) return String is
      R : String := S;
   begin
      for C of R loop
         if C = ''' then
            C := '"';
         end if;
      end loop;
      return R;
   end Q;

   function Has (Text : String; Fragment : String) return Boolean
   is (Ada.Strings.Fixed.Index (Text, Fragment) > 0);

   function Pos (Text : String; Fragment : String) return Natural
   is (Ada.Strings.Fixed.Index (Text, Fragment));

   function Count (Text : String; Fragment : String) return Natural
   is (Ada.Strings.Fixed.Count (Text, Fragment));

   --  True when every fragment occurs, each after the previous one.
   function In_Order (Text : String; A, B, C : String := ""; D, E, F : String := "") return Boolean is
      Last  : Natural := 0;
      Items : constant array (1 .. 6) of Unbounded_String :=
        [To_Unbounded_String (A),
         To_Unbounded_String (B),
         To_Unbounded_String (C),
         To_Unbounded_String (D),
         To_Unbounded_String (E),
         To_Unbounded_String (F)];
   begin
      for Item of Items loop
         if Length (Item) > 0 then
            declare
               At_Pos : constant Natural := Pos (Text, To_String (Item));
            begin
               if At_Pos = 0 or else At_Pos <= Last then
                  return False;
               end if;
               Last := At_Pos;
            end;
         end if;
      end loop;
      return True;
   end In_Order;

   ---------------------------------------------------------------------------
   --  Fixtures
   ---------------------------------------------------------------------------

   --  The info members of ADR-0035 (Man: with x-aclida-man).
   function Info_Facts (Man : Boolean := True) return String
   is (", 'description': 'Long text of myapp.',"
       & " 'license': { 'name': 'MIT License', 'identifier': 'MIT', 'url': 'https://opensource.org/license/mit' },"
       & " 'contact': { 'name': 'Team', 'url': 'https://example.org', 'email': 'team@example.org' }"
       & (if Man
          then ", 'x-aclida-man': { 'section': 8, 'title': 'MYAPP-MAN', 'source': 'MyApp 9', 'manual': 'MyApp Manual' }"
          else ""));

   --  The command members of ADR-0035 on the root.
   Root_Facts : constant String :=
     ", 'x-aclida-see-also': [ 'zz(5)', 'git', 'bad(10)', 'git(1)' ],"
     & " 'x-aclida-files': [ { 'path': '/etc/myapp.conf', 'description': 'System configuration' },"
     & " { 'path': '~/.myapprc' } ],"
     & " 'x-aclida-standards': [ 'POSIX.1-2017', 'RFC 3339' ],"
     & " 'x-aclida-bugs': 'Report bugs upstream.',"
     & " 'x-aclida-history': 'First released in 2026.',"
     & " 'x-aclida-custom-sections': [ { 'title': 'Diagnostics', 'content': 'Errors go to stderr.' },"
     & " { 'title': 'SECURITY', 'content': 'No secrets are logged.' } ]";

   --  A dump with (Facts) or without the documentation facts.  Man: with
   --  info.x-aclida-man.
   function Fixture (Facts : Boolean; Man : Boolean := True) return String
   is (Q
         ("{ 'opencli': '0.1', 'schema': 'aclida-2',"
          & " 'info': { 'title': 'myapp', 'version': '1.0', 'x-aclida-authors': [ 'Ann' ],"
          & " 'x-aclida-epilogue': 'Epilogue text.'"
          & (if Facts then Info_Facts (Man) else "")
          & " },"
          & " 'command': { 'name': 'myapp', 'description': 'My app',"
          & " 'x-aclida-long-description': 'Long text of myapp.',"
          & " 'x-aclida-examples': [ { 'command': 'myapp install x', 'description': 'Install x' } ],"
          & " 'exitCodes': [ { 'code': 0, 'description': 'Success' } ],"
          & " 'metadata': [ { 'name': 'homepage', 'value': 'https://example.org' } ]"
          & (if Facts then Root_Facts else "")
          & ", 'commands': ["
          & " { 'name': 'install', 'description': 'Install'"
          & (if Facts then ", 'x-aclida-bugs': 'Install bug.', 'x-aclida-see-also': [ 'apt(8)' ]" else "")
          & " },"
          & " { 'name': 'remove', 'description': 'Remove' },"
          & " { 'name': 'help', 'description': 'Help', 'x-aclida-builtin': true"
          & (if Facts then ", 'x-aclida-builtin-role': 'help'" else "")
          & " } ] } }"));

   --  A minimal dump whose info members are Info and whose root command
   --  members are Command (both with a leading comma, or "").
   function Small (Info : String := ""; Command : String := "") return String
   is (Q
         ("{ 'opencli': '0.1', 'schema': 'aclida-2', 'info': { 'title': 'app'"
          & Info
          & " }, 'command': { 'name': 'app', 'description': 'App'"
          & Command
          & " } }"));

   function Page (Pages : Renderer.Page_Vectors.Vector; File_Name : String) return String is
   begin
      for P of Pages loop
         if To_String (P.Filename) = File_Name then
            return To_String (P.Body_Text);
         end if;
      end loop;
      return "";
   end Page;

   function Read_Ok (Data : String) return Model.Document is
      R : constant Reader.Parser_Results.Result := Reader.Read (Data);
   begin
      Assert
        (Reader.Parser_Results.Is_Success (R),
         "the dump must be read; error was: "
         & (if Reader.Parser_Results.Is_Success (R)
            then ""
            else Aclida_Docgen.Errors.Message_Image (Reader.Parser_Results.Get_Error (R))));
      return Reader.Parser_Results.Get_Value (R);
   end Read_Ok;

   --  Asserts that Data is rejected with a message containing Fragment.
   procedure Read_Fails (Data : String; Fragment : String; What : String) is
      R : constant Reader.Parser_Results.Result := Reader.Read (Data);
   begin
      Assert (not Reader.Parser_Results.Is_Success (R), What & ": the reader must fail");
      if not Reader.Parser_Results.Is_Success (R) then
         declare
            Message : constant String := Aclida_Docgen.Errors.Message_Image (Reader.Parser_Results.Get_Error (R));
         begin
            Assert (Has (Message, Fragment), What & ": message """ & Message & """ names """ & Fragment & """");
         end;
      end if;
   end Read_Fails;

   function Has_Warning (D : Model.Document; Fragment : String) return Boolean
   is (for some W of D.Unknown_Member_Warnings => Has (To_String (W), Fragment));

   function Tool_Options (Format : Opts.Output_Format := Opts.Format_Man) return Opts.Tool_Options is
      O : Opts.Tool_Options := (others => <>);
   begin
      O.Output_Directory := To_Unbounded_String ("out/");
      O.Format := Format;
      O.Separator := To_Unbounded_String ("-");
      O.Resolved_Date := To_Unbounded_String ("2026-09-24");
      return O;
   end Tool_Options;

   function Render (Data : String; Options : Opts.Tool_Options) return Renderer.Page_Vectors.Vector is
      use type Opts.Output_Format;
      D : constant Model.Document := Read_Ok (Data);
      R : constant Renderer.Render_Results.Result :=
        (if Options.Format = Opts.Format_Man
         then Aclida_Docgen.Man_Renderer.Render_Man_Tree (D, Options)
         else Aclida_Docgen.Markdown_Renderer.Render_Markdown_Tree (D, Options));
   begin
      Assert (Renderer.Render_Results.Is_Success (R), "the pages render");
      return Renderer.Render_Results.Get_Value (R);
   end Render;

   function Man_Pages (Data : String) return Renderer.Page_Vectors.Vector
   is (Render (Data, Tool_Options));

   function Md_Pages (Data : String) return Renderer.Page_Vectors.Vector
   is (Render (Data, Tool_Options (Opts.Format_Markdown)));

   --  The .TH line of Text ("" when absent).
   function Th_Line (Text : String) return String is
      Start : constant Natural := Pos (Text, NL & ".TH ");
      Stop  : Natural;
   begin
      if Start = 0 then
         return "";
      end if;
      Stop := Ada.Strings.Fixed.Index (Text (Start + 1 .. Text'Last), [1 => NL]);
      return Text (Start + 1 .. (if Stop = 0 then Text'Last else Stop - 1));
   end Th_Line;

   --  The argv of Options.Parse from up to six tokens ("" skips a slot).
   function Args (T1, T2, T3, T4, T5, T6 : String := "") return Opts.Argument_Array is
      Tokens : constant array (1 .. 6) of Unbounded_String :=
        [To_Unbounded_String (T1),
         To_Unbounded_String (T2),
         To_Unbounded_String (T3),
         To_Unbounded_String (T4),
         To_Unbounded_String (T5),
         To_Unbounded_String (T6)];
      Result : Opts.Argument_Array (1 .. 6);
      Last   : Natural := 0;
   begin
      for T of Tokens loop
         if Length (T) > 0 then
            Last := Last + 1;
            Result (Last) := T;
         end if;
      end loop;
      return Result (1 .. Last);
   end Args;

   function Must_Parse (Arguments : Opts.Argument_Array) return Opts.Tool_Options is
      R : constant Opts.Options_Results.Result := Opts.Parse (Arguments);
   begin
      Assert (Opts.Options_Results.Is_Success (R), "the command line must parse");
      return Opts.Options_Results.Get_Value (R);
   end Must_Parse;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Doc_Facts_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Doc_Facts_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Doc_Facts_Test_Case);

   procedure Test_Reader_Members (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Reader_Shape_Errors (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Reader_Tolerated_Content (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Page_Reference_Parser (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Options_Surface (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Section_Precedence (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Header_Precedence (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Man_See_Also_Merge (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Man_Sections (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Man_Suppression (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Markdown_Sections (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Absent_Facts_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Doc_Facts_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Documentation facts (ADR-0035): reader, precedence, man and Markdown sections");
   end Name;

   overriding
   procedure Register_Tests (T : in out Doc_Facts_Test_Case) is
   begin
      Register_Routine (T, Test_Reader_Members'Access, "reader: every documentation fact member is kept");
      Register_Routine (T, Test_Reader_Shape_Errors'Access, "reader: wrong shapes and an out-of-range section fail");
      Register_Routine
        (T, Test_Reader_Tolerated_Content'Access, "reader: unknown members, unknown role, bad reference warned");
      Register_Routine (T, Test_Page_Reference_Parser'Access, "the shared NAME / NAME(S) parser");
      Register_Routine (T, Test_Options_Surface'Access, "options: --section given, new --no-section names, bare refs");
      Register_Routine (T, Test_Section_Precedence'Access, "section: --section > x-aclida-man > default");
      Register_Routine (T, Test_Header_Precedence'Access, ".TH title/source/manual: option > x-aclida-man > derived");
      Register_Routine (T, Test_Man_See_Also_Merge'Access, "man SEE ALSO: dump entries merged, deduped, sorted");
      Register_Routine (T, Test_Man_Sections'Access, "man: FILES .. COPYRIGHT content and order");
      Register_Routine (T, Test_Man_Suppression'Access, "man: each new section is suppressible");
      Register_Routine (T, Test_Markdown_Sections'Access, "Markdown: the same facts, order, License, contact");
      Register_Routine (T, Test_Absent_Facts_Unchanged'Access, "no fact, no change; description never twice");
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Reader
   ---------------------------------------------------------------------------

   --  @relation(REQ-IRJSON-022)
   procedure Test_Reader_Members (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.25
      pragma Unreferenced (T);
      D       : constant Model.Document := Read_Ok (Fixture (Facts => True));
      Root    : constant Model.Command_Ptr := D.Root;
      Install : constant Model.Command_Ptr := Root.all.Subcommands.Element (1);
      Help    : constant Model.Command_Ptr := Root.all.Subcommands.Element (3);
   begin
      Assert (To_String (D.Description) = "Long text of myapp.", "info.description");
      Assert
        (D.License.Present
         and then To_String (D.License.Name) = "MIT License"
         and then To_String (D.License.Identifier) = "MIT"
         and then To_String (D.License.Url) = "https://opensource.org/license/mit",
         "info.license");
      Assert
        (D.Contact.Present
         and then To_String (D.Contact.Name) = "Team"
         and then To_String (D.Contact.Url) = "https://example.org"
         and then To_String (D.Contact.Email) = "team@example.org",
         "info.contact");
      Assert
        (D.Man.Section = 8
         and then To_String (D.Man.Title) = "MYAPP-MAN"
         and then To_String (D.Man.Source) = "MyApp 9"
         and then To_String (D.Man.Manual) = "MyApp Manual",
         "info.x-aclida-man");
      Assert
        (Root.all.See_Also.Length = 4
         and then To_String (Root.all.See_Also.Element (1)) = "zz(5)"
         and then To_String (Root.all.See_Also.Element (3)) = "bad(10)",
         "x-aclida-see-also kept verbatim, registration order (an unparsable entry too)");
      Assert
        (Root.all.Files.Length = 2
         and then To_String (Root.all.Files.Element (1).Path) = "/etc/myapp.conf"
         and then To_String (Root.all.Files.Element (1).Description) = "System configuration"
         and then Length (Root.all.Files.Element (2).Description) = 0,
         "x-aclida-files, description optional");
      Assert
        (Root.all.Standards.Length = 2 and then To_String (Root.all.Standards.Element (2)) = "RFC 3339",
         "x-aclida-standards");
      Assert (To_String (Root.all.Bugs) = "Report bugs upstream.", "x-aclida-bugs");
      Assert (To_String (Root.all.History) = "First released in 2026.", "x-aclida-history");
      Assert
        (Root.all.Custom_Sections.Length = 2
         and then To_String (Root.all.Custom_Sections.Element (1).Title) = "Diagnostics"
         and then To_String (Root.all.Custom_Sections.Element (2).Content) = "No secrets are logged.",
         "x-aclida-custom-sections");
      Assert
        (To_String (Install.all.Bugs) = "Install bug." and then Install.all.See_Also.Length = 1,
         "a sub-command carries its own facts");
      Assert (Length (Install.all.History) = 0 and then Install.all.Files.Is_Empty, "facts are not inherited");
      Assert (To_String (Help.all.Builtin_Role) = "help", "x-aclida-builtin-role");
      Assert (D.Unknown_Member_Warnings.Length = 1, "only the unparsable reference is warned");
      Assert (Root.all.Unknown_X_Count = 0, "the new members are known members, not tolerated extensions");
   end Test_Reader_Members;

   --  @relation(REQ-IRJSON-022)
   procedure Test_Reader_Shape_Errors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.25
      pragma Unreferenced (T);
   begin
      Read_Fails (Small (Info => ", 'description': 3"), "expected a JSON string", "info.description number");
      Read_Fails (Small (Info => ", 'license': 'MIT'"), "expected a JSON object for license", "license string");
      Read_Fails (Small (Info => ", 'license': { 'url': 'u' }"), "license must carry its name", "license nameless");
      Read_Fails (Small (Info => ", 'license': { 'name': true }"), "expected a JSON string", "license.name boolean");
      Read_Fails (Small (Info => ", 'contact': []"), "expected a JSON object for contact", "contact array");
      Read_Fails (Small (Info => ", 'contact': {}"), "a name, a url or an email", "contact empty");
      Read_Fails
        (Small (Info => ", 'x-aclida-man': 'man'"), "expected a JSON object for x-aclida-man", "x-aclida-man string");
      Read_Fails
        (Small (Info => ", 'x-aclida-man': { 'section': 0 }"),
         "x-aclida-man.section must be a man section from 1 to 9",
         "section 0");
      Read_Fails
        (Small (Info => ", 'x-aclida-man': { 'section': 10 }"),
         "x-aclida-man.section must be a man section from 1 to 9",
         "section 10");
      Read_Fails
        (Small (Info => ", 'x-aclida-man': { 'section': -1 }"),
         "x-aclida-man.section must be a man section from 1 to 9",
         "section -1");
      Read_Fails
        (Small (Info => ", 'x-aclida-man': { 'section': '1' }"), "expected a JSON number", "section as a string");
      Read_Fails (Small (Info => ", 'x-aclida-man': { 'title': 1 }"), "expected a JSON string", "man title number");
      Read_Fails
        (Small (Command => ", 'x-aclida-see-also': 'git(1)'"),
         "expected a JSON array for x-aclida-see-also",
         "see-also string");
      Read_Fails (Small (Command => ", 'x-aclida-see-also': [ 1 ]"), "expected a JSON string", "see-also number");
      Read_Fails
        (Small (Command => ", 'x-aclida-files': { 'path': 'p' }"),
         "expected a JSON array for x-aclida-files",
         "files object");
      Read_Fails
        (Small (Command => ", 'x-aclida-files': [ { 'description': 'd' } ]"),
         "a file entry must carry its path",
         "file pathless");
      Read_Fails
        (Small (Command => ", 'x-aclida-files': [ 'p' ]"), "expected a JSON object for a file entry", "file string");
      Read_Fails
        (Small (Command => ", 'x-aclida-standards': [ { 'x': 1 } ]"), "expected a JSON string", "standards object");
      Read_Fails (Small (Command => ", 'x-aclida-bugs': [ 'b' ]"), "expected a JSON string", "bugs array");
      Read_Fails (Small (Command => ", 'x-aclida-history': false"), "expected a JSON string", "history boolean");
      Read_Fails
        (Small (Command => ", 'x-aclida-custom-sections': [ { 'title': 'T' } ]"),
         "must carry its title and its content",
         "custom section without content");
      Read_Fails
        (Small (Command => ", 'x-aclida-custom-sections': { 'title': 'T', 'content': 'C' }"),
         "expected a JSON array for x-aclida-custom-sections",
         "custom sections object");
      Read_Fails (Small (Command => ", 'x-aclida-builtin-role': 1"), "expected a JSON string", "role number");
   end Test_Reader_Shape_Errors;

   --  @relation(REQ-IRJSON-022)
   procedure Test_Reader_Tolerated_Content (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.25
      pragma Unreferenced (T);
      D : constant Model.Document :=
        Read_Ok
          (Small
             (Info    =>
                ", 'license': { 'name': 'L', 'extra': 1, 'x-aclida-future': 2 },"
                & " 'contact': { 'email': 'e@x.org', 'phone': '1' },"
                & " 'x-aclida-man': { 'manual': 'M', 'volume': 'v' }",
              Command => ", 'x-aclida-builtin-role': 'mystery', 'x-aclida-see-also': [ 'ok(1)', 'git()', '' ]"));
   begin
      Assert (Has_Warning (D, "unknown member at $.info.license.extra"), "an unknown license member is warned");
      Assert (not Has_Warning (D, "x-aclida-future"), "an x-aclida-* member is skipped silently");
      Assert (Has_Warning (D, "unknown member at $.info.contact.phone"), "an unknown contact member is warned");
      Assert (Has_Warning (D, "unknown member at $.info.x-aclida-man.volume"), "an unknown man member is warned");
      Assert (To_String (D.Man.Manual) = "M" and then D.Man.Section = 0, "declared man members only");
      Assert (Has_Warning (D, "unknown value ""mystery"""), "an unknown built-in role is warned");
      Assert (To_String (D.Root.all.Builtin_Role) = "mystery", "an unknown built-in role is kept");
      Assert (Has_Warning (D, """git()"""), "an unparsable reference is warned");
      Assert (Has_Warning (D, "x-aclida-see-also[2]"), "the warning names the entry");
      Assert (not Has_Warning (D, """ok(1)"""), "a well-formed reference is not warned");
      Assert (D.Root.all.See_Also.Length = 3, "every reference is kept");
   end Test_Reader_Tolerated_Content;

   --  @relation(REQ-MAN-017)
   procedure Test_Page_Reference_Parser (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.42
      pragma Unreferenced (T);
      Name    : Unbounded_String;
      Section : Model.Declared_Man_Section;
   begin
      Assert
        (Model.Parse_Page_Reference ("git(1)", Name, Section) and then To_String (Name) = "git" and then Section = 1,
         "NAME(S)");
      Assert
        (Model.Parse_Page_Reference ("git", Name, Section) and then To_String (Name) = "git" and then Section = 0,
         "bare NAME: no section");
      Assert (Model.Parse_Page_Reference ("x(09)", Name, Section) and then Section = 9, "leading zero accepted");
      Assert (not Model.Parse_Page_Reference ("", Name, Section), "empty");
      Assert (not Model.Parse_Page_Reference ("(1)", Name, Section), "empty name");
      Assert (not Model.Parse_Page_Reference ("git()", Name, Section), "empty section");
      Assert (not Model.Parse_Page_Reference ("git(1x)", Name, Section), "non-decimal section");
      Assert (not Model.Parse_Page_Reference ("git(0)", Name, Section), "section 0");
      Assert (not Model.Parse_Page_Reference ("git(10)", Name, Section), "section 10");
      Assert
        (not Model.Parse_Page_Reference ("git(99999999999999999999)", Name, Section),
         "a long digit run is rejected, never overflows");
      Assert (not Model.Parse_Page_Reference ("git(1)x", Name, Section), "text after the parenthesis");
   end Test_Page_Reference_Parser;

   ---------------------------------------------------------------------------
   --  aclida-doc options and precedence
   ---------------------------------------------------------------------------

   --  @relation(REQ-MAN-017)
   procedure Test_Options_Surface (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.42
      pragma Unreferenced (T);
      Plain     : constant Opts.Tool_Options := Must_Parse (Args ("--output-dir", "out"));
      Given     : constant Opts.Tool_Options := Must_Parse (Args ("--output-dir", "out", "--section", "1"));
      Suppress  : constant Opts.Tool_Options :=
        Must_Parse
          (Args ("--output-dir", "out", "--no-section", "FILES,STANDARDS,HISTORY,BUGS,CUSTOM_SECTIONS,COPYRIGHT"));
      Bare      : constant Opts.Tool_Options := Must_Parse (Args ("--output-dir", "out", "--see-also", "git"));
      Bare_Sect : constant Opts.Tool_Options :=
        Must_Parse (Args ("--output-dir", "out", "--see-also", "git", "--section", "3"));
      Both      : constant Opts.Tool_Options :=
        Must_Parse (Args ("--output-dir", "out", "--see-also", "git", "--see-also", "git(1)"));
   begin
      Assert (not Plain.Section_Given and then Plain.Section = 1, "no --section: not given, default 1");
      Assert (Given.Section_Given, "--section 1 is given even though it equals the default");
      Assert
        (Suppress.Suppress_Section (Opts.Sec_Files)
         and then Suppress.Suppress_Section (Opts.Sec_Standards)
         and then Suppress.Suppress_Section (Opts.Sec_History)
         and then Suppress.Suppress_Section (Opts.Sec_Bugs)
         and then Suppress.Suppress_Section (Opts.Sec_Custom_Sections)
         and then Suppress.Suppress_Section (Opts.Sec_Copyright)
         and then not Suppress.Suppress_Section (Opts.Sec_Authors),
         "the six new --no-section names");
      Assert
        (Bare.See_Also_Extras.Length = 1 and then Bare.See_Also_Extras.First_Element.Bound_To_Run_Section,
         "a bare --see-also without --section binds to the run's effective section");
      Assert
        (not Bare_Sect.See_Also_Extras.First_Element.Bound_To_Run_Section
         and then Bare_Sect.See_Also_Extras.First_Element.Section = 3,
         "with --section, a bare --see-also is resolved at parse time");
      Assert
        (Both.See_Also_Extras.Length = 1 and then not Both.See_Also_Extras.First_Element.Bound_To_Run_Section,
         "an explicit duplicate makes the kept entry explicit");
   end Test_Options_Surface;

   --  @relation(REQ-MAN-017)
   procedure Test_Section_Precedence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.42
      pragma Unreferenced (T);
      Facts   : constant String := Fixture (Facts => True);
      No_Man  : constant String := Fixture (Facts => True, Man => False);
      Default : constant Opts.Tool_Options := Tool_Options;
      Given   : Opts.Tool_Options := Tool_Options;
   begin
      Given.Section := 3;
      Given.Section_Given := True;

      Assert
        (Aclida_Docgen.Man_Renderer.Effective_Section (Read_Ok (Facts), Default) = 8,
         "the dump's section wins over the default");
      Assert
        (Aclida_Docgen.Man_Renderer.Effective_Section (Read_Ok (Facts), Given) = 3,
         "an explicit --section wins over the dump");
      Assert
        (Aclida_Docgen.Man_Renderer.Effective_Section (Read_Ok (No_Man), Default) = 1, "no declaration: the default");

      declare
         Pages   : constant Renderer.Page_Vectors.Vector := Render (Facts, Default);
         Install : constant String := Page (Pages, "myapp-install.8");
      begin
         Assert (Page (Pages, "myapp.8")'Length > 0 and then Install'Length > 0, "the dump section names the files");
         Assert (Has (Th_Line (Install), " 8 ""2026-09-24"""), ".TH carries the dump section");
         Assert
           (Has (Install, ".BR apt (8), myapp (8), myapp\-help (8), myapp\-remove (8)" & NL),
            "same-run references use the dump section");
      end;
      declare
         Pages   : constant Renderer.Page_Vectors.Vector := Render (Facts, Given);
         Install : constant String := Page (Pages, "myapp-install.3");
      begin
         Assert (Install'Length > 0, "--section names the files");
         Assert (Has (Th_Line (Install), " 3 ""2026-09-24"""), ".TH carries --section");
         Assert
           (Has (Install, ".BR apt (8), myapp (3), myapp\-help (3), myapp\-remove (3)" & NL),
            "same-run references use --section; a declared section is kept");
      end;
      Assert (Page (Render (No_Man, Default), "myapp.1")'Length > 0, "no declaration: section 1");
   end Test_Section_Precedence;

   --  @relation(REQ-MAN-017)
   procedure Test_Header_Precedence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.42
      pragma Unreferenced (T);
      Facts     : constant String := Fixture (Facts => True);
      No_Man    : constant String := Fixture (Facts => True, Man => False);
      Overrides : Opts.Tool_Options := Tool_Options;
   begin
      declare
         Pages : constant Renderer.Page_Vectors.Vector := Render (Facts, Tool_Options);
      begin
         Assert
           (Th_Line (Page (Pages, "myapp.8")) = ".TH MYAPP-MAN 8 ""2026-09-24"" ""MyApp 9"" ""MyApp Manual""",
            "root .TH: the dump's title, source and manual; got " & Th_Line (Page (Pages, "myapp.8")));
         Assert
           (Th_Line (Page (Pages, "myapp-install.8"))
            = ".TH MYAPP-INSTALL 8 ""2026-09-24"" ""MyApp 9"" ""MyApp Manual""",
            "sub-command .TH: the derived title (the dump title is the root page's), the dump source and manual;"
            & " got "
            & Th_Line (Page (Pages, "myapp-install.8")));
      end;

      Overrides.Title_Override := To_Unbounded_String ("CLI-T");
      Overrides.Source_Override := To_Unbounded_String ("CLI Source");
      Overrides.Manual_Override := To_Unbounded_String ("CLI Manual");
      declare
         Pages : constant Renderer.Page_Vectors.Vector := Render (Facts, Overrides);
      begin
         Assert
           (Has (Th_Line (Page (Pages, "myapp.8")), """CLI Source"" ""CLI Manual""")
            and then Has (Th_Line (Page (Pages, "myapp.8")), "CLI"),
            "the options win over the dump; got " & Th_Line (Page (Pages, "myapp.8")));
         Assert (not Has (Page (Pages, "myapp.8"), "MyApp Manual"), "the dump manual is overridden");
      end;

      declare
         Pages : constant Renderer.Page_Vectors.Vector := Render (No_Man, Tool_Options);
      begin
         Assert
           (Th_Line (Page (Pages, "myapp.1")) = ".TH MYAPP 1 ""2026-09-24"" ""myapp 1.0"" ""myapp""",
            "no declaration: the derived defaults; got " & Th_Line (Page (Pages, "myapp.1")));
      end;
   end Test_Header_Precedence;

   ---------------------------------------------------------------------------
   --  Man rendering
   ---------------------------------------------------------------------------

   --  @relation(REQ-MAN-017)
   procedure Test_Man_See_Also_Merge (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.42
      pragma Unreferenced (T);
      Facts   : constant String := Fixture (Facts => True);
      Options : Opts.Tool_Options := Tool_Options;
   begin
      declare
         Root : constant String := Page (Render (Facts, Options), "myapp.8");
      begin
         Assert
           (Has (Root, ".SH SEE ALSO" & NL & ".BR bad(10) , git , git (1), zz (5)" & NL),
            "sorted; a dump name without a section stays bare (section 0), distinct from git(1); an unparsable"
            & " entry is a bare name; each entry keeps its own section (the last too); got "
            & Root);
      end;

      --  --see-also extras: a bare one binds to the dump section, an
      --  explicit duplicate of a dump entry collapses.
      Options.See_Also_Extras.Append
        (Opts.Page_Reference'(Name => To_Unbounded_String ("ssh"), Section => 1, Bound_To_Run_Section => True));
      Options.See_Also_Extras.Append
        (Opts.Page_Reference'(Name => To_Unbounded_String ("zz"), Section => 5, Bound_To_Run_Section => False));
      Options.See_Also_Extras.Append
        (Opts.Page_Reference'(Name => To_Unbounded_String ("git"), Section => 8, Bound_To_Run_Section => False));
      declare
         Root : constant String := Page (Render (Facts, Options), "myapp.8");
      begin
         Assert
           (Has (Root, ".BR bad(10) , git , git (1), git (8), ssh (8), zz (5)" & NL),
            "extras merged with the dump entries, deduplicated by name+section; a bare --see-also binds to the"
            & " run's section, a bare dump entry does not; got "
            & Root);
      end;

      --  A name with a space is one quoted .BR argument (no section).  A bare
      --  dump name and the same name with a section are two entries; the same
      --  bare name twice is one.
      declare
         Root  : constant String :=
           Page (Man_Pages (Small (Command => ", 'x-aclida-see-also': [ 'two words', 'a(2)' ]")), "app.1");
         Twice : constant String :=
           Page (Man_Pages (Small (Command => ", 'x-aclida-see-also': [ 'git', 'git(1)', 'git', 'git(1)' ]")), "app.1");
      begin
         Assert (Has (Root, ".BR a (2), ""two words""" & NL), "a spaced bare name is quoted; got " & Root);
         Assert (Has (Twice, ".BR git , git (1)" & NL), "bare git and git(1) are distinct, each once; got " & Twice);
         Assert
           (Has (Page (Man_Pages (Small (Command => ", 'x-aclida-see-also': [ 'zz(0)' ]")), "app.1"), ".BR zz(0)" & NL),
            "an unparsable last entry has no roman tail");
      end;
   end Test_Man_See_Also_Merge;

   --  @relation(REQ-MAN-017)
   procedure Test_Man_Sections (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.42
      pragma Unreferenced (T);
      Pages   : constant Renderer.Page_Vectors.Vector := Man_Pages (Fixture (Facts => True));
      Root    : constant String := Page (Pages, "myapp.8");
      Install : constant String := Page (Pages, "myapp-install.8");
   begin
      Assert
        (Has
           (Root,
            ".SH FILES"
            & NL
            & ".TP"
            & NL
            & "\fI/etc/myapp.conf\fR"
            & NL
            & "System configuration"
            & NL
            & ".TP"
            & NL
            & "\fI~/.myapprc\fR"
            & NL
            & ".SH EXAMPLES"),
         "FILES: .TP, italic path, description body");
      Assert
        (Has (Root, ".SH STANDARDS" & NL & "POSIX.1\-2017" & NL & ".PP" & NL & "RFC 3339" & NL),
         "STANDARDS: one paragraph per entry");
      Assert (Has (Root, ".SH HISTORY" & NL & "First released in 2026." & NL), "HISTORY");
      Assert (Has (Root, ".SH BUGS" & NL & "Report bugs upstream." & NL), "BUGS");
      Assert
        (Has (Root, ".SH ""DIAGNOSTICS""" & NL & "Errors go to stderr." & NL),
         "a custom section: its title upper-cased");
      Assert (Has (Root, ".SH ""SECURITY""" & NL & "No secrets are logged." & NL), "custom sections in order");
      Assert
        (Has
           (Root,
            ".SH AUTHORS" & NL & "Ann" & NL & ".PP" & NL & "Contact: Team <team@example.org>, <https://example.org>"),
         "the contact closes AUTHORS");
      Assert
        (Has (Root, ".SH COPYRIGHT" & NL & "License: MIT License (MIT), <https://opensource.org/license/mit>" & NL),
         "COPYRIGHT: the license");
      Assert
        (In_Order (Root, ".SH ENVIRONMENT", ".SH FILES", ".SH EXAMPLES", ".SH EXIT STATUS", ".SH STANDARDS")
         or else In_Order (Root, ".SH FILES", ".SH EXAMPLES", ".SH EXIT STATUS", ".SH STANDARDS", ".SH HISTORY"),
         "FILES after ENVIRONMENT, STANDARDS after EXIT STATUS");
      Assert
        (In_Order
           (Root, ".SH STANDARDS", ".SH HISTORY", ".SH NOTES", ".SH BUGS", ".SH ""DIAGNOSTICS""", ".SH ""SECURITY"""),
         "HISTORY, NOTES, BUGS, custom sections");
      Assert
        (In_Order (Root, ".SH ""SECURITY""", ".SH METADATA", ".SH AUTHORS", ".SH COPYRIGHT", ".SH SEE ALSO"),
         "custom sections, METADATA, AUTHORS, COPYRIGHT, SEE ALSO");
      Assert (Count (Root, "Long text of myapp.") = 1, "info.description is not rendered a second time");

      Assert (Has (Install, ".SH BUGS" & NL & "Install bug." & NL), "a sub-command page shows its own facts");
      Assert
        (not Has (Install, ".SH FILES")
         and then not Has (Install, ".SH STANDARDS")
         and then not Has (Install, ".SH HISTORY")
         and then not Has (Install, "DIAGNOSTICS"),
         "the root's facts are not inherited");
      Assert
        (not Has (Install, ".SH COPYRIGHT") and then not Has (Install, "Contact:"),
         "license and contact: root page only");
      Assert
        (Has
           (Page (Man_Pages (Small (Info => ", 'contact': { 'email': 'e@x.org' }")), "app.1"),
            ".SH AUTHORS" & NL & "Contact: <e@x.org>" & NL),
         "a contact alone opens AUTHORS");
   end Test_Man_Sections;

   --  @relation(REQ-MAN-017)
   procedure Test_Man_Suppression (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.42
      pragma Unreferenced (T);
      Facts : constant String := Fixture (Facts => True);

      function Root_Without (Section : Opts.Optional_Section) return String is
         Options : Opts.Tool_Options := Tool_Options;
      begin
         Options.Suppress_Section (Section) := True;
         return Page (Render (Facts, Options), "myapp.8");
      end Root_Without;

      procedure Check (Section : Opts.Optional_Section; Heading : String) is
         Root : constant String := Root_Without (Section);
      begin
         Assert (not Has (Root, Heading), Heading & " suppressed");
         Assert (Has (Root, ".SH SEE ALSO") and then Has (Root, ".SH METADATA"), "the other sections stay");
      end Check;
   begin
      Check (Opts.Sec_Files, ".SH FILES");
      Check (Opts.Sec_Standards, ".SH STANDARDS");
      Check (Opts.Sec_History, ".SH HISTORY");
      Check (Opts.Sec_Bugs, ".SH BUGS");
      Check (Opts.Sec_Copyright, ".SH COPYRIGHT");
      declare
         Root : constant String := Root_Without (Opts.Sec_Custom_Sections);
      begin
         Assert (not Has (Root, "DIAGNOSTICS") and then not Has (Root, "SECURITY"), "every custom section suppressed");
         Assert (Has (Root, ".SH BUGS"), "BUGS stays");
      end;
      Assert (not Has (Root_Without (Opts.Sec_Authors), "Contact:"), "the contact belongs to AUTHORS");
   end Test_Man_Suppression;

   ---------------------------------------------------------------------------
   --  Markdown rendering
   ---------------------------------------------------------------------------

   --  @relation(REQ-MKDN-013)
   procedure Test_Markdown_Sections (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_23_markdown_docs.64
      pragma Unreferenced (T);
      Pages   : constant Renderer.Page_Vectors.Vector := Md_Pages (Fixture (Facts => True));
      Root    : constant String := Page (Pages, "myapp.md");
      Install : constant String := Page (Pages, "myapp-install.md");
   begin
      Assert (Root'Length > 0 and then Install'Length > 0, "x-aclida-man does not affect Markdown filenames");
      Assert (not Has (Root, "MyApp Manual") and then not Has (Root, "MYAPP-MAN"), "x-aclida-man is man-only");
      Assert
        (Has (Root, "Authors: Ann" & NL & NL & "Contact: Team <team@example.org>, <https://example.org>" & NL),
         "the contact follows the authors, email and URL as autolinks");
      Assert
        (Has (Root, "## Files" & NL & NL & "- `/etc/myapp.conf`: System configuration" & NL & "- `~/.myapprc`" & NL),
         "Files: a list of code-span paths");
      Assert (Has (Root, "## Standards" & NL & NL & "POSIX.1-2017" & NL & NL & "RFC 3339" & NL), "Standards");
      Assert (Has (Root, "## History" & NL & NL & "First released in 2026." & NL), "History");
      Assert (Has (Root, "## Bugs" & NL & NL & "Report bugs upstream." & NL), "Bugs");
      Assert
        (Has (Root, "## Diagnostics" & NL & NL & "Errors go to stderr." & NL), "a custom section, title as declared");
      Assert
        (Has (Root, "## License" & NL & NL & "MIT License (`MIT`), <https://opensource.org/license/mit>" & NL),
         "License: name, identifier, URL");
      Assert
        (Has (Root, "## See also" & NL & NL & "- `zz(5)`" & NL & "- `git`" & NL & "- `bad(10)`" & NL & "- `git(1)`"),
         "the root page lists its dump references verbatim, in dump order");
      Assert
        (In_Order (Root, "## Environment", "## Files", "## Examples", "## Exit status", "## Standards", "## History")
         or else In_Order (Root, "## Files", "## Examples", "## Exit status", "## Standards", "## History"),
         "Files before Examples, Standards and History after Exit status");
      Assert
        (In_Order (Root, "## History", "## Notes", "## Bugs", "## Diagnostics", "## SECURITY", "## Metadata"),
         "Notes, Bugs, custom sections, Metadata");
      Assert (In_Order (Root, "## Metadata", "## License", "## See also"), "License before See also");
      Assert (Count (Root, "Long text of myapp.") = 1, "info.description is not rendered a second time");

      Assert (Has (Install, "## Bugs" & NL & NL & "Install bug." & NL), "a sub-command page shows its own facts");
      Assert
        (Has
           (Install,
            "- [`myapp remove`](myapp-remove.md)" & NL & "- [`myapp help`](myapp-help.md)" & NL & "- `apt(8)`"),
         "the dump references follow the parent and sibling links");
      Assert
        (not Has (Install, "## License") and then not Has (Install, "Contact:") and then not Has (Install, "## Files"),
         "license and contact: root page only; facts not inherited");
   end Test_Markdown_Sections;

   ---------------------------------------------------------------------------
   --  Byte identity without facts
   ---------------------------------------------------------------------------

   --  @relation(REQ-MAN-017)
   --  @relation(REQ-MKDN-013)
   procedure Test_Absent_Facts_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.42 llr_23_markdown_docs.64
      pragma Unreferenced (T);
      Without : constant String := Fixture (Facts => False);
      --  The facts that render nothing: info.description equal to the
      --  root long description, a built-in role.
      Silent  : constant String :=
        Q
          ("{ 'opencli': '0.1', 'schema': 'aclida-2',"
           & " 'info': { 'title': 'myapp', 'version': '1.0', 'x-aclida-authors': [ 'Ann' ],"
           & " 'x-aclida-epilogue': 'Epilogue text.', 'description': 'Long text of myapp.' },"
           & " 'command': { 'name': 'myapp', 'description': 'My app',"
           & " 'x-aclida-long-description': 'Long text of myapp.',"
           & " 'x-aclida-examples': [ { 'command': 'myapp install x', 'description': 'Install x' } ],"
           & " 'exitCodes': [ { 'code': 0, 'description': 'Success' } ],"
           & " 'metadata': [ { 'name': 'homepage', 'value': 'https://example.org' } ]"
           & ", 'commands': ["
           & " { 'name': 'install', 'description': 'Install' },"
           & " { 'name': 'remove', 'description': 'Remove' },"
           & " { 'name': 'help', 'description': 'Help', 'x-aclida-builtin': true, 'x-aclida-builtin-role': 'help'"
           & " } ] } }");

      procedure Same (Format : Opts.Output_Format) is
         A : constant Renderer.Page_Vectors.Vector := Render (Without, Tool_Options (Format));
         B : constant Renderer.Page_Vectors.Vector := Render (Silent, Tool_Options (Format));
      begin
         Assert (A.Length = B.Length, "same page set");
         for I in A.First_Index .. A.Last_Index loop
            Assert
              (A.Element (I).Filename = B.Element (I).Filename
               and then A.Element (I).Body_Text = B.Element (I).Body_Text,
               "byte-identical page " & To_String (A.Element (I).Filename));
         end loop;
      end Same;
   begin
      Same (Opts.Format_Man);
      Same (Opts.Format_Markdown);
      declare
         Root : constant String := Page (Man_Pages (Without), "myapp.1");
      begin
         Assert
           (not Has (Root, ".SH FILES")
            and then not Has (Root, ".SH STANDARDS")
            and then not Has (Root, ".SH HISTORY")
            and then not Has (Root, ".SH BUGS")
            and then not Has (Root, ".SH COPYRIGHT")
            and then not Has (Root, ".SH SEE ALSO")
            and then not Has (Root, "Contact:"),
            "no fact, no section");
      end;
      --  info.description alone (no root long description) is the root
      --  page description.
      Assert
        (Has
           (Page (Man_Pages (Small (Info => ", 'description': 'Only in info.'")), "app.1"),
            ".SH DESCRIPTION" & NL & "Only in info." & NL),
         "info.description is the fallback of the root description");
   end Test_Absent_Facts_Unchanged;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Doc_Facts_Test_Case));
      return Result;
   end Suite;

end Aclida_Docgen_Doc_Facts_Tests;
