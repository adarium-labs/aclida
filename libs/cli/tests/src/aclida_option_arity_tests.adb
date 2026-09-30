-------------------------------------------------------------------------------
--  Aclida_Option_Arity_Tests - Per-occurrence option arity and required
--  options (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-026) @relation(FUNC-PARSE-014)
--    @relation(FUNC-SHELL-002-H)

with Ada.Assertions;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arity;
with Aclida.CLI.I18n;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Value_Providers;
with Aclida.CLI.Value_Source;

with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Option_Arity_Tests is

   package Ari renames Aclida.CLI.Arity;
   package Occ renames Aclida.CLI.Occurrences;
   package AST renames Aclida.CLI.Parsing.AST;
   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Par renames Aclida.CLI.Parsing.Parser;
   package VP renames Aclida.CLI.Value_Providers;
   package VS renames Aclida.CLI.Value_Source;

   type Count_Value is range 0 .. 1_000;
   package Int_Args is new Aclida.CLI.Types.Constrained.Integers (T => Count_Value);

   use type AST.AST_Node_Kind;
   use type Root.Exit_Code;
   use type VS.Value_Source;

   function "+" (S : String) return String_Type renames To_String_Type;

   ---------------------------------------------------------------------------
   --  Stub value provider (per-name canned value list)
   ---------------------------------------------------------------------------

   type List_Provider is new VP.Value_Provider with record
      Match_Name : String_Type := Empty_String;
      Values     : VP.Value_Vector := VP.Empty_Values;
   end record;

   overriding
   function Name (Self : List_Provider) return String_Type;
   overriding
   function Lookup (Self : List_Provider; Long_Name : String_Type; Path : VP.Command_Path) return VP.Lookup_Result;

   overriding
   function Name (Self : List_Provider) return String_Type is
      pragma Unreferenced (Self);
   begin
      return +"occurrence-stub";
   end Name;

   overriding
   function Lookup (Self : List_Provider; Long_Name : String_Type; Path : VP.Command_Path) return VP.Lookup_Result is
      pragma Unreferenced (Path);
   begin
      if Self.Match_Name /= Long_Name then
         return VP.Make_Skipped;
      end if;
      return VP.Make_Found (Self.Values);
   end Lookup;

   ---------------------------------------------------------------------------
   --  Local fixtures
   ---------------------------------------------------------------------------

   function New_Opt
     (Long        : String;
      Arity_In    : Ari.Arity := Args.Single_Value_Arity;
      Policy      : Occ.Occurrence_Declaration := Occ.Root_Default;
      Is_Required : Boolean := False) return Args.Argument_Access
   is (String_Args.Create_Option
         (Long_Name   => +Long,
          Description => +"option",
          Arity_In    => Arity_In,
          Occurrences => Policy,
          Required    => Is_Required));

   --  --output / -o, Required, arity exactly 1, declared default "dflt".
   --  The factory rejects Required => True together with a default
   --  (FUNC-PARSE-026 AC12), so the default-carrying variant is made
   --  required afterwards with Set_Required.
   function New_Output (With_Default : Boolean := True) return Args.Argument_Access is
   begin
      if With_Default then
         declare
            Opt : constant Args.Argument_Access :=
              String_Args.Create_Option
                (Long_Name => +"output", Short_Name => 'o', Description => +"Output", Default => +"dflt");
         begin
            Args.Set_Required (Args.Option'Class (Opt.all), True);
            return Opt;
         end;
      else
         return
           String_Args.Create_Option
             (Long_Name => +"output", Short_Name => 'o', Description => +"Output", Required => True);
      end if;
   end New_Output;

   --  Parse a command line against option definitions (flat parser).
   function Parse_With (Line : String; Defs : Par.Option_Vector) return AST.Parse_Tree is
      Lex_Result : constant Lex.Tokenize_Result := Lex.Tokenize (+Line);
   begin
      Assert (Lex.Is_Success (Lex_Result), "lexer must succeed for: " & Line);
      declare
         Result : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Defs);
      begin
         Assert (Par.Is_Success (Result), "parser must succeed for: " & Line);
         return Result.Tree;
      end;
   end Parse_With;

   --  "F"/"T" per Node_Option in node order (Is_Continuation), "A" per
   --  Node_Argument, e.g. "FTA" for "--files a b c" with Max_Values = 2.
   function Shape (Tree : AST.Parse_Tree) return String is
      Result : String (1 .. 64) := [others => ' '];
      Last   : Natural := 0;
   begin
      if AST.Is_Empty (Tree.Nodes) then
         return "";
      end if;
      for I in AST.First_Index (Tree.Nodes) .. AST.Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST.AST_Node := AST.Element (Tree.Nodes, I);
         begin
            if Last < Result'Last then
               case Node.Kind is
                  when AST.Node_Option   =>
                     Last := Last + 1;
                     Result (Last) := (if Node.Option_Data.Is_Continuation then 'T' else 'F');

                  when AST.Node_Argument =>
                     Last := Last + 1;
                     Result (Last) := 'A';

                  when others            =>
                     null;
               end case;
            end if;
         end;
      end loop;
      return Result (1 .. Last);
   end Shape;

   procedure Assert_Arity_Usage_Error (Code : Root.Exit_Code; Label : String) is
   begin
      Assert (Code = Root.Exit_Usage_Error, Label & ": exit code must be Exit_Usage_Error");
      Assert (Arity_Calls >= 1, Label & ": an arity-mismatch fragment must be reported");
      Assert (No_Handler_Ran, Label & ": no handler may run");
   end Assert_Arity_Usage_Error;

   procedure Assert_Required_Missing (Code : Root.Exit_Code; Label : String) is
   begin
      Assert (Code = Root.Exit_Usage_Error, Label & ": exit code must be Exit_Usage_Error");
      Assert
        (Required_Calls = 1,
         Label & ": 'required option is missing' must be reported once, got" & Natural'Image (Required_Calls));
      Assert (Required_Ctxt = +"error", Label & ": the fragment travels with ctxt 'error'");
      Assert (Required_Param_Count = 1, Label & ": the message has one parameter (the option)");
      Assert (No_Handler_Ran, Label & ": no handler may run");
   end Assert_Required_Missing;

   procedure Assert_Ok (Code : Root.Exit_Code; Label : String) is
   begin
      Assert (Code = Root.Exit_Success, Label & ": exit code must be Exit_Success");
      Assert (Arity_Calls = 0, Label & ": no arity error may be reported");
      Assert (Required_Calls = 0, Label & ": no required error may be reported");
   end Assert_Ok;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Option_Arity_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Option_Arity_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Option_Arity_Test);
   overriding
   procedure Set_Up (T : in out Option_Arity_Test);
   overriding
   procedure Tear_Down (T : in out Option_Arity_Test);

   overriding
   function Name (T : Option_Arity_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Option arity per occurrence & required options (FUNC-PARSE-024/026)");
   end Name;

   procedure Clear_All_Env is
   begin
      Clear_Env ("APP_PAIR");
      Clear_Env ("APP_TAG");
      Clear_Env ("APP_NAME");
      Clear_Env ("APP_OUTPUT");
   end Clear_All_Env;

   overriding
   procedure Set_Up (T : in out Option_Arity_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
      Clear_All_Env;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Option_Arity_Test) is
      pragma Unreferenced (T);
   begin
      Aclida.CLI.I18n.Deactivate;
      Reset_Spies;
      Clear_All_Env;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Unit: AST occurrence boundaries
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-024)
   procedure Test_Make_Option_Defaults_Start_Of_Occurrence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Opt    : constant AST.Parsed_Option := AST.Make_Option (+"files", +"a");
      No_Val : constant AST.Parsed_Option := AST.Make_Option_No_Value (+"files");
   begin
      Assert (not Opt.Is_Continuation, "Make_Option defaults to the start of an occurrence");
      Assert (Opt.Position = 0, "Make_Option defaults Position to 0");
      Assert (Opt.Has_Value, "Make_Option with a value has Has_Value");
      Assert (not No_Val.Is_Continuation and then No_Val.Position = 0, "Make_Option_No_Value: start, position 0");
   end Test_Make_Option_Defaults_Start_Of_Occurrence;

   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-027)
   procedure Test_Make_Option_And_Flag_Carry_New_Fields (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Cont : constant AST.Parsed_Option :=
        AST.Make_Option (+"files", +"b", Is_Long => True, Is_Continuation => True, Position => 3);
      Flg  : constant AST.Parsed_Flag := AST.Make_Flag (+"verbose", Is_Long => True, Present => False, Position => 5);
      Dflt : constant AST.Parsed_Flag := AST.Make_Flag (+"v", Is_Long => False);
   begin
      Assert (Cont.Is_Continuation, "Is_Continuation is recorded");
      Assert (Cont.Position = 3, "Option Position is recorded");
      Assert (Flg.Position = 5 and then not Flg.Present, "Flag Position and Present are recorded");
      Assert (Dflt.Position = 0 and then Dflt.Present, "Make_Flag defaults: Present, Position 0");
   end Test_Make_Option_And_Flag_Carry_New_Fields;

   --  @relation(FUNC-PARSE-024)
   procedure Test_Nodes_Equal_Compares_New_Fields (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Start_Node : constant AST.AST_Node := AST.Make_Option_Node (AST.Make_Option (+"f", +"a", Position => 1));
      Same_Node  : constant AST.AST_Node := AST.Make_Option_Node (AST.Make_Option (+"f", +"a", Position => 1));
      Cont_Node  : constant AST.AST_Node :=
        AST.Make_Option_Node (AST.Make_Option (+"f", +"a", Is_Continuation => True, Position => 1));
      Moved_Node : constant AST.AST_Node := AST.Make_Option_Node (AST.Make_Option (+"f", +"a", Position => 2));
      Flag_1     : constant AST.AST_Node := AST.Make_Flag_Node (AST.Make_Flag (+"v", Position => 1));
      Flag_2     : constant AST.AST_Node := AST.Make_Flag_Node (AST.Make_Flag (+"v", Position => 2));
   begin
      Assert (AST.Nodes_Equal (Start_Node, Same_Node), "identical option nodes are equal");
      Assert (not AST.Nodes_Equal (Start_Node, Cont_Node), "Is_Continuation participates in equality");
      Assert (not AST.Nodes_Equal (Start_Node, Moved_Node), "option Position participates in equality");
      Assert (not AST.Nodes_Equal (Flag_1, Flag_2), "flag Position participates in equality");
   end Test_Nodes_Equal_Compares_New_Fields;

   ---------------------------------------------------------------------------
   --  Unit: parser definitions and bounded variadic capture
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-024)
   procedure Test_Def_Max_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Unbounded : constant Par.Option_Def := Par.Def_Option ('f', +"files", True, +"", True);
      Bounded   : constant Par.Option_Def := Par.Def_Option ('f', +"files", True, +"", True, Max_Values => 2);
      Long_Only : constant Par.Option_Def := Par.Def_Long_Option (+"files", Is_Variadic => True, Max_Values => 3);
      Short     : constant Par.Option_Def := Par.Def_Short_Option ('f', Max_Values => 1);
      Flag_Def  : constant Par.Option_Def := Par.Def_Flag ('v', +"verbose");
   begin
      Assert (Unbounded.Max_Values = Positive'Last, "Def_Option: Max_Values defaults to Positive'Last");
      Assert (Bounded.Max_Values = 2, "Def_Option: explicit Max_Values");
      Assert (Long_Only.Max_Values = 3, "Def_Long_Option: explicit Max_Values");
      Assert (Short.Max_Values = 1, "Def_Short_Option: explicit Max_Values");
      Assert (Flag_Def.Max_Values = 1, "Def_Flag: Max_Values = 1");
      Assert (not Par.Options_Equal (Unbounded, Bounded), "Options_Equal compares Max_Values");
      Assert
        (Par.Options_Equal (Bounded, Par.Def_Option ('f', +"files", True, +"", True, Max_Values => 2)),
         "identical definitions are equal");
   end Test_Def_Max_Values;

   --  Bounded variadic loop: the occurrence stops at Max_Values; the rest
   --  are positionals (FUNC-PARSE-024 AC6 at parser level).
   --  @relation(FUNC-PARSE-024)
   procedure Test_Parser_Stops_At_Max_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Defs : Par.Option_Vector (Par.Max_Options);
   begin
      Par.Option_Vectors.Append (Defs, Par.Def_Long_Option (+"files", Is_Variadic => True, Max_Values => 2));
      declare
         Tree : constant AST.Parse_Tree := Parse_With ("--files a b c", Defs);
      begin
         Assert (Shape (Tree) = "FTA", "--files a b c (max 2): start, continuation, positional; got " & Shape (Tree));
         Assert (Tree.Option_Count = 2, "two option values");
         Assert (Tree.Argument_Count = 1 and then AST.Get_Argument (Tree, 1) = +"c", "'c' is a positional");
      end;
   end Test_Parser_Stops_At_Max_Values;

   --  Unbounded variadic occurrence and occurrence boundaries across repeats.
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-025)
   procedure Test_Parser_Marks_Occurrence_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Defs : Par.Option_Vector (Par.Max_Options);
   begin
      Par.Option_Vectors.Append (Defs, Par.Def_Long_Option (+"files", Is_Variadic => True));
      Assert (Shape (Parse_With ("--files a b c", Defs)) = "FTT", "unbounded: one occurrence of three values");
      Assert
        (Shape (Parse_With ("--files a b --files c", Defs)) = "FTF",
         "a second --files starts a new occurrence, got " & Shape (Parse_With ("--files a b --files c", Defs)));
      declare
         Tree  : constant AST.Parse_Tree := Parse_With ("--files a b", Defs);
         First : constant AST.AST_Node := AST.Element (Tree.Nodes, AST.First_Index (Tree.Nodes));
      begin
         Assert (First.Kind = AST.Node_Option, "first node is the option");
         Assert (First.Option_Data.Position > 0, "the parser records the option token position");
      end;
   end Test_Parser_Marks_Occurrence_Boundaries;

   --  Max 1: exactly one value, never further bare tokens (AC7 at parser
   --  level); attached value: exactly one value, no continuation (AC9).
   --  @relation(FUNC-PARSE-024)
   procedure Test_Parser_Single_And_Attached_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Defs : Par.Option_Vector (Par.Max_Options);
   begin
      Par.Option_Vectors.Append (Defs, Par.Def_Long_Option (+"name", Max_Values => 1));
      Par.Option_Vectors.Append (Defs, Par.Def_Long_Option (+"files", Is_Variadic => True));
      Assert (Shape (Parse_With ("--name a b", Defs)) = "FA", "--name a b: one value, 'b' positional");
      Assert
        (Shape (Parse_With ("--files=a b c", Defs)) = "FAA",
         "--files=a b c: attached value only, got " & Shape (Parse_With ("--files=a b c", Defs)));
   end Test_Parser_Single_And_Attached_Values;

   ---------------------------------------------------------------------------
   --  Unit: typed option factories (FUNC-PARSE-024 / FUNC-PARSE-026)
   ---------------------------------------------------------------------------

   --  AC1 (declaration part): default arity exactly 1.
   --  @relation(FUNC-PARSE-024)
   procedure Test_Factory_Default_Arity_Exactly_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Str_Opt : constant Args.Argument_Access := String_Args.Create_Option (Long_Name => +"name");
      Int_Opt : constant Args.Argument_Access := Int_Args.Create_Option (Long_Name => +"count");
   begin
      Assert
        (Ari.Minimum_Required (Args.Get_Arity (Str_Opt)) = 1
         and then Ari.Maximum_Allowed (Args.Get_Arity (Str_Opt)) = 1,
         "string option factory default arity must be exactly 1");
      Assert
        (Ari.Minimum_Required (Args.Get_Arity (Int_Opt)) = 1
         and then Ari.Maximum_Allowed (Args.Get_Arity (Int_Opt)) = 1,
         "integer option factory default arity must be exactly 1");
      Assert (not Args.Is_Variadic (Str_Opt), "a default option is not variadic");
   end Test_Factory_Default_Arity_Exactly_One;

   --  Try a Create_Option call expected to fail its precondition.
   generic
      with function Make return Args.Argument_Access;
   function Raises_Assertion return Boolean;

   function Raises_Assertion return Boolean is
   begin
      declare
         Dummy : constant Args.Argument_Access := Make;
         pragma Unreferenced (Dummy);
      begin
         return False;
      end;
   exception
      when Ada.Assertions.Assertion_Error =>
         return True;
   end Raises_Assertion;

   function Make_Optional_String return Args.Argument_Access
   is (String_Args.Create_Option (Long_Name => +"x", Arity_In => Ari.Optional));
   function Make_Any_Count_String return Args.Argument_Access
   is (String_Args.Create_Option (Long_Name => +"x", Arity_In => Ari.Any_Count, Default => +"d"));
   function Make_At_Most_Integer return Args.Argument_Access
   is (Int_Args.Create_Option (Long_Name => +"n", Arity_In => Ari.At_Most (3)));

   function Optional_String_Raises is new Raises_Assertion (Make_Optional_String);
   function Any_Count_String_Raises is new Raises_Assertion (Make_Any_Count_String);
   function At_Most_Integer_Raises is new Raises_Assertion (Make_At_Most_Integer);

   --  Required => True combined with a declared default (FUNC-PARSE-026 AC12).
   function Make_Required_Default_String return Args.Argument_Access
   is (String_Args.Create_Option (Long_Name => +"x", Required => True, Default => +"d"));
   function Make_Required_Defaults_String return Args.Argument_Access
   is (String_Args.Create_Option
         (Long_Name => +"x", Required => True, Defaults => String_Args.Value_Vectors.Empty_Vector));
   function Make_Required_Default_Integer return Args.Argument_Access
   is (Int_Args.Create_Option (Long_Name => +"n", Required => True, Default => 3));
   function Make_Required_Defaults_Integer return Args.Argument_Access
   is (Int_Args.Create_Option (Long_Name => +"n", Required => True, Defaults => Int_Args.Value_Vectors.Empty_Vector));

   function Required_Default_String_Raises is new Raises_Assertion (Make_Required_Default_String);
   function Required_Defaults_String_Raises is new Raises_Assertion (Make_Required_Defaults_String);
   function Required_Default_Integer_Raises is new Raises_Assertion (Make_Required_Default_Integer);
   function Required_Defaults_Integer_Raises is new Raises_Assertion (Make_Required_Defaults_Integer);

   --  AC2: an option arity with minimum 0 fails the factory precondition.
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-014)
   procedure Test_AC2_Minimum_Zero_Arity_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Optional_String_Raises, "Arity_In => Optional must fail the Create_Option precondition");
      Assert (Any_Count_String_Raises, "Arity_In => Any_Count (with Default) must fail the precondition");
      Assert (At_Most_Integer_Raises, "Arity_In => At_Most (3) (integer) must fail the precondition");
   end Test_AC2_Minimum_Zero_Arity_Rejected;

   --  Single_Value_Arity, the option factories' default, is exactly 1.
   --  @relation(FUNC-PARSE-024)
   procedure Test_Single_Value_Arity_Is_Exactly_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access := String_Args.Create_Option (Long_Name => +"name");
   begin
      Assert
        (Ari.Minimum_Required (Args.Single_Value_Arity) = 1 and then Ari.Maximum_Allowed (Args.Single_Value_Arity) = 1,
         "Single_Value_Arity must be exactly 1");
      Assert
        (Ari.Minimum_Required (Args.Get_Arity (Opt)) = Ari.Minimum_Required (Args.Single_Value_Arity)
         and then Ari.Maximum_Allowed (Args.Get_Arity (Opt)) = Ari.Maximum_Allowed (Args.Single_Value_Arity),
         "an option declared without Arity_In must carry Single_Value_Arity");
   end Test_Single_Value_Arity_Is_Exactly_One;

   --  AC12: Required => True with a Default / Defaults fails the factory
   --  precondition (Strings and Integers generics).
   --  @relation(FUNC-PARSE-026)
   procedure Test_Req_AC12_Required_With_Default_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Required_Default_String_Raises, "Required + Default (string) must fail the precondition");
      Assert (Required_Defaults_String_Raises, "Required + Defaults (string) must fail the precondition");
      Assert (Required_Default_Integer_Raises, "Required + Default (integer) must fail the precondition");
      Assert (Required_Defaults_Integer_Raises, "Required + Defaults (integer) must fail the precondition");
   end Test_Req_AC12_Required_With_Default_Rejected;

   --  FUNC-PARSE-026: Required parameter / Set_Required drive Is_Required;
   --  the arity never does.
   --  @relation(FUNC-PARSE-026) @relation(FUNC-PARSE-024)
   procedure Test_Is_Required_Follows_Declaration (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Plain    : constant Args.Argument_Access := New_Opt ("plain");
      Wide     : constant Args.Argument_Access := New_Opt ("wide", Arity_In => Ari.At_Least (3));
      Declared : constant Args.Argument_Access := New_Opt ("declared", Is_Required => True);
      Int_Req  : constant Args.Argument_Access := Int_Args.Create_Option (Long_Name => +"n", Required => True);
      Flg      : constant Args.Argument_Access := Args.To_Argument_Access (Args.New_Flag (Long_Name => +"verbose"));
      Req_Pos  : constant Args.Argument_Access := New_Pos ("target");
      Opt_Pos  : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => +"maybe", Arity_In => Ari.Optional);
   begin
      Assert (not Args.Is_Required (Plain), "an option of arity exactly 1 is not required by default");
      Assert (not Args.Is_Required (Wide), "an option of arity at least 3 is not required by default");
      Assert (Args.Is_Required (Declared), "Required => True makes the option required");
      Assert (Args.Is_Required (Int_Req), "Required => True on the integer factory");
      Args.Set_Required (Args.Option'Class (Plain.all), True);
      Assert (Args.Is_Required (Plain), "Set_Required (True) makes the option required");
      Args.Set_Required (Args.Option'Class (Plain.all), False);
      Assert (not Args.Is_Required (Plain), "Set_Required (False) clears it");
      Assert (not Args.Is_Required (Flg), "a flag is never required");
      Assert (Args.Is_Required (Req_Pos), "positional of arity exactly 1: required (unchanged)");
      Assert (not Args.Is_Required (Opt_Pos), "positional of arity 0..1: not required (unchanged)");
   end Test_Is_Required_Follows_Declaration;

   ---------------------------------------------------------------------------
   --  Run: FUNC-PARSE-024 acceptance criteria
   ---------------------------------------------------------------------------

   --  AC1: --name v binds exactly one value.
   --  @relation(FUNC-PARSE-024)
   procedure Test_AC1_Default_Option_Binds_One_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := String_Args.Create_Option (Long_Name => +"name");
   begin
      Root.Add_Option (App, Opt);
      Assert_Ok (Root.Run (App, Argv ("--name v")), "024-AC1");
      Assert (Root_Ran, "024-AC1: the handler runs");
      Assert (String_Args.Value_Count (Opt) = 1 and then Values_Image (Opt) = "v", "024-AC1: binds exactly 'v'");
   end Test_AC1_Default_Option_Binds_One_Value;

   --  AC3 (run part): an absent non-required option does not stop the run.
   --  @relation(FUNC-PARSE-024)
   procedure Test_AC3_Absent_Option_Not_Required (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := New_Opt ("name");
   begin
      Root.Add_Option (App, Opt);
      Assert_Ok (Root.Run (App, Argv ("")), "024-AC3");
      Assert (Root_Ran, "024-AC3: the handler runs when the option is absent");
      Assert (not String_Args.Has_Value (Opt), "024-AC3: the option has no value");
   end Test_AC3_Absent_Option_Not_Required;

   --  AC4: exactly 2 per occurrence.
   --  @relation(FUNC-PARSE-024)
   procedure Test_AC4_Exactly_Two_Per_Occurrence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Pair : constant Args.Argument_Access := New_Opt ("pair", Arity_In => Ari.Exactly (2));
      begin
         Root.Add_Option (App, Pair);
         Assert_Ok (Root.Run (App, Argv ("--pair a b")), "024-AC4 --pair a b");
         Assert (Values_Image (Pair) = "a, b", "024-AC4: binds 'a, b', got '" & Values_Image (Pair) & "'");
      end;
      Reset_Spies;
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Pair : constant Args.Argument_Access := New_Opt ("pair", Arity_In => Ari.Exactly (2));
      begin
         Root.Add_Option (App, Pair);
         Assert_Arity_Usage_Error (Root.Run (App, Argv ("--pair a")), "024-AC4 --pair a");
         Assert
           (Arity_Msgid = +"expected exactly {0} values, got {1}",
            "024-AC4: the existing arity fragment is reused, got '" & To_Latin_1 (Arity_Msgid) & "'");
         Assert (Arity_Param_1 = +"2" and then Arity_Param_2 = +"1", "024-AC4: parameters (2, 1)");
      end;
   end Test_AC4_Exactly_Two_Per_Occurrence;

   --  AC5: 1 or more, greedy up to the next option.
   --  @relation(FUNC-PARSE-024)
   procedure Test_AC5_Variadic_Stops_At_Next_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      Files : constant Args.Argument_Access := New_Opt ("files", Arity_In => Ari.One_Plus);
      Out_O : constant Args.Argument_Access := New_Opt ("out");
   begin
      Root.Add_Option (App, Files);
      Root.Add_Option (App, Out_O);
      Assert_Ok (Root.Run (App, Argv ("--files a b c --out x")), "024-AC5");
      Assert
        (Values_Image (Files) = "a, b, c", "024-AC5: --files receives 'a, b, c', got '" & Values_Image (Files) & "'");
      Assert (Values_Image (Out_O) = "x", "024-AC5: --out receives 'x'");
   end Test_AC5_Variadic_Stops_At_Next_Option;

   --  AC6: at most 2 per occurrence, 'c' goes to positional binding.
   --  @relation(FUNC-PARSE-024)
   procedure Test_AC6_Bounded_Variadic_Leaves_Rest_To_Positionals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      Files : constant Args.Argument_Access := New_Opt ("files", Arity_In => Ari.In_Range (1, 2));
      Rest  : constant Args.Argument_Access := New_Variadic_Pos ("rest");
   begin
      Root.Set_Direct_Mode (App);
      Root.Add_Option (App, Files);
      Root.Add_Argument (App, Rest);
      Assert_Ok (Root.Run (App, Argv ("--files a b c")), "024-AC6");
      Assert (Values_Image (Files) = "a, b", "024-AC6: --files receives 'a, b', got '" & Values_Image (Files) & "'");
      Assert (Values_Image (Rest) = "c", "024-AC6: 'c' is positional, got '" & Values_Image (Rest) & "'");
   end Test_AC6_Bounded_Variadic_Leaves_Rest_To_Positionals;

   --  AC7: arity exactly 1 never consumes a second bare token.
   --  @relation(FUNC-PARSE-024)
   procedure Test_AC7_Single_Value_Not_Greedy (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Opt ("name");
         Pos : constant Args.Argument_Access := New_Pos ("word");
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, Opt);
         Root.Add_Argument (App, Pos);
         Assert_Ok (Root.Run (App, Argv ("--name a b")), "024-AC7 with positional");
         Assert (Values_Image (Opt) = "a", "024-AC7: --name binds 'a' only");
         Assert (Values_Image (Pos) = "b", "024-AC7: 'b' is bound to the positional");
      end;
      Reset_Spies;
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Code : Root.Exit_Code;
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, New_Opt ("name"));
         Code := Root.Run (App, Argv ("--name a b"));
         Assert (Code = Root.Exit_Usage_Error, "024-AC7 without positional: usage error");
         Assert (Unexpected_Calls = 1 and then Unexpected_Param = +"b", "024-AC7: 'b' is a surplus positional");
         Assert (No_Handler_Ran, "024-AC7: no handler runs");
      end;
   end Test_AC7_Single_Value_Not_Greedy;

   --  AC8: positional arity still counts total values.
   --  @relation(FUNC-PARSE-024)
   procedure Test_AC8_Positional_Arity_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      declare
         App : constant Root.Root_Command_Access := New_App;
         Pos : constant Args.Argument_Access :=
           String_Args.Create_Argument (Name => +"pair", Arity_In => Ari.Exactly (2));
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Argument (App, Pos);
         Assert_Ok (Root.Run (App, Argv ("a b")), "024-AC8 two values");
         Assert (Values_Image (Pos) = "a, b", "024-AC8: the positional holds 'a, b'");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
         Pos : constant Args.Argument_Access :=
           String_Args.Create_Argument (Name => +"pair", Arity_In => Ari.Exactly (2));
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Argument (App, Pos);
         Assert_Arity_Usage_Error (Root.Run (App, Argv ("a")), "024-AC8 one value");
      end;
   end Test_AC8_Positional_Arity_Unchanged;

   --  AC9: the attached form carries exactly one value.
   --  @relation(FUNC-PARSE-024)
   procedure Test_AC9_Attached_Form_Carries_One_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      declare
         App   : constant Root.Root_Command_Access := New_App;
         Files : constant Args.Argument_Access := New_Opt ("files", Arity_In => Ari.One_Plus);
         Rest  : constant Args.Argument_Access := New_Variadic_Pos ("rest");
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, Files);
         Root.Add_Argument (App, Rest);
         Assert_Ok (Root.Run (App, Argv ("--files=a b c")), "024-AC9 --files=a b c");
         Assert (Values_Image (Files) = "a", "024-AC9: --files receives 'a' only, got '" & Values_Image (Files) & "'");
         Assert (Values_Image (Rest) = "b, c", "024-AC9: 'b, c' go to positional binding");
      end;
      Reset_Spies;
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Pair : constant Args.Argument_Access := New_Opt ("pair", Arity_In => Ari.Exactly (2));
         Rest : constant Args.Argument_Access := New_Variadic_Pos ("rest");
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, Pair);
         Root.Add_Argument (App, Rest);
         Assert_Arity_Usage_Error (Root.Run (App, Argv ("--pair=a b")), "024-AC9 --pair=a b");
         Assert (Arity_Param_1 = +"2" and then Arity_Param_2 = +"1", "024-AC9: the occurrence carries one value");
      end;
   end Test_AC9_Attached_Form_Carries_One_Value;

   --  "validated for every occurrence": one bad occurrence among good ones
   --  (Repeatable).
   --  @relation(FUNC-PARSE-024)
   procedure Test_Every_Occurrence_Is_Validated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option (App, New_Opt ("pair", Arity_In => Ari.Exactly (2), Policy => Occ.Repeatable));
      Assert_Arity_Usage_Error (Root.Run (App, Argv ("--pair a b --pair c")), "Repeatable second occurrence short");
   end Test_Every_Occurrence_Is_Validated;

   --  Last_Wins: only the surviving occurrence is arity-checked (FUNC-PARSE-025
   --  AC20/AC21); a replaced occurrence is still converted (AC22).
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-025)
   procedure Test_Last_Wins_Validates_Surviving_Occurrence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      --  AC20: the replaced occurrence is short, the surviving one is right
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Pair : constant Args.Argument_Access := New_Opt ("pair", Arity_In => Ari.Exactly (2), Policy => Occ.Last_Wins);
      begin
         Root.Add_Option (App, Pair);
         Assert_Ok (Root.Run (App, Argv ("--pair a --pair b c")), "025-AC20");
         Assert (Values_Image (Pair) = "b, c", "025-AC20: the handler sees 'b, c', got '" & Values_Image (Pair) & "'");
      end;
      Reset_Spies;

      --  AC21: the surviving occurrence is short
      declare
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Option (App, New_Opt ("pair", Arity_In => Ari.Exactly (2), Policy => Occ.Last_Wins));
         Assert_Arity_Usage_Error (Root.Run (App, Argv ("--pair a b --pair c")), "025-AC21");
         Assert (Arity_Calls = 1, "025-AC21: one arity error, got" & Arity_Calls'Image);
         Assert
           (Arity_Param_1 = +"2" and then Arity_Param_2 = +"1",
            "025-AC21: expected 2, got 1 (the surviving occurrence)");
      end;
      Reset_Spies;

      --  AC22: a conversion error of a replaced occurrence is still reported
      declare
         App   : constant Root.Root_Command_Access := New_App;
         Count : constant Args.Argument_Access :=
           Int_Args.Create_Option (Long_Name => +"count", Description => +"count", Occurrences => Occ.Last_Wins);
      begin
         Root.Add_Option (App, Count);
         Assert
           (Root.Run (App, Argv ("--count x --count 3")) = Root.Exit_Usage_Error,
            "025-AC22: the invalid replaced value is a usage error");
         Assert (No_Handler_Ran, "025-AC22: no handler may run");
         Assert (Arity_Calls = 0, "025-AC22: the error is a conversion error, not an arity error");
      end;
   end Test_Last_Wins_Validates_Surviving_Occurrence;

   --  AC10 + FUNC-SHELL-002-H AC1: env / provider list validated as ONE
   --  occurrence for a Single option.
   --  @relation(FUNC-PARSE-024) @relation(FUNC-SHELL-002-H)
   procedure Test_AC10_Source_List_Is_One_Occurrence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Set_Env ("APP_PAIR", "a");
      declare
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Set_Env_Prefix (App, +ENV_PREFIX);
         Root.Add_Option (App, New_Opt ("pair", Arity_In => Ari.Exactly (2), Policy => Occ.Single));
         Assert_Arity_Usage_Error (Root.Run (App, Argv ("")), "024-AC10 APP_PAIR=a");
      end;
      Reset_Spies;
      Set_Env ("APP_PAIR", "a:b");
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Pair : constant Args.Argument_Access := New_Opt ("pair", Arity_In => Ari.Exactly (2), Policy => Occ.Single);
      begin
         Root.Set_Env_Prefix (App, +ENV_PREFIX);
         Root.Add_Option (App, Pair);
         Assert_Ok (Root.Run (App, Argv ("")), "024-AC10 APP_PAIR=a:b");
         Assert (Values_Image (Pair) = "a, b", "024-AC10: the handler sees 'a, b', got '" & Values_Image (Pair) & "'");
      end;
      Clear_Env ("APP_PAIR");
      --  Provider: one value (error), two values (accepted).
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
         P   : aliased List_Provider;
      begin
         P.Match_Name := +"pair";
         VP.Append (P.Values, +"a");
         Root.Add_Option (App, New_Opt ("pair", Arity_In => Ari.Exactly (2), Policy => Occ.Single));
         Root.Register_Value_Provider (App, P'Unchecked_Access);
         Assert_Arity_Usage_Error (Root.Run (App, Argv ("")), "024-AC10 provider [a]");
      end;
      Reset_Spies;
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Pair : constant Args.Argument_Access := New_Opt ("pair", Arity_In => Ari.Exactly (2), Policy => Occ.Single);
         P    : aliased List_Provider;
      begin
         P.Match_Name := +"pair";
         VP.Append (P.Values, +"a");
         VP.Append (P.Values, +"b");
         Root.Add_Option (App, Pair);
         Root.Register_Value_Provider (App, P'Unchecked_Access);
         Assert_Ok (Root.Run (App, Argv ("")), "024-AC10 provider [a, b]");
         Assert (Values_Image (Pair) = "a, b", "024-AC10: provider values 'a, b', got '" & Values_Image (Pair) & "'");
      end;
   end Test_AC10_Source_List_Is_One_Occurrence;

   --  AC11 + FUNC-SHELL-002-H AC2: each value is one occurrence for a
   --  Repeatable option.
   --  @relation(FUNC-PARSE-024) @relation(FUNC-SHELL-002-H)
   procedure Test_AC11_Repeatable_Source_Values_Each_One_Occurrence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Set_Env ("APP_TAG", "a:b:c");
      declare
         App : constant Root.Root_Command_Access := New_App;
         Tag : constant Args.Argument_Access := New_Opt ("tag", Policy => Occ.Repeatable);
      begin
         Root.Set_Env_Prefix (App, +ENV_PREFIX);
         Root.Add_Option (App, Tag);
         Assert_Ok (Root.Run (App, Argv ("")), "024-AC11 APP_TAG=a:b:c");
         Assert
           (Values_Image (Tag) = "a, b, c", "024-AC11: the handler sees 'a, b, c', got '" & Values_Image (Tag) & "'");
         Assert (Args.Get_Value_Source (Tag) = VS.Environment, "024-AC11: the values come from the environment");
      end;
      Clear_Env ("APP_TAG");
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
         Tag : constant Args.Argument_Access := New_Opt ("tag", Policy => Occ.Repeatable);
         P   : aliased List_Provider;
      begin
         P.Match_Name := +"tag";
         VP.Append (P.Values, +"a");
         VP.Append (P.Values, +"b");
         VP.Append (P.Values, +"c");
         Root.Add_Option (App, Tag);
         Root.Register_Value_Provider (App, P'Unchecked_Access);
         Assert_Ok (Root.Run (App, Argv ("")), "024-AC11 provider [a, b, c]");
         Assert
           (Values_Image (Tag) = "a, b, c", "024-AC11: provider values 'a, b, c', got '" & Values_Image (Tag) & "'");
      end;
   end Test_AC11_Repeatable_Source_Values_Each_One_Occurrence;

   --  FUNC-SHELL-002-H AC3: Single arity-1 option: no decoding.
   --  @relation(FUNC-SHELL-002-H)
   procedure Test_Shell_002H_AC3_Single_Value_Not_Decoded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Name : constant Args.Argument_Access := New_Opt ("name", Policy => Occ.Single);
   begin
      Set_Env ("APP_NAME", "a:b");
      Root.Set_Env_Prefix (App, +ENV_PREFIX);
      Root.Add_Option (App, Name);
      Assert_Ok (Root.Run (App, Argv ("")), "002-H AC3");
      Assert (String_Args.Value_Count (Name) = 1, "002-H AC3: one value");
      Assert (Values_Image (Name) = "a:b", "002-H AC3: the raw value 'a:b', got '" & Values_Image (Name) & "'");
      Clear_Env ("APP_NAME");
   end Test_Shell_002H_AC3_Single_Value_Not_Decoded;

   ---------------------------------------------------------------------------
   --  Run: FUNC-PARSE-026 acceptance criteria
   ---------------------------------------------------------------------------

   --  AC1: command-line value.
   --  @relation(FUNC-PARSE-026)
   procedure Test_Req_AC1_Command_Line_Satisfies (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Output : constant Args.Argument_Access := New_Output;
   begin
      Root.Set_Env_Prefix (App, +ENV_PREFIX);
      Root.Add_Option (App, Output);
      Assert_Ok (Root.Run (App, Argv ("--output x")), "026-AC1");
      Assert (Root_Ran and then Values_Image (Output) = "x", "026-AC1: the handler runs with 'x'");
   end Test_Req_AC1_Command_Line_Satisfies;

   --  AC2: environment value.
   --  @relation(FUNC-PARSE-026)
   procedure Test_Req_AC2_Environment_Satisfies (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Output : constant Args.Argument_Access := New_Output;
   begin
      Set_Env ("APP_OUTPUT", "y");
      Root.Set_Env_Prefix (App, +ENV_PREFIX);
      Root.Add_Option (App, Output);
      Assert_Ok (Root.Run (App, Argv ("")), "026-AC2");
      Assert (Root_Ran and then Values_Image (Output) = "y", "026-AC2: the handler runs with 'y'");
      Clear_Env ("APP_OUTPUT");
   end Test_Req_AC2_Environment_Satisfies;

   --  AC3: provider value.
   --  @relation(FUNC-PARSE-026)
   procedure Test_Req_AC3_Provider_Satisfies (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Output : constant Args.Argument_Access := New_Output;
      P      : aliased List_Provider;
   begin
      P.Match_Name := +"output";
      VP.Append (P.Values, +"z");
      Root.Set_Env_Prefix (App, +ENV_PREFIX);
      Root.Add_Option (App, Output);
      Root.Register_Value_Provider (App, P'Unchecked_Access);
      Assert_Ok (Root.Run (App, Argv ("")), "026-AC3");
      Assert (Root_Ran and then Values_Image (Output) = "z", "026-AC3: the handler runs with 'z'");
   end Test_Req_AC3_Provider_Satisfies;

   --  AC4: no source; the declared default does not satisfy it (option made
   --  required with Set_Required, see New_Output).
   --  @relation(FUNC-PARSE-026)
   procedure Test_Req_AC4_Default_Does_Not_Satisfy (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Set_Env_Prefix (App, +ENV_PREFIX);
      Root.Add_Option (App, New_Output (With_Default => True));
      Assert_Required_Missing (Root.Run (App, Argv ("")), "026-AC4");
   end Test_Req_AC4_Default_Does_Not_Satisfy;

   --  AC5: short-name-only option (label "-o", not observable in-process;
   --  the fragment and exit code are).
   --  @relation(FUNC-PARSE-026)
   procedure Test_Req_AC5_Short_Only_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Short_Name => 'o', Description => +"Output", Required => True);
   begin
      Root.Add_Option (App, Opt);
      Assert_Required_Missing (Root.Run (App, Argv ("")), "026-AC5");
   end Test_Req_AC5_Short_Only_Option;

   --  AC6: same as AC4 without a declared default.
   --  @relation(FUNC-PARSE-026)
   procedure Test_Req_AC6_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Set_Env_Prefix (App, +ENV_PREFIX);
      Root.Add_Option (App, New_Output (With_Default => False));
      Assert_Required_Missing (Root.Run (App, Argv ("")), "026-AC6");
   end Test_Req_AC6_No_Default;

   --  AC7: --help wins.
   --  @relation(FUNC-PARSE-026)
   procedure Test_Req_AC7_Help_Wins (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Code : Root.Exit_Code;
   begin
      Root.Add_Option (App, New_Output);
      Code := Root.Run (App, Argv ("--help"));
      Assert (Code = Root.Exit_Success, "026-AC7: help succeeds");
      Assert (Required_Calls = 0, "026-AC7: no required error");
      Assert (No_Handler_Ran, "026-AC7: help, not the handler");
   end Test_Req_AC7_Help_Wins;

   --  AC10: the fragment goes through the translation callback.
   --  @relation(FUNC-PARSE-026)
   procedure Test_Req_AC10_Fragment_Routed_Through_Callback (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Rewrite_Required := True;
      Root.Add_Option (App, New_Output);
      Assert_Required_Missing (Root.Run (App, Argv ("")), "026-AC10 (rewritten)");
   end Test_Req_AC10_Fragment_Routed_Through_Callback;

   --  AC11: required options of every command on the resolved path only.
   --  @relation(FUNC-PARSE-026)
   procedure Test_Req_AC11_Resolved_Path_Scope (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      procedure Build (App : out Root.Root_Command_Access; With_Sibling : Boolean) is
         New_Root : constant Root.Root_Command_Access := New_App;
         Sub_Id   : constant Cmd.Command_Id := Add_Sub (New_Root, "sub", Sub_Handler'Access);
         Opt      : constant Args.Argument_Access := New_Output (With_Default => False);
         pragma Unreferenced (Sub_Id);
      begin
         App := New_Root;
         Root.Add_Option (App, Opt);
         if With_Sibling then
            declare
               Other_Id : constant Cmd.Command_Id := Add_Sub (App, "other", Other_Handler'Access);
            begin
               Root.Add_Option
                 (App,
                  Other_Id,
                  String_Args.Create_Option (Long_Name => +"level", Description => +"Level", Required => True));
            end;
         end if;
      end Build;

      App : Root.Root_Command_Access;
   begin
      Build (App, With_Sibling => False);
      Assert_Required_Missing (Root.Run (App, Argv ("sub")), "026-AC11 app sub");
      Reset_Spies;
      Build (App, With_Sibling => False);
      Assert_Ok (Root.Run (App, Argv ("--output x sub")), "026-AC11 app --output x sub");
      Assert (Sub_Ran, "026-AC11: app --output x sub runs the sub handler");
      Reset_Spies;
      Build (App, With_Sibling => False);
      Assert_Ok (Root.Run (App, Argv ("sub --output x")), "026-AC11 app sub --output x");
      Assert (Sub_Ran, "026-AC11: app sub --output x runs the sub handler");
      Reset_Spies;
      Build (App, With_Sibling => True);
      Assert_Ok (Root.Run (App, Argv ("sub --output x")), "026-AC11 sibling Required not checked");
      Assert (Sub_Ran, "026-AC11: a sibling's Required option is not checked");
   end Test_Req_AC11_Resolved_Path_Scope;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Option_Arity_Test) is
      use AUnit.Test_Cases;
   begin
      --  Unit: AST / parser
      Add_Routine
        (T,
         (Test_Make_Option_Defaults_Start_Of_Occurrence'Access,
          AUnit.Format ("AST: Make_Option defaults to an occurrence start, Position 0")));
      Add_Routine
        (T,
         (Test_Make_Option_And_Flag_Carry_New_Fields'Access,
          AUnit.Format ("AST: Make_Option / Make_Flag carry Is_Continuation and Position")));
      Add_Routine
        (T,
         (Test_Nodes_Equal_Compares_New_Fields'Access,
          AUnit.Format ("AST: Nodes_Equal compares Is_Continuation and Position")));
      Add_Routine (T, (Test_Def_Max_Values'Access, AUnit.Format ("Parser: Def_* Max_Values, Options_Equal")));
      Add_Routine
        (T,
         (Test_Parser_Stops_At_Max_Values'Access,
          AUnit.Format ("Parser: bounded variadic occurrence stops at Max_Values")));
      Add_Routine
        (T,
         (Test_Parser_Marks_Occurrence_Boundaries'Access,
          AUnit.Format ("Parser: continuation nodes mark occurrence boundaries")));
      Add_Routine
        (T,
         (Test_Parser_Single_And_Attached_Values'Access,
          AUnit.Format ("Parser: max 1 and attached value never continue")));
      --  Unit: factories
      Add_Routine
        (T,
         (Test_Factory_Default_Arity_Exactly_One'Access,
          AUnit.Format ("024-AC1: option factories default to exactly 1")));
      Add_Routine
        (T,
         (Test_AC2_Minimum_Zero_Arity_Rejected'Access,
          AUnit.Format ("024-AC2: minimum-0 option arity fails the precondition")));
      Add_Routine
        (T,
         (Test_Single_Value_Arity_Is_Exactly_One'Access,
          AUnit.Format ("024: Single_Value_Arity is exactly 1, the factory default")));
      Add_Routine
        (T,
         (Test_Req_AC12_Required_With_Default_Rejected'Access,
          AUnit.Format ("026-AC12: Required with a default fails the precondition")));
      Add_Routine
        (T,
         (Test_Is_Required_Follows_Declaration'Access,
          AUnit.Format ("026: Is_Required follows the declaration, not the arity")));
      --  Run: FUNC-PARSE-024
      Add_Routine
        (T, (Test_AC1_Default_Option_Binds_One_Value'Access, AUnit.Format ("024-AC1: --name v binds one value")));
      Add_Routine
        (T,
         (Test_AC3_Absent_Option_Not_Required'Access,
          AUnit.Format ("024-AC3: absent option of arity 1 is not required")));
      Add_Routine
        (T,
         (Test_AC4_Exactly_Two_Per_Occurrence'Access, AUnit.Format ("024-AC4: --pair a b ok, --pair a arity error")));
      Add_Routine
        (T,
         (Test_AC5_Variadic_Stops_At_Next_Option'Access,
          AUnit.Format ("024-AC5: 1+ option greedy up to the next option")));
      Add_Routine
        (T,
         (Test_AC6_Bounded_Variadic_Leaves_Rest_To_Positionals'Access,
          AUnit.Format ("024-AC6: at most 2, 'c' to positionals")));
      Add_Routine
        (T, (Test_AC7_Single_Value_Not_Greedy'Access, AUnit.Format ("024-AC7: arity 1 never takes a second token")));
      Add_Routine
        (T,
         (Test_AC8_Positional_Arity_Unchanged'Access, AUnit.Format ("024-AC8: positional arity counts total values")));
      Add_Routine
        (T,
         (Test_AC9_Attached_Form_Carries_One_Value'Access,
          AUnit.Format ("024-AC9: attached form carries exactly one value")));
      Add_Routine
        (T,
         (Test_Every_Occurrence_Is_Validated'Access, AUnit.Format ("024: every occurrence is validated (Repeatable)")));
      Add_Routine
        (T,
         (Test_Last_Wins_Validates_Surviving_Occurrence'Access,
          AUnit.Format ("025-AC20..22: Last_Wins validates only the surviving occurrence's arity")));
      Add_Routine
        (T,
         (Test_AC10_Source_List_Is_One_Occurrence'Access,
          AUnit.Format ("024-AC10 / 002-H AC1: env/provider list is one occurrence")));
      Add_Routine
        (T,
         (Test_AC11_Repeatable_Source_Values_Each_One_Occurrence'Access,
          AUnit.Format ("024-AC11 / 002-H AC2: Repeatable: each value one occurrence")));
      Add_Routine
        (T,
         (Test_Shell_002H_AC3_Single_Value_Not_Decoded'Access,
          AUnit.Format ("002-H AC3: Single arity-1 env value not decoded")));
      --  Run: FUNC-PARSE-026
      Add_Routine
        (T, (Test_Req_AC1_Command_Line_Satisfies'Access, AUnit.Format ("026-AC1: command line satisfies Required")));
      Add_Routine
        (T, (Test_Req_AC2_Environment_Satisfies'Access, AUnit.Format ("026-AC2: environment satisfies Required")));
      Add_Routine (T, (Test_Req_AC3_Provider_Satisfies'Access, AUnit.Format ("026-AC3: provider satisfies Required")));
      Add_Routine
        (T,
         (Test_Req_AC4_Default_Does_Not_Satisfy'Access, AUnit.Format ("026-AC4: default does not satisfy Required")));
      Add_Routine
        (T, (Test_Req_AC5_Short_Only_Option'Access, AUnit.Format ("026-AC5: short-only Required option missing")));
      Add_Routine
        (T, (Test_Req_AC6_No_Default'Access, AUnit.Format ("026-AC6: Required option without default missing")));
      Add_Routine (T, (Test_Req_AC7_Help_Wins'Access, AUnit.Format ("026-AC7: --help wins over Required")));
      Add_Routine
        (T,
         (Test_Req_AC10_Fragment_Routed_Through_Callback'Access,
          AUnit.Format ("026-AC10: fragment goes through the callback")));
      Add_Routine
        (T,
         (Test_Req_AC11_Resolved_Path_Scope'Access,
          AUnit.Format ("026-AC11: Required checked on the resolved path only")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (new Option_Arity_Test);
      return Result;
   end Suite;

end Aclida_Option_Arity_Tests;
