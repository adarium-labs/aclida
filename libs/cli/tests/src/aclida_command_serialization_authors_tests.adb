with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;
-------------------------------------------------------------------------------
--  Aclida_Command_Serialization_Authors_Tests - Command IR JSON Dump,
--  x-aclida-authors facet (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(REQ-IRJSON-011) primary; @relation(REQ-IRJSON-009) and
--    @relation(REQ-IRJSON-010) secondary.  See package spec for the map.

with Aclida_Registry_Test_Support;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with String_Types;     use String_Types;

with Aclida.CLI.Command;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Command.Serialization;
with Aclida.CLI.Commands.Root_Command;

package body Aclida_Command_Serialization_Authors_Tests is

   function Words_Of (A1 : Aclida.UTF_8.UTF_8_String) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (1);
   begin
      Aclida.Containers.String_Vectors.Append (Result, A1);
      return Result;
   end Words_Of;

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

   --  The document of a dump that must not report a provider exception: the
   --  outcome is asserted Ok (human decision 2026-11-06, errors as values).
   function Document (Input : Ser.Dump_Input) return String_Type is
      Doc     : String_Type;
      Outcome : CO.Outcome;
   begin
      Ser.Serialize_To_JSON (Input, Doc, Outcome);
      Assert (CO.Is_Ok (Outcome), "the dump reported a provider exception");
      return Doc;
   end Document;

   package Root renames Aclida.CLI.Commands.Root_Command;

   function "+" (S : String) return String_Type renames To_String_Type;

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
   function Doc_Contains (Source : String_Type; Pattern : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (To_Latin_1 (Source), Pattern) > 0;
   end Doc_Contains;

   --  1-based position of Pattern in the emitted text (0 when absent).
   function Position_Of (Source : String_Type; Pattern : String) return Natural is
   begin
      return Ada.Strings.Fixed.Index (To_Latin_1 (Source), Pattern);
   end Position_Of;

   --  Number of non-overlapping occurrences of Pattern in the emitted text.
   function Count_Occurrences (Source : String_Type; Pattern : String) return Natural is
      Text   : constant String := To_Latin_1 (Source);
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

   --  Structural validity scanner (REQ-IRJSON-010): brace and bracket
   --  balance outside strings, closed quotes, even string delimiters.
   procedure Assert_Structurally_Balanced (Doc : String_Type; Message : String) is
      Text      : constant String := To_Latin_1 (Doc);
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

   ---------------------------------------------------------------------------
   --  Shared fixtures (mirroring the sibling serialization suite; Initialize_Root
   --  gives the root ID 1; Add_Subcommand assigns increasing ids).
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

   --  Two-command registry: root "app" + one "serve" subcommand.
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

   --  The pre-facet pinned golden two-command document (REQ-IRJSON-010).
   --  Byte-identical copy of the Golden_Document fixture pinned in
   --  aclida_command_serialization_tests.adb (Suite 9): authorless output
   --  must not drift a single byte of it.
   Golden_Two_Command_Document : constant String :=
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

   --  Byte-exact facet layout for the two registered authors of the
   --  Test_Authors_Present_Info_Order_Shape fixture: 4-space member indent
   --  inside the top-level info object, one string element per line two
   --  spaces deeper, closing bracket back at member depth.  Derived from the
   --  pinned multi-line commands-array convention of the golden fixture.
   Expected_Authors_Block : constant String :=
     "    ""x-aclida-authors"": [" & NL & "      ""Ada Lovelace""," & NL & "      ""Grace Hopper""" & NL & "    ]";

   ---------------------------------------------------------------------------
   --  Suite: x-aclida-authors facet  @relation(REQ-IRJSON-011)
   ---------------------------------------------------------------------------

   type Authors_Facet_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Authors_Facet_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Authors_Facet_Test);

   --  @relation(REQ-IRJSON-011)
   procedure Test_Authors_Present_Info_Order_Shape (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-011) @relation(REQ-IRJSON-010)
   procedure Test_Authors_Absent_Facet_Omitted (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-011) @relation(REQ-IRJSON-009)
   procedure Test_Author_Strings_Escaped_Uniformly (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-011)
   procedure Test_Authors_Facet_Root_Only_Once (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-011)
   procedure Test_Authors_Emit_In_Get_Authors_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-011) @relation(REQ-IRJSON-010)
   procedure Test_Adding_Authors_Changes_Only_Info_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Authors_Facet_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("x-aclida-authors Facet (REQ-IRJSON-011)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Authors_Facet_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Authors_Present_Info_Order_Shape'Access,
          AUnit.Format
            ("Authors present: facet inside info, registration order, pinned layout")));  --  @relation(REQ-IRJSON-011)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Authors_Absent_Facet_Omitted'Access,
          AUnit.Format
            ("Zero authors: facet omitted entirely, golden bytes untouched")));    --  @relation(REQ-IRJSON-011)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Author_Strings_Escaped_Uniformly'Access,
          AUnit.Format
            ("Author escaping: \\uXXXX, To_Json_String identity, surrogates")));    --  @relation(REQ-IRJSON-011)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Authors_Facet_Root_Only_Once'Access,
          AUnit.Format
            ("Root-only: exactly one occurrence, never inside subcommand nodes")));    --  @relation(REQ-IRJSON-011)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Authors_Emit_In_Get_Authors_Order'Access,
          AUnit.Format
            ("Fed order equals Get_Authors order (Set_Authors/Add_Author)")));    --  @relation(REQ-IRJSON-011)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Adding_Authors_Changes_Only_Info_Bytes'Access,
          AUnit.Format ("Adding authors changes only the info block bytes")));    --  @relation(REQ-IRJSON-011)
   end Register_Tests;

   --  Authors present: the root feed carries two authors, so info must carry
   --  "x-aclida-authors" with both names, in registration order, at the
   --  pinned byte layout.  @relation(REQ-IRJSON-011)
   procedure Test_Authors_Present_Info_Order_Shape (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.14
      pragma Unreferenced (T);
      Reg_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Minimal_Reg;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Input      : Ser.Dump_Input := Ser.Make_Dump_Input (Reg, Cmd.Command_Id (1));
      Doc        : String_Type;
      P_Info     : Natural;
      P_Auth     : Natural;
      P_Cmd      : Natural;
   begin
      Ser.Set_Authors (Input, Words_Of ("Ada Lovelace", "Grace Hopper"));
      Doc := Document (Input);

      P_Info := Position_Of (Doc, """info""");
      P_Auth := Position_Of (Doc, """x-aclida-authors""");
      P_Cmd := Position_Of (Doc, """command""");
      Assert (P_Auth > 0, "Two registered authors must emit the x-aclida-authors member");
      Assert
        (P_Info > 0 and then P_Auth > P_Info and then P_Auth < P_Cmd,
         "The x-aclida-authors member must sit inside the root info object");
      Assert
        (Position_Of (Doc, """Ada Lovelace""") < Position_Of (Doc, """Grace Hopper"""),
         "Authors must be emitted in registration order (first registered first)");
      Assert
        (Doc_Contains (Doc, "    ""x-aclida-authors"": ["),
         "The facet key must be an info member at the pinned 4-space depth");

      --  Byte-exact multi-line array layout (pinned golden convention).
      Assert
        (Position_Of (Doc, Expected_Authors_Block) > 0,
         "The facet array must follow the pinned multi-line layout (one element per line)");

      Assert_Structurally_Balanced (Doc, "Authors-faceted dump");
   end Test_Authors_Present_Info_Order_Shape;

   --  Authors absent: with zero registered authors the facet is omitted
   --  entirely, and the authorless dump stays byte-identical to the
   --  pre-facet pinned golden document.  @relation(REQ-IRJSON-011)
   --  @relation(REQ-IRJSON-010)
   procedure Test_Authors_Absent_Facet_Omitted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.13 llr_21_command_ir_json_dump.14
      pragma Unreferenced (T);
      Reg_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Two_Command_Reg;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_Id    : constant Cmd.Command_Id := Cmd.Command_Id (1);
      No_Feed    : constant String_Type := Document (Ser.Make_Dump_Input (Reg, Root_Id));
      Input      : Ser.Dump_Input;
      Doc2       : String_Type;
   begin
      --  Zero authors: the key never appears anywhere in the document.
      Assert
        (not Doc_Contains (No_Feed, """x-aclida-authors"""),
         "With zero registered authors the x-aclida-authors member must be omitted entirely");

      --  Byte-identity with the pre-facet pinned golden fixture.
      Assert
        (To_Latin_1 (No_Feed) = Golden_Two_Command_Document,
         "An authorless dump must stay byte-identical to the pre-facet pinned golden document");

      --  Feeding an EMPTY author array is the zero-author case, not an
      --  empty-array emission.
      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Ser.Set_Authors (Input, Aclida.Containers.String_Vectors.Empty_Vector (0));  --  Ada 2022 null array aggregate
      Doc2 := Document (Input);
      Assert
        (not Doc_Contains (Doc2, """x-aclida-authors"""),
         "An empty fed author list must omit the facet (no empty array)");
      Assert
        (To_Latin_1 (Doc2) = Golden_Two_Command_Document, "The empty-author feed must not shift any document byte");
   end Test_Authors_Absent_Facet_Omitted;

   --  Escaping: an author carrying a non-ASCII (and, where the backend can
   --  hold it, astral) code point is escaped with the uniform lowercase
   --  \uXXXX policy, byte-identically to To_Json_String of the same string.
   --  @relation(REQ-IRJSON-011) @relation(REQ-IRJSON-009)
   procedure Test_Author_Strings_Escaped_Uniformly (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.12
      pragma Unreferenced (T);
      Accent      : constant String_Type :=
        String_Types.Get_Value (String_Types.From_UTF_8 (Character'Val (16#C3#) & Character'Val (16#89#)));
      Elodie      : constant String_Type := String_Types."&" (Accent, To_String_Type ("lodie"));
      Elodie_Utf8 : constant Aclida.UTF_8.UTF_8_String := Character'Val (16#C3#) & Character'Val (16#89#) & "lodie";
      Reg_Holder  : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Minimal_Reg;
      Reg         : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Input       : Ser.Dump_Input := Ser.Make_Dump_Input (Reg, Cmd.Command_Id (1));
      Doc         : String_Type;
   begin
      Ser.Set_Authors (Input, Words_Of (Elodie_Utf8));
      Doc := Document (Input);

      --  Uniform lowercase \uXXXX (REQ-IRJSON-009 / D7): 0xC9 -> \u00c9.
      Assert
        (Doc_Contains (Doc, Quoted ("\u00c9lodie")),
         "A non-ASCII author must be escaped as lowercase \uXXXX inside the facet");

      --  Escaping identity: the facet element spelling is To_Json_String of
      --  the planted author, exactly like every other emitted string.
      Assert
        (Doc_Contains (Doc, Quoted (To_Latin_1 (Ser.To_Json_String (Elodie)))),
         "The facet element must equal To_Json_String of the author");

      --  Astral code points escape as surrogate pairs. The code point is built
      --  from its code point (From_Wide_Wide_String), so the standard backend
      --  (UTF-8 bytes) runs it too; only a 16-bit Character_Type (wide_string)
      --  holds no astral code point as one character and skips it.
      if Character_Type'Size /= 16 then
         declare
            Emoji       : constant String_Type :=
              From_Wide_Wide_String (Wide_Wide_String'(1 => Wide_Wide_Character'Val (16#1F600#)));
            Astral      : constant String_Type := String_Types."&" (To_String_Type ("Emoji Author "), Emoji);
            Astral_Utf8 : constant Aclida.UTF_8.UTF_8_String :=
              "Emoji Author "
              & Character'Val (16#F0#)
              & Character'Val (16#9F#)
              & Character'Val (16#98#)
              & Character'Val (16#80#);
            Input2      : Ser.Dump_Input := Ser.Make_Dump_Input (Reg, Cmd.Command_Id (1));
            Doc2        : String_Type;
         begin
            Ser.Set_Authors (Input2, Words_Of (Astral_Utf8));
            Doc2 := Document (Input2);
            Assert
              (Doc_Contains (Doc2, Quoted (To_Latin_1 (Ser.To_Json_String (Astral)))),
               "An astral author code point must escape as a lowercase surrogate pair");
            Assert
              (Doc_Contains (Doc2, Quoted ("Emoji Author \ud83d\ude00")),
               "0x1F600 must escape as \ud83d\ude00 (high 0xD83D, low 0xDE00)");
         end;
      end if;
   end Test_Author_Strings_Escaped_Uniformly;

   --  Root-only: with subcommands registered, the facet occurs exactly once
   --  (inside info) and never inside a subcommand node.
   --  @relation(REQ-IRJSON-011)
   procedure Test_Authors_Facet_Root_Only_Once (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.14
      pragma Unreferenced (T);
      Reg_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Two_Command_Reg;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Input      : Ser.Dump_Input := Ser.Make_Dump_Input (Reg, Cmd.Command_Id (1));
      Doc        : String_Type;
      P_Auth     : Natural;
      P_Cmd      : Natural;
   begin
      Ser.Set_Authors (Input, Words_Of ("Solo Author"));
      Doc := Document (Input);

      P_Auth := Position_Of (Doc, """x-aclida-authors""");
      P_Cmd := Position_Of (Doc, """command""");
      Assert (P_Auth > 0, "The author feed must emit the x-aclida-authors member");
      Assert
        (Count_Occurrences (Doc, """x-aclida-authors""") = 1,
         "The facet must occur exactly once (info only; subcommand nodes do not carry it)");
      Assert
        (P_Cmd > 0 and then P_Auth < P_Cmd, "The single occurrence must sit before the command member (inside info)");
      Assert
        (Doc_Contains (Doc, """serve"""), "The registry's subcommand node is still emitted next to the root facet");
   end Test_Authors_Facet_Root_Only_Once;

   --  Registration order: authors produced through alternating
   --  Root_Command.Set_Authors / Add_Author calls are fed via
   --  Root.Get_Authors, and the JSON order must match Get_Authors
   --  element-by-element.  Names are deliberately non-alphabetical so a
   --  name sort would fail.  @relation(REQ-IRJSON-011)
   procedure Test_Authors_Emit_In_Get_Authors_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.14
      pragma Unreferenced (T);
      R          : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "authapp", Description => "Author ordering app");
      Reg_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Minimal_Reg;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Input      : Ser.Dump_Input;
      Doc        : String_Type;
      Prev       : Natural;
      Pos        : Natural;
   begin
      --  Producer side: replace, then append.
      Root.Set_Authors (R, Words_Of ("Zeta Author", "Alpha Author"));
      Root.Add_Author (R, +"Beta Author");

      Input := Ser.Make_Dump_Input (Reg, Cmd.Command_Id (1));
      Ser.Set_Authors (Input, Root.Get_Authors (R));
      Doc := Document (Input);

      --  Compare the emitted order element-by-element against Get_Authors.
      declare
         Authors : constant Aclida.Containers.String_Vectors.Vector := Root.Get_Authors (R);
      begin
         Assert
           (Natural (Aclida.Containers.String_Vectors.Length (Authors)) = 3,
            "The fixture must carry the three registered authors");
         Prev := 0;
         for I in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Authors)) loop
            Pos := Position_Of (Doc, Quoted (Aclida.Containers.String_Vectors.Element (Authors, I)));
            Assert
              (Pos > Prev, "Author" & Natural'Image (I) & " must appear after the previous one (Get_Authors order)");
            Prev := Pos;
         end loop;
      end;
      Assert
        (Count_Occurrences (Doc, """x-aclida-authors""") = 1,
         "The registration-order emission must still be the single root-only facet");
   end Test_Authors_Emit_In_Get_Authors_Order;

   --  Determinism: feeding authors over a fixed registry changes ONLY the
   --  info block bytes -- the envelope prologue (opencli + schema) and the
   --  whole command subtree are byte-identical before and after.
   --  @relation(REQ-IRJSON-011) @relation(REQ-IRJSON-010)
   procedure Test_Adding_Authors_Changes_Only_Info_Bytes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.13 llr_21_command_ir_json_dump.14
      pragma Unreferenced (T);
      Reg_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Make_Minimal_Reg;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_Id    : constant Cmd.Command_Id := Cmd.Command_Id (1);
      Before     : constant String_Type := Document (Ser.Make_Dump_Input (Reg, Root_Id));
      Input2     : Ser.Dump_Input;
      After      : String_Type;
      P_Info     : constant Natural := Position_Of (Before, """info""");
      P_Cmd_B    : Natural;
      P_Cmd_A    : Natural;
   begin
      Input2 := Ser.Make_Dump_Input (Reg, Root_Id);
      Ser.Set_Authors (Input2, Words_Of ("One Author", "Two Author"));
      After := Document (Input2);

      P_Cmd_B := Position_Of (Before, """command""");
      P_Cmd_A := Position_Of (After, """command""");
      Assert (P_Info > 0 and then P_Cmd_B > 0 and then P_Cmd_A > 0, "Both documents must carry the full envelope");
      Assert
        (not Doc_Contains (Before, """x-aclida-authors""") and then Doc_Contains (After, """x-aclida-authors"""),
         "The author addition must introduce exactly the authors facet");

      --  Prologue (everything before info) is untouched ...
      declare
         Before_Text : constant String := To_Latin_1 (Before);
         After_Text  : constant String := To_Latin_1 (After);
         Shared      : constant Natural := P_Info - Before_Text'First;
      begin
         Assert
           (Before_Text (Before_Text'First .. Before_Text'First + Shared - 1)
            = After_Text (After_Text'First .. After_Text'First + Shared - 1),
            "Adding authors must not shift the envelope bytes before the info member");
         --  ... and the whole command subtree after the info object.
         Assert
           (Before_Text (P_Cmd_B .. Before_Text'Last) = After_Text (P_Cmd_A .. After_Text'Last),
            "Adding authors must change only the info block bytes (command subtree byte-identical)");
      end;
   end Test_Adding_Authors_Changes_Only_Info_Bytes;

   ---------------------------------------------------------------------------
   --  Suite registration
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Authors_Facet_Test));
      return Result;
   end Suite;

end Aclida_Command_Serialization_Authors_Tests;
