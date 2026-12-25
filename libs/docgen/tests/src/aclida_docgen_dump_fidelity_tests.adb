-------------------------------------------------------------------------------
--  Aclida_Docgen_Dump_Fidelity_Tests - JSON -> reader -> renderers (Body)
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

package body Aclida_Docgen_Dump_Fidelity_Tests is

   use AUnit.Test_Cases.Registration;
   use Ada.Strings.Unbounded;
   use type Ada.Containers.Count_Type;

   package Model renames Aclida_Docgen.Model;
   package Reader renames Aclida_Docgen.Json_Reader;
   package Renderer renames Aclida_Docgen.Renderer;

   NL : constant Character := ASCII.LF;

   --  The em dash (U+2014) as UTF-8 bytes (the values-list separator).
   EM_DASH : constant String := [Character'Val (16#E2#), Character'Val (16#80#), Character'Val (16#94#)];

   --  Root "app": --level with two value holders (the first one names the
   --  placeholder, carries acceptedValues, an x-aclida-type with an unknown
   --  member, an unknown member in the holder and in its arity, an unknown
   --  word-capture value), a non-inheritable env binding and a two-value
   --  default; the built-in recursive --help; a hidden recursive --secret
   --  with an unbounded arity and an env binding; root metadata; three
   --  standalone entities (the second one sharing --level's variable, the
   --  third one hidden).  Sub-command "net": the command proposals, own
   --  category, a typed unbounded positional bound to APP_TARGET (with an
   --  unknown member), a negative exit code (with an unknown member), an
   --  example.  Sub-command "plain": nothing of its own.  Built-in "help".
   Fidelity_Document : constant String :=
     "{"
     & NL
     & "  ""opencli"": ""0.1"","
     & NL
     & "  ""schema"": ""aclida-2"","
     & NL
     & "  ""info"": { ""title"": ""app"", ""summary"": ""Fidelity app"", ""version"": """","
     & " ""x-aclida-epilogue"": ""Bye"", ""x-aclida-unknown-params"": ""strict"" },"
     & NL
     & "  ""command"": {"
     & NL
     & "    ""name"": ""app"","
     & NL
     & "    ""description"": ""Fidelity app"","
     & NL
     & "    ""options"": ["
     & NL
     & "      {"
     & NL
     & "        ""name"": ""--level"","
     & NL
     & "        ""description"": ""Log level"","
     & NL
     & "        ""arguments"": ["
     & NL
     & "          { ""name"": ""LEVEL"", ""required"": true, ""color"": 1,"
     & NL
     & "            ""arity"": { ""minimum"": 1, ""maximum"": 1, ""step"": 2 },"
     & NL
     & "            ""acceptedValues"": [ ""low"", ""high"" ],"
     & NL
     & "            ""x-aclida-type"": { ""kind"": ""enumeration"", ""caseInsensitive"": true, ""shade"": 1,"
     & NL
     & "              ""values"": [ { ""value"": ""low"", ""image"": ""LOW"", ""aliases"": [ ""l"" ],"
     & " ""description"": ""Quiet"" },"
     & NL
     & "                            { ""value"": ""high"", ""image"": ""HIGH"" } ] },"
     & NL
     & "            ""x-aclida-delimiter"": "","", ""x-aclida-word-capture"": ""greedy"" },"
     & NL
     & "          { ""name"": ""SECOND"", ""required"": true, ""arity"": { ""minimum"": 1, ""maximum"": 1 } }"
     & NL
     & "        ],"
     & NL
     & "        ""x-aclida-env"": ""APP_LEVEL"","
     & NL
     & "        ""x-aclida-env-allow-empty"": false,"
     & NL
     & "        ""x-aclida-default"": [ ""low"", ""high"" ],"
     & NL
     & "        ""x-aclida-allowed"": ""low, high"""
     & NL
     & "      },"
     & NL
     & "      { ""name"": ""--help"", ""aliases"": [ ""-h"" ], ""description"": ""Print help"", ""recursive"": true,"
     & " ""x-aclida-no-negation"": true, ""x-aclida-builtin"": true },"
     & NL
     & "      { ""name"": ""--secret"", ""description"": ""Secret"", ""hidden"": true, ""recursive"": true,"
     & NL
     & "        ""arguments"": [ { ""name"": ""SECRET"", ""required"": true, ""arity"": { ""minimum"": 1 } } ],"
     & NL
     & "        ""x-aclida-env"": ""APP_SECRET"", ""x-aclida-env-allow-empty"": false }"
     & NL
     & "    ],"
     & NL
     & "    ""commands"": ["
     & NL
     & "      {"
     & NL
     & "        ""name"": ""net"","
     & NL
     & "        ""description"": ""Networked"","
     & NL
     & "        ""x-aclida-long-description"": ""Talks to the network."","
     & NL
     & "        ""x-aclida-deprecated"": true,"
     & NL
     & "        ""x-aclida-deprecation-message"": ""use web"","
     & NL
     & "        ""x-aclida-parsing-mode"": ""hybrid"","
     & NL
     & "        ""arguments"": ["
     & NL
     & "          { ""name"": ""target"", ""required"": true, ""bogus"": 1,"
     & NL
     & "            ""arity"": { ""minimum"": 1 }, ""x-aclida-type"": { ""kind"": ""string"" },"
     & NL
     & "            ""x-aclida-env"": ""APP_TARGET"", ""x-aclida-default"": ""localhost"" }"
     & NL
     & "        ],"
     & NL
     & "        ""exitCodes"": [ { ""code"": -1, ""description"": ""Aborted"", ""note"": ""x"" } ],"
     & NL
     & "        ""x-aclida-examples"": [ { ""command"": ""app net host"", ""description"": ""Reach host"" } ],"
     & NL
     & "        ""x-aclida-category"": { ""name"": ""Network"", ""description"": ""Remote work"" }"
     & NL
     & "      },"
     & NL
     & "      { ""name"": ""plain"", ""description"": ""Plain"" },"
     & NL
     & "      { ""name"": ""help"", ""description"": ""Show help"", ""x-aclida-builtin"": true }"
     & NL
     & "    ],"
     & NL
     & "    ""metadata"": [ { ""name"": ""homepage"", ""value"": ""https://example.com"" } ],"
     & NL
     & "    ""x-aclida-environments"": ["
     & NL
     & "      { ""name"": ""APP_HOME"", ""description"": ""Home directory"", ""recursive"": true },"
     & NL
     & "      { ""name"": ""APP_LEVEL"", ""description"": ""Level for every command"", ""recursive"": true },"
     & NL
     & "      { ""name"": ""APP_TRACE"", ""description"": ""Internal trace"", ""hidden"": true, ""recursive"": true }"
     & NL
     & "    ]"
     & NL
     & "  }"
     & NL
     & "}"
     & NL;

   --  Command-scoped standalone entities (FUNC-ENV-014): APP_GLOBAL on the
   --  root, APP_PROFILE (inheritable, typed, two defaults) and
   --  APP_CONF_HOME (non-inheritable) on "config", which has the
   --  sub-command "get"; "other" is a sibling.
   Scoped_Env_Document : constant String :=
     "{ ""opencli"": ""0.1"", ""schema"": ""aclida-2"", ""info"": { ""title"": ""app"", ""version"": ""1"" },"
     & NL
     & " ""command"": { ""name"": ""app"", ""description"": ""App"","
     & NL
     & "  ""commands"": ["
     & NL
     & "   { ""name"": ""config"", ""description"": ""Configuration"","
     & NL
     & "     ""commands"": [ { ""name"": ""get"", ""description"": ""Read a key"" } ],"
     & NL
     & "     ""x-aclida-environments"": ["
     & NL
     & "       { ""name"": ""APP_PROFILE"", ""description"": ""Profile"", ""default"": [ ""default"", ""dev"" ],"
     & " ""allowed"": ""[default, dev]"", ""type"": { ""kind"": ""enumeration"","
     & " ""values"": [ { ""value"": ""default"" }, { ""value"": ""dev"" } ] }, ""sensitive"": true,"
     & " ""allowEmpty"": true, ""required"": true, ""category"": { ""name"": ""Profiles"" }, ""recursive"": true },"
     & NL
     & "       { ""name"": ""APP_CONF_HOME"", ""description"": ""Config home"", ""defaultHint"": ""~/.app"" }"
     & NL
     & "     ] },"
     & NL
     & "   { ""name"": ""other"", ""description"": ""Other"" }"
     & NL
     & "  ],"
     & NL
     & "  ""x-aclida-environments"": [ { ""name"": ""APP_GLOBAL"", ""description"": ""Global"","
     & " ""recursive"": true } ] } }"
     & NL;

   --  Flags: --color is negatable, --help carries x-aclida-no-negation,
   --  --level takes a value (FUNC-MKDN-008, REQ-MAN-009 negation parity).
   Negation_Document : constant String :=
     "{ ""opencli"": ""0.1"", ""schema"": ""aclida-2"", ""info"": { ""title"": ""app"", ""version"": """" },"
     & NL
     & " ""command"": { ""name"": ""app"", ""description"": ""App"", ""options"": ["
     & NL
     & "   { ""name"": ""--color"", ""aliases"": [ ""-c"" ], ""description"": ""Colour the output"" },"
     & NL
     & "   { ""name"": ""--help"", ""aliases"": [ ""-h"" ], ""description"": ""Print help"","
     & " ""x-aclida-no-negation"": true },"
     & NL
     & "   { ""name"": ""--level"", ""description"": ""Level"", ""arguments"": ["
     & " { ""name"": ""LEVEL"", ""required"": true, ""arity"": { ""minimum"": 1, ""maximum"": 1 } } ] }"
     & NL
     & " ] } }"
     & NL;

   --  One option whose short alias is outside ASCII: the dump writes U+00E9 as
   --  the JSON escape é, which the reader must decode to the UTF-8 octets.
   Short_Alias_Document : constant String :=
     "{ ""opencli"": ""0.1"", ""schema"": ""aclida-2"", ""info"": { ""title"": ""app"", ""version"": """" },"
     & NL
     & " ""command"": { ""name"": ""app"", ""description"": ""App"", ""options"": ["
     & NL
     & "   { ""name"": ""--color"", ""aliases"": [ ""-é"" ], ""description"": ""Colour the output"" } ] } }"
     & NL;

   --  The same envelope with an exit-code entry that has no "code".
   Codeless_Exit_Document : constant String :=
     "{ ""opencli"": ""0.1"", ""schema"": ""aclida-2"", ""info"": { ""title"": ""app"", ""version"": """" },"
     & " ""command"": { ""name"": ""app"", ""description"": ""App"","
     & " ""exitCodes"": [ { ""description"": ""No code"" } ] } }"
     & NL;

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   function Has (Text : String; Fragment : String) return Boolean
   is (Ada.Strings.Fixed.Index (Text, Fragment) > 0);

   function Pos (Text : String; Fragment : String) return Natural
   is (Ada.Strings.Fixed.Index (Text, Fragment));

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

   function Has_Warning (D : Model.Document; Fragment : String) return Boolean is
   begin
      for W of D.Unknown_Member_Warnings loop
         if Has (To_String (W), Fragment) then
            return True;
         end if;
      end loop;
      return False;
   end Has_Warning;

   function Tool_Options (Format : Aclida_Docgen.Options.Output_Format) return Aclida_Docgen.Options.Tool_Options is
      O : Aclida_Docgen.Options.Tool_Options := (others => <>);
   begin
      O.Output_Directory := To_Unbounded_String ("out/");
      O.Format := Format;
      O.Separator := To_Unbounded_String ("-");
      O.Resolved_Date := To_Unbounded_String ("2026-09-24");
      return O;
   end Tool_Options;

   --  Body of the page File_Name; "" when the page is absent.
   function Page (Pages : Renderer.Page_Vectors.Vector; File_Name : String) return String is
   begin
      for P of Pages loop
         if To_String (P.Filename) = File_Name then
            return To_String (P.Body_Text);
         end if;
      end loop;
      return "";
   end Page;

   function Scoped_Pages (Format : Aclida_Docgen.Options.Output_Format) return Renderer.Page_Vectors.Vector is
      use type Aclida_Docgen.Options.Output_Format;
      D : constant Model.Document := Read_Ok (Scoped_Env_Document);
      R : constant Renderer.Render_Results.Result :=
        (if Format = Aclida_Docgen.Options.Format_Man
         then Aclida_Docgen.Man_Renderer.Render_Man_Tree (D, Tool_Options (Format))
         else Aclida_Docgen.Markdown_Renderer.Render_Markdown_Tree (D, Tool_Options (Format)));
   begin
      Assert (Renderer.Render_Results.Is_Success (R), "the scoped-environment pages render");
      return Renderer.Render_Results.Get_Value (R);
   end Scoped_Pages;

   function Man_Pages return Renderer.Page_Vectors.Vector is
      R : constant Renderer.Render_Results.Result :=
        Aclida_Docgen.Man_Renderer.Render_Man_Tree
          (Read_Ok (Fidelity_Document), Tool_Options (Aclida_Docgen.Options.Format_Man));
   begin
      Assert (Renderer.Render_Results.Is_Success (R), "the man pages render");
      return Renderer.Render_Results.Get_Value (R);
   end Man_Pages;

   function Markdown_Pages return Renderer.Page_Vectors.Vector is
      R : constant Renderer.Render_Results.Result :=
        Aclida_Docgen.Markdown_Renderer.Render_Markdown_Tree
          (Read_Ok (Fidelity_Document), Tool_Options (Aclida_Docgen.Options.Format_Markdown));
   begin
      Assert (Renderer.Render_Results.Is_Success (R), "the Markdown pages render");
      return Renderer.Render_Results.Get_Value (R);
   end Markdown_Pages;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Fidelity_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Fidelity_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Fidelity_Test_Case);

   --  @relation(REQ-MAN-001) @relation(REQ-IRJSON-012) @relation(REQ-IRJSON-004)
   procedure Test_Reader_Facets (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Reader_Tolerance_Warnings (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001) @relation(REQ-MAN-008)
   procedure Test_Exit_Code_Without_Code_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-009) @relation(FUNC-MAN-016)
   procedure Test_Man_Positional_Env_And_Environment (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-009) @relation(FUNC-MKDN-010) @relation(FUNC-MKDN-012)
   procedure Test_Markdown_From_Dump (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-ENV-014) @relation(REQ-IRJSON-013) @relation(REQ-IRJSON-017)
   procedure Test_Reader_Scoped_Environments (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-ENV-014) @relation(REQ-MAN-009) @relation(FUNC-MAN-016)
   procedure Test_Man_Scoped_Environments (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-ENV-014) @relation(FUNC-MKDN-012)
   procedure Test_Markdown_Scoped_Environments (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-008) @relation(REQ-MAN-009) @relation(REQ-IRJSON-015)
   procedure Test_Negation_Spelling_Parity (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-017) @relation(REQ-MKDN-005)
   procedure Test_Markdown_Unicode_Short_Alias (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001) @relation(REQ-IRJSON-019) @relation(REQ-IRJSON-020) @relation(REQ-IRJSON-003)
   procedure Test_Reader_Aclida2_Facets (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-026) @relation(FUNC-MKDN-015) @relation(REQ-IRJSON-017)
   procedure Test_Builtin_Help_On_Every_Page (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001) @relation(REQ-IRJSON-002)
   procedure Test_Aclida1_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Fidelity_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Dump fidelity: JSON -> reader -> man / Markdown");
   end Name;

   overriding
   procedure Register_Tests (T : in out Fidelity_Test_Case) is
   begin
      Register_Routine
        (T, Test_Reader_Facets'Access, "positional env, command category, allowed details, signed code, placeholder");
      Register_Routine (T, Test_Reader_Tolerance_Warnings'Access, "unknown members warned at every nesting level");
      Register_Routine (T, Test_Exit_Code_Without_Code_Rejected'Access, "an exit code without its code is rejected");
      Register_Routine
        (T,
         Test_Man_Positional_Env_And_Environment'Access,
         "man: positional env, ENVIRONMENT order and de-duplication");
      Register_Routine
        (T, Test_Markdown_From_Dump'Access, "Markdown: command groups, positional env, allowed, exit code");
      Register_Routine
        (T, Test_Reader_Scoped_Environments'Access, "x-aclida-environments on a sub-command, inheritable facet");
      Register_Routine
        (T, Test_Man_Scoped_Environments'Access, "man: ENVIRONMENT lists the standalone entities in scope");
      Register_Routine
        (T, Test_Markdown_Scoped_Environments'Access, "Markdown: Environment lists the standalone entities in scope");
      Register_Routine
        (T, Test_Negation_Spelling_Parity'Access, "man and Markdown: --[no-]name for negatable flags only");
      Register_Routine
        (T,
         Test_Markdown_Unicode_Short_Alias'Access,
         "Markdown: a short alias decoded from a é escape keeps its UTF-8 octets");
      Register_Routine
        (T, Test_Reader_Aclida2_Facets'Access, "aclida-2: typed values, defaults, arity, builtin, metadata, commands");
      Register_Routine
        (T, Test_Builtin_Help_On_Every_Page'Access, "the root's built-in recursive --help is an own option everywhere");
      Register_Routine (T, Test_Aclida1_Rejected'Access, "an aclida-1 dump is rejected with a clear message");
   end Register_Tests;

   procedure Test_Reader_Facets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      D     : constant Model.Document := Read_Ok (Fidelity_Document);
      Level : constant Model.Option_Node := D.Root.all.Options.First_Element;
      Net   : constant Model.Command_Ptr := D.Root.all.Subcommands.First_Element;
   begin
      Assert (To_String (Level.Placeholder) = "LEVEL", "the FIRST holder names the placeholder");
      Assert
        (Level.Has_Allowed and then To_String (Level.Allowed_Text) = "low, high",
         "x-aclida-allowed is read verbatim, got """ & To_String (Level.Allowed_Text) & """");
      Assert
        (Level.Value_Type.Has_Type and then To_String (Level.Value_Type.Kind) = "enumeration",
         "the holder's x-aclida-type is read");
      Assert (Level.Value_Type.Values.Length = 2, "both enumeration values are read");
      Assert
        (To_String (Level.Value_Type.Values.First_Element.Description) = "Quiet"
         and then To_String (Level.Value_Type.Values.First_Element.Image) = "LOW"
         and then To_String (Level.Value_Type.Values.First_Element.Aliases.First_Element) = "l",
         "the per-value description, image and aliases are read");
      Assert
        (Level.Accepted_Values.Length = 2 and then To_String (Level.Accepted_Values.Last_Element) = "high",
         "the holder's acceptedValues are read");
      Assert
        (To_String (Net.all.Category_Name) = "Network"
         and then To_String (Net.all.Category_Description) = "Remote work",
         "the command's own x-aclida-category is read (not the roll-up)");
      Assert (Length (D.Root.all.Category_Name) = 0, "an uncategorized command has no category");
      Assert
        (Net.all.Arguments.First_Element.Has_Env
         and then To_String (Net.all.Arguments.First_Element.Env_Name) = "APP_TARGET",
         "the positional x-aclida-env is read");
      Assert (Net.all.Exit_Codes.First_Element.Code = -1, "a negative exit code is read with its sign");
   end Test_Reader_Facets;

   procedure Test_Reader_Tolerance_Warnings (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      D : constant Model.Document := Read_Ok (Fidelity_Document);
   begin
      Assert (Has_Warning (D, "unknown member at $.command.options[0].arguments[0].color"), "holder member warned");
      Assert (Has_Warning (D, "arguments[0].arity.step"), "arity member warned");
      Assert (Has_Warning (D, "unknown member at $.command.commands[0].arguments[0].bogus"), "positional warned");
      Assert (Has_Warning (D, "exitCodes[0].note"), "exit-code member warned");
      Assert
        (Has_Warning (D, "unknown member at $.command.options[0].arguments[0].x-aclida-type.shade"),
         "an unknown member inside x-aclida-type is warned (camelCase keys are ours)");
      Assert (Has_Warning (D, "unknown value ""greedy"""), "an unknown word-capture value is warned");
      Assert (not Has_Warning (D, "$.info"), "unread x-aclida-* members stay silent (info)");
      Assert (not Has_Warning (D, "caseInsensitive"), "a known x-aclida-type member is skipped silently");
   end Test_Reader_Tolerance_Warnings;

   procedure Test_Exit_Code_Without_Code_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      R : constant Reader.Parser_Results.Result := Reader.Read (Codeless_Exit_Document);
   begin
      Assert (not Reader.Parser_Results.Is_Success (R), "an exit code entry without ""code"" is a schema violation");
      Assert
        (Has (Aclida_Docgen.Errors.Message_Image (Reader.Parser_Results.Get_Error (R)), "must carry its code"),
         "the error names the missing code");
   end Test_Exit_Code_Without_Code_Rejected;

   procedure Test_Man_Positional_Env_And_Environment (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Pages : constant Renderer.Page_Vectors.Vector := Man_Pages;
      Root  : constant String := Page (Pages, "app.1");
      Net   : constant String := Page (Pages, "app-net.1");
      Plain : constant String := Page (Pages, "app-plain.1");
   begin
      Assert (Root /= "" and then Net /= "" and then Plain /= "", "the three pages are rendered");
      --  The enumeration carries per-value details (description, alias): the
      --  values block replaces the Allowed token (REQ-MAN-013)
      Assert
        (not Has (Root, "Allowed: low, high")
         and then Has
                    (Root,
                     ".RS 4"
                     & NL
                     & "Allowed:"
                     & NL
                     & ".TP"
                     & NL
                     & "\fBlow\fR"
                     & NL
                     & "Quiet (aliases: l)"
                     & NL
                     & ".TP"
                     & NL
                     & "\fBhigh\fR"
                     & NL
                     & ".RE"),
         "the values block replaces the Allowed token: " & Root);
      Assert
        (Has (Root, "(values separated by ',') [default: low, high] (case\-insensitive) [env: APP_LEVEL]"),
         "a multi-value default renders every value, as the help (FUNC-HELP-007), then the case token: " & Root);
      Assert
        (Has (Root, "\fBAPP_SECRET\fR"), "the hidden option's variable is listed from the derived env names: " & Root);
      Assert (not Has (Root, "APP_TRACE"), "a hidden standalone entry is skipped: " & Root);
      Assert
        (Has (Net, "Networked") and then Has (Net, "(required) (kind: string) [default: localhost] [env: APP_TARGET]"),
         "positional tail in the canonical order (REQ-MAN-014): " & Net);
      Assert
        (Has (Net, "\fBAPP_TARGET\fR" & NL & "Read as the fallback value for \fITARGET\fR."),
         "the positional env row in ENVIRONMENT: " & Net);
      Assert (Has (Net, ".B \-1"), "the negative exit code: " & Net);
      --  Standalone entities first, one row per name, heading present.
      Assert
        (Pos (Root, ".SH ENVIRONMENT") > 0 and then Pos (Root, ".SH ENVIRONMENT") < Pos (Root, "\fBAPP_HOME\fR"),
         "the heading opens the standalone rows: " & Root);
      Assert (Pos (Root, "\fBAPP_HOME\fR") < Pos (Root, "\fBAPP_LEVEL\fR"), "standalone entities in declaration order");
      Assert
        (Ada.Strings.Fixed.Count (Root, "\fBAPP_LEVEL\fR") = 1,
         "APP_LEVEL is listed once (standalone wins over the bound row): " & Root);
      Assert
        (Has (Plain, ".SH ENVIRONMENT" & NL & ".TP" & NL & "\fBAPP_HOME\fR"),
         "a page with only standalone entities still gets the heading: " & Plain);
   end Test_Man_Positional_Env_And_Environment;

   procedure Test_Markdown_From_Dump (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Pages : constant Renderer.Page_Vectors.Vector := Markdown_Pages;
      Root  : constant String := Page (Pages, "app.md");
      Net   : constant String := Page (Pages, "app-net.md");
   begin
      Assert (Root /= "" and then Net /= "", "the pages are rendered");
      Assert
        (Has (Root, "**Network**" & NL & "Remote work" & NL & NL & "| Command | Description |"),
         "the categorized command gets its group: " & Root);
      Assert
        (Pos (Root, "[`app plain`]") < Pos (Root, "**Network**")
         and then Pos (Root, "**Network**") < Pos (Root, "[`app net`]"),
         "uncategorized commands first, then the group: " & Root);
      --  The per-value details: the values list replaces the allowed part (REQ-MKDN-009)
      Assert
        (not Has (Root, "allowed: low, high")
         and then Has (Root, "default: low, high; case-insensitive; env: APP\_LEVEL")
         and then Has
                    (Root,
                     "Allowed values for `--level`:"
                     & NL
                     & NL
                     & "- `low` "
                     & EM_DASH
                     & " Quiet (aliases: `l`)"
                     & NL
                     & "- `high`"),
         "the values list replaces the Allowed annotation: " & Root);
      Assert
        (Has (Net, "| `target` | (required; variadic; kind: string; default: localhost; env: APP\_TARGET) |"),
         "positional annotations: unbounded = variadic, the x-aclida-type kind, env: " & Net);
      Assert (not Has (Root, "APP\_TRACE"), "a hidden standalone entry is skipped: " & Root);
      Assert
        (Has (Net, "| `APP_TARGET` | Read as the fallback value for `target`. |"),
         "the positional env row in Environment: " & Net);
      Assert (Has (Net, "| -1 | Aborted |"), "the negative exit code: " & Net);
   end Test_Markdown_From_Dump;

   procedure Test_Reader_Scoped_Environments (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      D      : constant Model.Document := Read_Ok (Scoped_Env_Document);
      Config : constant Model.Command_Ptr := D.Root.all.Subcommands.First_Element;
   begin
      Assert (D.Root.all.Environments.Length = 1, "the root carries its own entity only");
      Assert (Config.all.Environments.Length = 2, "the sub-command entities are read on their node");
      Assert
        (To_String (Config.all.Environments.First_Element.Name) = "APP_PROFILE"
         and then Config.all.Environments.First_Element.Inheritable,
         """recursive"": true is read");
      Assert
        (To_String (Config.all.Environments.Last_Element.Name) = "APP_CONF_HOME"
         and then not Config.all.Environments.Last_Element.Inheritable,
         "an entry without ""recursive"" is not inherited (the base default)");
      declare
         Profile : constant Model.Environment_Node := Config.all.Environments.First_Element;
      begin
         Assert
           (Profile.Default_Values.Length = 2 and then To_String (Profile.Default) = "default",
            "an array default is read, its first value is the rendered one");
         Assert (To_String (Profile.Allowed) = "[default, dev]", "allowed is read");
         Assert
           (Profile.Value_Type.Has_Type
            and then To_String (Profile.Value_Type.Kind) = "enumeration"
            and then Profile.Value_Type.Values.Length = 2,
            "type is read");
         Assert
           (Profile.Sensitive and then Profile.Allow_Empty and then Profile.Required and then not Profile.Hidden,
            "sensitive, allowEmpty, required, hidden are read");
         Assert (To_String (Profile.Category_Name) = "Profiles", "category is read");
         Assert (To_String (Config.all.Environments.Last_Element.Default_Hint) = "~/.app", "defaultHint is read");
      end;
      Assert (D.Unknown_Member_Warnings.Is_Empty, "no member is unknown");
   end Test_Reader_Scoped_Environments;

   procedure Test_Man_Scoped_Environments (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Pages  : constant Renderer.Page_Vectors.Vector := Scoped_Pages (Aclida_Docgen.Options.Format_Man);
      Root   : constant String := Page (Pages, "app.1");
      Config : constant String := Page (Pages, "app-config.1");
      Get    : constant String := Page (Pages, "app-config-get.1");
      Other  : constant String := Page (Pages, "app-other.1");
   begin
      Assert (Root /= "" and then Config /= "" and then Get /= "" and then Other /= "", "the four pages are rendered");
      Assert (Has (Root, "\fBAPP_GLOBAL\fR") and then not Has (Root, "APP_PROFILE"), "root: its own entity only");
      Assert
        (Has (Config, "\fBAPP_GLOBAL\fR")
         and then Has (Config, "\fBAPP_PROFILE\fR")
         and then Has (Config, "\fBAPP_CONF_HOME\fR"),
         "config: inherited and own entities, the non-inheritable one included: " & Config);
      Assert
        (Pos (Config, "\fBAPP_GLOBAL\fR") < Pos (Config, "\fBAPP_CONF_HOME\fR")
         and then Pos (Config, "\fBAPP_CONF_HOME\fR") < Pos (Config, ".SS ""Profiles""")
         and then Pos (Config, ".SS ""Profiles""") < Pos (Config, "\fBAPP_PROFILE\fR"),
         "config: ancestors first, then declaration order, the categorised entry in its group last: " & Config);
      Assert
        (Has (Get, "\fBAPP_PROFILE\fR") and then Has (Get, "[default: default, dev]"),
         "get: the inheritable config entity: " & Get);
      Assert (not Has (Get, "APP_CONF_HOME"), "get: the non-inheritable config entity is out of scope");
      Assert
        (Has (Other, "\fBAPP_GLOBAL\fR") and then not Has (Other, "APP_PROFILE"),
         "other: a sibling sees the root entity only: " & Other);
   end Test_Man_Scoped_Environments;

   procedure Test_Markdown_Scoped_Environments (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Pages  : constant Renderer.Page_Vectors.Vector := Scoped_Pages (Aclida_Docgen.Options.Format_Markdown);
      Config : constant String := Page (Pages, "app-config.md");
      Get    : constant String := Page (Pages, "app-config-get.md");
      Other  : constant String := Page (Pages, "app-other.md");
   begin
      Assert (Config /= "" and then Get /= "" and then Other /= "", "the pages are rendered");
      Assert
        (Pos (Config, "| `APP_GLOBAL` |") > 0
         and then Pos (Config, "| `APP_GLOBAL` |") < Pos (Config, "| `APP_CONF_HOME` |")
         and then Pos (Config, "| `APP_CONF_HOME` |") < Pos (Config, "**Profiles**")
         and then Pos (Config, "**Profiles**") < Pos (Config, "| `APP_PROFILE` |"),
         "config: ancestors first, then declaration order: " & Config);
      Assert
        (Has (Get, "| `APP_PROFILE` | Profile (required; kind: enumeration; default: default, dev; allowed: "),
         "get: the inheritable entity, one consolidated suffix: " & Get);
      Assert (not Has (Get, "APP_CONF_HOME"), "get: the non-inheritable entity is out of scope");
      Assert
        (Has (Other, "| `APP_GLOBAL` |") and then not Has (Other, "APP_PROFILE"),
         "other: a sibling sees the root entity only: " & Other);
   end Test_Markdown_Scoped_Environments;

   procedure Test_Negation_Spelling_Parity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      D     : constant Model.Document := Read_Ok (Negation_Document);
      Man_R : constant Renderer.Render_Results.Result :=
        Aclida_Docgen.Man_Renderer.Render_Man_Tree (D, Tool_Options (Aclida_Docgen.Options.Format_Man));
      Md_R  : constant Renderer.Render_Results.Result :=
        Aclida_Docgen.Markdown_Renderer.Render_Markdown_Tree (D, Tool_Options (Aclida_Docgen.Options.Format_Markdown));
   begin
      Assert
        (Renderer.Render_Results.Is_Success (Man_R) and then Renderer.Render_Results.Is_Success (Md_R),
         "both formats render");
      declare
         Man : constant String := Page (Renderer.Render_Results.Get_Value (Man_R), "app.1");
         Md  : constant String := Page (Renderer.Render_Results.Get_Value (Md_R), "app.md");
      begin
         Assert (Has (Man, "\-\-[no-]color"), "man: the negatable flag: " & Man);
         Assert (Has (Md, "`--[no-]color, -c`"), "Markdown: the negatable flag, like man: " & Md);
         Assert (not Has (Man, "[no-]help") and then not Has (Md, "[no-]help"), "no-negation: plain --help");
         Assert (Has (Md, "`--help, -h`"), "Markdown: --help keeps its spelling");
         Assert (not Has (Md, "[no-]level") and then Has (Md, "`--level LEVEL`"), "a valued option is not wrapped");
      end;
   end Test_Negation_Spelling_Parity;

   procedure Test_Markdown_Unicode_Short_Alias (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the cited LLR llr_23_markdown_docs.33 is review-verified (no test verification)
      pragma Unreferenced (T);
      --  U+00E9 as UTF-8 octets (C3 A9), kept out of the source as text.
      E_Acute : constant String := [Character'Val (16#C3#), Character'Val (16#A9#)];
      D       : constant Model.Document := Read_Ok (Short_Alias_Document);
      Color   : constant Model.Option_Node := D.Root.all.Options.First_Element;
      R       : constant Renderer.Render_Results.Result :=
        Aclida_Docgen.Markdown_Renderer.Render_Markdown_Tree (D, Tool_Options (Aclida_Docgen.Options.Format_Markdown));
   begin
      Assert (Renderer.Render_Results.Is_Success (R), "the Markdown pages render");
      declare
         Md : constant String := Page (Renderer.Render_Results.Get_Value (R), "app.md");
      begin
         Assert
           (To_String (Color.Aliases.First_Element) = "-" & E_Acute,
            "the é escape decodes to the two UTF-8 octets of U+00E9");
         Assert (Has (Md, ", -" & E_Acute & "`"), "Markdown: the non-ASCII short alias keeps its UTF-8 octets: " & Md);
      end;
   end Test_Markdown_Unicode_Short_Alias;

   procedure Test_Reader_Aclida2_Facets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      D      : constant Model.Document := Read_Ok (Fidelity_Document);
      Root   : constant Model.Command_Ptr := D.Root;
      Level  : constant Model.Option_Node := Root.all.Options.First_Element;
      Help   : constant Model.Option_Node := Root.all.Options.Element (2);
      Secret : constant Model.Option_Node := Root.all.Options.Element (3);
      Net    : constant Model.Command_Ptr := Root.all.Subcommands.First_Element;
      Target : constant Model.Argument_Node := Net.all.Arguments.First_Element;
   begin
      Assert (To_String (D.Schema_Version) = "aclida-2", "the aclida-2 marker is accepted");
      Assert (To_String (D.Epilogue) = "Bye", "info x-aclida-epilogue is read");
      Assert (Root.all.Subcommands.Length = 3, """commands"" is the sub-command array");
      --  Defaults: a string or an array (ADR-0033 §4)
      Assert
        (Level.Default_Values.Length = 2 and then To_String (Level.Default_Value) = "low",
         "a multi-value default keeps every value, the first is rendered");
      Assert (Target.Default_Values.Length = 1, "a one-value default is a string");
      --  Inheritance: base "recursive", absent = not inherited
      Assert (not Level.Inheritable, "an option without ""recursive"" is not inherited");
      Assert (Help.Inheritable and then Help.Builtin, "--help: recursive + x-aclida-builtin");
      --  Arity: an absent maximum is unbounded (ADR-0033 §8)
      Assert (Level.Value_Max = 1, "a bounded maximum is kept");
      Assert (Secret.Value_Max = Natural'Last, "an absent holder maximum is unbounded");
      Assert
        (Target.Arity_Min = 1 and then Target.Arity_Max = Natural'Last, "an absent positional maximum is unbounded");
      --  Positional value facets (ADR-0033 §6)
      Assert
        (Target.Has_Kind and then To_String (Target.Kind) = "string" and then Target.Value_Type.Has_Type,
         "the positional's x-aclida-type gives its kind");
      --  Command proposals (ADR-0033 §3)
      Assert (To_String (Net.all.Long_Description) = "Talks to the network.", "x-aclida-long-description is read");
      Assert
        (Net.all.Deprecated and then To_String (Net.all.Deprecation_Message) = "use web",
         "x-aclida-deprecated / -message are read");
      Assert
        (Net.all.Mode_Is_Hybrid and then not Net.all.Mode_Is_Direct and then not Net.all.Mode_Is_Topic,
         "x-aclida-parsing-mode hybrid is read");
      Assert
        (Net.all.Examples.Length = 1 and then To_String (Net.all.Examples.First_Element.Command) = "app net host",
         "x-aclida-examples are read");
      Assert (Root.all.Subcommands.Last_Element.all.Builtin, "a command's x-aclida-builtin is read");
      Assert (not Net.all.Builtin, "an application command is not built-in");
      --  Base metadata on the root
      Assert
        (Root.all.Metadata.Length = 1 and then To_String (Root.all.Metadata.First_Element.Name) = "homepage",
         "base metadata is read");
      --  Derived env names (no roll-up in the dump)
      Assert
        (Root.all.Env_Names.Length = 2
         and then To_String (Root.all.Env_Names.First_Element) = "APP_LEVEL"
         and then To_String (Root.all.Env_Names.Last_Element) = "APP_SECRET",
         "the root's env names are derived from its options, hidden ones included");
      Assert
        (Net.all.Env_Names.Length = 1 and then To_String (Net.all.Env_Names.First_Element) = "APP_TARGET",
         "a sub-command's env names come from its own positionals");
      --  Hidden standalone entries are read (renderers skip them)
      Assert (Root.all.Environments.Last_Element.Hidden, "a hidden standalone entry is read as hidden");
   end Test_Reader_Aclida2_Facets;

   procedure Test_Builtin_Help_On_Every_Page (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      D        : constant Model.Document := Read_Ok (Fidelity_Document);
      Net      : constant Model.Command_Ptr := D.Root.all.Subcommands.First_Element;
      Pages    : constant Renderer.Page_Vectors.Vector := Man_Pages;
      Net_Page : constant String := Page (Pages, "app-net.1");
      Md_Pages : constant Renderer.Page_Vectors.Vector := Markdown_Pages;
      Net_Md   : constant String := Page (Md_Pages, "app-net.md");
   begin
      Assert
        (Net.all.Options.Length = 1 and then To_String (Net.all.Options.First_Element.Name) = "--help",
         "the root's built-in recursive --help is listed among a descendant's own options");
      Assert (D.Root.all.Subcommands.Element (2).all.Options.Length = 1, "every descendant gets it (plain)");
      Assert
        (Pos (Net_Page, ".SH OPTIONS") > 0
         and then Pos (Net_Page, "\-h, \-\-help") > Pos (Net_Page, ".SH OPTIONS")
         and then not Has (Net_Page, "INHERITED"),
         "man: --help in OPTIONS, not inherited, the --level/--secret root options are not inherited: " & Net_Page);
      Assert
        (Has (Net_Md, "`--help, -h`") and then not Has (Net_Md, "--level"),
         "Markdown: --help listed, --level (not recursive) not inherited: " & Net_Md);
   end Test_Builtin_Help_On_Every_Page;

   procedure Test_Aclida1_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Old : constant String :=
        "{ ""opencli"": ""0.1"", ""schema"": ""aclida-1"", ""info"": { ""title"": ""app"" },"
        & " ""command"": { ""name"": ""app"", ""subcommands"": [] } }";
      R   : constant Reader.Parser_Results.Result := Reader.Read (Old);
   begin
      Assert (not Reader.Parser_Results.Is_Success (R), "an aclida-1 dump is rejected");
      declare
         use type Aclida_Docgen.Errors.Error_Kind;
         E   : constant Aclida_Docgen.Errors.Error_Record := Reader.Parser_Results.Get_Error (R);
         Img : constant String := Aclida_Docgen.Errors.Message_Image (E);
      begin
         Assert (E.Kind = Aclida_Docgen.Errors.K_Invalid_Dump, "the failure is K_Invalid_Dump");
         Assert
           (Has (Img, """aclida-1""") and then Has (Img, """aclida-2""") and then Has (Img, "retired"),
            "the message names the retired marker and the expected one: " & Img);
         Assert
           (Has (Aclida_Docgen.Errors.Path_Image (E), "$.schema"),
            "the error carries the marker's path: " & Aclida_Docgen.Errors.Path_Image (E));
      end;
   end Test_Aclida1_Rejected;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Fidelity_Test_Case));
      return Result;
   end Suite;

end Aclida_Docgen_Dump_Fidelity_Tests;
