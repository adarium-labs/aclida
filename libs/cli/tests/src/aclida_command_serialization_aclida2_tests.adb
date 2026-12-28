-------------------------------------------------------------------------------
--  Aclida_Command_Serialization_Aclida2_Tests - Command IR dialect aclida-2
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(REQ-IRJSON-013) @relation(REQ-IRJSON-019)
--    @relation(REQ-IRJSON-020) @relation(REQ-IRJSON-021)
--  See the package spec for the coverage map.

with Aclida.UTF_8;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with String_Types;     use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Command.Serialization;
with Aclida_Dump_Feed_Support;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Completion;
with Aclida.CLI.Context;
with Aclida.CLI.Hooks;
with Aclida.CLI.Parsing.Parser;
with Aclida_Parse_Support;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Prerequisites;
with Aclida.CLI.Prerequisites.Predicates;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Types.Constrained.Booleans;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Descriptions;
with Aclida.CLI.Validation.Typed_Relationships;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Value_Providers;
with Aclida_Integration_Support;
with Aclida_Registry_Test_Support;
with Aclida.CLI.Types;

package body Aclida_Command_Serialization_Aclida2_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Ser renames Aclida.CLI.Command.Serialization;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Hks renames Aclida.CLI.Hooks;
   package Sup renames Aclida_Parse_Support;
   package Shr renames Aclida.CLI.Shortcuts;
   package VP renames Aclida.CLI.Value_Providers;
   package Cond renames Aclida.CLI.Validation.Concrete_Conditions;
   package Eff renames Aclida.CLI.Validation.Concrete_Effects;
   package TR renames Aclida.CLI.Validation.Typed_Relationships;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;
   package Strs is new Aclida.CLI.Types.Constrained.Strings;
   package Bools renames Aclida.CLI.Types.Constrained.Booleans;
   package Par renames Aclida.CLI.Parsing.Parser;
   package CO renames Aclida.CLI.Callback_Outcome;
   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;
   package Dsc renames Aclida.CLI.Validation.Descriptions;

   use type Root.Exit_Code;

   function "+" (S : String) return String_Type renames To_String_Type;

   type Name_List is array (Positive range <>) of String_Type;

   ---------------------------------------------------------------------------
   --  Typed fixtures (library level: the generic instances and the
   --  handles their entities point at must outlive every test)
   ---------------------------------------------------------------------------

   type Port_Number is range 1 .. 65_535;
   package Ports is new Aclida.CLI.Types.Constrained.Integers (T => Port_Number);

   type Byte_Value is mod 256;
   package Bytes is new Aclida.CLI.Types.Constrained.Modular (T => Byte_Value);

   type Ratio_Value is digits 6 range 0.0 .. 1.0;
   package Ratios is new Aclida.CLI.Types.Constrained.Floats (T => Ratio_Value);

   type Step_Value is delta 0.25 range 0.0 .. 10.0;
   package Steps is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Step_Value);

   type Shade is (Red, Green, Blue);
   package Shades is new Aclida.CLI.Types.Constrained.Enumerations (T => Shade);

   Network_Cat : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Network", Description => "Remote work");

   --  A value provider with a name only (it never finds a value).
   type Stub_Provider is new VP.Value_Provider with null record;

   overriding
   function Name (Self : Stub_Provider) return Aclida.UTF_8.UTF_8_String
   is ("test.provider");

   overriding
   function Lookup
     (Self : Stub_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result
   is (VP.Make_Absent);

   Provider : aliased Stub_Provider;

   Static_Shortcuts : aliased Shr.Static_Shortcut_Provider := Shr.Make ("test.static");

   procedure Noop_Hook
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Hks.Hook_Context;
      Result   : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Result := Hks.Hook_Types.Hook_Continue;
   end Noop_Hook;

   function Always_Ready (Context : Aclida.CLI.Context.Execution_Context) return Boolean is
      pragma Unreferenced (Context);
   begin
      return True;
   end Always_Ready;

   ---------------------------------------------------------------------------
   --  Text helpers (the dump is pure ASCII, D7)
   ---------------------------------------------------------------------------

   function Has (Text : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (Text, Pattern) > 0);

   function Pos (Text : String; Pattern : String; From : Positive := 1) return Natural
   is (if From > Text'Last
       then 0
       else Ada.Strings.Fixed.Index (Text (Positive'Max (From, Text'First) .. Text'Last), Pattern));

   function Count (Text : String; Pattern : String) return Natural
   is (Ada.Strings.Fixed.Count (Text, Pattern));

   --  From the "name" member of the option Name ("--port") to the next
   --  option name ("name": "-..."); a holder's "name" is a META, never a
   --  "-" spelling.
   function Option_Object (Text : String; Name : String) return String is
      Start : constant Natural := Pos (Text, """name"": """ & Name & """");
      Next  : Natural;
   begin
      if Start = 0 then
         return "";
      end if;
      Next := Pos (Text, """name"": ""-", Start + 1);
      return Text (Start .. (if Next = 0 then Text'Last else Next - 1));
   end Option_Object;

   --  From Anchor to the next occurrence of Until_Pattern after it.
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

   --  The two-value default vector ("a", "b").
   function Two_Values return Strs.Value_Vector is
      V : Strs.Value_Vector;
   begin
      Strs.Value_Vectors.Append (V, "a");
      Strs.Value_Vectors.Append (V, "b");
      return V;
   end Two_Values;

   function Dump (App : Root.Root_Command_Access) return String is
      R : constant Aclida_Integration_Support.Captured_Run :=
        Aclida_Integration_Support.Run_Captured (App, Ser.Dump_Command_Name);
   begin
      Assert (R.Code = Root.Exit_Success, "__dump-registry exits 0: " & R.Stderr);
      return R.Stdout;
   end Dump;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Aclida2_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Aclida2_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Aclida2_Test);

   overriding
   function Name (T : Aclida2_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Command IR dialect aclida-2 (ADR-0033)");
   end Name;

   --  info: the application-wide settings (ADR-0033 §7).
   --  @relation(REQ-IRJSON-020)
   procedure Test_Info_Settings (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.23
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Root.New_Root_Command ("infoapp", "Info fixture");
      Net    : Cmd.Command := Cmd.Make_Command ("net", "Network");
      Net_Id : Cmd.Command_Id;
      Expand : Shr.Token_Vector := Shr.Empty_Tokens;
      Result : Shr.Result_Type := Shr.Make_Success;
   begin
      Root.Add_Subcommand (App, Net, Net_Id);
      Root.Set_Version (App, "3.1.4");
      Root.Set_Epilogue (App, "See the manual.");
      Root.Set_Unknown_Parameter_Mode (App, Aclida.CLI.Parsing.Parser.Mode_Collector);
      Root.Set_Collected_Argument_Warning (App, False);
      Root.Set_Conflict_Strategy (App, Aclida.CLI.Command.Options.Merge_Values);
      Root.Register_Value_Provider (App, Provider'Access);
      Root.Enable_Shortcuts (App);
      Shr.Clear (Static_Shortcuts);
      Shr.Append (Expand, "net");
      Shr.Append (Expand, "--fast");
      Shr.Add (Static_Shortcuts, "nf", Expand, Result);
      declare
         Registration : Aclida.CLI.Callback_Outcome.Outcome;
      begin
         Root.Register_Shortcut_Provider (App, Static_Shortcuts'Access, Result, Registration);
         Assert
           (Aclida.CLI.Callback_Outcome.Is_Ok (Registration),
            "the static shortcut registration reported a provider exception");
      end;
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Noop_Hook'Access, 10);
      Root.Register_Hook (App, Hks.On_Post_Handler, Noop_Hook'Access, Net_Id, 70);
      declare
         Text : constant String := Dump (App);
         Info : constant String := Slice (Text, """info"": {", """command"": {");
      begin
         Assert (Has (Info, """version"": ""3.1.4"""), "info.version: " & Info);
         Assert (Has (Info, """x-aclida-epilogue"": ""See the manual."""), "epilogue: " & Info);
         Assert (Has (Info, """x-aclida-unknown-params"": ""collector"""), "application-wide unknown mode: " & Info);
         Assert
           (Has (Info, """x-aclida-collected-argument-warning"": false"),
            "collected-argument warning is a boolean: " & Info);
         Assert (Has (Info, """x-aclida-conflict-strategy"": ""merge-values"""), "kebab-case strategy: " & Info);
         Assert (Has (Info, """x-aclida-variadic-terminator"": ""++"""), "variadic terminator: " & Info);
         Assert
           (Has (Info, """x-aclida-value-providers"": [") and then Has (Info, """test.provider"""),
            "value providers by name: " & Info);
         Assert
           (Has (Info, """x-aclida-shortcuts"": {")
            and then Has (Info, """providers"": [")
            and then Has (Info, """name"": ""test.static""")
            and then Has (Info, """alias"": ""nf""")
            and then Has (Info, """expansion"": [")
            and then Pos (Info, """net""") < Pos (Info, """--fast"""),
            "a static provider lists its entries: " & Info);
         Assert
           (Has (Info, """point"": ""on-pre-parse""") and then Has (Info, """priority"": 10"),
            "a global hook: point (kebab-case) and priority: " & Info);
         Assert
           (Has (Info, """point"": ""on-post-handler""")
            and then Has (Info, """priority"": 70")
            and then Has (Info, """command"": ""net"""),
            "a per-command hook carries the command path: " & Info);
         Assert
           (Count (Slice (Info, """point"": ""on-pre-parse""", "}"), """command""") = 0,
            "a global hook has no command: " & Info);
      end;
      Shr.Clear (Static_Shortcuts);
   end Test_Info_Settings;

   --  Facts the annex alignment made lossless (2026-10-04): hook scope
   --  (global marker, root-scoped hook), positional group and env
   --  allow-empty, an unnamed predicate, the value-source precedence and
   --  the parsing conventions.
   --  @relation(REQ-IRJSON-020) @relation(REQ-IRJSON-006) @relation(REQ-IRJSON-002)
   procedure Test_Alignment_Facts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.23 llr_21_command_ir_json_dump.4 llr_21_command_ir_json_dump.8
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Root.New_Root_Command ("alignapp", "Alignment fixture");
      Net    : Cmd.Command := Cmd.Make_Command ("net", "Network");
      Net_Id : Cmd.Command_Id;
      Host   : constant Args.Argument_Access := Strs.Create_Argument (Name => "host", Description => "Host");
   begin
      Cmd.Add_Prerequisite (Net, Aclida.CLI.Prerequisites.Predicates.Require_Predicate (Always_Ready'Access));
      Root.Add_Subcommand (App, Net, Net_Id);
      Args.Set_Group_ID (Host.all, "remote");
      Args.Set_Env_Name (Host.all, "ALIGN_HOST");
      Args.Set_Allow_Empty_Env (Host.all, True);
      Root.Add_Argument (App, Net_Id, Host);
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Noop_Hook'Access, 10);
      Root.Register_Hook (App, Hks.On_Pre_Handler, Noop_Hook'Access, Root.Get_Command_Id (App), 20);
      Root.Register_Hook (App, Hks.On_Post_Handler, Noop_Hook'Access, Net_Id, 30);
      declare
         Text     : constant String := Dump (App);
         Global_H : constant String := Slice (Text, """point"": ""on-pre-parse""", "}");
         Root_H   : constant String := Slice (Text, """point"": ""on-pre-handler""", "}");
         Net_H    : constant String := Slice (Text, """point"": ""on-post-handler""", "}");
         --  The positional object: up to the next "name" member (its arity
         --  and type objects carry none).
         Host_A   : constant String := Slice (Text, """name"": ""host""", """name"":");
         Prereq   : constant String := Slice (Text, """kind"": ""custom_predicate""", "}");
      begin
         Assert (Has (Global_H, """global"": true"), "a global hook carries ""global"": true: " & Global_H);
         Assert
           (not Has (Root_H, """global""") and then not Has (Root_H, """command"""),
            "a hook of the root command is neither global nor pathed: " & Root_H);
         Assert
           (Has (Net_H, """command"": ""net""") and then not Has (Net_H, """global"""),
            "a sub-command hook carries its path: " & Net_H);
         Assert
           (Has (Host_A, """group"": ""remote""")
            and then Has (Host_A, """x-aclida-env"": ""ALIGN_HOST""")
            and then Has (Host_A, """x-aclida-env-allow-empty"": true"),
            "a positional carries its group and env allow-empty: " & Host_A);
         Assert (Prereq /= "" and then not Has (Prereq, """predicate"""), "an unnamed predicate omits it: " & Prereq);
         Assert
           (Has (Text, """x-aclida-value-source-precedence"": [")
            and then Pos (Text, """cli""") < Pos (Text, """environment""")
            and then Pos (Text, """environment""") < Pos (Text, """configuration-provider""")
            and then Pos (Text, """configuration-provider""") < Pos (Text, """default"""),
            "the value-source precedence, highest first: " & Text);
         Assert
           (Has (Text, """conventions"": {")
            and then Has (Text, """groupOptions"": true")
            and then Has (Text, """optionSeparator"": "" """)
            and then Has (Text, """x-aclida-attached-separator"": ""="""),
            "the parsing conventions: " & Text);
         Assert
           (Pos (Text, """info"": {") < Pos (Text, """conventions"": {")
            and then Pos (Text, """conventions"": {") < Pos (Text, """command"": {"),
            "conventions sit between info and command");
      end;
   end Test_Alignment_Facts;

   --  Root metadata is dumped in the byte order of the keys, whatever the
   --  order of insertion (ADR-0033 §3, ADR-0045).
   procedure Test_Metadata_Dump_Byte_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.20
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := Root.New_Root_Command ("orderapp", "Order fixture");
      E_Acute : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);  --  dumped as \u00e9
   begin
      Root.Set_Metadata (App, E_Acute, "four");
      Root.Set_Metadata (App, "z", "three");
      Root.Set_Metadata (App, "a", "two");
      Root.Set_Metadata (App, "Z", "one");
      declare
         Text     : constant String := Dump (App);
         Metadata : constant String := Slice (Text, """metadata"": [", "]");
      begin
         Assert
           (Pos (Metadata, """Z""") < Pos (Metadata, """a""")
            and then Pos (Metadata, """a""") < Pos (Metadata, """z""")
            and then Pos (Metadata, """z""") < Pos (Metadata, """\u00e9"""),
            "metadata in byte order of the keys: " & Metadata);
      end;
   end Test_Metadata_Dump_Byte_Order;

   --  Root metadata, built-in markers, --help once (ADR-0033 §3, §4, §10.12).
   --  @relation(REQ-IRJSON-020) @relation(REQ-IRJSON-017)
   procedure Test_Metadata_And_Builtins (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.20 llr_21_command_ir_json_dump.23
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Root.New_Root_Command ("metaapp", "Metadata fixture");
      Net    : Cmd.Command := Cmd.Make_Command ("net", "Network");
      Net_Id : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (App, Net, Net_Id);
      Root.Set_Metadata (App, "homepage", "https://example.com");
      Root.Set_Metadata (App, "a-key", "first");
      Root.Register_Builtin_Shortcut_Command (App, Static_Shortcuts'Access);
      declare
         Text     : constant String := Dump (App);
         Metadata : constant String := Slice (Text, """metadata"": [", "]");
         Net_O    : constant String := Slice (Text, """name"": ""net""", "}");
      begin
         Assert (Count (Text, """metadata"": [") = 1, "metadata is a root member only: " & Text);
         Assert
           (Has (Metadata, """name"": ""homepage""") and then Has (Metadata, """value"": ""https://example.com"""),
            "a metadata pair {name, value}: " & Metadata);
         Assert (Pos (Metadata, """a-key""") < Pos (Metadata, """homepage"""), "metadata in key order: " & Metadata);
         --  Built-in commands: help, version, completion, __complete,
         --  shortcut and its add / remove / list.
         for Builtin of
           Name_List'[+"help", +"version", +"completion", +"__complete", +"shortcut", +"add", +"remove", +"list"]
         loop
            declare
               Name_Img : constant String := To_Latin_1 (Builtin);
               Node     : constant String := Slice (Text, """name"": """ & Name_Img & """", """name"": ""-");
            begin
               Assert (Has (Node, """x-aclida-builtin"": true"), Name_Img & " is built-in: " & Node);
            end;
         end loop;
         Assert (not Has (Net_O, "x-aclida-builtin"), "an application command is not built-in: " & Net_O);
         Assert (Count (Text, """name"": ""--help""") = 1, "--help is emitted once (on the root): " & Text);
         Assert
           (Has (Option_Object (Text, "--help"), """recursive"": true")
            and then Has (Option_Object (Text, "--help"), """x-aclida-builtin"": true"),
            "--help: recursive + builtin: " & Option_Object (Text, "--help"));
         Assert
           (Has (Option_Object (Text, "--version"), """x-aclida-builtin"": true"),
            "--version is built-in: " & Option_Object (Text, "--version"));
      end;
   end Test_Metadata_And_Builtins;

   --  Application-defined option types that announce an enumeration through
   --  Get_Type_Info without the members a constrained generic would fill.
   --  The dump still emits "values" and every value's "image" (llr_21 .22).
   type Empty_Enum_Option is new Args.Option with null record;

   overriding
   function Get_Type_Info (Argument_Instance : Empty_Enum_Option) return Args.Type_Info;

   type Image_Less_Enum_Option is new Args.Option with null record;

   overriding
   function Get_Type_Info (Argument_Instance : Image_Less_Enum_Option) return Args.Type_Info;

   overriding
   function Get_Type_Info (Argument_Instance : Empty_Enum_Option) return Args.Type_Info is
      pragma Unreferenced (Argument_Instance);
   begin
      return (Kind => Args.Kind_Enumeration, others => <>);
   end Get_Type_Info;

   overriding
   function Get_Type_Info (Argument_Instance : Image_Less_Enum_Option) return Args.Type_Info is
      pragma Unreferenced (Argument_Instance);
      Values : Args.Enumeration_Value_Info_Vectors.Vector := Args.Enumeration_Value_Info_Vectors.Empty_Vector;
   begin
      Args.Enumeration_Value_Info_Vectors.Append (Values, Args.Make_Enumeration_Value_Info (Value => "x", Image => ""));
      return (Kind => Args.Kind_Enumeration, Values => Values, others => <>);
   end Get_Type_Info;

   --  An enumeration extension with no declared value carries "values": []
   --  and a value with no Ada image carries "image": "" (never omitted).
   procedure Test_Enumeration_Members_Always_Emitted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.22
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := Root.New_Root_Command ("extapp", "Extension fixture");
      Empty : constant Args.Argument_Access := new Empty_Enum_Option;
      Blank : constant Args.Argument_Access := new Image_Less_Enum_Option;
   begin
      Args.Set_Name (Empty.all, "empty");
      Args.Set_Description (Empty.all, "Empty");
      Args.Set_Arity (Empty.all, Aclida.CLI.Arity.Exactly (1));
      Args.Set_Name (Blank.all, "blank");
      Args.Set_Description (Blank.all, "Blank");
      Args.Set_Arity (Blank.all, Aclida.CLI.Arity.Exactly (1));
      Root.Add_Option (App, Empty);
      Root.Add_Option (App, Blank);
      declare
         Text    : constant String := Dump (App);
         Empty_O : constant String := Option_Object (Text, "--empty");
         Blank_O : constant String := Option_Object (Text, "--blank");
      begin
         Assert
           (Has (Empty_O, """kind"": ""enumeration""")
            and then Has (Empty_O, """values"": [")
            and then Count (Slice (Empty_O, """values"": [", "]"), """value""") = 0,
            "an enumeration with no value emits values: [] " & Empty_O);
         Assert
           (Has (Blank_O, """value"": ""x""") and then Has (Blank_O, """image"": """""),
            "a value with no Ada image emits image: """" " & Blank_O);
      end;
   end Test_Enumeration_Members_Always_Emitted;

   --  A flag whose text default is empty: the dump still states its boolean
   --  default as "true" / "false" (llr_21 .18: a flag's x-aclida-default is
   --  "true" or "false"; the emission reads the Boolean, not the text).
   type Silent_Flag is new Args.Flag with null record;
   type Silent_Flag_Access is access all Silent_Flag;

   overriding
   function Get_Default_Value_As_String (Flag_Instance : access Silent_Flag) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Default_Value_As_String (Flag_Instance : access Silent_Flag) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Flag_Instance);
   begin
      return "";
   end Get_Default_Value_As_String;

   --  A flag whose default text is empty still carries its boolean default.
   procedure Test_Flag_Default_Emitted_From_Boolean (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.18
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("silentapp", "Silent flag fixture");
      Sil : constant Silent_Flag_Access := new Silent_Flag;
   begin
      Args.Set_Name (Sil.all, "silent");
      Args.Set_Description (Sil.all, "Silent");
      Root.Add_Flag (App, Args.Flag_Access (Sil));
      Root.Add_Flag (App, Args.New_Flag (Long_Name => "loud", Description => "Loud", Default_Value => True));
      declare
         Text     : constant String := Dump (App);
         Silent_O : constant String := Option_Object (Text, "--silent");
         Loud_O   : constant String := Option_Object (Text, "--loud");
      begin
         Assert
           (Has (Silent_O, """x-aclida-default"": ""false"""),
            "the boolean default is emitted although the text default is empty: " & Silent_O);
         Assert (Has (Loud_O, """x-aclida-default"": ""true"""), "a flag declared true states ""true"": " & Loud_O);
      end;
   end Test_Flag_Default_Emitted_From_Boolean;

   --  A flag declared as a standalone environment variable: its entry carries
   --  no "type" object, because a flag has no x-aclida-type (llr_21 .22: the
   --  typed-value omission rule for flags, applied to the environment entry).
   procedure Test_Flag_Environment_Entry_Has_No_Type (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.22
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Root.New_Root_Command ("flagenv", "Flag environment fixture");
      Flag : constant Args.Flag_Access := Args.New_Flag (Long_Name => "quiet", Description => "Quiet");
   begin
      Root.Add_Environment_Variable (App, Args.To_Argument_Access (Flag));
      declare
         Text       : constant String := Dump (App);
         Entry_Text : constant String := Slice (Text, """name"": ""quiet""", "]");
      begin
         Assert (Has (Entry_Text, """name"": ""quiet"""), "the flag is listed as an environment entry: " & Text);
         Assert (not Has (Entry_Text, """type"": {"), "a flag environment entry carries no type object: " & Entry_Text);
      end;
   end Test_Flag_Environment_Entry_Has_No_Type;

   --  x-aclida-type of every value kind, acceptedValues, flags and untyped
   --  options carry none (ADR-0033 §5, §10.3, §10.10).
   --  @relation(REQ-IRJSON-019)
   procedure Test_Typed_Kinds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.22
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Root.New_Root_Command ("typeapp", "Type fixture");
      Port   : constant Args.Argument_Access := Ports.Create_Option (Long_Name => "port", Description => "Port");
      Byte   : constant Args.Argument_Access := Bytes.Create_Option (Long_Name => "byte", Description => "Byte");
      Ratio  : constant Args.Argument_Access := Ratios.Create_Option (Long_Name => "ratio", Description => "Ratio");
      Step   : constant Args.Argument_Access := Steps.Create_Option (Long_Name => "step", Description => "Step");
      Color  : constant Args.Argument_Access := Shades.Create_Option (Long_Name => "color", Description => "Color");
      Word   : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "word", Description => "Word");
      Mode   : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "mode", Description => "Mode");
      Quiet  : constant Args.Flag_Access := Args.New_Flag (Long_Name => "quiet", Description => "Quiet");
      Allow  : Strs.Value_Vector;
      Banned : Strs.Value_Vector;
   begin
      Shades.Set_Value_Description (Green, "The green one");
      Shades.Add_Alias_For (Color, Blue, "azure");
      Strs.Length_In_Range (Word, 2, 8);
      Strs.Require_Non_Empty (Word);
      Strs.Require_Prefix (Word, "w-");
      Strs.Allow_Only_Characters (Word, "abcw-");
      Strs.Value_Vectors.Append (Banned, "w-bad");
      Strs.Forbid_Values (Word, Banned);
      Strs.Value_Vectors.Append (Allow, "fast");
      Strs.Value_Vectors.Append (Allow, "slow");
      Strs.Allow_Values (Mode, Allow);
      Root.Add_Option (App, Port);
      Root.Add_Option (App, Byte);
      Root.Add_Option (App, Ratio);
      Root.Add_Option (App, Step);
      Root.Add_Option (App, Color);
      Root.Add_Option (App, Word);
      Root.Add_Option (App, Mode);
      Root.Add_Flag (App, Quiet);
      Root.Add_Environment_Variable
        (App, Bools.Create_Environment_Variable (Name => "T_BOOL", Enable_Numeric => False));
      Root.Add_Environment_Variable
        (App, Bools.Create_Presence_Environment_Variable (Name => "T_FORCE", Presence_Means => True));
      declare
         Text    : constant String := Dump (App);
         Port_O  : constant String := Option_Object (Text, "--port");
         Byte_O  : constant String := Option_Object (Text, "--byte");
         Ratio_O : constant String := Option_Object (Text, "--ratio");
         Step_O  : constant String := Option_Object (Text, "--step");
         Color_O : constant String := Option_Object (Text, "--color");
         Word_O  : constant String := Option_Object (Text, "--word");
         Mode_O  : constant String := Option_Object (Text, "--mode");
         Quiet_O : constant String := Option_Object (Text, "--quiet");
         Bool_E  : constant String := Slice (Text, """name"": ""T_BOOL""", """name"": ""T_FORCE""");
         Force_E : constant String := Slice (Text, """name"": ""T_FORCE""", "]");
      begin
         Assert
           (Has (Port_O, """kind"": ""integer""")
            and then Has (Port_O, """minimum"": ""1""")
            and then Has (Port_O, """maximum"": ""65535""")
            and then Has (Port_O, """acceptsRadix"": true"),
            "integer: kind, string bounds, radix: " & Port_O);
         Assert
           (Pos (Port_O, """arguments"": [") < Pos (Port_O, """x-aclida-type"""),
            "x-aclida-type sits on the value holder: " & Port_O);
         Assert
           (Has (Byte_O, """kind"": ""modular""") and then Has (Byte_O, """modulus"": ""256"""),
            "modular: kind and modulus: " & Byte_O);
         Assert
           (Has (Ratio_O, """kind"": ""float""") and then Has (Ratio_O, """digits"": 6"),
            "float: kind and digits: " & Ratio_O);
         Assert
           (Has (Step_O, """kind"": ""fixed_point""") and then Has (Step_O, """delta"": ""0.25"""),
            "fixed point: kind and delta: " & Step_O);
         Assert
           (Has (Color_O, """kind"": ""enumeration""")
            and then Has (Color_O, """value"": ""green""")
            and then Has (Color_O, """image"": ""GREEN""")
            and then Has (Color_O, """description"": ""The green one""")
            and then Has (Color_O, """azure""")
            and then Has (Color_O, """caseInsensitive"": true"),
            "enumeration: values with image, description, aliases: " & Color_O);
         Assert
           (Has (Color_O, """acceptedValues"": [")
            and then Pos (Color_O, """acceptedValues""") < Pos (Color_O, """x-aclida-type""")
            and then Count (Slice (Color_O, """acceptedValues"": [", "]"), """azure""") = 0,
            "acceptedValues: the canonical spellings only (no alias): " & Color_O);
         Assert
           (Has (Word_O, """kind"": ""string""")
            and then Has (Word_O, """length"": {")
            and then Has (Word_O, """nonEmpty"": true")
            and then Has (Word_O, """prefix"": ""w-""")
            and then Has (Word_O, """charset"": ""abcw-""")
            and then Has (Word_O, """forbiddenValues"": ["),
            "string constraints: " & Word_O);
         Assert
           (Has (Mode_O, """allowedValues"": [")
            and then Has (Mode_O, """acceptedValues"": [")
            and then Has (Mode_O, """x-aclida-allowed"""),
            "a string allowed-value set: allowedValues, acceptedValues, the help text: " & Mode_O);
         Assert (not Has (Quiet_O, "x-aclida-type"), "a flag carries no x-aclida-type: " & Quiet_O);
         Assert (Has (Quiet_O, """x-aclida-default"": ""false"""), "a flag default is ""true""/""false"": " & Quiet_O);
         Assert
           (Has (Bool_E, """kind"": ""boolean""")
            and then Has (Bool_E, """booleanForms"": {")
            and then Has (Bool_E, """numeric"": false")
            and then Has (Bool_E, """yesNo"": true"),
            "boolean: the forms in effect: " & Bool_E);
         Assert
           (Has (Force_E, """kind"": ""boolean_presence""") and then Has (Force_E, """presenceMeans"": true"),
            "presence variable: kind boolean_presence + presenceMeans: " & Force_E);
      end;
   end Test_Typed_Kinds;

   --  Defaults (string, array, explicit empty), the unbounded arity and the
   --  positional value facets (ADR-0033 §4, §6, §8).
   --  @relation(REQ-IRJSON-019)
   procedure Test_Defaults_Arity_Positionals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.22
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Root.New_Root_Command ("defapp", "Default fixture");
      Tags   : constant Args.Argument_Access :=
        Strs.Create_Option
          (Long_Name   => "tag",
           Description => "Tags",
           Arity_In    => Args.One_Plus,
           Delimiters  => Args.To_Delimiter_Set (","),
           Defaults    => Two_Values);
      Empty  : constant Args.Argument_Access :=
        Strs.Create_Option (Long_Name => "suffix", Description => "Suffix", Default => "");
      Many   : constant Args.Argument_Access :=
        Strs.Create_Option (Long_Name => "item", Description => "Items", Arity_In => Args.One_Plus);
      Target : constant Args.Argument_Access :=
        Strs.Create_Argument
          (Name                => "target",
           Description         => "Target host",
           Arity_In            => Aclida.CLI.Arity.Optional,
           Is_Deprecated       => True,
           Deprecation_Message => "use --host",
           Category            => Network_Cat'Access,
           Value_Hint          => Aclida.CLI.Completion.Hostname,
           Sensitive           => True,
           Default             => "localhost");
      Files  : constant Args.Argument_Access :=
        Strs.Create_Argument (Name => "files", Description => "Files", Arity_In => Aclida.CLI.Arity.One_Plus);
   begin
      Root.Add_Option (App, Tags);
      Root.Add_Option (App, Empty);
      Root.Add_Option (App, Many);
      Root.Add_Option (App, Target);
      Root.Add_Option (App, Files);
      declare
         Text     : constant String := Dump (App);
         Tags_O   : constant String := Option_Object (Text, "--tag");
         Empty_O  : constant String := Option_Object (Text, "--suffix");
         Many_O   : constant String := Option_Object (Text, "--item");
         Target_O : constant String := Slice (Text, """name"": ""target""", """name"": ""files""");
         Files_O  : constant String := Slice (Text, """name"": ""files""", "}");
      begin
         Assert
           (Has (Tags_O, """x-aclida-default"": [") and then Pos (Tags_O, """a""") < Pos (Tags_O, """b"""),
            "several defaults: an array of strings in order: " & Tags_O);
         Assert (Has (Empty_O, """x-aclida-default"": """""), """"" is an explicit empty default: " & Empty_O);
         Assert
           (Has (Many_O, """minimum"": 1") and then not Has (Many_O, """maximum"""),
            "an unbounded holder omits its maximum: " & Many_O);
         Assert (not Has (Text, "1024"), "the 1024 sentinel is retired");
         Assert
           (Has (Target_O, """x-aclida-default"": ""localhost""")
            and then Has (Target_O, """kind"": ""string""")
            and then Has (Target_O, """x-aclida-category"": {")
            and then Has (Target_O, """x-aclida-sensitive"": true")
            and then Has (Target_O, """x-aclida-completion-hint"": ""hostname""")
            and then Has (Target_O, """x-aclida-deprecated"": true")
            and then Has (Target_O, """x-aclida-deprecation-message"": ""use --host"""),
            "the positional value facets: " & Target_O);
         Assert
           (Has (Target_O, """minimum"": 0") and then Has (Target_O, """maximum"": 1"),
            "a bounded positional keeps its maximum: " & Target_O);
         Assert
           (Has (Files_O, """minimum"": 1") and then not Has (Files_O, """maximum"""),
            "an unbounded positional omits its maximum: " & Files_O);
      end;
   end Test_Defaults_Arity_Positionals;

   --  The x-aclida-environments entry shape (ADR-0033 §6).
   --  @relation(REQ-IRJSON-013) @relation(REQ-IRJSON-017)
   procedure Test_Environment_Entry_Shape (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.16 llr_21_command_ir_json_dump.20
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Root.New_Root_Command ("envshape", "Env fixture");
      Net    : Cmd.Command := Cmd.Make_Command ("net", "Network");
      Net_Id : Cmd.Command_Id;
      Two    : Strs.Value_Vector;
   begin
      Root.Add_Subcommand (App, Net, Net_Id);
      Strs.Value_Vectors.Append (Two, "x");
      Strs.Value_Vectors.Append (Two, "y");
      Root.Add_Environment_Variable
        (App,
         Strs.Create_Environment_Variable
           (Name            => "E_FULL",
            Description     => "Full entry",
            Category        => Network_Cat'Access,
            Sensitive       => True,
            Allow_Empty_Env => True,
            Defaults        => Two));
      Root.Add_Environment_Variable
        (App,
         Net_Id,
         Strs.Create_Environment_Variable
           (Name => "E_KEY", Description => "Key", Arity_In => Args.Required_Single_Arity, Hidden => True),
         Inheritable => False);
      declare
         Text   : constant String := Dump (App);
         Full_E : constant String := Slice (Text, """name"": ""E_FULL""", """x-aclida-constraints""");
         Key_E  : constant String := Slice (Text, """name"": ""E_KEY""", "]");
      begin
         Assert
           (Has (Full_E, """default"": [")
            and then Pos (Full_E, """x""") < Pos (Full_E, """y""")
            and then Has (Full_E, """type"": {")
            and then Has (Full_E, """sensitive"": true")
            and then Has (Full_E, """allowEmpty"": true")
            and then Has (Full_E, """category"": {")
            and then Has (Full_E, """recursive"": true"),
            "a full entry, camelCase keys: " & Full_E);
         Assert
           (not Has (Full_E, "x-aclida-default") and then not Has (Full_E, "x-aclida-inheritable"),
            "no aclida-1 entry keys: " & Full_E);
         Assert
           (Has (Key_E, """required"": true")
            and then Has (Key_E, """hidden"": true")
            and then not Has (Key_E, """recursive"""),
            "a required, hidden, non-inheritable entry: " & Key_E);
         Assert
           (Pos (Text, """name"": ""E_KEY""") < Pos (Text, """name"": ""E_FULL"""),
            "each entry sits on its declaring node (net before the root's tail): " & Text);
      end;
   end Test_Environment_Entry_Shape;

   --  Root constraints: every relationship kind, a value-driven helper, a
   --  generic rule, references with their command path (ADR-0033 §9,
   --  §10.5, §10.6).
   --  @relation(REQ-IRJSON-021)
   procedure Test_Constraints (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.24
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := Root.New_Root_Command ("ruleapp", "Constraint fixture");
      Net     : Cmd.Command := Cmd.Make_Command ("net", "Network");
      Up      : Cmd.Command := Cmd.Make_Command ("up", "Bring up");
      Net_Id  : Cmd.Command_Id;
      Up_Id   : Cmd.Command_Id;
      Verbose : constant Args.Argument_Access := Args.Argument_Access (Args.New_Flag (Long_Name => "verbose"));
      Quiet   : constant Args.Argument_Access := Args.Argument_Access (Args.New_Flag (Long_Name => "quiet"));
      Port    : constant Args.Argument_Access := Ports.Create_Option (Long_Name => "port", Description => "Port");
      Host    : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "host", Description => "Host");
      Color   : constant Args.Argument_Access := Shades.Create_Option (Long_Name => "color", Description => "Color");
      Link    : constant Args.Argument_Access := Strs.Create_Argument (Name => "link", Description => "Link");
   begin
      Root.Add_Subcommand (App, Net, Net_Id);
      Root.Add_Subcommand (App, Net_Id, Up, Up_Id);
      Root.Add_Flag (App, Args.Flag_Access (Verbose));
      Root.Add_Flag (App, Args.Flag_Access (Quiet));
      Root.Add_Option (App, Net_Id, Port);
      Root.Add_Option (App, Net_Id, Host);
      Root.Add_Option (App, Up_Id, Color);
      Root.Add_Option (App, Up_Id, Link);
      Root.Add_Constraint (App, TR.Mutually_Exclusive ([Verbose, Quiet]));
      Root.Add_Constraint (App, TR.At_Least_One ([Port, Host]));
      Root.Add_Constraint (App, TR.Exactly_One ([Verbose, Quiet]));
      Root.Add_Constraint (App, TR.Co_Occurring ([Port, Host]));
      Root.Add_Constraint (App, TR.Requires (Host, Port));
      Root.Add_Constraint (App, TR.Implies (Port, Verbose));
      Root.Add_Constraint (App, TR.Conflicts (Quiet, Color));
      Root.Add_Constraint
        (App, Shades.When_Value_Requires (Option_Instance => Color, Value => Blue, Required_Args => [Link]));
      Root.Add_Constraint
        (App, Ports.When_Greater_Than_Requires (Option_Instance => Port, Threshold => 1024, Required_Args => [Host]));
      Root.Add_Constraint
        (App,
         Rules.With_Id
           (Rules.As_Warning
              (Rules.Rule
                 (Cond.Make_And_Condition (Cond.Present (Host), Cond.Make_Not_Condition (Cond.Absent (Link))),
                  Eff.Make_Or_Effect (Eff.Fail_With_Message ("boom"), Eff.Must_Have_One ([Port, Color])),
                  "Custom check")),
            "rule-1"));
      declare
         Text  : constant String := Dump (App);
         Block : constant String := Slice (Text, """x-aclida-constraints"": [", ASCII.LF & "    ]");
      begin
         Assert (Count (Text, """x-aclida-constraints""") = 1, "constraints sit on the root only: " & Text);
         for Kind of
           Name_List'
             [+"mutually-exclusive",
              +"at-least-one",
              +"exactly-one",
              +"co-occurring",
              +"requires",
              +"implies",
              +"conflicts"]
         loop
            Assert
              (Has (Block, """kind"": """ & To_Latin_1 (Kind) & """"),
               "relationship kind " & To_Latin_1 (Kind) & ": " & Block);
         end loop;
         Assert (Count (Block, """kind"": ""value""") = 2, "two value-driven rules: " & Block);
         Assert (Count (Block, """kind"": ""rule""") = 1, "one generic rule: " & Block);
         Assert (Count (Block, """severity"": ""error""") = 9, "nine error rules: " & Block);
         Assert (Has (Block, """severity"": ""warning"""), "As_Warning: " & Block);
         Assert (Has (Block, """id"": ""rule-1"""), "With_Id: " & Block);
         Assert (Has (Block, """message"": ""Custom check"""), "the rule message: " & Block);
         --  References: the help spelling, the command path below the root
         Assert (Has (Block, """name"": ""--verbose""" & ASCII.LF), "a root reference has no command: " & Block);
         Assert
           (Has (Block, """name"": ""--port""," & ASCII.LF) and then Has (Block, """command"": ""net"""),
            "a sub-command reference: " & Block);
         Assert
           (Has (Block, """name"": ""link""") and then Has (Block, """command"": ""net up"""),
            "a nested positional reference: name + space-separated path: " & Block);
         --  Directional kinds: the source first
         declare
            Requires_E : constant String := Slice (Block, """kind"": ""requires""", """kind""");
         begin
            Assert
              (Pos (Requires_E, """--host""") < Pos (Requires_E, """--port"""),
               "requires: the source first: " & Requires_E);
         end;
         --  Value-driven trees
         Assert
           (Has (Block, """op"": ""eq""") and then Has (Block, """value"": ""blue"""),
            "When_Value_Requires: an eq node with the value image: " & Block);
         Assert
           (Has (Block, """op"": ""gt""") and then Has (Block, """value"": ""1024"""),
            "When_Greater_Than_Requires: a gt node: " & Block);
         Assert (Has (Block, """op"": ""must-have"""), "a must-have effect: " & Block);
         --  The generic rule's trees
         declare
            Rule_E : constant String := Slice (Block, """kind"": ""rule""", """kind""");
         begin
            Assert
              (Has (Rule_E, """when"": {")
               and then Has (Rule_E, """op"": ""and""")
               and then Has (Rule_E, """op"": ""not""")
               and then Has (Rule_E, """op"": ""present""")
               and then Has (Rule_E, """op"": ""absent""")
               and then Has (Rule_E, """of"": ["),
               "the condition tree: " & Rule_E);
            Assert
              (Has (Rule_E, """then"": {")
               and then Has (Rule_E, """op"": ""or""")
               and then Has (Rule_E, """op"": ""fail""")
               and then Has (Rule_E, """message"": ""boom""")
               and then Has (Rule_E, """op"": ""must-have-one""")
               and then Has (Rule_E, """args"": ["),
               "the effect tree: " & Rule_E);
            Assert (not Has (Rule_E, """members"""), "a generic rule has no members: " & Rule_E);
         end;
      end;
   end Test_Constraints;

   --  Per-command parser setting overrides (ADR-0033 §3).
   --  @relation(REQ-IRJSON-020)
   procedure Test_Command_Overrides (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.23
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Root.New_Root_Command ("ovrapp", "Override fixture");
      Loose    : Cmd.Command := Cmd.Make_Command ("loose", "Loose");
      Plain    : Cmd.Command := Cmd.Make_Command ("plain", "Plain");
      Loose_Id : Cmd.Command_Id;
      Plain_Id : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (App, Loose, Loose_Id);
      Root.Add_Subcommand (App, Plain, Plain_Id);
      Root.Set_Unknown_Parameter_Mode (App, Loose_Id, Aclida.CLI.Parsing.Parser.Mode_Permissive);
      Root.Set_Collected_Argument_Warning (App, Loose_Id, False);
      declare
         Text    : constant String := Dump (App);
         Loose_O : constant String := Slice (Text, """name"": ""loose""", "}");
         Plain_O : constant String := Slice (Text, """name"": ""plain""", "}");
      begin
         Assert
           (Has (Loose_O, """x-aclida-unknown-params"": ""permissive""")
            and then Has (Loose_O, """x-aclida-collected-argument-warning"": false"),
            "the overrides on their command: " & Loose_O);
         Assert
           (not Has (Plain_O, "x-aclida-unknown-params") and then not Has (Plain_O, "x-aclida-collected"),
            "no override, no member: " & Plain_O);
      end;
   end Test_Command_Overrides;

   --  Shared fixtures of the facet tests below (library level: the handles
   --  and the function access values must outlive every test).
   Ops_Category : aliased constant Args.Category_Description := Args.Make_Category (Name => "Ops", Description => "");

   --  A completion provider with no candidate (the provider marker is what
   --  the dump carries).
   function No_Completion (Incomplete : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Completion.Completion_Result is
      pragma Unreferenced (Incomplete);
      Result : Aclida.CLI.Completion.Completion_Result;
   begin
      return Result;
   end No_Completion;

   --  A validator that accepts every value (validator presence is the fact).
   function Accept_Any (Value : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Types.Validation_Result is
      pragma Unreferenced (Value);
   begin
      return Aclida.CLI.Types.Validation_Success;
   end Accept_Any;

   --  Short-only options: the short spelling is the name, no alias; the
   --  option object carries its effective occurrence policy and "required"
   --  (llr_21.17), a flag object neither (llr_21.17: "Flag objects never carry
   --  it"); a constraint reference to a short-only option is its short
   --  spelling (llr_21.24). The sensitive, group and completion facets are
   --  checked as well (llr_21.15, review-verified).
   --  @relation(REQ-IRJSON-017)
   procedure Test_Short_Only_Option_Facets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.17 llr_21_command_ir_json_dump.24
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := Root.New_Root_Command ("shortapp", "Short-only fixture");
      Pick  : constant Args.Argument_Access :=
        Strs.Create_Option
          (Short_Name          => 'p',
           Description         => "Port by short name",
           Required            => True,
           Occurrences         => Aclida.CLI.Occurrences.Repeatable,
           Sensitive           => True,
           Group_ID            => "net",
           Completion_Provider => No_Completion'Access);
      Quiet : constant Args.Argument_Access := Args.Argument_Access (Args.New_Flag (Short_Name => 'q'));
   begin
      Root.Add_Option (App, Pick);
      Root.Add_Flag (App, Args.Flag_Access (Quiet));
      --  A reference to a short-only option is named by its short spelling.
      Root.Add_Constraint (App, TR.Requires (Pick, Quiet));
      declare
         Text      : constant String := Dump (App);
         --  The value holder of a short-only option is named "-p" too: the
         --  option object runs to the next flag, not to the holder.
         Pick_O    : constant String := Slice (Text, """name"": ""-p""", """name"": ""-q""");
         --  The option's own members precede its value holder ("arguments").
         Pick_Head : constant String := Slice (Pick_O, """name"": ""-p""", """arguments""");
         Quiet_O   : constant String := Option_Object (Text, "-q");
      begin
         Assert
           (Has (Pick_O, """name"": ""-p""") and then not Has (Pick_O, """aliases"""),
            "a short-only option is named by its short spelling, with no alias: " & Pick_O);
         Assert
           (Has (Pick_Head, """required"": true"),
            "a Required option carries required: true on its own object: " & Pick_Head);
         Assert
           (Has (Pick_O, """x-aclida-occurrences"": ""repeatable"""),
            "the effective occurrence policy of the option is carried: " & Pick_O);
         Assert
           (Has (Pick_O, """x-aclida-sensitive"": true")
            and then Has (Pick_O, """group"": ""net""")
            and then Has (Pick_O, """x-aclida-completion-provider"": true"),
            "sensitive, group and the completion provider marker: " & Pick_O);
         Assert (Has (Quiet_O, """name"": ""-q"""), "a short-only flag is named by its short spelling: " & Quiet_O);
         Assert
           (not Has (Quiet_O, """required""") and then not Has (Quiet_O, """x-aclida-occurrences"""),
            "a flag object carries neither required nor a multi-occurrence policy: " & Quiet_O);
         Assert
           (Pos (Text, """name"": ""-p""", Pos (Text, """x-aclida-constraints""")) > 0,
            "a constraint reference to a short-only option is its short spelling");
      end;
   end Test_Short_Only_Option_Facets;

   --  An option whose long name carries its own dashes is emitted with
   --  exactly two dashes (the dashes are normalized, not doubled).
   --  @relation(REQ-IRJSON-012)
   procedure Test_Dashed_Long_Name_Normalized (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.17
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("dashapp", "Dash fixture");
      Opt : constant Args.Argument_Access :=
        Strs.Create_Option
          (Long_Name   => "--dashed-opt",
           Description => "Dashed",
           Required    => True,
           Occurrences => Aclida.CLI.Occurrences.Repeatable);
   begin
      Root.Add_Option (App, Opt);
      declare
         Text     : constant String := Dump (App);
         Opt_O    : constant String := Option_Object (Text, "--dashed-opt");
         Opt_Head : constant String := Slice (Opt_O, """name"": ""--dashed-opt""", """arguments""");
      begin
         Assert (Has (Opt_O, """name"": ""--dashed-opt"""), "the dashes are kept once: " & Opt_O);
         Assert (not Has (Text, "----"), "no quadruple dash anywhere: " & Text);
         Assert (Has (Opt_O, "DASHED_OPT"), "the value placeholder is built from the stripped name: " & Opt_O);
         Assert
           (Has (Opt_Head, """required"": true") and then Has (Opt_O, """x-aclida-occurrences"": ""repeatable"""),
            "the option's own required and occurrence members (llr_21.17): " & Opt_Head);
      end;
   end Test_Dashed_Long_Name_Normalized;

   --  String facets carried one bound at a time, a suffix, a substring, a
   --  forbidden character set, and the validator markers (llr_21.22, .24).
   --  @relation(REQ-IRJSON-019)
   procedure Test_String_Facets_One_Bound_At_A_Time (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.22
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Root.New_Root_Command ("strapp", "String facets");
      Min_Only : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "min-only", Description => "Min");
      Max_Only : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "max-only", Description => "Max");
      Suffixed : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "suffixed", Description => "Suf");
      Contains : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "contains", Description => "Sub");
      Charset  : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "charset", Description => "Chars");
      Checked  : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "checked", Description => "Val");
      Plain_V  : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "plain-v", Description => "V");
      Typed_V  : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "typed-v", Description => "T");
   begin
      Strs.Add_Validator (Plain_V, Accept_Any'Access);
      Strs.Set_Type_Validator (Typed_V, Accept_Any'Access);
      Root.Add_Option (App, Plain_V);
      Root.Add_Option (App, Typed_V);
      Strs.Length_At_Least (Min_Only, 2);
      Strs.Length_At_Most (Max_Only, 5);
      Strs.Require_Suffix (Suffixed, ".txt");
      Strs.Require_Substring (Contains, "abc");
      Strs.Forbid_Characters (Charset, "/");
      Strs.Add_Validator (Checked, Accept_Any'Access);
      Strs.Set_Type_Validator (Checked, Accept_Any'Access);
      Root.Add_Option (App, Min_Only);
      Root.Add_Option (App, Max_Only);
      Root.Add_Option (App, Suffixed);
      Root.Add_Option (App, Contains);
      Root.Add_Option (App, Charset);
      Root.Add_Option (App, Checked);
      declare
         Text      : constant String := Dump (App);
         Min_O     : constant String := Option_Object (Text, "--min-only");
         Max_O     : constant String := Option_Object (Text, "--max-only");
         Suffix_O  : constant String := Option_Object (Text, "--suffixed");
         Contain_O : constant String := Option_Object (Text, "--contains");
         Charset_O : constant String := Option_Object (Text, "--charset");
         Checked_O : constant String := Option_Object (Text, "--checked");
      begin
         --  The length object only: the holder arity carries its own maximum.
         declare
            Min_Len : constant String := Slice (Min_O, """length"": {", "}");
            Max_Len : constant String := Slice (Max_O, """length"": {", "}");
         begin
            Assert
              (Has (Min_Len, """minimum"": 2") and then not Has (Min_Len, """maximum"""),
               "a lower length bound alone: " & Min_Len);
            Assert
              (Has (Max_Len, """maximum"": 5") and then not Has (Max_Len, """minimum"""),
               "an upper length bound alone: " & Max_Len);
         end;
         Assert (Has (Suffix_O, """suffix"": "".txt"""), "the suffix facet: " & Suffix_O);
         Assert (Has (Contain_O, """contains"": ""abc"""), "the substring facet: " & Contain_O);
         Assert (Has (Charset_O, """forbiddenCharset"": "), "the forbidden character set: " & Charset_O);
         Assert
           (Has (Checked_O, """count"": 1") and then Has (Checked_O, """typeValidator"": true"),
            "the validator markers: " & Checked_O);
         --  Each marker alone: a validator without a type validator, and the
         --  reverse (the validator presence is one fact, the type validator another).
         Assert
           (Has (Option_Object (Text, "--plain-v"), """count"": 1")
            and then Has (Option_Object (Text, "--plain-v"), """typeValidator"": false"),
            "a validator alone: count 1, no type validator");
         Assert
           (Has (Option_Object (Text, "--typed-v"), """typeValidator"": true")
            and then Has (Option_Object (Text, "--typed-v"), """count"": 0"),
            "a type validator alone: an empty validator count");
      end;
   end Test_String_Facets_One_Bound_At_A_Time;

   --  Boolean spellings in effect on a positional: every form of the
   --  environment Boolean is accepted, and a category without description
   --  carries its name only.  The positional without description has no
   --  description member (ADR-0033 §6, §10.5).
   --  @relation(REQ-IRJSON-019)
   procedure Test_Boolean_Spellings_And_Bare_Positional (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.22 llr_21_command_ir_json_dump.8
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := Root.New_Root_Command ("boolapp", "Boolean fixture");
      Trace : constant Args.Argument_Access :=
        Bools.Create_Environment_Variable (Name => "TRACE", Description => "Trace switch");
      Bare  : constant Args.Argument_Access := Strs.Create_Argument (Name => "bare", Category => Ops_Category'Access);
      --  Only the true/false spelling pair: every other form switched off.
      Quiet : constant Args.Argument_Access :=
        Bools.Create_Environment_Variable
          (Name => "QUIET", Enable_Numeric => False, Enable_Yes_No => False, Enable_On_Off => False);
   begin
      Root.Add_Argument (App, Trace);
      Root.Add_Argument (App, Bare);
      Root.Add_Argument (App, Quiet);
      declare
         Text    : constant String := Dump (App);
         Trace_O : constant String := Slice (Text, """name"": ""TRACE""", """name"": ""bare""");
         Bare_O  : constant String := Slice (Text, """name"": ""bare""", "}");
         Quiet_O : constant String := Slice (Text, """name"": ""QUIET""", "x-aclida-type");
      begin
         Assert
           (Has (Quiet_O, """acceptedValues"": [")
            and then Has (Quiet_O, """true""")
            and then Has (Quiet_O, """false""")
            and then not Has (Quiet_O, """yes""")
            and then not Has (Quiet_O, """on"""),
            "a Boolean with its yes/no, numeric and on/off forms off accepts true and false only: " & Quiet_O);
         Assert
           (Has (Trace_O, """acceptedValues"": [")
            and then Has (Trace_O, """on""")
            and then Has (Trace_O, """off""")
            and then Has (Trace_O, """yes""")
            and then Has (Trace_O, """1"""),
            "every Boolean spelling of an enabled form is accepted: " & Trace_O);
         --  Both positionals are bound to their environment variable: the
         --  effective name and the always-emitted allow-empty toggle (llr_21.8).
         Assert
           (Has (Trace_O, """x-aclida-env"": ""TRACE""") and then Has (Trace_O, """x-aclida-env-allow-empty"": false"),
            "a positional bound to an environment variable carries its name and toggle: " & Trace_O);
         --  QUIET is the last positional: its members follow its name, after
         --  every TRACE member, so the check cannot be met by TRACE's toggle.
         declare
            Quiet_At   : constant Natural := Pos (Text, """name"": ""QUIET""");
            Quiet_Rest : constant String := (if Quiet_At = 0 then "" else Text (Quiet_At .. Text'Last));
         begin
            Assert
              (Has (Quiet_Rest, """x-aclida-env"": ""QUIET""")
               and then Has (Quiet_Rest, """x-aclida-env-allow-empty"": false"),
               "the second bound positional carries its name and toggle: " & Quiet_Rest);
         end;
         declare
            Cat_O : constant String := Slice (Text, """x-aclida-category""", "}");
         begin
            Assert
              (Has (Cat_O, """name"": ""Ops""") and then not Has (Cat_O, """description"""),
               "a category without description carries its name only: " & Cat_O);
         end;
         Assert
           (not Has (Slice (Text, """name"": ""bare""", "x-aclida-category"), """description"""),
            "a positional without description omits the member: " & Bare_O);
      end;
   end Test_Boolean_Spellings_And_Bare_Positional;

   --  The object of prerequisite Kind (its lowercase kind member), from that
   --  member to the next object's kind member, or to the end of the text.
   function Prerequisite_Object (Text : String; Kind : String) return String is
      Start : constant Natural := Pos (Text, """kind"": """ & Kind & """");
      Close : Natural;
   begin
      if Start = 0 then
         return "";
      end if;
      --  A prerequisite object holds no nested object: its brace closes it.
      Close := Pos (Text, "}", Start);
      return Text (Start .. (if Close = 0 then Text'Last else Close - 1));
   end Prerequisite_Object;

   --  The value of the first "op" member of Tree ("" when there is none).
   function First_Op (Tree : String) return String is
      Key   : constant String := """op"": """;
      Start : constant Natural := Pos (Tree, Key);
      Stop  : Natural;
   begin
      if Start = 0 then
         return "";
      end if;
      Stop := Pos (Tree, """", Start + Key'Length);
      return Tree (Start + Key'Length .. Stop - 1);
   end First_Op;

   --  The members of the node whose op is Op: from its op member to the next
   --  node's op member, or to the end of Tree ("" when there is no such node).
   function Op_Node (Tree : String; Op : String) return String is
      Start : constant Natural := Pos (Tree, """op"": """ & Op & """");
      Next  : Natural;
   begin
      if Start = 0 then
         return "";
      end if;
      Next := Pos (Tree, """op"": """, Start + 1);
      return Tree (Start .. (if Next = 0 then Tree'Last else Next - 1));
   end Op_Node;

   --  The text from the first occurrence of Anchor to the end of Text ("" when
   --  Anchor is absent).
   function From_Anchor (Text : String; Anchor : String) return String is
      Start : constant Natural := Pos (Text, Anchor);
   begin
      return (if Start = 0 then "" else Text (Start .. Text'Last));
   end From_Anchor;

   --  The N-th constraint entry of a constraint block: from its kind member to
   --  the next entry's kind member, or to the end of the block.
   function Constraint_Entry (Block : String; N : Positive) return String is
      Start  : Natural := 0;
      Cursor : Positive := 1;
   begin
      for I in 1 .. N loop
         Start := Pos (Block, """kind"": """, Cursor);
         exit when Start = 0;
         Cursor := Start + 1;
      end loop;
      if Start = 0 then
         return "";
      end if;
      declare
         Next : constant Natural := Pos (Block, """kind"": """, Start + 1);
      begin
         return Block (Start .. (if Next = 0 then Block'Last else Next - 1));
      end;
   end Constraint_Entry;

   --  The prerequisite kinds: metadata, file, directory, environment, and a
   --  named custom predicate with its failure message (ADR-0033 §3).
   --  @relation(REQ-IRJSON-020)
   procedure Test_Prerequisite_Kinds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.5
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Root.New_Root_Command ("preapp", "Prerequisite fixture");
      Net    : Cmd.Command := Cmd.Make_Command ("net", "Network");
      Net_Id : Cmd.Command_Id;
   begin
      Cmd.Add_Prerequisite (Net, Aclida.CLI.Prerequisites.Require_Metadata ("ready-key"));
      Cmd.Add_Prerequisite (Net, Aclida.CLI.Prerequisites.Require_Metadata_Value ("mode-key", "fast"));
      Cmd.Add_Prerequisite (Net, Aclida.CLI.Prerequisites.Require_File ("/etc/aclida.toml"));
      Cmd.Add_Prerequisite (Net, Aclida.CLI.Prerequisites.Require_Directory ("/var/cache/aclida"));
      Cmd.Add_Prerequisite (Net, Aclida.CLI.Prerequisites.Require_Environment ("ACLIDA_HOME_X"));
      Cmd.Add_Prerequisite (Net, Aclida.CLI.Prerequisites.Require_Environment_Value ("ACLIDA_MODE_X", "live"));
      Cmd.Add_Prerequisite
        (Net,
         Aclida.CLI.Prerequisites.Predicates.Require_Predicate
           (Predicate => Always_Ready'Access, Predicate_Name => "ready-check", Message => "the service is not ready"));
      Root.Add_Subcommand (App, Net, Net_Id);
      declare
         Text : constant String := Dump (App);
         --  One object per prerequisite: its lowercase kind, then only its own
         --  payload members, then its message when one is declared (llr_21.5).
         MK   : constant String := Prerequisite_Object (Text, "metadata_key_present");
         MKE  : constant String := Prerequisite_Object (Text, "metadata_key_equals");
         FE   : constant String := Prerequisite_Object (Text, "file_exists");
         DE   : constant String := Prerequisite_Object (Text, "directory_exists");
         EP   : constant String := Prerequisite_Object (Text, "environment_variable_present");
         EE   : constant String := Prerequisite_Object (Text, "environment_variable_equals");
         CP   : constant String := Prerequisite_Object (Text, "custom_predicate");
      begin
         Assert
           (Has (MK, """key"": ""ready-key""")
            and then not Has (MK, """value""")
            and then not Has (MK, """path""")
            and then not Has (MK, """variable""")
            and then not Has (MK, """predicate""")
            and then not Has (MK, """message"""),
            "metadata presence: its key only: " & MK);
         Assert
           (Has (MKE, """key"": ""mode-key""")
            and then Has (MKE, """value"": ""fast""")
            and then not Has (MKE, """path""")
            and then not Has (MKE, """variable""")
            and then not Has (MKE, """predicate""")
            and then not Has (MKE, """message"""),
            "metadata equality: its key and value only: " & MKE);
         Assert
           (Has (FE, """path"": ""/etc/aclida.toml""")
            and then not Has (FE, """key""")
            and then not Has (FE, """value""")
            and then not Has (FE, """variable""")
            and then not Has (FE, """message"""),
            "file existence: its path only: " & FE);
         Assert
           (Has (DE, """path"": ""/var/cache/aclida""")
            and then not Has (DE, """key""")
            and then not Has (DE, """value""")
            and then not Has (DE, """variable""")
            and then not Has (DE, """message"""),
            "directory existence: its path only: " & DE);
         Assert
           (Has (EP, """variable"": ""ACLIDA_HOME_X""")
            and then not Has (EP, """value""")
            and then not Has (EP, """path""")
            and then not Has (EP, """key""")
            and then not Has (EP, """predicate"""),
            "environment presence: its variable only: " & EP);
         Assert
           (Has (EE, """variable"": ""ACLIDA_MODE_X""")
            and then Has (EE, """value"": ""live""")
            and then not Has (EE, """path""")
            and then not Has (EE, """key""")
            and then not Has (EE, """predicate""")
            and then not Has (EE, """message"""),
            "environment equality: its variable and value only: " & EE);
         Assert
           (Has (CP, """predicate"": ""ready-check""")
            and then Has (CP, """message"": ""the service is not ready""")
            and then not Has (CP, """value""")
            and then not Has (CP, """path""")
            and then not Has (CP, """variable""")
            and then not Has (CP, """key"""),
            "custom predicate: its name and message only: " & CP);
      end;
   end Test_Prerequisite_Kinds;

   --  Constraint operators of a value-driven rule: an in-range bound pair, a
   --  value set, a length range, and a failure without message (ADR-0033 §9).
   --  @relation(REQ-IRJSON-021)
   procedure Test_Rule_Node_Operators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.24
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := Root.New_Root_Command ("opapp", "Operator fixture");
      Port  : constant Args.Argument_Access := Ports.Create_Option (Long_Name => "port", Description => "Port");
      Text  : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "text", Description => "Text");
      Host  : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "host", Description => "Host");
      Extra : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "extra", Description => "Extra");
      Picks : Strs.Value_Vector;
   begin
      Strs.Value_Vectors.Append (Picks, "alpha");
      Strs.Value_Vectors.Append (Picks, "beta");
      Root.Add_Option (App, Port);
      Root.Add_Option (App, Text);
      Root.Add_Option (App, Host);
      Root.Add_Option (App, Extra);
      Root.Add_Constraint
        (App,
         Ports.When_In_Range_Requires
           (Option_Instance => Port, Min_Value => 1, Max_Value => 1024, Required_Args => [Host]));
      Root.Add_Constraint
        (App, Strs.When_One_Of_Requires (Option_Instance => Text, Candidates => Picks, Required_Args => [Extra]));
      Root.Add_Constraint
        (App,
         Strs.When_Length_In_Range_Forbids
           (Option_Instance => Text, Min_Length => 2, Max_Length => 5, Forbidden_Args => [Extra]));
      Root.Add_Constraint (App, Rules.Rule (Cond.Present (Host), Eff.Fail_With_Message (""), "bare failure"));
      declare
         Dump_Text  : constant String := Dump (App);
         --  The constraint entries, in registration order: the in-range,
         --  one-of and length-range value rules, then the generic rule.
         Block      : constant String := From_Anchor (Dump_Text, """x-aclida-constraints""");
         Range_E    : constant String := Constraint_Entry (Block, 1);
         Set_E      : constant String := Constraint_Entry (Block, 2);
         Length_E   : constant String := Constraint_Entry (Block, 3);
         Rule_E     : constant String := Constraint_Entry (Block, 4);
         Range_When : constant String := Slice (Range_E, """when"": {", """then"": {");
         Range_Then : constant String := From_Anchor (Range_E, """then"": {");
         Set_When   : constant String := Slice (Set_E, """when"": {", """then"": {");
         Set_Then   : constant String := From_Anchor (Set_E, """then"": {");
         Len_When   : constant String := Slice (Length_E, """when"": {", """then"": {");
         Len_Then   : constant String := From_Anchor (Length_E, """then"": {");
         Rule_When  : constant String := Slice (Rule_E, """when"": {", """then"": {");
         Rule_Then  : constant String := From_Anchor (Rule_E, """then"": {");
      begin
         Assert
           (Count (Block, """kind"": """) = 4
            and then Has (Range_E, """kind"": ""value""")
            and then Has (Set_E, """kind"": ""value""")
            and then Has (Length_E, """kind"": ""value""")
            and then Has (Rule_E, """kind"": ""rule"""),
            "four entries: three value rules then one generic rule: " & Block);
         --  Every entry is an error-severity rule without an id.
         Assert
           (Has (Range_E, """severity"": ""error""")
            and then Has (Rule_E, """severity"": ""error""")
            and then not Has (Range_E, """id"""),
            "the default severity is error and an unnamed rule has no id: " & Range_E);

         --  In-range (value rule): the condition is and(present(port), in-range
         --  with both bounds); the effect is must-have(host).
         Assert
           (First_Op (Range_When) = "and" and then First_Op (Range_Then) = "must-have",
            "in-range: when.op is and, then.op is must-have: " & Range_When);
         declare
            Guard  : constant String := Op_Node (Range_When, "present");
            Bounds : constant String := Op_Node (Range_When, "in-range");
            Effect : constant String := Op_Node (Range_Then, "must-have");
         begin
            Assert
              (Has (Guard, """name"": ""--port""") and then not Has (Guard, """minimum"""),
               "in-range guard: present(port), no bounds: " & Guard);
            Assert
              (Has (Bounds, """name"": ""--port""")
               and then Has (Bounds, """minimum"": ""1""")
               and then Has (Bounds, """maximum"": ""1024""")
               and then not Has (Bounds, """values"""),
               "in-range node: port between exactly 1 and 1024: " & Bounds);
            Assert
              (Has (Effect, """args"": [") and then Has (Effect, """name"": ""--host"""),
               "in-range effect: must-have(host): " & Effect);
         end;

         --  One-of (value rule): and(present(text), one-of(alpha, beta)); the
         --  effect is must-have(extra).
         Assert
           (First_Op (Set_When) = "and" and then First_Op (Set_Then) = "must-have",
            "one-of: when.op is and, then.op is must-have: " & Set_When);
         declare
            Guard  : constant String := Op_Node (Set_When, "present");
            Values : constant String := Op_Node (Set_When, "one-of");
            Effect : constant String := Op_Node (Set_Then, "must-have");
         begin
            Assert
              (Has (Guard, """name"": ""--text""") and then not Has (Guard, """values"""),
               "one-of guard: present(text), no values: " & Guard);
            Assert
              (Has (Values, """name"": ""--text""")
               and then Has (Values, """values"": [")
               and then Pos (Values, """alpha""") > 0
               and then Pos (Values, """alpha""") < Pos (Values, """beta""")
               and then not Has (Values, """minimum""")
               and then not Has (Values, """maximum"""),
               "one-of node: text in the set alpha, beta in order, no bounds: " & Values);
            Assert (Has (Effect, """name"": ""--extra"""), "one-of effect: must-have(extra): " & Effect);
         end;

         --  Length range (value rule, forbidding): and(present(text),
         --  length-in-range 2..5); the effect is must-not-have(extra).
         Assert
           (First_Op (Len_When) = "and" and then First_Op (Len_Then) = "must-not-have",
            "length-in-range: when.op is and, then.op is must-not-have: " & Len_When);
         declare
            Guard  : constant String := Op_Node (Len_When, "present");
            Bounds : constant String := Op_Node (Len_When, "length-in-range");
            Effect : constant String := Op_Node (Len_Then, "must-not-have");
         begin
            Assert (Has (Guard, """name"": ""--text"""), "length guard: present(text): " & Guard);
            Assert (Has (Bounds, """name"": ""--text"""), "length node: on the text argument: " & Bounds);
            Assert
              (Has (Bounds, """minimum"": ""2""")
               and then Has (Bounds, """maximum"": ""5""")
               and then not Has (Bounds, """values"""),
               "length node: exactly the bounds 2 and 5: " & Bounds);
            Assert (Has (Effect, """name"": ""--extra"""), "length effect: must-not-have(extra): " & Effect);
         end;

         --  Generic rule: no members, a present(host) condition, a fail effect
         --  with no message (the empty message is omitted), and the rule
         --  message on the entry only.
         Assert
           (Has (Rule_E, """message"": ""bare failure""") and then not Has (Rule_E, """members"""),
            "the generic rule carries its message and no members: " & Rule_E);
         Assert
           (First_Op (Rule_When) = "present" and then First_Op (Rule_Then) = "fail",
            "the generic rule: when.op present, then.op fail: " & Rule_When & Rule_Then);
         Assert
           (Has (Op_Node (Rule_When, "present"), """name"": ""--host"""),
            "the generic condition is present(host): " & Rule_When);
         Assert
           (not Has (Rule_Then, """message"""),
            "the fail effect has no message (the empty message is omitted): " & Rule_Then);
      end;
   end Test_Rule_Node_Operators;

   --  A constraint referencing an option that is not in the captured feed
   --  carries its name only (no owning command is known).
   --  @relation(REQ-IRJSON-021)
   procedure Test_Constraint_Reference_Without_Owner (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.24
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := Root.New_Root_Command ("ownapp", "Owner fixture");
      Orphan  : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "orphan-a", Description => "A");
      Partner : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "orphan-b", Description => "B");
   begin
      Root.Add_Constraint (App, TR.Requires (Orphan, Partner));
      declare
         Text : constant String := Dump (App);
      begin
         Assert (Has (Text, """name"": ""--orphan-a"""), "the reference keeps its spelling: " & Text);
         Assert (not Has (Text, """command"": ""ownapp"""), "no owner is invented for a reference: " & Text);
      end;
   end Test_Constraint_Reference_Without_Owner;

   --  Registry-only definitions (no captured handle): a short-only value
   --  definition with no description, a non-inherited flag, the built-in help
   --  definition on a sub-command (not emitted there) and on the root (emitted
   --  with its marker). A registered short-only definition merges with the
   --  captured handle of the same short name (no duplicate entry).
   --  @relation(REQ-IRJSON-012) @relation(REQ-IRJSON-017) @relation(REQ-IRJSON-020)
   procedure Test_Registry_Only_Definitions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.17 llr_21_command_ir_json_dump.20
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : Cmd.Command := Cmd.Make_Root_Command ("regapp", "Registry fixture");
      Child_C    : Cmd.Command := Cmd.Make_Command ("child", "Child");
      Root_Id    : Cmd.Command_Id;
      Child_Id   : Cmd.Command_Id;
      Merged     : constant Args.Argument_Access :=
        Strs.Create_Option (Short_Name => 'p', Description => "Merged short");
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
      Outcome    : CO.Outcome;
   begin
      Cmd.Add_Option (Root_C, Sup.Def_Option (Short => 'q', Long => +"", Requires_Value => True));
      Cmd.Add_Option (Root_C, Sup.Def_Option (Short => 'p', Long => +"", Requires_Value => True));
      Cmd.Add_Option (Root_C, Par.With_Level (Sup.Def_Flag (Short => 'z', Long => +"zed"), 0, Inherited => False));
      Cmd.Add_Option
        (Root_C,
         Par.With_Level
           (Sup.Def_Option (Short => 'i', Long => +"inh-def", Requires_Value => True), 0, Inherited => True));
      Cmd.Add_Option (Root_C, Sup.Def_Flag (Short => 'h', Long => +"help"));
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Option (Child_C, Sup.Def_Flag (Short => 'h', Long => +"help"));
      Cmd.Add_Option
        (Child_C,
         Sup.Def_Flag (Short => 'k', Long => To_String_Type ("keep"), Description => To_String_Type ("Keep it")));
      Cmd.Add_Subcommand (Reg, Root_Id, Child_C, Child_Id);
      --  The root default policy: registry-only definitions carry it as their
      --  effective policy (llr_21.17).
      declare
         Options : Ser.Dump_Options := (Default_Occurrences => Aclida.CLI.Occurrences.Repeatable, others => <>);
      begin
         Ser.Set_Help_Long_Name (Options, "help");
         Input := Ser.Make_Dump_Input (Reg, Root_Id, Options);
      end;
      Aclida_Dump_Feed_Support.Add_Arg (Input, Cmd.Command_Id_Extended (Root_Id), Merged);
      --  A captured "help" on the sub-command: its registry help definition
      --  merges with it (emitted there, unlike the unmatched one).
      Aclida_Dump_Feed_Support.Add_Arg
        (Input, Cmd.Command_Id_Extended (Child_Id), Args.Argument_Access (Args.New_Flag (Long_Name => "help")));

      Ser.Serialize_To_JSON (Input, Doc, Outcome);

      Assert (CO.Is_Ok (Outcome), "the registry-only dump is Ok");
      declare
         Text : constant String := Ser.Value (Doc);
      begin
         --  One option object (name and description of the handle) plus its
         --  value holder, which is named by the same short spelling.
         Assert
           (Count (Text, """description"": ""Merged short""") = 1 and then Count (Text, """name"": ""-p""") = 2,
            "the registered short definition merges with its handle (one entry): " & Text);
         Assert (Has (Text, """name"": ""-q"""), "a short-only value definition: " & Text);
         Assert (Has (Text, """name"": ""--zed"""), "a non-inherited flag definition: " & Text);
         --  llr_21.20: an absent recursive member means not inherited; an
         --  inherited definition carries recursive true; the built-in help
         --  definition (inherited by default) carries it too.
         declare
            Zed_O  : constant String := Option_Object (Text, "--zed");
            Inh_O  : constant String := Option_Object (Text, "--inh-def");
            --  The root's own options precede its "commands" array.
            Help_O : constant String := Slice (Text, """name"": ""--help""", """commands""");
         begin
            Assert
              (not Has (Zed_O, """recursive""") and then Has (Zed_O, """x-aclida-occurrences"": ""repeatable"""),
               "a non-inherited definition has no recursive member, and carries the root policy: " & Zed_O);
            Assert
              (Has (Inh_O, """recursive"": true") and then Has (Inh_O, """x-aclida-occurrences"": ""repeatable"""),
               "an inherited definition carries recursive true and the root policy: " & Inh_O);
            Assert
              (Has (Help_O, """recursive"": true") and then Has (Help_O, """x-aclida-builtin"": true"),
               "the built-in help is emitted with recursive true and its builtin marker: " & Help_O);
         end;
         Assert
           (Count (Text, """x-aclida-builtin"": true") = 1,
            "the built-in help definition is emitted once, on the root: " & Text);
         Assert (Has (Text, """name"": ""--keep"""), "a sub-command's own flag: " & Text);
         Assert (not Has (Text, """name"": ""-h"""), "help is not repeated below the root: " & Text);
      end;
   end Test_Registry_Only_Definitions;

   --  Documentation facts of a command, the man section-less info block, a
   --  usage example without description, and a standalone environment entity
   --  with an allowed-value set and a default (ADR-0035, ADR-0033 §6).
   --  @relation(REQ-IRJSON-016) @relation(REQ-IRJSON-013) @relation(REQ-IRJSON-022)
   procedure Test_Doc_Facts_Examples_And_Standalone_Environment (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.25 llr_21_command_ir_json_dump.19 llr_21_command_ir_json_dump.16
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("docapp", "Docs fixture");
      Root_Id    : Cmd.Command_Id;
      Left       : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "left-x", Description => "L");
      Right      : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "right-x", Description => "R");
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
      Outcome    : CO.Outcome;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      declare
         Options : Ser.Dump_Options;
      begin
         Ser.Set_Man_Title (Options.Info_Docs, "Aclida");
         Input := Ser.Make_Dump_Input (Reg, Root_Id, Options);
      end;
      --  A constraint with no declaring command is the root's.
      Ser.Add_Dump_Constraint (Input, TR.Requires (Left, Right));
      declare
         Fact       : Ser.Doc_Fact_Entry := (Command_Id => Root_Id, Kind => Ser.Fact_File, Texts => <>, Section => 0);
         Standalone : Ser.Environment_Entry :=
           (Command_Id => Cmd.No_Command, Inheritable => True, Handle => null, Texts => <>);
      begin
         Ser.Set_Text (Fact, "app.conf");
         Ser.Add_Doc_Fact (Input, Fact);
         Ser.Add_Dump_Example (Input, Root_Id, "docapp run", "");
         Ser.Set_Name (Standalone, "STANDALONE_MODE");
         Ser.Set_Allowed (Standalone, "fast|slow");
         Ser.Set_Default_Hint (Standalone, "fast");
         Ser.Add_Environment_Entity (Input, Standalone);
      end;

      Ser.Serialize_To_JSON (Input, Doc, Outcome);

      Assert (CO.Is_Ok (Outcome), "the dump with documentation facts is Ok");
      declare
         Text : constant String := Ser.Value (Doc);
      begin
         Assert (Has (Text, """x-aclida-files"""), "the file fact is emitted: " & Text);
         Assert
           (Has (Text, """kind"": ""requires""") and then Has (Text, """--left-x"""),
            "a constraint with no declaring command is emitted on the root: " & Text);
         Assert (Has (Text, """path"": ""app.conf"""), "the file path is emitted: " & Text);
         Assert
           (Has (Text, """x-aclida-man""") and then Has (Text, """title"": ""Aclida"""),
            "the man block carries its title: " & Text);
         Assert (not Has (Text, """section"""), "no man section is declared: " & Text);
         Assert (Has (Text, """command"": ""docapp run"""), "the usage example is emitted: " & Text);
         Assert
           (not Has (Slice (Text, """command"": ""docapp run""", "}"), """description"""),
            "an example without description omits the member: " & Text);
         Assert
           (Has (Text, """allowed"": ""fast|slow""") and then Has (Text, """defaultHint"": ""fast"""),
            "the standalone environment entity carries its allowed set and hint: " & Text);
      end;
   end Test_Doc_Facts_Examples_And_Standalone_Environment;

   --  Each contact and man member on its own shows its block; with all of
   --  them empty neither block is emitted (ADR-0035, REQ-IRJSON-022).
   --  @relation(REQ-IRJSON-022)
   procedure Test_Info_Doc_Members_Alone (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.25
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("infoapp", "Info fixture");
      Root_Id    : Cmd.Command_Id;
      Input      : Ser.Dump_Input;
      Options    : Ser.Dump_Options;
      Doc        : Ser.Dump_Document;
      Outcome    : CO.Outcome;

      procedure Check (Label : String; Contact_Shown : Boolean; Man_Shown : Boolean) is
      begin
         Input := Ser.Make_Dump_Input (Reg, Root_Id, Options);
         Ser.Serialize_To_JSON (Input, Doc, Outcome);
         Assert (CO.Is_Ok (Outcome), Label & ": the dump is Ok");
         Assert
           ((Pos (Ser.Value (Doc), """contact""") > 0) = Contact_Shown,
            Label & ": the contact block is shown exactly when a member is declared");
         Assert
           ((Pos (Ser.Value (Doc), """x-aclida-man""") > 0) = Man_Shown,
            Label & ": the man block is shown exactly when a member is declared");
      end Check;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Check ("all empty", Contact_Shown => False, Man_Shown => False);

      Ser.Set_Contact_Name (Options.Info_Docs, "Name");
      Check ("contact name alone", Contact_Shown => True, Man_Shown => False);
      Ser.Set_Contact_Name (Options.Info_Docs, "");

      Ser.Set_Contact_Url (Options.Info_Docs, "https://example.invalid");
      Check ("contact url alone", Contact_Shown => True, Man_Shown => False);
      Ser.Set_Contact_Url (Options.Info_Docs, "");

      Ser.Set_Contact_Email (Options.Info_Docs, "contact@example.invalid");
      Check ("contact email alone", Contact_Shown => True, Man_Shown => False);
      Ser.Set_Contact_Email (Options.Info_Docs, "");

      Ser.Set_Man_Title (Options.Info_Docs, "Title");
      Check ("man title alone", Contact_Shown => False, Man_Shown => True);
      Ser.Set_Man_Title (Options.Info_Docs, "");

      Ser.Set_Man_Source (Options.Info_Docs, "source");
      Check ("man source alone", Contact_Shown => False, Man_Shown => True);
      Ser.Set_Man_Source (Options.Info_Docs, "");

      Ser.Set_Man_Manual (Options.Info_Docs, "manual");
      Check ("man manual alone", Contact_Shown => False, Man_Shown => True);
      Ser.Set_Man_Manual (Options.Info_Docs, "");

      Options.Info_Docs.Man_Section := 1;
      Check ("man section alone", Contact_Shown => False, Man_Shown => True);
   end Test_Info_Doc_Members_Alone;

   --  Registry definitions match captured handles by their normalized long
   --  name, or by the short character when one side has no long name. A long
   --  definition and a short-only handle of the same short character merge;
   --  a mismatched short character, or a long-only definition, does not
   --  (D3, ADR-0033 §10.5).
   --  @relation(REQ-IRJSON-017)
   procedure Test_Registry_Key_Matching (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.5
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : Cmd.Command := Cmd.Make_Root_Command ("keyapp", "Key fixture");
      Root_Id    : Cmd.Command_Id;
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
      Outcome    : CO.Outcome;
   begin
      Cmd.Add_Option (Root_C, Sup.Def_Option (Short => 'v', Long => +"verbose", Requires_Value => True));
      Cmd.Add_Option (Root_C, Sup.Def_Option (Short => 'x', Long => +"xray", Requires_Value => True));
      Cmd.Add_Option
        (Root_C, Sup.Def_Option (Short => Wide_Wide_Character'Val (0), Long => +"longonly", Requires_Value => True));
      Cmd.Add_Option (Root_C, Sup.Def_Flag (Short => 'z', Long => +"zed"));
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      declare
         Root_Ext : constant Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Root_Id);
      begin
         Aclida_Dump_Feed_Support.Add_Arg
           (Input, Root_Ext, Strs.Create_Option (Short_Name => 'v', Description => "Short v"));
         Aclida_Dump_Feed_Support.Add_Arg
           (Input, Root_Ext, Strs.Create_Option (Short_Name => 'w', Description => "Short w"));
         Aclida_Dump_Feed_Support.Add_Arg
           (Input, Root_Ext, Strs.Create_Option (Short_Name => 'u', Description => "Short u"));
         Aclida_Dump_Feed_Support.Add_Arg (Input, Root_Ext, Args.Argument_Access (Args.New_Flag (Long_Name => "zed")));
      end;

      Ser.Serialize_To_JSON (Input, Doc, Outcome);

      Assert (CO.Is_Ok (Outcome), "the key-matching dump is Ok");
      declare
         Text : constant String := Ser.Value (Doc);
      begin
         Assert
           (not Has (Text, """name"": ""--verbose"""),
            "a long definition merges with the short-only handle of its short character: " & Text);
         Assert (Has (Text, """name"": ""-v"""), "the merged option is the handle: " & Text);
         Assert (Has (Text, """name"": ""--xray"""), "a mismatched short character leaves the definition: " & Text);
         Assert (Has (Text, """name"": ""-w"""), "a mismatched short handle is emitted on its own: " & Text);
         Assert (Has (Text, """name"": ""--longonly"""), "a long-only definition has no short match: " & Text);
         Assert (Has (Text, """name"": ""-u"""), "a short handle with no definition is emitted: " & Text);
         Assert (Has (Text, """name"": ""--zed"""), "a long handle matches its long definition: " & Text);
      end;
   end Test_Registry_Key_Matching;

   --  A command chain deeper than the registry depth cap: the walk emits the
   --  commands up to the cap only, while the command path of a reference and
   --  of a hook is complete at any depth (ADR-0033 §10.5, §4.2).
   --  @relation(REQ-IRJSON-003)
   procedure Test_Deep_Chain_Path_Is_Complete (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.5 llr_21_command_ir_json_dump.23 llr_21_command_ir_json_dump.24
      pragma Unreferenced (T);
      Full_Path  : constant String := "n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12 n13 n14 n15 n16 n17 n18";
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("deepapp", "Deep fixture");
      Root_Id    : Cmd.Command_Id;
      Parent     : Cmd.Command_Id;
      Deep_Opt   : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "deep-opt", Description => "D");
      Top_Opt    : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "top-opt", Description => "T");
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
      Outcome    : CO.Outcome;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Parent := Root_Id;
      for K in 1 .. 18 loop
         declare
            Num   : constant String := Natural'Image (K);
            Level : Cmd.Command := Cmd.Make_Command ("n" & Num (Num'First + 1 .. Num'Last), "Level");
            Child : Cmd.Command_Id;
         begin
            Cmd.Add_Subcommand (Reg, Parent, Level, Child);
            Parent := Child;
         end;
      end loop;
      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Aclida_Dump_Feed_Support.Add_Arg (Input, Cmd.Command_Id_Extended (Parent), Deep_Opt);
      Aclida_Dump_Feed_Support.Add_Arg (Input, Cmd.Command_Id_Extended (Root_Id), Top_Opt);
      Ser.Add_Dump_Constraint (Input, TR.Requires (Deep_Opt, Top_Opt));

      Ser.Serialize_To_JSON (Input, Doc, Outcome);

      Assert (CO.Is_Ok (Outcome), "the deep chain dump is Ok");
      declare
         Text : constant String := Ser.Value (Doc);
      begin
         Assert
           (Has (Text, """command"": """ & Full_Path & """"),
            "the reference path keeps every name from n1 to n18: " & Text);
         --  The walk stops one level before n16 (observed cap: n15 is the last).
         Assert (Has (Text, """name"": ""n15"""), "the walk emits commands up to the depth cap: " & Text);
         Assert (not Has (Text, """name"": ""n16"""), "no command below the depth cap is emitted: " & Text);
      end;

      --  A hook scoped to n18 carries the same complete path (its own dump).
      Aclida_Dump_Feed_Support.Add_Hook (Input, Aclida.CLI.Hooks.On_Pre_Handler, 3, Cmd.Command_Id_Extended (Parent));
      Ser.Serialize_To_JSON (Input, Doc, Outcome);

      Assert (CO.Is_Ok (Outcome), "the deep chain dump with a hook is Ok");
      declare
         Text     : constant String := Ser.Value (Doc);
         Hooks_At : constant Natural := Ada.Strings.Fixed.Index (Text, """x-aclida-hooks""");
      begin
         Assert
           (Hooks_At > 0 and then Has (Text (Hooks_At .. Text'Last), """command"": """ & Full_Path & """"),
            "a hook on n18 carries the complete path: " & Text);
      end;
   end Test_Deep_Chain_Path_Is_Complete;

   --  A dump that starts at an inner command names paths below THAT root: the
   --  path of a reference and of a hook never carries the commands above it.
   --  @relation(REQ-IRJSON-003)
   procedure Test_Path_Is_Relative_To_Dump_Root (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.23 llr_21_command_ir_json_dump.24
      pragma Unreferenced (T);
      Reg_Holder  : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg         : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Global_C    : constant Cmd.Command := Cmd.Make_Root_Command ("outerapp", "Outer fixture");
      Inner_C     : Cmd.Command := Cmd.Make_Command ("inner", "Dump root");
      Middle_C    : Cmd.Command := Cmd.Make_Command ("middle", "Between");
      Deep_C      : Cmd.Command := Cmd.Make_Command ("deep", "Owner");
      Sibling_C   : Cmd.Command := Cmd.Make_Command ("sibling", "Outside the dump tree");
      Global_Id   : Cmd.Command_Id;
      Inner_Id    : Cmd.Command_Id;
      Middle_Id   : Cmd.Command_Id;
      Deep_Id     : Cmd.Command_Id;
      Sibling_Id  : Cmd.Command_Id;
      Deep_Opt    : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "deep-opt", Description => "D");
      Inner_Opt   : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "inner-opt", Description => "I");
      Input       : Ser.Dump_Input;
      Hook_Status : Ser.Feed_Result;
      Doc         : Ser.Dump_Document;
      Outcome     : CO.Outcome;
   begin
      Cmd.Initialize_Root (Reg, Global_C, Global_Id);
      Cmd.Add_Subcommand (Reg, Global_Id, Inner_C, Inner_Id);
      Cmd.Add_Subcommand (Reg, Global_Id, Sibling_C, Sibling_Id);
      Cmd.Add_Subcommand (Reg, Inner_Id, Middle_C, Middle_Id);
      Cmd.Add_Subcommand (Reg, Middle_Id, Deep_C, Deep_Id);

      Input := Ser.Make_Dump_Input (Reg, Inner_Id);
      Aclida_Dump_Feed_Support.Add_Arg (Input, Cmd.Command_Id_Extended (Deep_Id), Deep_Opt);
      Aclida_Dump_Feed_Support.Add_Arg (Input, Cmd.Command_Id_Extended (Inner_Id), Inner_Opt);
      Ser.Add_Dump_Constraint (Input, TR.Requires (Deep_Opt, Inner_Opt));
      Aclida_Dump_Feed_Support.Add_Hook (Input, Aclida.CLI.Hooks.On_Pre_Handler, 3, Cmd.Command_Id_Extended (Deep_Id));
      --  A hook owned by the sibling, outside the dump's tree, is refused (llr_21.28).
      Ser.Add_Dump_Hook (Input, Aclida.CLI.Hooks.On_Pre_Handler, 4, Cmd.Command_Id_Extended (Sibling_Id), Hook_Status);
      Assert (not Ser.Feed_Results.Is_Ok (Hook_Status), "a hook owner outside the dump tree is refused");

      Ser.Serialize_To_JSON (Input, Doc, Outcome);

      Assert (CO.Is_Ok (Outcome), "the inner-root dump is Ok");
      declare
         Text            : constant String := Ser.Value (Doc);
         Hooks_At        : constant Natural := Ada.Strings.Fixed.Index (Text, """x-aclida-hooks""");
         Root_Command_At : constant Natural := Ada.Strings.Fixed.Index (Text, """command"": {");
         Constraints_At  : constant Natural := Ada.Strings.Fixed.Index (Text, """x-aclida-constraints""");
      begin
         Assert
           (Hooks_At > 0 and then Hooks_At < Root_Command_At and then Root_Command_At < Constraints_At,
            "the hooks come with the info, the constraints with the root command: " & Text);
         Assert
           (Has (Text (Constraints_At .. Text'Last), """command"": ""middle deep"""),
            "the reference path of a command below the dump's root starts under that root: " & Text);
         Assert
           (not Has (Text, """command"": ""inner") and then not Has (Text, """command"": ""outerapp"),
            "no path carries the dump's root or the commands above it: " & Text);
         Assert
           (Has (Text (Hooks_At .. Root_Command_At - 1), """command"": ""middle deep"""),
            "the hook path of a command below the dump's root is relative to it: " & Text);
         Assert
           (not Has (Text, """command"": ""sibling"""), "a hook owner outside the dump tree carries no path: " & Text);
      end;
   end Test_Path_Is_Relative_To_Dump_Root;

   --  Characterization (P7e-1b): the JSON shapes the Describe refactoring must
   --  keep byte for byte.  An empty comparison value is still emitted as
   --  "value": "", a bare fail has no message member, a messaged fail keeps
   --  it, and a negated presence inside a conjunction keeps its not node.
   procedure Test_Rule_Node_Shapes_Characterized (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.22 llr_21_command_ir_json_dump.24
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := Root.New_Root_Command ("shapeapp", "Shape fixture");
      Text  : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "text", Description => "Text");
      Host  : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "host", Description => "Host");
      Extra : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "extra", Description => "Extra");
   begin
      Root.Add_Option (App, Text);
      Root.Add_Option (App, Host);
      Root.Add_Option (App, Extra);
      Root.Add_Constraint (App, Rules.Rule (Strs.Constraints (Text).Equals (""), Eff.Must_Have ([Host])));
      Root.Add_Constraint
        (App,
         Rules.Rule
           (Cond.Make_And_Condition (Cond.Present (Host), Cond.Make_Not_Condition (Cond.Absent (Extra))), Eff.Fail));
      Root.Add_Constraint (App, Rules.Rule (Cond.Always, Eff.Fail_With_Message ("boom")));
      declare
         Dump_Text  : constant String := Dump (App);
         Block      : constant String := From_Anchor (Dump_Text, """x-aclida-constraints""");
         Empty_E    : constant String := Constraint_Entry (Block, 1);
         Bare_E     : constant String := Constraint_Entry (Block, 2);
         Msg_E      : constant String := Constraint_Entry (Block, 3);
         Empty_When : constant String := Slice (Empty_E, """when"": {", """then"": {");
         Empty_Then : constant String := From_Anchor (Empty_E, """then"": {");
         Bare_When  : constant String := Slice (Bare_E, """when"": {", """then"": {");
         Bare_Then  : constant String := From_Anchor (Bare_E, """then"": {");
         Msg_Then   : constant String := From_Anchor (Msg_E, """then"": {");
      begin
         Assert
           (First_Op (Empty_When) = "eq"
            and then Has (Empty_When, """name"": ""--text""")
            and then Has (Empty_When, """value"": """""),
            "an empty comparison value is emitted as an empty string: " & Empty_When);
         Assert (First_Op (Empty_Then) = "must-have", "the empty comparison keeps its must-have effect: " & Empty_Then);
         Assert
           (First_Op (Bare_When) = "and" and then Has (Bare_When, """op"": ""not"""),
            "the conjunction keeps its not node: " & Bare_When);
         Assert
           (First_Op (Bare_Then) = "fail" and then not Has (Bare_Then, """message"""),
            "a fail without a message has no message member: " & Bare_Then);
         Assert
           (First_Op (Msg_E) = "always" or else Has (Msg_E, """op"": ""always"""),
            "the always condition is emitted: " & Msg_E);
         Assert (Has (Msg_Then, """message"": ""boom"""), "a fail with a message keeps it: " & Msg_Then);
      end;
   end Test_Rule_Node_Shapes_Characterized;

   --  An application-defined condition that describes itself with the
   --  constructors of Descriptions: a presence, a disjunction of an absence
   --  and a negated child that does not describe itself (Unknown).
   type Applied_Condition is new Cond_If.Condition_Interface with record
      Left  : Args.Argument_Access;
      Right : Args.Argument_Access;
      Inner : Cond_If.Condition_Interface_Ref;
   end record;

   overriding
   function Evaluate
     (Self       : Applied_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function To_String (Self : Applied_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : Applied_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : Applied_Condition; Into : in out Cond_If.Description);

   --  A condition that does not describe itself: its node is unknown.
   type Opaque_Inner is new Cond_If.Condition_Interface with null record;

   overriding
   function Evaluate
     (Self       : Opaque_Inner;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function To_String (Self : Opaque_Inner) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : Opaque_Inner) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Evaluate
     (Self       : Applied_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      pragma Unreferenced (Get_Value);
   begin
      return Is_Present (Self.Left);
   end Evaluate;

   overriding
   function To_String (Self : Applied_Condition) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "applied";
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : Applied_Condition) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "";
   end Get_Primary_Option_Name;

   overriding
   procedure Describe (Self : Applied_Condition; Into : in out Cond_If.Description) is
   begin
      Into :=
        Dsc.Conjoin
          (Dsc.Present (Self.Left),
           Dsc.Disjoin (Dsc.Absent (Self.Right), Dsc.Negate (Cond_If.Describe_Ref (Self.Inner))));
   end Describe;

   overriding
   function Evaluate
     (Self       : Opaque_Inner;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      pragma Unreferenced (Self, Is_Present, Get_Value);
   begin
      return True;
   end Evaluate;

   overriding
   function To_String (Self : Opaque_Inner) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "opaque";
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : Opaque_Inner) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "";
   end Get_Primary_Option_Name;

   --  The application description is written as the composition it states:
   --  the presence of --left, then or (absent --right, not (unknown)); the
   --  generic fail effect carries no message.
   --  @relation(FUNC-VAL-014)
   procedure Test_Applicative_Describe (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.24 llr_9_val.36
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := Root.New_Root_Command ("appapp", "Applicative fixture");
      Left    : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "left", Description => "Left");
      Right   : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "right", Description => "Right");
      Applied : constant Cond_If.Condition_Interface_Ref :=
        new Applied_Condition'(Left => Left, Right => Right, Inner => new Opaque_Inner);
   begin
      Root.Add_Option (App, Left);
      Root.Add_Option (App, Right);
      Root.Add_Constraint (App, Rules.Rule (Applied, Eff.Fail));
      declare
         Dump_Text : constant String := Dump (App);
         Block     : constant String := From_Anchor (Dump_Text, """x-aclida-constraints""");
         Tree      : constant String := Slice (Block, """when"": {", """then"": {");
         Effect    : constant String := From_Anchor (Block, """then"": {");
      begin
         Assert (First_Op (Tree) = "and", "the composition is the root: " & Tree);
         Assert
           (Has (Tree, """op"": ""or""")
            and then Has (Tree, """op"": ""not""")
            and then Has (Tree, """op"": ""unknown"""),
            "the or, the not and the unknown child are written: " & Tree);
         Assert
           (Pos (Tree, """name"": ""--left""") < Pos (Tree, """name"": ""--right"""),
            "the left operand comes first: " & Tree);
         Assert (First_Op (Effect) = "fail" and then not Has (Effect, """message"""), "a bare fail: " & Effect);
      end;
   end Test_Applicative_Describe;

   overriding
   procedure Register_Tests (T : in out Aclida2_Test) is
      use AUnit.Test_Cases;

      procedure Add (Routine : Test_Routine; Label : String) is
      begin
         Add_Routine (T, (Routine, AUnit.Format (Label)));
      end Add;
   begin
      Add (Test_Info_Settings'Access, "info: epilogue, parser settings, providers, shortcuts, hooks");
      Add (Test_Metadata_And_Builtins'Access, "root metadata, built-in commands and options, --help once");
      Add (Test_Metadata_Dump_Byte_Order'Access, "root metadata dumped in key byte order");
      Add (Test_Typed_Kinds'Access, "x-aclida-type of every kind, acceptedValues, flags untyped");
      Add (Test_Enumeration_Members_Always_Emitted'Access, "enumeration: values and image always emitted");
      Add (Test_Flag_Environment_Entry_Has_No_Type'Access, "flag environment entry carries no type object");
      Add (Test_Flag_Default_Emitted_From_Boolean'Access, "flag default from its Boolean when the text is empty");
      Add (Test_Defaults_Arity_Positionals'Access, "defaults string/array/empty, unbounded arity, positional facets");
      Add (Test_Environment_Entry_Shape'Access, "x-aclida-environments entry shape");
      Add (Test_Constraints'Access, "x-aclida-constraints: relationships, value-driven, rule, references");
      Add
        (Test_Applicative_Describe'Access,
         "x-aclida-constraints: applicative Describe, composed and with an undescribed child");
      Add
        (Test_Rule_Node_Shapes_Characterized'Access,
         "x-aclida-constraints: empty value, bare and messaged fail, negated conjunction");
      Add (Test_Command_Overrides'Access, "per-command unknown-params / collected-argument-warning overrides");
      Add
        (Test_Alignment_Facts'Access,
         "hook scope marker, positional group / env allow-empty, unnamed predicate, precedence, conventions");
      Add (Test_Short_Only_Option_Facets'Access, "short-only option: short name, sensitive, group, completion marker");
      Add (Test_Dashed_Long_Name_Normalized'Access, "a long name given with its dashes keeps exactly two");
      Add
        (Test_String_Facets_One_Bound_At_A_Time'Access,
         "string facets: one length bound, suffix, substring, forbidden set, validator markers");
      Add
        (Test_Boolean_Spellings_And_Bare_Positional'Access,
         "Boolean accepted spellings on a positional; bare positional and category");
      Add (Test_Prerequisite_Kinds'Access, "every prerequisite kind, named predicate with message");
      Add (Test_Rule_Node_Operators'Access, "constraint nodes: in-range bounds, value set, length range, bare failure");
      Add
        (Test_Constraint_Reference_Without_Owner'Access,
         "a constraint reference outside the feed carries its name only");
      Add
        (Test_Registry_Only_Definitions'Access,
         "registry-only definitions: short value, non-inherited flag, help on sub-command and root, merge");
      Add
        (Test_Doc_Facts_Examples_And_Standalone_Environment'Access,
         "doc facts, man block without section, bare example, standalone environment allowed set");
      Add (Test_Info_Doc_Members_Alone'Access, "each contact and man member alone shows its block");
      Add (Test_Deep_Chain_Path_Is_Complete'Access, "a chain deeper than the depth cap: walk capped, paths complete");
      Add (Test_Path_Is_Relative_To_Dump_Root'Access, "paths below an inner dump root are relative to it");
      Add (Test_Registry_Key_Matching'Access, "registry definitions match handles by long name or by short character");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Aclida2_Test));
      return Result;
   end Suite;

end Aclida_Command_Serialization_Aclida2_Tests;
