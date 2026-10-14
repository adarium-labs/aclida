-------------------------------------------------------------------------------
--  Aclida_Docgen_Aclida2_Facets_Tests - aclida-2 facet rendering (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Containers;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida_Docgen.Constraints;
with Aclida_Docgen.Errors;
with Aclida_Docgen.Json_Reader;
with Aclida_Docgen.Man_Renderer;
with Aclida_Docgen.Markdown_Renderer;
with Aclida_Docgen.Model;
with Aclida_Docgen.Options;
with Aclida_Docgen.Renderer;

package body Aclida_Docgen_Aclida2_Facets_Tests is

   use AUnit.Test_Cases.Registration;
   use Ada.Strings.Unbounded;
   use type Ada.Containers.Count_Type;
   use type Aclida_Docgen.Model.Tree_Ptr;
   use type Aclida_Docgen.Model.Constraint_Severity;

   package Model renames Aclida_Docgen.Model;
   package Reader renames Aclida_Docgen.Json_Reader;
   package Renderer renames Aclida_Docgen.Renderer;
   package Cons renames Aclida_Docgen.Constraints;

   NL : constant Character := ASCII.LF;

   --  The em dash (U+2014) as UTF-8 bytes (the values-list separator).
   EM_DASH : constant String := [Character'Val (16#E2#), Character'Val (16#80#), Character'Val (16#94#)];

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

   --  Text when Enabled, else "" (the non-goal members of REQ-MAN-016).
   function X (Enabled : Boolean; Text : String) return String
   is (if Enabled then Q (Text) else "");

   ---------------------------------------------------------------------------
   --  The fixture dump.  Extras adds every member REQ-MAN-016 lists as a
   --  non-goal (and nothing else): the pages must not change.
   ---------------------------------------------------------------------------

   function Constraints_Text return String
   is (Q
         ("'x-aclida-constraints': ["
          --  1 mutually-exclusive, inheritable: on every page (ADR-0034)
          & "{ 'kind': 'mutually-exclusive', 'severity': 'error', 'recursive': true, 'members': ["
          & " { 'name': '--json' }, { 'name': '--yaml' } ] },"
          --  2 requires with several targets
          & "{ 'kind': 'requires', 'members': [ { 'name': '--ssl' }, { 'name': '--cert' }, { 'name': '--key' } ] },"
          --  3 conflicts
          & "{ 'kind': 'conflicts', 'members': [ { 'name': '--a' }, { 'name': '--b' } ] },"
          --  4 co-occurring
          & "{ 'kind': 'co-occurring', 'members': [ { 'name': '--encrypt' }, { 'name': '--sign' } ] },"
          --  5 at-least-one
          & "{ 'kind': 'at-least-one', 'members': [ { 'name': '--json' }, { 'name': '--yaml' } ] },"
          --  6 exactly-one
          & "{ 'kind': 'exactly-one', 'members': [ { 'name': '--json' }, { 'name': '--yaml' } ] },"
          --  7 implies
          & "{ 'kind': 'implies', 'members': [ { 'name': '--x' }, { 'name': '--level' } ] },"
          --  8 value: and of present + gt, must-have
          & "{ 'kind': 'value', 'members': [ { 'name': '--level' }, { 'name': '--x' } ],"
          & " 'when': { 'op': 'and', 'of': [ { 'op': 'present', 'arg': { 'name': '--level' } },"
          & " { 'op': 'gt', 'arg': { 'name': '--level' }, 'value': '3' } ] },"
          & " 'then': { 'op': 'must-have', 'args': [ { 'name': '--x' } ] } },"
          --  9 warning with id and a custom message
          & "{ 'kind': 'conflicts', 'id': 'old-flag', 'severity': 'warning', 'message': '--old is deprecated',"
          & " 'members': [ { 'name': '--old' }, { 'name': '--json' } ] },"
          --  10 a sub-command argument (root-level, not inheritable)
          & "{ 'kind': 'requires', 'members': [ { 'name': '--depth', 'command': 'config get' },"
          & " { 'name': '--yaml' } ] },"
          --  11 a hidden option
          & "{ 'kind': 'mutually-exclusive', 'members': [ { 'name': '--hush' }, { 'name': '--json' } ] },"
          --  12 an argument of a hidden command
          & "{ 'kind': 'requires', 'members': [ { 'name': '--zz', 'command': 'hidden-cmd' }, { 'name': '--json' } ] },"
          --  13 an unknown operator
          & "{ 'kind': 'rule', 'when': { 'op': 'always' }, 'then': { 'op': 'unknown' } },"
          --  14 a rule without when
          & "{ 'kind': 'rule', 'then': { 'op': 'must-have-one', 'args': [ { 'name': '--json' },"
          & " { 'name': '--yaml' } ] } },"
          --  15 not / or / eq / one-of / fail
          & "{ 'kind': 'rule', 'when': { 'op': 'not', 'of': [ { 'op': 'or', 'of': ["
          & " { 'op': 'eq', 'arg': { 'name': '--format' }, 'value': 'json' },"
          & " { 'op': 'one-of', 'arg': { 'name': '--mode' }, 'values': [ 'fast', 'slow' ] } ] } ] },"
          & " 'then': { 'op': 'fail' } },"
          --  16 an unresolvable reference
          & "{ 'kind': 'requires', 'members': [ { 'name': '--ghosty' }, { 'name': '--json' } ] }"
          & "]"));

   function Fixture (Extras : Boolean) return String
   is (Q
         ("{ 'opencli': '0.1', 'schema': 'aclida-2',"
          & " 'info': { 'title': 'myapp', 'version': '1.0', 'x-aclida-authors': [ 'Ann' ],"
          & " 'x-aclida-epilogue': 'See the project website.',"
          & " 'x-aclida-value-providers': [ 'env-file', 'json-config' ],"
          & " 'x-aclida-shortcuts': { 'providers': [ { 'name': 'user', 'entries': ["
          & " { 'alias': 'll', 'expansion': [ 'list', '--long' ] } ] }, { 'name': 'dynamic' } ] }"
          & X
              (Extras,
               ", 'x-aclida-hooks': [ { 'point': 'on-pre-parse', 'priority': 10 } ],"
               & " 'x-aclida-unknown-params': 'strict', 'x-aclida-collected-argument-warning': true,"
               & " 'x-aclida-conflict-strategy': 'local-priority', 'x-aclida-variadic-terminator': '++',"
               & " 'x-aclida-env-prefix': 'MYAPP'")
          & " },"
          & " 'command': { 'name': 'myapp', 'description': 'My app',"
          & " 'options': ["
          & " { 'name': '--json', 'description': 'JSON output' },"
          & " { 'name': '--yaml', 'description': 'YAML output' },"
          & " { 'name': '--hush', 'description': 'Hidden option', 'hidden': true },"
          & " { 'name': '--format', 'description': 'Output format', 'arguments': ["
          & " { 'name': 'FORMAT', 'arity': { 'minimum': 1, 'maximum': 1 },"
          & " 'x-aclida-type': { 'kind': 'enumeration', 'caseInsensitive': true, 'values': ["
          & " { 'value': 'json', 'image': 'JSON', 'aliases': [ 'js' ], 'description': 'JSON output' },"
          & " { 'value': 'yaml', 'image': 'YAML', 'description': 'YAML output' } ] } } ],"
          & " 'x-aclida-default': 'json', 'x-aclida-allowed': 'json, yaml/js' },"
          & " { 'name': '--mode', 'description': 'Mode', 'arguments': ["
          & " { 'name': 'MODE', 'x-aclida-type': { 'kind': 'enumeration', 'values': ["
          & " { 'value': 'fast', 'image': 'FAST' }, { 'value': 'slow', 'image': 'SLOW' } ] } } ],"
          & " 'x-aclida-allowed': 'fast, slow' },"
          & " { 'name': '--port', 'description': 'Port', 'arguments': ["
          & " { 'name': 'PORT', 'x-aclida-type': { 'kind': 'integer', 'minimum': '1', 'maximum': '65535'"
          & X
              (Extras,
               ", 'modulus': '256', 'digits': 6, 'delta': '0.01', 'acceptsRadix': true,"
               & " 'booleanForms': { 'yesNo': true }, 'validators': { 'count': 2, 'typeValidator': false },"
               & " 'length': { 'minimum': 1 }, 'nonEmpty': true, 'charset': 'abc', 'prefix': 'x'")
          & " }"
          & X (Extras, ", 'acceptedValues': [ '1' ]")
          & " } ], 'x-aclida-allowed': '[1 .. 65535]'"
          & X (Extras, ", 'x-aclida-completion-hint': 'file_path', 'x-aclida-completion-provider': true")
          & " },"
          & " { 'name': '--tags', 'description': 'Tags', 'arguments': [ { 'name': 'TAG' } ],"
          & " 'x-aclida-default': [ 'a', 'b' ] },"
          & " { 'name': '--empty', 'description': 'Empty default', 'arguments': [ { 'name': 'E' } ],"
          & " 'x-aclida-default': '' },"
          & " { 'name': '--help', 'aliases': [ '-h' ], 'description': 'Help', 'recursive': true,"
          & " 'x-aclida-no-negation': true, 'x-aclida-builtin': true"
          & " } ],"
          & " 'arguments': ["
          & " { 'name': 'PORT', 'description': 'Listening port', 'arity': { 'minimum': 1, 'maximum': 1 },"
          & " 'x-aclida-type': { 'kind': 'integer' }, 'x-aclida-default': '8080',"
          & " 'x-aclida-allowed': '[1 .. 65535]' },"
          & " { 'name': 'token', 'description': 'API token', 'arity': { 'minimum': 0, 'maximum': 1 },"
          & " 'x-aclida-env': 'APP_TOKEN', 'x-aclida-sensitive': true },"
          & " { 'name': 'secret', 'description': 'Secret value', 'arity': { 'minimum': 0, 'maximum': 1 },"
          & " 'x-aclida-sensitive': true },"
          & " { 'name': 'target', 'description': 'Build target', 'arity': { 'minimum': 0, 'maximum': 1 },"
          & " 'x-aclida-deprecated': true, 'x-aclida-deprecation-message': 'use TARGET' },"
          & " { 'name': 'src', 'description': 'Source', 'arity': { 'minimum': 0, 'maximum': 1 },"
          & " 'x-aclida-category': { 'name': 'Input', 'description': 'Input files' } },"
          & " { 'name': 'dst', 'description': 'Destination', 'arity': { 'minimum': 0, 'maximum': 1 },"
          & " 'x-aclida-deprecated': true },"
          & " { 'name': 'kind', 'description': 'Kind', 'arity': { 'minimum': 0, 'maximum': 1 },"
          & " 'x-aclida-type': { 'kind': 'enumeration', 'caseInsensitive': true, 'values': ["
          & " { 'value': 'a', 'description': 'Alpha', 'aliases': [ 'x', 'y' ] }, { 'value': 'b' } ] } },"
          & " { 'name': 'ghost', 'description': 'Hidden positional', 'hidden': true } ],"
          & " 'commands': ["
          & " { 'name': 'config', 'description': 'Configuration', 'commands': ["
          & " { 'name': 'get', 'description': 'Read', 'options': [ { 'name': '--depth', 'description': 'Depth' } ],"
          --  declared on config get (ADR-0034)
          & " 'x-aclida-constraints': [ { 'kind': 'mutually-exclusive', 'members': ["
          & " { 'name': '--depth', 'command': 'config get' }, { 'name': '--json' } ] } ] },"
          & " { 'name': 'set', 'description': 'Write', 'options': [ { 'name': '--force', 'description': 'Force' } ] }"
          & " ],"
          --  declared on config: one inheritable (config, get, set), one not (config only)
          & " 'x-aclida-constraints': ["
          & " { 'kind': 'implies', 'recursive': true, 'members': [ { 'name': '--yaml' }, { 'name': '--json' } ] },"
          & " { 'kind': 'co-occurring', 'members': [ { 'name': '--json' }, { 'name': '--yaml' } ] } ] },"
          & " { 'name': 'hidden-cmd', 'description': 'Hidden command', 'hidden': true,"
          & " 'options': [ { 'name': '--zz', 'description': 'ZZ' } ] },"
          & " { 'name': 'help', 'description': 'Help command'"
          & X (Extras, ", 'x-aclida-builtin': true")
          & " } ],"
          & " 'exitCodes': [ { 'code': 0, 'description': 'Success' } ],"
          & " 'metadata': [ { 'name': 'homepage', 'value': 'https://example.org' } ],"
          & " 'x-aclida-environments': ["
          & " { 'name': 'APP_RETRIES', 'description': 'Retry count', 'required': true,"
          & " 'type': { 'kind': 'integer' }, 'default': '3' },"
          & " { 'name': 'APP_EMPTY', 'description': 'Empty accepted', 'sensitive': true, 'allowEmpty': true },"
          & " { 'name': 'APP_DEBUG', 'description': 'Debug switch',"
          & " 'type': { 'kind': 'boolean_presence', 'presenceMeans': true } },"
          & " { 'name': 'APP_TUNE', 'description': 'Tuning', 'category': { 'name': 'Tuning',"
          & " 'description': 'Performance knobs' }, 'default': [ 'x', 'y' ],"
          & " 'type': { 'kind': 'enumeration', 'values': [ { 'value': 'x', 'description': 'X mode' },"
          & " { 'value': 'y' } ] } },"
          & " { 'name': 'APP_SPEED', 'description': 'Speed', 'category': { 'name': 'Tuning' },"
          & " 'allowed': 'slow, fast', 'type': { 'kind': 'string', 'caseInsensitive': true } },"
          & " { 'name': 'APP_PLAIN', 'description': 'Plain entry' },"
          & " { 'name': 'APP_HIDDEN', 'description': 'Hidden entry', 'hidden': true } ],"
          & Constraints_Text
          & " } }"));

   --  A page of the fixture, or "" when absent.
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

   function Tool_Options (Format : Aclida_Docgen.Options.Output_Format) return Aclida_Docgen.Options.Tool_Options is
      O : Aclida_Docgen.Options.Tool_Options := (others => <>);
   begin
      O.Output_Directory := To_Unbounded_String ("out/");
      O.Format := Format;
      O.Separator := To_Unbounded_String ("-");
      O.Resolved_Date := To_Unbounded_String ("2026-09-24");
      return O;
   end Tool_Options;

   function Render
     (Data : String; Format : Aclida_Docgen.Options.Output_Format; Options : Aclida_Docgen.Options.Tool_Options)
      return Renderer.Page_Vectors.Vector
   is
      use type Aclida_Docgen.Options.Output_Format;
      D : constant Model.Document := Read_Ok (Data);
      R : constant Renderer.Render_Results.Result :=
        (if Format = Aclida_Docgen.Options.Format_Man
         then Aclida_Docgen.Man_Renderer.Render_Man_Tree (D, Options)
         else Aclida_Docgen.Markdown_Renderer.Render_Markdown_Tree (D, Options));
   begin
      Assert (Renderer.Render_Results.Is_Success (R), "the pages render");
      return Renderer.Render_Results.Get_Value (R);
   end Render;

   function Man_Pages (Data : String) return Renderer.Page_Vectors.Vector
   is (Render (Data, Aclida_Docgen.Options.Format_Man, Tool_Options (Aclida_Docgen.Options.Format_Man)));

   function Md_Pages (Data : String) return Renderer.Page_Vectors.Vector
   is (Render (Data, Aclida_Docgen.Options.Format_Markdown, Tool_Options (Aclida_Docgen.Options.Format_Markdown)));

   --  The sentence of Item with the three part kinds marked: {reference},
   --  'literal', plain text as is.
   function Plain (Item : Model.Constraint_Node) return String is
      Result : Unbounded_String;
   begin
      for P of Cons.Describe (Item) loop
         case P.Kind is
            when Cons.Text_Part      =>
               Append (Result, P.Text);

            when Cons.Reference_Part =>
               Append (Result, "{" & To_String (P.Text) & "}");

            when Cons.Literal_Part   =>
               Append (Result, "'" & To_String (P.Text) & "'");
         end case;
      end loop;
      return To_String (Result);
   end Plain;

   function Constraint_At (D : Model.Document; Index : Positive) return Model.Constraint_Node
   is (D.Root.all.Constraints.Element (Index));

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Facets_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Facets_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Facets_Test_Case);

   procedure Test_Reader_Facets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Reader_Constraint_Errors (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fatal_Severity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Describe_Sentences (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Man_Constraints (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Markdown_Constraints (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Man_Typed_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Markdown_Typed_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Man_Entry_Parity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Markdown_Entry_Parity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Man_Root_Information (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Markdown_Root_Information (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Non_Goals_Are_Not_Rendered (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Section_Suppression (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Absent_Facets_Omit_Sections (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Same_Facts_In_Both_Formats (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Facets_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("aclida-2 facets: constraints, typed values, entry parity, root information");
   end Name;

   overriding
   procedure Register_Tests (T : in out Facets_Test_Case) is
   begin
      Register_Routine (T, Test_Reader_Facets'Access, "reader: constraints, providers, shortcuts, type facts");
      Register_Routine (T, Test_Reader_Constraint_Errors'Access, "reader: constraint errors are path-precise");
      Register_Routine (T, Test_Fatal_Severity'Access, "fatal severity: a known severity, rendered as (fatal)");
      Register_Routine (T, Test_Describe_Sentences'Access, "Describe: the English reading of every kind");
      Register_Routine (T, Test_Man_Constraints'Access, "man: CONSTRAINTS scope, layout, hidden omission");
      Register_Routine (T, Test_Markdown_Constraints'Access, "Markdown: Constraints scope, layout, hidden omission");
      Register_Routine (T, Test_Man_Typed_Values'Access, "man: values block, case-insensitive, no re-derived bounds");
      Register_Routine (T, Test_Markdown_Typed_Values'Access, "Markdown: values list, case-insensitive part");
      Register_Routine (T, Test_Man_Entry_Parity'Access, "man: positional and environment entry tails, groups");
      Register_Routine (T, Test_Markdown_Entry_Parity'Access, "Markdown: positional and environment suffixes, groups");
      Register_Routine (T, Test_Man_Root_Information'Access, "man: value precedence, SHORTCUTS, NOTES, METADATA");
      Register_Routine (T, Test_Markdown_Root_Information'Access, "Markdown: precedence, Shortcuts, Notes, Metadata");
      Register_Routine (T, Test_Non_Goals_Are_Not_Rendered'Access, "the non-goal members change no page");
      Register_Routine (T, Test_Section_Suppression'Access, "man: the four new sections are suppressible");
      Register_Routine (T, Test_Absent_Facets_Omit_Sections'Access, "a dump without the facets keeps the old pages");
      Register_Routine (T, Test_Same_Facts_In_Both_Formats'Access, "man and Markdown state the same facts");
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Reader
   ---------------------------------------------------------------------------

   --  @relation(REQ-MAN-001) @relation(REQ-MAN-012) @relation(REQ-MAN-013) @relation(REQ-MAN-015)
   procedure Test_Reader_Facets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.24 llr_22_man_pages.32 llr_22_man_pages.33 llr_22_man_pages.34 llr_22_man_pages.35
      --@covers llr_22_man_pages.36 llr_22_man_pages.39 llr_22_man_pages.40
      pragma Unreferenced (T);
      D     : constant Model.Document := Read_Ok (Fixture (False));
      E     : constant Model.Document := Read_Ok (Fixture (True));
      Items : constant Model.Constraint_Vectors.Vector := D.Root.all.Constraints;
   begin
      Assert (Items.Length = 16, "the 16 constraints are read, in registration order");
      Assert (To_String (Items.First_Element.Kind) = "mutually-exclusive", "the first kind");
      Assert
        (Items.First_Element.Members.Length = 2
         and then To_String (Items.First_Element.Members.First_Element.Name) = "--json"
         and then Length (Items.First_Element.Members.First_Element.Command) = 0,
         "a member {name} has no command");
      Assert
        (To_String (Items.Element (10).Members.First_Element.Command) = "config get",
         "a member {name, command} keeps the command path");
      Assert
        (Items.First_Element.Inheritable and then not Items.Element (2).Inheritable,
         "ADR-0034: ""recursive"": true is read, absent = not inheritable");
      declare
         Config : constant Model.Command_Ptr := D.Root.all.Subcommands.First_Element;
      begin
         Assert
           (Config.all.Constraints.Length = 2
            and then Config.all.Constraints.First_Element.Inheritable
            and then not Config.all.Constraints.Last_Element.Inheritable,
            "ADR-0034: a sub-command node carries its own constraints");
         Assert
           (Config.all.Subcommands.First_Element.all.Constraints.Length = 1,
            "ADR-0034: a nested node carries its own constraints");
      end;
      Assert
        (Items.Element (9).Severity = Model.Severity_Warning
         and then To_String (Items.Element (9).Id) = "old-flag"
         and then To_String (Items.Element (9).Message) = "--old is deprecated"
         and then Items.First_Element.Severity = Model.Severity_Error,
         "severity warning, id and message are read");
      Assert
        (Items.Element (8).When_Tree /= null
         and then To_String (Items.Element (8).When_Tree.all.Op) = "and"
         and then Items.Element (8).When_Tree.all.Of_Nodes.Length = 2
         and then To_String (Items.Element (8).Then_Tree.all.Op) = "must-have",
         "the when / then trees are read");
      Assert (Items.Element (14).When_Tree = null, "an absent when is null");
      Assert (D.Value_Providers.Length = 2, "info.x-aclida-value-providers is read");
      Assert
        (D.Shortcut_Providers.Length = 2
         and then D.Shortcut_Providers.First_Element.Entries.Length = 1
         and then To_String (D.Shortcut_Providers.First_Element.Entries.First_Element.Alias) = "ll"
         and then D.Shortcut_Providers.First_Element.Entries.First_Element.Expansion.Length = 2
         and then D.Shortcut_Providers.Last_Element.Entries.Is_Empty,
         "static entries are read; a dynamic provider has none");
      declare
         Format : constant Model.Option_Node := D.Root.all.Options.Element (4);
         Debug  : constant Model.Environment_Node := D.Root.all.Environments.Element (3);
      begin
         Assert (Format.Value_Type.Case_Insensitive, "caseInsensitive is read");
         Assert (Debug.Value_Type.Presence_Means, "presenceMeans is read");
      end;
      --  The non-goal members are tolerated silently (no warning)
      Assert (D.Unknown_Member_Warnings.Is_Empty, "the plain fixture reads without warning");
      Assert (E.Unknown_Member_Warnings.Is_Empty, "the non-goal members are tolerated silently");
   end Test_Reader_Facets;

   --  @relation(REQ-MAN-001) @relation(REQ-MAN-012)
   procedure Test_Reader_Constraint_Errors (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.24 llr_22_man_pages.32 llr_22_man_pages.33 llr_22_man_pages.34
      pragma Unreferenced (T);

      function Wrap (Constraint_Member : String) return String
      is (Q
            ("{ 'opencli': '0.1', 'schema': 'aclida-2', 'info': { 'title': 't', 'version': '' },"
             & " 'command': { 'name': 'a', 'description': 'A', 'x-aclida-constraints': ["
             & Constraint_Member
             & "] } }"));

      function Deep (Levels : Natural) return String is
         Result : Unbounded_String := To_Unbounded_String ("{ 'op': 'always' }");
      begin
         for I in 1 .. Levels loop
            Result := "{ 'op': 'not', 'of': [ " & Result & " ] }";
         end loop;
         return To_String (Result);
      end Deep;

      procedure Fails (Data : String; Fragment : String; Why : String) is
         R : constant Reader.Parser_Results.Result := Reader.Read (Data);
      begin
         Assert (not Reader.Parser_Results.Is_Success (R), Why & ": must fail");
         if not Reader.Parser_Results.Is_Success (R) then
            Assert
              (Has (Aclida_Docgen.Errors.Message_Image (Reader.Parser_Results.Get_Error (R)), Fragment),
               Why
               & ": message names the problem, got "
               & Aclida_Docgen.Errors.Message_Image (Reader.Parser_Results.Get_Error (R)));
         end if;
      end Fails;
   begin
      Fails (Wrap ("{ 'members': [] }"), "must carry its kind", "a constraint without a kind");
      Fails
        (Wrap ("{ 'kind': 'requires', 'members': 'x' }"),
         "expected a JSON array for members",
         "members of a wrong type");
      Fails (Wrap ("{ 'kind': 'rule', 'when': 3 }"), "a constraint node", "a when of a wrong type");
      Fails (Wrap ("{ 'kind': 'rule', 'when': " & Deep (40) & " }"), "nested too deeply", "a tree deeper than the cap");
      declare
         R : constant Reader.Parser_Results.Result :=
           Reader.Read (Wrap ("{ 'kind': 'requires', 'severity': 'panic', 'members': [] }"));
      begin
         Assert (Reader.Parser_Results.Is_Success (R), "an unknown severity is tolerated");
         Assert
           (Reader.Parser_Results.Is_Success (R)
            and then Has
                       (To_String (Reader.Parser_Results.Get_Value (R).Unknown_Member_Warnings.First_Element),
                        "unknown value ""panic"""),
            "an unknown severity is surfaced as a warning");
      end;
      Assert
        (Reader.Parser_Results.Is_Success (Reader.Read (Wrap ("{ 'kind': 'rule', 'when': " & Deep (30) & " }"))),
         "30 levels read");
   end Test_Reader_Constraint_Errors;

   ---------------------------------------------------------------------------
   --  Fatal severity (Track 2 A14 / RRJ-F2)
   ---------------------------------------------------------------------------

   --  The IR serializer emits severity "fatal"; docgen must treat it as a
   --  known severity (no unknown-value warning) and render it.
   procedure Test_Fatal_Severity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.34 llr_23_markdown_docs.52
      pragma Unreferenced (T);
      Dump : constant String :=
        Q
          ("{ 'opencli': '0.1', 'schema': 'aclida-2', 'info': { 'title': 't', 'version': '' },"
           & " 'command': { 'name': 'a', 'description': 'A', 'x-aclida-constraints': ["
           & " { 'kind': 'requires', 'id': 'blocker', 'severity': 'fatal',"
           & " 'members': [ { 'name': '--ssl' }, { 'name': '--cert' } ] } ] } }");
      D    : constant Model.Document := Read_Ok (Dump);
   begin
      Assert (D.Root.all.Constraints.First_Element.Severity = Model.Severity_Fatal, "severity fatal is read");
      Assert (D.Unknown_Member_Warnings.Is_Empty, "fatal is a known severity: no warning");
      declare
         Root : constant String := Page (Man_Pages (Dump), "a.1");
         Md   : constant String := Page (Md_Pages (Dump), "a.md");
      begin
         Assert (Has (Root, "requires \fB\-\-cert\fR. (fatal)"), "man renders (fatal): " & Root);
         Assert (Has (Md, "requires `--cert`. (fatal)"), "Markdown renders (fatal): " & Md);
      end;
   end Test_Fatal_Severity;

   ---------------------------------------------------------------------------
   --  The English reading
   ---------------------------------------------------------------------------

   --  @relation(REQ-MAN-012) @relation(REQ-MKDN-008)
   procedure Test_Describe_Sentences (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.32 llr_22_man_pages.33 llr_22_man_pages.34 llr_23_markdown_docs.52
      --@covers llr_23_markdown_docs.53 llr_23_markdown_docs.54
      pragma Unreferenced (T);
      D : constant Model.Document := Read_Ok (Fixture (False));
   begin
      Assert (Plain (Constraint_At (D, 1)) = "At most one of {--json}, {--yaml} may be given.", "mutually-exclusive");
      Assert
        (Plain (Constraint_At (D, 2)) = "{--ssl} requires {--cert} and {--key}.", "requires, an and-list of the rest");
      Assert (Plain (Constraint_At (D, 3)) = "{--a} conflicts with {--b}.", "conflicts");
      Assert
        (Plain (Constraint_At (D, 4)) = "{--encrypt} and {--sign} must be given together or not at all.",
         "co-occurring");
      Assert (Plain (Constraint_At (D, 5)) = "At least one of {--json}, {--yaml} must be given.", "at-least-one");
      Assert (Plain (Constraint_At (D, 6)) = "Exactly one of {--json}, {--yaml} must be given.", "exactly-one");
      Assert (Plain (Constraint_At (D, 7)) = "{--x} implies {--level}.", "implies");
      Assert
        (Plain (Constraint_At (D, 8))
         = "When {--level} is given and {--level} is greater than '3', {--x} must be given.",
         "value: and of present + gt, must-have");
      Assert
        (Plain (Constraint_At (D, 10)) = "{config get --depth} requires {--yaml}.",
         "a reference to a sub-command argument carries its command");
      Assert (Plain (Constraint_At (D, 13)) = "When always, (not describable).", "an unknown effect op");
      Assert
        (Plain (Constraint_At (D, 14)) = "At least one of {--json}, {--yaml} must be given.",
         "a rule without when reads as the capitalised effect");
      Assert
        (Plain (Constraint_At (D, 15))
         = "When it is not true that ({--format} is 'json' or {--mode} is one of 'fast', 'slow'), "
           & "the command line is rejected.",
         "not / or / eq / one-of / fail");
      --  The other condition operators, through the same builder
      declare
         function One (Condition : String; Effect : String) return String is
            Doc : constant Model.Document :=
              Read_Ok
                (Q
                   ("{ 'opencli': '0.1', 'schema': 'aclida-2', 'info': { 'title': 't', 'version': '' },"
                    & " 'command': { 'name': 'a', 'description': 'A', 'x-aclida-constraints': ["
                    & "{ 'kind': 'value', 'when': "
                    & Condition
                    & ", 'then': "
                    & Effect
                    & " } ] } }"));
         begin
            return Plain (Constraint_At (Doc, 1));
         end One;

         Arg : constant String := "'arg': { 'name': '--n' }";
      begin
         Assert
           (One
              ("{ 'op': 'absent', " & Arg & " }",
               "{ 'op': 'must-not-have', 'args': [ { 'name': '--p' }, { 'name': '--q' } ] }")
            = "When {--n} is not given, {--p} and {--q} must not be given.",
            "absent / must-not-have");
         Assert
           (One
              ("{ 'op': 'in-range', " & Arg & ", 'minimum': '1', 'maximum': '9' }",
               "{ 'op': 'exactly-one', 'args': [ { 'name': '--p' }, { 'name': '--q' } ] }")
            = "When {--n} is between '1' and '9', exactly one of {--p}, {--q} must be given.",
            "in-range / exactly-one");
         Assert
           (One ("{ 'op': 'length-lt', " & Arg & ", 'value': '3' }", "{ 'op': 'fail' }")
            = "When the length of {--n} is less than '3', the command line is rejected.",
            "length-lt");
         Assert
           (One ("{ 'op': 'length-in-range', " & Arg & ", 'minimum': '1', 'maximum': '4' }", "{ 'op': 'fail' }")
            = "When the length of {--n} is between '1' and '4', the command line is rejected.",
            "length-in-range");
         Assert
           (One ("{ 'op': 'starts-with', " & Arg & ", 'value': 'a' }", "{ 'op': 'fail' }")
            = "When {--n} starts with 'a', the command line is rejected.",
            "starts-with");
         Assert
           (One ("{ 'op': 'only-chars', " & Arg & ", 'value': 'ab' }", "{ 'op': 'fail' }")
            = "When {--n} contains only the characters 'ab', the command line is rejected.",
            "only-chars");
         Assert
           (One ("{ 'op': 'not-one-of', " & Arg & ", 'values': [ 'a', 'b' ] }", "{ 'op': 'fail' }")
            = "When {--n} is none of 'a', 'b', the command line is rejected.",
            "not-one-of");
         Assert
           (One ("{ 'op': 'eq', " & Arg & " }", "{ 'op': 'fail' }")
            = "When (not describable), the command line is rejected.",
            "a missing operand is not describable");
         Assert
           (One
              ("{ 'op': 'never' }",
               "{ 'op': 'or', 'of': [ { 'op': 'fail' }, { 'op': 'must-have', 'args': [ { 'name': '--p' } ] } ] }")
            = "When never, the command line is rejected or {--p} must be given.",
            "never / effect or");
         Assert
           (One
              ("{ 'op': 'or', 'of': [ { 'op': 'and', 'of': [ { 'op': 'present', "
               & Arg
               & " }, { 'op': 'always' } ] }, { 'op': 'never' } ] }",
               "{ 'op': 'fail' }")
            = "When ({--n} is given and always) or never, the command line is rejected.",
            "a compound child is wrapped in parentheses");
      end;
   end Test_Describe_Sentences;

   ---------------------------------------------------------------------------
   --  Man: CONSTRAINTS
   ---------------------------------------------------------------------------

   --  @relation(REQ-MAN-012)
   procedure Test_Man_Constraints (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.32 llr_22_man_pages.33 llr_22_man_pages.34
      pragma Unreferenced (T);
      Pages  : constant Renderer.Page_Vectors.Vector := Man_Pages (Fixture (False));
      Root   : constant String := Page (Pages, "myapp.1");
      Get    : constant String := Page (Pages, "myapp-config-get.1");
      Setp   : constant String := Page (Pages, "myapp-config-set.1");
      Config : constant String := Page (Pages, "myapp-config.1");
   begin
      Assert (Root /= "" and then Get /= "" and then Setp /= "", "the pages render");
      Assert
        (Has (Root, ".IP \(bu 2" & NL & "At most one of \fB\-\-json\fR, \fB\-\-yaml\fR may be given."),
         "AC-1: the mutually-exclusive bullet: " & Root);
      Assert (Has (Root, "\fB\-\-ssl\fR requires \fB\-\-cert\fR and \fB\-\-key\fR."), "AC-2: requires: " & Root);
      Assert (Has (Root, "\fB\-\-a\fR conflicts with \fB\-\-b\fR."), "AC-2: conflicts");
      Assert
        (Has (Root, "\fB\-\-encrypt\fR and \fB\-\-sign\fR must be given together or not at all."),
         "AC-2: co-occurring");
      Assert
        (Has
           (Root,
            "When \fB\-\-level\fR is given and \fB\-\-level\fR is greater than \fI3\fR, \fB\-\-x\fR must be given."),
         "AC-3: the value constraint, the literal in italic: " & Root);
      Assert
        (Has
           (Root,
            "\fBold\-flag\fR: \fB\-\-old\fR conflicts with \fB\-\-json\fR. (warning)"
            & NL
            & ".br"
            & NL
            & "Reported as: \-\-old is deprecated"),
         "AC-4: id in bold, the (warning) suffix, the message line: " & Root);
      Assert
        (Has (Root, "\fBconfig get \-\-depth\fR"),
         "AC-5: a sub-command argument is labelled with its command: " & Root);
      --  AC-5 (ADR-0034): a page lists the constraints in scope on its
      --  command: the inheritable ones of the ancestors, root first, then
      --  its own.
      Assert
        (Has
           (Get,
            ".SH CONSTRAINTS"
            & NL
            & ".IP \(bu 2"
            & NL
            & "At most one of \fB\-\-json\fR, \fB\-\-yaml\fR may be given."
            & NL
            & ".IP \(bu 2"
            & NL
            & "\fB\-\-yaml\fR implies \fB\-\-json\fR."
            & NL
            & ".IP \(bu 2"
            & NL
            & "At most one of \fBconfig get \-\-depth\fR, \fB\-\-json\fR may be given."),
         "AC-5: config get lists the root and config inheritable constraints, then its own: " & Get);
      Assert (Count (Get, ".IP \(bu 2") = 3, "AC-5: three constraints in scope on config get: " & Get);
      Assert (Count (Setp, ".IP \(bu 2") = 2, "AC-5: config set: the two inheritable ones: " & Setp);
      Assert
        (Has (Config, "\fB\-\-json\fR and \fB\-\-yaml\fR must be given together or not at all.")
         and then Count (Config, ".IP \(bu 2") = 3,
         "AC-5: config lists its non-inheritable constraint too: " & Config);
      Assert
        (not Has (Get, "together or not at all") and then not Has (Root, "\fB\-\-yaml\fR implies"),
         "AC-5: a non-inheritable constraint stays on its command, a command's on its subtree");
      Assert
        (not Has (Root, "At most one of \fBconfig get"), "AC-5: the config get constraint is not on the root page");
      Assert
        (not Has (Root, "hush") and then not Has (Root, "\-\-zz"),
         "AC-6: a constraint naming a hidden option or an argument of a hidden command is on no page: " & Root);
      Assert (Has (Root, "When always, (not describable)."), "AC-7: an unknown op is not describable: " & Root);
      Assert
        (Has (Root, "At least one of \fB\-\-json\fR, \fB\-\-yaml\fR must be given." & NL & ".IP"),
         "a rule without when reads as the capitalised effect");
      Assert
        (Has (Root, "\fB\-\-ghosty\fR requires \fB\-\-json\fR."), "an unresolvable reference is rendered as carried");
      Assert
        (Pos (Root, ".SH ARGUMENTS") < Pos (Root, ".SH CONSTRAINTS")
         and then Pos (Root, ".SH CONSTRAINTS") < Pos (Root, ".SH SUBCOMMANDS"),
         "CONSTRAINTS sits after ARGUMENTS and before SUBCOMMANDS");
      Assert (Count (Root, ".IP \(bu 2") = 14, "the root page lists its own shown constraints, 14 of 16: " & Root);
   end Test_Man_Constraints;

   --  @relation(REQ-MKDN-008)
   procedure Test_Markdown_Constraints (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_23_markdown_docs.52 llr_23_markdown_docs.53 llr_23_markdown_docs.54
      pragma Unreferenced (T);
      Pages : constant Renderer.Page_Vectors.Vector := Md_Pages (Fixture (False));
      Root  : constant String := Page (Pages, "myapp.md");
      Get   : constant String := Page (Pages, "myapp-config-get.md");
      Setp  : constant String := Page (Pages, "myapp-config-set.md");
   begin
      Assert
        (Has (Root, "- At most one of `--json`, `--yaml` may be given."), "AC-1: the mutually-exclusive item: " & Root);
      Assert (Has (Root, "- `--ssl` requires `--cert` and `--key`."), "AC-2: requires");
      Assert
        (Has (Root, "- When `--level` is given and `--level` is greater than `3`, `--x` must be given."),
         "AC-3: the value constraint, references and literals in code spans");
      Assert
        (Has (Root, "- `old-flag`: `--old` conflicts with `--json`. (warning) Reported as: --old is deprecated"),
         "AC-4: id in a code span, (warning), the message after one space: " & Root);
      Assert (Has (Root, "`config get --depth`"), "AC-5: the sub-command argument label");
      Assert
        (Has
           (Get,
            "## Constraints"
            & NL
            & NL
            & "- At most one of `--json`, `--yaml` may be given."
            & NL
            & "- `--yaml` implies `--json`."
            & NL
            & "- At most one of `config get --depth`, `--json` may be given."),
         "AC-5: config get: the inheritable constraints of the ancestors, then its own: " & Get);
      Assert
        (Has (Setp, "## Constraints") and then not Has (Setp, "config get --depth"),
         "AC-5: config set lists the inheritable ones only: " & Setp);
      Assert (not Has (Root, "At most one of `config get"), "AC-5: not on the root page");
      Assert
        (not Has (Root, "hush") and then not Has (Root, "--zz"), "AC-6: hidden entities are named on no page: " & Root);
      Assert (Has (Root, "- When always, (not describable)."), "AC-7: not describable");
      Assert
        (Pos (Root, "## Arguments") < Pos (Root, "## Constraints")
         and then Pos (Root, "## Constraints") < Pos (Root, "## Commands"),
         "Constraints sits after Arguments and before Commands");
   end Test_Markdown_Constraints;

   ---------------------------------------------------------------------------
   --  Typed values
   ---------------------------------------------------------------------------

   --  @relation(REQ-MAN-013)
   procedure Test_Man_Typed_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.35 llr_22_man_pages.36
      pragma Unreferenced (T);
      Root : constant String := Page (Man_Pages (Fixture (False)), "myapp.1");
   begin
      --  AC-1 / AC-3: details -> the values block replaces the Allowed token
      Assert (not Has (Root, "Allowed: json, yaml/js"), "AC-1: no Allowed token when per-value details exist: " & Root);
      Assert
        (Has
           (Root,
            "Output format (optional) [default: json] (case\-insensitive)"
            & NL
            & ".RS 4"
            & NL
            & "Allowed:"
            & NL
            & ".TP"
            & NL
            & "\fBjson\fR"
            & NL
            & "JSON output (aliases: js)"
            & NL
            & ".TP"
            & NL
            & "\fByaml\fR"
            & NL
            & "YAML output"
            & NL
            & ".RE"),
         "AC-1 / AC-3 / AC-5: the block, the value spelling (never the image), the case token: " & Root);
      Assert (not Has (Root, "\fBJSON\fR"), "AC-5: the Ada image is never rendered");
      --  AC-2: no details -> the Allowed token stays, no block
      Assert
        (Has (Root, "Mode (optional) Allowed: fast, slow"),
         "AC-2: an enumeration without details keeps the Allowed token: " & Root);
      --  AC-4: a bound is never stated twice
      Assert
        (Has (Root, "Port (optional) Allowed: [1 .. 65535]" & NL),
         "AC-4: exactly the help's Allowed text, no kind / minimum / maximum: " & Root);
      Assert (not Has (Root, "minimum") and then not Has (Root, "(kind: integer) Allowed"), "AC-4: nothing re-derived");
   end Test_Man_Typed_Values;

   --  @relation(REQ-MKDN-009)
   procedure Test_Markdown_Typed_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_23_markdown_docs.55 llr_23_markdown_docs.56
      pragma Unreferenced (T);
      Root : constant String := Page (Md_Pages (Fixture (False)), "myapp.md");
   begin
      Assert (not Has (Root, "allowed: json, yaml/js"), "AC-1: the allowed part is omitted when the list is used");
      Assert
        (Has
           (Root,
            "Allowed values for `--format`:"
            & NL
            & NL
            & "- `json` "
            & EM_DASH
            & " JSON output (aliases: `js`)"
            & NL
            & "- `yaml` "
            & EM_DASH
            & " YAML output"),
         "AC-1: the values list after the table: " & Root);
      Assert
        (Has (Root, "| `--format FORMAT` | Output format (default: json; case-insensitive) |"),
         "AC-3: the case-insensitive part: " & Root);
      Assert (Has (Root, "(allowed: fast, slow)"), "AC-2: no details keeps the allowed part, no list");
      Assert (not Has (Root, "Allowed values for `--mode`"), "AC-2: no list without details");
      Assert (Has (Root, "(allowed: \[1 .. 65535\])"), "AC-4: the help's Allowed text only");
      Assert (not Has (Root, "minimum") and then not Has (Root, "kind: integer; allowed"), "AC-4: nothing re-derived");
   end Test_Markdown_Typed_Values;

   ---------------------------------------------------------------------------
   --  Positional and standalone environment entry parity
   ---------------------------------------------------------------------------

   --  @relation(REQ-MAN-014) @relation(REQ-MAN-013)
   procedure Test_Man_Entry_Parity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.35 llr_22_man_pages.36 llr_22_man_pages.37 llr_22_man_pages.38
      pragma Unreferenced (T);
      Root : constant String := Page (Man_Pages (Fixture (False)), "myapp.1");
   begin
      Assert
        (Has (Root, "Listening port (required) (kind: integer) [default: 8080] Allowed: [1 .. 65535]"),
         "AC-1: the positional tail in the canonical order: " & Root);
      Assert (Has (Root, "API token [env: APP_TOKEN, sensitive]"), "AC-2: env + sensitive");
      Assert (Has (Root, "Secret value [sensitive value]"), "AC-2: sensitive without env");
      Assert (Has (Root, "(DEPRECATED: use TARGET) Build target"), "AC-3: the deprecation message leads");
      Assert (Has (Root, "Destination (deprecated)"), "a deprecation without message: the token");
      Assert
        (Pos (Root, NL & "API token") < Pos (Root, ".SS ""Input""")
         and then Pos (Root, ".SS ""Input""") < Pos (Root, NL & "Source")
         and then Pos (Root, NL & "Kind (") < Pos (Root, ".SS ""Input"""),
         "AC-4: ungrouped positionals first, then the category group: " & Root);
      Assert (Has (Root, ".SS ""Input""" & NL & "Input files" & NL & ".TP"), "AC-4: the category description line");
      Assert
        (Has
           (Root,
            "\fIKIND\fR"
            & NL
            & "Kind (kind: enumeration) (case\-insensitive)"
            & NL
            & ".RS 4"
            & NL
            & "Allowed:"
            & NL
            & ".TP"
            & NL
            & "\fBa\fR"
            & NL
            & "Alpha (aliases: x, y)"
            & NL
            & ".TP"
            & NL
            & "\fBb\fR"
            & NL
            & ".RE"),
         "the values block of a positional, a value without details keeps its head: " & Root);
      Assert (not Has (Root, "GHOST") and then not Has (Root, "Hidden positional"), "a hidden positional is skipped");
      --  Multi-valued defaults
      Assert (Has (Root, "[default: a, b]"), "AC-7: a default array renders every value: " & Root);
      Assert (not Has (Root, "Empty default (optional) [default"), "AC-7: an explicit empty default renders no token");
      --  Standalone environment entries
      Assert
        (Has (Root, "\fBAPP_RETRIES\fR" & NL & "Retry count (required) (kind: integer) [default: 3]"),
         "AC-5: required, kind, default: " & Root);
      Assert
        (Has (Root, "\fBAPP_EMPTY\fR" & NL & "Empty accepted [sensitive value] Empty values allowed."),
         "AC-5: sensitive, allow-empty");
      Assert
        (Has
           (Root,
            "Debug switch (kind: boolean_presence) "
            & "Presence\-mode: setting the variable, whatever its value, means true."),
         "AC-6: the presence-mode sentence");
      Assert (not Has (Root, "APP_HIDDEN"), "AC-7: a hidden standalone entry is not rendered");
      Assert
        (Pos (Root, "\fBAPP_PLAIN\fR") < Pos (Root, ".SS ""Tuning""")
         and then Pos (Root, ".SS ""Tuning""") < Pos (Root, "\fBAPP_TUNE\fR")
         and then Pos (Root, "\fBAPP_TUNE\fR") < Pos (Root, "\fBAPP_SPEED\fR"),
         "AC-8: categorised entries are displayed after the other rows, in a group: " & Root);
      Assert
        (Has (Root, ".SS ""Tuning""" & NL & "Performance knobs" & NL & ".TP"), "AC-8: the group's description line");
      Assert
        (Has
           (Root,
            "Tuning (kind: enumeration) [default: x, y]"
            & NL
            & ".RS 4"
            & NL
            & "Allowed:"
            & NL
            & ".TP"
            & NL
            & "\fBx\fR"
            & NL
            & "X mode"),
         "an environment entry with value details: a block and the joined defaults: " & Root);
      Assert (Has (Root, "Speed (kind: string) Allowed: slow, fast (case\-insensitive)"), "kind, allowed, case token");
   end Test_Man_Entry_Parity;

   --  @relation(REQ-MKDN-010) @relation(REQ-MKDN-009)
   procedure Test_Markdown_Entry_Parity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_23_markdown_docs.55 llr_23_markdown_docs.56 llr_23_markdown_docs.57 llr_23_markdown_docs.58
      --@covers llr_23_markdown_docs.59
      pragma Unreferenced (T);
      Root : constant String := Page (Md_Pages (Fixture (False)), "myapp.md");
   begin
      Assert
        (Has (Root, "| `PORT` | Listening port (required; kind: integer; default: 8080; allowed: \[1 .. 65535\]) |"),
         "AC-1: the Arguments row: " & Root);
      Assert (Has (Root, "(env: APP\_TOKEN; sensitive value)"), "AC-2: env then sensitive value");
      Assert (Has (Root, "| `secret` | Secret value (sensitive value) |"), "AC-2: sensitive without env");
      Assert (Has (Root, "(deprecated: use TARGET)"), "AC-2: the deprecation message");
      Assert (Has (Root, "| `dst` | Destination (deprecated) |"), "a deprecation without message");
      Assert
        (Has (Root, "**Input**" & NL & "Input files" & NL & NL & "| Argument | Description |")
         and then Pos (Root, "| `token` |") < Pos (Root, "**Input**")
         and then Pos (Root, "**Input**") < Pos (Root, "| `src` |"),
         "AC-3: the ungrouped table first, then the category label, description and own table: " & Root);
      Assert
        (Has
           (Root,
            "Allowed values for `kind`:" & NL & NL & "- `a` " & EM_DASH & " Alpha (aliases: `x`, `y`)" & NL & "- `b`"),
         "the values list of a positional: " & Root);
      Assert (not Has (Root, "`ghost`"), "a hidden positional is skipped");
      Assert (Has (Root, "default: a, b"), "AC-5: a default array renders every value");
      Assert (not Has (Root, "Empty default (default"), "AC-5: an explicit empty default renders no part");
      --  Environment
      Assert
        (Has (Root, "| `APP_RETRIES` | Retry count (required; kind: integer; default: 3) |"),
         "AC-4: the standalone suffix is one parenthesis: " & Root);
      Assert
        (Has (Root, "| `APP_EMPTY` | Empty accepted (sensitive value; empty values allowed) |"),
         "AC-4: empty values allowed");
      Assert
        (Has (Root, "(kind: boolean\_presence; presence-mode: setting the variable, whatever its value, means true)"),
         "AC-4: the presence-mode part");
      Assert (not Has (Root, "APP\_HIDDEN"), "a hidden standalone entry is skipped");
      Assert
        (Pos (Root, "| `APP_PLAIN` |") < Pos (Root, "**Tuning**")
         and then Pos (Root, "**Tuning**") < Pos (Root, "| `APP_TUNE` |")
         and then Pos (Root, "| `APP_TUNE` |") < Pos (Root, "| `APP_SPEED` |"),
         "AC-6: categorised entries after the uncategorised rows, in their own table: " & Root);
      Assert
        (Has (Root, "**Tuning**" & NL & "Performance knobs" & NL & NL & "| Variable | Effect |"),
         "the category label, description and table header");
      Assert
        (Has (Root, "Allowed values for `APP_TUNE`:" & NL & NL & "- `x` " & EM_DASH & " X mode" & NL & "- `y`"),
         "the values list of an environment entry: " & Root);
      Assert
        (Has (Root, "(kind: string; allowed: slow, fast; case-insensitive)"),
         "kind, allowed, case-insensitive in one suffix");
   end Test_Markdown_Entry_Parity;

   ---------------------------------------------------------------------------
   --  Root page information
   ---------------------------------------------------------------------------

   --  @relation(REQ-MAN-015)
   procedure Test_Man_Root_Information (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.39 llr_22_man_pages.40
      pragma Unreferenced (T);
      Pages  : constant Renderer.Page_Vectors.Vector := Man_Pages (Fixture (False));
      Root   : constant String := Page (Pages, "myapp.1");
      Config : constant String := Page (Pages, "myapp-config.1");
      Get    : constant String := Page (Pages, "myapp-config-get.1");
   begin
      Assert
        (Has
           (Root,
            "Value precedence: command line, then environment, then configuration providers (env\-file, "
            & "json\-config; the first provider holding a value wins), then declared defaults."
            & NL
            & ".SH OPTIONS"),
         "AC-1: the precedence paragraph ends the root DESCRIPTION: " & Root);
      Assert
        (Has
           (Root,
            ".SH SHORTCUTS"
            & NL
            & "Shortcut providers, consulted in this order: user, dynamic."
            & NL
            & ".SS ""Provider user"""
            & NL
            & ".TP"
            & NL
            & "\fBll\fR"
            & NL
            & "Expands to myapp list \-\-long."),
         "AC-2: the static provider's entry; the dynamic provider is only named: " & Root);
      Assert (not Has (Root, "Provider dynamic"), "AC-2: a provider without entries has no group");
      Assert (Has (Root, ".SH NOTES" & NL & "See the project website."), "AC-3: the epilogue under NOTES: " & Root);
      Assert
        (Has (Root, ".SH METADATA" & NL & ".TP" & NL & "\fBhomepage\fR" & NL & "https://example.org"),
         "AC-4: the metadata pair: " & Root);
      Assert
        (Pos (Root, ".SH NAME") < Pos (Root, ".SH SYNOPSIS")
         and then Pos (Root, ".SH SYNOPSIS") < Pos (Root, ".SH DESCRIPTION")
         and then Pos (Root, ".SH DESCRIPTION") < Pos (Root, ".SH OPTIONS")
         and then Pos (Root, ".SH OPTIONS") < Pos (Root, ".SH ARGUMENTS")
         and then Pos (Root, ".SH ARGUMENTS") < Pos (Root, ".SH CONSTRAINTS")
         and then Pos (Root, ".SH CONSTRAINTS") < Pos (Root, ".SH SUBCOMMANDS")
         and then Pos (Root, ".SH SUBCOMMANDS") < Pos (Root, ".SH SHORTCUTS")
         and then Pos (Root, ".SH SHORTCUTS") < Pos (Root, ".SH ENVIRONMENT")
         and then Pos (Root, ".SH ENVIRONMENT") < Pos (Root, ".SH EXIT STATUS")
         and then Pos (Root, ".SH EXIT STATUS") < Pos (Root, ".SH NOTES")
         and then Pos (Root, ".SH NOTES") < Pos (Root, ".SH METADATA")
         and then Pos (Root, ".SH METADATA") < Pos (Root, ".SH AUTHORS"),
         "the section order of REQ-MAN-015: " & Root);
      Assert
        (not Has (Config, "Value precedence")
         and then not Has (Config, ".SH SHORTCUTS")
         and then not Has (Config, ".SH NOTES")
         and then not Has (Config, ".SH METADATA")
         and then not Has (Get, "Value precedence")
         and then not Has (Get, ".SH NOTES"),
         "the application facts are on the root page only");
   end Test_Man_Root_Information;

   --  @relation(REQ-MKDN-011)
   procedure Test_Markdown_Root_Information (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_23_markdown_docs.60 llr_23_markdown_docs.61
      pragma Unreferenced (T);
      Pages  : constant Renderer.Page_Vectors.Vector := Md_Pages (Fixture (False));
      Root   : constant String := Page (Pages, "myapp.md");
      Config : constant String := Page (Pages, "myapp-config.md");
   begin
      Assert
        (Has
           (Root,
            "Value precedence: command line, then environment, then configuration providers (env-file, "
            & "json-config; the first provider holding a value wins), then declared defaults."),
         "AC-1: the precedence sentence: " & Root);
      Assert (Pos (Root, "Value precedence") < Pos (Root, "## Options"), "AC-1: it closes the Description");
      Assert
        (Has (Root, "Shortcut providers, consulted in this order: `user`, `dynamic`."), "AC-2: the provider chain");
      Assert (Has (Root, "**Provider `user`**"), "AC-2: the provider label");
      Assert (Has (Root, "| `ll` | `myapp list --long` |"), "AC-2: the alias row");
      Assert (not Has (Root, "Provider `dynamic`"), "AC-2: a dynamic provider is only named");
      Assert (Has (Root, "## Notes" & NL & NL & "See the project website."), "AC-3: Notes: " & Root);
      Assert
        (Has
           (Root,
            "## Metadata"
            & NL
            & NL
            & "| Name | Value |"
            & NL
            & "| --- | --- |"
            & NL
            & "| `homepage` | https://example.org |"),
         "AC-4: the Metadata table: " & Root);
      Assert (not Has (Root, "---" & NL & "homepage"), "no YAML front matter");
      Assert
        (Pos (Root, "## Usage") < Pos (Root, "## Description")
         and then Pos (Root, "## Description") < Pos (Root, "## Options")
         and then Pos (Root, "## Options") < Pos (Root, "## Arguments")
         and then Pos (Root, "## Arguments") < Pos (Root, "## Constraints")
         and then Pos (Root, "## Constraints") < Pos (Root, "## Commands")
         and then Pos (Root, "## Commands") < Pos (Root, "## Shortcuts")
         and then Pos (Root, "## Shortcuts") < Pos (Root, "## Environment")
         and then Pos (Root, "## Environment") < Pos (Root, "## Exit status")
         and then Pos (Root, "## Exit status") < Pos (Root, "## Notes")
         and then Pos (Root, "## Notes") < Pos (Root, "## Metadata"),
         "the section order of REQ-MKDN-011: " & Root);
      Assert
        (not Has (Config, "Value precedence")
         and then not Has (Config, "## Shortcuts")
         and then not Has (Config, "## Notes")
         and then not Has (Config, "## Metadata"),
         "the application facts are on the root page only");
   end Test_Markdown_Root_Information;

   ---------------------------------------------------------------------------
   --  Non-goals, suppression, absent facets, parity
   ---------------------------------------------------------------------------

   --  "" when the two page sets are identical, else the first difference.
   function First_Difference (Left, Right : Renderer.Page_Vectors.Vector) return String is
   begin
      if Left.Length /= Right.Length then
         return "page counts differ";
      end if;
      for I in Left.First_Index .. Left.Last_Index loop
         if Left.Element (I).Filename /= Right.Element (I).Filename then
            return "file names differ at " & To_String (Left.Element (I).Filename);
         elsif Left.Element (I).Body_Text /= Right.Element (I).Body_Text then
            return
              To_String (Left.Element (I).Filename)
              & ":"
              & NL
              & To_String (Left.Element (I).Body_Text)
              & NL
              & "<>"
              & NL
              & To_String (Right.Element (I).Body_Text);
         end if;
      end loop;
      return "";
   end First_Difference;

   --  @relation(REQ-MAN-016) @relation(REQ-MKDN-012)
   procedure Test_Non_Goals_Are_Not_Rendered (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.41 llr_23_markdown_docs.62 llr_23_markdown_docs.63
      pragma Unreferenced (T);
   begin
      declare
         Man_Diff : constant String := First_Difference (Man_Pages (Fixture (False)), Man_Pages (Fixture (True)));
         Md_Diff  : constant String := First_Difference (Md_Pages (Fixture (False)), Md_Pages (Fixture (True)));
      begin
         Assert
           (Man_Diff = "",
            "REQ-MAN-016 AC-1: a dump with every non-goal member renders the same man pages: " & Man_Diff);
         Assert
           (Md_Diff = "",
            "REQ-MKDN-012 AC-1: a dump with every non-goal member renders the same Markdown pages: " & Md_Diff);
      end;
   end Test_Non_Goals_Are_Not_Rendered;

   --  @relation(REQ-MAN-012) @relation(REQ-MAN-015) @relation(FUNC-MAN-023)
   procedure Test_Section_Suppression (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.20 llr_22_man_pages.32 llr_22_man_pages.33 llr_22_man_pages.34 llr_22_man_pages.39
      --@covers llr_22_man_pages.40
      pragma Unreferenced (T);
      Options : Aclida_Docgen.Options.Tool_Options := Tool_Options (Aclida_Docgen.Options.Format_Man);
   begin
      Options.Suppress_Section (Aclida_Docgen.Options.Sec_Constraints) := True;
      Options.Suppress_Section (Aclida_Docgen.Options.Sec_Shortcuts) := True;
      Options.Suppress_Section (Aclida_Docgen.Options.Sec_Notes) := True;
      Options.Suppress_Section (Aclida_Docgen.Options.Sec_Metadata) := True;
      declare
         Root : constant String :=
           Page (Render (Fixture (False), Aclida_Docgen.Options.Format_Man, Options), "myapp.1");
      begin
         Assert
           (Root /= ""
            and then not Has (Root, ".SH CONSTRAINTS")
            and then not Has (Root, ".SH SHORTCUTS")
            and then not Has (Root, ".SH NOTES")
            and then not Has (Root, ".SH METADATA")
            and then Has (Root, ".SH ENVIRONMENT")
            and then Has (Root, ".SH AUTHORS"),
            "the four new sections are suppressed, the others stay: " & Root);
      end;
   end Test_Section_Suppression;

   --  @relation(REQ-MAN-012) @relation(REQ-MAN-015) @relation(REQ-MKDN-011) @relation(FUNC-MKDN-019)
   procedure Test_Absent_Facets_Omit_Sections (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_22_man_pages.32 llr_22_man_pages.33 llr_22_man_pages.34 llr_22_man_pages.39 llr_22_man_pages.40
      --@covers llr_23_markdown_docs.36 llr_23_markdown_docs.60 llr_23_markdown_docs.61
      pragma Unreferenced (T);
      Bare : constant String :=
        Q
          ("{ 'opencli': '0.1', 'schema': 'aclida-2', 'info': { 'title': 'bare', 'version': '' },"
           & " 'command': { 'name': 'bare', 'description': 'Bare app', 'options': ["
           & " { 'name': '--v', 'description': 'Verbose' } ] } }");
      Man  : constant String := Page (Man_Pages (Bare), "bare.1");
      Md   : constant String := Page (Md_Pages (Bare), "bare.md");
   begin
      Assert
        (not Has (Man, "CONSTRAINTS")
         and then not Has (Man, "SHORTCUTS")
         and then not Has (Man, "NOTES")
         and then not Has (Man, "METADATA")
         and then not Has (Man, "Value precedence"),
         "AC-8 / AC-5: no new heading without its facet: " & Man);
      Assert
        (not Has (Md, "## Constraints")
         and then not Has (Md, "## Shortcuts")
         and then not Has (Md, "## Notes")
         and then not Has (Md, "## Metadata")
         and then not Has (Md, "Value precedence"),
         "no new heading without its facet: " & Md);
   end Test_Absent_Facets_Omit_Sections;

   --  A fact rendered by one format and not by the other (other than a
   --  documented format difference) is a defect (REQ-MKDN-012).
   --  @relation(REQ-MKDN-012)
   procedure Test_Same_Facts_In_Both_Formats (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_23_markdown_docs.62 llr_23_markdown_docs.63
      pragma Unreferenced (T);
      Man : constant String := Page (Man_Pages (Fixture (False)), "myapp.1");
      Md  : constant String := Page (Md_Pages (Fixture (False)), "myapp.md");

      procedure Both (Fragment : String) is
      begin
         Assert (Has (Man, Fragment), "man states '" & Fragment & "'");
         Assert (Has (Md, Fragment), "Markdown states '" & Fragment & "'");
      end Both;
   begin
      Both ("must be given together or not at all.");
      Both ("is greater than");
      Both ("it is not true that");
      Both ("(not describable)");
      Both ("Reported as: ");
      Both ("(aliases: ");
      Both ("Retry count");
      Both ("X mode");
      Both ("Input files");
      Both ("Performance knobs");
      Both ("https://example.org");
      Both ("See the project website.");
      Both ("Value precedence: command line, then environment, then configuration providers");
      Both ("Shortcut providers, consulted in this order:");
      Both ("whatever its value, means true");
      Both ("use TARGET");
   end Test_Same_Facts_In_Both_Formats;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Facets_Test_Case));
      return Result;
   end Suite;

end Aclida_Docgen_Aclida2_Facets_Tests;
