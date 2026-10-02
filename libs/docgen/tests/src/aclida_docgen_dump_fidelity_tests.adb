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

   --  Root "app": an option with two value holders (the first one names the
   --  placeholder), per-value details only, an unknown member in the holder
   --  and in its arity, an unknown word-capture value, a non-inheritable
   --  env binding; two standalone entities, the second one sharing the
   --  option's variable.  Sub-command "net": own category, a positional
   --  bound to APP_TARGET (with an unknown member), a negative exit code
   --  (with an unknown member).  Sub-command "plain": nothing of its own.
   Fidelity_Document : constant String :=
     "{"
     & NL
     & "  ""opencli"": ""0.1"","
     & NL
     & "  ""schema"": ""aclida-1"","
     & NL
     & "  ""info"": { ""title"": ""app"", ""summary"": ""Fidelity app"" },"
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
     & "            ""x-aclida-delimiter"": "","", ""x-aclida-word-capture"": ""greedy"" },"
     & NL
     & "          { ""name"": ""SECOND"", ""required"": true, ""arity"": { ""minimum"": 1, ""maximum"": 1 } }"
     & NL
     & "        ],"
     & NL
     & "        ""x-aclida-env"": ""APP_LEVEL"","
     & NL
     & "        ""x-aclida-allowed-details"": ["
     & NL
     & "          { ""value"": ""low"", ""description"": ""Quiet"" },"
     & NL
     & "          { ""value"": ""high"" }"
     & NL
     & "        ],"
     & NL
     & "        ""x-aclida-inheritable"": false"
     & NL
     & "      }"
     & NL
     & "    ],"
     & NL
     & "    ""subcommands"": ["
     & NL
     & "      {"
     & NL
     & "        ""name"": ""net"","
     & NL
     & "        ""description"": ""Networked"","
     & NL
     & "        ""arguments"": ["
     & NL
     & "          { ""name"": ""target"", ""required"": true, ""bogus"": 1,"
     & NL
     & "            ""arity"": { ""minimum"": 1, ""maximum"": 1 }, ""x-aclida-env"": ""APP_TARGET"" }"
     & NL
     & "        ],"
     & NL
     & "        ""exitCodes"": [ { ""code"": -1, ""description"": ""Aborted"", ""note"": ""x"" } ],"
     & NL
     & "        ""x-aclida-category"": { ""name"": ""Network"", ""description"": ""Remote work"" },"
     & NL
     & "        ""x-aclida-categories"": [ { ""name"": ""Network"" }, { ""name"": ""Other"" } ],"
     & NL
     & "        ""x-aclida-envNames"": [ ""APP_TARGET"" ]"
     & NL
     & "      },"
     & NL
     & "      { ""name"": ""plain"", ""description"": ""Plain"" }"
     & NL
     & "    ],"
     & NL
     & "    ""x-aclida-envNames"": [ ""APP_LEVEL"" ],"
     & NL
     & "    ""x-aclida-environments"": ["
     & NL
     & "      { ""name"": ""APP_HOME"", ""description"": ""Home directory"" },"
     & NL
     & "      { ""name"": ""APP_LEVEL"", ""description"": ""Level for every command"" }"
     & NL
     & "    ]"
     & NL
     & "  }"
     & NL
     & "}"
     & NL;

   --  The same envelope with an exit-code entry that has no "code".
   Codeless_Exit_Document : constant String :=
     "{ ""opencli"": ""0.1"", ""schema"": ""aclida-1"", ""info"": { ""title"": ""app"" },"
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
   end Register_Tests;

   procedure Test_Reader_Facets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      D     : constant Model.Document := Read_Ok (Fidelity_Document);
      Level : constant Model.Option_Node := D.Root.all.Options.First_Element;
      Net   : constant Model.Command_Ptr := D.Root.all.Subcommands.First_Element;
   begin
      Assert (To_String (Level.Placeholder) = "LEVEL", "the FIRST holder names the placeholder");
      Assert
        (Level.Has_Allowed and then To_String (Level.Allowed_Text) = "low, high",
         "the details alone yield the Allowed text ""low, high"", got """ & To_String (Level.Allowed_Text) & """");
      Assert (Level.Allowed_Details.Length = 2, "both allowed-value details are read");
      Assert
        (To_String (Level.Allowed_Details.First_Element.Description) = "Quiet", "the per-value description is read");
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
      pragma Unreferenced (T);
      D : constant Model.Document := Read_Ok (Fidelity_Document);
   begin
      Assert (Has_Warning (D, "unknown member at $.command.options[0].arguments[0].color"), "holder member warned");
      Assert (Has_Warning (D, "arguments[0].arity.step"), "arity member warned");
      Assert (Has_Warning (D, "unknown member at $.command.subcommands[0].arguments[0].bogus"), "positional warned");
      Assert (Has_Warning (D, "exitCodes[0].note"), "exit-code member warned");
      Assert (Has_Warning (D, "unknown value ""greedy"""), "an unknown word-capture value is warned");
      Assert (not Has_Warning (D, "x-aclida-categories"), "x-aclida-* members stay silent");
   end Test_Reader_Tolerance_Warnings;

   procedure Test_Exit_Code_Without_Code_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      R : constant Reader.Parser_Results.Result := Reader.Read (Codeless_Exit_Document);
   begin
      Assert (not Reader.Parser_Results.Is_Success (R), "an exit code entry without ""code"" is a schema violation");
      Assert
        (Has (Aclida_Docgen.Errors.Message_Image (Reader.Parser_Results.Get_Error (R)), "must carry its code"),
         "the error names the missing code");
   end Test_Exit_Code_Without_Code_Rejected;

   procedure Test_Man_Positional_Env_And_Environment (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Pages : constant Renderer.Page_Vectors.Vector := Man_Pages;
      Root  : constant String := Page (Pages, "app.1");
      Net   : constant String := Page (Pages, "app-net.1");
      Plain : constant String := Page (Pages, "app-plain.1");
   begin
      Assert (Root /= "" and then Net /= "" and then Plain /= "", "the three pages are rendered");
      Assert (Has (Root, "Allowed: low, high"), "the Allowed annotation comes from the details: " & Root);
      Assert (Has (Net, "Networked") and then Has (Net, "(required) [env: APP_TARGET]"), "positional env tail: " & Net);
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
      Assert (Has (Root, "allowed: low, high"), "the Allowed annotation comes from the details: " & Root);
      Assert (Has (Net, "| `target` | (required; env: APP\_TARGET) |"), "positional env annotation: " & Net);
      Assert
        (Has (Net, "| `APP_TARGET` | Read as the fallback value for `target`. |"),
         "the positional env row in Environment: " & Net);
      Assert (Has (Net, "| -1 | Aborted |"), "the negative exit code: " & Net);
   end Test_Markdown_From_Dump;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Fidelity_Test_Case);
      return Result;
   end Suite;

end Aclida_Docgen_Dump_Fidelity_Tests;
