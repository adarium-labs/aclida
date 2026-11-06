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
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Completion;
with Aclida.CLI.Context;
with Aclida.CLI.Hooks;
with Aclida.CLI.Parsing.Parser;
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
with Aclida.CLI.Validation.Typed_Relationships;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Value_Providers;
with Aclida_Integration_Support;

package body Aclida_Command_Serialization_Aclida2_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Ser renames Aclida.CLI.Command.Serialization;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Hks renames Aclida.CLI.Hooks;
   package Shr renames Aclida.CLI.Shortcuts;
   package VP renames Aclida.CLI.Value_Providers;
   package Cond renames Aclida.CLI.Validation.Concrete_Conditions;
   package Eff renames Aclida.CLI.Validation.Concrete_Effects;
   package TR renames Aclida.CLI.Validation.Typed_Relationships;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;
   package Strs is new Aclida.CLI.Types.Constrained.Strings;
   package Bools renames Aclida.CLI.Types.Constrained.Booleans;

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
     (Name => To_String_Type ("Network"), Description => To_String_Type ("Remote work"));

   --  A value provider with a name only (it never finds a value).
   type Stub_Provider is new VP.Value_Provider with null record;

   overriding
   function Name (Self : Stub_Provider) return String_Type
   is (To_String_Type ("test.provider"));

   overriding
   function Lookup (Self : Stub_Provider; Long_Name : String_Type; Path : VP.Command_Path) return VP.Lookup_Result
   is (VP.Make_Absent);

   Provider : aliased Stub_Provider;

   Static_Shortcuts : aliased Shr.Static_Shortcut_Provider := Shr.Make (To_String_Type ("test.static"));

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
      Strs.Value_Vectors.Append (V, +"a");
      Strs.Value_Vectors.Append (V, +"b");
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
      App    : constant Root.Root_Command_Access := Root.New_Root_Command (+"infoapp", +"Info fixture");
      Net    : Cmd.Command := Cmd.Make_Command (+"net", +"Network");
      Net_Id : Cmd.Command_Id;
      Expand : Shr.Token_Vector := Shr.Empty_Tokens;
      Result : Shr.Result_Type := Shr.Make_Success;
   begin
      Root.Add_Subcommand (App, Net, Net_Id);
      Root.Set_Version (App, +"3.1.4");
      Root.Set_Epilogue (App, +"See the manual.");
      Root.Set_Unknown_Parameter_Mode (App, Aclida.CLI.Parsing.Parser.Mode_Collector);
      Root.Set_Collected_Argument_Warning (App, False);
      Root.Set_Conflict_Strategy (App, Aclida.CLI.Command.Options.Merge_Values);
      Root.Register_Value_Provider (App, Provider'Access);
      Root.Enable_Shortcuts (App);
      Shr.Clear (Static_Shortcuts);
      Shr.Append (Expand, +"net");
      Shr.Append (Expand, +"--fast");
      Shr.Add (Static_Shortcuts, +"nf", Expand, Result);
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
      App    : constant Root.Root_Command_Access := Root.New_Root_Command (+"alignapp", +"Alignment fixture");
      Net    : Cmd.Command := Cmd.Make_Command (+"net", +"Network");
      Net_Id : Cmd.Command_Id;
      Host   : constant Args.Argument_Access := Strs.Create_Argument (Name => +"host", Description => +"Host");
   begin
      Cmd.Add_Prerequisite (Net, Aclida.CLI.Prerequisites.Predicates.Require_Predicate (Always_Ready'Access));
      Root.Add_Subcommand (App, Net, Net_Id);
      Args.Set_Group_ID (Host.all, +"remote");
      Args.Set_Env_Name (Host.all, +"ALIGN_HOST");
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

   --  Root metadata, built-in markers, --help once (ADR-0033 §3, §4, §10.12).
   --  @relation(REQ-IRJSON-020) @relation(REQ-IRJSON-017)
   procedure Test_Metadata_And_Builtins (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.20 llr_21_command_ir_json_dump.23
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Root.New_Root_Command (+"metaapp", +"Metadata fixture");
      Net    : Cmd.Command := Cmd.Make_Command (+"net", +"Network");
      Net_Id : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (App, Net, Net_Id);
      Root.Set_Metadata (App, +"homepage", +"https://example.com");
      Root.Set_Metadata (App, +"a-key", +"first");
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

   --  x-aclida-type of every value kind, acceptedValues, flags and untyped
   --  options carry none (ADR-0033 §5, §10.3, §10.10).
   --  @relation(REQ-IRJSON-019)
   procedure Test_Typed_Kinds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.22
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Root.New_Root_Command (+"typeapp", +"Type fixture");
      Port   : constant Args.Argument_Access := Ports.Create_Option (Long_Name => +"port", Description => +"Port");
      Byte   : constant Args.Argument_Access := Bytes.Create_Option (Long_Name => +"byte", Description => +"Byte");
      Ratio  : constant Args.Argument_Access := Ratios.Create_Option (Long_Name => +"ratio", Description => +"Ratio");
      Step   : constant Args.Argument_Access := Steps.Create_Option (Long_Name => +"step", Description => +"Step");
      Color  : constant Args.Argument_Access := Shades.Create_Option (Long_Name => +"color", Description => +"Color");
      Word   : constant Args.Argument_Access := Strs.Create_Option (Long_Name => +"word", Description => +"Word");
      Mode   : constant Args.Argument_Access := Strs.Create_Option (Long_Name => +"mode", Description => +"Mode");
      Quiet  : constant Args.Flag_Access := Args.New_Flag (Long_Name => +"quiet", Description => +"Quiet");
      Allow  : Strs.Value_Vector;
      Banned : Strs.Value_Vector;
   begin
      Shades.Set_Value_Description (Green, +"The green one");
      Shades.Add_Alias_For (Color, Blue, +"azure");
      Strs.Length_In_Range (Word, 2, 8);
      Strs.Require_Non_Empty (Word);
      Strs.Require_Prefix (Word, +"w-");
      Strs.Allow_Only_Characters (Word, +"abcw-");
      Strs.Value_Vectors.Append (Banned, +"w-bad");
      Strs.Forbid_Values (Word, Banned);
      Strs.Value_Vectors.Append (Allow, +"fast");
      Strs.Value_Vectors.Append (Allow, +"slow");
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
        (App, Bools.Create_Environment_Variable (Name => +"T_BOOL", Enable_Numeric => False));
      Root.Add_Environment_Variable
        (App, Bools.Create_Presence_Environment_Variable (Name => +"T_FORCE", Presence_Means => True));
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
      App    : constant Root.Root_Command_Access := Root.New_Root_Command (+"defapp", +"Default fixture");
      Tags   : constant Args.Argument_Access :=
        Strs.Create_Option
          (Long_Name   => +"tag",
           Description => +"Tags",
           Arity_In    => Args.One_Plus,
           Delimiters  => Args.To_Delimiter_Set (","),
           Defaults    => Two_Values);
      Empty  : constant Args.Argument_Access :=
        Strs.Create_Option (Long_Name => +"suffix", Description => +"Suffix", Default => Empty_String);
      Many   : constant Args.Argument_Access :=
        Strs.Create_Option (Long_Name => +"item", Description => +"Items", Arity_In => Args.One_Plus);
      Target : constant Args.Argument_Access :=
        Strs.Create_Argument
          (Name                => +"target",
           Description         => +"Target host",
           Arity_In            => Aclida.CLI.Arity.Optional,
           Is_Deprecated       => True,
           Deprecation_Message => +"use --host",
           Category            => Network_Cat'Access,
           Value_Hint          => Aclida.CLI.Completion.Hostname,
           Sensitive           => True,
           Default             => +"localhost");
      Files  : constant Args.Argument_Access :=
        Strs.Create_Argument (Name => +"files", Description => +"Files", Arity_In => Aclida.CLI.Arity.One_Plus);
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
      App    : constant Root.Root_Command_Access := Root.New_Root_Command (+"envshape", +"Env fixture");
      Net    : Cmd.Command := Cmd.Make_Command (+"net", +"Network");
      Net_Id : Cmd.Command_Id;
      Two    : Strs.Value_Vector;
   begin
      Root.Add_Subcommand (App, Net, Net_Id);
      Strs.Value_Vectors.Append (Two, +"x");
      Strs.Value_Vectors.Append (Two, +"y");
      Root.Add_Environment_Variable
        (App,
         Strs.Create_Environment_Variable
           (Name            => +"E_FULL",
            Description     => +"Full entry",
            Category        => Network_Cat'Access,
            Sensitive       => True,
            Allow_Empty_Env => True,
            Defaults        => Two));
      Root.Add_Environment_Variable
        (App,
         Net_Id,
         Strs.Create_Environment_Variable
           (Name => +"E_KEY", Description => +"Key", Arity_In => Args.Required_Single_Arity, Hidden => True),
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
      App     : constant Root.Root_Command_Access := Root.New_Root_Command (+"ruleapp", +"Constraint fixture");
      Net     : Cmd.Command := Cmd.Make_Command (+"net", +"Network");
      Up      : Cmd.Command := Cmd.Make_Command (+"up", +"Bring up");
      Net_Id  : Cmd.Command_Id;
      Up_Id   : Cmd.Command_Id;
      Verbose : constant Args.Argument_Access := Args.Argument_Access (Args.New_Flag (Long_Name => +"verbose"));
      Quiet   : constant Args.Argument_Access := Args.Argument_Access (Args.New_Flag (Long_Name => +"quiet"));
      Port    : constant Args.Argument_Access := Ports.Create_Option (Long_Name => +"port", Description => +"Port");
      Host    : constant Args.Argument_Access := Strs.Create_Option (Long_Name => +"host", Description => +"Host");
      Color   : constant Args.Argument_Access := Shades.Create_Option (Long_Name => +"color", Description => +"Color");
      Link    : constant Args.Argument_Access := Strs.Create_Argument (Name => +"link", Description => +"Link");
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
                  Eff.Make_Or_Effect (Eff.Fail_With_Message (+"boom"), Eff.Must_Have_One ([Port, Color])),
                  +"Custom check")),
            +"rule-1"));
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
      App      : constant Root.Root_Command_Access := Root.New_Root_Command (+"ovrapp", +"Override fixture");
      Loose    : Cmd.Command := Cmd.Make_Command (+"loose", +"Loose");
      Plain    : Cmd.Command := Cmd.Make_Command (+"plain", +"Plain");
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
      Add (Test_Typed_Kinds'Access, "x-aclida-type of every kind, acceptedValues, flags untyped");
      Add (Test_Defaults_Arity_Positionals'Access, "defaults string/array/empty, unbounded arity, positional facets");
      Add (Test_Environment_Entry_Shape'Access, "x-aclida-environments entry shape");
      Add (Test_Constraints'Access, "x-aclida-constraints: relationships, value-driven, rule, references");
      Add (Test_Command_Overrides'Access, "per-command unknown-params / collected-argument-warning overrides");
      Add
        (Test_Alignment_Facts'Access,
         "hook scope marker, positional group / env allow-empty, unnamed predicate, precedence, conventions");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Aclida2_Test));
      return Result;
   end Suite;

end Aclida_Command_Serialization_Aclida2_Tests;
