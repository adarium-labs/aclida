with Aclida.Containers.String_Vectors;
-------------------------------------------------------------------------------
--  Aclida_Command_Serialization_Tests - Command IR JSON Dump (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(REQ-IRJSON-001) through @relation(REQ-IRJSON-010)
--    @relation(REQ-IRJSON-018) (Suite 11: option value surface facets)
--    Suite 12: dump facts match the runtime and the help (declared
--    positional maximum, no positional-as-option, built-in --version,
--    allowed + details, positional env roll-up, negative exit codes,
--    hidden flag default, root-only environments, command category).
--  See package spec for the coverage map.

with Aclida.UTF_8;
with Aclida.CLI.Native_Vectors;
with Aclida_Registry_Test_Support;
with Ada.Assertions;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with AUnit.Assertions;      use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida_UTF8_Test_Text; use Aclida_UTF8_Test_Text;
with Ada.Containers.Indefinite_Holders;

with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Command;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Command.Serialization;
with Aclida_Dump_Feed_Support;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Completion;
with Aclida.CLI.Completion.Engine;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Builder;
with Aclida.CLI.Hooks;
with Aclida.CLI.Help.Renderer;
with Aclida.CLI.Parsing.Parser;
with Aclida_Parse_Support;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.Errors;
with Aclida_Integration_Support;

package body Aclida_Command_Serialization_Tests is
   function Words_Of (A1, A2 : Aclida.UTF_8.UTF_8_String) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (2);
   begin
      Aclida.Containers.String_Vectors.Append (Result, A1);
      Aclida.Containers.String_Vectors.Append (Result, A2);
      return Result;
   end Words_Of;

   package Cmd renames Aclida.CLI.Command;
   package Ser renames Aclida.CLI.Command.Serialization;
   package CO renames Aclida.CLI.Callback_Outcome;
   package Text_Holders is new Ada.Containers.Indefinite_Holders (Aclida.UTF_8.UTF_8_String);

   --  Dump settings of one text (the application version, the env prefix),
   --  written through the public setters (ADR-0045).
   function Version_Options (Version : String) return Ser.Dump_Options is
      Options : Ser.Dump_Options;
   begin
      Ser.Set_App_Version (Options, Version);
      return Options;
   end Version_Options;

   function Prefix_Options (Prefix : String) return Ser.Dump_Options is
      Options : Ser.Dump_Options;
   begin
      Ser.Set_Env_Prefix (Options, Prefix);
      return Options;
   end Prefix_Options;

   --  One standalone environment entity (ADR-0033 §6), written through the setters.
   function Env_Of (Name, Description, Default, Allowed, Default_Hint : String) return Ser.Environment_Entry is
      Result : Ser.Environment_Entry;
   begin
      Ser.Set_Name (Result, Name);
      Ser.Set_Description (Result, Description);
      Ser.Set_Default (Result, Default);
      Ser.Set_Allowed (Result, Allowed);
      Ser.Set_Default_Hint (Result, Default_Hint);
      return Result;
   end Env_Of;

   --  The document of a dump that must not report a provider exception: the
   --  outcome is asserted Ok (human decision 2026-11-06, errors as values).
   function Document (Input : Ser.Dump_Input) return Ser.Dump_Document is
      Doc     : Ser.Dump_Document;
      Outcome : CO.Outcome;
   begin
      Ser.Serialize_To_JSON (Input, Doc, Outcome);
      Assert (CO.Is_Ok (Outcome), "the dump reported a provider exception");
      return Doc;
   end Document;

   function Document
     (Registry : Aclida.CLI.Command.Command_Registry; Root_Id : Aclida.CLI.Command.Command_Id) return Ser.Dump_Document
   is
      Doc     : Ser.Dump_Document;
      Outcome : CO.Outcome;
   begin
      Ser.Serialize_To_JSON (Registry, Root_Id, Doc, Outcome);
      Assert (CO.Is_Ok (Outcome), "the dump reported a provider exception");
      return Doc;
   end Document;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Comp renames Aclida.CLI.Completion;
   package Engine renames Aclida.CLI.Completion.Engine;
   package Help renames Aclida.CLI.Help;
   package Builder renames Aclida.CLI.Help.Builder;
   package Renderer renames Aclida.CLI.Help.Renderer;
   package Par renames Aclida.CLI.Parsing.Parser;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   use type Root.Exit_Code;

   NL : constant Character := ASCII.LF;

   --  "Value" wrapped in JSON double quotes (avoids quote-escape traps).
   function Quoted (Value : String) return String is
   begin
      return '"' & Value & '"';
   end Quoted;

   --  All asserted document content in this suite is pure ASCII: the emitter
   --  normalizes every non-ASCII code point to a lowercase \uXXXX escape
   --  (decision D7, REQ-IRJSON-009), so Latin-1 comparison of the emitted
   --  text is cross-backend stable and byte-pinnable.
   function Doc_Contains (Source : Ser.Dump_Document; Pattern : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Ser.Value (Source), Pattern) > 0;
   end Doc_Contains;

   --  1-based position of Pattern in the emitted text (0 when absent).
   function Position_Of (Source : Ser.Dump_Document; Pattern : String) return Natural is
   begin
      return Ada.Strings.Fixed.Index (Ser.Value (Source), Pattern);
   end Position_Of;

   --  Number of non-overlapping occurrences of Pattern in the emitted text.
   function Count_Occurrences (Source : String; Pattern : String) return Natural is
      Text   : constant String := Source;
      From   : Natural := Text'First;
      Count  : Natural := 0;
      Offset : Natural;
   begin
      if Pattern'Length = 0 then
         return 0;
      end if;
      while From <= Text'Last loop
         Offset := Ada.Strings.Fixed.Index (Text (From .. Text'Last), Pattern);
         exit when Offset = 0;
         Count := Count + 1;
         --  Index on a slice returns an absolute position.
         From := Offset + Pattern'Length;
      end loop;
      return Count;
   end Count_Occurrences;

   --  Position (1-based) of the FIRST character of the value bound to the
   --  Nth occurrence of the JSON key Key (colon-layout agnostic); 0 when the
   --  key occurrence or its value is absent.
   function Key_Value_At (Text : String; Key : String; Nth : Positive := 1) return Natural is
      Full : constant String := Quoted (Key);
      From : Natural := Text'First;
      Pos  : Natural := 0;
      J    : Natural;
   begin
      for K in 1 .. Nth loop
         Pos := Ada.Strings.Fixed.Index (Text (From .. Text'Last), Full);
         exit when Pos = 0;
         if K < Nth then
            From := Pos + Full'Length;
         end if;
      end loop;
      if Pos = 0 then
         return 0;
      end if;
      J := Pos + Full'Length;
      while J <= Text'Last and then Text (J) /= ':' loop
         J := J + 1;
      end loop;
      if J > Text'Last then
         return 0;
      end if;
      J := J + 1;  --  past the colon
      while J <= Text'Last and then Text (J) = ' ' loop
         J := J + 1;
      end loop;
      if J > Text'Last then
         return 0;
      end if;
      return J;
   end Key_Value_At;

   --  Assert the first value bound to Key in Doc equals the Expected text.
   procedure Assert_Key_Value (Doc : Ser.Dump_Document; Key : String; Expected : String; Message : String) is
      Text : constant String := Ser.Value (Doc);
      V    : constant Natural := Key_Value_At (Text, Key);
   begin
      Assert (V > 0, Message & ": key """ & Key & """ must be present");
      if V + Expected'Length - 1 > Text'Last then
         Assert (False, Message & ": value of key """ & Key & """ is truncated in the document");
      end if;
      Assert (Text (V .. V + Expected'Length - 1) = Expected, Message & ": wrong value for key """ & Key & """");
   end Assert_Key_Value;

   --  Structural validity scanner (REQ-IRJSON-010): brace and bracket
   --  balance outside strings, closed quotes, even string delimiters.
   procedure Assert_Structurally_Balanced (Doc : Ser.Dump_Document; Message : String) is
      Text      : constant String := Ser.Value (Doc);
      Obj_Open  : Natural := 0;
      Obj_Close : Natural := 0;
      Arr_Open  : Natural := 0;
      Arr_Close : Natural := 0;
      Quotes    : Natural := 0;
      In_String : Boolean := False;
      Escaped   : Boolean := False;
   begin
      for I in Text'Range loop
         if Escaped then
            Escaped := False;
         elsif In_String and then Text (I) = '\' then
            Escaped := True;
         elsif Text (I) = '"' then
            In_String := not In_String;
            Quotes := Quotes + 1;
         elsif not In_String then
            case Text (I) is
               when '{'    =>
                  Obj_Open := Obj_Open + 1;

               when '}'    =>
                  Obj_Close := Obj_Close + 1;

               when '['    =>
                  Arr_Open := Arr_Open + 1;

               when ']'    =>
                  Arr_Close := Arr_Close + 1;

               when others =>
                  null;
            end case;
         end if;
      end loop;
      Assert (not In_String, Message & ": document must close every string");
      Assert (Obj_Open = Obj_Close, Message & ": braces must balance");
      Assert (Arr_Open = Arr_Close, Message & ": brackets must balance");
      Assert (Quotes mod 2 = 0, Message & ": string delimiters must be even");
   end Assert_Structurally_Balanced;

   --  True when the value posted at Pos in Text equals Expected (position
   --  as returned by Key_Value_At; bounds-guarded).
   function Value_At_Is (Text : String; Pos : Natural; Expected : String) return Boolean is
   begin
      if Pos = 0 or else Pos + Expected'Length - 1 > Text'Last then
         return False;
      end if;
      return Text (Pos .. Pos + Expected'Length - 1) = Expected;
   end Value_At_Is;

   --  True when the completion Result offers the plain Value.
   function Comp_Has_Item (Result : Comp.Completion_Result; Value : String) return Boolean is
   begin
      for I in 1 .. Comp.Item_Count (Result) loop
         if To_Latin_1 (Comp.Value_Of (Comp.Completion_Item_Vectors.Element (Result.Items, I))) = Value then
            return True;
         end if;
      end loop;
      return False;
   end Comp_Has_Item;

   --  Helper: build an argv vector from user tokens (no program-name slot).
   function Make_Argv (T1 : String; T2 : String := ""; T3 : String := "") return Aclida.CLI.Native_Vectors.Vector is
      V : Aclida.CLI.Native_Vectors.Vector;
   begin
      Aclida.CLI.Native_Vectors.Append (V, T1);
      if T2 /= "" then
         Aclida.CLI.Native_Vectors.Append (V, T2);
      end if;
      if T3 /= "" then
         Aclida.CLI.Native_Vectors.Append (V, T3);
      end if;
      return V;
   end Make_Argv;

   ---------------------------------------------------------------------------
   --  Shared fixtures (Initialize_Root gives the root ID 1;
   --  Add_Subcommand assigns increasing ids).
   ---------------------------------------------------------------------------

   --  Root-only registry: root "app" / "Test application".
   procedure Fill_Minimal_Reg (Reg : out Cmd.Command_Registry) is
      Root_C  : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Test application");
      Root_Id : Cmd.Command_Id;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
   end Fill_Minimal_Reg;

   function Make_Minimal_Reg return Aclida_Registry_Test_Support.Scoped_Registry is
   begin
      return Result : Aclida_Registry_Test_Support.Scoped_Registry do
         Fill_Minimal_Reg (Result.Ref.all);
      end return;
   end Make_Minimal_Reg;

   --  The bare-bones dump: root "min" with an EMPTY description, so every
   --  optional facet is unset (minimal-dump test).
   procedure Fill_Bare_Reg (Reg : out Cmd.Command_Registry) is
      Root_C  : constant Cmd.Command := Cmd.Make_Root_Command ("min", "");
      Root_Id : Cmd.Command_Id;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
   end Fill_Bare_Reg;

   function Make_Bare_Reg return Aclida_Registry_Test_Support.Scoped_Registry is
   begin
      return Result : Aclida_Registry_Test_Support.Scoped_Registry do
         Fill_Bare_Reg (Result.Ref.all);
      end return;
   end Make_Bare_Reg;

   --  Two-command registry: root "app" + one "serve" subcommand (the golden
   --  fixture; REQ-IRJSON-010).
   procedure Fill_Two_Command_Reg (Reg : out Cmd.Command_Registry) is
      Root_C   : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Test application");
      Serve_C  : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      Root_Id  : Cmd.Command_Id;
      Serve_Id : Cmd.Command_Id;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Serve_C, Serve_Id);
   end Fill_Two_Command_Reg;

   function Make_Two_Command_Reg return Aclida_Registry_Test_Support.Scoped_Registry is
   begin
      return Result : Aclida_Registry_Test_Support.Scoped_Registry do
         Fill_Two_Command_Reg (Result.Ref.all);
      end return;
   end Make_Two_Command_Reg;

   ---------------------------------------------------------------------------
   --  Golden fixture (REQ-IRJSON-010).  Byte-exact document for the
   --  two-command registry-only dump.  Pinned canonical layout:
   --    * two-space indentation per nesting level,
   --    * "key": value on one line (one space after the colon),
   --    * comma-terminated members except the last of a block,
   --    * member order from the tech-spec section 3.2 order table
   --      (envelope: opencli, schema, info, command; command nodes:
   --      name, description, commands, ...; the info block always carries
   --      version and the application-wide parser settings, ADR-0033 §7),
   --    * facets whose IR value is unset are omitted (REQ-IRJSON-003),
   --    * exactly one trailing newline (Serialize_To_JSON contract).
   --  Decision D7 makes the output pure ASCII on every backend, so this
   --  single literal is shared by all four backend binaries.
   Golden_Document : constant String :=
     "{"
     & NL
     & "  ""opencli"": ""0.1"","
     & NL
     & "  ""schema"": ""aclida-2"","
     & NL
     & "  ""info"": {"
     & NL
     & "    ""title"": ""app"","
     & NL
     & "    ""summary"": ""Test application"","
     & NL
     & "    ""version"": """","
     & NL
     & "    ""x-aclida-unknown-params"": ""strict"","
     & NL
     & "    ""x-aclida-collected-argument-warning"": true,"
     & NL
     & "    ""x-aclida-conflict-strategy"": ""local-priority"","
     & NL
     & "    ""x-aclida-variadic-terminator"": ""++"","
     & NL
     & "    ""x-aclida-value-source-precedence"": ["
     & NL
     & "      ""cli"","
     & NL
     & "      ""environment"","
     & NL
     & "      ""configuration-provider"","
     & NL
     & "      ""default"""
     & NL
     & "    ]"
     & NL
     & "  },"
     & NL
     & "  ""conventions"": {"
     & NL
     & "    ""groupOptions"": true,"
     & NL
     & "    ""optionSeparator"": "" "","
     & NL
     & "    ""x-aclida-attached-separator"": ""="""
     & NL
     & "  },"
     & NL
     & "  ""command"": {"
     & NL
     & "    ""name"": ""app"","
     & NL
     & "    ""description"": ""Test application"","
     & NL
     & "    ""commands"": ["
     & NL
     & "      {"
     & NL
     & "        ""name"": ""serve"","
     & NL
     & "        ""description"": ""Serve command"""
     & NL
     & "      }"
     & NL
     & "    ]"
     & NL
     & "  }"
     & NL
     & "}"
     & NL;

   ---------------------------------------------------------------------------
   --  Suite 1: Document envelope  @relation(REQ-IRJSON-002)
   ---------------------------------------------------------------------------

   type Envelope_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Envelope_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Envelope_Test);

   --  @relation(REQ-IRJSON-002)
   procedure Test_Envelope_Markers_And_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-002)
   procedure Test_Info_Identity_Block (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Envelope_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Document Envelope (REQ-IRJSON-002)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Envelope_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Envelope_Markers_And_Order'Access,
          AUnit.Format ("Envelope: opencli/schema/info/command in fixed order")));    --  @relation(REQ-IRJSON-002)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Info_Identity_Block'Access,
          AUnit.Format ("Info block: title/summary/version; nothing fabricated")));  --  @relation(REQ-IRJSON-002)
   end Register_Tests;

   procedure Test_Envelope_Markers_And_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.4
      pragma Unreferenced (T);
      Reg_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Minimal_Reg;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Doc        : constant Ser.Dump_Document := Document (Reg, Cmd.Command_Id (1));
      P_Ocli     : Natural;
      P_Sch      : Natural;
      P_Info     : Natural;
      P_Cmd      : Natural;
   begin
      --  Marker constants pin the exact version/name strings.
      pragma Compile_Time_Error (not (Ser.Opencli_Version_Marker = "0.1"), "Opencli_Version_Marker must be ""0.1""");
      pragma
        Compile_Time_Error
          (not (Ser.Schema_Version_Marker = "aclida-2"), "Schema_Version_Marker must be ""aclida-2"" (ADR-0033)");
      Assert (Doc_Contains (Doc, """schema"": ""aclida-2"""), "the document carries the aclida-2 marker");
      pragma
        Compile_Time_Error
          (not (Ser.Dump_Command_Name = "__dump-registry"), "Dump_Command_Name must be ""__dump-registry""");

      --  Every dump carries the envelope, even for a minimal registry.
      Assert (Doc_Contains (Doc, """opencli"""), "Envelope must carry the opencli member");
      Assert (Doc_Contains (Doc, """schema"""), "Envelope must carry the schema member");
      Assert (Doc_Contains (Doc, """info"""), "Envelope must carry the info member");
      Assert (Doc_Contains (Doc, """command"""), "Envelope must carry the command member");

      --  Values come from the package constants (marker equality).
      Assert
        (Doc_Contains (Doc, Quoted (Ser.Opencli_Version_Marker)),
         "opencli value must be the Opencli_Version_Marker constant");
      Assert
        (Doc_Contains (Doc, Quoted (Ser.Schema_Version_Marker)),
         "schema value must be the Schema_Version_Marker constant");

      P_Ocli := Position_Of (Doc, """opencli""");
      P_Sch := Position_Of (Doc, """schema""");
      P_Info := Position_Of (Doc, """info""");
      P_Cmd := Position_Of (Doc, """command""");
      Assert
        (P_Ocli > 0 and then P_Sch > 0 and then P_Info > 0 and then P_Cmd > 0,
         "All four top-level member keys must be present");
      Assert
        (P_Ocli < P_Sch and then P_Sch < P_Info and then P_Info < P_Cmd,
         "Top-level members must appear in fixed order: opencli < schema < info < command");
   end Test_Envelope_Markers_And_Order;

   procedure Test_Info_Identity_Block (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.4 llr_21_command_ir_json_dump.25
      pragma Unreferenced (T);
      Reg_Holder  : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Minimal_Reg;
      Reg         : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_Id     : constant Cmd.Command_Id := Cmd.Command_Id (1);
      Version_Doc : constant Ser.Dump_Document :=
        Document (Ser.Make_Dump_Input (Reg, Root_Id, Version_Options ("2.1.0")));
      Plain_Doc   : constant Ser.Dump_Document := Document (Ser.Make_Dump_Input (Reg, Root_Id));
   begin
      --  Identity data supplied at dump time lands in the info block.
      Assert_Key_Value (Version_Doc, "title", Quoted ("app"), "Info title must be the root command name");
      Assert_Key_Value
        (Version_Doc, "summary", Quoted ("Test application"), "Info summary must be the root description");
      Assert_Key_Value (Version_Doc, "version", Quoted ("2.1.0"), "Info version must be the supplied App_Version");

      --  Nothing is fabricated: without App_Version, info.version (required
      --  by OpenCLI) is the empty string (ADR-0033 §2); there is never a
      --  license member (not in the IR) and no env-prefix member without a
      --  prefix.
      Assert
        (Doc_Contains (Plain_Doc, """version"": """""), "Empty App_Version must emit info.version as the empty string");
      Assert (not Doc_Contains (Plain_Doc, """license"""), "License must never be fabricated (not in the IR)");
      Assert
        (not Doc_Contains (Version_Doc, """x-aclida-env-prefix"""),
         "Empty Env_Prefix must omit info.x-aclida-env-prefix");
      Assert
        (Count_Occurrences (Ser.Value (Plain_Doc), """info""") = 1,
         "The info member is carried exactly once by the envelope");
   end Test_Info_Identity_Block;

   ---------------------------------------------------------------------------
   --  Suite 2: Command-node field mapping  @relation(REQ-IRJSON-003)
   ---------------------------------------------------------------------------

   type Command_Mapping_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Command_Mapping_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Command_Mapping_Test);

   --  @relation(REQ-IRJSON-003)
   procedure Test_Command_Field_Mapping (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-003)
   procedure Test_Parsing_Modes_Four_Values (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-003)
   procedure Test_Subcommands_Registration_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Command_Mapping_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Command-Node Field Mapping (REQ-IRJSON-003)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Command_Mapping_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Command_Field_Mapping'Access,
          AUnit.Format ("Command nodes: name, x-aclida-long-description, aliases, etc.")));
      --  @relation(REQ-IRJSON-003)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Parsing_Modes_Four_Values'Access,
          AUnit.Format
            ("x-aclida-parsing-mode: direct/hybrid/topic, normal omitted")));    --  @relation(REQ-IRJSON-003)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Subcommands_Registration_Order'Access,
          AUnit.Format ("commands[] recurses in registration order (no re-sorting)")));    --  @relation(REQ-IRJSON-003)
   end Register_Tests;

   procedure Test_Command_Field_Mapping (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.5
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : Cmd.Command := Cmd.Make_Root_Command ("app", "Test application");
      Zulu_C     : Cmd.Command := Cmd.Make_Command ("zulu", "First registered");
      Legacy_C   : Cmd.Command := Cmd.Make_Command ("legacy", "Old spelling");
      Secret_C   : Cmd.Command := Cmd.Make_Command ("secret", "Undocumented switch");
      Level_C    : Cmd.Command := Cmd.Make_Command ("addlevel", "Nested grandchild");
      Root_Id    : Cmd.Command_Id;
      Zulu_Id    : Cmd.Command_Id;
      Legacy_Id  : Cmd.Command_Id;
      Secret_Id  : Cmd.Command_Id;
      Level_Id   : Cmd.Command_Id;
      Doc        : Ser.Dump_Document;
   begin
      Cmd.Set_Long_Description (Root_C, "Root long description text");
      --  Registration-order alias emission: add A then B; A must stay first.
      Cmd.Add_Alias (Zulu_C, "alpha-alias");
      Cmd.Add_Alias (Zulu_C, "beta-alias");
      Cmd.Set_Deprecated (Legacy_C, "Use modern instead");
      Cmd.Set_Hidden (Secret_C);

      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Zulu_C, Zulu_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Legacy_C, Legacy_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Secret_C, Secret_Id);
      Cmd.Add_Subcommand (Reg, Zulu_Id, Level_C, Level_Id);

      Doc := Document (Reg, Root_Id);

      Assert (Doc_Contains (Doc, """name"""), "Every command node must carry name");
      Assert (Position_Of (Doc, """Test application""") > 0, "Root description must be carried");
      Assert
        (Doc_Contains (Doc, """x-aclida-long-description""") and then Doc_Contains (Doc, "Root long description text"),
         "x-aclida-long-description must be emitted when set");

      --  Registered alias order (quoted patterns are collision-free).
      Assert (Position_Of (Doc, """alpha-alias""") > 0, "Alias A must be emitted");
      Assert (Position_Of (Doc, """beta-alias""") > 0, "Alias B must be emitted");
      Assert
        (Position_Of (Doc, """alpha-alias""") < Position_Of (Doc, """beta-alias"""),
         "Aliases must be emitted in registration order (A before B)");

      Assert (Position_Of (Doc, """hidden""") > 0, "Hidden flag must be emitted when true");
      Assert (Position_Of (Doc, """x-aclida-deprecated""") > 0, "Deprecated state must be emitted when true");
      Assert
        (Doc_Contains (Doc, """x-aclida-deprecation-message""") and then Doc_Contains (Doc, "Use modern instead"),
         "x-aclida-deprecation-message must carry the declared message");

      --  Unset facets are omitted: exactly the secret command is hidden.
      Assert
        (Count_Occurrences (Ser.Value (Doc), """hidden""") = 1, "Only the hidden command carries the hidden facet");

      --  Nested 3-level tree: the grandchild appears after its parent.
      Assert
        (Position_Of (Doc, """addlevel""") > Position_Of (Doc, """zulu"""),
         "Nested child must sit inside its parent's subtree");
   end Test_Command_Field_Mapping;

   procedure Test_Parsing_Modes_Four_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.5
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("modes", "Mode fixture");
      Normal_C   : Cmd.Command := Cmd.Make_Command ("plain-cmd", "Normal mode");
      Direct_C   : Cmd.Command := Cmd.Make_Direct_Command ("direct-cmd", "Direct mode");
      Hybrid_C   : Cmd.Command := Cmd.Make_Hybrid_Command ("hybrid-cmd", "Hybrid mode");
      Topic_C    : Cmd.Command :=
        Cmd.Make_Topic (Name => "topic-cmd", Description => "Help topic", Long_Description => "Topic long text");
      Root_Id    : Cmd.Command_Id;
      S1         : Cmd.Command_Id;
      S2         : Cmd.Command_Id;
      S3         : Cmd.Command_Id;
      S4         : Cmd.Command_Id;
      Doc        : Ser.Dump_Document;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Normal_C, S1);
      Cmd.Add_Subcommand (Reg, Root_Id, Direct_C, S2);
      Cmd.Add_Subcommand (Reg, Root_Id, Hybrid_C, S3);
      Cmd.Add_Subcommand (Reg, Root_Id, Topic_C, S4);
      Doc := Document (Reg, Root_Id);

      --  ADR-0033 §3: x-aclida-parsing-mode, omitted for normal; the
      --  aclida-1 keys parsingMode and x-aclida-topic are retired.
      Assert (not Doc_Contains (Doc, """normal"""), "Mode_Normal is the default: no parsing-mode member");
      Assert
        (Count_Occurrences (Ser.Value (Doc), """x-aclida-parsing-mode""") = 3,
         "exactly the three non-normal commands carry x-aclida-parsing-mode: " & Ser.Value (Doc));
      Assert
        (Doc_Contains (Doc, """x-aclida-parsing-mode"": ""direct"""),
         "Mode_Direct must map to x-aclida-parsing-mode ""direct""");
      Assert
        (Doc_Contains (Doc, """x-aclida-parsing-mode"": ""hybrid"""),
         "Mode_Hybrid must map to x-aclida-parsing-mode ""hybrid""");
      Assert
        (Doc_Contains (Doc, """x-aclida-parsing-mode"": ""topic"""),
         "Mode_Topic must map to x-aclida-parsing-mode ""topic""");
      Assert
        (not Doc_Contains (Doc, """parsingMode""") and then not Doc_Contains (Doc, """x-aclida-topic"""),
         "the aclida-1 keys parsingMode and x-aclida-topic are retired");
   end Test_Parsing_Modes_Four_Values;

   procedure Test_Subcommands_Registration_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.5
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("ordapp", "Order fixture");
      Zeta_C     : Cmd.Command := Cmd.Make_Command ("zeta", "Registered first");
      Beta_C     : Cmd.Command := Cmd.Make_Command ("beta-cmd", "Registered second");
      Root_Id    : Cmd.Command_Id;
      Zeta_Id    : Cmd.Command_Id;
      Beta_Id    : Cmd.Command_Id;
      Doc        : Ser.Dump_Document;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Zeta_C, Zeta_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Beta_C, Beta_Id);
      Doc := Document (Reg, Root_Id);

      Assert (Position_Of (Doc, """commands""") > 0, "commands[] member must be emitted (ADR-0033 §3)");
      Assert (not Doc_Contains (Doc, """subcommands"""), "the aclida-1 key subcommands is retired");
      Assert (Position_Of (Doc, """zeta""") > 0, "First-registered subcommand must be emitted");
      Assert (Position_Of (Doc, """beta-cmd""") > 0, "Second-registered subcommand must be emitted");
      Assert
        (Position_Of (Doc, """zeta""") < Position_Of (Doc, """beta-cmd"""),
         "commands[] must follow registration order (zeta before beta-cmd), not a name sort");
   end Test_Subcommands_Registration_Order;

   ---------------------------------------------------------------------------
   --  Suite 3: exitCodes facet  @relation(REQ-IRJSON-004)
   ---------------------------------------------------------------------------

   type Exit_Codes_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Exit_Codes_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Exit_Codes_Test);

   --  @relation(REQ-IRJSON-004)
   procedure Test_Exit_Codes_Declaration_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Exit_Codes_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("exitCodes Facet (REQ-IRJSON-004)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Exit_Codes_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Exit_Codes_Declaration_Order'Access,
          AUnit.Format
            ("exitCodes: declaration order, numeric code, omitted when none")));    --  @relation(REQ-IRJSON-004)
   end Register_Tests;

   procedure Test_Exit_Codes_Declaration_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.6
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : Cmd.Command := Cmd.Make_Root_Command ("exitapp", "Exit code fixture");
      Plain_C    : Cmd.Command := Cmd.Make_Command ("plain-cmd", "Without declarations");
      Root_Id    : Cmd.Command_Id;
      Plain_Id   : Cmd.Command_Id;
      Doc        : Ser.Dump_Document;
   begin
      Cmd.Add_Exit_Code (Root_C, 0, "Success");
      Cmd.Add_Exit_Code (Root_C, 69, "Usage error");
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Plain_C, Plain_Id);

      Doc := Document (Reg, Root_Id);

      Assert (Position_Of (Doc, """exitCodes""") > 0, "A command with declared codes must carry exitCodes[]");
      Assert (Position_Of (Doc, """Success""") > 0, "Entry descriptions must be carried as plain strings");
      Assert (Position_Of (Doc, """Usage error""") > 0, "Second declared description must be carried");
      Assert
        (Position_Of (Doc, """Success""") < Position_Of (Doc, """Usage error"""),
         "Entries must follow declaration order (0/Success before 69/Usage error)");
      --  The first declared code is emitted as the JSON number 0.
      Assert_Key_Value (Doc, "code", "0", "The declared code must be emitted as a JSON number");

      --  A command without declarations carries no exitCodes member at all.
      Assert
        (Count_Occurrences (Ser.Value (Doc), """exitCodes""") = 1,
         "A command with no declared codes must NOT carry exitCodes[]");
   end Test_Exit_Codes_Declaration_Order;

   ---------------------------------------------------------------------------
   --  Suite 4: x-aclida-categories  @relation(REQ-IRJSON-005)
   ---------------------------------------------------------------------------

   --  Long-lived category storage (Category_Access must point at constants).
   Network_Cat : aliased constant Args.Category_Description :=
     Args.Make_Category (Name => "Network:", Description => "Connection grouping");

   type Categories_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Categories_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Categories_Test);

   --  @relation(REQ-IRJSON-005)
   procedure Test_Category_Emit_All_Or_None (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-005)
   procedure Test_Option_Category_Emit (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Categories_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("x-aclida-category Facet (REQ-IRJSON-005)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Categories_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Category_Emit_All_Or_None'Access,
          AUnit.Format
            ("Command category on its own node; no roll-up; uncategorized omitted")));    --  @relation(REQ-IRJSON-005)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Option_Category_Emit'Access,
          AUnit.Format
            ("Feed option category under a per-option x-aclida-category key")));    --  @relation(REQ-IRJSON-005)
   end Register_Tests;

   procedure Test_Category_Emit_All_Or_None (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.7
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("catapp", "Category fixture");
      Network_C  : Cmd.Command := Cmd.Make_Command ("network", "Network commands");
      Plain_C    : Cmd.Command := Cmd.Make_Command ("plain-cmd", "Uncategorised");
      Root_Id    : Cmd.Command_Id;
      Net_Id     : Cmd.Command_Id;
      Plain_Id   : Cmd.Command_Id;
      Doc        : Ser.Dump_Document;
   begin
      Cmd.Set_Category (Network_C, Network_Cat'Access);
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Network_C, Net_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Plain_C, Plain_Id);

      Doc := Document (Reg, Root_Id);

      Assert (Position_Of (Doc, """x-aclida-category""") > 0, "A categorized command must carry its x-aclida-category");
      Assert (Position_Of (Doc, """Network:""") > 0, "The category name must be carried");
      Assert (Position_Of (Doc, """Connection grouping""") > 0, "The category description must be carried");

      --  Exactly the one categorized command carries the facet; the
      --  derived roll-up is retired (ADR-0033 §3).
      Assert
        (Count_Occurrences (Ser.Value (Doc), """x-aclida-category""") = 1,
         "Uncategorized commands must not carry the x-aclida-category key");
      Assert (not Doc_Contains (Doc, """x-aclida-categories"""), "the x-aclida-categories roll-up is retired");
   end Test_Category_Emit_All_Or_None;

   procedure Test_Option_Category_Emit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.7
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("optcat", "Option category fixture");
      Net_C      : Cmd.Command := Cmd.Make_Command ("network", "Network commands");
      Root_Id    : Cmd.Command_Id;
      Net_Id     : Cmd.Command_Id;
      Opt        : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "host", Description => "Remote host", Category => Network_Cat'Access);
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Net_C, Net_Id);

      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Aclida_Dump_Feed_Support.Add_Arg (Input, Net_Id, Opt);
      Doc := Document (Input);

      Assert (Position_Of (Doc, """x-aclida-category""") > 0, "A categorized option must carry its category reference");
      Assert (Position_Of (Doc, """Network:""") > 0, "The option's category name must be carried");

      --  The option carries its own category; its command gets no roll-up.
      Assert
        (Count_Occurrences (Ser.Value (Doc), """x-aclida-category""") = 1,
         "Exactly one option object carries the per-option category key");
   end Test_Option_Category_Emit;

   ---------------------------------------------------------------------------
   --  Suite 5: env bindings  @relation(REQ-IRJSON-006)
   ---------------------------------------------------------------------------

   type Env_Bindings_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Env_Bindings_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Env_Bindings_Test);

   --  @relation(REQ-IRJSON-006)
   procedure Test_Explicit_And_Derived_Env_Names (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-006)
   procedure Test_No_Binding_Omits_Env_Keys (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Env_Bindings_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Environment Binding Facet (REQ-IRJSON-006)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Env_Bindings_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Explicit_And_Derived_Env_Names'Access,
          AUnit.Format ("Env bindings: explicit name, derived name, no roll-up")));    --  @relation(REQ-IRJSON-006)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_No_Binding_Omits_Env_Keys'Access,
          AUnit.Format
            ("Options with no binding carry no env keys (effective names only)")));    --  @relation(REQ-IRJSON-006)
   end Register_Tests;

   procedure Test_Explicit_And_Derived_Env_Names (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.8
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("svc", "Service application");
      Config_C   : Cmd.Command := Cmd.Make_Command ("config", "Configure the app");
      Root_Id    : Cmd.Command_Id;
      Config_Id  : Cmd.Command_Id;
      Port_Opt   : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name       => "port",
           Description     => "Port to listen on",
           Env_Name        => "SVC_PORT",
           Env_Is_Explicit => True,
           Allow_Empty_Env => True);
      Db_Opt     : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "database-url", Description => "Database URL");
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Config_C, Config_Id);

      Input := Ser.Make_Dump_Input (Reg, Root_Id, Prefix_Options ("SVC"));
      Aclida_Dump_Feed_Support.Add_Arg (Input, Config_Id, Port_Opt);
      Aclida_Dump_Feed_Support.Add_Arg (Input, Config_Id, Db_Opt);
      Doc := Document (Input);

      --  Explicit binding: the declared name is carried unchanged.
      Assert_Key_Value (Doc, "x-aclida-env", Quoted ("SVC_PORT"), "Explicit env name must be emitted unchanged");

      --  Derived binding (D4): the emitted name is the CONCRETE name the
      --  process actually consults -- prefix + upper-cased long name with
      --  '-' replaced by '_' (FUNC-SHELL-002-B rules).
      Assert
        (Position_Of (Doc, """SVC_DATABASE_URL""") > 0,
         "Derived env name must be the effective concrete name (SVC_DATABASE_URL)");

      --  The allow-empty toggle travels with every binding, explicit either
      --  way (true for --port, false for --database-url).
      Assert
        (Count_Occurrences (Ser.Value (Doc), """x-aclida-env-allow-empty""") = 2,
         "The allow-empty toggle must be emitted with each env binding");
      Assert
        (Doc_Contains (Doc, """x-aclida-env-allow-empty"": true")
         and then Doc_Contains (Doc, """x-aclida-env-allow-empty"": false"),
         "The allow-empty toggle carries the declared value");

      --  No derived roll-up of the env names (ADR-0033 §3).
      Assert (not Doc_Contains (Doc, """x-aclida-envNames"""), "the x-aclida-envNames roll-up is retired");
   end Test_Explicit_And_Derived_Env_Names;

   procedure Test_No_Binding_Omits_Env_Keys (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.8
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("quiet", "No env bindings");
      Root_Id    : Cmd.Command_Id;
      Plain_Opt  : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "plain-option", Description => "No env binding here");
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);

      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Aclida_Dump_Feed_Support.Add_Arg (Input, Cmd.No_Command, Plain_Opt);
      Doc := Document (Input);

      --  The unbound option still reaches the document (nothing dropped).
      Assert
        (Position_Of (Doc, """--plain-option""") > 0,
         "An unbound feed option must still be emitted as an option object");
      Assert (not Doc_Contains (Doc, """x-aclida-env"""), "Options with no binding must NOT carry an env key");
      Assert
        (not Doc_Contains (Doc, """x-aclida-envNames"""),
         "A command with no env-bound options must not carry x-aclida-envNames[]");
   end Test_No_Binding_Omits_Env_Keys;

   ---------------------------------------------------------------------------
   --  Suite 6: x-aclida namespace + coverage gaps  @relation(REQ-IRJSON-007)
   --           and unmatched-entry emission (D3)  @relation(REQ-IRJSON-001)
   ---------------------------------------------------------------------------

   type Namespace_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Namespace_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Namespace_Test);

   --  @relation(REQ-IRJSON-007)
   procedure Test_Topic_Facet_Namespace (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-007)
   procedure Test_Unknown_Params_Facet (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-001)
   procedure Test_Unmatched_Registry_Option_Still_Emits (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  llr_21_command_ir_json_dump.10: the coverage-audit gap dispositions
   procedure Test_Documented_Coverage_Gaps (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Namespace_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("x-aclida Namespace Facets (REQ-IRJSON-007, D3)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Namespace_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Topic_Facet_Namespace'Access,
          AUnit.Format ("Topics: x-aclida-parsing-mode topic; no plain topic key")));    --  @relation(REQ-IRJSON-007)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Unknown_Params_Facet'Access,
          AUnit.Format ("x-aclida-unknown-params on explicit override only")));    --  @relation(REQ-IRJSON-007)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Unmatched_Registry_Option_Still_Emits'Access,
          AUnit.Format ("Registry Option_Def entries still emit (nothing dropped)")));    --  @relation(REQ-IRJSON-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Documented_Coverage_Gaps'Access,
          AUnit.Format ("Coverage-audit gap dispositions on a dumped IR (REQ-IRJSON-007)")));
   end Register_Tests;

   procedure Test_Topic_Facet_Namespace (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.5 llr_21_command_ir_json_dump.9
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("nsapp", "Namespace fixture");
      Guide_C    : Cmd.Command :=
        Cmd.Make_Topic (Name => "guide", Description => "Guides", Long_Description => "Guide long text");
      Plain_C    : Cmd.Command := Cmd.Make_Command ("plain-cmd", "Plain non-topic");
      Root_Id    : Cmd.Command_Id;
      Guide_Id   : Cmd.Command_Id;
      Plain_Id   : Cmd.Command_Id;
      Doc        : Ser.Dump_Document;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Guide_C, Guide_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Plain_C, Plain_Id);
      Doc := Document (Reg, Root_Id);

      --  ADR-0033 §3: the topic is the x-aclida-parsing-mode value "topic";
      --  x-aclida-topic is retired.
      Assert
        (Count_Occurrences (Ser.Value (Doc), """x-aclida-parsing-mode"": ""topic""") = 1,
         "Exactly the topic command carries x-aclida-parsing-mode ""topic""");
      Assert (not Doc_Contains (Doc, """x-aclida-topic"""), "x-aclida-topic is retired");

      --  No plain (non-x-aclida) key smuggles the topic concept: the only
      --  "topic" string is the parsing-mode value.
      Assert
        (Count_Occurrences (Ser.Value (Doc), """topic""") = 1,
         "No extra plain key may encode the topic concept (only the parsing-mode value): " & Ser.Value (Doc));
   end Test_Topic_Facet_Namespace;

   procedure Test_Unknown_Params_Facet (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.23 llr_21_command_ir_json_dump.9
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("unkapp", "Unknown-params fixture");
      Flex_C     : Cmd.Command := Cmd.Make_Command ("flex", "Collector override");
      Quiet_C    : Cmd.Command := Cmd.Make_Command ("permissive0", "Permissive override");
      Plain_C    : Cmd.Command := Cmd.Make_Command ("plain-cmd", "Default mode");
      Root_Id    : Cmd.Command_Id;
      Flex_Id    : Cmd.Command_Id;
      Quiet_Id   : Cmd.Command_Id;
      Plain_Id   : Cmd.Command_Id;
      Doc        : Ser.Dump_Document;
   begin
      Cmd.Set_Unknown_Mode (Flex_C, Par.Mode_Collector);
      Cmd.Set_Unknown_Mode (Quiet_C, Par.Mode_Permissive);

      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Flex_C, Flex_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Quiet_C, Quiet_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Plain_C, Plain_Id);
      Doc := Document (Reg, Root_Id);

      Check_Override_Values :
      declare
         T1    : constant String := Ser.Value (Doc);
         Count : constant Natural := Count_Occurrences (Ser.Value (Doc), """x-aclida-unknown-params""");
         V0    : constant Natural := Key_Value_At (T1, "x-aclida-unknown-params", 1);
         V1    : constant Natural := Key_Value_At (T1, "x-aclida-unknown-params", 2);
         V2    : constant Natural := Key_Value_At (T1, "x-aclida-unknown-params", 3);
      begin
         --  The application-wide value on info (ADR-0033 §7), then the
         --  per-command overrides only.
         Assert (Count = 3, "info plus the commands with an explicit override carry x-aclida-unknown-params: " & T1);
         Assert (Value_At_Is (T1, V0, Quoted ("strict")), "info carries the application-wide mode (default strict)");
         Assert (Value_At_Is (T1, V1, Quoted ("collector")), "First override must emit the collector mode image");
         Assert (Value_At_Is (T1, V2, Quoted ("permissive")), "Second override must emit the permissive mode image");
      end Check_Override_Values;
   end Test_Unknown_Params_Facet;

   procedure Test_Unmatched_Registry_Option_Still_Emits (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.5
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("d3app", "D3 fixture");
      Sub_C      : Cmd.Command := Cmd.Make_Command ("d3cmd", "Registry options without feed");
      Root_Id    : Cmd.Command_Id;
      Sub_Id     : Cmd.Command_Id;
      Doc        : Ser.Dump_Document;
   begin
      Cmd.Add_Option (Sub_C, Aclida_Parse_Support.Def_Long_Option ("verbose", False, "Verbose output"));
      Cmd.Add_Option (Sub_C, Aclida_Parse_Support.Def_Option ('f', "file", True, "Input files", Is_Variadic => True));

      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Sub_C, Sub_Id);
      Doc := Document (Reg, Root_Id);

      Assert (Position_Of (Doc, """options""") > 0, "The command must carry its options[] array");
      Assert
        (Position_Of (Doc, """--verbose""") > 0, "Long names are emitted dash-prefixed per the superset convention");
      Assert (Position_Of (Doc, """--file""") > 0, "Unmatched registry Option_Def entries are still emitted (D3)");
      Assert (not Doc_Contains (Doc, """x-aclida-deprecated"""), "An undeclared option carries no deprecation facet");
   end Test_Unmatched_Registry_Option_Still_Emits;

   --  llr_21_command_ir_json_dump.10: re-validate the documented coverage-audit
   --  gap dispositions on a CURRENT dumped IR.  The audit table itself is a
   --  document obligation; what is runtime-observable is that every facet the
   --  audit lists as a gap keeps the documented disposition.
   --  A custom instance validator: the API exposes no identity for it, so the
   --  coverage audit can only document/count it (llr_21_command_ir_json_dump.10
   --  / .22).
   function Sample_Validator (Value : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Types.Validation_Result;

   function Sample_Validator (Value : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Types.Validation_Result is
      pragma Unreferenced (Value);
   begin
      return Aclida.CLI.Types.Validation_Success;
   end Sample_Validator;

   procedure Test_Documented_Coverage_Gaps (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.10
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Test application");
      Sub_C      : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      Root_Id    : Cmd.Command_Id;
      Sub_Id     : Cmd.Command_Id;
      Opt        : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "sample", Description => "Plain translatable text");
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Sub_C, Sub_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id, Version_Options ("1.0"));

      --  One global hook and one command-scoped hook: the audit's documented
      --  hook gap is "only point, priority and command scope are emitted"
      --  (handler code and descriptions are not data).
      Aclida_Dump_Feed_Support.Add_Hook (Input, Aclida.CLI.Hooks.On_Initialize, 7, Cmd.No_Command);
      Aclida_Dump_Feed_Support.Add_Hook (Input, Aclida.CLI.Hooks.On_Pre_Handler, 3, Cmd.Command_Id_Extended (Sub_Id));
      String_Args.Add_Validator (Opt, Sample_Validator'Access);
      Aclida_Dump_Feed_Support.Add_Arg (Input, Cmd.No_Command, Opt);
      Doc := Document (Input);

      Assert (Doc_Contains (Doc, """x-aclida-hooks"""), "the hooks facet is emitted");
      Assert (Doc_Contains (Doc, """point"": ""on-initialize"""), "the hook point is emitted");
      Assert (Doc_Contains (Doc, """priority"""), "the hook priority is emitted");

      --  Documented gap (a): hook command scope is part of the emitted data.
      --  A global hook carries "global": true; a command-scoped hook carries
      --  its command path.
      Assert
        (Doc_Contains (Doc, """global"": true"), "a global hook's command scope SHALL be emitted as a global marker");
      Assert
        (Doc_Contains (Doc, """command"": ""serve"""),
         "a command-scoped hook's command scope SHALL be emitted as its command path");
      declare
         Text      : constant String := Ser.Value (Doc);
         Hooks_At  : constant Natural := Ada.Strings.Fixed.Index (Text, """x-aclida-hooks""");
         Hooks_End : constant Natural := Ada.Strings.Fixed.Index (Text (Hooks_At .. Text'Last), "]");
      begin
         Assert (Hooks_At > 0 and then Hooks_End > Hooks_At, "the hooks facet is a closed array");
         Assert
           (Ada.Strings.Fixed.Index (Text (Hooks_At .. Hooks_End), "description") = 0,
            "a hook carries no description -- documented gap");
      end;

      --  Documented gap: translatable fields are emitted as PLAIN STRINGS this
      --  slice; no TranslatableText {msgid, default} object shape.
      Assert
        (Doc_Contains (Doc, """description"": ""Plain translatable text"""),
         "translatable text is emitted as a plain string");
      Assert (not Doc_Contains (Doc, """msgid"""), "no TranslatableText object shape is emitted this slice");

      --  Documented gap (b): a custom validator has no identity in the API,
      --  so only its count is representable.  llr_21_command_ir_json_dump.22
      --  (which .10 cites) fixes the object's member set to {count,
      --  typeValidator}; any other member -- an id, a name, an identity, a
      --  kind, ... -- is a leaked identity and must fail.
      declare
         Text   : constant String := Ser.Value (Doc);
         Val_At : constant Natural := Ada.Strings.Fixed.Index (Text, """validators""");

         --  The JSON-insignificant whitespace removed, so only members remain.
         function Normalised (S : String) return String is
            Result : String (1 .. S'Length);
            Last   : Natural := 0;
         begin
            for C of S loop
               if C /= ' ' and then C /= ASCII.LF and then C /= ASCII.CR and then C /= ASCII.HT then
                  Last := Last + 1;
                  Result (Last) := C;
               end if;
            end loop;
            return Result (1 .. Last);
         end Normalised;
      begin
         Assert (Val_At > 0, "the option SHALL carry a validators object (documented .22 facet)");
         if Val_At > 0 then
            declare
               Open_At : constant Natural := Ada.Strings.Fixed.Index (Text (Val_At .. Text'Last), "{");
            begin
               Assert (Open_At > 0, "the validators object SHALL open with a brace");
               if Open_At > 0 then
                  declare
                     Close_At : constant Natural := Ada.Strings.Fixed.Index (Text (Open_At .. Text'Last), "}");
                     Object   : constant String :=
                       (if Close_At > Open_At then Normalised (Text (Open_At .. Close_At)) else "");
                  begin
                     Assert (Close_At > Open_At, "the validators object SHALL close with a brace");
                     Assert
                       (Object = "{""count"":1,""typeValidator"":false}",
                        "the custom validator SHALL be represented by its count and nothing else "
                        & "(no id/name/identity/kind): got ["
                        & Object
                        & "]");
                  end;
               end if;
            end;
         end if;
      end;

      --  Documented gap: StrictDoc @relation ids are source annotations, not
      --  runtime IR data, so they are not representable in the dump.
      Assert (not Doc_Contains (Doc, "@relation"), "traceability ids are not representable in the dump");
   end Test_Documented_Coverage_Gaps;

   ---------------------------------------------------------------------------
   --  Suite 7: self-exclusion + feed count contracts
   --           @relation(REQ-IRJSON-008) @relation(REQ-IRJSON-001)
   ---------------------------------------------------------------------------

   type Exclusion_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Exclusion_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Exclusion_Test);

   --  @relation(REQ-IRJSON-008)
   procedure Test_Self_Exclusion_By_Id (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-001)
   procedure Test_Feed_Count_Contracts (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-001)
   procedure Test_Add_Dump_Arg_Refuses_Unknown_Owner (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-020)
   procedure Test_Add_Dump_Hook_Refuses_Unknown_Owner (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-001)
   procedure Test_Dump_Options_Reach_Document (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-001)
   procedure Test_Dump_Options_Refuses_Owner_Outside_Tree (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Exclusion_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Self-Exclusion and Feed Counts (REQ-IRJSON-008/-001)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Exclusion_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Self_Exclusion_By_Id'Access,
          AUnit.Format ("Excluded captured Id skipped; registry-only form emits it")));    --  @relation(REQ-IRJSON-008)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Feed_Count_Contracts'Access,
          AUnit.Format
            ("Add_Dump_Arg / Add_Excluded_Command maintain the feed counts")));    --  @relation(REQ-IRJSON-001)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Add_Dump_Arg_Refuses_Unknown_Owner'Access,
          AUnit.Format ("Add_Dump_Arg refuses an owner outside the dump tree, names it, adds nothing")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Add_Dump_Hook_Refuses_Unknown_Owner'Access,
          AUnit.Format ("Add_Dump_Hook refuses an owner outside the dump tree, names it, adds nothing")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Dump_Options_Reach_Document'Access,
          AUnit.Format ("Make_Dump_Input takes the settings and the captured feed of Dump_Options as one record")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Dump_Options_Refuses_Owner_Outside_Tree'Access,
          AUnit.Format ("Make_Dump_Input refuses a captured or hook owner outside the dump tree (precondition)")));
   end Register_Tests;

   procedure Test_Self_Exclusion_By_Id (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.11
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("excapp", "Exclusion fixture");
      Serve_C    : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      Dump_C     : Cmd.Command := Cmd.Make_Command (Ser.Dump_Command_Name, "Internal registry dump");
      Root_Id    : Cmd.Command_Id;
      Serve_Id   : Cmd.Command_Id;
      Dump_Id    : Cmd.Command_Id;
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
      Doc2       : Ser.Dump_Document;
   begin
      Cmd.Set_Hidden (Dump_C);
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Serve_C, Serve_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Dump_C, Dump_Id);

      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Ser.Add_Excluded_Command (Input, Dump_Id, Ser.Dump_Command_Name);
      Doc := Document (Input);

      --  The walker skips the captured Id: no self-entry anywhere (D8).
      Assert
        (not Doc_Contains (Doc, Ser.Dump_Command_Name),
         "The excluded command must not appear anywhere in the emitted document");
      Assert (Doc_Contains (Doc, """serve"""), "Other commands are untouched by the exclusion");

      --  Documented contrast: the registry-only convenience overload walks
      --  the snapshot verbatim and has no exclusion table.
      Doc2 := Document (Reg, Root_Id);
      Assert
        (Doc_Contains (Doc2, Ser.Dump_Command_Name),
         "The registry-only overload emits the snapshot including the dump-like command");
   end Test_Self_Exclusion_By_Id;

   procedure Test_Add_Dump_Arg_Refuses_Unknown_Owner (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.27
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Global_C   : constant Cmd.Command := Cmd.Make_Root_Command ("ownerapp", "Owner fixture");
      Inner_C    : Cmd.Command := Cmd.Make_Command ("inner", "Dump root");
      Sibling_C  : Cmd.Command := Cmd.Make_Command ("sibling", "Outside the dump tree");
      Leaf_C     : Cmd.Command := Cmd.Make_Command ("leaf", "Below the dump root");
      Global_Id  : Cmd.Command_Id;
      Inner_Id   : Cmd.Command_Id;
      Sibling_Id : Cmd.Command_Id;
      Leaf_Id    : Cmd.Command_Id;
      Sample_Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "sample", Description => "Sample feed entry");
      Input      : Ser.Dump_Input;
      Status     : Ser.Feed_Result;

      function Refusal_Text return Aclida.UTF_8.UTF_8_String
      is (Aclida.Errors.Get_Message (Ser.Feed_Results.Get_Error (Status)));

      function Refusal_For (Id : Cmd.Command_Id_Extended) return Aclida.UTF_8.UTF_8_String
      is ("dump feed: argument owner "
          & Ada.Strings.Fixed.Trim (Natural'Image (Natural (Id)), Ada.Strings.Left)
          & " is not a command of the tree the dump walks");
   begin
      Cmd.Initialize_Root (Reg, Global_C, Global_Id);
      Cmd.Add_Subcommand (Reg, Global_Id, Inner_C, Inner_Id);
      Cmd.Add_Subcommand (Reg, Global_Id, Sibling_C, Sibling_Id);
      Cmd.Add_Subcommand (Reg, Inner_Id, Leaf_C, Leaf_Id);
      --  The dump starts at an inner command: its tree is Inner and Leaf.
      Input := Ser.Make_Dump_Input (Reg, Inner_Id);

      --  An ID past the registry is refused, and the failure names it.
      declare
         Past_End : constant Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Cmd.Command_Count (Reg) + 1);
      begin
         Ser.Add_Dump_Arg (Input, Past_End, Sample_Opt, Status);
         Assert (not Ser.Feed_Results.Is_Ok (Status), "an owner past the registry is refused");
         Assert (Refusal_Text = Refusal_For (Past_End), "the failure names the owner past the registry");
         Assert (Ser.Arg_Count (Input) = 0, "a refused owner adds nothing to the feed");
      end;

      --  A registered command outside the subtree of the dump's root is refused too.
      declare
         Outsiders : constant array (1 .. 2) of Cmd.Command_Id_Extended :=
           [Cmd.Command_Id_Extended (Sibling_Id), Cmd.Command_Id_Extended (Global_Id)];
      begin
         for Outside of Outsiders loop
            Ser.Add_Dump_Arg (Input, Outside, Sample_Opt, Status);
            Assert (not Ser.Feed_Results.Is_Ok (Status), "an owner outside the dump tree is refused");
            Assert (Refusal_Text = Refusal_For (Outside), "the failure names the owner outside the dump tree");
            Assert (Ser.Arg_Count (Input) = 0, "an owner outside the dump tree adds nothing to the feed");
         end loop;
      end;

      Ser.Add_Dump_Arg (Input, Cmd.No_Command, Sample_Opt, Status);
      Assert (Ser.Feed_Results.Is_Ok (Status), "a root-scoped entry is accepted");
      Assert (Ser.Arg_Count (Input) = 1, "the accepted entry is appended");

      Ser.Add_Dump_Arg (Input, Cmd.Command_Id_Extended (Inner_Id), Sample_Opt, Status);
      Assert (Ser.Feed_Results.Is_Ok (Status), "the dump's root owns an entry");
      Assert (Ser.Arg_Count (Input) = 2, "the feed counts the entry of the dump's root");

      Ser.Add_Dump_Arg (Input, Cmd.Command_Id_Extended (Leaf_Id), Sample_Opt, Status);
      Assert (Ser.Feed_Results.Is_Ok (Status), "a descendant of the dump's root owns an entry");
      Assert (Ser.Arg_Count (Input) = 3, "the feed counts the entry of the descendant");
   end Test_Add_Dump_Arg_Refuses_Unknown_Owner;

   procedure Test_Add_Dump_Hook_Refuses_Unknown_Owner (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.28
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Global_C   : constant Cmd.Command := Cmd.Make_Root_Command ("hookapp", "Hook owner fixture");
      Inner_C    : Cmd.Command := Cmd.Make_Command ("inner", "Dump root");
      Sibling_C  : Cmd.Command := Cmd.Make_Command ("sibling", "Outside the dump tree");
      Leaf_C     : Cmd.Command := Cmd.Make_Command ("leaf", "Below the dump root");
      Global_Id  : Cmd.Command_Id;
      Inner_Id   : Cmd.Command_Id;
      Sibling_Id : Cmd.Command_Id;
      Leaf_Id    : Cmd.Command_Id;
      Input      : Ser.Dump_Input;
      Status     : Ser.Feed_Result;
      Doc        : Ser.Dump_Document;
      Outcome    : CO.Outcome;

      function Refusal_Text return Aclida.UTF_8.UTF_8_String
      is (Aclida.Errors.Get_Message (Ser.Feed_Results.Get_Error (Status)));

      function Refusal_For (Id : Cmd.Command_Id_Extended) return Aclida.UTF_8.UTF_8_String
      is ("dump feed: hook owner "
          & Ada.Strings.Fixed.Trim (Natural'Image (Natural (Id)), Ada.Strings.Left)
          & " is not a command of the tree the dump walks");
   begin
      Cmd.Initialize_Root (Reg, Global_C, Global_Id);
      Cmd.Add_Subcommand (Reg, Global_Id, Inner_C, Inner_Id);
      Cmd.Add_Subcommand (Reg, Global_Id, Sibling_C, Sibling_Id);
      Cmd.Add_Subcommand (Reg, Inner_Id, Leaf_C, Leaf_Id);
      --  The dump starts at an inner command: its tree is Inner and Leaf.
      Input := Ser.Make_Dump_Input (Reg, Inner_Id);

      --  An ID past the registry is refused, and the failure names it.
      declare
         Past_End : constant Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Cmd.Command_Count (Reg) + 1);
      begin
         Ser.Add_Dump_Hook (Input, Aclida.CLI.Hooks.On_Pre_Handler, 1, Past_End, Status);
         Assert (not Ser.Feed_Results.Is_Ok (Status), "a hook owner past the registry is refused");
         Assert (Refusal_Text = Refusal_For (Past_End), "the failure names the hook owner past the registry");
      end;

      --  A registered command outside the subtree of the dump's root, and the
      --  registry root above it, are refused too.
      declare
         Outsiders : constant array (1 .. 2) of Cmd.Command_Id_Extended :=
           [Cmd.Command_Id_Extended (Sibling_Id), Cmd.Command_Id_Extended (Global_Id)];
      begin
         for Outside of Outsiders loop
            Ser.Add_Dump_Hook (Input, Aclida.CLI.Hooks.On_Pre_Handler, 1, Outside, Status);
            Assert (not Ser.Feed_Results.Is_Ok (Status), "a hook owner outside the dump tree is refused");
            Assert (Refusal_Text = Refusal_For (Outside), "the failure names the hook owner outside the dump tree");
         end loop;
      end;

      --  Refused hooks add nothing: the document carries no hook member.
      Ser.Serialize_To_JSON (Input, Doc, Outcome);
      Assert (CO.Is_Ok (Outcome), "the dump after refusals is Ok");
      Assert (not Doc_Contains (Doc, """x-aclida-hooks"""), "a refused hook adds nothing to the document");

      --  A global hook and owners inside the tree are accepted.
      Ser.Add_Dump_Hook (Input, Aclida.CLI.Hooks.On_Pre_Handler, 1, Cmd.No_Command, Status);
      Assert (Ser.Feed_Results.Is_Ok (Status), "a global hook is accepted");
      Ser.Add_Dump_Hook (Input, Aclida.CLI.Hooks.On_Pre_Handler, 2, Cmd.Command_Id_Extended (Inner_Id), Status);
      Assert (Ser.Feed_Results.Is_Ok (Status), "the dump's root owns a hook");
      Ser.Add_Dump_Hook (Input, Aclida.CLI.Hooks.On_Pre_Handler, 3, Cmd.Command_Id_Extended (Leaf_Id), Status);
      Assert (Ser.Feed_Results.Is_Ok (Status), "a descendant of the dump's root owns a hook");

      Ser.Serialize_To_JSON (Input, Doc, Outcome);
      Assert (CO.Is_Ok (Outcome), "the dump with accepted hooks is Ok");
      Assert (Doc_Contains (Doc, """x-aclida-hooks"""), "the accepted hooks are emitted");
   end Test_Add_Dump_Hook_Refuses_Unknown_Owner;

   procedure Test_Dump_Options_Reach_Document (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.29
      pragma Unreferenced (T);
      Reg_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Minimal_Reg;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_Id    : constant Cmd.Command_Id := Cmd.Command_Id (1);
      Sample_Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "sample", Description => "Sample feed entry");
      Options    : Ser.Dump_Options;
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
   begin
      Ser.Set_App_Version (Options, "9.9");
      Ser.Set_Epilogue (Options, "Bye now");
      Options.Captured_Args.Append
        (Ser.Dump_Arg_Entry'(Command_Id => Cmd.No_Command, Handle => Sample_Opt, Env_Bound => True, Builtin => False));

      Input := Ser.Make_Dump_Input (Reg, Root_Id, Options);
      Assert (Ser.Arg_Count (Input) = 1, "the captured handle of the options is in the request");

      Doc := Document (Input);
      Assert (Doc_Contains (Doc, """version"": ""9.9"""), "App_Version of the options reaches info.version");
      Assert (Doc_Contains (Doc, """x-aclida-epilogue"": ""Bye now"""), "Epilogue of the options reaches info");
      Assert (Doc_Contains (Doc, """name"": ""--sample"""), "the captured handle of the options is emitted");
   end Test_Dump_Options_Reach_Document;

   procedure Test_Dump_Options_Refuses_Owner_Outside_Tree (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.29
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Global_C   : constant Cmd.Command := Cmd.Make_Root_Command ("optapp", "Options owner fixture");
      Inner_C    : Cmd.Command := Cmd.Make_Command ("inner", "Dump root");
      Sibling_C  : Cmd.Command := Cmd.Make_Command ("sibling", "Outside the dump tree");
      Global_Id  : Cmd.Command_Id;
      Inner_Id   : Cmd.Command_Id;
      Sibling_Id : Cmd.Command_Id;
      Sample_Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "sample", Description => "Sample feed entry");
      Options    : Ser.Dump_Options;
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;

      --  Make_Dump_Input must fail its precondition on Request over Root, and
      --  the Assertion_Error must carry exactly the message of that precondition.
      procedure Expect_Refusal (Label : String; Request : Ser.Dump_Options; Root : Cmd.Command_Id) is
         Refused : Boolean := False;
         Exact   : Boolean := False;
      begin
         begin
            Input := Ser.Make_Dump_Input (Reg, Root, Request);
         exception
            when Occurrence : Ada.Assertions.Assertion_Error =>
               Refused := True;
               Exact :=
                 Ada.Exceptions.Exception_Message (Occurrence)
                 = "Make_Dump_Input: an owner of Options is not a command of the tree of Root_Id";
         end;
         Assert (Refused, Label & ": the precondition fails");
         Assert (Exact, Label & ": the failure carries exactly the precondition message");
      end Expect_Refusal;
   begin
      Cmd.Initialize_Root (Reg, Global_C, Global_Id);
      Cmd.Add_Subcommand (Reg, Global_Id, Inner_C, Inner_Id);
      Cmd.Add_Subcommand (Reg, Global_Id, Sibling_C, Sibling_Id);

      --  A hook owned by a sibling of the dump's root is outside the tree.
      Options.Hooks.Append
        (Ser.Hook_Feed_Entry'
           (Point      => Aclida.CLI.Hooks.On_Pre_Handler,
            Priority   => 1,
            Command_Id => Cmd.Command_Id_Extended (Sibling_Id)));
      Expect_Refusal ("a hook owner outside the dump tree is refused", Options, Inner_Id);

      --  A captured handle owned by the registry root, above the dump's root.
      Options := (others => <>);
      Options.Captured_Args.Append
        (Ser.Dump_Arg_Entry'
           (Command_Id => Cmd.Command_Id_Extended (Global_Id),
            Handle     => Sample_Opt,
            Env_Bound  => True,
            Builtin    => False));
      Expect_Refusal ("a captured owner above the dump's root is refused", Options, Inner_Id);

      --  Global hooks and owners inside the tree of the dump's root are accepted.
      Options := (others => <>);
      Options.Hooks.Append
        (Ser.Hook_Feed_Entry'(Point => Aclida.CLI.Hooks.On_Pre_Handler, Priority => 1, Command_Id => Cmd.No_Command));
      Options.Hooks.Append
        (Ser.Hook_Feed_Entry'
           (Point => Aclida.CLI.Hooks.On_Pre_Handler, Priority => 2, Command_Id => Cmd.Command_Id_Extended (Inner_Id)));
      Input := Ser.Make_Dump_Input (Reg, Inner_Id, Options);
      Doc := Document (Input);
      Assert (Doc_Contains (Doc, """x-aclida-hooks"""), "a request with owners inside the tree is accepted");
   end Test_Dump_Options_Refuses_Owner_Outside_Tree;

   procedure Test_Feed_Count_Contracts (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Dump_Input feed counters (Add_Dump_Arg / Add_Excluded_Command); no document is emitted, so neither
      --  the __dump-registry behaviour of llr_21_command_ir_json_dump.11 nor the review-verified feed API
      --  (llr_21_command_ir_json_dump.3) is test-verified here
      pragma Unreferenced (T);
      Reg_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Minimal_Reg;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_Id    : constant Cmd.Command_Id := Cmd.Command_Id (1);
      Sample_Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "sample", Description => "Sample feed entry");
      Input      : Ser.Dump_Input := Ser.Make_Dump_Input (Reg, Root_Id);
   begin
      Assert (Ser.Arg_Count (Input) = 0, "A fresh feed has no argument entries");
      Assert (Ser.Excluded_Count (Input) = 0, "A fresh feed has no exclusions");

      Aclida_Dump_Feed_Support.Add_Arg (Input, Cmd.No_Command, Sample_Opt);
      Assert (Ser.Arg_Count (Input) = 1, "Add_Dump_Arg must increment the feed count");

      Ser.Add_Excluded_Command (Input, Root_Id, "app");
      Ser.Add_Excluded_Command (Input, Root_Id, "app");
      Assert (Ser.Excluded_Count (Input) = 2, "Add_Excluded_Command must increment the exclusion count per call");
      Assert (Ser.Arg_Count (Input) = 1, "Exclusions must not disturb the feed count");
   end Test_Feed_Count_Contracts;

   ---------------------------------------------------------------------------
   --  Suite 8: JSON escaping / normalization  @relation(REQ-IRJSON-009)
   ---------------------------------------------------------------------------

   type Escaping_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Escaping_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Escaping_Test);

   --  @relation(REQ-IRJSON-009)
   procedure Test_Identity_And_Structural_Escapes (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-009)
   procedure Test_Control_Char_Escapes (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-009)
   procedure Test_Non_Ascii_Normalization (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-009)
   procedure Test_Empty_Text_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-009)
   procedure Test_Text_Ending_At_Natural_Last (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Escaping_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("To_Json_String Escaping and Normalization (REQ-IRJSON-009)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Escaping_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Identity_And_Structural_Escapes'Access,
          AUnit.Format
            ("Identity for printable ASCII; quote and backslash structural escapes")));    --  @relation(REQ-IRJSON-009)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Control_Char_Escapes'Access,
          AUnit.Format
            ("Control chars: \\n \\t \\r \\b \\f; other cp < 0x20 as \\uXXXX")));    --  @relation(REQ-IRJSON-009)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Non_Ascii_Normalization'Access,
          AUnit.Format
            ("Non-ASCII normalized to lowercase \\uXXXX (surrogate pairs too)")));    --  @relation(REQ-IRJSON-009)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Empty_Text_Unchanged'Access,
          AUnit.Format ("Empty text escapes to empty text")));    --  @relation(REQ-IRJSON-009)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Text_Ending_At_Natural_Last'Access,
          AUnit.Format ("Text ending at Natural'Last escapes without overflow")));    --  @relation(REQ-IRJSON-009)
   end Register_Tests;

   procedure Test_Identity_And_Structural_Escapes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.12
      pragma Unreferenced (T);
   begin
      Assert
        (Ser.To_Json_String ("plain ascii 123 !?/") = "plain ascii 123 !?/",
         "Printable ASCII (incl. spaces and '/') must pass through unchanged");

      --  Structural escaping so text can be embedded inside JSON quotes.
      Assert (Ser.To_Json_String ("a" & '"' & "b") = "a\""b", "Double quote must escape to backslash-quote");
      Assert (Ser.To_Json_String ("a\b") = "a\\b", "Backslash must escape to two backslashes");
   end Test_Identity_And_Structural_Escapes;

   procedure Test_Control_Char_Escapes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.12
      pragma Unreferenced (T);

      Hex_Digits : constant String := "0123456789abcdef";

      --  The escape of the control code point Cp (U+0000 .. U+001F).
      function Escape_Of (Cp : Natural) return String is
      begin
         if Cp = 16#08# then
            return "\b";
         elsif Cp = 16#09# then
            return "\t";
         elsif Cp = 16#0A# then
            return "\n";
         elsif Cp = 16#0C# then
            return "\f";
         elsif Cp = 16#0D# then
            return "\r";
         else
            return "\u00" & Hex_Digits (Cp / 16 + 1) & Hex_Digits (Cp mod 16 + 1);
         end if;
      end Escape_Of;
   begin
      --  Every control code point U+0000 .. U+001F, between two letters.
      for Cp in 16#00# .. 16#1F# loop
         declare
            Input : constant Aclida.UTF_8.UTF_8_String := "a" & Character'Val (Cp) & "b";
         begin
            Assert
              (Ser.To_Json_String (Input) = "a" & Escape_Of (Cp) & "b",
               "control code point" & Integer'Image (Cp) & " must escape to its JSON form");
         end;
      end loop;
   end Test_Control_Char_Escapes;

   procedure Test_Non_Ascii_Normalization (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.12
      pragma Unreferenced (T);
      E_Acute_Utf8 : constant Aclida.UTF_8.UTF_8_String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Del_Utf8     : constant Aclida.UTF_8.UTF_8_String := String'(1 => Character'Val (16#7F#));
      Emoji_Utf8   : constant Aclida.UTF_8.UTF_8_String :=
        Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#);
      Em_Dash_Utf8 : constant Aclida.UTF_8.UTF_8_String :=
        "a" & Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#94#) & "b";
   begin
      --  Uniform policy (D7): every non-ASCII code point becomes a lowercase
      --  \uXXXX escape; the output stays pure-ASCII UTF-8.
      Assert (Ser.To_Json_String (E_Acute_Utf8) = "\u00e9", "U+00E9 must normalize to the lowercase \u00e9 escape");
      Assert (Ser.To_Json_String (Del_Utf8) = "\u007f", "DEL (0x7F) must normalize to the \u007f escape");

      --  Astral code point: U+1F600 -> high surrogate D83D, low surrogate DE00.
      Assert
        (Ser.To_Json_String (Emoji_Utf8) = "\ud83d\ude00",
         "U+1F600 must escape as the lowercase surrogate pair \ud83d\ude00");

      --  One escape per code point, not one per UTF-8 byte (KI-013).
      Assert (Ser.To_Json_String (Em_Dash_Utf8) = "a\u2014b", "an em dash must be one \u2014 escape, not one per byte");
   end Test_Non_Ascii_Normalization;

   procedure Test_Empty_Text_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.12
      pragma Unreferenced (T);
   begin
      Assert (Ser.To_Json_String ("") = "", "Empty text must escape to empty text");
      --  Precondition bound (llr_21.12): each octet expands to at most six, U+0000 being the worst case.
      Assert
        (Ser.To_Json_String ([1 .. 3 => Character'Val (0)]) = "\u0000\u0000\u0000",
         "Three NUL octets must escape to 18 octets (six per octet)");
   end Test_Empty_Text_Unchanged;

   procedure Test_Text_Ending_At_Natural_Last (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.12
      pragma Unreferenced (T);
      Last : constant Positive := Natural'Last;

      One_Plain  : constant String (Last .. Last) := (others => 'a');
      One_Quote  : constant String (Last .. Last) := (others => '"');
      Two_Bytes  : constant String (Last - 1 .. Last) := Character'Val (16#C3#) & Character'Val (16#A9#);
      Three_Mid  : constant String (Last - 2 .. Last) :=
        Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#94#);
      Four_Bytes : constant String (Last - 3 .. Last) :=
        Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#);
   begin
      --  The last sequence ends at Natural'Last: stepping past it must not be computed.
      Assert (Ser.To_Json_String (One_Plain) = "a", "one octet at Natural'Last must escape to itself");
      Assert (Ser.To_Json_String (One_Quote) = "\""", "a quote at Natural'Last must escape to backslash-quote");
      Assert (Ser.To_Json_String (Two_Bytes) = "\u00e9", "a two-octet sequence ending at Natural'Last");
      Assert (Ser.To_Json_String (Three_Mid) = "\u2014", "a three-octet sequence ending at Natural'Last");
      Assert (Ser.To_Json_String (Four_Bytes) = "\ud83d\ude00", "a four-octet sequence ending at Natural'Last");
   end Test_Text_Ending_At_Natural_Last;

   ---------------------------------------------------------------------------
   --  Suite 9: structural validity + golden + overload equivalence
   --           @relation(REQ-IRJSON-010) @relation(REQ-IRJSON-001)
   ---------------------------------------------------------------------------

   type Validity_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Validity_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Validity_Test);

   --  @relation(REQ-IRJSON-010)
   procedure Test_Structural_Balance_Multiple_Docs (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-010)
   procedure Test_Golden_Two_Command_Fixture (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-010)
   procedure Test_Mutation_Changes_Only_Subtree (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-001)
   procedure Test_Registry_Only_Equals_Feed_Form (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Validity_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Structural Validity, Golden Pinning (REQ-IRJSON-010/-001)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Validity_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Structural_Balance_Multiple_Docs'Access,
          AUnit.Format ("Every emitted document is structurally balanced JSON")));  --  @relation(REQ-IRJSON-010)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Golden_Two_Command_Fixture'Access,
          AUnit.Format
            ("Golden: two-command registry dumps byte-identically (all backends)")));    --  @relation(REQ-IRJSON-010)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Mutation_Changes_Only_Subtree'Access,
          AUnit.Format
            ("Mutating the registry must not shift unrelated document bytes")));    --  @relation(REQ-IRJSON-010)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Registry_Only_Equals_Feed_Form'Access,
          AUnit.Format
            ("Registry-only overload equals the empty-feed Dump_Input form")));    --  @relation(REQ-IRJSON-001)
   end Register_Tests;

   procedure Test_Structural_Balance_Multiple_Docs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.13
      pragma Unreferenced (T);
      Reg_Holder     : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Two_Command_Reg;
      Reg            : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_Id        : constant Cmd.Command_Id := Cmd.Command_Id (1);
      Sample_Flag    : constant Args.Argument_Access :=
        Args.To_Argument_Access (Args.New_Flag (Long_Name => "verbose", Description => "Verbose output"));
      Minimal_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Minimal_Reg;
      Input          : Ser.Dump_Input;
   begin
      Assert_Structurally_Balanced (Document (Minimal_Holder.Ref.all, Root_Id), "Minimal dump");
      Assert_Structurally_Balanced (Document (Reg, Root_Id), "Two-command dump");
      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Aclida_Dump_Feed_Support.Add_Arg (Input, Cmd.No_Command, Sample_Flag);
      Assert_Structurally_Balanced (Document (Input), "Feed-supplemented dump");
   end Test_Structural_Balance_Multiple_Docs;

   procedure Test_Golden_Two_Command_Fixture (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.13
      pragma Unreferenced (T);
      Two_Command_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Two_Command_Reg;
      Doc                : constant Ser.Dump_Document := Document (Two_Command_Holder.Ref.all, Cmd.Command_Id (1));
   begin
      Assert
        (Ser.Value (Doc) = Golden_Document,
         "The two-command document must be byte-identical to the pinned golden fixture");
      pragma
        Compile_Time_Error
          (not (Golden_Document (Golden_Document'Last) = ASCII.LF),
           "The pinned golden fixture ends with a single trailing newline");
   end Test_Golden_Two_Command_Fixture;

   procedure Test_Mutation_Changes_Only_Subtree (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.13
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("app", "Test application");
      Serve_C    : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      Root_Id    : Cmd.Command_Id;
      Serve_Id   : Cmd.Command_Id;
      Before     : Ser.Dump_Document;
      After      : Ser.Dump_Document;
      P_Command  : Natural;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Before := Document (Ser.Make_Dump_Input (Reg, Root_Id));

      --  Mutation: one new subcommand registered after the first dump.
      Cmd.Add_Subcommand (Reg, Root_Id, Serve_C, Serve_Id);
      After := Document (Ser.Make_Dump_Input (Reg, Root_Id));

      --  Everything BEFORE the "command" member (opencli/schema/info) is
      --  untouched: no global renumbering, no shifted envelope bytes.  The
      --  shared envelope prefix is sliced with per-string bounds so the
      --  check stays correct regardless of To_Latin_1's index base.
      P_Command := Position_Of (Before, """command""");
      Assert (P_Command > 0, "The pre-mutation document must carry the command member");
      declare
         Before_Text : constant String := Ser.Value (Before);
         After_Text  : constant String := Ser.Value (After);
         Shared      : constant Natural := P_Command - Before_Text'First;
      begin
         Assert
           (Before_Text (Before_Text'First .. Before_Text'First + Shared - 1)
            = After_Text (After_Text'First .. After_Text'First + Shared - 1),
            "Mutating the registry must not shift envelope bytes (no renumbering)");
      end;
      Assert (Doc_Contains (After, """serve"""), "The mutated document must carry the newly registered subcommand");
   end Test_Mutation_Changes_Only_Subtree;

   procedure Test_Registry_Only_Equals_Feed_Form (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: equivalence of the two Serialize_To_JSON entry points on one registry; the entry-point API is
      --  review-verified (llr_21_command_ir_json_dump.1 / .3) and no determinism across runs or mutation of .13 is
      --  exercised
      pragma Unreferenced (T);
      Reg_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Minimal_Reg;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Direct     : constant Ser.Dump_Document := Document (Reg, Cmd.Command_Id (1));
      Feed       : constant Ser.Dump_Document := Document (Ser.Make_Dump_Input (Reg, Cmd.Command_Id (1)));
   begin
      Assert (Ser.Value (Direct) /= "", "The registry-only overload must return a document");
      Assert
        (Ser.Value (Direct) = Ser.Value (Feed),
         "The registry-only overload must equal Make_Dump_Input + Serialize with a zero feed");
   end Test_Registry_Only_Equals_Feed_Form;

   ---------------------------------------------------------------------------
   --  Suite 10: end-to-end __dump-registry  @relation(REQ-IRJSON-008)
   ---------------------------------------------------------------------------

   type End_To_End_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : End_To_End_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out End_To_End_Test);

   --  @relation(REQ-IRJSON-008)
   procedure Test_Run_Dump_Registry_Exits_Success (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-008)
   procedure Test_Dump_Builtin_Hidden_Out_Of_Help (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-008)
   procedure Test_Dump_Not_In_Completions (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-002)
   procedure Test_Minimal_Dump_Omits_Empty_Facets (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : End_To_End_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("End-to-End __dump-registry (REQ-IRJSON-008)");
   end Name;

   overriding
   procedure Register_Tests (T : in out End_To_End_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Run_Dump_Registry_Exits_Success'Access,
          AUnit.Format
            ("Run with argv __dump-registry dispatches the builtin and exits 0")));    --  @relation(REQ-IRJSON-008)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Dump_Builtin_Hidden_Out_Of_Help'Access,
          AUnit.Format
            ("The builtin is registered HIDDEN and stays out of help sections")));    --  @relation(REQ-IRJSON-008)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Dump_Not_In_Completions'Access,
          AUnit.Format
            ("A hidden dump-like command never reaches completion candidates")));    --  @relation(REQ-IRJSON-008)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Minimal_Dump_Omits_Empty_Facets'Access,
          AUnit.Format ("Minimal dump: envelope present, empty facets omitted")));  --  @relation(REQ-IRJSON-002)
   end Register_Tests;

   --  TDD note (Phase 6): the documented stdout contract ("<app>
   --  __dump-registry" prints exactly the JSON document) is pinned by the
   --  direct Serialize_To_JSON equality above; byte capture of Run's stdout
   --  in-process is not portable and is not asserted here (same policy as
   --  the REQ-TOPIC-004 dispatch tests).  Add_Builtin_Dump_Subcommand lives
   --  in Root_Command's PRIVATE part (mirroring __complete): the public
   --  entry point is Run itself, which performs the registration
   --  unconditionally (tech-spec step 0.1.1), so the e2e suite drives
   --  registration through Run.  RED until Phase 6 lands the body.
   procedure Test_Run_Dump_Registry_Exits_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.11
      pragma Unreferenced (T);
      R    : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "e2eapp", Description => "E2E dump app");
      Code : Root.Exit_Code := Root.Exit_Success;
   begin
      Code := Root.Run (R, Make_Argv (Ser.Dump_Command_Name));
      Assert (Code = Root.Exit_Success, "<app> __dump-registry must emit the document and exit 0");
   end Test_Run_Dump_Registry_Exits_Success;

   procedure Test_Dump_Builtin_Hidden_Out_Of_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.11
      pragma Unreferenced (T);
      R     : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "helpapp", Description => "Help exclusion app");
      Code  : Root.Exit_Code := Root.Exit_Success;
      Path  : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Doc   : Help.Help_Document;
      Text  : Text_Holders.Holder;
      Found : Cmd.Command_Id_Extended;
      Sub   : Cmd.Command;
   begin
      --  Run drives the builtin's registration (tech-spec step 0.1.1): the
      --  dispatch itself doubles as the wiring trigger for this test.
      Code := Root.Run (R, Make_Argv (Ser.Dump_Command_Name));
      Assert (Code = Root.Exit_Success, "Run must dispatch the dump builtin with exit 0");

      Found := Root.Find_Subcommand (R, Ser.Dump_Command_Name);
      if Found = Cmd.No_Command then
         Assert (False, "Run must register a hidden builtin subcommand named ""__dump-registry""");
      end if;

      --  Registered hidden, mirroring the __complete pattern (REQ-IRJSON-008).
      Sub := Root.Get_Command (R, Cmd.Command_Id (Found));
      Assert (Cmd.Is_Hidden (Sub), "The builtin dump subcommand must be registered hidden");

      --  The existing hidden-exclusion path keeps it out of help output
      --  without modification.
      Cmd.Path_Vectors.Append (Path, Root.Get_Command_Id (R));
      Builder.Build_Help_Document
        (Root_Cmd   => R,
         Command_Id => Root.Get_Command_Id (R),
         Path       => Path,
         Use_Path   => True,
         Width      => 80,
         Document   => Doc);
      Text.Replace_Element (Renderer.Render (Doc));
      Assert
        (Count_Occurrences (To_Latin_1 (Text.Element), Ser.Dump_Command_Name) = 0,
         "The hidden builtin must stay out of the rendered help sections");
   end Test_Dump_Builtin_Hidden_Out_Of_Help;

   procedure Test_Dump_Not_In_Completions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.11
      pragma Unreferenced (T);
      Registry_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Registry        : Cmd.Command_Registry renames Registry_Holder.Ref.all;
      Root_C          : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "Test application");
      Serve_C         : Cmd.Command := Cmd.Make_Command ("serve", "Serve command");
      Dump_C          : Cmd.Command := Cmd.Make_Command (Ser.Dump_Command_Name, "Internal registry dump");
      Root_Id         : Cmd.Command_Id;
      Serve_Id        : Cmd.Command_Id;
      Dump_Id         : Cmd.Command_Id;
      Words           : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("myapp", "");
      Result          : Comp.Completion_Result;
   begin
      Cmd.Set_Hidden (Dump_C);
      Cmd.Initialize_Root (Registry, Root_C, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_C, Serve_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Dump_C, Dump_Id);

      Result := Engine.Generate_Completions (Registry => Registry, Root_Id => Root_Id, Words => Words, Cursor => 2);

      Assert (Comp_Has_Item (Result, "serve"), "Visible subcommands must still be offered");
      Assert
        (not Comp_Has_Item (Result, Ser.Dump_Command_Name),
         "A hidden dump-like command must never reach the completion candidates");
   end Test_Dump_Not_In_Completions;

   procedure Test_Minimal_Dump_Omits_Empty_Facets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.4 llr_21_command_ir_json_dump.5
      pragma Unreferenced (T);
      --  Root-only registry with an empty description: every optional facet
      --  is unset, so the document is the envelope, info and the root name.
      Bare_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Bare_Reg;
      Doc         : constant Ser.Dump_Document := Document (Bare_Holder.Ref.all, Cmd.Command_Id (1));
   begin
      Assert (Doc_Contains (Doc, """info"""), "The envelope is emitted even for the smallest dump");
      Assert_Key_Value (Doc, "title", Quoted ("min"), "The info title is the root command name");
      Assert_Key_Value (Doc, "version", Quoted (""), "info.version is always emitted (ADR-0033 §2)");
      Assert (not Doc_Contains (Doc, """x-aclida-parsing-mode"""), "A normal root carries no parsing-mode member");

      Assert (not Doc_Contains (Doc, """summary"""), "Empty description must omit info.summary");
      Assert (not Doc_Contains (Doc, """aliases"""), "No aliases must omit the aliases member");
      Assert (not Doc_Contains (Doc, """hidden"""), "Not hidden must omit the hidden member");
      Assert (not Doc_Contains (Doc, """x-aclida-deprecated"""), "Not deprecated must omit the deprecated member");
      Assert (not Doc_Contains (Doc, """commands"""), "No children must omit the commands member");
      Assert (not Doc_Contains (Doc, """exitCodes"""), "No declared codes must omit exitCodes (REQ-IRJSON-004)");
      Assert (not Doc_Contains (Doc, """metadata"""), "No metadata must omit the metadata member");
      Assert (not Doc_Contains (Doc, """x-aclida-constraints"""), "No constraints must omit x-aclida-constraints");
      Assert (not Doc_Contains (Doc, """x-aclida-category"""), "No category must omit x-aclida-category");
   end Test_Minimal_Dump_Omits_Empty_Facets;

   ---------------------------------------------------------------------------
   --  Suite 11: option value surface facets  @relation(REQ-IRJSON-018)
   --  (ADR-0031; tech spec option-value-surface.md section 4.9)
   ---------------------------------------------------------------------------

   type Value_Surface_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Value_Surface_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Value_Surface_Test);

   --  @relation(REQ-IRJSON-018)
   procedure Test_Optional_Value_Holder (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-018)
   procedure Test_Delimiter_And_Word_Capture_Holder (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_No_Implicit_Value_Holder (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-009)
   procedure Test_Utf8_Record_Texts_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-018)
   procedure Test_Multi_Octet_Delimiters_Exact_Escapes (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-018)
   procedure Test_Holder_Member_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-018) @relation(FUNC-HELP-020)
   procedure Test_Option_Default_Hint_Member (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-018) @relation(FUNC-HELP-020)
   procedure Test_Environment_Entity_Default_Hint (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-018)
   procedure Test_Positional_Carries_No_Surface_Members (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-018)
   procedure Test_Holder_Real_Minimum (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Value_Surface_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Option Value Surface Facets (REQ-IRJSON-018)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Value_Surface_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Optional_Value_Holder'Access,
          AUnit.Format ("018-AC1: optional-value holder required=false + implicit value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_No_Implicit_Value_Holder'Access,
          AUnit.Format ("D16d: zero-implicit holder has no implicit-value member; empty value is emitted")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Delimiter_And_Word_Capture_Holder'Access,
          AUnit.Format ("018-AC2: delimiter, alternatives and word-capture members")));  --  @relation(REQ-IRJSON-018)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Utf8_Record_Texts_Round_Trip'Access,
          AUnit.Format ("ADR-0045: every text of the dump records round-trips through its setter and reader")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Multi_Octet_Delimiters_Exact_Escapes'Access,
          AUnit.Format ("ADR-0045: multi-octet delimiters emit their exact escaped code points")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Holder_Member_Order'Access,
          AUnit.Format ("018: member order inside the value holder")));  --  @relation(REQ-IRJSON-018)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Option_Default_Hint_Member'Access,
          AUnit.Format ("018-AC3: x-aclida-default-hint on options, never with x-aclida-default")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Environment_Entity_Default_Hint'Access,
          AUnit.Format ("018: x-aclida-default-hint on standalone environment entities")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Positional_Carries_No_Surface_Members'Access,
          AUnit.Format ("018: positional objects carry none of the value surface members")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Holder_Real_Minimum'Access,
          AUnit.Format ("018: the holder arity carries the real per-occurrence minimum")));
   end Register_Tests;

   --  Member keys (with their quotes, so a key is never a prefix match of a
   --  longer one: "x-aclida-delimiter" vs "x-aclida-delimiter-alternatives").
   KEY_IMPLICIT     : constant String := """x-aclida-implicit-value""";
   KEY_DELIMITER    : constant String := """x-aclida-delimiter""";
   KEY_ALTERNATIVES : constant String := """x-aclida-delimiter-alternatives""";
   KEY_WORD_CAPTURE : constant String := """x-aclida-word-capture""";
   KEY_DEFAULT_HINT : constant String := """x-aclida-default-hint""";
   KEY_DEFAULT      : constant String := """x-aclida-default""";

   use type Args.Nullable_Argument_Access;

   function Has (Text : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (Text, Pattern) > 0);

   function Pos (Text : String; Pattern : String) return Natural
   is (Ada.Strings.Fixed.Index (Text, Pattern));

   --  Dump (Latin-1 text, pure ASCII by D7) of a root "vsapp" carrying the
   --  given feed options, in order.
   function Dump_Of
     (A1 : Args.Argument_Access; A2 : Args.Nullable_Argument_Access := null; A3 : Args.Nullable_Argument_Access := null)
      return String
   is
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("vsapp", "Value surface fixture");
      Root_Id    : Cmd.Command_Id;
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      declare
         Input : Ser.Dump_Input := Ser.Make_Dump_Input (Reg, Root_Id);
      begin
         Aclida_Dump_Feed_Support.Add_Arg (Input, Root_Id, A1);
         if A2 /= null then
            Aclida_Dump_Feed_Support.Add_Arg (Input, Root_Id, A2);
         end if;
         if A3 /= null then
            Aclida_Dump_Feed_Support.Add_Arg (Input, Root_Id, A3);
         end if;
         return Ser.Value (Document (Input));
      end;
   end Dump_Of;

   --  The option object of Option_Name ("--color"): from its "name" member
   --  to the next option object's "name" member (or the end of the text).
   --  The holder's own "name" is a META ("COLOR"), never a "--" spelling.
   function Option_Object (Text : String; Option_Name : String) return String is
      Start : constant Natural := Pos (Text, """name"": " & Quoted (Option_Name));
      Next  : Natural;
   begin
      if Start = 0 then
         return "";
      end if;
      Next := Ada.Strings.Fixed.Index (Text (Start + 1 .. Text'Last), """name"": ""-");
      return Text (Start .. (if Next = 0 then Text'Last else Next - 1));
   end Option_Object;

   --  A flat object (no nested object) starting at its "name" member Name:
   --  up to the first closing brace.
   function Flat_Object (Text : String; Entry_Name : String) return String is
      Start : constant Natural := Pos (Text, """name"": " & Quoted (Entry_Name));
      Close : Natural;
   begin
      if Start = 0 then
         return "";
      end if;
      Close := Ada.Strings.Fixed.Index (Text (Start .. Text'Last), "}");
      return Text (Start .. (if Close = 0 then Text'Last else Close));
   end Flat_Object;

   --  The content of the JSON array bound to Key in Text (between its '['
   --  and the first following ']'); "" when the key is absent.
   function Array_Of (Text : String; Key : String) return String is
      K     : constant Natural := Pos (Text, Key);
      Open  : Natural;
      Close : Natural;
   begin
      if K = 0 then
         return "";
      end if;
      Open := Ada.Strings.Fixed.Index (Text (K .. Text'Last), "[");
      if Open = 0 then
         return "";
      end if;
      Close := Ada.Strings.Fixed.Index (Text (Open .. Text'Last), "]");
      return Text (Open .. (if Close = 0 then Text'Last else Close));
   end Array_Of;

   --  REQ-IRJSON-018 AC1: the optional-value holder carries the OpenCLI
   --  "required": false and x-aclida-implicit-value (display string of the
   --  implicit value(s), canonical-delimiter join for several); a
   --  value-requiring option keeps "required": true and no implicit value.
   --  Its arity stays the per-occurrence arity (minimum >= 1).
   procedure Test_Optional_Value_Holder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.21
      pragma Unreferenced (T);
      Implicits : String_Args.Value_Vector := String_Args.Value_Vectors.Empty_Vector;
   begin
      String_Args.Value_Vectors.Append (Implicits, "a");
      String_Args.Value_Vectors.Append (Implicits, "b");
      declare
         Color : constant Args.Argument_Access :=
           String_Args.Create_Optional_Value_Option
             (Long_Name => "color", Description => "Colorize", Implicit_Value => "always");
         Name  : constant Args.Argument_Access :=
           String_Args.Create_Option (Long_Name => "name", Description => "A name");
         Tags  : constant Args.Argument_Access :=
           String_Args.Create_Optional_Value_Option
             (Long_Name       => "tags",
              Description     => "Tags",
              Arity_In        => Aclida.CLI.Arity.One_Plus,
              Delimiters      => ",",
              Implicit_Values => Implicits);
         Text  : constant String := Dump_Of (Color, Name, Tags);
         Col_O : constant String := Option_Object (Text, "--color");
         Nam_O : constant String := Option_Object (Text, "--name");
         Tag_O : constant String := Option_Object (Text, "--tags");
      begin
         Assert
           (Col_O /= "" and then Nam_O /= "" and then Tag_O /= "", "018-AC1: the three option objects are emitted");
         Assert (Has (Col_O, """required"": false"), "018-AC1: the --color holder carries ""required"": false");
         Assert (not Has (Col_O, """required"": true"), "018-AC1: the --color holder is not required: " & Col_O);
         Assert
           (Has (Col_O, KEY_IMPLICIT & ": ""always"""),
            "018-AC1: the --color holder carries ""x-aclida-implicit-value"": ""always"": " & Col_O);
         Assert (Has (Col_O, """minimum"": 1"), "018-AC1: the holder arity stays per occurrence (minimum 1): " & Col_O);
         Assert (Has (Nam_O, """required"": true"), "018-AC1: a value-requiring holder keeps ""required"": true");
         Assert (not Has (Nam_O, KEY_IMPLICIT), "018-AC1: a value-requiring holder has no implicit-value member");
         Assert
           (Has (Tag_O, KEY_IMPLICIT & ": ""a,b"""),
            "018-AC1: several implicit values are joined with the canonical delimiter (""a,b""): " & Tag_O);
      end;
   end Test_Optional_Value_Holder;

   --  ADR-0043 D16d: an optional-value option with no implicit value is not required and
   --  keeps its arity, with no x-aclida-implicit-value member; a declared implicit value
   --  that is the empty text is emitted as "".
   procedure Test_No_Implicit_Value_Holder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.21
      pragma Unreferenced (T);
      Empties : String_Args.Value_Vector := String_Args.Value_Vectors.Empty_Vector;
   begin
      String_Args.Value_Vectors.Append (Empties, "");
      declare
         Bare_Opt  : constant Args.Argument_Access :=
           String_Args.Create_Optional_Value_Option
             (Long_Name => "bare", Description => "Bare", Implicit_Values => String_Args.No_Implicit_Values);
         Empty_Opt : constant Args.Argument_Access :=
           String_Args.Create_Optional_Value_Option
             (Long_Name => "empty", Description => "Empty", Implicit_Values => Empties);
         Text      : constant String := Dump_Of (Bare_Opt, Empty_Opt);
         Bare_O    : constant String := Option_Object (Text, "--bare");
         Empty_O   : constant String := Option_Object (Text, "--empty");
      begin
         Assert (Bare_O /= "" and then Empty_O /= "", "D16d: both option objects are emitted");
         Assert (Has (Bare_O, """required"": false"), "D16d: a zero-implicit holder is not required: " & Bare_O);
         Assert (not Has (Bare_O, KEY_IMPLICIT), "D16d: no implicit-value member without an implicit value");
         Assert (Has (Bare_O, """minimum"": 1"), "D16d: the arity minimum stays 1: " & Bare_O);
         Assert
           (Has (Empty_O, KEY_IMPLICIT & ": """""),
            "D16d: an empty declared implicit value is emitted as """": " & Empty_O);
      end;
   end Test_No_Implicit_Value_Holder;

   --  REQ-IRJSON-018 AC2: x-aclida-delimiter (canonical, first character),
   --  x-aclida-delimiter-alternatives (others, declaration order, only when
   --  more than one), x-aclida-word-capture "variadic" (only Variadic).
   procedure Test_Delimiter_And_Word_Capture_Holder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.21
      pragma Unreferenced (T);
      Tag    : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name    => "tag",
           Description  => "Tags",
           Arity_In     => Aclida.CLI.Arity.One_Plus,
           Delimiters   => ",;:",
           Word_Capture => Args.Variadic);
      Single : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "single", Description => "Single", Arity_In => Aclida.CLI.Arity.One_Plus, Delimiters => ",");
      Plain  : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "plain", Description => "Plain", Arity_In => Aclida.CLI.Arity.One_Plus);
      Text   : constant String := Dump_Of (Tag, Single, Plain);
      Tag_O  : constant String := Option_Object (Text, "--tag");
      Sgl_O  : constant String := Option_Object (Text, "--single");
      Pln_O  : constant String := Option_Object (Text, "--plain");
      Alts   : constant String := Array_Of (Tag_O, KEY_ALTERNATIVES);
   begin
      Assert (Has (Tag_O, KEY_DELIMITER & ": "","""), "018-AC2: --tag holder carries ""x-aclida-delimiter"": "",""");
      Assert (Alts /= "", "018-AC2: --tag holder carries x-aclida-delimiter-alternatives: " & Tag_O);
      Assert
        (Has (Alts, """;""") and then Has (Alts, """:""") and then Pos (Alts, """;""") < Pos (Alts, """:"""),
         "018-AC2: the alternatives are ["";"", "":""] in declaration order: " & Alts);
      Assert (not Has (Alts, ""","""), "018-AC2: the canonical delimiter is not repeated in the alternatives");
      Assert
        (Has (Tag_O, KEY_WORD_CAPTURE & ": ""variadic"""),
         "018-AC2: a Variadic delimited holder carries ""x-aclida-word-capture"": ""variadic""");

      Assert (Has (Sgl_O, KEY_DELIMITER & ": "","""), "018-AC2: --single holder carries ""x-aclida-delimiter"": "",""");
      Assert (not Has (Sgl_O, KEY_ALTERNATIVES), "018-AC2: one delimiter -> no alternatives member: " & Sgl_O);
      Assert (not Has (Sgl_O, KEY_WORD_CAPTURE), "018-AC2: One_Word -> no word-capture member: " & Sgl_O);

      Assert
        (not Has (Pln_O, KEY_DELIMITER)
         and then not Has (Pln_O, KEY_ALTERNATIVES)
         and then not Has (Pln_O, KEY_WORD_CAPTURE),
         "018-AC2: no declared delimiter -> no delimiter or word-capture member: " & Pln_O);
      Assert (not Has (Text, KEY_IMPLICIT), "018: no optional-value option -> no implicit-value member");
   end Test_Delimiter_And_Word_Capture_Holder;

   --  One JSON \uXXXX escape (the backslash taken from its code point, so the
   --  source keeps no escape of its own).
   function Esc (Unit : String) return String
   is (Character'Val (16#5C#) & 'u' & Unit);

   --  Non-ASCII literals spelled from their octets, so the source stays ASCII:
   --  U+00E9, U+20AC and U+1D11E (a four-octet sequence).
   Acute_Text : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
   Euro_Text  : constant String := Character'Val (16#E2#) & Character'Val (16#82#) & Character'Val (16#AC#);
   Clef_Text  : constant String :=
     Character'Val (16#F0#) & Character'Val (16#9D#) & Character'Val (16#84#) & Character'Val (16#9E#);

   --  Every text of the dump records is written through its setter and read
   --  back through its reader, unchanged, for a non-ASCII value (ADR-0045).
   procedure Test_Utf8_Record_Texts_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.9
      pragma Unreferenced (T);
      Text    : constant String := Acute_Text & Euro_Text & Clef_Text;
      Options : Ser.Dump_Options;
      Env     : Ser.Environment_Entry;
      Fact    : Ser.Doc_Fact_Entry :=
        (Command_Id => Cmd.Command_Id (1), Kind => Ser.Fact_File, Texts => <>, Section => 0);
      Docs    : Ser.Info_Doc_Facts;
   begin
      Ser.Set_App_Version (Options, Text);
      Ser.Set_Env_Prefix (Options, Text);
      Ser.Set_Help_Long_Name (Options, Text);
      Ser.Set_Epilogue (Options, Text);
      Assert
        (Ser.App_Version (Options) = Text
         and then Ser.Env_Prefix (Options) = Text
         and then Ser.Help_Long_Name (Options) = Text
         and then Ser.Epilogue (Options) = Text,
         "Dump_Options texts round-trip");

      Ser.Set_Name (Env, Text);
      Ser.Set_Description (Env, Text);
      Ser.Set_Default (Env, Text);
      Ser.Set_Allowed (Env, Text);
      Ser.Set_Default_Hint (Env, Text);
      Assert
        (Ser.Name (Env) = Text
         and then Ser.Description (Env) = Text
         and then Ser.Default (Env) = Text
         and then Ser.Allowed (Env) = Text
         and then Ser.Default_Hint (Env) = Text,
         "Environment_Entry texts round-trip");

      Ser.Set_Text (Fact, Text);
      Ser.Set_Detail (Fact, Text);
      Assert (Ser.Text (Fact) = Text and then Ser.Detail (Fact) = Text, "Doc_Fact_Entry texts round-trip");

      Ser.Set_License_Name (Docs, Text);
      Ser.Set_License_Identifier (Docs, Text);
      Ser.Set_License_Url (Docs, Text);
      Ser.Set_Contact_Name (Docs, Text);
      Ser.Set_Contact_Url (Docs, Text);
      Ser.Set_Contact_Email (Docs, Text);
      Ser.Set_Man_Title (Docs, Text);
      Ser.Set_Man_Source (Docs, Text);
      Ser.Set_Man_Manual (Docs, Text);
      Assert
        (Ser.License_Name (Docs) = Text
         and then Ser.License_Identifier (Docs) = Text
         and then Ser.License_Url (Docs) = Text
         and then Ser.Contact_Name (Docs) = Text
         and then Ser.Contact_Url (Docs) = Text
         and then Ser.Contact_Email (Docs) = Text
         and then Ser.Man_Title (Docs) = Text
         and then Ser.Man_Source (Docs) = Text
         and then Ser.Man_Manual (Docs) = Text,
         "Info_Doc_Facts texts round-trip");
   end Test_Utf8_Record_Texts_Round_Trip;

   --  The first code point of a multi-octet delimiter is the canonical one, the
   --  others are its alternatives in order; each is one escaped code point, and
   --  a code point above U+FFFF is its surrogate pair (D7, REQ-IRJSON-009).
   procedure Test_Multi_Octet_Delimiters_Exact_Escapes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.21
      pragma Unreferenced (T);
      Tag   : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name   => "tag",
           Description => "Tags",
           Arity_In    => Aclida.CLI.Arity.One_Plus,
           Delimiters  => Args.Delimiters (Acute_Text & Euro_Text & Clef_Text));
      Text  : constant String := Dump_Of (Tag);
      Tag_O : constant String := Option_Object (Text, "--tag");
      Alts  : constant String := Array_Of (Tag_O, KEY_ALTERNATIVES);
   begin
      Assert
        (Has (Tag_O, KEY_DELIMITER & ": """ & Esc ("00e9") & """"),
         "the first code point is the canonical delimiter, escaped: " & Tag_O);
      Assert
        (Has (Alts, """" & Esc ("20ac") & """")
         and then Has (Alts, """" & Esc ("d834") & Esc ("dd1e") & """")
         and then Pos (Alts, """" & Esc ("20ac") & """") < Pos (Alts, """" & Esc ("d834") & Esc ("dd1e") & """"),
         "the alternatives follow in order, the astral one as a surrogate pair: " & Alts);
      Assert
        (not Has (Alts, """" & Esc ("00e9") & """"), "the canonical delimiter is not repeated in the alternatives");
   end Test_Multi_Octet_Delimiters_Exact_Escapes;

   --  Tech spec section 4.9: name, required, arity, x-aclida-delimiter,
   --  x-aclida-delimiter-alternatives, x-aclida-word-capture,
   --  x-aclida-implicit-value.
   procedure Test_Holder_Member_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.21
      pragma Unreferenced (T);
      Vtag  : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name    => "vtag",
           Description  => "Tags",
           Arity_In     => Aclida.CLI.Arity.One_Plus,
           Delimiters   => ",;",
           Word_Capture => Args.Variadic);
      Opt   : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name      => "otag",
           Description    => "Optional tags",
           Arity_In       => Aclida.CLI.Arity.One_Plus,
           Delimiters     => ",;",
           Implicit_Value => "all");
      Text  : constant String := Dump_Of (Vtag, Opt);
      Vtg_O : constant String := Option_Object (Text, "--vtag");
      Otg_O : constant String := Option_Object (Text, "--otag");
   begin
      Assert
        (Pos (Vtg_O, """name"": ""VTAG""") > 0
         and then Pos (Vtg_O, """name"": ""VTAG""") < Pos (Vtg_O, """required""")
         and then Pos (Vtg_O, """required""") < Pos (Vtg_O, """arity""")
         and then Pos (Vtg_O, """arity""") < Pos (Vtg_O, KEY_DELIMITER)
         and then Pos (Vtg_O, KEY_DELIMITER) < Pos (Vtg_O, KEY_ALTERNATIVES)
         and then Pos (Vtg_O, KEY_ALTERNATIVES) < Pos (Vtg_O, KEY_WORD_CAPTURE),
         "018: holder order name, required, arity, delimiter, alternatives, word-capture: " & Vtg_O);
      Assert
        (Pos (Otg_O, """arity""") > 0
         and then Pos (Otg_O, """arity""") < Pos (Otg_O, KEY_DELIMITER)
         and then Pos (Otg_O, KEY_DELIMITER) < Pos (Otg_O, KEY_ALTERNATIVES)
         and then Pos (Otg_O, KEY_ALTERNATIVES) < Pos (Otg_O, KEY_IMPLICIT),
         "018: holder order arity, delimiter, alternatives, implicit-value: " & Otg_O);
   end Test_Holder_Member_Order;

   --  REQ-IRJSON-018 AC3 / FUNC-HELP-020 AC5: the hint is emitted verbatim
   --  (after the env member, at the default's place), only when non-empty,
   --  and never together with x-aclida-default.
   procedure Test_Option_Default_Hint_Member (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.21
      pragma Unreferenced (T);
      Source : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name       => "source",
           Description     => "Source field",
           Env_Name        => "VS_SOURCE",
           Env_Is_Explicit => True,
           Default_Hint    => "<title> <version>");
      Manual : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "manual", Description => "Manual field", Default_Hint => "<title>");
      Plain  : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "plain", Description => "Plain field", Default_Hint => "");
      Text   : constant String := Dump_Of (Source, Manual, Plain);
      Src_O  : constant String := Option_Object (Text, "--source");
      Man_O  : constant String := Option_Object (Text, "--manual");
      Pln_O  : constant String := Option_Object (Text, "--plain");
   begin
      Assert
        (Has (Src_O, KEY_DEFAULT_HINT & ": ""<title> <version>"""),
         "020-AC5: --source carries ""x-aclida-default-hint"": ""<title> <version>"": " & Src_O);
      Assert (not Has (Src_O, KEY_DEFAULT & ":"), "020-AC5: --source carries no x-aclida-default: " & Src_O);
      Assert
        (Pos (Src_O, """x-aclida-env""") > 0 and then Pos (Src_O, """x-aclida-env""") < Pos (Src_O, KEY_DEFAULT_HINT),
         "018: the hint sits where x-aclida-default would (after x-aclida-env): " & Src_O);
      Assert
        (Has (Man_O, KEY_DEFAULT_HINT & ": ""<title>"""),
         "018-AC3: --manual carries ""x-aclida-default-hint"": ""<title>"": " & Man_O);
      Assert (not Has (Man_O, KEY_DEFAULT & ":"), "018-AC3: --manual carries no x-aclida-default: " & Man_O);
      Assert
        (not Has (Pln_O, KEY_DEFAULT_HINT) and then not Has (Pln_O, KEY_DEFAULT & ":"),
         "018-AC3: an empty hint emits neither member: " & Pln_O);
   end Test_Option_Default_Hint_Member;

   --  REQ-IRJSON-018 (DEFAULT HINT, standalone environment entities):
   --  Environment_Entry.Default_Hint is emitted as x-aclida-default-hint
   --  after x-aclida-default's place; an entry with a default and no hint
   --  carries no hint member.
   procedure Test_Environment_Entity_Default_Hint (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.16 llr_21_command_ir_json_dump.21
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("vsenv", "Environment fixture");
      Root_Id    : Cmd.Command_Id;
      Input      : Ser.Dump_Input;
      Envs       : constant Ser.Environment_Array (1 .. 2) :=
        [Env_Of ("VS_HOME", "Home directory", "", "", "the user home"), Env_Of ("VS_MODE", "Mode", "fast", "", "")];
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Ser.Set_Environment_Entities (Input, Envs);
      declare
         Text   : constant String := Ser.Value (Document (Input));
         Home_O : constant String := Flat_Object (Text, "VS_HOME");
         Mode_O : constant String := Flat_Object (Text, "VS_MODE");
      begin
         Assert (Home_O /= "" and then Mode_O /= "", "018: both environment entities are emitted: " & Text);
         Assert
           (Has (Home_O, """defaultHint"": ""the user home"""),
            "018: VS_HOME carries ""defaultHint"": ""the user home"" (camelCase inside the x-aclida-* value): "
            & Home_O);
         Assert (not Has (Home_O, """default"":"), "018: VS_HOME carries no default: " & Home_O);
         Assert
           (Pos (Home_O, """description""") < Pos (Home_O, """defaultHint"""),
            "018: the hint follows the description (x-aclida-default's place): " & Home_O);
         Assert (Has (Mode_O, """default"": ""fast"""), "018: VS_MODE keeps its default: " & Mode_O);
         Assert (not Has (Mode_O, """defaultHint"""), "018: an entry without hint carries no hint member: " & Mode_O);
      end;
   end Test_Environment_Entity_Default_Hint;

   --  REQ-IRJSON-018: positional argument objects carry none of the option
   --  value surface members (implicit value, delimiters, word capture);
   --  since ADR-0033 §6 they carry the value facets of an option, the
   --  default hint included.
   procedure Test_Positional_Carries_No_Surface_Members (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.21
      pragma Unreferenced (T);
      Input_Pos : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name => "input", Description => "Input file", Arity_In => Aclida.CLI.Arity.Optional);
   begin
      Args.Set_Default_Hint (Input_Pos.all, "stdin");
      declare
         Text : constant String := Dump_Of (Input_Pos);
      begin
         Assert (Has (Text, """input"""), "018: the positional object is emitted: " & Text);
         Assert
           (not Has (Text, KEY_IMPLICIT)
            and then not Has (Text, KEY_DELIMITER)
            and then not Has (Text, KEY_ALTERNATIVES)
            and then not Has (Text, KEY_WORD_CAPTURE),
            "018: a positional object carries no option value surface member: " & Text);
         Assert
           (Has (Text, KEY_DEFAULT_HINT & ": ""stdin"""),
            "ADR-0033 §6: a positional carries its x-aclida-default-hint: " & Text);
      end;
   end Test_Positional_Carries_No_Surface_Members;

   --  REQ-IRJSON-018 / tech spec section 4.9: the option holder's minimum
   --  is the real per-occurrence minimum (previously hard-coded to 1).
   procedure Test_Holder_Real_Minimum (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.22
      pragma Unreferenced (T);
      Pair      : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "pair", Description => "A pair", Arity_In => Aclida.CLI.Arity.Exactly (2));
      Range_Opt : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => "span", Description => "A span", Arity_In => Aclida.CLI.Arity.In_Range (2, 4));
      Text      : constant String := Dump_Of (Pair, Range_Opt);
      Par_O     : constant String := Option_Object (Text, "--pair");
      Spn_O     : constant String := Option_Object (Text, "--span");
   begin
      Assert
        (Has (Par_O, """minimum"": 2") and then Has (Par_O, """maximum"": 2"),
         "018: Exactly (2) -> holder minimum 2, maximum 2: " & Par_O);
      Assert
        (Has (Spn_O, """minimum"": 2") and then Has (Spn_O, """maximum"": 4"),
         "018: In_Range (2, 4) -> holder minimum 2, maximum 4: " & Spn_O);
   end Test_Holder_Real_Minimum;

   ---------------------------------------------------------------------------
   --  Suite 12: dump facts match the runtime and the help (audit fixes)
   --  @relation(REQ-IRJSON-003) @relation(REQ-IRJSON-004)
   --  @relation(REQ-IRJSON-005) @relation(REQ-IRJSON-006)
   --  @relation(REQ-IRJSON-012) @relation(REQ-IRJSON-013)
   --  @relation(REQ-IRJSON-015)
   ---------------------------------------------------------------------------

   type Dump_Fidelity_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Dump_Fidelity_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Dump_Fidelity_Test);

   --  @relation(REQ-IRJSON-003)
   procedure Test_Positional_Declared_Maximum (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-003)
   procedure Test_Positional_Never_An_Option (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-015) @relation(REQ-IRJSON-017)
   procedure Test_Builtin_Version_Flag (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-012)
   procedure Test_Allowed_With_Details (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-006)
   procedure Test_Positional_Env_In_Rollup (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-004)
   procedure Test_Negative_Exit_Code (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-015)
   procedure Test_Hidden_Flag_Default (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-013)
   procedure Test_Environments_On_Root_Only (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-005)
   procedure Test_Command_Own_Category (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Dump_Fidelity_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Dump facts match the runtime and the help");
   end Name;

   overriding
   procedure Register_Tests (T : in out Dump_Fidelity_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Positional_Declared_Maximum'Access,
          AUnit.Format ("A bounded positional keeps its declared maximum; unbounded omits it")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Positional_Never_An_Option'Access,
          AUnit.Format ("A positional registered through Add_Option is never dumped as an option")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builtin_Version_Flag'Access,
          AUnit.Format ("The built-in --version flag is dumped on the root, like --help")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Allowed_With_Details'Access,
          AUnit.Format ("x-aclida-allowed stays; per-value details live in x-aclida-type.values")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Positional_Env_In_Rollup'Access,
          AUnit.Format ("a positional env binding is on the positional (no roll-up)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Negative_Exit_Code'Access, AUnit.Format ("A negative exit code is emitted as a negative number")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hidden_Flag_Default'Access,
          AUnit.Format ("A flag declared Hide_Default_Value carries no x-aclida-default")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Environments_On_Root_Only'Access,
          AUnit.Format ("x-aclida-environments is emitted on the root node only")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Command_Own_Category'Access, AUnit.Format ("A categorized command carries its own x-aclida-category")));
   end Register_Tests;

   --  An enumeration local to this suite: value descriptions are global to
   --  the instance, so no other suite can disturb them.
   type Dump_Shade is (Light, Dark);
   package Shade_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Dump_Shade);

   --  The arity object of the positional Positional_Name: from its "name"
   --  member up to the closing brace of its "arity" object.
   function Positional_Arity (Text : String; Positional_Name : String) return String is
      Start : constant Natural := Pos (Text, """name"": " & Quoted (Positional_Name));
      Close : Natural;
   begin
      if Start = 0 then
         return "";
      end if;
      Close := Ada.Strings.Fixed.Index (Text (Start .. Text'Last), "}");
      return Text (Start .. (if Close = 0 then Text'Last else Close));
   end Positional_Arity;

   procedure Test_Positional_Declared_Maximum (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.22
      pragma Unreferenced (T);
      Few  : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name => "few", Description => "Up to three", Arity_In => Aclida.CLI.Arity.In_Range (1, 3));
      Many : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name => "many", Description => "Any number", Arity_In => Aclida.CLI.Arity.One_Plus);
      Text : constant String := Dump_Of (Few, Many);
   begin
      Assert
        (Has (Positional_Arity (Text, "few"), """maximum"": 3"),
         "In_Range (1, 3) positional -> maximum 3: " & Positional_Arity (Text, "few"));
      Assert
        (Has (Positional_Arity (Text, "many"), """minimum"": 1")
         and then not Has (Positional_Arity (Text, "many"), """maximum"""),
         "unbounded positional -> no maximum (ADR-0033 §8): " & Positional_Arity (Text, "many"));
   end Test_Positional_Declared_Maximum;

   --  A root "posapp" with a sub-command "conv" whose positionals are
   --  registered through Add_Option (the example idiom), dumped by Run.
   function Run_Dump (App : Root.Root_Command_Access) return String is
      R : constant Aclida_Integration_Support.Captured_Run :=
        Aclida_Integration_Support.Run_Captured (App, Ser.Dump_Command_Name);
   begin
      Assert (R.Code = Root.Exit_Success, "__dump-registry exits 0: " & R.Stderr);
      return R.Stdout;
   end Run_Dump;

   procedure Test_Positional_Never_An_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.5
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Root.New_Root_Command ("posapp", "Positional fixture");
      Conv     : Cmd.Command := Cmd.Make_Command ("conv", "Convert");
      Conv_Id  : Cmd.Command_Id;
      Input_Pt : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "input", Description => "Input file");
      Output_O : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "level", Description => "A real option");
   begin
      Root.Add_Subcommand (App, Conv, Conv_Id);
      Root.Add_Option (App, Conv_Id, Input_Pt);
      Root.Add_Option (App, Conv_Id, Output_O);
      declare
         Text : constant String := Run_Dump (App);
      begin
         Assert (not Has (Text, """name"": ""--input"""), "the positional is not dumped as an option: " & Text);
         Assert (Has (Text, """name"": ""--level"""), "the real option is still dumped: " & Text);
         Assert (Has (Text, """name"": ""input"""), "the positional is dumped in arguments[]: " & Text);
      end;
   end Test_Positional_Never_An_Option;

   procedure Test_Builtin_Version_Flag (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.8 llr_21_command_ir_json_dump.18 llr_21_command_ir_json_dump.20
      --@covers llr_21_command_ir_json_dump.23
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("verapp", "Version fixture");
   begin
      Root.Set_Version (App, "1.2.3");
      Root.Set_Env_Prefix (App, "VER");
      declare
         Text    : constant String := Run_Dump (App);
         Help_O  : constant String := Option_Object (Text, "--help");
         --  The flag object: up to the next "name" member (the root's last
         --  option; --help is no longer repeated on the sub-commands).
         Vers_At : constant Natural := Pos (Text, """name"": ""--version""");
         Vers_Nx : constant Natural :=
           (if Vers_At = 0 then 0 else Ada.Strings.Fixed.Index (Text (Vers_At + 1 .. Text'Last), """name"""));
         Vers_O  : constant String :=
           (if Vers_At = 0 then "" else Text (Vers_At .. (if Vers_Nx = 0 then Text'Last else Vers_Nx - 1)));
         Options : constant String := Array_Of (Text, """options""");
      begin
         Assert (Help_O /= "" and then Vers_O /= "", "--help and --version are both dumped: " & Text);
         Assert (Pos (Text, """--help""") < Pos (Text, """--version"""), "--version follows --help, as in the help");
         Assert (Has (Vers_O, """-V"""), "--version carries its -V alias: " & Vers_O);
         Assert (Has (Vers_O, """x-aclida-no-negation"": true"), "--version has no --no- form: " & Vers_O);
         Assert (not Has (Vers_O, """recursive"""), "--version is root only (no recursive): " & Vers_O);
         Assert (Has (Vers_O, """x-aclida-builtin"": true"), "--version is built-in: " & Vers_O);
         Assert
           (Has (Help_O, """x-aclida-builtin"": true") and then Has (Help_O, """recursive"": true"),
            "--help is built-in and recursive: " & Help_O);
         Assert
           (Count_Occurrences (Text, """--help""") = 1,
            "--help is emitted once, on the root (ADR-0033 §10.12): " & Text);
         Assert (not Has (Vers_O, KEY_DEFAULT & ":"), "--version hides its default like the help: " & Vers_O);
         Assert
           (not Has (Vers_O, """x-aclida-env""") and then not Has (Text, """VER_VERSION"""),
            "--version is never read from the environment (no derived env name): " & Vers_O);
         Assert (Count_Occurrences (Text, """--version""") = 1, "--version is on the root only");
         Assert (Options /= "", "the root carries options[]");
      end;
   end Test_Builtin_Version_Flag;

   procedure Test_Allowed_With_Details (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.22
      pragma Unreferenced (T);
      Shade : constant Args.Argument_Access := Shade_Enums.Create_Option (Long_Name => "shade", Description => "Shade");
   begin
      Shade_Enums.Set_Value_Description (Dark, "Dark mode");
      declare
         Text    : constant String := Dump_Of (Shade);
         Shade_O : constant String := Option_Object (Text, "--shade");
      begin
         Shade_Enums.Reset_Descriptions;
         Assert (Has (Shade_O, """x-aclida-allowed"": "), "x-aclida-allowed is kept: " & Shade_O);
         Assert (not Has (Shade_O, """x-aclida-allowed-details"""), "x-aclida-allowed-details is retired: " & Shade_O);
         Assert
           (Has (Shade_O, """value"": ""dark""") and then Has (Shade_O, """description"": ""Dark mode"""),
            "the per-value description lives in x-aclida-type.values: " & Shade_O);
         Assert
           (Has (Shade_O, """acceptedValues"": [") and then Has (Shade_O, """kind"": ""enumeration"""),
            "the holder carries acceptedValues and the enumeration type: " & Shade_O);
      end;
   end Test_Allowed_With_Details;

   procedure Test_Positional_Env_In_Rollup (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.8
      pragma Unreferenced (T);
      Target : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name => "target", Description => "Target", Env_Name => "FID_TARGET", Env_Is_Explicit => True);
      Text   : constant String := Dump_Of (Target);
   begin
      Assert (Has (Text, """x-aclida-env"": ""FID_TARGET"""), "the positional carries its env binding: " & Text);
      Assert (not Has (Text, """x-aclida-envNames"""), "no derived roll-up (ADR-0033 §3): " & Text);
   end Test_Positional_Env_In_Rollup;

   procedure Test_Negative_Exit_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.6
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : Cmd.Command := Cmd.Make_Root_Command ("negapp", "Negative exit code fixture");
      Root_Id    : Cmd.Command_Id;
   begin
      Cmd.Add_Exit_Code (Root_C, -1, "Aborted");
      Cmd.Add_Exit_Code (Root_C, -2_147_483_647, "Lowest");
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      declare
         Text : constant String := Ser.Value (Document (Reg, Root_Id));
      begin
         Assert (Has (Text, """code"": -1,"), "a negative code is emitted with its sign: " & Text);
         Assert (Has (Text, """code"": -2147483647,"), "the magnitude is exact: " & Text);
      end;
   end Test_Negative_Exit_Code;

   procedure Test_Hidden_Flag_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.18
      pragma Unreferenced (T);
      Quiet : constant Args.Argument_Access :=
        Args.Argument_Access (Args.New_Flag (Long_Name => "quiet", Description => "Quiet", Hide_Default_Value => True));
      Loud  : constant Args.Argument_Access :=
        Args.Argument_Access (Args.New_Flag (Long_Name => "loud", Description => "Loud"));
      Text  : constant String := Dump_Of (Quiet, Loud);
   begin
      Assert
        (not Has (Option_Object (Text, "--quiet"), KEY_DEFAULT & ":"),
         "a hidden flag default is not dumped: " & Option_Object (Text, "--quiet"));
      Assert
        (Has (Option_Object (Text, "--loud"), KEY_DEFAULT & ": ""false"""),
         "a visible flag default stays: " & Option_Object (Text, "--loud"));
   end Test_Hidden_Flag_Default;

   procedure Test_Environments_On_Root_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.16
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("envapp", "Environment fixture");
      Sub_C      : Cmd.Command := Cmd.Make_Command ("sub", "A sub-command");
      Root_Id    : Cmd.Command_Id;
      Sub_Id     : Cmd.Command_Id;
      Input      : Ser.Dump_Input;
      Envs       : constant Ser.Environment_Array (1 .. 1) := [Env_Of ("FID_HOME", "Home", "", "", "")];
   begin
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Sub_C, Sub_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Ser.Set_Environment_Entities (Input, Envs);
      declare
         Doc : constant Ser.Dump_Document := Document (Input);
      begin
         Assert
           (Count_Occurrences (Ser.Value (Doc), """x-aclida-environments""") = 1,
            "x-aclida-environments appears once (root node): " & Ser.Value (Doc));
         Assert
           (Doc_Contains (Doc, NL & "    ""x-aclida-environments"": ["),
            "the member is a root member (root member indentation): " & Ser.Value (Doc));
      end;
   end Test_Environments_On_Root_Only;

   procedure Test_Command_Own_Category (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.7
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_C     : constant Cmd.Command := Cmd.Make_Root_Command ("catapp", "Category fixture");
      Net_C      : Cmd.Command := Cmd.Make_Command ("net", "Networked");
      Root_Id    : Cmd.Command_Id;
      Net_Id     : Cmd.Command_Id;
   begin
      Cmd.Set_Category (Net_C, Network_Cat'Access);
      Cmd.Initialize_Root (Reg, Root_C, Root_Id);
      Cmd.Add_Subcommand (Reg, Root_Id, Net_C, Net_Id);
      declare
         Text : constant String := Ser.Value (Document (Reg, Root_Id));
         Own  : constant Natural := Pos (Text, """x-aclida-category"": {");
      begin
         Assert (Own > 0, "the categorized command carries x-aclida-category: " & Text);
         Assert
           (Own > Pos (Text, """name"": ""net""")
            and then Ada.Strings.Fixed.Index (Text (Own .. Text'Last), """name"": ""Network:""") > 0,
            "x-aclida-category names the command's own category: " & Text);
         Assert
           (Ada.Strings.Fixed.Count (Text, """x-aclida-category"": {") = 1,
            "the uncategorized root carries no x-aclida-category: " & Text);
      end;
   end Test_Command_Own_Category;

   ---------------------------------------------------------------------------
   --  Suite registration
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Envelope_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Command_Mapping_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Exit_Codes_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Categories_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Env_Bindings_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Namespace_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Exclusion_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Escaping_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Validity_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new End_To_End_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Value_Surface_Test));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Dump_Fidelity_Test));
      return Result;
   end Suite;

end Aclida_Command_Serialization_Tests;
