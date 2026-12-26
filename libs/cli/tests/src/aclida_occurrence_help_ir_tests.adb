-------------------------------------------------------------------------------
--  Aclida_Occurrence_Help_IR_Tests - Help annotations and Command IR facets
--  of the option occurrence policy (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-HELP-005) @relation(FUNC-HELP-015) @relation(REQ-IRJSON-014)
--    @relation(FUNC-PARSE-026) @relation(FUNC-PARSE-024)

with Ada.Strings.Unbounded;
with String_Types;
with Aclida_Registry_Test_Support;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida.CLI.Arity;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Command.Serialization;
with Aclida_Dump_Feed_Support;
with Aclida.CLI.Help;
with Aclida.CLI.I18n;
with Aclida.UTF_8;
with Aclida.CLI.Occurrences;
with Aclida_Parse_Support;

with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Occurrence_Help_IR_Tests is
   type Text_Access is access Aclida.UTF_8.UTF_8_String;

   package Ari renames Aclida.CLI.Arity;
   package Occ renames Aclida.CLI.Occurrences;
   package Help renames Aclida.CLI.Help;
   package I18n renames Aclida.CLI.I18n;
   package Ser renames Aclida.CLI.Command.Serialization;

   --  The document of a dump that must not report a provider exception.
   function Dump_Document (Input : Ser.Dump_Input) return Aclida.UTF_8.UTF_8_String is
      Doc     : String_Types.String_Type;
      Outcome : Aclida.CLI.Callback_Outcome.Outcome;
   begin
      Ser.Serialize_To_JSON (Input, Doc, Outcome);
      if not Aclida.CLI.Callback_Outcome.Is_Ok (Outcome) then
         raise Program_Error with "the dump reported a provider exception";
      end if;
      return Ada.Strings.Unbounded.To_String (Doc);
   end Dump_Document;

   LF : constant Character := ASCII.LF;

   --  U+2026 HORIZONTAL ELLIPSIS as UTF-8 bytes.
   ELLIPSIS_UTF_8 : constant String := Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);

   --  JSON members (pretty-printed "key": value form of the emitter).
   OCC_REPEATABLE : constant String := """x-aclida-occurrences"": ""repeatable""";
   OCC_LAST_WINS  : constant String := """x-aclida-occurrences"": ""last-wins""";
   OCC_KEY        : constant String := """x-aclida-occurrences""";

   --  "required": true as a member of a root-level option object (8-space
   --  indent: command -> options -> object), as opposed to the deeper
   --  holder argument object inside "arguments".
   OPTION_REQUIRED : constant String := LF & "        ""required"": true";

   function Has (Text : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (Text, Pattern) > 0);

   function Pos (Text : String; Pattern : String) return Natural
   is (Ada.Strings.Fixed.Index (Text, Pattern));

   ---------------------------------------------------------------------------
   --  Help helpers
   ---------------------------------------------------------------------------

   --  Rendered help of App as UTF-8 bytes (backend independent).
   function Help_Text (App : Root.Root_Command_Access) return String
   is ((Ada.Strings.Unbounded.To_String (Root.Generate_Help (App, Width => 120))));

   --  The options-table entry that starts with Spelling (e.g. "--see-also"):
   --  its first line plus any continuation line (indented, not starting with
   --  '-'), so wrapped descriptions stay attached to their option.
   function Entry_Of (Text : String; Spelling : String) return String is
      Start : constant Natural := Pos (Text, Spelling & " ");
      Alt   : constant Natural := Pos (Text, Spelling & LF);
      First : constant Natural := (if Start > 0 then Start elsif Alt > 0 then Alt else 0);
      Last  : Natural;
   begin
      if First = 0 then
         return "";
      end if;
      Last := First;
      while Last <= Text'Last and then Text (Last) /= LF loop
         Last := Last + 1;
      end loop;
      --  Continuation lines: blank-indented and not an option or header line.
      loop
         exit when Last >= Text'Last;
         declare
            Next  : Natural := Last + 1;
            Blank : Boolean := False;
         begin
            while Next <= Text'Last and then Text (Next) = ' ' loop
               Next := Next + 1;
               Blank := True;
            end loop;
            exit when not Blank or else Next > Text'Last or else Text (Next) = '-' or else Text (Next) = LF;
            Last := Next;
            while Last <= Text'Last and then Text (Last) /= LF loop
               Last := Last + 1;
            end loop;
         end;
      end loop;
      return Text (First .. Natural'Min (Last, Text'Last));
   end Entry_Of;

   function Has_Ellipsis_Placeholder (Entry_Text : String; Meta : String) return Boolean
   is (Has (Entry_Text, "<" & Meta & ELLIPSIS_UTF_8 & ">") or else Has (Entry_Text, "<" & Meta & "...>"));

   function Has_Any_Ellipsis (Entry_Text : String) return Boolean
   is (Has (Entry_Text, ELLIPSIS_UTF_8) or else Has (Entry_Text, "..."));

   ---------------------------------------------------------------------------
   --  Annotation translation spy (FUNC-HELP-005 AC7, FUNC-HELP-015)
   ---------------------------------------------------------------------------

   Max_Records : constant := 32;

   type Annotation_Record is record
      Msgid       : Text_Access;
      Ctxt        : Text_Access;
      Param_Count : Natural;
      Param_1     : Text_Access;
      Param_2     : Text_Access;
   end record;

   Records      : array (1 .. Max_Records) of Annotation_Record;
   Record_Count : Natural := 0;

   function Annotation_Spy (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      if Record_Count < Max_Records then
         Record_Count := Record_Count + 1;
         Records (Record_Count) :=
           (Msgid       => new Aclida.UTF_8.UTF_8_String'(I18n.Msgid (Request)),
            Ctxt        => new Aclida.UTF_8.UTF_8_String'(I18n.Msgctxt (Request)),
            Param_Count => I18n.Param_Count (Request),
            Param_1     =>
              new Aclida.UTF_8.UTF_8_String'
                ((if I18n.Param_Count (Request) >= 1 then (I18n.Param (Request, 1)) else (""))),
            Param_2     =>
              new Aclida.UTF_8.UTF_8_String'
                ((if I18n.Param_Count (Request) >= 2 then (I18n.Param (Request, 2)) else (""))));
      end if;
      return I18n.Msgid (Request);
   end Annotation_Spy;

   --  Index of the last recorded request with Msgid (0 when none).
   function Find (Msgid : String) return Natural is
   begin
      for I in reverse 1 .. Record_Count loop
         if Records (I).Msgid.all = Msgid then
            return I;
         end if;
      end loop;
      return 0;
   end Find;

   ---------------------------------------------------------------------------
   --  IR helpers
   ---------------------------------------------------------------------------

   --  Dump of a bare root carrying one feed entry.
   function Dump_One (Arg : Args.Argument_Access; Default_Policy : Occ.Occurrence_Policy := Occ.Single) return String is
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("irapp", "IR fixture");
      Root_Id    : Cmd.Command_Id;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      declare
         Input : Ser.Dump_Input :=
           Ser.Make_Dump_Input (Reg, Root_Id, (Default_Occurrences => Default_Policy, others => <>));
      begin
         Aclida_Dump_Feed_Support.Add_Arg (Input, Root_Id, Arg);
         return (Dump_Document (Input));
      end;
   end Dump_One;

   function Opt_With
     (Policy   : Occ.Occurrence_Declaration;
      --  Option_Arity (ADR-0031 §1): every option factory takes this type
      Arity_In : Ari.Option_Arity := Args.Single_Value_Arity) return Args.Argument_Access
   is (String_Args.Create_Option
         (Long_Name => "see-also", Description => "See also", Arity_In => Arity_In, Occurrences => Policy));

   function Flag_With (Policy : Occ.Occurrence_Declaration) return Args.Argument_Access
   is (Args.To_Argument_Access
         (Args.New_Flag (Long_Name => "verbose", Short_Name => 'v', Description => "Verbose", Occurrences => Policy)));

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Help_IR_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Help_IR_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Help_IR_Test);
   overriding
   procedure Set_Up (T : in out Help_IR_Test);
   overriding
   procedure Tear_Down (T : in out Help_IR_Test);

   overriding
   function Name (T : Help_IR_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Occurrence policy: help annotations and IR facets (FUNC-HELP-005/015, REQ-IRJSON-014)");
   end Name;

   overriding
   procedure Set_Up (T : in out Help_IR_Test) is
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      Record_Count := 0;
      Reset_Spies;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Help_IR_Test) is
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      Record_Count := 0;
      Reset_Spies;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Unit: Get_Option_Arity_Description (FUNC-HELP-005)
   ---------------------------------------------------------------------------

   function Describe (A : Ari.Arity; Required : Boolean) return String
   is ((Help.Get_Option_Arity_Description (A, Required)));

   --  AC1..AC3: Required options.
   --  @relation(FUNC-HELP-005) @relation(FUNC-PARSE-026)
   procedure Test_Required_Option_Annotations (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.4
      pragma Unreferenced (T);
   begin
      Assert (Has (Describe (Ari.Exactly (1), True), "(required)"), "AC1: Required exactly 1 -> (required)");
      Assert (not Has (Describe (Ari.Exactly (1), True), "value"), "AC1: bare (required), no value count");
      Assert (Has (Describe (Ari.In_Range (1, 1), True), "(required)"), "AC1: Required range 1..1 -> (required)");
      Assert
        (Describe (Ari.Exactly (2), True) = "(required, exactly 2 values)",
         "AC2: Required exactly 2, got '" & Describe (Ari.Exactly (2), True) & "'");
      Assert
        (Describe (Ari.One_Plus, True) = "(required, 1 or more values)",
         "AC3: Required 1 or more, got '" & Describe (Ari.One_Plus, True) & "'");
      Assert
        (Describe (Ari.At_Least (1), True) = "(required, 1 or more values)",
         "AC3: Required at least 1, got '" & Describe (Ari.At_Least (1), True) & "'");
      Assert
        (Describe (Ari.At_Least (3), True) = "(required, at least 3 values)",
         "AC3: Required at least 3, got '" & Describe (Ari.At_Least (3), True) & "'");
      Assert
        (Describe (Ari.In_Range (2, 4), True) = "(required, 2 to 4 values)",
         "AC3: Required range 2..4, got '" & Describe (Ari.In_Range (2, 4), True) & "'");
   end Test_Required_Option_Annotations;

   --  AC4..AC5: non-required options.
   --  @relation(FUNC-HELP-005) @relation(FUNC-PARSE-024)
   procedure Test_Non_Required_Option_Annotations (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.4
      pragma Unreferenced (T);
   begin
      Assert (Describe (Ari.Exactly (1), False) = "", "AC4: not required, exactly 1 -> no annotation");
      Assert (Describe (Ari.In_Range (1, 1), False) = "", "AC4: not required, range 1..1 -> no annotation");
      Assert
        (Describe (Ari.Exactly (2), False) = "(exactly 2 values)",
         "AC5: exactly 2, got '" & Describe (Ari.Exactly (2), False) & "'");
      Assert
        (Describe (Ari.One_Plus, False) = "(1 or more values)",
         "AC5: 1 or more, got '" & Describe (Ari.One_Plus, False) & "'");
      Assert
        (Describe (Ari.At_Least (3), False) = "(at least 3 values)",
         "AC5: at least 3, got '" & Describe (Ari.At_Least (3), False) & "'");
      Assert
        (Describe (Ari.In_Range (2, 4), False) = "(2 to 4 values)",
         "AC5: range 2..4, got '" & Describe (Ari.In_Range (2, 4), False) & "'");
      Assert
        (Describe (Ari.In_Range (3, 3), False) = "(3 to 3 values)",
         "range N..N (N > 1) keeps the range wording, got '" & Describe (Ari.In_Range (3, 3), False) & "'");
   end Test_Non_Required_Option_Annotations;

   --  AC8 (unit): the positional wording is unchanged.
   --  @relation(FUNC-HELP-005)
   procedure Test_Positional_Arity_Description_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.4
      pragma Unreferenced (T);
   begin
      Assert
        (Has ((Help.Get_Arity_Description (Ari.Exactly (1))), "(required)"), "positional exactly 1 keeps (required)");
      Assert (Has ((Help.Get_Arity_Description (Ari.Optional)), "(optional)"), "positional 0..1 keeps (optional)");
   end Test_Positional_Arity_Description_Unchanged;

   --  AC7: the new msgids reach the callback with ctxt "annotation" and raw
   --  numeric parameters in order.
   --  @relation(FUNC-HELP-005)
   procedure Test_New_Msgids_Routed_Through_Callback (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.4
      pragma Unreferenced (T);
      Dummy : Text_Access;
      I     : Natural;
   begin
      I18n.Activate (Annotation_Spy'Access, "");
      Dummy := new Aclida.UTF_8.UTF_8_String'(Help.Get_Option_Arity_Description (Ari.Exactly (2), False));
      Dummy := new Aclida.UTF_8.UTF_8_String'(Help.Get_Option_Arity_Description (Ari.One_Plus, False));
      Dummy := new Aclida.UTF_8.UTF_8_String'(Help.Get_Option_Arity_Description (Ari.At_Least (3), False));
      Dummy := new Aclida.UTF_8.UTF_8_String'(Help.Get_Option_Arity_Description (Ari.In_Range (2, 4), False));
      I18n.Deactivate;
      Assert (Dummy'Length > 0, "the last description is not empty");

      I := Find ("(exactly {0} values)");
      Assert (I > 0, "(exactly {0} values) must reach the callback");
      Assert (Records (I).Ctxt.all = "annotation", "(exactly {0} values): ctxt 'annotation'");
      Assert (Records (I).Param_Count = 1 and then Records (I).Param_1.all = "2", "(exactly {0} values): {0} = 2");

      I := Find ("(1 or more values)");
      Assert (I > 0, "(1 or more values) must reach the callback");
      Assert (Records (I).Ctxt.all = "annotation", "(1 or more values): ctxt 'annotation'");

      I := Find ("(at least {0} values)");
      Assert (I > 0, "(at least {0} values) must reach the callback");
      Assert (Records (I).Ctxt.all = "annotation", "(at least {0} values): ctxt 'annotation'");
      Assert (Records (I).Param_Count = 1 and then Records (I).Param_1.all = "3", "(at least {0} values): {0} = 3");

      I := Find ("({0} to {1} values)");
      Assert (I > 0, "({0} to {1} values) must reach the callback");
      Assert (Records (I).Ctxt.all = "annotation", "({0} to {1} values): ctxt 'annotation'");
      Assert
        (Records (I).Param_Count = 2 and then Records (I).Param_1.all = "2" and then Records (I).Param_2.all = "4",
         "({0} to {1} values): parameters (2, 4) in order");
   end Test_New_Msgids_Routed_Through_Callback;

   ---------------------------------------------------------------------------
   --  Rendered help (FUNC-HELP-005 / FUNC-HELP-015 / FUNC-PARSE-026 AC8)
   ---------------------------------------------------------------------------

   --  026-AC8, 005-AC1/AC4/AC5, 024-AC3 (help part).
   --  @relation(FUNC-HELP-005) @relation(FUNC-PARSE-026) @relation(FUNC-PARSE-024)
   procedure Test_Help_Required_Follows_Declaration (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.4 llr_8_parse.31 llr_8_parse.38
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option
        (App, String_Args.Create_Option (Long_Name => "output", Description => "Output dir", Required => True));
      Root.Add_Option (App, String_Args.Create_Option (Long_Name => "name", Description => "A name"));
      Root.Add_Option
        (App, String_Args.Create_Option (Long_Name => "wide", Description => "Wide", Arity_In => Ari.At_Least (3)));
      declare
         Text   : constant String := Help_Text (App);
         Output : constant String := Entry_Of (Text, "--output");
         Name   : constant String := Entry_Of (Text, "--name");
         Wide   : constant String := Entry_Of (Text, "--wide");
      begin
         Assert (Output /= "" and then Has (Output, "(required)"), "026-AC8: --output shows (required): " & Output);
         Assert (Name /= "" and then not Has (Name, "(required"), "026-AC8: --name has no (required): " & Name);
         Assert (not Has (Name, "(optional)"), "005-AC4: no (optional) on options any more: " & Name);
         Assert (not Has (Name, "value"), "005-AC4: no arity annotation for exactly 1: " & Name);
         Assert (Has (Wide, "(at least 3 values)"), "005-AC5: --wide shows (at least 3 values): " & Wide);
         Assert (not Has (Wide, "(required"), "024-AC3: the arity never makes an option required: " & Wide);
      end;
   end Test_Help_Required_Follows_Declaration;

   --  005-AC6: (repeatable) is a separate annotation after the arity one.
   --  @relation(FUNC-HELP-005) @relation(FUNC-HELP-015)
   procedure Test_Help_Repeatable_Annotation_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.14 llr_12_help.4
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option (App, Opt_With (Occ.Repeatable));
      Root.Add_Option
        (App,
         String_Args.Create_Option
           (Long_Name   => "pair",
            Description => "A pair",
            Arity_In    => Ari.Exactly (2),
            Occurrences => Occ.Repeatable,
            Required    => True));
      declare
         Text : constant String := Help_Text (App);
         See  : constant String := Entry_Of (Text, "--see-also");
         Pair : constant String := Entry_Of (Text, "--pair");
      begin
         Assert (Has (See, "(repeatable)"), "005-AC6: --see-also shows (repeatable): " & See);
         Assert
           (not Has (See, "(required") and then not Has (See, "value"),
            "005-AC6: --see-also shows only (repeatable): " & See);
         Assert (Has (Pair, "(required, exactly 2 values)"), "005-AC6: --pair arity annotation: " & Pair);
         Assert (Has (Pair, "(repeatable)"), "005-AC6: --pair shows (repeatable): " & Pair);
         Assert
           (Pos (Pair, "(required, exactly 2 values)") < Pos (Pair, "(repeatable)"),
            "005-AC6: (repeatable) follows the arity annotation: " & Pair);
      end;
   end Test_Help_Repeatable_Annotation_Order;

   --  FUNC-HELP-015: one ellipsis form for multi-value or Repeatable options;
   --  no indicator for Single / Last_Wins single-value options.
   --  @relation(FUNC-HELP-015)
   procedure Test_Help_Ellipsis_For_Multi_Value_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option (App, Opt_With (Occ.Repeatable));
      Root.Add_Option
        (App, String_Args.Create_Option (Long_Name => "files", Description => "Files", Arity_In => Ari.One_Plus));
      Root.Add_Option
        (App, String_Args.Create_Option (Long_Name => "last", Description => "Last", Occurrences => Occ.Last_Wins));
      Root.Add_Option
        (App,
         String_Args.Create_Option
           (Long_Name => "lastv", Description => "Lastv", Arity_In => Ari.One_Plus, Occurrences => Occ.Last_Wins));
      Root.Add_Option (App, String_Args.Create_Option (Long_Name => "plain", Description => "Plain"));
      declare
         Text  : constant String := Help_Text (App);
         See   : constant String := Entry_Of (Text, "--see-also");
         Files : constant String := Entry_Of (Text, "--files");
         Last  : constant String := Entry_Of (Text, "--last");
         Lastv : constant String := Entry_Of (Text, "--lastv");
         Plain : constant String := Entry_Of (Text, "--plain");
      begin
         Assert
           (Has_Ellipsis_Placeholder (See, "SEE_ALSO"), "Repeatable option: <SEE_ALSO" & ELLIPSIS_UTF_8 & ">: " & See);
         Assert (not Has (See, "<SEE_ALSO>"), "Repeatable option: no plain placeholder: " & See);
         Assert (Has_Ellipsis_Placeholder (Files, "FILES"), "variadic Single option keeps the ellipsis: " & Files);
         Assert (not Has (Files, "(repeatable)"), "Single option: no (repeatable): " & Files);
         Assert (not Has_Any_Ellipsis (Last), "Last_Wins single-value: no ellipsis: " & Last);
         Assert (not Has (Last, "(repeatable)"), "Last_Wins: no (repeatable): " & Last);
         Assert (Has_Ellipsis_Placeholder (Lastv, "LASTV"), "Last_Wins variadic keeps the ellipsis: " & Lastv);
         Assert (not Has (Lastv, "(repeatable)"), "Last_Wins variadic: no (repeatable): " & Lastv);
         Assert
           (not Has_Any_Ellipsis (Plain) and then not Has (Plain, "(repeatable)"),
            "Single single-value: no indicator: " & Plain);
      end;
   end Test_Help_Ellipsis_For_Multi_Value_Options;

   --  FUNC-HELP-015: flags have no placeholder / ellipsis; a Repeatable flag
   --  shows (repeatable) only.
   --  @relation(FUNC-HELP-015)
   procedure Test_Help_Flag_Indicators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Flag
        (App, Args.New_Flag (Long_Name => "verbose", Description => "Verbose", Occurrences => Occ.Repeatable));
      Root.Add_Flag (App, Args.New_Flag (Long_Name => "quiet", Description => "Quiet", Occurrences => Occ.Single));
      Root.Add_Flag (App, Args.New_Flag (Long_Name => "color", Description => "Color", Occurrences => Occ.Last_Wins));
      declare
         Text    : constant String := Help_Text (App);
         Verbose : constant String := Entry_Of (Text, "--[no-]verbose");
         Quiet   : constant String := Entry_Of (Text, "--[no-]quiet");
         Color   : constant String := Entry_Of (Text, "--[no-]color");
      begin
         Assert (Verbose /= "", "the --[no-]verbose entry must be rendered");
         Assert (Has (Verbose, "(repeatable)"), "Repeatable flag shows (repeatable): " & Verbose);
         Assert
           (not Has_Any_Ellipsis (Verbose) and then not Has (Verbose, "<"), "flags have no placeholder: " & Verbose);
         Assert (not Has (Quiet, "(repeatable)"), "Single flag: no (repeatable): " & Quiet);
         Assert (not Has (Color, "(repeatable)"), "Last_Wins flag: no (repeatable): " & Color);
      end;
   end Test_Help_Flag_Indicators;

   --  FUNC-HELP-015: the effective policy (root default) drives the
   --  indicators; the usage line is unaffected; (repeatable) goes through
   --  the translation seam with ctxt "annotation".
   --  @relation(FUNC-HELP-015)
   procedure Test_Help_Root_Default_And_Usage_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.14
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option (App, Opt_With (Occ.Root_Default));
      Root.Add_Option (App, String_Args.Create_Option (Long_Name => "plain", Occurrences => Occ.Single));
      Root.Set_Default_Occurrence_Policy (App, Occ.Repeatable);
      Root.Set_Translation_Function (App, Annotation_Spy'Access);
      declare
         Text       : constant String := Help_Text (App);
         See        : constant String := Entry_Of (Text, "--see-also");
         Plain      : constant String := Entry_Of (Text, "--plain");
         Usage_End  : constant Natural := Pos (Text, [1 => LF]);
         Usage_Line : constant String := (if Usage_End > 0 then Text (Text'First .. Usage_End) else Text);
         I          : Natural;
      begin
         Assert (Has (See, "(repeatable)"), "root default Repeatable applies to --see-also: " & See);
         Assert (Has_Ellipsis_Placeholder (See, "SEE_ALSO"), "root default Repeatable: ellipsis: " & See);
         Assert (not Has (Plain, "(repeatable)"), "explicit Single ignores the root default: " & Plain);
         Assert (not Has (Usage_Line, "see-also"), "the usage line does not list options: " & Usage_Line);
         I := Find ("(repeatable)");
         Assert (I > 0, "(repeatable) must go through the translation seam");
         Assert (Records (I).Ctxt.all = "annotation", "(repeatable): ctxt 'annotation'");
      end;
   end Test_Help_Root_Default_And_Usage_Line;

   ---------------------------------------------------------------------------
   --  Command IR (REQ-IRJSON-014, FUNC-PARSE-026 AC9)
   ---------------------------------------------------------------------------

   --  @relation(REQ-IRJSON-014)
   procedure Test_IR_Occurrences_Facet_On_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.17
      pragma Unreferenced (T);
   begin
      Assert (Has (Dump_One (Opt_With (Occ.Repeatable)), OCC_REPEATABLE), "Repeatable option -> ""repeatable""");
      Assert (Has (Dump_One (Opt_With (Occ.Last_Wins)), OCC_LAST_WINS), "Last_Wins option -> ""last-wins""");
      Assert (not Has (Dump_One (Opt_With (Occ.Single)), OCC_KEY), "Single option -> member omitted");
      Assert (not Has (Dump_One (Opt_With (Occ.Root_Default)), OCC_KEY), "Root_Default under Single -> omitted");
      Assert
        (Has (Dump_One (Opt_With (Occ.Root_Default), Occ.Repeatable), OCC_REPEATABLE),
         "Root_Default under a Repeatable root -> effective ""repeatable""");
      Assert
        (Has (Dump_One (Opt_With (Occ.Root_Default), Occ.Last_Wins), OCC_LAST_WINS),
         "Root_Default under a Last_Wins root -> effective ""last-wins""");
      Assert
        (not Has (Dump_One (Opt_With (Occ.Single), Occ.Last_Wins), OCC_KEY),
         "explicit Single under a Last_Wins root -> omitted");
   end Test_IR_Occurrences_Facet_On_Options;

   --  @relation(REQ-IRJSON-014)
   procedure Test_IR_Occurrences_Facet_On_Flags_And_Positionals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.17
      pragma Unreferenced (T);
   begin
      Assert (Has (Dump_One (Flag_With (Occ.Repeatable)), OCC_REPEATABLE), "Repeatable flag -> ""repeatable""");
      Assert (Has (Dump_One (Flag_With (Occ.Last_Wins)), OCC_LAST_WINS), "Last_Wins flag -> ""last-wins""");
      Assert (not Has (Dump_One (Flag_With (Occ.Single)), OCC_KEY), "Single flag -> omitted");
      Assert
        (Has (Dump_One (Flag_With (Occ.Root_Default), Occ.Repeatable), OCC_REPEATABLE),
         "Root_Default flag under a Repeatable root -> ""repeatable""");
      Assert
        (not Has (Dump_One (New_Pos ("target"), Occ.Repeatable), OCC_KEY),
         "positional arguments never carry x-aclida-occurrences");
   end Test_IR_Occurrences_Facet_On_Flags_And_Positionals;

   --  Registry-only definitions (no captured handle) follow the root default.
   --  @relation(REQ-IRJSON-014)
   procedure Test_IR_Occurrences_Facet_On_Registry_Only_Defs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.17
      pragma Unreferenced (T);

      function Dump_Registry (Policy : Occ.Occurrence_Policy) return String is
         Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
         Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
         Root_C     : Cmd.Command := Cmd.Make_Root_Command ("irapp", "IR fixture");
         Root_Id    : Cmd.Command_Id;
      begin
         Cmd.Add_Option
           (Root_C,
            Aclida_Parse_Support.Def_Flag
              ('q', String_Types.To_String_Type ("quiet"), String_Types.To_String_Type ("Quiet")));
         Cmd.Initialize_Root (Reg, Root_C, Root_Id);
         return

           (Dump_Document (Ser.Make_Dump_Input (Reg, Root_Id, (Default_Occurrences => Policy, others => <>))));
      end Dump_Registry;
   begin
      Assert (not Has (Dump_Registry (Occ.Single), OCC_KEY), "registry-only def under Single -> omitted");
      Assert (Has (Dump_Registry (Occ.Last_Wins), OCC_LAST_WINS), "registry-only def under Last_Wins -> ""last-wins""");
   end Test_IR_Occurrences_Facet_On_Registry_Only_Defs;

   --  026-AC9, 024-AC3 (IR part), REQ-IRJSON-014 "required" bullet.
   --  @relation(REQ-IRJSON-014) @relation(FUNC-PARSE-026) @relation(FUNC-PARSE-024)
   procedure Test_IR_Required_Follows_Declaration (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.17 llr_8_parse.31 llr_8_parse.38
      pragma Unreferenced (T);
      Required_Doc : constant String :=
        Dump_One (String_Args.Create_Option (Long_Name => "output", Description => "Output", Required => True));
      Plain_Doc    : constant String := Dump_One (String_Args.Create_Option (Long_Name => "name"));
      Wide_Doc     : constant String :=
        Dump_One (String_Args.Create_Option (Long_Name => "wide", Arity_In => Ari.At_Least (3)));
      Flag_Doc     : constant String := Dump_One (Flag_With (Occ.Single));
   begin
      Assert (Has (Required_Doc, OPTION_REQUIRED), "026-AC9: a Required option object carries ""required"": true");
      Assert (not Has (Plain_Doc, OPTION_REQUIRED), "026-AC9: a non-required option object omits ""required""");
      Assert (not Has (Wide_Doc, OPTION_REQUIRED), "024-AC3: the arity never makes the option object required");
      Assert (not Has (Flag_Doc, OPTION_REQUIRED), "flag objects never carry ""required""");
   end Test_IR_Required_Follows_Declaration;

   --  REQ-IRJSON-014 determinism (REQ-IRJSON-010).
   --  @relation(REQ-IRJSON-014)
   procedure Test_IR_Occurrences_Deterministic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.17
      pragma Unreferenced (T);
      Arg : constant Args.Argument_Access := Opt_With (Occ.Repeatable);
   begin
      Assert (Dump_One (Arg, Occ.Last_Wins) = Dump_One (Arg, Occ.Last_Wins), "the dump is byte-stable");
   end Test_IR_Occurrences_Deterministic;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Help_IR_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine
        (T, (Test_Required_Option_Annotations'Access, AUnit.Format ("005-AC1..3: Required option annotations")));
      Add_Routine
        (T, (Test_Non_Required_Option_Annotations'Access, AUnit.Format ("005-AC4/5: non-required option annotations")));
      Add_Routine
        (T,
         (Test_Positional_Arity_Description_Unchanged'Access,
          AUnit.Format ("005-AC8: positional arity wording unchanged")));
      Add_Routine
        (T,
         (Test_New_Msgids_Routed_Through_Callback'Access,
          AUnit.Format ("005-AC7: new annotation msgids reach the callback")));
      Add_Routine
        (T,
         (Test_Help_Required_Follows_Declaration'Access,
          AUnit.Format ("026-AC8 / 005-AC4: (required) follows the declaration")));
      Add_Routine
        (T,
         (Test_Help_Repeatable_Annotation_Order'Access,
          AUnit.Format ("005-AC6: (repeatable) after the arity annotation")));
      Add_Routine
        (T,
         (Test_Help_Ellipsis_For_Multi_Value_Options'Access,
          AUnit.Format ("HELP-015: ellipsis for variadic or Repeatable options only")));
      Add_Routine
        (T,
         (Test_Help_Flag_Indicators'Access, AUnit.Format ("HELP-015: flags show (repeatable) only when Repeatable")));
      Add_Routine
        (T,
         (Test_Help_Root_Default_And_Usage_Line'Access,
          AUnit.Format ("HELP-015: root default, usage line, (repeatable) msgid")));
      Add_Routine
        (T,
         (Test_IR_Occurrences_Facet_On_Options'Access, AUnit.Format ("IRJSON-014: x-aclida-occurrences on options")));
      Add_Routine
        (T,
         (Test_IR_Occurrences_Facet_On_Flags_And_Positionals'Access,
          AUnit.Format ("IRJSON-014: x-aclida-occurrences on flags, never positionals")));
      Add_Routine
        (T,
         (Test_IR_Occurrences_Facet_On_Registry_Only_Defs'Access,
          AUnit.Format ("IRJSON-014: registry-only defs follow the root default")));
      Add_Routine
        (T,
         (Test_IR_Required_Follows_Declaration'Access,
          AUnit.Format ("IRJSON-014 / 026-AC9: ""required"" follows the declaration")));
      Add_Routine (T, (Test_IR_Occurrences_Deterministic'Access, AUnit.Format ("IRJSON-014: deterministic output")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Help_IR_Test));
      return Result;
   end Suite;

end Aclida_Occurrence_Help_IR_Tests;
