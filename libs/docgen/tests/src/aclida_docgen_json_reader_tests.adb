-------------------------------------------------------------------------------
--  Aclida_Docgen_Json_Reader_Tests - Unit Tests for Aclida_Docgen.Json_Reader
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  The documents below are hand-authored BYTE-EXACT dumps in the aclida-2
--  schema.  REQ-MAN-006 demands real-producer fixtures for GOLDEN tests;
--  unit tests of the reader are deliberately authored here (tech spec
--  §10.2 group 1) because the reader's strictness/policy surface needs
--  pinpoint inputs.  Producer-supplied bytes exercise the whole pipeline
--  in Aclida_Docgen_Golden_Tests.

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Ada.Containers;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Json_Reader;
with Aclida_Docgen.Model;

package body Aclida_Docgen_Json_Reader_Tests is

   use AUnit.Test_Cases.Registration;
   use Ada.Strings.Unbounded;
   use type Aclida_Docgen.Errors.Error_Kind;
   use type Ada.Containers.Count_Type;
   use type Aclida_Docgen.Model.Command_Ptr;

   NL : constant Character := ASCII.LF;

   ---------------------------------------------------------------------------
   --  Fixture documents
   ---------------------------------------------------------------------------

   --  The minimal valid envelope-only document (marker + identiy info +
   --  bare root command; every optional facet omitted).  Ends with exactly
   --  one trailing LF, mirroring the real producer's byte shape.
   Minimal_Document : constant String :=
     "{"
     & NL
     & "  ""opencli"": ""0.1"","
     & NL
     & "  ""schema"": ""aclida-2"","
     & NL
     & "  ""info"": {"
     & NL
     & "    ""title"": ""min"","
     & NL
     & "    ""summary"": ""Minimal app"""
     & NL
     & "  },"
     & NL
     & "  ""command"": {"
     & NL
     & "    ""name"": ""min"","
     & NL
     & "    ""description"": ""Minimal app"""
     & NL
     & "  }"
     & NL
     & "}"
     & NL;

   --  The full-featured nominal document: envelope + info block (version,
   --  env-prefix presence, two authors, one unknown x-aclida-* member) +
   --  command tree exercising options (value holder, env facets, default,
   --  sensitive, category, hidden), a positional with variadic arity,
   --  declared exit codes, the x-aclida-envNames roll-up, one unknown
   --  x-aclida-* member on the command, and two children (second one
   --  hidden, first one deprecated with a message).
   Nominal_Document : constant String :=
     "{"
     & NL
     & "  ""opencli"": ""0.1"","
     & NL
     & "  ""schema"": ""aclida-2"","
     & NL
     & "  ""info"": {"
     & NL
     & "    ""title"": ""myapp"","
     & NL
     & "    ""summary"": ""Test application"","
     & NL
     & "    ""version"": ""1.2.0"","
     & NL
     & "    ""x-aclida-env-prefix"": ""MYAPP_"","
     & NL
     & "    ""x-aclida-authors"": [""Ada Lovelace"", ""Grace Hopper""],"
     & NL
     & "    ""x-aclida-info-extra"": ""tolerated"""
     & NL
     & "  },"
     & NL
     & "  ""command"": {"
     & NL
     & "    ""name"": ""myapp"","
     & NL
     & "    ""description"": ""My application root"","
     & NL
     & "    ""x-aclida-parsing-mode"": ""normal"","
     & NL
     & "    ""aliases"": [""my""],"
     & NL
     & "    ""options"": ["
     & NL
     & "      {"
     & NL
     & "        ""name"": ""--config"","
     & NL
     & "        ""aliases"": [""-c""],"
     & NL
     & "        ""description"": ""Config path"","
     & NL
     & "        ""required"": true,"
     & NL
     & "        ""arguments"": [{"
     & NL
     & "          ""name"": ""VALUE"","
     & NL
     & "          ""required"": true,"
     & NL
     & "          ""arity"": { ""minimum"": 1, ""maximum"": 1 }"
     & NL
     & "        }],"
     & NL
     & "        ""x-aclida-default"": ""app.toml"","
     & NL
     & "        ""x-aclida-env"": ""MyApp_Effective_Config"","
     & NL
     & "        ""x-aclida-env-allow-empty"": true,"
     & NL
     & "        ""x-aclida-sensitive"": true"
     & NL
     & "      },"
     & NL
     & "      {"
     & NL
     & "        ""name"": ""--verbose"","
     & NL
     & "        ""aliases"": [""-v""],"
     & NL
     & "        ""description"": ""More output"""
     & NL
     & "      },"
     & NL
     & "      {"
     & NL
     & "        ""name"": ""--hidden-opt"","
     & NL
     & "        ""description"": ""Stays out of every section"","
     & NL
     & "        ""hidden"": true"
     & NL
     & "      }"
     & NL
     & "    ],"
     & NL
     & "    ""arguments"": ["
     & NL
     & "      {"
     & NL
     & "        ""name"": ""inputs"","
     & NL
     & "        ""description"": ""Input files"","
     & NL
     & "        ""required"": false,"
     & NL
     & "        ""arity"": { ""minimum"": 0, ""maximum"": 8 }"
     & NL
     & "      }"
     & NL
     & "    ],"
     & NL
     & "    ""exitCodes"": ["
     & NL
     & "      { ""code"": 0, ""description"": ""Install completed"" },"
     & NL
     & "      { ""code"": 65, ""description"": ""Target not found"" }"
     & NL
     & "    ],"
     & NL
     & "    ""x-aclida-environments"": [{ ""name"": ""MYAPP_STANDALONE"", ""recursive"": true }],"
     & NL
     & "    ""x-aclida-cmd-extra"": true,"
     & NL
     & "    ""commands"": ["
     & NL
     & "      {"
     & NL
     & "        ""name"": ""install"","
     & NL
     & "        ""description"": ""Install a package"","
     & NL
     & "        ""x-aclida-parsing-mode"": ""normal"","
     & NL
     & "        ""x-aclida-deprecated"": true,"
     & NL
     & "        ""x-aclida-deprecation-message"": ""Use install-v2 instead"","
     & NL
     & "        ""options"": ["
     & NL
     & "          {"
     & NL
     & "            ""name"": ""--target"","
     & NL
     & "            ""aliases"": [""-t""],"
     & NL
     & "            ""description"": ""Snapshot target"","
     & NL
     & "            ""arguments"": [{"
     & NL
     & "              ""name"": ""VALUE"","
     & NL
     & "              ""required"": true,"
     & NL
     & "              ""arity"": { ""minimum"": 1, ""maximum"": 1 }"
     & NL
     & "            }],"
     & NL
     & "            ""x-aclida-category"": { ""name"": ""Output options"" }"
     & NL
     & "          }"
     & NL
     & "        ]"
     & NL
     & "      },"
     & NL
     & "      {"
     & NL
     & "        ""name"": ""hidden-cmd"","
     & NL
     & "        ""description"": ""Never rendered"","
     & NL
     & "        ""hidden"": true"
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
   --  Fixture helpers
   ---------------------------------------------------------------------------

   --  True when Fragment occurs in Text (simple byte-level substring test).
   function Text_Contains (Text : String; Fragment : String) return Boolean
   is (Text'Length >= Fragment'Length
       and then (for some I in Text'First .. Text'Last - Fragment'Length + 1 =>
                   Text (I .. I + Fragment'Length - 1) = Fragment));

   --  Reads Document and (on a hit) returns the failure error.  Asserts
   --  the caller's failure expectation plus the universal reader contracts:
   --  the failure kind is ALWAYS K_Invalid_Dump (Json_Reader's Post) and
   --  every failure carries a non-empty document path (§7.1).
   function Expect_Failure (Document : String) return Aclida_Docgen.Errors.Error_Record is
      R : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Document);
   begin
      Assert
        (not Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R),
         "malformed document must produce a Result failure");
      Assert
        (Aclida_Docgen.Json_Reader.Parser_Results.Get_Error (R).Kind = Aclida_Docgen.Errors.K_Invalid_Dump,
         "reader failures are always K_Invalid_Dump (no exceptions, other kinds live elsewhere)");
      Assert
        (Aclida_Docgen.Errors.Path_Image (Aclida_Docgen.Json_Reader.Parser_Results.Get_Error (R)) /= "",
         "every reader failure carries a document path ($.style) per the diagnostic contract");
      return Aclida_Docgen.Json_Reader.Parser_Results.Get_Error (R);
   end Expect_Failure;

   --  The document of a successful read; an empty Document on a failure.  A Result stores its value only in the
   --  success variant (functional-result.ads), so Get_Value is called only after Is_Success is tested: reading the
   --  inactive variant is undefined (CONSTRAINT_ERROR "invalid data" under -gnatVa).  Used by declarative parts
   --  that cannot place an Assert before the initialiser.
   function Parsed_Document (R : Aclida_Docgen.Json_Reader.Parser_Results.Result) return Aclida_Docgen.Model.Document is
   begin
      Assert (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R), "the document must read");
      return
        (if Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R)
         then Aclida_Docgen.Json_Reader.Parser_Results.Get_Value (R)
         else (others => <>));
   end Parsed_Document;

   --  Builds the malformed-record message: Kind + Path fragment check in
   --  one Assert so each corpus case states both expectations.
   procedure Assert_Invalid_Dump (Document : String; Path_Fragment : String; Context : String) is
      E : constant Aclida_Docgen.Errors.Error_Record := Expect_Failure (Document);
      P : constant String := Aclida_Docgen.Errors.Path_Image (E);
      M : constant String := Aclida_Docgen.Errors.Message_Image (E);
   begin
      Assert
        (Text_Contains (P, Path_Fragment),
         Context & ": expected path fragment """ & Path_Fragment & """ in """ & P & """");
      Assert (M /= "", Context & ": failure must name the violated expectation in its message");
   end Assert_Invalid_Dump;

   --  One-command document for the option value surface corpus
   --  (REQ-IRJSON-018, REQ-MAN-010): Options_Text fills the options array
   --  and Environments_Text the x-aclida-environments array (both inlined
   --  verbatim; an empty Environments_Text omits the member).
   function Value_Surface_Document (Options_Text : String; Environments_Text : String := "") return String
   is ("{"
       & NL
       & "  ""opencli"": ""0.1"","
       & NL
       & "  ""schema"": ""aclida-2"","
       & NL
       & "  ""info"": { ""title"": ""x"", ""version"": ""1.0.0"" },"
       & NL
       & "  ""command"": { ""name"": ""x"", ""options"": ["
       & NL
       & Options_Text
       & NL
       & "  ]"
       & (if Environments_Text = "" then "" else "," & NL & "  ""x-aclida-environments"": [" & Environments_Text & "]")
       & " }"
       & NL
       & "}"
       & NL);

   --  The "arguments" member of a value surface corpus option: one holder
   --  named Name with the "required" member, the 1..Max arity, then Extra
   --  (members appended verbatim after the arity, each starting ", ").
   function Holder (Name : String; Required : Boolean; Max : Positive; Extra : String := "") return String
   is ("""arguments"": [{ ""name"": """
       & Name
       & """, ""required"": "
       & (if Required then "true" else "false")
       & ", ""arity"": { ""minimum"": 1, ""maximum"": "
       & Ada.Strings.Fixed.Trim (Positive'Image (Max), Ada.Strings.Left)
       & " }"
       & Extra
       & " }]");

   ---------------------------------------------------------------------------
   --  Test case group: Nominal document parse
   ---------------------------------------------------------------------------

   type Nominal_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Nominal_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Nominal_Test_Case);

   --  @relation(REQ-MAN-001)
   procedure Test_Read_Minimal_Valid_Document (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   --  @relation(REQ-IRJSON-002)
   procedure Test_Read_Nominal_Envelope_And_Info (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   --  @relation(REQ-IRJSON-003)
   procedure Test_Read_Nominal_Tree_Registration_Order (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   --  @relation(REQ-IRJSON-006)
   --  @relation(FUNC-MAN-025)
   procedure Test_Read_Nominal_Facets_Env_Exit_Codes (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   --  @relation(REQ-IRJSON-011)
   procedure Test_Read_Nominal_Authors_Facet (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-016)
   procedure Test_Read_Examples_Facet (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-017)
   procedure Test_Read_Inheritable_Facet (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-010)
   --  @relation(REQ-IRJSON-018)
   procedure Test_Read_Optional_Value_Holder_Members (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-IRJSON-018)
   procedure Test_Read_Empty_Implicit_Value_Holder (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-010)
   --  @relation(REQ-IRJSON-018)
   procedure Test_Read_Delimiter_Holder_Members (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-010)
   --  @relation(REQ-IRJSON-018)
   procedure Test_Read_Value_Surface_Absent_Leaves_Defaults (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-010)
   --  @relation(REQ-MKDN-007)
   --  @relation(REQ-IRJSON-018)
   procedure Test_Read_Default_Hint_On_Option_Flag_And_Environment (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   --  @relation(REQ-IRJSON-019)
   --  @relation(REQ-IRJSON-020)
   procedure Test_Read_Aclida2_Value_Shapes (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Nominal_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Nominal Document Parse");
   end Name;

   overriding
   procedure Register_Tests (T : in out Nominal_Test_Case) is
   begin
      Register_Routine (T, Test_Read_Minimal_Valid_Document'Access, "Minimal valid document parses to a model");
      Register_Routine
        (T, Test_Read_Nominal_Envelope_And_Info'Access, "Envelope echoed strictly + info block consumed");
      Register_Routine
        (T, Test_Read_Nominal_Tree_Registration_Order'Access, "Tree decoded with registration order everywhere");
      Register_Routine
        (T, Test_Read_Nominal_Facets_Env_Exit_Codes'Access, "Option/argument/exit-code/env facets decoded");
      Register_Routine (T, Test_Read_Nominal_Authors_Facet'Access, "x-aclida-authors root facet in registration order");
      Register_Routine
        (T, Test_Read_Examples_Facet'Access, "x-aclida-examples[] objects and strings in declaration order");
      Register_Routine (T, Test_Read_Inheritable_Facet'Access, "base recursive read; absent = not inherited");
      Register_Routine
        (T,
         Test_Read_Optional_Value_Holder_Members'Access,
         "Holder required=false + x-aclida-implicit-value are accepted members (optional value)");
      Register_Routine
        (T,
         Test_Read_Empty_Implicit_Value_Holder'Access,
         "D16d: an empty x-aclida-implicit-value is read as an optional value with no text");
      Register_Routine
        (T,
         Test_Read_Delimiter_Holder_Members'Access,
         "Holder x-aclida-delimiter(-alternatives) + x-aclida-word-capture are accepted members");
      Register_Routine
        (T,
         Test_Read_Value_Surface_Absent_Leaves_Defaults'Access,
         "No value surface member: Value_Optional False, no delimiter, no hint");
      Register_Routine
        (T,
         Test_Read_Default_Hint_On_Option_Flag_And_Environment'Access,
         "x-aclida-default-hint accepted on option, flag and environment objects");
      Register_Routine
        (T,
         Test_Read_Aclida2_Value_Shapes'Access,
         "aclida-2 shapes: string|array defaults, unbounded arity, x-aclida-type, acceptedValues, builtin, modes");
   end Register_Tests;

   procedure Test_Read_Minimal_Valid_Document (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      R : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Minimal_Document);
      D : Aclida_Docgen.Model.Document;
   begin
      Assert
        (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R), "the minimal valid aclida-2 document must parse");
      D := Aclida_Docgen.Json_Reader.Parser_Results.Get_Value (R);
      Assert (D.Root /= null, "nominal parse yields the document root command");
      Assert (To_String (D.Root.all.Name) = "min", "root command name decoded");
      Assert (To_String (D.Root.all.Description) = "Minimal app", "root description decoded");
      Assert
        (Aclida_Docgen.Model.Option_Vectors.Length (D.Root.all.Options) = 0, "omitted facets stay defaults (options)");
      Assert
        (Aclida_Docgen.Model.Exit_Code_Vectors.Length (D.Root.all.Exit_Codes) = 0,
         "omitted facets stay defaults (exitCodes)");
      Assert
        (Aclida_Docgen.Model.String_Vectors.Length (D.Unknown_Member_Warnings) = 0,
         "a clean document records no tolerated-content warnings");
   end Test_Read_Minimal_Valid_Document;

   procedure Test_Read_Nominal_Envelope_And_Info (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      R : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Nominal_Document);
      D : Aclida_Docgen.Model.Document;
   begin
      Assert (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R), "the nominal full-featured document must parse");
      D := Aclida_Docgen.Json_Reader.Parser_Results.Get_Value (R);
      Assert (To_String (D.Opencli_Version) = "0.1", "opencli marker echoed verbatim");
      Assert (To_String (D.Schema_Version) = "aclida-2", "schema marker echoed verbatim");
      Assert (To_String (D.Title) = "myapp", "info.title consumed");
      Assert (To_String (D.Summary) = "Test application", "info.summary consumed");
      Assert (To_String (D.Version) = "1.2.0", "info.version consumed");
      Assert (D.Env_Prefix_Present, "info.x-aclida-env-prefix recorded as PRESENT");
   end Test_Read_Nominal_Envelope_And_Info;

   procedure Test_Read_Nominal_Tree_Registration_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      R     : constant Aclida_Docgen.Json_Reader.Parser_Results.Result :=
        Aclida_Docgen.Json_Reader.Read (Nominal_Document);
      D     : constant Aclida_Docgen.Model.Document := Parsed_Document (R);
      Child : Aclida_Docgen.Model.Command_Ptr;
   begin
      Assert
        (Aclida_Docgen.Model.String_Vectors.Element (D.Root.all.Aliases, 1) = "my",
         "command aliases keep registration order (one element: ""my"")");
      Assert (Aclida_Docgen.Model.Option_Vectors.Length (D.Root.all.Options) = 3, "three options decoded");
      Assert
        (To_String (Aclida_Docgen.Model.Option_Vectors.Element (D.Root.all.Options, 1).Name) = "--config"
         and then To_String (Aclida_Docgen.Model.Option_Vectors.Element (D.Root.all.Options, 2).Name) = "--verbose"
         and then To_String (Aclida_Docgen.Model.Option_Vectors.Element (D.Root.all.Options, 3).Name) = "--hidden-opt",
         "options keep dump registration order (hidden option retained in the model)");
      Assert
        (Aclida_Docgen.Model.Argument_Vectors.Length (D.Root.all.Arguments) = 1, "one positional argument decoded");
      Assert
        (Aclida_Docgen.Model.Command_Ptr_Vectors.Length (D.Root.all.Subcommands) = 2,
         "two subcommands decoded (hidden child kept: filtering is the renderer's job)");
      Child := Aclida_Docgen.Model.Command_Ptr_Vectors.Element (D.Root.all.Subcommands, 1);
      Assert (To_String (Child.all.Name) = "install", "first child in registration order");
      Assert (Child.all.Deprecated, "install carries deprecated=True");
      Assert (To_String (Child.all.Deprecation_Message) = "Use install-v2 instead", "deprecationMessage decoded");
      Assert
        (To_String (Aclida_Docgen.Model.Option_Vectors.Element (Child.all.Options, 1).Category_Name) = "Output options",
         "option x-aclida-category.name decoded for grouping");
      --  Phase 6 adjudication: the category assertion above belongs to
      --  install's --target option and must run BEFORE Child is reassigned
      --  to hidden-cmd (which carries no options in the fixture; the draft
      --  read past the vector end and raised Constraint_Error).
      Child := Aclida_Docgen.Model.Command_Ptr_Vectors.Element (D.Root.all.Subcommands, 2);
      Assert
        (To_String (Child.all.Name) = "hidden-cmd" and then Child.all.Hidden, "second child kept with Hidden=True");
   end Test_Read_Nominal_Tree_Registration_Order;

   procedure Test_Read_Nominal_Facets_Env_Exit_Codes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      R      : constant Aclida_Docgen.Json_Reader.Parser_Results.Result :=
        Aclida_Docgen.Json_Reader.Read (Nominal_Document);
      D      : constant Aclida_Docgen.Model.Document := Parsed_Document (R);
      Option : Aclida_Docgen.Model.Option_Node;
      Code_1 : Aclida_Docgen.Model.Exit_Code_Node;
      Code_2 : Aclida_Docgen.Model.Exit_Code_Node;
      Arg_1  : Aclida_Docgen.Model.Argument_Node;
   begin
      Option := Aclida_Docgen.Model.Option_Vectors.Element (D.Root.all.Options, 1);
      Assert (Option.Required, "options[].required decoded");
      Assert (Option.Has_Value, "the value holder marks the option Has_Value");
      Assert (Option.Value_Max = 1, "holder arity maximum decoded (1 = single value)");
      Assert (To_String (Option.Default_Value) = "app.toml", "x-aclida-default verbatim");
      Assert (Option.Has_Env, "x-aclida-env recorded as PRESENT");
      Assert
        (To_String (Option.Env_Name) = "MyApp_Effective_Config",
         "env name carried VERBATIM (mixed case preserved; REQ-MAN-007 forbids re-derivation)");
      Assert (Option.Env_Allow_Empty, "x-aclida-env-allow-empty decoded");
      Assert (Option.Sensitive, "x-aclida-sensitive decoded");
      Option := Aclida_Docgen.Model.Option_Vectors.Element (D.Root.all.Options, 2);
      Assert
        (not Option.Has_Value and then not Option.Has_Env,
         "omitted facets leave the documented defaults (flag option)");

      Arg_1 := Aclida_Docgen.Model.Argument_Vectors.Element (D.Root.all.Arguments, 1);
      Assert
        (not Arg_1.Required and then Arg_1.Arity_Min = 0 and then Arg_1.Arity_Max = 8,
         "positional arity decoded (0..8: variadic)");

      Assert
        (Aclida_Docgen.Model.Exit_Code_Vectors.Length (D.Root.all.Exit_Codes) = 2, "two declared exit codes decoded");
      Code_1 := Aclida_Docgen.Model.Exit_Code_Vectors.Element (D.Root.all.Exit_Codes, 1);
      Code_2 := Aclida_Docgen.Model.Exit_Code_Vectors.Element (D.Root.all.Exit_Codes, 2);
      Assert
        (Code_1.Code = 0 and then To_String (Code_1.Description) = "Install completed",
         "exitCodes[0] (code, description) pair decoded in declaration order");
      Assert
        (Code_2.Code = 65 and then To_String (Code_2.Description) = "Target not found",
         "exitCodes[1] (code, description) pair decoded in declaration order");

      --  ADR-0033 §3: no roll-up in the dump; the reader derives the env
      --  names from the per-object x-aclida-env facets (a standalone entry
      --  is not an option binding).
      Assert
        (Aclida_Docgen.Model.String_Vectors.Length (D.Root.all.Env_Names) = 1,
         "the env names are derived from the options' x-aclida-env");
      Assert
        (Aclida_Docgen.Model.String_Vectors.Element (D.Root.all.Env_Names, 1) = "MyApp_Effective_Config",
         "derived env name verbatim");
      Assert
        (Aclida_Docgen.Model.Environment_Vectors.Length (D.Root.all.Environments) = 1
         and then To_String (D.Root.all.Environments.First_Element.Name) = "MYAPP_STANDALONE",
         "the standalone entry is read on its node");
   end Test_Read_Nominal_Facets_Env_Exit_Codes;

   procedure Test_Read_Nominal_Authors_Facet (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      R : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Nominal_Document);
      D : constant Aclida_Docgen.Model.Document := Parsed_Document (R);
   begin
      Assert
        (Aclida_Docgen.Model.String_Vectors.Length (D.Authors) = 2, "two authors decoded from info.x-aclida-authors");
      Assert
        (Aclida_Docgen.Model.String_Vectors.Element (D.Authors, 1) = "Ada Lovelace",
         "authors keep registration order (first)");
      Assert
        (Aclida_Docgen.Model.String_Vectors.Element (D.Authors, 2) = "Grace Hopper",
         "authors keep registration order (second)");
   end Test_Read_Nominal_Authors_Facet;

   --  examples[]: {command, description} objects and plain OpenCLI 0.1
   --  strings, declaration order (REQ-IRJSON-016).
   procedure Test_Read_Examples_Facet (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"", ""x-aclida-examples"": ["
        & " { ""command"": ""x run"", ""description"": ""Run it"" },"
        & " ""x stop"" ] }"
        & NL
        & "}"
        & NL;
      R   : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
   begin
      Assert (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R), "examples member accepted");
      declare
         D : constant Aclida_Docgen.Model.Document := Aclida_Docgen.Json_Reader.Parser_Results.Get_Value (R);
         E : Aclida_Docgen.Model.Example_Node;
      begin
         Assert (Aclida_Docgen.Model.Example_Vectors.Length (D.Root.all.Examples) = 2, "two examples decoded");
         E := Aclida_Docgen.Model.Example_Vectors.Element (D.Root.all.Examples, 1);
         Assert
           (To_String (E.Command) = "x run" and then To_String (E.Description) = "Run it",
            "object form: command and description");
         E := Aclida_Docgen.Model.Example_Vectors.Element (D.Root.all.Examples, 2);
         Assert
           (To_String (E.Command) = "x stop" and then To_String (E.Description) = "",
            "string form: command only, second in order");
      end;
   end Test_Read_Examples_Facet;

   procedure Test_Read_Inheritable_Facet (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"", ""options"": ["
        & " { ""name"": ""--shared"", ""recursive"": true },"
        & " { ""name"": ""--root-only"" },"
        & " { ""name"": ""--explicit"", ""recursive"": false } ] }"
        & NL
        & "}"
        & NL;
      R   : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
   begin
      Assert (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R), "base ""recursive"" accepted");
      declare
         D : constant Aclida_Docgen.Model.Document := Aclida_Docgen.Json_Reader.Parser_Results.Get_Value (R);
      begin
         Assert
           (Aclida_Docgen.Model.Option_Vectors.Element (D.Root.all.Options, 1).Inheritable,
            """recursive"": true makes the option inheritable");
         Assert
           (not Aclida_Docgen.Model.Option_Vectors.Element (D.Root.all.Options, 2).Inheritable,
            "an absent ""recursive"" is the base default false (ADR-0033 §4)");
         Assert
           (not Aclida_Docgen.Model.Option_Vectors.Element (D.Root.all.Options, 3).Inheritable,
            """recursive"": false is kept");
         Assert (D.Unknown_Member_Warnings.Is_Empty, """recursive"" is a known base member");
      end;
   end Test_Read_Inheritable_Facet;

   procedure Test_Read_Optional_Value_Holder_Members (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        Value_Surface_Document
          ("    { ""name"": ""--color"", ""description"": ""Colourise"", "
           & Holder ("WHEN", Required => False, Max => 1, Extra => ", ""x-aclida-implicit-value"": ""always""")
           & " },"
           & NL
           & "    { ""name"": ""--tags"", ""x-aclida-occurrences"": ""repeatable"", "
           & Holder ("TAGS", Required => False, Max => 3, Extra => ", ""x-aclida-implicit-value"": ""a b""")
           & " }");
      R   : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
   begin
      Assert
        (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R),
         "REQ-MAN-010: a holder carrying ""required"": false and x-aclida-implicit-value reads successfully");
      declare
         D     : constant Aclida_Docgen.Model.Document := Aclida_Docgen.Json_Reader.Parser_Results.Get_Value (R);
         Color : constant Aclida_Docgen.Model.Option_Node := D.Root.all.Options.Element (1);
         Tags  : constant Aclida_Docgen.Model.Option_Node := D.Root.all.Options.Element (2);
      begin
         Assert (Color.Has_Value, "REQ-MAN-010: an optional-value option still carries its value holder");
         Assert (Color.Value_Optional, "REQ-MAN-010: holder ""required"": false sets Value_Optional");
         Assert
           (To_String (Color.Placeholder) = "WHEN" and then Color.Value_Max = 1,
            "REQ-MAN-010: the holder name and per-occurrence arity are read as before");
         Assert
           (To_String (Color.Implicit_Value) = "always",
            "REQ-MAN-010: x-aclida-implicit-value is read verbatim into Implicit_Value");
         Assert
           (not Color.Required,
            "REQ-MAN-010: the holder ""required"" member never leaks into the option-level Required");
         Assert
           (Tags.Value_Optional and then Tags.Value_Max = 3 and then To_String (Tags.Implicit_Value) = "a b",
            "REQ-MAN-010: a variadic optional-value holder keeps its arity and its implicit display string");
         Assert
           (Aclida_Docgen.Model.String_Vectors.Length (D.Unknown_Member_Warnings) = 0,
            "REQ-MAN-010: the holder members are accepted members, not tolerated content (no warning)");
         Assert
           (D.Root.all.Unknown_X_Count = 0,
            "REQ-MAN-010: x-aclida-implicit-value is a known member (not counted as unknown x content)");
      end;
   end Test_Read_Optional_Value_Holder_Members;

   --  ADR-0043 D16d: a declared empty implicit value is emitted as "" and is read back
   --  as an empty display string; the option stays an optional value.
   procedure Test_Read_Empty_Implicit_Value_Holder (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, ADR-0043 D16d (no requirement cited by the legacy test)
      pragma Unreferenced (T);
      Doc : constant String :=
        Value_Surface_Document
          ("    { ""name"": ""--bare"", "
           & Holder ("WHEN", Required => False, Max => 1, Extra => ", ""x-aclida-implicit-value"": """"")
           & " }");
      R   : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
   begin
      Assert
        (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R),
         "D16d: a holder with required false and an empty x-aclida-implicit-value reads successfully");
      declare
         D    : constant Aclida_Docgen.Model.Document := Aclida_Docgen.Json_Reader.Parser_Results.Get_Value (R);
         Bare : constant Aclida_Docgen.Model.Option_Node := D.Root.all.Options.Element (1);
      begin
         Assert (Bare.Value_Optional, "D16d: holder required false sets Value_Optional");
         Assert (To_String (Bare.Implicit_Value) = "", "D16d: an empty x-aclida-implicit-value is read as empty");
      end;
   end Test_Read_Empty_Implicit_Value_Holder;

   procedure Test_Read_Delimiter_Holder_Members (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        Value_Surface_Document
          ("    { ""name"": ""--exclude"", "
           & Holder
               ("EXCLUDE",
                Required => True,
                Max      => 65535,
                Extra    => ", ""x-aclida-delimiter"": "","", ""x-aclida-delimiter-alternatives"": ["";""]")
           & " },"
           & NL
           & "    { ""name"": ""--no-section"", ""x-aclida-occurrences"": ""repeatable"", "
           & Holder ("NO_SECTION", Required => True, Max => 65535, Extra => ", ""x-aclida-delimiter"": "",""")
           & " },"
           & NL
           & "    { ""name"": ""--tag"", "
           & Holder
               ("TAG",
                Required => True,
                Max      => 65535,
                Extra    =>
                  ", ""x-aclida-delimiter"": "","", ""x-aclida-delimiter-alternatives"": ["";"", "":""],"
                  & " ""x-aclida-word-capture"": ""variadic""")
           & " }");
      R   : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
   begin
      Assert
        (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R),
         "REQ-MAN-010: holders carrying the delimiter and word-capture members read successfully");
      declare
         D       : constant Aclida_Docgen.Model.Document := Aclida_Docgen.Json_Reader.Parser_Results.Get_Value (R);
         Exclude : constant Aclida_Docgen.Model.Option_Node := D.Root.all.Options.Element (1);
         Section : constant Aclida_Docgen.Model.Option_Node := D.Root.all.Options.Element (2);
         Tag     : constant Aclida_Docgen.Model.Option_Node := D.Root.all.Options.Element (3);
      begin
         Assert
           (To_String (Exclude.Delimiters) = ",;",
            "REQ-MAN-010: Delimiters holds the canonical x-aclida-delimiter then the alternatives (got """
            & To_String (Exclude.Delimiters)
            & """)");
         Assert (not Exclude.Value_Optional, "REQ-MAN-010: a holder with ""required"": true is not an optional value");
         Assert
           (not Exclude.Word_Capture_Variadic,
            "REQ-MAN-010: an absent x-aclida-word-capture is the default One_Word mode");
         Assert
           (To_String (Section.Delimiters) = ",",
            "REQ-MAN-010: without alternatives, Delimiters holds the canonical delimiter alone");
         Assert
           (To_String (Tag.Delimiters) = ",;:",
            "REQ-MAN-010: the alternatives keep their declaration order after the canonical delimiter");
         Assert
           (Tag.Word_Capture_Variadic, "REQ-MAN-010: x-aclida-word-capture ""variadic"" sets Word_Capture_Variadic");
         Assert
           (Aclida_Docgen.Model.String_Vectors.Length (D.Unknown_Member_Warnings) = 0,
            "REQ-MAN-010: the delimiter members are accepted members, not tolerated content (no warning)");
         Assert
           (D.Root.all.Unknown_X_Count = 0,
            "REQ-MAN-010: the delimiter / word-capture members are known (not counted as unknown x content)");
      end;
   end Test_Read_Delimiter_Holder_Members;

   procedure Test_Read_Value_Surface_Absent_Leaves_Defaults (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        Value_Surface_Document
          ("    { ""name"": ""--level"", "
           & Holder ("LEVEL", Required => True, Max => 1)
           & " },"
           & NL
           & "    { ""name"": ""--quiet"" }",
           "{ ""name"": ""X_HOME"", ""description"": ""Home"" }");
      R   : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
   begin
      Assert (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R), "REQ-MAN-010 AC-4: a plain document reads");
      declare
         D     : constant Aclida_Docgen.Model.Document := Aclida_Docgen.Json_Reader.Parser_Results.Get_Value (R);
         Level : constant Aclida_Docgen.Model.Option_Node := D.Root.all.Options.Element (1);
         Quiet : constant Aclida_Docgen.Model.Option_Node := D.Root.all.Options.Element (2);
         Env   : constant Aclida_Docgen.Model.Environment_Node := D.Root.all.Environments.Element (1);
      begin
         Assert
           (Level.Has_Value
            and then not Level.Value_Optional
            and then Length (Level.Delimiters) = 0
            and then Length (Level.Implicit_Value) = 0
            and then not Level.Word_Capture_Variadic
            and then Length (Level.Default_Hint) = 0,
            "REQ-MAN-010 AC-4: a ""required"": true holder without the new members leaves every facet default");
         Assert
           (not Quiet.Value_Optional and then Length (Quiet.Delimiters) = 0 and then Length (Quiet.Default_Hint) = 0,
            "REQ-MAN-010 AC-4: a flag without the new members leaves every facet default");
         Assert
           (Length (Env.Default_Hint) = 0,
            "REQ-MAN-010 AC-4: an environment entry without x-aclida-default-hint has no hint");
      end;
   end Test_Read_Value_Surface_Absent_Leaves_Defaults;

   procedure Test_Read_Default_Hint_On_Option_Flag_And_Environment (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        Value_Surface_Document
          ("    { ""name"": ""--source"", "
           & Holder ("SOURCE", Required => True, Max => 1)
           & ", ""x-aclida-default-hint"": ""<title> <version>"" },"
           & NL
           & "    { ""name"": ""--fast"", ""x-aclida-default-hint"": ""auto-detected"" }",
           "{ ""name"": ""X_MANUAL"", ""description"": ""Manual"", ""defaultHint"": ""<title>"" }");
      R   : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
   begin
      Assert
        (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R),
         "REQ-MAN-010: x-aclida-default-hint on option, flag and environment objects reads successfully");
      declare
         D      : constant Aclida_Docgen.Model.Document := Aclida_Docgen.Json_Reader.Parser_Results.Get_Value (R);
         Source : constant Aclida_Docgen.Model.Option_Node := D.Root.all.Options.Element (1);
         Fast   : constant Aclida_Docgen.Model.Option_Node := D.Root.all.Options.Element (2);
         Env    : constant Aclida_Docgen.Model.Environment_Node := D.Root.all.Environments.Element (1);
      begin
         Assert
           (To_String (Source.Default_Hint) = "<title> <version>",
            "REQ-MAN-010: option x-aclida-default-hint read verbatim into Default_Hint");
         Assert
           (Length (Source.Default_Value) = 0,
            "REQ-MAN-010: the hint is not a default value (Default_Value stays empty)");
         Assert
           (To_String (Fast.Default_Hint) = "auto-detected",
            "REQ-MAN-010: flag x-aclida-default-hint read verbatim into Default_Hint");
         Assert
           (To_String (Env.Default_Hint) = "<title>",
            "REQ-MAN-010: environment defaultHint read verbatim into Environment_Node.Default_Hint");
         Assert (Length (Env.Default) = 0, "REQ-MAN-010: the environment hint is not its Default");
         Assert
           (Aclida_Docgen.Model.String_Vectors.Length (D.Unknown_Member_Warnings) = 0,
            "REQ-MAN-010: x-aclida-default-hint is an accepted member, not tolerated content (no warning)");
         Assert
           (D.Root.all.Unknown_X_Count = 0,
            "REQ-MAN-010: x-aclida-default-hint is known (not counted as unknown x content)");
      end;
   end Test_Read_Default_Hint_On_Option_Flag_And_Environment;

   procedure Test_Read_Aclida2_Value_Shapes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{ ""opencli"": ""0.1"", ""schema"": ""aclida-2"", ""info"": { ""title"": ""x"", ""version"": """" },"
        & NL
        & " ""command"": { ""name"": ""x"", ""options"": ["
        & NL
        & "  { ""name"": ""--empty"", ""arguments"": [ { ""name"": ""EMPTY"", ""required"": true,"
        & " ""arity"": { ""minimum"": 1, ""maximum"": 1 } } ], ""x-aclida-default"": """" },"
        & NL
        & "  { ""name"": ""--tags"", ""arguments"": [ { ""name"": ""TAGS"", ""required"": true,"
        & " ""arity"": { ""minimum"": 1 }, ""acceptedValues"": [ ""a"", ""b"" ],"
        & " ""x-aclida-type"": { ""kind"": ""string"", ""allowedValues"": [ ""a"", ""b"" ], ""nonEmpty"": true } } ],"
        & " ""x-aclida-default"": [ ""a"", ""b"" ], ""x-aclida-completion-hint"": ""file_path"","
        & " ""x-aclida-completion-provider"": true },"
        & NL
        & "  { ""name"": ""--version"", ""x-aclida-builtin"": true }"
        & NL
        & " ],"
        & NL
        & " ""arguments"": [ { ""name"": ""item"" } ],"
        & NL
        & " ""commands"": [ { ""name"": ""d"", ""x-aclida-parsing-mode"": ""direct"" },"
        & " { ""name"": ""t"", ""x-aclida-parsing-mode"": ""topic"" },"
        & " { ""name"": ""w"", ""x-aclida-parsing-mode"": ""weird"" } ] } }"
        & NL;
      R   : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
   begin
      Assert (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R), "the aclida-2 value shapes read");
      declare
         D       : constant Aclida_Docgen.Model.Document := Aclida_Docgen.Json_Reader.Parser_Results.Get_Value (R);
         Empty   : constant Aclida_Docgen.Model.Option_Node := D.Root.all.Options.Element (1);
         Tags    : constant Aclida_Docgen.Model.Option_Node := D.Root.all.Options.Element (2);
         Version : constant Aclida_Docgen.Model.Option_Node := D.Root.all.Options.Element (3);
         Item    : constant Aclida_Docgen.Model.Argument_Node := D.Root.all.Arguments.Element (1);
      begin
         Assert
           (Empty.Default_Values.Length = 1 and then Length (Empty.Default_Value) = 0,
            """"" is an explicit empty default (one value)");
         Assert
           (Tags.Default_Values.Length = 2
            and then To_String (Tags.Default_Value) = "a"
            and then To_String (Tags.Default_Values.Last_Element) = "b",
            "an array default keeps every value, the first is the rendered one");
         Assert (Tags.Value_Max = Natural'Last, "an arity without maximum is unbounded");
         Assert (Empty.Value_Max = 1, "a bounded maximum is kept");
         Assert
           (Tags.Accepted_Values.Length = 2 and then To_String (Tags.Value_Type.Kind) = "string",
            "acceptedValues and x-aclida-type on the holder");
         Assert
           (To_String (Tags.Completion_Hint) = "file_path" and then Tags.Completion_Provider,
            "x-aclida-completion-hint / -provider are read");
         Assert (Version.Builtin and then not Version.Inheritable, "x-aclida-builtin; no recursive = not inherited");
         Assert (Item.Arity_Min = 1 and then Item.Arity_Max = 1, "an absent arity object is the base default {1, 1}");
         Assert (D.Root.all.Subcommands.Element (1).all.Mode_Is_Direct, "direct mode");
         Assert (D.Root.all.Subcommands.Element (2).all.Mode_Is_Topic, "topic mode");
         Assert
           (not D.Root.all.Subcommands.Element (3).all.Mode_Is_Direct
            and then not D.Root.all.Subcommands.Element (3).all.Mode_Is_Topic
            and then not D.Root.all.Subcommands.Element (3).all.Mode_Is_Hybrid,
            "an unknown parsing mode is read as normal");
         Assert (D.Unknown_Member_Warnings.Length = 1, "... with one warning (tolerated content)");
         Assert
           (Text_Contains (To_String (D.Unknown_Member_Warnings.First_Element), "x-aclida-parsing-mode"),
            "the warning names the facet path");
      end;
   end Test_Read_Aclida2_Value_Shapes;

   ---------------------------------------------------------------------------
   --  Test case group: Tolerance policy (tech spec §3.5)
   ---------------------------------------------------------------------------

   type Tolerance_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Tolerance_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Tolerance_Test_Case);

   --  @relation(REQ-MAN-001)
   procedure Test_Unknown_X_Member_Silently_Tolerated (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Unknown_Non_X_Member_Tolerated_With_Warning (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Duplicate_Key_Last_Wins_With_Warning (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-009)
   --  @relation(FUNC-MKDN-008)
   procedure Test_Occurrences_Facet_Parsed (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   --  @relation(REQ-MAN-009)
   procedure Test_Unknown_Occurrences_Value_Tolerated_With_Warning (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-009)
   procedure Test_Occurrences_Wrong_Type_Is_Invalid_Dump (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Tolerance_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Unknown-Member Tolerance Policy (tech spec section 3.5)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Tolerance_Test_Case) is
   begin
      Register_Routine
        (T, Test_Unknown_X_Member_Silently_Tolerated'Access, "Unknown x-aclida-* members tolerated silently + counted");
      Register_Routine
        (T,
         Test_Unknown_Non_X_Member_Tolerated_With_Warning'Access,
         "Unknown non-x member tolerated with an Unknown_Member_Warnings entry");
      Register_Routine
        (T, Test_Duplicate_Key_Last_Wins_With_Warning'Access, "Duplicate keys: last value wins + warning entry");
      Register_Routine
        (T,
         Test_Occurrences_Facet_Parsed'Access,
         "x-aclida-occurrences repeatable/last-wins/absent map to the policy field");
      Register_Routine
        (T,
         Test_Unknown_Occurrences_Value_Tolerated_With_Warning'Access,
         "Unknown x-aclida-occurrences value: read as Single + warning entry");
      Register_Routine
        (T, Test_Occurrences_Wrong_Type_Is_Invalid_Dump'Access, "Non-string x-aclida-occurrences is an invalid dump");
   end Register_Tests;

   procedure Test_Unknown_X_Member_Silently_Tolerated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"", ""x-aclida-info-extra"": 7 },"
        & NL
        & "  ""command"": { ""name"": ""x"", ""x-aclida-future-facet"": [1, 2, 3] }"
        & NL
        & "}"
        & NL;
      R   : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
      D   : constant Aclida_Docgen.Model.Document := Parsed_Document (R);
   begin
      Assert
        (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R),
         "unknown x-aclida-* members (info + command) are tolerated");
      Assert
        (Aclida_Docgen.Model.String_Vectors.Length (D.Unknown_Member_Warnings) = 0,
         "the extension namespace is open: unknown x members produce NO warning");
      Assert (D.Root.all.Unknown_X_Count = 1, "unknown x members under a command node are counted for --verbose");
   end Test_Unknown_X_Member_Silently_Tolerated;

   procedure Test_Unknown_Non_X_Member_Tolerated_With_Warning (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"", ""rootExtraOfTomorrow"": true }"
        & NL
        & "}"
        & NL;
      R   : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
      D   : constant Aclida_Docgen.Model.Document := Parsed_Document (R);
   begin
      Assert
        (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R),
         "unknown non-x members inside known objects are tolerated, never fatal");
      Assert
        (Aclida_Docgen.Model.String_Vectors.Length (D.Unknown_Member_Warnings) = 1,
         "schema drift must be observable: exactly one warning recorded");
      Assert
        (Aclida_Docgen.Model.String_Vectors.Element (D.Unknown_Member_Warnings, 1) /= "",
         "warning carries the ""unknown member at <path>"" observation for --verbose");
   end Test_Unknown_Non_X_Member_Tolerated_With_Warning;

   procedure Test_Duplicate_Key_Last_Wins_With_Warning (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"", ""description"": ""first"","
        & " ""description"": ""second"" }"
        & NL
        & "}"
        & NL;
      R   : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
      D   : constant Aclida_Docgen.Model.Document := Parsed_Document (R);
   begin
      Assert
        (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R),
         "duplicate keys never abort the read (single-emitter producers)");
      Assert (To_String (D.Root.all.Description) = "second", "duplicate keys: LAST value wins");
      Assert
        (Aclida_Docgen.Model.String_Vectors.Length (D.Unknown_Member_Warnings) >= 1,
         "duplicate-key discipline stays observable via a warnings entry");
   end Test_Duplicate_Key_Last_Wins_With_Warning;

   --  One-command document whose options array holds Options_Text
   --  (occurrence-policy corpus, ADR-0029 / REQ-IRJSON-014).
   function Occurrences_Document (Options_Text : String) return String
   is ("{"
       & NL
       & "  ""opencli"": ""0.1"","
       & NL
       & "  ""schema"": ""aclida-2"","
       & NL
       & "  ""info"": { ""title"": ""x"" },"
       & NL
       & "  ""command"": { ""name"": ""x"", ""options"": ["
       & Options_Text
       & "] }"
       & NL
       & "}"
       & NL);

   procedure Test_Occurrences_Facet_Parsed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      use type Aclida_Docgen.Model.Occurrence_Policy;
      Doc : constant String :=
        Occurrences_Document
          ("{ ""name"": ""--tag"", ""x-aclida-occurrences"": ""repeatable"" },"
           & " { ""name"": ""--mode"", ""x-aclida-occurrences"": ""last-wins"" },"
           & " { ""name"": ""--plain"" }");
      R   : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
   begin
      Assert
        (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R),
         "a document carrying x-aclida-occurrences facets reads successfully");
      declare
         D    : constant Aclida_Docgen.Model.Document := Aclida_Docgen.Json_Reader.Parser_Results.Get_Value (R);
         Opts : Aclida_Docgen.Model.Option_Vectors.Vector renames D.Root.all.Options;
      begin
         Assert (Aclida_Docgen.Model.Option_Vectors.Length (Opts) = 3, "three options parsed");
         Assert
           (Opts.Element (1).Occurrences = Aclida_Docgen.Model.Policy_Repeatable,
            "'repeatable' maps to Policy_Repeatable");
         Assert
           (Opts.Element (2).Occurrences = Aclida_Docgen.Model.Policy_Last_Wins,
            "'last-wins' maps to Policy_Last_Wins");
         Assert
           (Opts.Element (3).Occurrences = Aclida_Docgen.Model.Policy_Single,
            "an absent facet leaves the Policy_Single default (emit-when-non-default)");
         Assert
           (Aclida_Docgen.Model.String_Vectors.Length (D.Unknown_Member_Warnings) = 0,
            "known facet values produce no warning");
      end;
   end Test_Occurrences_Facet_Parsed;

   procedure Test_Unknown_Occurrences_Value_Tolerated_With_Warning (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      use type Aclida_Docgen.Model.Occurrence_Policy;
      Doc : constant String :=
        Occurrences_Document ("{ ""name"": ""--tag"", ""x-aclida-occurrences"": ""at-most-twice"" }");
      R   : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
   begin
      Assert
        (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R),
         "an unknown occurrence-policy value is tolerated content, never fatal");
      declare
         D : constant Aclida_Docgen.Model.Document := Aclida_Docgen.Json_Reader.Parser_Results.Get_Value (R);
      begin
         Assert
           (D.Root.all.Options.Element (1).Occurrences = Aclida_Docgen.Model.Policy_Single,
            "an unknown value degrades to Policy_Single (no indicator rendered)");
         Assert
           (Aclida_Docgen.Model.String_Vectors.Length (D.Unknown_Member_Warnings) = 1,
            "the unknown value is observable: exactly one warning recorded");
         Assert
           (Text_Contains
              (To_String (Aclida_Docgen.Model.String_Vectors.Element (D.Unknown_Member_Warnings, 1)),
               "x-aclida-occurrences"),
            "the warning names the facet path for --verbose");
      end;
   end Test_Unknown_Occurrences_Value_Tolerated_With_Warning;

   procedure Test_Occurrences_Wrong_Type_Is_Invalid_Dump (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Invalid_Dump
        (Occurrences_Document ("{ ""name"": ""--tag"", ""x-aclida-occurrences"": true }"),
         "x-aclida-occurrences",
         "a non-string occurrence-policy facet");
   end Test_Occurrences_Wrong_Type_Is_Invalid_Dump;

   ---------------------------------------------------------------------------
   --  Test case group: Escape-identity corpus through Read (tech spec §3.3)
   ---------------------------------------------------------------------------

   type Reader_Escape_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Reader_Escape_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Reader_Escape_Test_Case);

   --  @relation(REQ-MAN-001)
   procedure Test_Read_Short_Escapes_Normalised (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   --  @relation(FUNC-MAN-013)
   procedure Test_Read_Escaped_Backslash_And_Printables (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   --  @relation(FUNC-MKDN-017)
   procedure Test_Read_Unicode_Decoded_UTF8 (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Reader_Escape_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Escape-Identity Corpus through Read (section 3.3)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Reader_Escape_Test_Case) is
   begin
      Register_Routine
        (T, Test_Read_Short_Escapes_Normalised'Access, "Short escapes become LF/HT bytes; CR normalised to LF");
      Register_Routine
        (T,
         Test_Read_Escaped_Backslash_And_Printables'Access,
         "String escapes: \\ -> one backslash; printable escapes pass through");
      Register_Routine
        (T, Test_Read_Unicode_Decoded_UTF8'Access, "caf\u00e9 \ud83d\ude00 -> the decoded UTF-8 bytes (FUNC-MKDN-017)");
   end Register_Tests;

   procedure Test_Read_Short_Escapes_Normalised (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc      : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"", ""description"": ""a\tb\nc\r\nd\f e"""
        & NL
        & "  }"
        & NL
        & "}"
        & NL;
      R        : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
      D        : constant Aclida_Docgen.Model.Document := Parsed_Document (R);
      Expected : constant String := "a" & ASCII.HT & "b" & ASCII.LF & "c" & ASCII.LF & "d" & ASCII.LF & " e";
   begin
      Assert (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R), "short escapes parse");
      Assert
        (To_String (D.Root.all.Description) = Expected,
         "tab -> HT; CR/LF and CRLF -> LF (line-ending normalisation); formfeed -> LF");
   end Test_Read_Short_Escapes_Normalised;

   procedure Test_Read_Escaped_Backslash_And_Printables (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"", ""description"": ""a\\b \u0041 \u002f \/ q\"""" }"
        & NL
        & "}"
        & NL;
      R   : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
      D   : constant Aclida_Docgen.Model.Document := Parsed_Document (R);
   begin
      Assert
        (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R),
         "escaped-literal backslash + printable unicode escapes parse");
      Assert
        (To_String (D.Root.all.Description) = "a\b A / / q""",
         "JSON \\ decodes to ONE backslash (format-neutral UTF-8 core),"
         & " printable escapes pass through, \u002f and \/ both become /,"
         & " and the escaped quote becomes a quote character");
   end Test_Read_Escaped_Backslash_And_Printables;

   procedure Test_Read_Unicode_Decoded_UTF8 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      --  Expected decoded UTF-8 bytes: U+00E9 (C3 A9) and U+1F600 (F0 9F 98 80).
      E_Acute  : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Grinning : constant String :=
        Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#);
      Doc      : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"", ""description"": ""caf\u00e9 \ud83d\ude00"""
        & NL
        & "  }"
        & NL
        & "}"
        & NL;
      R        : constant Aclida_Docgen.Json_Reader.Parser_Results.Result := Aclida_Docgen.Json_Reader.Read (Doc);
      D        : constant Aclida_Docgen.Model.Document := Parsed_Document (R);
   begin
      Assert (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R), "the pinned unicode corpus parses");
      Assert
        (To_String (D.Root.all.Description) = "caf" & E_Acute & " " & Grinning,
         "FUNC-MKDN-017: \u00e9 decodes to its UTF-8 bytes and the surrogate pair"
         & " \ud83d\ude00 folds to the single astral scalar U+1F600's UTF-8 bytes");
      Assert
        (To_String (D.Root.all.Description)'Length = 10,
         "caf (3) + 2-byte scalar + space (1) + 4-byte scalar = 10 bytes");
   end Test_Read_Unicode_Decoded_UTF8;

   ---------------------------------------------------------------------------
   --  Test case group: Malformed corpus
   ---------------------------------------------------------------------------

   type Malformed_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Malformed_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Malformed_Test_Case);

   --  @relation(REQ-MAN-001)
   procedure Test_Malformed_Truncated_At_Top_Level (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Malformed_Not_An_Object (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Malformed_Missing_Schema_Marker (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Malformed_Wrong_Marker_Values (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Malformed_Options_Wrong_Type (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Malformed_Exit_Code_Wrong_Type (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Malformed_Deep_Option_Wrong_Type (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Malformed_Escape_Missing_Hex (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Malformed_Lone_High_Surrogate (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Malformed_Leading_Low_Surrogate (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Malformed_Trailing_Garbage (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Malformed_Raw_Control_Byte_In_String (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-010)
   --  @relation(REQ-IRJSON-018)
   procedure Test_Malformed_Delimiter_Alternative_Not_One_Character (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(REQ-MAN-001)
   procedure Test_Malformed_Unknown_Member_Nested_Too_Deeply (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Malformed_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Malformed Corpus (path-precise K_Invalid_Dump errors)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Malformed_Test_Case) is
   begin
      Register_Routine (T, Test_Malformed_Truncated_At_Top_Level'Access, "Truncated JSON at the top level");
      Register_Routine (T, Test_Malformed_Not_An_Object'Access, "Document whose root is not an object");
      Register_Routine (T, Test_Malformed_Missing_Schema_Marker'Access, "Envelope gate: missing schema marker");
      Register_Routine
        (T, Test_Malformed_Wrong_Marker_Values'Access, "Envelope gate: wrong opencli/schema marker values");
      Register_Routine (T, Test_Malformed_Options_Wrong_Type'Access, "options as a string (wrong-typed known member)");
      Register_Routine (T, Test_Malformed_Exit_Code_Wrong_Type'Access, "exitCodes[].code as a string");
      Register_Routine
        (T, Test_Malformed_Deep_Option_Wrong_Type'Access, "wrong type nested at $.command.commands[1].options[0]");
      Register_Routine (T, Test_Malformed_Escape_Missing_Hex'Access, "\u escape with missing hex digits");
      Register_Routine
        (T, Test_Malformed_Lone_High_Surrogate'Access, "lone high surrogate (no following low) rejected");
      Register_Routine (T, Test_Malformed_Leading_Low_Surrogate'Access, "leading low surrogate rejected");
      Register_Routine (T, Test_Malformed_Trailing_Garbage'Access, "trailing garbage after the top-level object");
      Register_Routine
        (T,
         Test_Malformed_Raw_Control_Byte_In_String'Access,
         "raw control byte inside a JSON string is a reader-level error");
      Register_Routine
        (T,
         Test_Malformed_Delimiter_Alternative_Not_One_Character'Access,
         "x-aclida-delimiter-alternatives entry of more (or less) than one character");
      Register_Routine
        (T,
         Test_Malformed_Unknown_Member_Nested_Too_Deeply'Access,
         "unknown member nested deeper than the skip bound fails cleanly (no stack exhaustion)");
   end Register_Tests;

   procedure Test_Malformed_Truncated_At_Top_Level (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      E : Aclida_Docgen.Errors.Error_Record;
   begin
      E := Expect_Failure ("{" & NL & "  ""opencli"": ""0.1"",");
      Assert (E.Byte_Position > 0, "truncation is exactly where the byte position is feasible (position recorded)");
   end Test_Malformed_Truncated_At_Top_Level;

   procedure Test_Malformed_Not_An_Object (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert_Invalid_Dump ("[1, 2]", "$", "root must be the envelope object");
      Assert_Invalid_Dump ("""a string document""", "$", "a bare string is not a dump");
      Assert_Invalid_Dump ("", "$", "the empty document is not a dump");
   end Test_Malformed_Not_An_Object;

   procedure Test_Malformed_Unknown_Member_Nested_Too_Deeply (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      use Ada.Strings.Fixed;

      --  The minimal document whose root command carries an unknown member
      --  made of Depth nested arrays.
      function With_Nested_Member (Depth : Natural) return String
      is ("{"
          & NL
          & "  ""opencli"": ""0.1"","
          & NL
          & "  ""schema"": ""aclida-2"","
          & NL
          & "  ""info"": { ""title"": ""min"", ""summary"": ""Minimal app"" },"
          & NL
          & "  ""command"": {"
          & NL
          & "    ""name"": ""min"","
          & NL
          & "    ""x-aclida-nested"": "
          & Depth * '['
          & Depth * ']'
          & NL
          & "  }"
          & NL
          & "}"
          & NL);

      R : constant Aclida_Docgen.Json_Reader.Parser_Results.Result :=
        Aclida_Docgen.Json_Reader.Read (With_Nested_Member (200));
   begin
      Assert
        (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (R),
         "an unknown member nested within the skip bound is still tolerated");
      Assert_Invalid_Dump
        (With_Nested_Member (100_000), "$.command", "deep nesting is a K_Invalid_Dump, never a Storage_Error");
   end Test_Malformed_Unknown_Member_Nested_Too_Deeply;

   procedure Test_Malformed_Missing_Schema_Marker (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"" }"
        & NL
        & "}"
        & NL;
   begin
      Assert_Invalid_Dump (Doc, "$", "missing schema marker is an envelope violation");
   end Test_Malformed_Missing_Schema_Marker;

   procedure Test_Malformed_Wrong_Marker_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Wrong_Opencli : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.2"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"" }"
        & NL
        & "}"
        & NL;
      Wrong_Schema  : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-3"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"" }"
        & NL
        & "}"
        & NL;
   begin
      Assert_Invalid_Dump (Wrong_Opencli, "$", "an opencli marker of any other value is rejected");
      Assert_Invalid_Dump (Wrong_Schema, "$", "a schema marker of any other value is rejected");
      --  The retired aclida-1 dialect (ADR-0033): rejected with a message
      --  naming the regeneration it needs.
      declare
         Retired : constant String :=
           "{ ""opencli"": ""0.1"", ""schema"": ""aclida-1"", ""info"": { ""title"": ""x"" },"
           & " ""command"": { ""name"": ""x"", ""subcommands"": [] } }"
           & NL;
         E       : constant Aclida_Docgen.Errors.Error_Record := Expect_Failure (Retired);
         M       : constant String := Aclida_Docgen.Errors.Message_Image (E);
      begin
         Assert
           (Text_Contains (Aclida_Docgen.Errors.Path_Image (E), "$.schema"),
            "the aclida-1 rejection is pinned on the schema marker");
         Assert
           (Text_Contains (M, """aclida-1""")
            and then Text_Contains (M, """aclida-2""")
            and then Text_Contains (M, "retired"),
            "the aclida-1 rejection names the retired and the expected markers: " & M);
      end;
   end Test_Malformed_Wrong_Marker_Values;

   procedure Test_Malformed_Options_Wrong_Type (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"", ""options"": ""x"" }"
        & NL
        & "}"
        & NL;
   begin
      Assert_Invalid_Dump (Doc, "$.command.options", "wrong-typed known member options");
   end Test_Malformed_Options_Wrong_Type;

   procedure Test_Malformed_Exit_Code_Wrong_Type (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"", ""exitCodes"": [ { ""code"": ""0"" } ] }"
        & NL
        & "}"
        & NL;
   begin
      Assert_Invalid_Dump (Doc, "$.command.exitCodes[0].code", "exit code must be a number, not a string");
   end Test_Malformed_Exit_Code_Wrong_Type;

   procedure Test_Malformed_Deep_Option_Wrong_Type (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      First : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"", ""commands"": ["
        & NL
        & "    { ""name"": ""good"" },"
        & NL
        & "    { ""name"": ""bad"", ""options"": [ { ""name"": 42 } ] }"
        & NL
        & "  ] }"
        & NL
        & "}"
        & NL;
   begin
      Assert_Invalid_Dump
        (First, "$.command.commands[1].options[0].name", "the tech spec's path style, pinned at option level");
   end Test_Malformed_Deep_Option_Wrong_Type;

   procedure Test_Malformed_Escape_Missing_Hex (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""co\u"" }"
        & NL
        & "}"
        & NL;
   begin
      Assert_Invalid_Dump (Doc, "$.command.name", "a \u escape without hex digits is malformed JSON");
   end Test_Malformed_Escape_Missing_Hex;

   procedure Test_Malformed_Lone_High_Surrogate (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""a\uD83Db"" }"
        & NL
        & "}"
        & NL;
   begin
      Assert_Invalid_Dump
        (Doc, "$.command.name", "high surrogate without a following low surrogate is a schema violation");
   end Test_Malformed_Lone_High_Surrogate;

   procedure Test_Malformed_Leading_Low_Surrogate (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"", ""description"": ""abc\uDE00"" }"
        & NL
        & "}"
        & NL;
   begin
      Assert_Invalid_Dump
        (Doc, "$.command.description", "a leading low surrogate without a high is a schema violation");
   end Test_Malformed_Leading_Low_Surrogate;

   procedure Test_Malformed_Trailing_Garbage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""x"" }"
        & NL
        & "}"
        & NL
        & "extra"
        & NL;
   begin
      Assert_Invalid_Dump (Doc, "$", "content after the top-level object is malformed");
   end Test_Malformed_Trailing_Garbage;

   procedure Test_Malformed_Raw_Control_Byte_In_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Doc : constant String :=
        "{"
        & NL
        & "  ""opencli"": ""0.1"","
        & NL
        & "  ""schema"": ""aclida-2"","
        & NL
        & "  ""info"": { ""title"": ""x"" },"
        & NL
        & "  ""command"": { ""name"": ""a"
        & [1 => ASCII.BEL]
        & "b"" }"
        & NL
        & "}"
        & NL;
   begin
      Assert_Invalid_Dump
        (Doc,
         "$.command.name",
         "raw bytes < 0x20 inside a JSON string are a reader-level JSON error"
         & " (the input contract is pure-ASCII printable per REQ-IRJSON-009)");
   end Test_Malformed_Raw_Control_Byte_In_String;

   procedure Test_Malformed_Delimiter_Alternative_Not_One_Character (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);

      function Doc (Alternatives : String) return String
      is (Value_Surface_Document
            ("    { ""name"": ""--exclude"", "
             & Holder
                 ("EXCLUDE",
                  Required => True,
                  Max      => 65535,
                  Extra    => ", ""x-aclida-delimiter"": "","", ""x-aclida-delimiter-alternatives"": " & Alternatives)
             & " }"));
   begin
      Assert
        (Aclida_Docgen.Json_Reader.Parser_Results.Is_Success (Aclida_Docgen.Json_Reader.Read (Doc ("["";""]"))),
         "REQ-MAN-010: control case, one-character alternatives read successfully");
      Assert_Invalid_Dump
        (Doc ("["";;""]"),
         "x-aclida-delimiter-alternatives",
         "REQ-MAN-010: an alternative of two characters makes the reader fail");
      Assert_Invalid_Dump
        (Doc ("["";"", ""ab""]"),
         "x-aclida-delimiter-alternatives",
         "REQ-MAN-010: a later alternative of two characters makes the reader fail");
      Assert_Invalid_Dump
        (Doc ("[""""]"),
         "x-aclida-delimiter-alternatives",
         "REQ-MAN-010: an empty alternative (not one character) makes the reader fail");
   end Test_Malformed_Delimiter_Alternative_Not_One_Character;

   ---------------------------------------------------------------------------
   --  Test case group: Message_Image guard (error bounds)
   ---------------------------------------------------------------------------

   type Message_Image_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Message_Image_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Message_Image_Test_Case);

   --  @relation(REQ-MAN-001)
   procedure Test_Message_Image_Nominal_Returns_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Message_Image of a built error; llr_22_man_pages.24 is the JSON reader, not this image
      pragma Unreferenced (T);
      E : constant Aclida_Docgen.Errors.Error_Record :=
        Aclida_Docgen.Errors.Make_Error (Aclida_Docgen.Errors.K_Usage, "unknown flag");
   begin
      Assert (Aclida_Docgen.Errors.Message_Image (E) = "unknown flag", "a built error image equals its message");
   end Test_Message_Image_Nominal_Returns_Message;

   --  @relation(REQ-MAN-001)
   procedure Test_Message_Image_Overlong_Length_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts the empty image past Max_Message; llr_22_man_pages.24 is the JSON reader, not this guard
      pragma Unreferenced (T);
      --  Length is a public component: a client record may exceed its buffer, and the image must stay empty.
      E : constant Aclida_Docgen.Errors.Error_Record := (Length => Aclida_Docgen.Errors.Max_Message + 1, others => <>);
   begin
      Assert (Aclida_Docgen.Errors.Message_Image (E) = "", "a Length past the Message buffer yields an empty image");
   end Test_Message_Image_Overlong_Length_Is_Empty;

   overriding
   function Name (T : Message_Image_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Message_Image guard (error bounds)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Message_Image_Test_Case) is
   begin
      Register_Routine (T, Test_Message_Image_Nominal_Returns_Message'Access, "built error image equals its message");
      Register_Routine
        (T, Test_Message_Image_Overlong_Length_Is_Empty'Access, "Length past the buffer yields an empty image");
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Nominal_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Tolerance_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Reader_Escape_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Malformed_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Message_Image_Test_Case));
      return Result;
   end Suite;

end Aclida_Docgen_Json_Reader_Tests;
