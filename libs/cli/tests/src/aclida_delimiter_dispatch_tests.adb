-------------------------------------------------------------------------------
--  Aclida_Delimiter_Dispatch_Tests - "--" ends command processing; surplus
--  positional tokens are usage errors (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-006) @relation(FUNC-PARSE-023)

with Aclida.CLI.Native_Vectors;
with Aclida.UTF_8.Substitution;
with Aclida_Registry_Test_Support;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Ada.Containers.Indefinite_Holders;
with Ada.Strings;
with Ada.Strings.Fixed;

with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Context;
with Aclida.CLI.Execution;
with Aclida.CLI.I18n;
with Aclida.UTF_8;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Lexer.Test_Seam;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Parsing.Parser.Test_Seam;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.Containers.String_Vectors;

with Aclida_Parse_Support;

package body Aclida_Delimiter_Dispatch_Tests is

   function Words_Of (A1, A2 : Aclida.UTF_8.UTF_8_String) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (2);
   begin
      Aclida.Containers.String_Vectors.Append (Result, A1);
      Aclida.Containers.String_Vectors.Append (Result, A2);
      return Result;
   end Words_Of;

   function Words_Of (A1, A2, A3 : Aclida.UTF_8.UTF_8_String) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (3);
   begin
      Aclida.Containers.String_Vectors.Append (Result, A1);
      Aclida.Containers.String_Vectors.Append (Result, A2);
      Aclida.Containers.String_Vectors.Append (Result, A3);
      return Result;
   end Words_Of;

   package Args renames Aclida.CLI.Arguments;
   package Arity renames Aclida.CLI.Arity;
   package Cmd renames Aclida.CLI.Command;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Ctx renames Aclida.CLI.Context;
   package I18n renames Aclida.CLI.I18n;
   package AST renames Aclida.CLI.Parsing.AST;
   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Lex_Seam renames Aclida.CLI.Parsing.Lexer.Test_Seam;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Par_Seam renames Aclida.CLI.Parsing.Parser.Test_Seam;
   package Str_Vec renames Aclida.Containers.String_Vectors;

   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   use type Root.Exit_Code;
   use type Root.Early_Exit_Kind;

   UNEXPECTED_MSGID      : constant String := "unexpected argument '{0}'";
   UNKNOWN_COMMAND_MSGID : constant String := "unknown command '{0}'";
   SUGGESTION_ONE_MSGID  : constant String := "a similar command exists: '{0}'";
   SUGGESTION_MANY_MSGID : constant String := "similar commands exist: {0}";
   REWRITTEN_TEXT        : constant String := "UNERWARTETES ARGUMENT";

   --  "café" as raw UTF-8 bytes (U+00E9 = C3 A9).
   CAFE_UTF_8 : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);

   ---------------------------------------------------------------------------
   --  Handler spies (library level: a stored access-to-subprogram must
   --  denote a library-level procedure)
   ---------------------------------------------------------------------------

   Root_Ran              : Boolean := False;
   Sub_Ran               : Boolean := False;
   Sub2_Ran              : Boolean := False;
   Grp_Ran               : Boolean := False;
   Handler_Unknown_Count : Natural := Natural'Last;

   procedure Root_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Root_Ran := True;
      Handler_Unknown_Count := Ctx.Unknown_Parameter_Count (Context);
   end Root_Handler;

   procedure Sub_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Sub_Ran := True;
      Handler_Unknown_Count := Ctx.Unknown_Parameter_Count (Context);
   end Sub_Handler;

   procedure Sub2_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Sub2_Ran := True;
      Handler_Unknown_Count := Ctx.Unknown_Parameter_Count (Context);
   end Sub2_Handler;

   procedure Grp_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Grp_Ran := True;
      Handler_Unknown_Count := Ctx.Unknown_Parameter_Count (Context);
   end Grp_Handler;

   ---------------------------------------------------------------------------
   --  Translation-callback spy (Run's stderr is not capturable in-process:
   --  every user-facing message goes through the seam, so the spy sees the
   --  msgid, ctxt and params of each diagnostic).
   ---------------------------------------------------------------------------

   package Text_Holders is new Ada.Containers.Indefinite_Holders (Aclida.UTF_8.UTF_8_String);

   Spy_Unexpected_Calls       : Natural := 0;
   Spy_Unexpected_Param       : Text_Holders.Holder := Text_Holders.To_Holder ("");
   Spy_Unexpected_Ctxt        : Text_Holders.Holder := Text_Holders.To_Holder ("");
   Spy_Unexpected_Param_Count : Natural := 0;
   Spy_Unknown_Command_Calls  : Natural := 0;
   Spy_Unknown_Command_Param  : Text_Holders.Holder := Text_Holders.To_Holder ("");
   Spy_Suggestions            : Text_Holders.Holder := Text_Holders.To_Holder ("");
   Spy_Rewrite                : Boolean := False;

   procedure Reset_Spies is
   begin
      Root_Ran := False;
      Sub_Ran := False;
      Sub2_Ran := False;
      Grp_Ran := False;
      Handler_Unknown_Count := Natural'Last;
      Spy_Unexpected_Calls := 0;
      Spy_Unexpected_Param.Replace_Element ("");
      Spy_Unexpected_Ctxt.Replace_Element ("");
      Spy_Unexpected_Param_Count := 0;
      Spy_Unknown_Command_Calls := 0;
      Spy_Unknown_Command_Param.Replace_Element ("");
      Spy_Suggestions.Replace_Element ("");
      Spy_Rewrite := False;
   end Reset_Spies;

   function Spy_Translate (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      if I18n.Msgid (Request) = UNEXPECTED_MSGID then
         Spy_Unexpected_Calls := Spy_Unexpected_Calls + 1;
         Spy_Unexpected_Ctxt.Replace_Element (I18n.Msgctxt (Request));
         Spy_Unexpected_Param_Count := I18n.Param_Count (Request);
         if I18n.Param_Count (Request) >= 1 then
            Spy_Unexpected_Param.Replace_Element (I18n.Param (Request, 1));
         end if;
         if Spy_Rewrite then
            return REWRITTEN_TEXT;
         end if;
      elsif I18n.Msgid (Request) = UNKNOWN_COMMAND_MSGID then
         Spy_Unknown_Command_Calls := Spy_Unknown_Command_Calls + 1;
         if I18n.Param_Count (Request) >= 1 then
            Spy_Unknown_Command_Param.Replace_Element (I18n.Param (Request, 1));
         end if;
      elsif I18n.Msgid (Request) = SUGGESTION_ONE_MSGID or else I18n.Msgid (Request) = SUGGESTION_MANY_MSGID then
         if I18n.Param_Count (Request) >= 1 then
            Spy_Suggestions.Replace_Element (Spy_Suggestions.Element & I18n.Param (Request, 1) & String'(" "));
         end if;
      end if;
      return I18n.Msgid (Request);
   end Spy_Translate;

   ---------------------------------------------------------------------------
   --  Fixtures
   ---------------------------------------------------------------------------

   --  A root with Root_Handler and the translation spy installed.  The root
   --  is in command (normal) mode and carries the built-in help / version /
   --  completion sub-commands.
   function New_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "app", Description => "Delimiter fixture", Handler => Root_Handler'Access);
   begin
      Root.Set_Translation_Function (App, Spy_Translate'Access);
      return App;
   end New_App;

   --  Add a direct sub-command of the root and return its id.
   function Add_Sub
     (App : Root.Root_Command_Access; Name : String; Handler : Aclida.CLI.Execution.Command_Handler := null)
      return Cmd.Command_Id;

   function Add_Sub
     (App : Root.Root_Command_Access; Name : String; Handler : Aclida.CLI.Execution.Command_Handler := null)
      return Cmd.Command_Id
   is
      Sub : Cmd.Command := Cmd.Make_Command (Name, "sub-command");
      Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (App, Sub, Id, Handler);
      return Id;
   end Add_Sub;

   function New_Pos (Name : String) return Args.Argument_Access
   is (String_Args.Create_Argument (Name => Name, Description => "positional"));

   function New_Variadic (Name : String) return Args.Argument_Access
   is (String_Args.Create_Argument (Name => Name, Description => "variadic", Arity_In => Arity.Any_Count));

   --  Split a space-separated ASCII command line into user argv tokens, as text (the lexer's input).
   function Text_Argv (Line : String) return Str_Vec.Vector is
      V     : Str_Vec.Vector := Str_Vec.Empty_Vector (10);
      First : Positive := Line'First;
   begin
      for I in Line'Range loop
         if Line (I) = ' ' then
            if I > First then
               Str_Vec.Append (V, Aclida.UTF_8.Substitution.To_Well_Formed (Line (First .. I - 1)));
            end if;
            First := I + 1;
         end if;
      end loop;
      if First <= Line'Last then
         Str_Vec.Append (V, Aclida.UTF_8.Substitution.To_Well_Formed (Line (First .. Line'Last)));
      end if;
      return V;
   end Text_Argv;

   --  Split a space-separated ASCII command line into user argv tokens, as native octets (Run's input).
   function Argv (Line : String) return Aclida.CLI.Native_Vectors.Vector is
      V     : Aclida.CLI.Native_Vectors.Vector;
      First : Positive := Line'First;
   begin
      for I in Line'Range loop
         if Line (I) = ' ' then
            if I > First then
               Aclida.CLI.Native_Vectors.Append (V, Line (First .. I - 1));
            end if;
            First := I + 1;
         end if;
      end loop;
      if First <= Line'Last then
         Aclida.CLI.Native_Vectors.Append (V, Line (First .. Line'Last));
      end if;
      return V;
   end Argv;

   function Cafe return Aclida.UTF_8.UTF_8_String is
   begin
      Assert (Aclida.UTF_8.Is_Well_Formed (CAFE_UTF_8), "fixture: ""café"" must be well-formed UTF-8");
      return CAFE_UTF_8;
   end Cafe;

   --  Parse an argv through the Tokenize_Args path (the one Run uses).
   function Parse_Argv (Line : String) return AST.Parse_Tree is
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize_Args (Text_Argv (Line));
   begin
      Assert (Lex.Is_Success (Lex_Result), "Lexer should succeed for: " & Line);
      declare
         Parse_Result : constant Par.Parse_Result := Par_Seam.Parse (Lex_Result.Tokens);
      begin
         Assert (Par.Is_Success (Parse_Result), "Parser should succeed for: " & Line);
         return Parse_Result.Tree;
      end;
   end Parse_Argv;

   --  Registry:  myapp -> serve -> {start, stop};  myapp -> config
   procedure Fill_Test_Registry (Registry : out Cmd.Command_Registry) is
      Root_Id, Serve_Id, Other_Id : Cmd.Command_Id;
      Root_Cmd                    : constant Cmd.Command := Cmd.Make_Root_Command ("myapp", "My Application");
      Serve_Cmd                   : Cmd.Command := Cmd.Make_Command ("serve", "Server commands");
      Start_Cmd                   : Cmd.Command := Cmd.Make_Command ("start", "Start");
      Stop_Cmd                    : Cmd.Command := Cmd.Make_Command ("stop", "Stop");
      Config_Cmd                  : Cmd.Command := Cmd.Make_Command ("config", "Config");
   begin
      Cmd.Initialize_Root (Registry, Root_Cmd, Root_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Serve_Cmd, Serve_Id);
      Cmd.Add_Subcommand (Registry, Serve_Id, Start_Cmd, Other_Id);
      Cmd.Add_Subcommand (Registry, Serve_Id, Stop_Cmd, Other_Id);
      Cmd.Add_Subcommand (Registry, Root_Id, Config_Cmd, Other_Id);
   end Fill_Test_Registry;

   function Create_Test_Registry return Aclida_Registry_Test_Support.Scoped_Registry is
   begin
      return Result : Aclida_Registry_Test_Support.Scoped_Registry do
         Fill_Test_Registry (Result.Ref.all);
      end return;
   end Create_Test_Registry;

   --  Add a sub-command under Parent_Id and return its id.
   function Add_Nested
     (App       : Root.Root_Command_Access;
      Parent_Id : Cmd.Command_Id;
      Name      : String;
      Handler   : Aclida.CLI.Execution.Command_Handler := null) return Cmd.Command_Id
   is
      Sub : Cmd.Command := Cmd.Make_Command (Name, "nested sub-command");
      Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (App, Parent_Id, Sub, Id, Handler);
      return Id;
   end Add_Nested;

   --  Common assertions for the usage-error path of FUNC-PARSE-023.
   procedure Assert_Unexpected (Code : Root.Exit_Code; Token : Aclida.UTF_8.UTF_8_String; Label : String) is
   begin
      Assert (Code = Root.Exit_Usage_Error, Label & ": exit code must be Exit_Usage_Error");
      Assert
        (Spy_Unexpected_Calls = 1,
         Label
         & ": the 'Unexpected argument' msgid must be emitted exactly once, got"
         & Natural'Image (Spy_Unexpected_Calls));
      Assert
        (Spy_Unexpected_Param.Element = Token,
         Label & ": the diagnostic must name '" & Token & "', got '" & Spy_Unexpected_Param.Element & "'");
      Assert (Spy_Unknown_Command_Calls = 0, Label & ": 'Unknown command' must NOT be reported");
   end Assert_Unexpected;

   procedure Assert_No_Handler_Ran (Label : String) is
   begin
      Assert
        (not Root_Ran and then not Sub_Ran and then not Sub2_Ran and then not Grp_Ran,
         Label & ": no command handler may run");
   end Assert_No_Handler_Ran;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Delimiter_Dispatch_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Delimiter_Dispatch_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Delimiter_Dispatch_Test);
   overriding
   procedure Set_Up (T : in out Delimiter_Dispatch_Test);
   overriding
   procedure Tear_Down (T : in out Delimiter_Dispatch_Test);

   overriding
   function Name (T : Delimiter_Dispatch_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Delimiter operand dispatch & unexpected positionals (FUNC-PARSE-006/023)");
   end Name;

   overriding
   procedure Set_Up (T : in out Delimiter_Dispatch_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
   end Set_Up;

   --  Never leak the process-wide seam into another suite.
   overriding
   procedure Tear_Down (T : in out Delimiter_Dispatch_Test) is
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      Reset_Spies;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Unit: AST delimiter position  @relation(FUNC-PARSE-006)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-006)
   procedure Test_Empty_Tree_Has_No_Delimiter_Index (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Tree : constant AST.Parse_Tree := AST.Empty_Tree;
   begin
      Assert (not Tree.Has_Delimiter, "empty tree: no delimiter");
      Assert (Tree.Delimiter_Index = 0, "empty tree: Delimiter_Index = 0");
      Assert (AST.Command_Word_Limit (Tree) = 0, "empty tree: Command_Word_Limit = 0");
   end Test_Empty_Tree_Has_No_Delimiter_Index;

   --  @relation(FUNC-PARSE-006)
   procedure Test_Mark_Delimiter_Records_First_Position_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Tree : AST.Parse_Tree := AST.Empty_Tree;
   begin
      AST.Add_Argument (Tree, "a");
      AST.Add_Argument (Tree, "b");
      AST.Mark_Delimiter (Tree);
      Assert (Tree.Has_Delimiter, "Mark_Delimiter sets Has_Delimiter");
      Assert (Tree.Delimiter_Index = 2, "first -- recorded after 2 positionals, got" & Tree.Delimiter_Index'Image);
      AST.Add_Argument (Tree, "c");
      AST.Mark_Delimiter (Tree);
      AST.Add_Argument (Tree, "d");
      Assert
        (Tree.Delimiter_Index = 2,
         "a later Mark_Delimiter must not move the position, got" & Tree.Delimiter_Index'Image);
      Assert (Tree.Argument_Count = 4, "Mark_Delimiter must not change Argument_Count");
      Assert (AST.Command_Word_Limit (Tree) = 2, "Command_Word_Limit = first delimiter position");
   end Test_Mark_Delimiter_Records_First_Position_Only;

   --  @relation(FUNC-PARSE-006)
   procedure Test_Delimiter_Index_After_Leading_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Tree : constant AST.Parse_Tree := Parse_Argv ("a -- b c");
   begin
      Assert (Tree.Has_Delimiter, "a -- b c: delimiter present");
      Assert (Tree.Argument_Count = 3, "a -- b c: 3 positionals");
      Assert (Tree.Delimiter_Index = 1, "a -- b c: Delimiter_Index = 1, got" & Tree.Delimiter_Index'Image);
      Assert (AST.Command_Word_Limit (Tree) = 1, "a -- b c: Command_Word_Limit = 1");
   end Test_Delimiter_Index_After_Leading_Word;

   --  @relation(FUNC-PARSE-006)
   procedure Test_Delimiter_Index_At_Start (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Tree : constant AST.Parse_Tree := Parse_Argv ("-- x");
   begin
      Assert (Tree.Has_Delimiter, "-- x: delimiter present");
      Assert (Tree.Argument_Count = 1, "-- x: 1 positional");
      Assert (Tree.Delimiter_Index = 0, "-- x: Delimiter_Index = 0, got" & Tree.Delimiter_Index'Image);
      Assert (AST.Command_Word_Limit (Tree) = 0, "-- x: no command word");
   end Test_Delimiter_Index_At_Start;

   --  @relation(FUNC-PARSE-006)
   procedure Test_No_Delimiter_Limit_Is_Argument_Count (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Tree : constant AST.Parse_Tree := Parse_Argv ("a b");
   begin
      Assert (not Tree.Has_Delimiter, "a b: no delimiter");
      Assert (Tree.Delimiter_Index = 0, "a b: Delimiter_Index = 0");
      Assert (AST.Command_Word_Limit (Tree) = 2, "a b: every positional may be a command word");
   end Test_No_Delimiter_Limit_Is_Argument_Count;

   --  @relation(FUNC-PARSE-006)
   procedure Test_Second_Delimiter_Is_Operand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Tree : constant AST.Parse_Tree := Parse_Argv ("a -- b -- c");
   begin
      Assert
        (Tree.Argument_Count = 4,
         "a -- b -- c: 4 positionals (second -- is an operand), got" & Tree.Argument_Count'Image);
      Assert (Aclida_Parse_Support.Argument_Text (Tree, 3) = "--", "a -- b -- c: 3rd positional is the literal --");
      Assert (Tree.Delimiter_Index = 1, "a -- b -- c: Delimiter_Index = 1");
      Assert (AST.Command_Word_Limit (Tree) = 1, "a -- b -- c: Command_Word_Limit = 1");
   end Test_Second_Delimiter_Is_Operand;

   ---------------------------------------------------------------------------
   --  Unit: Resolve_Command bounded by "--"  @relation(FUNC-PARSE-006)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-006)
   procedure Test_Resolve_Stops_At_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Test_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      Result      : constant Cmd.Resolution_Result :=
        Cmd.Resolve_Command (Test_Holder.Ref.all, Parse_Argv ("serve -- start"));
   begin
      Assert (Cmd.Is_Resolved (Result), "serve -- start must resolve");
      Assert
        (Cmd.Path_Length (Result.Path) = 2,
         "serve -- start: path is root + serve only, got length" & Cmd.Path_Length (Result.Path)'Image);
      Assert
        (Result.Remaining_Args = 2,
         "serve -- start: binding starts at 'start' (index 2), got" & Result.Remaining_Args'Image);
   end Test_Resolve_Stops_At_Delimiter;

   --  @relation(FUNC-PARSE-006)
   procedure Test_Resolve_Delimiter_First (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Test_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      Result      : constant Cmd.Resolution_Result :=
        Cmd.Resolve_Command (Test_Holder.Ref.all, Parse_Argv ("-- serve"));
   begin
      Assert (Cmd.Is_Resolved (Result), "-- serve must resolve (to the root)");
      Assert
        (Cmd.Path_Length (Result.Path) = 1,
         "-- serve: path is the root only, got length" & Cmd.Path_Length (Result.Path)'Image);
      Assert (Result.Remaining_Args = 1, "-- serve: binding starts at index 1, got" & Result.Remaining_Args'Image);
   end Test_Resolve_Delimiter_First;

   --  @relation(FUNC-PARSE-006)
   procedure Test_Resolve_Nested_Before_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Test_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      Result      : constant Cmd.Resolution_Result :=
        Cmd.Resolve_Command (Test_Holder.Ref.all, Parse_Argv ("serve start -- stop"));
   begin
      Assert (Cmd.Is_Resolved (Result), "serve start -- stop must resolve");
      Assert (Cmd.Path_Length (Result.Path) = 3, "serve start -- stop: path root/serve/start");
      Assert (Result.Remaining_Args = 3, "serve start -- stop: binding starts at 'stop' (index 3)");
   end Test_Resolve_Nested_Before_Delimiter;

   --  @relation(FUNC-PARSE-006)
   procedure Test_Resolve_Without_Delimiter_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: control case for llr_8_parse.8; this routine has no delimiter and asserts normal resolution
      pragma Unreferenced (T);
      Test_Holder : constant Aclida_Registry_Test_Support.Scoped_Registry := Create_Test_Registry;
      Result      : constant Cmd.Resolution_Result :=
        Cmd.Resolve_Command (Test_Holder.Ref.all, Parse_Argv ("serve start"));
   begin
      Assert (Cmd.Is_Resolved (Result), "serve start must resolve");
      Assert (Cmd.Path_Length (Result.Path) = 3, "serve start: path root/serve/start (unchanged)");
   end Test_Resolve_Without_Delimiter_Unchanged;

   ---------------------------------------------------------------------------
   --  Unit: Should_Early_Exit stops at "--"  @relation(FUNC-PARSE-006)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-006)
   procedure Test_Early_Exit_Ignores_Help_After_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Long_Form  : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("--", "--help");
      Short_Form : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("--", "-h");
   begin
      Assert (Root.Should_Early_Exit (Long_Form, 'h', 'V') = Root.Continue, "-- --help must not request help");
      Assert (Root.Should_Early_Exit (Short_Form, 'h', 'V') = Root.Continue, "-- -h must not request help");
   end Test_Early_Exit_Ignores_Help_After_Delimiter;

   --  @relation(FUNC-PARSE-006)
   procedure Test_Early_Exit_Ignores_Version_After_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Long_Form  : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("--", "--version");
      Short_Form : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("x", "--", "-V");
   begin
      Assert (Root.Should_Early_Exit (Long_Form, 'h', 'V') = Root.Continue, "-- --version must not request version");
      Assert (Root.Should_Early_Exit (Short_Form, 'h', 'V') = Root.Continue, "x -- -V must not request version");
   end Test_Early_Exit_Ignores_Version_After_Delimiter;

   --  @relation(FUNC-PARSE-006)
   procedure Test_Early_Exit_Before_Delimiter_Still_Works (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      Help_First    : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("--help", "--", "x");
      Version_First : constant Aclida.Containers.String_Vectors.Vector := Words_Of ("--version", "--", "x");
   begin
      Assert (Root.Should_Early_Exit (Help_First, 'h', 'V') = Root.Show_Help, "--help -- x must request help");
      Assert
        (Root.Should_Early_Exit (Version_First, 'h', 'V') = Root.Show_Version, "--version -- x must request version");
   end Test_Early_Exit_Before_Delimiter_Still_Works;

   ---------------------------------------------------------------------------
   --  Run: FUNC-PARSE-006 acceptance criteria
   ---------------------------------------------------------------------------

   --  AC1 (and 023-AC10 twin): app -- help binds "help".
   --  @relation(FUNC-PARSE-006)
   procedure Test_Delimiter_Help_Word_Binds_As_Operand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Pos  : constant Args.Argument_Access := New_Pos ("word");
      Code : Root.Exit_Code;
   begin
      Root.Add_Argument (App, Pos);
      Code := Root.Run (App, Argv ("-- help"));
      Assert (Code = Root.Exit_Success, "app -- help must succeed");
      Assert (Root_Ran, "app -- help must run the root handler (help NOT printed)");
      Assert
        (String_Args.Has_Value (Pos) and then String_Args.Get_Value (Pos) = "help",
         "app -- help must bind 'help' to the positional");
   end Test_Delimiter_Help_Word_Binds_As_Operand;

   --  AC1 variant: the built-in "completion" sub-command is never resolved after "--".
   --  @relation(FUNC-PARSE-006)
   procedure Test_Delimiter_Completion_Word_Binds_As_Operand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Pos  : constant Args.Argument_Access := New_Pos ("word");
      Code : Root.Exit_Code;
   begin
      Root.Add_Argument (App, Pos);
      Code := Root.Run (App, Argv ("-- completion"));
      Assert (Code = Root.Exit_Success, "app -- completion must succeed");
      Assert (Root_Ran, "app -- completion must run the root handler");
      Assert
        (String_Args.Has_Value (Pos) and then String_Args.Get_Value (Pos) = "completion",
         "app -- completion must bind 'completion' to the positional");
   end Test_Delimiter_Completion_Word_Binds_As_Operand;

   --  AC2 / 023-AC1: app -- foo on a root with sub-commands and no positional.
   --  @relation(FUNC-PARSE-006) @relation(FUNC-PARSE-023)
   procedure Test_Delimiter_Operand_Without_Positional_Is_Unexpected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.26 llr_8_parse.8
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Code   : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Code := Root.Run (App, Argv ("-- foo"));
      Assert_Unexpected (Code, "foo", "app -- foo");
      Assert_No_Handler_Ran ("app -- foo");
   end Test_Delimiter_Operand_Without_Positional_Is_Unexpected;

   --  AC3: app sub -- sub2 binds "sub2" to sub's positional.
   --  @relation(FUNC-PARSE-006)
   procedure Test_Subcommand_Name_After_Delimiter_Binds_To_Sub_Positional (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Sub_Id  : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Sub2_Id : constant Cmd.Command_Id := Add_Nested (App, Sub_Id, "sub2", Sub2_Handler'Access);
      Top2_Id : constant Cmd.Command_Id := Add_Sub (App, "sub2", Sub2_Handler'Access);
      Pos     : constant Args.Argument_Access := New_Pos ("target");
      Code    : Root.Exit_Code;
      pragma Unreferenced (Sub2_Id, Top2_Id);
   begin
      Root.Add_Argument (App, Sub_Id, Pos);
      Code := Root.Run (App, Argv ("sub -- sub2"));
      Assert (Code = Root.Exit_Success, "app sub -- sub2 must succeed");
      Assert (Sub_Ran, "app sub -- sub2 must run sub's handler");
      Assert (not Sub2_Ran, "app sub -- sub2 must NOT run sub2's handler");
      Assert
        (String_Args.Has_Value (Pos) and then String_Args.Get_Value (Pos) = "sub2",
         "app sub -- sub2 must bind 'sub2' to sub's positional");
   end Test_Subcommand_Name_After_Delimiter_Binds_To_Sub_Positional;

   --  AC4: hybrid app -- sub binds to the root positional.
   --  @relation(FUNC-PARSE-006)
   procedure Test_Hybrid_Delimiter_Sub_Binds_To_Root (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Pos    : constant Args.Argument_Access := New_Pos ("target");
      Code   : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Root.Set_Hybrid_Mode (App);
      Root.Add_Argument (App, Pos);
      Code := Root.Run (App, Argv ("-- sub"));
      Assert (Code = Root.Exit_Success, "hybrid app -- sub must succeed");
      Assert (Root_Ran, "hybrid app -- sub must run the root handler");
      Assert (not Sub_Ran, "hybrid app -- sub must NOT run sub's handler");
      Assert
        (String_Args.Has_Value (Pos) and then String_Args.Get_Value (Pos) = "sub",
         "hybrid app -- sub must bind 'sub' to the root positional");
   end Test_Hybrid_Delimiter_Sub_Binds_To_Root;

   --  AC5: direct app -- version binds "version".
   --  @relation(FUNC-PARSE-006)
   procedure Test_Direct_Delimiter_Version_Binds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Pos  : constant Args.Argument_Access := New_Pos ("word");
      Code : Root.Exit_Code;
   begin
      Root.Set_Direct_Mode (App);
      Root.Add_Argument (App, Pos);
      Code := Root.Run (App, Argv ("-- version"));
      Assert (Code = Root.Exit_Success, "direct app -- version must succeed");
      Assert (Root_Ran, "direct app -- version must run the root handler (version NOT printed)");
      Assert
        (String_Args.Has_Value (Pos) and then String_Args.Get_Value (Pos) = "version",
         "direct app -- version must bind 'version' to the positional");
   end Test_Direct_Delimiter_Version_Binds;

   --  AC6: app -- --help binds "--help".
   --  @relation(FUNC-PARSE-006)
   procedure Test_Delimiter_Help_Flag_Binds_As_Operand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Pos  : constant Args.Argument_Access := New_Pos ("word");
      Code : Root.Exit_Code;
   begin
      Root.Add_Argument (App, Pos);
      Code := Root.Run (App, Argv ("-- --help"));
      Assert (Code = Root.Exit_Success, "app -- --help must succeed");
      Assert (Root_Ran, "app -- --help must run the root handler (help NOT printed)");
      Assert
        (String_Args.Has_Value (Pos) and then String_Args.Get_Value (Pos) = "--help",
         "app -- --help must bind '--help' to the positional");
   end Test_Delimiter_Help_Flag_Binds_As_Operand;

   --  AC6 (version flag): app -- -V binds "-V".
   --  @relation(FUNC-PARSE-006)
   procedure Test_Delimiter_Version_Flag_Binds_As_Operand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Pos  : constant Args.Argument_Access := New_Pos ("word");
      Code : Root.Exit_Code;
   begin
      Root.Add_Argument (App, Pos);
      Code := Root.Run (App, Argv ("-- -V"));
      Assert (Code = Root.Exit_Success, "app -- -V must succeed");
      Assert (Root_Ran, "app -- -V must run the root handler (version NOT printed)");
      Assert
        (String_Args.Has_Value (Pos) and then String_Args.Get_Value (Pos) = "-V",
         "app -- -V must bind '-V' to the positional");
   end Test_Delimiter_Version_Flag_Binds_As_Operand;

   --  AC7: app -- a -- b binds a, --, b to a variadic positional.
   --  @relation(FUNC-PARSE-006)
   procedure Test_Second_Delimiter_Bound_As_Variadic_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Pos  : constant Args.Argument_Access := New_Variadic ("items");
      Code : Root.Exit_Code;
   begin
      Root.Add_Argument (App, Pos);
      Code := Root.Run (App, Argv ("-- a -- b"));
      Assert (Code = Root.Exit_Success, "app -- a -- b must succeed");
      Assert (Root_Ran, "app -- a -- b must run the root handler");
      Assert
        (String_Args.Value_Count (Pos) = 3,
         "app -- a -- b must bind 3 values, got" & String_Args.Value_Count (Pos)'Image);
      Assert (String_Args.Get_Value_At (Pos, 1) = "a", "1st value must be 'a'");
      Assert (String_Args.Get_Value_At (Pos, 2) = "--", "2nd value must be the literal '--'");
      Assert (String_Args.Get_Value_At (Pos, 3) = "b", "3rd value must be 'b'");
   end Test_Second_Delimiter_Bound_As_Variadic_Value;

   --  AC8: without "--", app help still prints help.
   --  @relation(FUNC-PARSE-006)
   procedure Test_Help_Without_Delimiter_Still_Prints_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.6 llr_12_help.30
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Code   : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Code := Root.Run (App, Argv ("help"));
      Assert (Code = Root.Exit_Success, "app help must succeed");
      Assert (not Root_Ran, "app help must print help, not run the root handler");
      Assert (Spy_Unexpected_Calls = 0, "app help must not report an unexpected argument");
   end Test_Help_Without_Delimiter_Still_Prints_Help;

   --  AC8: without "--", app sub x still resolves sub.
   --  @relation(FUNC-PARSE-006)
   procedure Test_Sub_Without_Delimiter_Still_Resolves (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: sub-command resolution without a delimiter; llr_8_parse.8 governs only the delimiter case
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Pos    : constant Args.Argument_Access := New_Pos ("target");
      Code   : Root.Exit_Code;
   begin
      Root.Add_Argument (App, Sub_Id, Pos);
      Code := Root.Run (App, Argv ("sub x"));
      Assert (Code = Root.Exit_Success, "app sub x must succeed");
      Assert (Sub_Ran and then not Root_Ran, "app sub x must run sub's handler");
      Assert
        (String_Args.Has_Value (Pos) and then String_Args.Get_Value (Pos) = "x",
         "app sub x must bind 'x' to sub's positional");
   end Test_Sub_Without_Delimiter_Still_Resolves;

   --  R2-T (A37): a root declaring BOTH a sub-command "x" and a positional
   --  argument: the word "x" selects the sub-command, it is never bound to
   --  the positional; a non-matching word follows llr_8_parse.27 (command
   --  mode: unknown command; hybrid mode: bound to the positional).
   procedure Test_Subcommand_Has_Priority_Over_Positional (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.7
      pragma Unreferenced (T);
      Code : Root.Exit_Code;
   begin
      --  Command mode (the default): "x" selects the sub-command.
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "x", Sub_Handler'Access);
         Pos    : constant Args.Argument_Access := New_Pos ("word");
         pragma Unreferenced (Sub_Id);
      begin
         Root.Add_Argument (App, Pos);
         Code := Root.Run (App, Argv ("x"));
         Assert (Code = Root.Exit_Success, "cmd-mode app x must succeed");
         Assert (Sub_Ran, "cmd-mode app x must select the sub-command x");
         Assert (not Root_Ran, "cmd-mode app x must not run the root handler");
         Assert (not String_Args.Has_Value (Pos), "cmd-mode app x must not bind 'x' to the root positional");
      end;

      --  Command mode, non-matching word: unknown command, nothing bound.
      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "x", Sub_Handler'Access);
         Pos    : constant Args.Argument_Access := New_Pos ("word");
         pragma Unreferenced (Sub_Id);
      begin
         Root.Add_Argument (App, Pos);
         Code := Root.Run (App, Argv ("y"));
         Assert (Code = Root.Exit_Usage_Error, "cmd-mode app y must be a usage error");
         Assert
           (Spy_Unknown_Command_Calls >= 1 and then Spy_Unknown_Command_Param.Element = "y",
            "cmd-mode app y must report Unknown command 'y'");
         Assert_No_Handler_Ran ("cmd-mode app y");
         Assert (not String_Args.Has_Value (Pos), "cmd-mode app y must not bind 'y'");
      end;

      --  Hybrid mode: the sub-command still wins over the positional.
      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "x", Sub_Handler'Access);
         Pos    : constant Args.Argument_Access := New_Pos ("word");
         pragma Unreferenced (Sub_Id);
      begin
         Root.Set_Hybrid_Mode (App);
         Root.Add_Argument (App, Pos);
         Code := Root.Run (App, Argv ("x"));
         Assert (Code = Root.Exit_Success, "hybrid app x must succeed");
         Assert (Sub_Ran and then not Root_Ran, "hybrid app x must select the sub-command x");
         Assert (not String_Args.Has_Value (Pos), "hybrid app x must not bind 'x' to the root positional");
      end;

      --  Hybrid mode, non-matching word: bound to the root positional.
      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "x", Sub_Handler'Access);
         Pos    : constant Args.Argument_Access := New_Pos ("word");
         pragma Unreferenced (Sub_Id);
      begin
         Root.Set_Hybrid_Mode (App);
         Root.Add_Argument (App, Pos);
         Code := Root.Run (App, Argv ("y"));
         Assert (Code = Root.Exit_Success, "hybrid app y must succeed");
         Assert (Root_Ran and then not Sub_Ran, "hybrid app y must run the root handler");
         Assert
           (String_Args.Has_Value (Pos) and then String_Args.Get_Value (Pos) = "y",
            "hybrid app y must bind 'y' to the root positional");
      end;
   end Test_Subcommand_Has_Priority_Over_Positional;

   ---------------------------------------------------------------------------
   --  Run: FUNC-PARSE-023 acceptance criteria
   ---------------------------------------------------------------------------

   --  AC2: app sub extra on a leaf sub without positional.
   --  @relation(FUNC-PARSE-023)
   procedure Test_Leaf_Sub_Extra_Is_Unexpected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.26
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Code   : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Code := Root.Run (App, Argv ("sub extra"));
      Assert_Unexpected (Code, "extra", "app sub extra");
      Assert_No_Handler_Ran ("app sub extra");
   end Test_Leaf_Sub_Extra_Is_Unexpected;

   --  AC3: direct app a b with exactly one positional.
   --  @relation(FUNC-PARSE-023)
   procedure Test_Direct_Surplus_Is_Unexpected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.26
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Pos  : constant Args.Argument_Access := New_Pos ("word");
      Code : Root.Exit_Code;
   begin
      Root.Set_Direct_Mode (App);
      Root.Add_Argument (App, Pos);
      Code := Root.Run (App, Argv ("a b"));
      Assert_Unexpected (Code, "b", "direct app a b");
      Assert_No_Handler_Ran ("direct app a b");
   end Test_Direct_Surplus_Is_Unexpected;

   --  AC4: app sub a -- b c reports the first surplus token only.
   --  @relation(FUNC-PARSE-023)
   procedure Test_Surplus_After_Delimiter_Reports_First_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.26
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Pos    : constant Args.Argument_Access := New_Pos ("target");
      Code   : Root.Exit_Code;
   begin
      Root.Add_Argument (App, Sub_Id, Pos);
      Code := Root.Run (App, Argv ("sub a -- b c"));
      Assert_Unexpected (Code, "b", "app sub a -- b c");
      Assert_No_Handler_Ran ("app sub a -- b c");
   end Test_Surplus_After_Delimiter_Reports_First_Only;

   --  AC5 / AC14 (amended, KI-007): app foo on a root whose only
   --  sub-commands are the built-ins reports an unexpected argument.
   --  @relation(FUNC-PARSE-023)
   procedure Test_Unknown_Command_On_Builtins_Only_Root (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.26
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Code : Root.Exit_Code;
   begin
      Code := Root.Run (App, Argv ("foo"));
      Assert_Unexpected (Code, "foo", "app foo (built-ins only)");
      Assert (Spy_Unknown_Command_Calls = 0, "app foo must NOT report Unknown command");
      Assert_No_Handler_Ran ("app foo");
   end Test_Unknown_Command_On_Builtins_Only_Root;

   --  AC6: app sub extra --help: the help flag wins.
   --  @relation(FUNC-PARSE-023)
   procedure Test_Help_Flag_Wins_Over_Surplus (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: built-in --help early exit takes precedence over a surplus token; no parsed surplus error is
      --  reported
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Code   : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Code := Root.Run (App, Argv ("sub extra --help"));
      Assert (Code = Root.Exit_Success, "app sub extra --help must print help and succeed");
      Assert (Spy_Unexpected_Calls = 0, "app sub extra --help must NOT report Unexpected argument");
      Assert_No_Handler_Ran ("app sub extra --help");
   end Test_Help_Flag_Wins_Over_Surplus;

   --  AC7: app files a b c d with an unbounded variadic: no error.
   --  @relation(FUNC-PARSE-023)
   procedure Test_Variadic_Absorbs_All_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: a variadic positional absorbs every token, so no surplus token exists to report
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Files_Id : constant Cmd.Command_Id := Add_Sub (App, "files", Sub_Handler'Access);
      Pos      : constant Args.Argument_Access := New_Variadic ("paths");
      Code     : Root.Exit_Code;
   begin
      Root.Add_Argument (App, Files_Id, Pos);
      Code := Root.Run (App, Argv ("files a b c d"));
      Assert (Code = Root.Exit_Success, "app files a b c d must succeed");
      Assert (Sub_Ran, "app files a b c d must run the handler");
      Assert
        (String_Args.Value_Count (Pos) = 4, "all four values must be bound, got" & String_Args.Value_Count (Pos)'Image);
      Assert (Spy_Unexpected_Calls = 0, "no Unexpected argument for a variadic");
   end Test_Variadic_Absorbs_All_Values;

   --  AC8 helper: run the four Strict-mode surplus scenarios (AC1..AC4)
   --  under Mode and assert they are silently ignored.
   procedure Check_Surplus_Ignored (Mode : Par.Unknown_Parameter_Mode; Label : String) is
      Code : Root.Exit_Code;

      --  Collector mode collects the surplus tokens (FUNC-PARSE-023,
      --  amended); Permissive mode ignores them.
      function Collected (N : Natural) return Natural
      is (if Par."=" (Mode, Par.Mode_Collector) then N else 0);
   begin
      --  AC1 shape: app -- foo (sub-commands, no positional)
      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         pragma Unreferenced (Sub_Id);
      begin
         Root.Set_Unknown_Parameter_Mode (App, Mode);
         Code := Root.Run (App, Argv ("-- foo"));
         Assert (Code = Root.Exit_Success, Label & " app -- foo: must succeed");
         Assert (Root_Ran, Label & " app -- foo: the root handler must run");
         Assert (Handler_Unknown_Count = Collected (1), Label & " app -- foo: 'foo' collected only in Collector mode");
         Assert (Spy_Unexpected_Calls = 0, Label & " app -- foo: no Unexpected argument");
      end;

      --  AC2 shape: app sub extra (leaf, no positional)
      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         pragma Unreferenced (Sub_Id);
      begin
         Root.Set_Unknown_Parameter_Mode (App, Mode);
         Code := Root.Run (App, Argv ("sub extra"));
         Assert (Code = Root.Exit_Success, Label & " app sub extra: must succeed");
         Assert (Sub_Ran, Label & " app sub extra: sub's handler must run");
         Assert
           (Handler_Unknown_Count = Collected (1), Label & " app sub extra: 'extra' collected only in Collector mode");
         Assert (Spy_Unexpected_Calls = 0, Label & " app sub extra: no Unexpected argument");
      end;

      --  AC3 shape: direct app a b (one positional)
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
         Pos : constant Args.Argument_Access := New_Pos ("word");
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Argument (App, Pos);
         Root.Set_Unknown_Parameter_Mode (App, Mode);
         Code := Root.Run (App, Argv ("a b"));
         Assert (Code = Root.Exit_Success, Label & " direct app a b: must succeed");
         Assert (Root_Ran, Label & " direct app a b: the root handler must run");
         Assert
           (String_Args.Value_Count (Pos) = 1 and then String_Args.Get_Value (Pos) = "a",
            Label & " direct app a b: only 'a' is bound");
         Assert
           (Handler_Unknown_Count = Collected (1), Label & " direct app a b: 'b' collected only in Collector mode");
         Assert (Spy_Unexpected_Calls = 0, Label & " direct app a b: no Unexpected argument");
      end;

      --  AC4 shape: app sub a -- b c (sub has one positional)
      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         Pos    : constant Args.Argument_Access := New_Pos ("target");
      begin
         Root.Add_Argument (App, Sub_Id, Pos);
         Root.Set_Unknown_Parameter_Mode (App, Mode);
         Code := Root.Run (App, Argv ("sub a -- b c"));
         Assert (Code = Root.Exit_Success, Label & " app sub a -- b c: must succeed");
         Assert (Sub_Ran, Label & " app sub a -- b c: sub's handler must run");
         Assert
           (String_Args.Value_Count (Pos) = 1 and then String_Args.Get_Value (Pos) = "a",
            Label & " app sub a -- b c: only 'a' is bound");
         Assert
           (Handler_Unknown_Count = Collected (2),
            Label & " app sub a -- b c: 'b', 'c' collected only in Collector mode");
         Assert (Spy_Unexpected_Calls = 0, Label & " app sub a -- b c: no Unexpected argument");
      end;
   end Check_Surplus_Ignored;

   --  AC8 (Permissive).
   --  @relation(FUNC-PARSE-023)
   procedure Test_Permissive_Mode_Ignores_Surplus (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.28
      pragma Unreferenced (T);
   begin
      Check_Surplus_Ignored (Par.Mode_Permissive, "Permissive");
   end Test_Permissive_Mode_Ignores_Surplus;

   --  AC8 (Collector).
   --  @relation(FUNC-PARSE-023)
   procedure Test_Collector_Mode_Ignores_Surplus (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.28
      pragma Unreferenced (T);
   begin
      Check_Surplus_Ignored (Par.Mode_Collector, "Collector");
   end Test_Collector_Mode_Ignores_Surplus;

   --  AC9: the new msgid goes through the translation callback.
   --  @relation(FUNC-PARSE-023)
   procedure Test_Unexpected_Msgid_Routed_Through_Callback (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.26
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Code   : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Spy_Rewrite := True;
      Code := Root.Run (App, Argv ("-- foo"));
      Assert (Code = Root.Exit_Usage_Error, "rewritten diagnostic: still a usage error");
      Assert (Spy_Unexpected_Calls = 1, "the callback must receive the 'Unexpected argument' msgid");
      Assert
        (Spy_Unexpected_Ctxt.Element = "error",
         "the msgid must travel with ctxt 'error', got '" & Spy_Unexpected_Ctxt.Element & "'");
      Assert
        (Spy_Unexpected_Param_Count = 1,
         "the msgid must carry exactly one parameter, got" & Spy_Unexpected_Param_Count'Image);
      Assert (Spy_Unexpected_Param.Element = "foo", "parameter {0} must be the token 'foo'");
      Assert_No_Handler_Ran ("rewritten diagnostic");
   end Test_Unexpected_Msgid_Routed_Through_Callback;

   --  023 + FUNC-CMD-011: the token is passed as decoded code points.
   --  @relation(FUNC-PARSE-023)
   procedure Test_Unexpected_Argument_Non_ASCII_Token (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.26
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      V      : Aclida.CLI.Native_Vectors.Vector;
      Code   : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Aclida.CLI.Native_Vectors.Append (V, "--");
      Aclida.CLI.Native_Vectors.Append (V, Cafe);
      Code := Root.Run (App, V);
      Assert_Unexpected (Code, Cafe, "app -- café");
   end Test_Unexpected_Argument_Non_ASCII_Token;

   --  AC10: command-mode root with a positional and sub-commands: app foo
   --  is Unknown command; app -- foo binds.
   --  @relation(FUNC-PARSE-023) @relation(FUNC-PARSE-006)
   procedure Test_Command_Mode_Root_With_Positional_Reports_Unknown_Command
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_8_parse.27 llr_8_parse.8
      pragma Unreferenced (T);
      Code : Root.Exit_Code;
   begin
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         Pos    : constant Args.Argument_Access := New_Pos ("word");
         pragma Unreferenced (Sub_Id);
      begin
         Root.Add_Argument (App, Pos);
         Code := Root.Run (App, Argv ("foo"));
         Assert (Code = Root.Exit_Usage_Error, "cmd-mode app foo must be a usage error");
         Assert
           (Spy_Unknown_Command_Calls >= 1 and then Spy_Unknown_Command_Param.Element = "foo",
            "cmd-mode app foo must report Unknown command 'foo'");
         Assert (Spy_Unexpected_Calls = 0, "cmd-mode app foo must NOT report Unexpected argument");
         Assert_No_Handler_Ran ("cmd-mode app foo");
         Assert (not String_Args.Has_Value (Pos), "cmd-mode app foo must not bind 'foo'");
      end;

      Reset_Spies;
      declare
         App    : constant Root.Root_Command_Access := New_App;
         Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
         Pos    : constant Args.Argument_Access := New_Pos ("word");
         pragma Unreferenced (Sub_Id);
      begin
         Root.Add_Argument (App, Pos);
         Code := Root.Run (App, Argv ("-- foo"));
         Assert (Code = Root.Exit_Success, "cmd-mode app -- foo must succeed");
         Assert (Root_Ran, "cmd-mode app -- foo must run the root handler");
         Assert
           (String_Args.Has_Value (Pos) and then String_Args.Get_Value (Pos) = "foo",
            "cmd-mode app -- foo must bind 'foo' to the positional");
         Assert (Spy_Unknown_Command_Calls = 0, "cmd-mode app -- foo must NOT report Unknown command");
      end;
   end Test_Command_Mode_Root_With_Positional_Reports_Unknown_Command;

   --  AC11: hybrid root with a positional binds the non-matching word.
   --  @relation(FUNC-PARSE-023)
   procedure Test_Hybrid_Root_With_Positional_Binds_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.27
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Pos    : constant Args.Argument_Access := New_Pos ("word");
      Code   : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Root.Set_Hybrid_Mode (App);
      Root.Add_Argument (App, Pos);
      Code := Root.Run (App, Argv ("foo"));
      Assert (Code = Root.Exit_Success, "hybrid app foo must succeed");
      Assert (Root_Ran and then not Sub_Ran, "hybrid app foo must run the root handler");
      Assert
        (String_Args.Has_Value (Pos) and then String_Args.Get_Value (Pos) = "foo",
         "hybrid app foo must bind 'foo' to the positional");
      Assert (Spy_Unknown_Command_Calls = 0, "hybrid app foo must NOT report Unknown command");
   end Test_Hybrid_Root_With_Positional_Binds_Word;

   --  AC11 counterpart: hybrid root without positional keeps Unknown command.
   --  @relation(FUNC-PARSE-023)
   procedure Test_Hybrid_Root_Without_Positional_Reports_Unknown_Command (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_8_parse.27
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
      Code   : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Root.Set_Hybrid_Mode (App);
      Code := Root.Run (App, Argv ("foo"));
      Assert (Code = Root.Exit_Usage_Error, "hybrid app foo (no positional) must be a usage error");
      Assert
        (Spy_Unknown_Command_Calls >= 1 and then Spy_Unknown_Command_Param.Element = "foo",
         "hybrid app foo (no positional) must report Unknown command 'foo'");
      Assert (Spy_Unexpected_Calls = 0, "hybrid app foo (no positional) must NOT report Unexpected argument");
      Assert_No_Handler_Ran ("hybrid app foo (no positional)");
   end Test_Hybrid_Root_Without_Positional_Reports_Unknown_Command;

   --  AC12: nested command-mode group: app grp statu -> Unknown command with
   --  suggestions drawn from grp's own sub-commands.
   --  @relation(FUNC-PARSE-023)
   procedure Test_Nested_Group_Reports_Unknown_Command (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.27
      pragma Unreferenced (T);
      App       : constant Root.Root_Command_Access := New_App;
      Grp_Id    : constant Cmd.Command_Id := Add_Sub (App, "grp", Grp_Handler'Access);
      Status_Id : constant Cmd.Command_Id := Add_Nested (App, Grp_Id, "status", Sub_Handler'Access);
      Code      : Root.Exit_Code;
      pragma Unreferenced (Status_Id);
   begin
      Code := Root.Run (App, Argv ("grp statu"));
      Assert (Code = Root.Exit_Usage_Error, "app grp statu must be a usage error");
      Assert
        (Spy_Unknown_Command_Calls >= 1 and then Spy_Unknown_Command_Param.Element = "statu",
         "app grp statu must report Unknown command 'statu'");
      Assert (Spy_Unexpected_Calls = 0, "app grp statu must NOT report Unexpected argument");
      Assert
        (Ada.Strings.Fixed.Index (Spy_Suggestions.Element, String'("status")) > 0,
         "the suggestions must come from grp's sub-commands ('status'), got '" & Spy_Suggestions.Element & "'");
      Assert_No_Handler_Ran ("app grp statu");
   end Test_Nested_Group_Reports_Unknown_Command;

   --  AC12 (plain word): app grp foo -> Unknown command, grp handler not run.
   --  @relation(FUNC-PARSE-023)
   procedure Test_Nested_Group_Unknown_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.27
      pragma Unreferenced (T);
      App       : constant Root.Root_Command_Access := New_App;
      Grp_Id    : constant Cmd.Command_Id := Add_Sub (App, "grp", Grp_Handler'Access);
      Status_Id : constant Cmd.Command_Id := Add_Nested (App, Grp_Id, "status", Sub_Handler'Access);
      Code      : Root.Exit_Code;
      pragma Unreferenced (Status_Id);
   begin
      Code := Root.Run (App, Argv ("grp foo"));
      Assert (Code = Root.Exit_Usage_Error, "app grp foo must be a usage error");
      Assert
        (Spy_Unknown_Command_Calls >= 1 and then Spy_Unknown_Command_Param.Element = "foo",
         "app grp foo must report Unknown command 'foo'");
      Assert (Spy_Unexpected_Calls = 0, "app grp foo must NOT report Unexpected argument");
      Assert_No_Handler_Ran ("app grp foo");
   end Test_Nested_Group_Unknown_Word;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Delimiter_Dispatch_Test) is
      use AUnit.Test_Cases;
   begin
      --  Unit: AST
      Add_Routine
        (T, (Test_Empty_Tree_Has_No_Delimiter_Index'Access, AUnit.Format ("AST: empty tree has Delimiter_Index 0")));
      Add_Routine
        (T,
         (Test_Mark_Delimiter_Records_First_Position_Only'Access,
          AUnit.Format ("AST: Mark_Delimiter records the first position only")));
      Add_Routine
        (T,
         (Test_Delimiter_Index_After_Leading_Word'Access,
          AUnit.Format ("AST: a -- b c -> Delimiter_Index 1, limit 1")));
      Add_Routine (T, (Test_Delimiter_Index_At_Start'Access, AUnit.Format ("AST: -- x -> Delimiter_Index 0, limit 0")));
      Add_Routine
        (T,
         (Test_No_Delimiter_Limit_Is_Argument_Count'Access,
          AUnit.Format ("AST: no delimiter -> limit = Argument_Count")));
      Add_Routine
        (T,
         (Test_Second_Delimiter_Is_Operand'Access,
          AUnit.Format ("AST: a -- b -- c -> second -- is an operand, limit 1")));
      --  Unit: Resolve_Command
      Add_Routine
        (T,
         (Test_Resolve_Stops_At_Delimiter'Access,
          AUnit.Format ("Resolve_Command: serve -- start resolves serve only")));
      Add_Routine
        (T, (Test_Resolve_Delimiter_First'Access, AUnit.Format ("Resolve_Command: -- serve resolves the root only")));
      Add_Routine
        (T,
         (Test_Resolve_Nested_Before_Delimiter'Access,
          AUnit.Format ("Resolve_Command: serve start -- stop resolves serve start")));
      Add_Routine
        (T,
         (Test_Resolve_Without_Delimiter_Unchanged'Access,
          AUnit.Format ("Resolve_Command: serve start unchanged without --")));
      --  Unit: Should_Early_Exit
      Add_Routine
        (T,
         (Test_Early_Exit_Ignores_Help_After_Delimiter'Access,
          AUnit.Format ("Should_Early_Exit: -- --help / -- -h -> Continue")));
      Add_Routine
        (T,
         (Test_Early_Exit_Ignores_Version_After_Delimiter'Access,
          AUnit.Format ("Should_Early_Exit: -- --version / x -- -V -> Continue")));
      Add_Routine
        (T,
         (Test_Early_Exit_Before_Delimiter_Still_Works'Access,
          AUnit.Format ("Should_Early_Exit: --help/--version before -- still exit early")));
      --  Run: FUNC-PARSE-006
      Add_Routine
        (T,
         (Test_Delimiter_Help_Word_Binds_As_Operand'Access,
          AUnit.Format ("006-AC1: app -- help binds 'help', handler runs")));
      Add_Routine
        (T,
         (Test_Delimiter_Completion_Word_Binds_As_Operand'Access,
          AUnit.Format ("006: app -- completion binds 'completion'")));
      Add_Routine
        (T,
         (Test_Delimiter_Operand_Without_Positional_Is_Unexpected'Access,
          AUnit.Format ("006-AC2/023-AC1: app -- foo -> Unexpected argument 'foo'")));
      Add_Routine
        (T,
         (Test_Subcommand_Name_After_Delimiter_Binds_To_Sub_Positional'Access,
          AUnit.Format ("006-AC3: app sub -- sub2 binds 'sub2' to sub's positional")));
      Add_Routine
        (T,
         (Test_Hybrid_Delimiter_Sub_Binds_To_Root'Access,
          AUnit.Format ("006-AC4: hybrid app -- sub binds to the root positional")));
      Add_Routine
        (T,
         (Test_Direct_Delimiter_Version_Binds'Access, AUnit.Format ("006-AC5: direct app -- version binds 'version'")));
      Add_Routine
        (T, (Test_Delimiter_Help_Flag_Binds_As_Operand'Access, AUnit.Format ("006-AC6: app -- --help binds '--help'")));
      Add_Routine
        (T, (Test_Delimiter_Version_Flag_Binds_As_Operand'Access, AUnit.Format ("006-AC6: app -- -V binds '-V'")));
      Add_Routine
        (T,
         (Test_Second_Delimiter_Bound_As_Variadic_Value'Access,
          AUnit.Format ("006-AC7: app -- a -- b binds a, --, b")));
      Add_Routine
        (T,
         (Test_Help_Without_Delimiter_Still_Prints_Help'Access, AUnit.Format ("006-AC8: app help still prints help")));
      Add_Routine
        (T, (Test_Sub_Without_Delimiter_Still_Resolves'Access, AUnit.Format ("006-AC8: app sub x still resolves sub")));
      Add_Routine
        (T,
         (Test_Subcommand_Has_Priority_Over_Positional'Access,
          AUnit.Format ("006: sub-command x wins over the root positional (command and hybrid)")));
      --  Run: FUNC-PARSE-023
      Add_Routine
        (T,
         (Test_Leaf_Sub_Extra_Is_Unexpected'Access,
          AUnit.Format ("023-AC2: app sub extra -> Unexpected argument 'extra'")));
      Add_Routine
        (T,
         (Test_Direct_Surplus_Is_Unexpected'Access,
          AUnit.Format ("023-AC3: direct app a b -> Unexpected argument 'b'")));
      Add_Routine
        (T,
         (Test_Surplus_After_Delimiter_Reports_First_Only'Access,
          AUnit.Format ("023-AC4: app sub a -- b c -> Unexpected argument 'b' only")));
      Add_Routine
        (T,
         (Test_Unknown_Command_On_Builtins_Only_Root'Access,
          AUnit.Format ("023-AC5/AC14: app foo (builtins only) -> Unexpected argument")));
      Add_Routine
        (T, (Test_Help_Flag_Wins_Over_Surplus'Access, AUnit.Format ("023-AC6: app sub extra --help -> help wins")));
      Add_Routine
        (T,
         (Test_Variadic_Absorbs_All_Values'Access, AUnit.Format ("023-AC7: app files a b c d -> 4 values, no error")));
      Add_Routine
        (T,
         (Test_Permissive_Mode_Ignores_Surplus'Access,
          AUnit.Format ("023-AC8: Permissive mode silently ignores surplus")));
      Add_Routine
        (T,
         (Test_Collector_Mode_Ignores_Surplus'Access,
          AUnit.Format ("023-AC8: Collector mode silently ignores surplus")));
      Add_Routine
        (T,
         (Test_Unexpected_Msgid_Routed_Through_Callback'Access,
          AUnit.Format ("023-AC9: Unexpected argument msgid goes through the callback")));
      Add_Routine
        (T,
         (Test_Unexpected_Argument_Non_ASCII_Token'Access,
          AUnit.Format ("023: Unexpected argument carries decoded code points")));
      Add_Routine
        (T,
         (Test_Command_Mode_Root_With_Positional_Reports_Unknown_Command'Access,
          AUnit.Format ("023-AC10: cmd-mode root with positional: foo -> Unknown command")));
      Add_Routine
        (T,
         (Test_Hybrid_Root_With_Positional_Binds_Word'Access,
          AUnit.Format ("023-AC11: hybrid root with positional: foo is bound")));
      Add_Routine
        (T,
         (Test_Hybrid_Root_Without_Positional_Reports_Unknown_Command'Access,
          AUnit.Format ("023-AC11: hybrid root without positional: foo -> Unknown command")));
      Add_Routine
        (T,
         (Test_Nested_Group_Reports_Unknown_Command'Access,
          AUnit.Format ("023-AC12: app grp statu -> Unknown command, grp suggestions")));
      Add_Routine
        (T, (Test_Nested_Group_Unknown_Word'Access, AUnit.Format ("023-AC12: app grp foo -> Unknown command")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Delimiter_Dispatch_Test));
      return Result;
   end Suite;

end Aclida_Delimiter_Dispatch_Tests;
