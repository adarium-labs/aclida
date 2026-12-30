-------------------------------------------------------------------------------
--  Aclida_Doc_Facts_Tests - Documentation facts in the Command IR (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-DOCF-001) @relation(FUNC-DOCF-002) @relation(FUNC-DOCF-003)
--    @relation(FUNC-DOCF-004) @relation(REQ-IRJSON-022)

with Ada.Assertions;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida.CLI.Command.Serialization;
with Aclida.CLI.I18n;

with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Doc_Facts_Tests is

   use type Root.Exit_Code;

   function Has (Text : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (Text, Pattern) > 0);

   function Pos (Text : String; Pattern : String; From : Positive := 1) return Natural
   is (if From > Text'Last
       then 0
       else Ada.Strings.Fixed.Index (Text (Positive'Max (From, Text'First) .. Text'Last), Pattern));

   function Count (Text : String; Pattern : String) return Natural
   is (Ada.Strings.Fixed.Count (Text, Pattern));

   --  From Anchor to the next Until_Pattern after it ("" when Anchor is absent).
   function Slice (Text : String; Anchor : String; Until_Pattern : String) return String is
      Start : constant Natural := Pos (Text, Anchor);
      Next  : Natural;
   begin
      if Start = 0 then
         return "";
      end if;
      Next := Pos (Text, Until_Pattern, Start + Anchor'Length);
      return Text (Start .. (if Next = 0 then Text'Last else Next - 1));
   end Slice;

   function Dump_Of (App : Root.Root_Command_Access) return String is
      R : constant Aclida_Integration_Support.Captured_Run :=
        Aclida_Integration_Support.Run_Captured (App, "__dump-registry");
   begin
      Assert (R.Code = Root.Exit_Success, "__dump-registry exits 0: " & R.Stderr);
      return R.Stdout;
   end Dump_Of;

   --  The info object of a dump (up to the conventions member).
   function Info_Of (Text : String) return String
   is (Slice (Text, """info"": {", """conventions"": {"));

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Doc_Facts_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Doc_Facts_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Doc_Facts_Test);
   overriding
   procedure Tear_Down (T : in out Doc_Facts_Test);

   overriding
   function Name (T : Doc_Facts_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Documentation facts in the Command IR (ADR-0035)");
   end Name;

   overriding
   procedure Tear_Down (T : in out Doc_Facts_Test) is
      pragma Unreferenced (T);
   begin
      Aclida.CLI.I18n.Deactivate;
      Reset_Spies;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  info facts
   ---------------------------------------------------------------------------

   --  @relation(FUNC-DOCF-001) @relation(FUNC-DOCF-002) @relation(FUNC-DOCF-004)
   procedure Test_Info_Facts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_14_doc_facts.1 llr_14_doc_facts.2 llr_14_doc_facts.4
      pragma Unreferenced (T);
      Bare : constant Root.Root_Command_Access := New_App;
      App  : constant Root.Root_Command_Access := New_App;
   begin
      Root.Set_Long_Description (App, "A longer text.");
      Root.Set_License (App, "Apache License 2.0", Identifier => "Apache-2.0");
      Root.Set_Contact (App, Email => "team@example.com");
      Root.Set_Man_Section (App, 8);
      Root.Set_Man_Manual (App, "Admin Manual");
      declare
         Info      : constant String := Info_Of (Dump_Of (App));
         Bare_Info : constant String := Info_Of (Dump_Of (Bare));
      begin
         Assert (Has (Info, """description"": ""A longer text."""), "info.description: " & Info);
         Assert
           (Pos (Info, """summary""") < Pos (Info, """description""")
            and then Pos (Info, """description""") < Pos (Info, """version"""),
            "description sits between summary and version");
         Assert
           (Has (Info, """license"": {")
            and then Has (Info, """name"": ""Apache License 2.0""")
            and then Has (Info, """identifier"": ""Apache-2.0""")
            and then not Has (Slice (Info, """license"": {", "}"), """url"""),
            "the declared license members only: " & Info);
         Assert
           (Has (Slice (Info, """contact"": {", "}"), """email"": ""team@example.com""")
            and then not Has (Slice (Info, """contact"": {", "}"), """name"""),
            "the declared contact members only: " & Info);
         Assert
           (Has (Slice (Info, """x-aclida-man"": {", "}"), """section"": 8")
            and then Has (Slice (Info, """x-aclida-man"": {", "}"), """manual"": ""Admin Manual""")
            and then not Has (Slice (Info, """x-aclida-man"": {", "}"), """title"""),
            "the declared man defaults only: " & Info);
         Assert
           (not Has (Bare_Info, """license""")
            and then not Has (Bare_Info, """contact""")
            and then not Has (Bare_Info, """x-aclida-man""")
            and then not Has (Bare_Info, """description"""),
            "nothing is invented: " & Bare_Info);
      end;
   end Test_Info_Facts;

   ---------------------------------------------------------------------------
   --  Per-command facts
   ---------------------------------------------------------------------------

   --  @relation(FUNC-DOCF-003)
   procedure Test_Command_Facts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_14_doc_facts.3
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Sub_Id  : constant Cmd.Command_Id := Add_Sub (App, "install", Sub_Handler'Access);
      Root_Id : constant Cmd.Command_Id := Root.Get_Command_Id (App);
   begin
      Root.Add_See_Also (App, Root_Id, "aclida", 7);
      Root.Add_See_Also (App, Root_Id, "git");
      Root.Add_File (App, Root_Id, "/etc/app.conf", "Configuration");
      Root.Add_File (App, Root_Id, "/var/lib/app");
      Root.Add_Standard (App, Root_Id, "POSIX.1-2017 utility syntax.");
      Root.Add_Custom_Section (App, Root_Id, "DIAGNOSTICS", "Errors point at the argument.");
      Root.Set_Bugs (App, Sub_Id, "First text.");
      Root.Set_Bugs (App, Sub_Id, "Report bugs upstream.");
      Root.Set_History (App, Sub_Id, "Appeared in 0.1.");
      declare
         Text     : constant String := Dump_Of (App);
         Install  : constant String := Slice (Text, """name"": ""install""", """name"": ""help""");
         Root_End : constant String := Slice (Text, """x-aclida-see-also""", """x-aclida-constraints""");
      begin
         Assert
           (Has (Root_End, """aclida(7)""")
            and then Has (Root_End, """git""")
            and then Pos (Root_End, """aclida(7)""") < Pos (Root_End, """git"""),
            "see-also: name(section) or name, registration order: " & Root_End);
         Assert
           (Has (Root_End, """path"": ""/etc/app.conf""")
            and then Has (Root_End, """description"": ""Configuration""")
            and then Has (Root_End, """path"": ""/var/lib/app"""),
            "files: {path, description?}: " & Root_End);
         Assert
           (Count (Slice (Root_End, """path"": ""/var/lib/app""", "}"), """description""") = 0,
            "a file without description has none");
         Assert (Has (Root_End, """POSIX.1-2017 utility syntax."""), "standards: " & Root_End);
         Assert
           (Has (Root_End, """title"": ""DIAGNOSTICS""")
            and then Has (Root_End, """content"": ""Errors point at the argument."""),
            "custom sections: {title, content}: " & Root_End);
         Assert
           (Has (Install, """x-aclida-bugs"": ""Report bugs upstream.""")
            and then not Has (Install, "First text.")
            and then Count (Text, """x-aclida-bugs""") = 1,
            "a second Set_Bugs replaces the first, on install only: " & Install);
         Assert (Has (Install, """x-aclida-history"": ""Appeared in 0.1."""), "history on install: " & Install);
         Assert
           (not Has (Install, "x-aclida-see-also") and then not Has (Install, "x-aclida-files"),
            "the root facts stay on the root node: " & Install);
         Assert
           (Pos (Text, """x-aclida-see-also""") < Pos (Text, """x-aclida-files""")
            and then Pos (Text, """x-aclida-files""") < Pos (Text, """x-aclida-standards""")
            and then Pos (Text, """x-aclida-standards""") < Pos (Text, """x-aclida-custom-sections"""),
            "member order: see-also, files, standards, custom sections");
      end;
   end Test_Command_Facts;

   --  @relation(FUNC-DOCF-001) @relation(FUNC-DOCF-003)
   procedure Test_Non_ASCII_Facts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_14_doc_facts.1 llr_14_doc_facts.3
      pragma Unreferenced (T);
      Cafe    : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & " "
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      --  The dump escapes all non-ASCII (U+00E9, U+2713): the escapes prove the code points.
      Json    : constant String := "caf\u00e9 \u2713";
      App     : constant Root.Root_Command_Access := New_App;
      Root_Id : constant Cmd.Command_Id := Root.Get_Command_Id (App);

      procedure Check (Dump : String; Expected : String) is
      begin
         Assert (Has (Dump, Expected), "dump carries the exact bytes of: " & Expected);
      end Check;
   begin
      Root.Set_License (App, Cafe & " licence");
      Root.Set_Man_Title (App, Cafe & " title");
      Root.Add_See_Also (App, Root_Id, Cafe & "(1)");
      Root.Add_File (App, Root_Id, "/etc/" & Cafe, Cafe & " file");
      Root.Add_Standard (App, Root_Id, Cafe & " standard");
      Root.Set_Bugs (App, Root_Id, Cafe & " bugs");
      Root.Set_History (App, Root_Id, Cafe & " history");
      Root.Add_Custom_Section (App, Root_Id, "SECTION", Cafe & " content");
      declare
         Dump : constant String := Dump_Of (App);
      begin
         Check (Dump, Json & " licence");
         Check (Dump, Json & " title");
         Check (Dump, Json & "(1)");
         Check (Dump, "/etc/" & Json);
         Check (Dump, Json & " file");
         Check (Dump, Json & " standard");
         Check (Dump, Json & " bugs");
         Check (Dump, Json & " history");
         Check (Dump, Json & " content");
      end;
   end Test_Non_ASCII_Facts;

   --  @relation(FUNC-DOCF-004)
   procedure Test_Builtin_Roles (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_14_doc_facts.4
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      --  The built-in help/version commands exist on a root that declares an
      --  application sub-command (W5-Q1, llr_1_cmd.13/.14).
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "install", Sub_Handler'Access);
      pragma Unreferenced (Sub_Id);
      Text   : constant String := Dump_Of (App);
   begin
      Assert
        (Has (Text, """x-aclida-builtin-role"": ""help""")
         and then Has (Text, """x-aclida-builtin-role"": ""version""")
         and then Has (Text, """x-aclida-builtin-role"": ""completion""")
         and then Has (Text, """x-aclida-builtin-role"": ""complete"""),
         "the entry-point roles of the built-in commands: " & Text);
      Assert
        (Has (Slice (Text, """name"": ""completion""", """x-aclida-builtin-role"""), """x-aclida-builtin"": true"),
         "the role follows the built-in marker");
   end Test_Builtin_Roles;

   --  Follow-up D review (llr_1_cmd.15): a sub-command -h declared after the
   --  first Run does not move the root's built-in help spelling in the
   --  Command IR.
   procedure Test_Builtin_Help_Spelling_Per_Level (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Deploy  : constant Cmd.Command_Id := Add_Sub (App, "deploy", Sub_Handler'Access);
      Host    : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "host", Short_Name => 'h', Description => "Host");
      Verbose : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "verbose", Short_Name => 'V', Description => "Verbose");
   begin
      Root.Clear_Translation_Function (App);
      Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "run 1 must succeed");
      Root.Add_Flag (App, Deploy, Host);
      Root.Add_Flag (App, Verbose);
      declare
         Text           : constant String := Dump_Of (App);
         Help_Object    : constant String := Slice (Text, """name"": ""--help""", "}");
         Version_Object : constant String := Slice (Text, """name"": ""--version""", "}");
      begin
         Assert (Has (Help_Object, """-h"""), "the root built-in help keeps -h, got [" & Help_Object & "]");
         Assert (not Has (Help_Object, """-?"""), "the root built-in help is not the fallback");
         --  The root declared -V: the built-in version is long-only in the IR.
         Assert
           (not Has (Version_Object, """-V"""), "the root built-in version is long-only, got [" & Version_Object & "]");
      end;
   end Test_Builtin_Help_Spelling_Per_Level;

   ---------------------------------------------------------------------------
   --  Preconditions and help
   ---------------------------------------------------------------------------

   Pre_App : Root.Root_Command_Access;

   procedure Empty_License is
   begin
      Root.Set_License (Pre_App, "");
   end Empty_License;

   procedure Empty_Contact is
   begin
      Root.Set_Contact (Pre_App);
   end Empty_Contact;

   procedure Unknown_Command is
   begin
      Root.Add_File (Pre_App, Cmd.Command_Id'Last, "/etc/x");
   end Unknown_Command;

   procedure Empty_Section_Content is
   begin
      Root.Add_Custom_Section (Pre_App, Root.Get_Command_Id (Pre_App), "NOTES", "");
   end Empty_Section_Content;

   generic
      with procedure Register;
   function Precondition_Message return String;

   function Precondition_Message return String is
   begin
      Register;
      return "";
   exception
      when E : Ada.Assertions.Assertion_Error =>
         return Ada.Exceptions.Exception_Message (E);
   end Precondition_Message;

   function License_Message is new Precondition_Message (Empty_License);
   function Contact_Message is new Precondition_Message (Empty_Contact);
   function Unknown_Message is new Precondition_Message (Unknown_Command);
   function Content_Message is new Precondition_Message (Empty_Section_Content);

   --  @relation(FUNC-DOCF-001) @relation(FUNC-DOCF-003)
   procedure Test_Preconditions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_14_doc_facts.1 llr_14_doc_facts.3
      pragma Unreferenced (T);
   begin
      Pre_App := New_App;
      Assert (Has (License_Message, "Set_License: the license name is empty"), "empty license name");
      Assert (Has (Contact_Message, "Set_Contact: no contact fact"), "empty contact");
      Assert (Has (Unknown_Message, "Add_File: unknown Command_Id"), "unknown command");
      Assert (Has (Content_Message, "Add_Custom_Section: empty content"), "empty section content");
   end Test_Preconditions;

   --  The documentation fact budget: Max_Doc_Facts facts in all, then the adders refuse and the single-valued
   --  setters still replace.
   --  @relation(FUNC-DOCF-003)
   procedure Test_Doc_Fact_Capacity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_14_doc_facts.3, llr_14_doc_facts.5, llr_14_doc_facts.6, llr_14_doc_facts.7
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Root_Id  : constant Cmd.Command_Id := Root.Get_Command_Id (App);
      Sub_Id   : constant Cmd.Command_Id := Add_Sub (App, "install", Sub_Handler'Access);
      --  A command whose bugs text is the one the root receives at full budget.
      Other_Id : constant Cmd.Command_Id := Add_Sub (App, "other", Sub_Handler'Access);
      Bugs     : constant Aclida.CLI.Command.Serialization.Doc_Fact_Kind := Aclida.CLI.Command.Serialization.Fact_Bugs;
      History  : constant Aclida.CLI.Command.Serialization.Doc_Fact_Kind :=
        Aclida.CLI.Command.Serialization.Fact_History;
      Before   : Natural;

      --  A call refused at full budget: the capacity condition is false before the call (the budget is full and,
      --  for a single-valued setter, the command holds no fact of the kind), and nothing changed after it.
      procedure Refused
        (Name  : String;
         Add   : not null access procedure;
         Id    : Cmd.Command_Id;
         Kind  : Aclida.CLI.Command.Serialization.Doc_Fact_Kind;
         Keyed : Boolean)
      is
         Key_Before : constant Natural := Root.Doc_Fact_Count (App, Id, Kind);

         --  The count of each kind for each command of the scenario.
         type Command_Index is range 1 .. 3;
         Commands : constant array (Command_Index) of Cmd.Command_Id := [Root_Id, Sub_Id, Other_Id];
         type Count_Table is array (Command_Index, Aclida.CLI.Command.Serialization.Doc_Fact_Kind) of Natural;

         function Counts return Count_Table is
         begin
            return Result : Count_Table do
               for C in Command_Index loop
                  for K in Aclida.CLI.Command.Serialization.Doc_Fact_Kind loop
                     Result (C, K) := Root.Doc_Fact_Count (App, Commands (C), K);
                  end loop;
               end loop;
            end return;
         end Counts;

         Kinds_Before : constant Count_Table := Counts;
      begin
         Assert (Root.Doc_Fact_Count (App) = Root.Max_Doc_Facts, Name & ": the budget is full before the call");
         Assert (not Keyed or else Key_Before = 0, Name & ": no replaceable fact before the call");
         begin
            Add.all;
            Assert (False, Name & " past Max_Doc_Facts must fail the precondition");
         exception
            when Ada.Assertions.Assertion_Error =>
               null;
         end;
         Assert (Root.Doc_Fact_Count (App) = Root.Max_Doc_Facts, Name & ": the total is unchanged after the refusal");
         Assert (Root.Doc_Fact_Count (App, Id, Kind) = Key_Before, Name & ": the keyed count is unchanged");
         Assert (Counts = Kinds_Before, Name & ": the count of each kind of each command is unchanged");
      end Refused;

      procedure See_Also is
      begin
         Root.Add_See_Also (App, Root_Id, "page", 1);
      end See_Also;

      procedure File is
      begin
         Root.Add_File (App, Root_Id, "/etc/app.conf");
      end File;

      procedure Standard_Text is
      begin
         Root.Add_Standard (App, Root_Id, "POSIX.1-2017");
      end Standard_Text;

      procedure Section is
      begin
         Root.Add_Custom_Section (App, Root_Id, "NOTES", "text");
      end Section;

      procedure Sub_Bugs is
      begin
         Root.Set_Bugs (App, Sub_Id, "text");
      end Sub_Bugs;

      procedure Sub_History is
      begin
         Root.Set_History (App, Sub_Id, "text");
      end Sub_History;

      --  A call at full budget that also breaks a named check (unknown Command_Id or empty text): the named
      --  message is the one raised, whatever the number of facts held (llr_14_doc_facts.3).
      function Message_Of (Add : not null access procedure) return String is
      begin
         Add.all;
         return "";
      exception
         when E : Ada.Assertions.Assertion_Error =>
            return Ada.Exceptions.Exception_Message (E);
      end Message_Of;

      procedure Named (Name : String; Add : not null access procedure; Expected : String) is
      begin
         Assert (Root.Doc_Fact_Count (App) = Root.Max_Doc_Facts, Name & ": the budget is full before the call");
         declare
            Message : constant String := Message_Of (Add);
         begin
            Assert (Has (Message, Expected), Name & ": the named message at full budget, got [" & Message & "]");
         end;
         Assert (Root.Doc_Fact_Count (App) = Root.Max_Doc_Facts, Name & ": the total is unchanged");
      end Named;

      Unknown : constant Cmd.Command_Id := Cmd.Command_Id'Last;

      procedure See_Also_Unknown is
      begin
         Root.Add_See_Also (App, Unknown, "page");
      end See_Also_Unknown;

      procedure See_Also_Empty is
      begin
         Root.Add_See_Also (App, Root_Id, "");
      end See_Also_Empty;

      procedure File_Unknown is
      begin
         Root.Add_File (App, Unknown, "/etc/x");
      end File_Unknown;

      procedure File_Empty is
      begin
         Root.Add_File (App, Root_Id, "");
      end File_Empty;

      procedure Standard_Unknown is
      begin
         Root.Add_Standard (App, Unknown, "POSIX");
      end Standard_Unknown;

      procedure Standard_Empty is
      begin
         Root.Add_Standard (App, Root_Id, "");
      end Standard_Empty;

      procedure Bugs_Unknown is
      begin
         Root.Set_Bugs (App, Unknown, "text");
      end Bugs_Unknown;

      procedure Bugs_Empty is
      begin
         Root.Set_Bugs (App, Sub_Id, "");
      end Bugs_Empty;

      procedure History_Unknown is
      begin
         Root.Set_History (App, Unknown, "text");
      end History_Unknown;

      procedure History_Empty is
      begin
         Root.Set_History (App, Sub_Id, "");
      end History_Empty;

      procedure Section_Unknown is
      begin
         Root.Add_Custom_Section (App, Unknown, "NOTES", "text");
      end Section_Unknown;

      procedure Section_Empty_Title is
      begin
         Root.Add_Custom_Section (App, Root_Id, "", "text");
      end Section_Empty_Title;

      procedure Section_Empty_Content is
      begin
         Root.Add_Custom_Section (App, Root_Id, "NOTES", "");
      end Section_Empty_Content;
      --  One call of an adder or setter: the total grows by Added.
      procedure Counted (Name : String; Add : not null access procedure; Added : Natural) is
         Total : constant Natural := Root.Doc_Fact_Count (App);
      begin
         Add.all;
         Assert (Root.Doc_Fact_Count (App) = Total + Added, Name & ": the total grows by" & Added'Image);
      end Counted;

      procedure Root_Bugs is
      begin
         Root.Set_Bugs (App, Root_Id, "report it");
      end Root_Bugs;

      procedure Root_History is
      begin
         Root.Set_History (App, Root_Id, "first history");
      end Root_History;
   begin
      Root.Set_Bugs (App, Other_Id, "replaced at full budget");
      Counted ("first Set_Bugs", Root_Bugs'Access, 1);
      Assert (Root.Doc_Fact_Count (App, Root_Id, Bugs) = 1, "A first Set_Bugs adds one fact");
      Counted ("first Set_History", Root_History'Access, 1);
      Assert (Root.Doc_Fact_Count (App, Root_Id, History) = 1, "A first Set_History adds one fact");
      Counted ("Add_File", File'Access, 1);
      Counted ("Add_Standard", Standard_Text'Access, 1);
      Counted ("Add_Custom_Section", Section'Access, 1);
      Counted ("Add_See_Also", See_Also'Access, 1);
      Before := Root.Doc_Fact_Count (App);
      Root.Set_Bugs (App, Root_Id, "report it again");
      Assert (Root.Doc_Fact_Count (App) = Before, "A second Set_Bugs replaces: the total is unchanged");
      for I in Before + 1 .. Root.Max_Doc_Facts loop
         Root.Add_See_Also (App, Root_Id, "page", 1);
         Assert (Root.Doc_Fact_Count (App) = I, "Each adder adds exactly one fact");
      end loop;
      Assert (Root.Doc_Fact_Count (App) = Root.Max_Doc_Facts, "The budget is full");
      Root.Set_Bugs (App, Root_Id, "replaced at full budget");
      Assert (Root.Doc_Fact_Count (App) = Root.Max_Doc_Facts, "Replacing the bugs text at full budget keeps the count");
      Assert (Root.Doc_Fact_Count (App, Root_Id, Bugs) = 1, "Still one bugs fact");
      Root.Set_History (App, Root_Id, "replaced history");
      Assert (Root.Doc_Fact_Count (App) = Root.Max_Doc_Facts, "Replacing the history at full budget keeps the count");
      Assert (Root.Doc_Fact_Count (App, Root_Id, History) = 1, "Still one history fact");
      --  The same history text again: accepted at full budget too.
      Root.Set_History (App, Root_Id, "replaced history");
      Assert
        (Root.Doc_Fact_Count (App) = Root.Max_Doc_Facts, "Setting the same history at full budget keeps the count");
      declare
         Text      : constant String := Dump_Of (App);
         --  The root node: its facts follow its commands (the subcommands declare no see-also).
         Root_Node : constant String := Slice (Text, """x-aclida-see-also""", """x-aclida-constraints""");
         --  The other command, up to the facts of the root (its siblings declare no bugs).
         Other     : constant String := Slice (Text, """name"": ""other""", """x-aclida-see-also""");
      begin
         Assert
           (Has (Root_Node, """x-aclida-bugs"": ""replaced at full budget""")
            and then Count (Root_Node, """x-aclida-bugs""") = 1,
            "The bugs member of the root carries the text given, shared with another command");
         Assert
           (Has (Root_Node, """x-aclida-history"": ""replaced history""")
            and then Count (Root_Node, """x-aclida-history""") = 1,
            "The history member of the root carries the text given again");
         Assert
           (Has (Other, """x-aclida-bugs"": ""replaced at full budget""")
            and then Count (Other, """x-aclida-bugs""") = 1,
            "The other command keeps its own bugs member: " & Other);
      end;
      Refused ("Set_Bugs (new command)", Sub_Bugs'Access, Sub_Id, Bugs, True);
      Refused ("Set_History (new command)", Sub_History'Access, Sub_Id, History, True);
      Refused ("Add_See_Also", See_Also'Access, Root_Id, Aclida.CLI.Command.Serialization.Fact_See_Also, False);
      Refused ("Add_File", File'Access, Root_Id, Aclida.CLI.Command.Serialization.Fact_File, False);
      Refused ("Add_Standard", Standard_Text'Access, Root_Id, Aclida.CLI.Command.Serialization.Fact_Standard, False);
      Refused
        ("Add_Custom_Section", Section'Access, Root_Id, Aclida.CLI.Command.Serialization.Fact_Custom_Section, False);

      Named ("Add_See_Also (unknown)", See_Also_Unknown'Access, "Add_See_Also: unknown Command_Id");
      Named ("Add_See_Also (empty)", See_Also_Empty'Access, "Add_See_Also: empty page name");
      Named ("Add_File (unknown)", File_Unknown'Access, "Add_File: unknown Command_Id");
      Named ("Add_File (empty)", File_Empty'Access, "Add_File: empty path");
      Named ("Add_Standard (unknown)", Standard_Unknown'Access, "Add_Standard: unknown Command_Id");
      Named ("Add_Standard (empty)", Standard_Empty'Access, "Add_Standard: empty text");
      Named ("Set_Bugs (unknown)", Bugs_Unknown'Access, "Set_Bugs: unknown Command_Id");
      Named ("Set_Bugs (empty)", Bugs_Empty'Access, "Set_Bugs: empty text");
      Named ("Set_History (unknown)", History_Unknown'Access, "Set_History: unknown Command_Id");
      Named ("Set_History (empty)", History_Empty'Access, "Set_History: empty text");
      Named ("Add_Custom_Section (unknown)", Section_Unknown'Access, "Add_Custom_Section: unknown Command_Id");
      Named ("Add_Custom_Section (empty title)", Section_Empty_Title'Access, "Add_Custom_Section: empty title");
      Named ("Add_Custom_Section (empty content)", Section_Empty_Content'Access, "Add_Custom_Section: empty content");
   end Test_Doc_Fact_Capacity;

   --  The --help output does not show the documentation facts.
   --  @relation(FUNC-DOCF-003)
   procedure Test_Help_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_14_doc_facts.3
      pragma Unreferenced (T);
      Plain    : constant Root.Root_Command_Access := New_App;
      Declared : constant Root.Root_Command_Access := New_App;
   begin
      Root.Set_License (Declared, "MIT");
      Root.Add_See_Also (Declared, Root.Get_Command_Id (Declared), "git", 1);
      Root.Add_File (Declared, Root.Get_Command_Id (Declared), "/etc/app.conf");
      Root.Set_Bugs (Declared, Root.Get_Command_Id (Declared), "None known.");
      Assert
        (Root.Generate_Help (Declared, Width => 120) = Root.Generate_Help (Plain, Width => 120),
         "the help is unchanged by the documentation facts");
   end Test_Help_Unchanged;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Doc_Facts_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine (T, (Test_Info_Facts'Access, AUnit.Format ("info: description, license, contact, man defaults")));
      Add_Routine
        (T,
         (Test_Command_Facts'Access,
          AUnit.Format ("command: see-also, files, standards, bugs, history, custom sections")));
      Add_Routine (T, (Test_Non_ASCII_Facts'Access, AUnit.Format ("non-ASCII facts keep their bytes")));
      Add_Routine (T, (Test_Builtin_Roles'Access, AUnit.Format ("built-in commands carry their role")));
      Add_Routine
        (T,
         (Test_Builtin_Help_Spelling_Per_Level'Access, AUnit.Format ("the root built-in help spelling is per level")));
      Add_Routine (T, (Test_Preconditions'Access, AUnit.Format ("declaration preconditions and messages")));
      Add_Routine (T, (Test_Doc_Fact_Capacity'Access, AUnit.Format ("documentation fact budget")));
      Add_Routine (T, (Test_Help_Unchanged'Access, AUnit.Format ("help unchanged by the documentation facts")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Doc_Facts_Test));
      return Result;
   end Suite;

end Aclida_Doc_Facts_Tests;
