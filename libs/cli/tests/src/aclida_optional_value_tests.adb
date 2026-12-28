-------------------------------------------------------------------------------
--  Aclida_Optional_Value_Tests - Optional-value options (FUNC-PARSE-029)
--  (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-030)
--    @relation(FUNC-SHELL-002-H) @relation(FUNC-SHELL-002-F)
--    @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-026)
--    @relation(FUNC-PARSE-027) @relation(FUNC-PARSE-028)
--    @relation(FUNC-HELP-020)

with Aclida.Containers.String_Vectors;
with Aclida.UTF_8.Substitution;
with Ada.Assertions;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida_UTF8_Test_Text;
with String_Types; use String_Types;

with Aclida.CLI.Arity;
with Aclida.CLI.I18n;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Parsing;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Value_Source;

with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

with Aclida_Parse_Support;

package body Aclida_Optional_Value_Tests is
   package Sup renames Aclida_Parse_Support;

   package Ari renames Aclida.CLI.Arity;
   package Occ renames Aclida.CLI.Occurrences;
   package AST renames Aclida.CLI.Parsing.AST;
   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Par renames Aclida.CLI.Parsing.Parser;
   package VS renames Aclida.CLI.Value_Source;

   --  The FUNC-PARSE-029 acceptance-criteria enumeration
   type Color is (Always, Never, Auto);
   package Color_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Color);

   --  Numeric generics (declaration checks)
   type Level_Value is range 0 .. 9;
   package Int_Args is new Aclida.CLI.Types.Constrained.Integers (T => Level_Value);

   type Ratio_Value is digits 6 range 0.0 .. 10.0;
   package Float_Args is new Aclida.CLI.Types.Constrained.Floats (T => Ratio_Value);

   type Step_Value is delta 0.25 range 0.0 .. 10.0;
   package Fixed_Args is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Step_Value);

   type Byte_Value is mod 256;
   package Mod_Args is new Aclida.CLI.Types.Constrained.Modular (T => Byte_Value);

   use type AST.AST_Node_Kind;
   use type Aclida.CLI.Parsing.Source_Loc;
   use type Root.Exit_Code;
   use type VS.Value_Source;

   function "+" (S : String) return String_Type renames To_String_Type;
   function "+" (S : String) return String renames Aclida_UTF8_Test_Text.To_String_Type;

   ---------------------------------------------------------------------------
   --  Fixtures
   ---------------------------------------------------------------------------

   --  -c / --color: enumeration (Always, Never, Auto), implicit value
   --  Always, default Auto (overload B), default arity, given policy.
   function New_Color
     (Policy : Occ.Occurrence_Declaration := Occ.Root_Default; Allow_Empty : Boolean := False)
      return Args.Argument_Access
   is (Color_Args.Create_Optional_Value_Option
         (Long_Name       => "color",
          Short_Name      => 'c',
          Description     => "when to colorize the output",
          Implicit_Value  => Always,
          Occurrences     => Policy,
          Allow_Empty_Env => Allow_Empty,
          Default         => Auto));

   --  -v / --verbose flag
   function New_Verbose return Args.Flag_Access
   is (Args.New_Flag (Long_Name => "verbose", Short_Name => 'v', Description => "verbose output"));

   --  A string value vector of one or two elements ("" second = one element)
   function Str_Values (First : String; Second : String := "") return String_Args.Value_Vector is
      V : String_Args.Value_Vector := String_Args.Value_Vectors.Empty_Vector;
   begin
      String_Args.Value_Vectors.Append (V, +First);
      if Second'Length > 0 then
         String_Args.Value_Vectors.Append (V, +Second);
      end if;
      return V;
   end Str_Values;

   --  A UTF-8 text vector of one or two elements, as Set_Optional_Value takes it
   function Text_Values (First : String; Second : String := "") return Aclida.Containers.String_Vectors.Vector is
      V : Aclida.Containers.String_Vectors.Vector := Aclida.Containers.String_Vectors.Empty_Vector (Capacity => 2);
   begin
      Aclida.Containers.String_Vectors.Append (V, First);
      if Second'Length > 0 then
         Aclida.Containers.String_Vectors.Append (V, Second);
      end if;
      return V;
   end Text_Values;

   --  An enumeration value vector
   function Color_Values (First : Color; Second : Color) return Color_Args.Value_Vector is
      V : Color_Args.Value_Vector := Color_Args.Value_Vectors.Empty_Vector;
   begin
      Color_Args.Value_Vectors.Append (V, First);
      Color_Args.Value_Vectors.Append (V, Second);
      return V;
   end Color_Values;

   --  --tags: string, implicit values a, b, delimiter ',', arity 1 or more
   --  (overload C), given policy.
   function New_Tags (Policy : Occ.Occurrence_Declaration := Occ.Root_Default) return Args.Argument_Access
   is (String_Args.Create_Optional_Value_Option
         (Long_Name       => "tags",
          Description     => "tags",
          Arity_In        => Ari.One_Plus,
          Delimiters      => ",",
          Implicit_Values => Str_Values ("a", "b"),
          Occurrences     => Policy));

   --  The enumeration values bound to a color handle, as "ALWAYS, NEVER"
   function Colors_Image (Opt : Args.Argument_Access; From : Positive := 1) return String is
   begin
      if From > Color_Args.Value_Count (Opt) then
         return "";
      elsif From = Color_Args.Value_Count (Opt) then
         return Color'Image (Color_Args.Get_Value_At (Opt, From));
      else
         return Color'Image (Color_Args.Get_Value_At (Opt, From)) & String'(", ") & Colors_Image (Opt, From + 1);
      end if;
   end Colors_Image;

   procedure Assert_Ok (Code : Root.Exit_Code; Label : String) is
   begin
      Assert (Code = Root.Exit_Success, Label & ": exit code must be Exit_Success");
      Assert (Root_Ran or else Sub_Ran, Label & ": the handler runs");
      Assert (Arity_Calls = 0, Label & ": no arity error may be reported");
      Assert (Required_Calls = 0, Label & ": no required error may be reported");
   end Assert_Ok;

   procedure Assert_Usage_Error (Code : Root.Exit_Code; Label : String) is
   begin
      Assert (Code = Root.Exit_Usage_Error, Label & ": exit code must be Exit_Usage_Error");
      Assert (No_Handler_Ran, Label & ": no handler may run");
   end Assert_Usage_Error;

   --  Try a declaration expected to fail its precondition.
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

   ---------------------------------------------------------------------------
   --  Parser-level fixtures
   ---------------------------------------------------------------------------

   --  Lexer view: -c takes a value (required or optional is a parser
   --  decision, tech spec §3.5 principle 3), -v is a flag.
   LEX_DEFS : constant Lex.Leveled_Option_Def_Array :=
     [(Def => (Short_Name => 'c', Requires_Value => True), Level => 0, Inherited => True),
      (Def => (Short_Name => 'v', Requires_Value => False), Level => 0, Inherited => True)];

   --  Parser view: --color / -c optional value, -v / --verbose flag
   function Color_Defs return Par.Option_Vector is
      Defs : Par.Option_Vector (Par.Max_Options);
   begin
      Par.Option_Vectors.Append (Defs, Sup.Def_Option ('c', +"color", Max_Values => 1, Optional_Value => True));
      Par.Option_Vectors.Append (Defs, Sup.Def_Flag ('v', +"verbose"));
      return Defs;
   end Color_Defs;

   --  Tokenize (leveled, argv locations recorded) and parse an argv
   function Parse_Argv (V : Str_Vec.Vector) return Par.Parse_Result is
      Levels     : constant Lex.Level_Array (1 .. Natural (Str_Vec.Length (V))) := [others => 0];
      Lex_Result : constant Lex.Tokenize_Result := Lex.Tokenize_Args_Leveled (V, LEX_DEFS, Levels);
   begin
      Assert (Lex.Is_Success (Lex_Result), "the lexer must succeed");
      return Par.Parse_With_Options (Lex_Result.Tokens, Color_Defs);
   end Parse_Argv;

   --  The Nth option node of a parse tree
   function Option_Node (Tree : AST.Parse_Tree; Nth : Positive := 1) return AST.Parsed_Option is
      Seen : Natural := 0;
   begin
      if not AST.Is_Empty (Tree.Nodes) then
         for I in AST.First_Index (Tree.Nodes) .. AST.Last_Index (Tree.Nodes) loop
            declare
               Node : constant AST.AST_Node := AST.Element (Tree.Nodes, I);
            begin
               if Node.Kind = AST.Node_Option then
                  Seen := Seen + 1;
                  if Seen = Nth then
                     return Node.Option_Data;
                  end if;
               end if;
            end;
         end loop;
      end if;
      Assert (False, "the parse tree has no option node #" & Nth'Image);
      return Sup.Make_Opt_No_Value (+"none");
   end Option_Node;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Optional_Value_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Optional_Value_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Optional_Value_Test);
   overriding
   procedure Set_Up (T : in out Optional_Value_Test);
   overriding
   procedure Tear_Down (T : in out Optional_Value_Test);

   overriding
   function Name (T : Optional_Value_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Optional-value options (FUNC-PARSE-029)");
   end Name;

   overriding
   procedure Set_Up (T : in out Optional_Value_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
      Clear_Env ("APP_COLOR");
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Optional_Value_Test) is
      pragma Unreferenced (T);
   begin
      Aclida.CLI.I18n.Deactivate;
      Reset_Spies;
      Clear_Env ("APP_COLOR");
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Unit: factory overloads and accessors
   ---------------------------------------------------------------------------

   --  The four overloads of the Strings generic: A (one implicit value,
   --  Default_Hint), B (one implicit value, Default), C (implicit values,
   --  Default_Hint), D (implicit values, Defaults).
   --  @relation(FUNC-PARSE-029) @relation(FUNC-HELP-020)
   procedure Test_String_Overloads_Declare (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.19 llr_8_parse.45
      pragma Unreferenced (T);
      A : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name => "name", Implicit_Value => +"x", Default_Hint => "the user name");
      B : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option (Long_Name => "name", Implicit_Value => +"x", Default => +"d");
      C : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name       => "tags",
           Arity_In        => Ari.One_Plus,
           Delimiters      => ",",
           Implicit_Values => Str_Values ("a", "b"),
           Default_Hint    => "none");
      D : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name       => "tags",
           Arity_In        => Ari.One_Plus,
           Delimiters      => ",",
           Implicit_Values => Str_Values ("a", "b"),
           Defaults        => Str_Values ("c"));
   begin
      --  A
      Assert (Args.Is_Optional_Value (A), "029 A: an optional-value option");
      Assert (Args.Implicit_Count (A) = 1, "029 A: one implicit value");
      Assert (Args.Get_Implicit_Value (A, 1) = "x", "029 A: the implicit value is 'x'");
      Assert (Args.Get_Default_Hint (A) = "the user name", "029 A / HELP-020: the default hint is stored verbatim");
      Assert (Args.Get_Default_Display (A) = "the user name", "029 A / HELP-020: the display falls back to the hint");
      --  B
      Assert (Args.Is_Optional_Value (B) and then Args.Implicit_Count (B) = 1, "029 B: one implicit value");
      Assert (Args.Get_Implicit_Value (B, 1) = "x", "029 B: the implicit value is 'x'");
      Assert (Args.Get_Default_Value_As_String (B) = "d", "029 B: the default is 'd' (independent of 'x')");
      Assert (Args.Get_Default_Hint (B) = "", "029 B: no default hint");
      --  C
      Assert (Args.Is_Optional_Value (C) and then Args.Implicit_Count (C) = 2, "029 C: two implicit values");
      Assert
        (Args.Get_Implicit_Value (C, 1) = "a" and then Args.Get_Implicit_Value (C, 2) = "b",
         "029 C: implicit values 'a', 'b' in declaration order");
      Assert (Args.Get_Default_Hint (C) = "none", "029 C / HELP-020: the default hint is stored");
      Assert (Args.Get_Delimiters (C) = ",", "029 C: the delimiters are stored");
      --  D
      Assert (Args.Is_Optional_Value (D) and then Args.Implicit_Count (D) = 2, "029 D: two implicit values");
      Assert (Args.Get_Default_Value_As_String (D) = "c", "029 D: the defaults are 'c'");
      Assert (Args.Get_Default_Hint (D) = "", "029 D: no default hint");
   end Test_String_Overloads_Declare;

   --  The four overloads of the Enumerations generic.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-HELP-020)
   procedure Test_Enumeration_Overloads_Declare (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.19 llr_8_parse.45
      pragma Unreferenced (T);
      A : constant Args.Argument_Access :=
        Color_Args.Create_Optional_Value_Option
          (Long_Name => "color", Implicit_Value => Always, Default_Hint => "terminal-dependent");
      B : constant Args.Argument_Access := New_Color;
      C : constant Args.Argument_Access :=
        Color_Args.Create_Optional_Value_Option
          (Long_Name       => "colors",
           Arity_In        => Ari.One_Plus,
           Delimiters      => ",",
           Implicit_Values => Color_Values (Always, Never),
           Default_Hint    => "none");
      D : constant Args.Argument_Access :=
        Color_Args.Create_Optional_Value_Option
          (Long_Name       => "colors",
           Arity_In        => Ari.One_Plus,
           Delimiters      => ",",
           Implicit_Values => Color_Values (Always, Never),
           Defaults        => Color_Values (Auto, Auto));
   begin
      Assert (Args.Is_Optional_Value (A) and then Args.Implicit_Count (A) = 1, "029 A (enum): one implicit value");
      Assert
        (Args.Get_Implicit_Value (A, 1) = Color_Args.Representation_Of (Always),
         "029 A (enum): the implicit value is the representation of Always");
      Assert (Args.Get_Default_Hint (A) = "terminal-dependent", "029 A (enum): the hint is stored");
      Assert (Args.Is_Optional_Value (B) and then Args.Implicit_Count (B) = 1, "029 B (enum): one implicit value");
      Assert
        (Args.Get_Default_Value_As_String (B) = Color_Args.Representation_Of (Auto),
         "029 B (enum): the default is Auto, independent of the implicit value");
      Assert (Args.Is_Optional_Value (C) and then Args.Implicit_Count (C) = 2, "029 C (enum): two implicit values");
      Assert
        (Args.Get_Implicit_Value (C, 2) = Color_Args.Representation_Of (Never),
         "029 C (enum): the second implicit value is Never");
      Assert (Args.Get_Default_Hint (C) = "none", "029 C (enum): the hint is stored");
      Assert (Args.Is_Optional_Value (D) and then Args.Implicit_Count (D) = 2, "029 D (enum): two implicit values");
      Assert (Args.Get_Default_Hint (D) = "", "029 D (enum): no default hint");
   end Test_Enumeration_Overloads_Declare;

   --  Every typed option generic offers the declaration (integers, floats,
   --  fixed-point, modular); the implicit value is stored as text.
   --  @relation(FUNC-PARSE-029)
   procedure Test_Numeric_Generics_Declare (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.45
      pragma Unreferenced (T);
      Byte_Implicit : Mod_Args.Value_Vector := Mod_Args.Value_Vectors.Empty_Vector;
   begin
      Mod_Args.Value_Vectors.Append (Byte_Implicit, 7);
      Mod_Args.Value_Vectors.Append (Byte_Implicit, 9);
      declare
         Level : constant Args.Argument_Access :=
           Int_Args.Create_Optional_Value_Option (Long_Name => "level", Implicit_Value => 3, Default => 1);
         Ratio : constant Args.Argument_Access :=
           Float_Args.Create_Optional_Value_Option (Long_Name => "ratio", Implicit_Value => 1.5);
         Step  : constant Args.Argument_Access :=
           Fixed_Args.Create_Optional_Value_Option
             (Long_Name => "step", Implicit_Value => 0.5, Default_Hint => "automatic");
         Bytes : constant Args.Argument_Access :=
           Mod_Args.Create_Optional_Value_Option
             (Long_Name       => "bytes",
              Arity_In        => Ari.In_Range (1, 2),
              Delimiters      => ",",
              Implicit_Values => Byte_Implicit);
      begin
         Assert (Args.Is_Optional_Value (Level) and then Args.Implicit_Count (Level) = 1, "029: integer declaration");
         Assert (Args.Get_Implicit_Value (Level, 1) = "3", "029: the integer implicit value is stored as '3'");
         Assert (Args.Is_Optional_Value (Ratio) and then Args.Implicit_Count (Ratio) = 1, "029: float declaration");
         Assert (Args.Is_Optional_Value (Step) and then Args.Implicit_Count (Step) = 1, "029: fixed-point declaration");
         Assert (Args.Get_Default_Hint (Step) = "automatic", "029: fixed-point Default_Hint is stored");
         Assert (Args.Is_Optional_Value (Bytes) and then Args.Implicit_Count (Bytes) = 2, "029: modular declaration");
         Assert
           (Args.Get_Implicit_Value_As_String (Bytes) = "7,9",
            "029: modular implicit values joined with the canonical delimiter");
      end;
   end Test_Numeric_Generics_Declare;

   --  ADR-0043 D16a: No_Implicit_Values declares an optional-value option with no
   --  implicit value in every family (overloads C and D), and the option stays optional.
   --  @relation(FUNC-PARSE-029)
   procedure Test_No_Implicit_Values_Declare (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.45 llr_8_parse.46
      pragma Unreferenced (T);

      procedure Assert_Zero_Implicit (Opt : Args.Argument_Access; Label : String) is
      begin
         Assert (Args.Is_Optional_Value (Opt), Label & ": an optional-value option");
         Assert (Args.Implicit_Count (Opt) = 0, Label & ": no implicit value");
         Assert (Args.Has_Consistent_Value_Surface (Opt), Label & ": the value surface is consistent");
      end Assert_Zero_Implicit;

      Name  : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name => "name", Implicit_Values => String_Args.No_Implicit_Values);
      Tags  : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name => "tags", Implicit_Values => String_Args.No_Implicit_Values, Defaults => Str_Values ("c"));
      Level : constant Args.Argument_Access :=
        Int_Args.Create_Optional_Value_Option (Long_Name => "level", Implicit_Values => Int_Args.No_Implicit_Values);
      Ratio : constant Args.Argument_Access :=
        Float_Args.Create_Optional_Value_Option
          (Long_Name => "ratio", Implicit_Values => Float_Args.No_Implicit_Values);
      Step  : constant Args.Argument_Access :=
        Fixed_Args.Create_Optional_Value_Option (Long_Name => "step", Implicit_Values => Fixed_Args.No_Implicit_Values);
      Bytes : constant Args.Argument_Access :=
        Mod_Args.Create_Optional_Value_Option (Long_Name => "bytes", Implicit_Values => Mod_Args.No_Implicit_Values);
      Color : constant Args.Argument_Access :=
        Color_Args.Create_Optional_Value_Option
          (Long_Name => "color", Implicit_Values => Color_Args.No_Implicit_Values);
      Pair  : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name       => "pair",
           Arity_In        => Ari.Exactly (2),
           Delimiters      => ",",
           Implicit_Values => String_Args.No_Implicit_Values);
   begin
      Assert_Zero_Implicit (Name, "029-D16a strings, overload C");
      Assert_Zero_Implicit (Tags, "029-D16a strings, overload D");
      Assert (Args.Get_Default_Value_As_String (Tags) = "c", "029-D16a: the default is kept with no implicit value");
      Assert_Zero_Implicit (Level, "029-D16a integers");
      Assert_Zero_Implicit (Ratio, "029-D16a floats");
      Assert_Zero_Implicit (Step, "029-D16a fixed point");
      Assert_Zero_Implicit (Bytes, "029-D16a modular");
      Assert_Zero_Implicit (Color, "029-D16a enumerations");
      Assert_Zero_Implicit (Pair, "029-D16a delimited Exactly (2) with no implicit value");
      Assert (Args.Get_Implicit_Value_As_String (Pair) = "", "029-D16a: the implicit text is empty");
   end Test_No_Implicit_Values_Declare;

   --  Get_Implicit_Value_As_String: one value gives its text; several are
   --  joined with the canonical (first) delimiter; none gives "".
   --  @relation(FUNC-PARSE-029)
   procedure Test_Implicit_Value_As_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.45
      pragma Unreferenced (T);
      Tags  : constant Args.Argument_Access := New_Tags;
      Multi : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name       => "multi",
           Arity_In        => Ari.One_Plus,
           Delimiters      => ";,",
           Implicit_Values => Str_Values ("a", "b"));
      Plain : constant Args.Argument_Access := String_Args.Create_Option (Long_Name => "plain");
      Pos   : constant Args.Argument_Access := New_Pos ("word");
   begin
      Assert (Args.Get_Implicit_Value_As_String (New_Color) = Color_Args.Representation_Of (Always), "one value");
      Assert (Args.Get_Implicit_Value_As_String (Tags) = "a,b", "two values joined with ','");
      Assert (Args.Get_Implicit_Value_As_String (Multi) = "a;b", "joined with the canonical delimiter ';'");
      Assert (not Args.Is_Optional_Value (Plain), "Create_Option is not an optional-value option");
      Assert (Args.Implicit_Count (Plain) = 0, "Create_Option: no implicit value");
      Assert (Args.Get_Implicit_Value_As_String (Plain) = "", "Create_Option: '' (none)");
      Assert (not Args.Is_Optional_Value (Pos) and then Args.Implicit_Count (Pos) = 0, "positional: neutral values");
   end Test_Implicit_Value_As_String;

   --  An empty value joins as nothing, last or not: the joins read the same texts as before.
   --  @relation(FUNC-PARSE-029)
   procedure Test_Join_Keeps_Empty_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.45
      pragma Unreferenced (T);
      function Pair_Of (First, Second : String) return String_Args.Value_Vector is
         V : String_Args.Value_Vector := String_Args.Value_Vectors.Empty_Vector;
      begin
         String_Args.Value_Vectors.Append (V, +First);
         String_Args.Value_Vectors.Append (V, +Second);
         return V;
      end Pair_Of;

      function Make (First, Second : String) return Args.Argument_Access
      is (String_Args.Create_Optional_Value_Option
            (Long_Name       => "join",
             Arity_In        => Ari.One_Plus,
             Delimiters      => ",",
             Implicit_Values => Pair_Of (First, Second),
             Defaults        => Pair_Of (First, Second)));

      Last_Empty  : constant Args.Argument_Access := Make ("a", "");
      First_Empty : constant Args.Argument_Access := Make ("", "b");
      Both_Empty  : constant Args.Argument_Access := Make ("", "");
   begin
      Assert (Args.Get_Implicit_Value_As_String (Last_Empty) = "a,", "a final empty implicit value");
      Assert (Args.Get_Implicit_Value_As_String (First_Empty) = ",b", "a non-final empty implicit value");
      Assert (Args.Get_Implicit_Value_As_String (Both_Empty) = ",", "two empty implicit values");
      Assert (Args.Get_Default_Display (Last_Empty) = "a, ", "a final empty default value");
      Assert (Args.Get_Default_Display (First_Empty) = ", b", "a non-final empty default value");
   end Test_Join_Keeps_Empty_Values;

   --  An option whose declared default values grow at every read, as a legal override of the
   --  dispatching Get_Default_Value may do: the n-th read answers n octets.
   type Growing_Default_Option is new Args.Option with null record;

   Growing_Reads : Natural := 0;

   overriding
   function Default_Count (Self : access Growing_Default_Option) return Natural;

   overriding
   function Get_Default_Value (Self : access Growing_Default_Option; Index : Positive) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Default_Count (Self : access Growing_Default_Option) return Natural is
      pragma Unreferenced (Self);
   begin
      return 2;
   end Default_Count;

   overriding
   function Get_Default_Value (Self : access Growing_Default_Option; Index : Positive) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Self, Index);
   begin
      Growing_Reads := Growing_Reads + 1;
      return String'(1 .. Growing_Reads => 'v');
   end Get_Default_Value;

   --  The display reads each declared default once: a value that grows between reads
   --  neither overflows the joined text nor is read twice.
   --  @relation(FUNC-HELP-020)
   procedure Test_Display_Reads_Each_Default_Once (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.19
      pragma Unreferenced (T);
      Growing : constant Args.Argument_Access := new Growing_Default_Option;
   begin
      Growing_Reads := 0;
      Assert (Args.Get_Default_Display (Growing) = "v, vv", "each default value is read once, in order");
      Assert (Growing_Reads = 2, "two declared defaults, two reads");
   end Test_Display_Reads_Each_Default_Once;

   --  Several implicit values need a declared delimiter (the canonical one
   --  joins them): with one, they are accepted; one value is always legal, and
   --  a refused call changes nothing.
   --  @relation(FUNC-PARSE-029)
   procedure Test_Several_Values_Need_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.45
      pragma Unreferenced (T);
      Delimited : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name       => "delimited",
           Arity_In        => Ari.One_Plus,
           Delimiters      => ",",
           Implicit_Values => String_Args.No_Implicit_Values);
      Bare      : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name => "bare", Implicit_Values => String_Args.No_Implicit_Values);
      Refused   : Boolean := False;
   begin
      Args.Set_Optional_Value (Args.Option'Class (Delimited.all), Text_Values ("a", "b"));
      Assert
        (Args.Get_Implicit_Value_As_String (Delimited) = "a,b",
         "two values with a declared delimiter are accepted and joined");
      Args.Set_Optional_Value (Args.Option'Class (Bare.all), Text_Values ("a"));
      Assert (Args.Get_Implicit_Value_As_String (Bare) = "a", "one value without a delimiter is accepted");
      begin
         Args.Set_Optional_Value (Args.Option'Class (Bare.all), Text_Values ("a", "b"));
      exception
         when Ada.Assertions.Assertion_Error =>
            Refused := True;
      end;
      Assert (Refused, "two values without a delimiter are refused by the precondition");
      Assert (Args.Implicit_Count (Bare) = 1, "the refused call changes nothing");
   end Test_Several_Values_Need_Delimiter;

   --  An option that holds several implicit values keeps a delimiter: clearing
   --  it is refused by the precondition of Set_Delimiters and changes nothing;
   --  with at most one implicit value, clearing it is legal.
   --  @relation(FUNC-PARSE-029)
   procedure Test_Clearing_Delimiter_Needs_At_Most_One_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.45
      pragma Unreferenced (T);
      Several : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name       => "several",
           Arity_In        => Ari.One_Plus,
           Delimiters      => ",",
           Implicit_Values => String_Args.No_Implicit_Values);
      Single  : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name       => "single",
           Arity_In        => Ari.One_Plus,
           Delimiters      => ",",
           Implicit_Values => String_Args.No_Implicit_Values);
      Refused : Boolean := False;
   begin
      Args.Set_Optional_Value (Args.Option'Class (Several.all), Text_Values ("a", "b"));
      begin
         Args.Set_Delimiters (Args.Option'Class (Several.all), "");
      exception
         when Ada.Assertions.Assertion_Error =>
            Refused := True;
      end;
      Assert (Refused, "clearing the delimiter of two implicit values is refused by the precondition");
      Assert (Args.Has_Delimiters (Several), "the refused call changes nothing");
      Assert (Args.Get_Implicit_Value_As_String (Several) = "a,b", "the values are still joined");

      Args.Set_Optional_Value (Args.Option'Class (Single.all), Text_Values ("a"));
      Args.Set_Delimiters (Args.Option'Class (Single.all), "");
      Assert (not Args.Has_Delimiters (Single), "clearing the delimiter of one implicit value is allowed");
      Assert (Args.Implicit_Count (Args.Option'Class (Single.all)) = 1, "the option overload counts the values");
   end Test_Clearing_Delimiter_Needs_At_Most_One_Value;

   --  The join uses the octets of a multi-byte canonical delimiter (U+00B7),
   --  not its code point as a byte.
   --  @relation(FUNC-PARSE-029)
   procedure Test_Implicit_Join_Multibyte_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.45
      pragma Unreferenced (T);
      MIDDLE_DOT_UTF_8 : constant String := Character'Val (16#C2#) & Character'Val (16#B7#);
      Dotted           : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name       => "dotted",
           Arity_In        => Ari.One_Plus,
           Delimiters      => Args.Delimiters (MIDDLE_DOT_UTF_8),
           Implicit_Values => Str_Values ("a", "b"));
   begin
      Assert
        (Args.Get_Implicit_Value_As_String (Dotted) = "a" & MIDDLE_DOT_UTF_8 & "b",
         "two values joined by the two octets of U+00B7");
   end Test_Implicit_Join_Multibyte_Delimiter;

   --  The implicit text and the display default carry non-ASCII octets unchanged
   --  (A-U5e-11: UTF_8_String profiles).
   --  @relation(FUNC-PARSE-029) @relation(FUNC-HELP-020)
   procedure Test_Implicit_And_Display_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.19 llr_8_parse.45
      pragma Unreferenced (T);
      CAFE_CHECK : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & ' '
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      Hinted     : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name => "name", Implicit_Value => +CAFE_CHECK, Default_Hint => Args.Hint (CAFE_CHECK));
      Joined     : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name       => "tags",
           Arity_In        => Ari.One_Plus,
           Delimiters      => ",",
           Implicit_Values => Str_Values (CAFE_CHECK, CAFE_CHECK));
   begin
      Assert (Args.Get_Default_Display (Hinted) = CAFE_CHECK, "the display hint keeps its octets");
      Assert (Args.Get_Implicit_Value_As_String (Hinted) = CAFE_CHECK, "the implicit text keeps its octets");
      Assert
        (Args.Get_Implicit_Value_As_String (Joined) = CAFE_CHECK & ',' & CAFE_CHECK,
         "two non-ASCII values are joined octet by octet");
   end Test_Implicit_And_Display_Non_ASCII;

   --  "No greedy capture ... whatever the arity": an optional-value option
   --  never captures the following words, even with an arity maximum > 1.
   --  @relation(FUNC-PARSE-029)
   procedure Test_Captures_Following_Words_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the routine only queries the Args.Captures_Following_Words declaration property; no bare
      --  optional-value occurrence is parsed (llr_8_parse.46)
      pragma Unreferenced (T);
      Tags   : constant Args.Argument_Access := New_Tags;
      Ranged : constant Args.Argument_Access :=
        String_Args.Create_Optional_Value_Option
          (Long_Name => "span", Arity_In => Ari.In_Range (1, 3), Delimiters => ",", Implicit_Value => +"a");
      Greedy : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "files", Arity_In => Ari.One_Plus);
   begin
      Assert (Args.Is_Variadic (Tags), "029: --tags has an arity maximum > 1 (Is_Variadic)");
      Assert (not Args.Captures_Following_Words (Tags), "029: --tags (One_Plus) never captures following words");
      Assert (not Args.Captures_Following_Words (Ranged), "029: In_Range (1, 3) optional value: no capture");
      Assert (not Args.Captures_Following_Words (New_Color), "029: --color (max 1): no capture");
      Assert (Args.Captures_Following_Words (Greedy), "control: an undelimited One_Plus Create_Option captures");
   end Test_Captures_Following_Words_False;

   --  Has_Consistent_Value_Surface for optional-value options: a maximum > 1
   --  needs delimiters, the implicit count must satisfy the arity, a
   --  required option has no hint (Set_Arity / Set_Required stay public).
   --  @relation(FUNC-PARSE-029) @relation(FUNC-HELP-020)
   procedure Test_Consistent_Value_Surface (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.19 llr_8_parse.46
      pragma Unreferenced (T);
      Color_Opt : constant Args.Argument_Access := New_Color;
      Tags      : constant Args.Argument_Access := New_Tags;
      Hinted    : constant Args.Argument_Access :=
        Color_Args.Create_Optional_Value_Option
          (Long_Name => "color", Implicit_Value => Always, Default_Hint => "terminal-dependent");
   begin
      Assert (Args.Has_Consistent_Value_Surface (Color_Opt), "factory output is consistent (--color)");
      Assert (Args.Has_Consistent_Value_Surface (Tags), "factory output is consistent (--tags)");
      Assert (Args.Has_Consistent_Value_Surface (Hinted), "factory output is consistent (hint)");

      --  Two implicit values no longer satisfy an arity of exactly 3
      Args.Set_Arity (Tags.all, Ari.Arity'(Ari.Exactly (3)));
      Assert
        (not Args.Has_Consistent_Value_Surface (Tags),
         "029-AC10: Set_Arity (Exactly (3)) makes the two implicit values violate the arity");

      --  A maximum > 1 without delimiters: an attached word cannot carry a
      --  second value
      Args.Set_Arity (Color_Opt.all, Ari.Arity'(Ari.One_Plus));
      Assert
        (not Args.Has_Consistent_Value_Surface (Color_Opt),
         "029: Set_Arity (One_Plus) on an undelimited optional-value option is inconsistent");

      --  Required with a default hint
      Args.Set_Required (Args.Option'Class (Hinted.all), True);
      Assert (not Args.Has_Consistent_Value_Surface (Hinted), "HELP-020: Required with a default hint");
   end Test_Consistent_Value_Surface;

   --  Add_Option rejects an inconsistent value surface (precondition).
   --  @relation(FUNC-PARSE-029)
   procedure Test_Add_Option_Rejects_Inconsistent_Surface (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.45
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Tags   : constant Args.Argument_Access := New_Tags;
      Raised : Boolean := False;
   begin
      Args.Set_Arity (Tags.all, Ari.Arity'(Ari.Exactly (3)));
      begin
         Root.Add_Option (App, Tags);
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised := True;
      end;
      Assert (Raised, "029: Add_Option must fail its precondition on an inconsistent value surface");
   end Test_Add_Option_Rejects_Inconsistent_Surface;

   --  AC10: preconditions of the declaration.
   function Make_Pair_No_Delimiters return Args.Argument_Access
   is (String_Args.Create_Optional_Value_Option
         (Long_Name => "pair", Arity_In => Ari.Exactly (2), Implicit_Values => Str_Values ("a", "b")));
   function Make_Enum_Pair_No_Delimiters return Args.Argument_Access
   is (Color_Args.Create_Optional_Value_Option
         (Long_Name => "color", Arity_In => Ari.Exactly (2), Implicit_Value => Always, Default => Auto));
   function Make_Pair_Single_Implicit return Args.Argument_Access
   is (String_Args.Create_Optional_Value_Option
         (Long_Name => "pair", Arity_In => Ari.Exactly (2), Delimiters => ",", Implicit_Value => +"a"));
   function Make_Delimiters_Max_One return Args.Argument_Access
   is (String_Args.Create_Optional_Value_Option (Long_Name => "name", Delimiters => ",", Implicit_Value => +"a"));
   function Make_Required_With_Hint return Args.Argument_Access
   is (Color_Args.Create_Optional_Value_Option
         (Long_Name => "color", Implicit_Value => Always, Required => True, Default_Hint => "auto"));
   function Make_Pair_Accepted return Args.Argument_Access
   is (String_Args.Create_Optional_Value_Option
         (Long_Name       => "pair",
          Arity_In        => Ari.Exactly (2),
          Delimiters      => ",",
          Implicit_Values => Str_Values ("a", "b")));

   function Pair_No_Delimiters_Raises is new Raises_Assertion (Make_Pair_No_Delimiters);
   function Enum_Pair_No_Delimiters_Raises is new Raises_Assertion (Make_Enum_Pair_No_Delimiters);
   function Pair_Single_Implicit_Raises is new Raises_Assertion (Make_Pair_Single_Implicit);
   function Delimiters_Max_One_Raises is new Raises_Assertion (Make_Delimiters_Max_One);
   function Required_With_Hint_Raises is new Raises_Assertion (Make_Required_With_Hint);
   function Pair_Accepted_Raises is new Raises_Assertion (Make_Pair_Accepted);

   --  --opt with no implicit value (ADR-0043 D16a).
   function New_Without_Implicit return Args.Argument_Access
   is (String_Args.Create_Optional_Value_Option
         (Long_Name => "opt", Implicit_Values => String_Args.No_Implicit_Values));

   --  --pair: Exactly (2), delimited, no implicit value (ADR-0043 D16a).
   function New_Pair_Without_Implicit return Args.Argument_Access
   is (String_Args.Create_Optional_Value_Option
         (Long_Name       => "pair",
          Arity_In        => Ari.Exactly (2),
          Delimiters      => ",",
          Implicit_Values => String_Args.No_Implicit_Values));

   function Make_Pair_No_Implicit_No_Delimiters return Args.Argument_Access
   is (String_Args.Create_Optional_Value_Option
         (Long_Name => "pair", Arity_In => Ari.Exactly (2), Implicit_Values => String_Args.No_Implicit_Values));
   function Make_Pair_One_Implicit_Delimited return Args.Argument_Access
   is (String_Args.Create_Optional_Value_Option
         (Long_Name => "pair", Arity_In => Ari.Exactly (2), Delimiters => ",", Implicit_Values => Str_Values ("a")));

   function Pair_No_Implicit_No_Delimiters_Raises is new Raises_Assertion (Make_Pair_No_Implicit_No_Delimiters);
   function Pair_One_Implicit_Delimited_Raises is new Raises_Assertion (Make_Pair_One_Implicit_Delimited);
   function Pair_Without_Implicit_Raises is new Raises_Assertion (New_Pair_Without_Implicit);

   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-015) @relation(FUNC-HELP-020)
   procedure Test_AC10_Declaration_Preconditions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_12_help.19 llr_8_parse.17 llr_8_parse.45 llr_8_parse.46
      pragma Unreferenced (T);
   begin
      Assert (Pair_No_Delimiters_Raises, "029-AC10: Exactly (2) without delimiters must fail (strings)");
      Assert (Enum_Pair_No_Delimiters_Raises, "029-AC10: Exactly (2) without delimiters must fail (enumerations)");
      Assert
        (Pair_Single_Implicit_Raises,
         "029-AC10: Exactly (2), delimiter ',' and a single implicit value must fail (arity violated)");
      Assert (Delimiters_Max_One_Raises, "029 / 015-AC6: delimiters with an arity maximum of 1 must fail");
      Assert (Required_With_Hint_Raises, "029 / HELP-020-AC4: Required with a default hint must fail");
      Assert (not Pair_Accepted_Raises, "029-AC10 control: Exactly (2), ',' and two implicit values is accepted");
   end Test_AC10_Declaration_Preconditions;

   --  ADR-0043 D16a: the zero case relaxes only the implicit count; the arity still
   --  holds for the attached value.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-015)
   procedure Test_No_Implicit_Values_Preconditions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.45 llr_8_parse.17
      pragma Unreferenced (T);
   begin
      Assert (Pair_No_Implicit_No_Delimiters_Raises, "029-D16a: Exactly (2) without delimiters still fails");
      Assert (Pair_One_Implicit_Delimited_Raises, "029-D16a: Exactly (2) with one implicit value still fails");
      Assert (not Pair_Without_Implicit_Raises, "029-D16a control: Exactly (2), ',' and no implicit value is accepted");
   end Test_No_Implicit_Values_Preconditions;

   ---------------------------------------------------------------------------
   --  Unit: declarations of one spelling with different token shapes
   ---------------------------------------------------------------------------

   --  FUNC-PARSE-029 "Token shape": an optional-value spelling has its own
   --  token shape, and under the classification by level the nearest
   --  visible declaration decides it.  FUNC-PARSE-028 (amended, KI-024):
   --  only two declarations of one spelling on the SAME command conflict,
   --  whatever their shapes; on related levels they are accepted.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-028) @relation(FUNC-PARSE-027)
   procedure Test_Spelling_Shape_Declarations (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.42
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Add_Sub (App, "sub", Sub_Handler'Access);
   begin
      Root.Add_Option (App, New_Color);
      Assert
        (Root.Has_Conflicting_Declaration (App, String_Args.Create_Option (Long_Name => "color")),
         "028: a required-value --color conflicts with the optional-value --color of the same command");
      Assert
        (Root.Has_Conflicting_Declaration (App, New_Color), "028: two optional-value --color on one command conflict");
      Assert
        (not Root.Has_Conflicting_Declaration
               (App, Sub_Id, String_Args.Create_Option (Long_Name => "color", Short_Name => 'c')),
         "029 / 028: a required-value --color / -c on sub is accepted next to the root optional-value --color");
      Root.Add_Option (App, Sub_Id, String_Args.Create_Option (Long_Name => "output", Short_Name => 'o'));
      Assert
        (not Root.Has_Conflicting_Declaration
               (App,
                Color_Args.Create_Optional_Value_Option
                  (Long_Name => "output", Implicit_Value => Always, Default => Auto))
         and then not Root.Has_Conflicting_Declaration (App, Sub_Id, New_Color),
         "029 / 028: an optional-value spelling on the root next to a required-value one on sub is accepted");
   end Test_Spelling_Shape_Declarations;

   --  Run: the nearest visible declaration decides the token shape.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-027)
   procedure Test_Spelling_Shape_Nearest_Declaration_Decides (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.39 llr_8_parse.41
      pragma Unreferenced (T);

      procedure Build
        (App        : out Root.Root_Command_Access;
         Root_Color : out Args.Argument_Access;
         Sub_Color  : out Args.Argument_Access)
      is
         New_Root : constant Root.Root_Command_Access := New_App;
         Sub_Id   : constant Cmd.Command_Id := Add_Sub (New_Root, "sub", Sub_Handler'Access);
      begin
         App := New_Root;
         Root_Color := New_Color;
         Sub_Color := String_Args.Create_Option (Long_Name => "color", Description => "sub color");
         Root.Add_Option (App, Root_Color);
         Root.Add_Option (App, Sub_Id, Sub_Color);
      end Build;

      App        : Root.Root_Command_Access;
      Root_Color : Args.Argument_Access := New_Color;
      Sub_Color  : Args.Argument_Access := New_Color;
   begin
      --  At the sub level, --color takes its required value 'never'
      Build (App, Root_Color, Sub_Color);
      Assert_Ok (Root.Run (App, Argv ("sub --color never")), "029 shape: app sub --color never");
      Assert (Sub_Ran, "029 shape: the sub handler runs");
      Assert
        (Values_Image (Sub_Color) = "never",
         "029 shape: the sub --color (required value) takes 'never', got '" & Values_Image (Sub_Color) & "'");
      Assert (Args.Get_Value_Source (Root_Color) /= VS.CLI, "029 shape: the root --color is not set");

      --  At the root level, --color is a bare occurrence: 'sub' is the
      --  command word
      Reset_Spies;
      Build (App, Root_Color, Sub_Color);
      Assert_Ok (Root.Run (App, Argv ("--color sub")), "029 shape: app --color sub");
      Assert (Sub_Ran, "029 shape: 'sub' is the command word, the sub handler runs");
      Assert
        (Color_Args.Get_Value (Root_Color) = Always and then Args.Get_Value_Source (Root_Color) = VS.CLI,
         "029 shape: the root --color binds its implicit value Always");
      Assert (not String_Args.Has_Value (Sub_Color), "029 shape: the sub --color has no value");
   end Test_Spelling_Shape_Nearest_Declaration_Decides;

   ---------------------------------------------------------------------------
   --  Unit: parse tree and parser
   ---------------------------------------------------------------------------

   --  AST.Make_Option_No_Value: the bare occurrence (Has_Value False,
   --  Value_Loc No_Loc), with Position and Name_Loc recorded.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-024)
   procedure Test_Make_Option_No_Value_Fields (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: AST record-constructor state is not a behaviour stated by a test-verified LLR
      pragma Unreferenced (T);
      Word_Loc : constant Aclida.CLI.Parsing.Source_Loc := (Arg => 2, First => 0, Last => 0);
      Bare     : constant AST.Parsed_Option :=
        Sup.Make_Opt_No_Value (+"color", Is_Long => True, Position => 4, Name_Loc => Word_Loc);
      Short    : constant AST.Parsed_Option := Sup.Make_Opt_No_Value (+"c", Is_Long => False);
   begin
      Assert
        (Sup.Name_Text (Bare) = To_String_Type ("color") and then Bare.Is_Long,
         "Make_Option_No_Value: name and long form");
      Assert (not Bare.Has_Value, "Make_Option_No_Value: Has_Value is False");
      Assert (not Bare.Is_Continuation, "Make_Option_No_Value: start of an occurrence");
      Assert (Bare.Position = 4, "Make_Option_No_Value: Position is recorded");
      Assert (Bare.Name_Loc = Word_Loc, "Make_Option_No_Value: Name_Loc is recorded");
      Assert (Bare.Value_Loc = Aclida.CLI.Parsing.No_Loc, "Make_Option_No_Value: Value_Loc is No_Loc");
      Assert (not Short.Is_Long and then not Short.Has_Value, "Make_Option_No_Value: short form");
      Assert
        (Short.Position = 0 and then Short.Name_Loc = Aclida.CLI.Parsing.No_Loc,
         "Make_Option_No_Value: Position 0 and Name_Loc No_Loc by default");
   end Test_Make_Option_No_Value_Fields;

   --  Def_* carry Optional_Value (default False); Options_Equal compares it.
   --  @relation(FUNC-PARSE-029)
   procedure Test_Def_Option_Optional_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: flat-parser Option_Def state/equality is not a behaviour stated by a test-verified LLR
      pragma Unreferenced (T);
      Opt_Def   : constant Par.Option_Def := Sup.Def_Option ('c', +"color", Max_Values => 1, Optional_Value => True);
      Req_Def   : constant Par.Option_Def := Sup.Def_Option ('c', +"color", Max_Values => 1);
      Long_Def  : constant Par.Option_Def := Sup.Def_Long_Option (+"color", Max_Values => 1, Optional_Value => True);
      Short_Def : constant Par.Option_Def := Sup.Def_Short_Option ('c', Max_Values => 1, Optional_Value => True);
   begin
      Assert (Opt_Def.Optional_Value and then Opt_Def.Requires_Value, "an optional-value option takes a value");
      Assert (not Opt_Def.Is_Variadic, "an optional-value option does not capture following words");
      Assert (not Req_Def.Optional_Value, "Optional_Value defaults to False");
      Assert (Long_Def.Optional_Value and then Short_Def.Optional_Value, "Def_Long_Option / Def_Short_Option carry it");
      Assert (not Par.Options_Equal (Opt_Def, Req_Def), "Options_Equal compares Optional_Value");
      Assert
        (Par.Options_Equal (Opt_Def, Sup.Def_Option ('c', +"color", Max_Values => 1, Optional_Value => True)),
         "identical optional-value definitions are equal");
   end Test_Def_Option_Optional_Value;

   --  AC4 at parser level: a bare --color does NOT consume the next word.
   --  @relation(FUNC-PARSE-029)
   procedure Test_Parser_Bare_Long_Does_Not_Consume (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.46
      pragma Unreferenced (T);
      Result : constant Par.Parse_Result := Parse_Argv (Text_Argv ("--color never"));
   begin
      Assert (Par.Is_Success (Result), "029-AC4: --color never parses");
      declare
         Opt : constant AST.Parsed_Option := Option_Node (Result.Tree);
      begin
         Assert
           (Sup.Name_Text (Opt) = To_String_Type ("color") and then Opt.Is_Long, "029-AC4: the option node is --color");
         Assert (not Opt.Has_Value, "029-AC4: the bare occurrence has no value");
         Assert (not Opt.Is_Continuation, "029-AC4: the bare occurrence starts an occurrence");
         Assert (Opt.Position > 0, "029-AC4: the option token position is recorded");
         Assert (Opt.Name_Loc.Arg = 1, "029-AC4: Name_Loc points at argv element 1");
         Assert (Opt.Value_Loc = Aclida.CLI.Parsing.No_Loc, "029-AC4: Value_Loc is No_Loc");
      end;
      Assert (Result.Tree.Option_Count = 1, "029-AC4: one option node");
      Assert
        (Result.Tree.Argument_Count = 1 and then Sup.Argument_Text (Result.Tree, 1) = To_String_Type ("never"),
         "029-AC4: 'never' is left to the rest of the command line");
   end Test_Parser_Bare_Long_Does_Not_Consume;

   --  AC2 / AC6 at parser level: --color=never, -cnever, -c=never carry
   --  'never'; --color= and -c= carry the empty value (FUNC-PARSE-030).
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-030)
   procedure Test_Parser_Attached_Forms (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.45
      pragma Unreferenced (T);

      procedure Check (Line : String; Expected : String) is
         Result : constant Par.Parse_Result := Parse_Argv (Text_Argv (Line));
      begin
         Assert (Par.Is_Success (Result), "029: " & Line & " parses");
         declare
            Opt : constant AST.Parsed_Option := Option_Node (Result.Tree);
         begin
            Assert (Opt.Has_Value, "029: " & Line & " carries a value");
            Assert
              (Sup.Value_Text (Opt) = +Expected,
               "029: " & Line & " carries '" & Expected & "', got '" & To_UTF_8 (Sup.Value_Text (Opt)) & "'");
         end;
         Assert (Result.Tree.Option_Count = 1, "029: " & Line & ": one option node");
         Assert (Result.Tree.Argument_Count = 0, "029: " & Line & ": no positional");
      end Check;
   begin
      Check ("--color=never", "never");
      Check ("-cnever", "never");
      Check ("-c=never", "never");
      Check ("--color=", "");
      Check ("-c=", "");
   end Test_Parser_Attached_Forms;

   --  Absent, empty and bare are three parse-tree states of --color: no
   --  option node, a node with Has_Value True and Value "" (--color=), and a
   --  node with Has_Value False (bare --color).  The value alone cannot tell
   --  the last two apart; Has_Value does (FUNC-PARSE-029 / FUNC-PARSE-030).
   --  A separate empty element ("") is a value only where a value is
   --  expected: after a required-value option it is that value (statement 48,
   --  --name ""); after the bare optional-value --color it is a positional.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-030)
   procedure Test_Parser_Absent_Empty_Bare_Distinct (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.46 llr_8_parse.48
      pragma Unreferenced (T);
      Absent : constant Par.Parse_Result := Parse_Argv (Text_Argv ("--verbose"));
      Empty  : constant Par.Parse_Result := Parse_Argv (Text_Argv ("--color="));
      Bare   : constant Par.Parse_Result := Parse_Argv (Text_Argv ("--color"));
   begin
      Assert (Par.Is_Success (Absent), "absent: --verbose parses");
      Assert (Par.Is_Success (Empty), "empty: --color= parses");
      Assert (Par.Is_Success (Bare), "bare: --color parses");

      Assert (not Sup.Option_Present (Absent.Tree, +"color"), "absent: no --color option node");

      Assert (Sup.Option_Present (Empty.Tree, +"color"), "empty: --color= has an option node");
      Assert (Option_Node (Empty.Tree).Has_Value, "empty: --color= carries a value (Has_Value True)");
      Assert (Sup.Value_Text (Option_Node (Empty.Tree)) = Empty_String, "empty: --color= carries the empty value");

      Assert (Sup.Option_Present (Bare.Tree, +"color"), "bare: --color has an option node");
      Assert (not Option_Node (Bare.Tree).Has_Value, "bare: --color carries no value (Has_Value False)");
      Assert (Sup.Value_Text (Option_Node (Bare.Tree)) = Empty_String, "bare: --color value is empty");

      --  Separate empty element after a required-value option (statement 48).
      declare
         Name_Argv : Str_Vec.Vector := Text_Argv ("--name");
      begin
         Str_Vec.Append (Name_Argv, "");
         declare
            Levels     : constant Lex.Level_Array (1 .. Natural (Str_Vec.Length (Name_Argv))) := [others => 0];
            Lex_Result : constant Lex.Tokenize_Result := Lex.Tokenize_Args_Leveled (Name_Argv, LEX_DEFS, Levels);
            Options    : Par.Option_Vector (Par.Max_Options);
         begin
            Assert (Lex.Is_Success (Lex_Result), "separate empty: the lexer must succeed");
            Par.Option_Vectors.Append (Options, Sup.Def_Long_Option (+"name", Max_Values => 1));
            declare
               Required : constant Par.Parse_Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
            begin
               Assert (Par.Is_Success (Required), "separate empty: --name '' parses");
               Assert (Required.Tree.Option_Count = 1, "separate empty: one option node");
               Assert (Option_Node (Required.Tree).Has_Value, "separate empty: --name '' carries a value");
               Assert (Sup.Value_Text (Option_Node (Required.Tree)) = Empty_String, "separate empty: the value is ''");
               Assert (Required.Tree.Argument_Count = 0, "separate empty: the element is the value, not a positional");
            end;
         end;
      end;

      --  Separate empty element after the bare optional-value --color (029).
      declare
         Color_Argv : Str_Vec.Vector := Text_Argv ("--color");
      begin
         Str_Vec.Append (Color_Argv, "");
         declare
            Bare_Sep : constant Par.Parse_Result := Parse_Argv (Color_Argv);
         begin
            Assert (Par.Is_Success (Bare_Sep), "separate empty: --color '' parses");
            Assert (not Option_Node (Bare_Sep.Tree).Has_Value, "separate empty: bare --color takes no value");
            Assert
              (Bare_Sep.Tree.Argument_Count = 1 and then Sup.Argument_Text (Bare_Sep.Tree, 1) = Empty_String,
               "separate empty: '' is left as a positional");
         end;
      end;
   end Test_Parser_Absent_Empty_Bare_Distinct;

   --  AC5 at parser level: -vc (c last in its cluster) is a bare
   --  occurrence; -cv attaches 'v'.
   --  @relation(FUNC-PARSE-029)
   procedure Test_Parser_Short_Cluster (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.45 llr_8_parse.46
      pragma Unreferenced (T);
      Bare     : constant Par.Parse_Result := Parse_Argv (Text_Argv ("-vc never"));
      Attached : constant Par.Parse_Result := Parse_Argv (Text_Argv ("-cv"));
   begin
      Assert (Par.Is_Success (Bare), "029-AC5: -vc never parses");
      Assert (Bare.Tree.Flag_Count = 1, "029-AC5: -v is a flag");
      Assert
        (not Option_Node (Bare.Tree).Has_Value and then not Option_Node (Bare.Tree).Is_Long,
         "029-AC5: -c last in its cluster is a bare occurrence");
      Assert
        (Bare.Tree.Argument_Count = 1 and then Sup.Argument_Text (Bare.Tree, 1) = To_String_Type ("never"),
         "029-AC5: the next word is not consumed");
      Assert (Par.Is_Success (Attached), "029-AC5: -cv parses");
      Assert
        (Option_Node (Attached.Tree).Has_Value
         and then Sup.Value_Text (Option_Node (Attached.Tree)) = To_String_Type ("v"),
         "029-AC5: -cv attaches the rest of the cluster 'v'");
      Assert (Attached.Tree.Flag_Count = 0, "029-AC5: -cv sets no flag");
   end Test_Parser_Short_Cluster;

   --  Same-element rule (tech spec §4.5): a free-standing Option_Value token
   --  (the lexer emits one for "-é", an invalid short character) is not the
   --  value of a preceding optional-value option.
   --  @relation(FUNC-PARSE-029)
   procedure Test_Parser_Same_Element_Rule (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.46
      pragma Unreferenced (T);
      Eacute  : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Decoded : constant UTF_8_Decode_Result := From_UTF_8 (String'("-") & Eacute);
      V       : Str_Vec.Vector := Text_Argv ("--color");
   begin
      Assert (Is_Ok (Decoded), "test fixture UTF-8 must decode");
      Str_Vec.Append (V, Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (Get_Value (Decoded))));
      declare
         Result : constant Par.Parse_Result := Parse_Argv (V);
      begin
         --  Whatever the parser does with the stray word, it is never the
         --  value of --color.
         if Par.Is_Success (Result) then
            Assert
              (not Option_Node (Result.Tree).Has_Value,
               "029: --color followed by the separate word '-" & Eacute & "' is a bare occurrence");
            Assert (Result.Tree.Option_Count = 1, "029: the stray word is not an option value node");
         end if;
      end;
   end Test_Parser_Same_Element_Rule;

   ---------------------------------------------------------------------------
   --  Run: FUNC-PARSE-029 acceptance criteria
   ---------------------------------------------------------------------------

   --  AC1: --color and -c bind Always, value source command line.
   --  @relation(FUNC-PARSE-029)
   procedure Test_AC1_Bare_Occurrence_Binds_Implicit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.46
      pragma Unreferenced (T);

      procedure Check (Line : String) is
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Color;
      begin
         Reset_Spies;
         Root.Add_Option (App, Opt);
         Assert_Ok (Root.Run (App, Argv (Line)), "029-AC1 " & Line);
         Assert
           (Colors_Image (Opt) = "ALWAYS", "029-AC1 " & Line & ": the handler sees Always, got " & Colors_Image (Opt));
         Assert (Args.Get_Value_Source (Opt) = VS.CLI, "029-AC1 " & Line & ": value source command line");
      end Check;
   begin
      Check ("--color");
      Check ("-c");
   end Test_AC1_Bare_Occurrence_Binds_Implicit;

   --  AC2: --color=never, -cnever, -c=never bind Never.
   --  @relation(FUNC-PARSE-029)
   procedure Test_AC2_Attached_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.45
      pragma Unreferenced (T);

      procedure Check (Line : String) is
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Color;
      begin
         Reset_Spies;
         Root.Add_Option (App, Opt);
         Assert_Ok (Root.Run (App, Argv (Line)), "029-AC2 " & Line);
         Assert
           (Colors_Image (Opt) = "NEVER", "029-AC2 " & Line & ": the handler sees Never, got " & Colors_Image (Opt));
         Assert (Args.Get_Value_Source (Opt) = VS.CLI, "029-AC2 " & Line & ": value source command line");
      end Check;
   begin
      Check ("--color=never");
      Check ("-cnever");
      Check ("-c=never");
   end Test_AC2_Attached_Value;

   --  AC3: absent option: the default Auto, value source default.
   --  @relation(FUNC-PARSE-029)
   procedure Test_AC3_Absent_Option_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.47
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := New_Color;
   begin
      Root.Add_Option (App, Opt);
      Assert_Ok (Root.Run (App, Argv ("")), "029-AC3");
      Assert (Color_Args.Get_Value (Opt) = Auto, "029-AC3: the handler sees the default Auto");
      Assert (Args.Get_Value_Source (Opt) = VS.Default, "029-AC3: value source default");
   end Test_AC3_Absent_Option_Default;

   --  AC4: --color never: no greedy capture.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-023)
   procedure Test_AC4_No_Greedy_Capture (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.26 llr_8_parse.46
      pragma Unreferenced (T);
   begin
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Color;
         Pos : constant Args.Argument_Access := New_Pos ("word");
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, Opt);
         Root.Add_Argument (App, Pos);
         Assert_Ok (Root.Run (App, Argv ("--color never")), "029-AC4 with positional");
         Assert (Colors_Image (Opt) = "ALWAYS", "029-AC4: the option is Always, got " & Colors_Image (Opt));
         Assert (Values_Image (Pos) = "never", "029-AC4: the positional receives 'never'");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, New_Color);
         Assert_Usage_Error (Root.Run (App, Argv ("--color never")), "029-AC4 without positional");
         Assert
           (Unexpected_Calls = 1 and then Unexpected_Param = To_String_Type ("never"),
            "029-AC4: 'unexpected argument 'never'' is reported once");
      end;
   end Test_AC4_No_Greedy_Capture;

   --  ADR-0043 D16a, D16b: a bare zero-implicit option takes no operand; an attached
   --  value keeps the arity; a bare occurrence of a delimited Exactly (2) option is accepted.
   --  @relation(FUNC-PARSE-029)
   procedure Test_No_Implicit_Values_Parse (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.46 llr_8_parse.32 llr_8_parse.37
      pragma Unreferenced (T);
   begin
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Without_Implicit;
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, Opt);
         Assert_Usage_Error (Root.Run (App, Argv ("--opt next")), "029-D16a: 'next' is not a value of a bare --opt");
         Assert
           (Unexpected_Calls = 1 and then Unexpected_Param = To_String_Type ("next"),
            "029-D16a: 'next' is reported as an unexpected operand");
      end;
      Reset_Spies;
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Pair : constant Args.Argument_Access := New_Pair_Without_Implicit;
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, Pair);
         Assert_Ok (Root.Run (App, Argv ("--pair")), "029-D16a: a bare --pair is accepted (no arity check)");
         Assert (Args.Is_Optional_Value (Pair), "029-D16a: --pair is an optional-value option");
         Reset_Spies;
         Assert_Usage_Error (Root.Run (App, Argv ("--pair=a")), "029-D16a: an attached value keeps Exactly (2)");
      end;
   end Test_No_Implicit_Values_Parse;

   --  ADR-0043 D16h: in every family the typed accessors show the declared default
   --  for an absent option (KI-009) and hide it from a bare occurrence with no
   --  implicit value, which binds nothing.
   --  @relation(FUNC-CS-004)
   procedure Test_Typed_Accessors_Bare_Hides_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.46 llr_8_parse.47
      pragma Unreferenced (T);
   begin
      --  strings
      declare
         Opt : constant Args.Argument_Access :=
           String_Args.Create_Optional_Value_Option
             (Long_Name => "opt", Implicit_Values => String_Args.No_Implicit_Values, Defaults => Str_Values ("d"));
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Option (App, Opt);
         Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "D16h strings: the absent run succeeds");
         Assert
           (String_Args.Has_Value (Opt) and then String_Args.Value_Count (Opt) = 1,
            "D16h strings: an absent option keeps its default");
         Assert (Root.Run (App, Argv ("--opt")) = Root.Exit_Success, "D16h strings: the bare run succeeds");
         Assert
           (not String_Args.Has_Value (Opt) and then String_Args.Value_Count (Opt) = 0,
            "D16h strings: a bare occurrence hides the default");
         Assert
           (String_Args.Value_Vectors.Is_Empty (String_Args.Get_Values (Opt)),
            "D16h strings: no typed values after a bare occurrence");
      end;

      --  integers
      declare
         Defaults : Int_Args.Value_Vector := Int_Args.Value_Vectors.Empty_Vector;
      begin
         Int_Args.Value_Vectors.Append (Defaults, 3);
         declare
            Opt : constant Args.Argument_Access :=
              Int_Args.Create_Optional_Value_Option
                (Long_Name => "opt", Implicit_Values => Int_Args.No_Implicit_Values, Defaults => Defaults);
            App : constant Root.Root_Command_Access := New_App;
         begin
            Root.Add_Option (App, Opt);
            Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "D16h integers: the absent run succeeds");
            Assert
              (Int_Args.Has_Value (Opt) and then Int_Args.Value_Count (Opt) = 1,
               "D16h integers: an absent option keeps its default");
            Assert (Root.Run (App, Argv ("--opt")) = Root.Exit_Success, "D16h integers: the bare run succeeds");
            Assert
              (not Int_Args.Has_Value (Opt) and then Int_Args.Value_Count (Opt) = 0,
               "D16h integers: a bare occurrence hides the default");
            Assert
              (Int_Args.Value_Vectors.Is_Empty (Int_Args.Get_Values (Opt)),
               "D16h integers: no typed values after a bare occurrence");
         end;
      end;

      --  floats
      declare
         Defaults : Float_Args.Value_Vector := Float_Args.Value_Vectors.Empty_Vector;
      begin
         Float_Args.Value_Vectors.Append (Defaults, 1.5);
         declare
            Opt : constant Args.Argument_Access :=
              Float_Args.Create_Optional_Value_Option
                (Long_Name => "opt", Implicit_Values => Float_Args.No_Implicit_Values, Defaults => Defaults);
            App : constant Root.Root_Command_Access := New_App;
         begin
            Root.Add_Option (App, Opt);
            Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "D16h floats: the absent run succeeds");
            Assert
              (Float_Args.Has_Value (Opt) and then Float_Args.Value_Count (Opt) = 1,
               "D16h floats: an absent option keeps its default");
            Assert (Root.Run (App, Argv ("--opt")) = Root.Exit_Success, "D16h floats: the bare run succeeds");
            Assert
              (not Float_Args.Has_Value (Opt) and then Float_Args.Value_Count (Opt) = 0,
               "D16h floats: a bare occurrence hides the default");
            Assert
              (Float_Args.Value_Vectors.Is_Empty (Float_Args.Get_Values (Opt)),
               "D16h floats: no typed values after a bare occurrence");
         end;
      end;

      --  fixed point
      declare
         Defaults : Fixed_Args.Value_Vector := Fixed_Args.Value_Vectors.Empty_Vector;
      begin
         Fixed_Args.Value_Vectors.Append (Defaults, 0.5);
         declare
            Opt : constant Args.Argument_Access :=
              Fixed_Args.Create_Optional_Value_Option
                (Long_Name => "opt", Implicit_Values => Fixed_Args.No_Implicit_Values, Defaults => Defaults);
            App : constant Root.Root_Command_Access := New_App;
         begin
            Root.Add_Option (App, Opt);
            Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "D16h fixed point: the absent run succeeds");
            Assert
              (Fixed_Args.Has_Value (Opt) and then Fixed_Args.Value_Count (Opt) = 1,
               "D16h fixed point: an absent option keeps its default");
            Assert (Root.Run (App, Argv ("--opt")) = Root.Exit_Success, "D16h fixed point: the bare run succeeds");
            Assert
              (not Fixed_Args.Has_Value (Opt) and then Fixed_Args.Value_Count (Opt) = 0,
               "D16h fixed point: a bare occurrence hides the default");
            Assert
              (Fixed_Args.Value_Vectors.Is_Empty (Fixed_Args.Get_Values (Opt)),
               "D16h fixed point: no typed values after a bare occurrence");
         end;
      end;

      --  modular
      declare
         Defaults : Mod_Args.Value_Vector := Mod_Args.Value_Vectors.Empty_Vector;
      begin
         Mod_Args.Value_Vectors.Append (Defaults, 7);
         declare
            Opt : constant Args.Argument_Access :=
              Mod_Args.Create_Optional_Value_Option
                (Long_Name => "opt", Implicit_Values => Mod_Args.No_Implicit_Values, Defaults => Defaults);
            App : constant Root.Root_Command_Access := New_App;
         begin
            Root.Add_Option (App, Opt);
            Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "D16h modular: the absent run succeeds");
            Assert
              (Mod_Args.Has_Value (Opt) and then Mod_Args.Value_Count (Opt) = 1,
               "D16h modular: an absent option keeps its default");
            Assert (Root.Run (App, Argv ("--opt")) = Root.Exit_Success, "D16h modular: the bare run succeeds");
            Assert
              (not Mod_Args.Has_Value (Opt) and then Mod_Args.Value_Count (Opt) = 0,
               "D16h modular: a bare occurrence hides the default");
            Assert
              (Mod_Args.Value_Vectors.Is_Empty (Mod_Args.Get_Values (Opt)),
               "D16h modular: no typed values after a bare occurrence");
         end;
      end;

      --  enumerations
      declare
         Defaults : Color_Args.Value_Vector := Color_Args.Value_Vectors.Empty_Vector;
      begin
         Color_Args.Value_Vectors.Append (Defaults, Auto);
         declare
            Opt : constant Args.Argument_Access :=
              Color_Args.Create_Optional_Value_Option
                (Long_Name => "opt", Implicit_Values => Color_Args.No_Implicit_Values, Defaults => Defaults);
            App : constant Root.Root_Command_Access := New_App;
         begin
            Root.Add_Option (App, Opt);
            Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "D16h enumerations: the absent run succeeds");
            Assert
              (Color_Args.Has_Value (Opt) and then Color_Args.Value_Count (Opt) = 1,
               "D16h enumerations: an absent option keeps its default");
            Assert (Root.Run (App, Argv ("--opt")) = Root.Exit_Success, "D16h enumerations: the bare run succeeds");
            Assert
              (not Color_Args.Has_Value (Opt) and then Color_Args.Value_Count (Opt) = 0,
               "D16h enumerations: a bare occurrence hides the default");
            Assert
              (Color_Args.Value_Vectors.Is_Empty (Color_Args.Get_Values (Opt)),
               "D16h enumerations: no typed values after a bare occurrence");
         end;
      end;
   end Test_Typed_Accessors_Bare_Hides_Default;

   --  AC5: -vc sets -v and binds Always; -cv attaches 'v' (conversion error).
   --  @relation(FUNC-PARSE-029)
   procedure Test_AC5_Short_Clusters (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.45 llr_8_parse.46
      pragma Unreferenced (T);
   begin
      declare
         App     : constant Root.Root_Command_Access := New_App;
         Opt     : constant Args.Argument_Access := New_Color;
         Verbose : constant Args.Flag_Access := New_Verbose;
      begin
         Root.Add_Flag (App, Verbose);
         Root.Add_Option (App, Opt);
         Assert_Ok (Root.Run (App, Argv ("-vc")), "029-AC5 -vc");
         Assert (Args.Is_Set (Verbose), "029-AC5: -v is set");
         Assert (Colors_Image (Opt) = "ALWAYS", "029-AC5: --color is Always, got " & Colors_Image (Opt));
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Flag (App, New_Verbose);
         Root.Add_Option (App, New_Color);
         Assert_Usage_Error (Root.Run (App, Argv ("-cv")), "029-AC5 -cv");
         Assert (Arity_Calls = 0, "029-AC5: -cv is a conversion error on 'v', not an arity error");
      end;
   end Test_AC5_Short_Clusters;

   --  AC6: --color= binds the empty value, whose conversion fails (also -c=).
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-030)
   procedure Test_AC6_Empty_Attached_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.45
      pragma Unreferenced (T);

      procedure Check (Line : String) is
         App : constant Root.Root_Command_Access := New_App;
      begin
         Reset_Spies;
         Root.Add_Option (App, New_Color);
         Assert_Usage_Error (Root.Run (App, Argv (Line)), "029-AC6 " & Line);
         Assert (Arity_Calls = 0, "029-AC6 " & Line & ": a conversion error, not an arity error");
      end Check;
   begin
      Check ("--color=");
      Check ("-c=");
   end Test_AC6_Empty_Attached_Value;

   --  AC7: --color --color=never under Single / Repeatable / Last_Wins.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-025)
   procedure Test_AC7_Occurrence_Policies (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.34 llr_8_parse.47
      pragma Unreferenced (T);
   begin
      declare
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Option (App, New_Color (Policy => Occ.Single));
         Assert_Usage_Error (Root.Run (App, Argv ("--color --color=never")), "029-AC7 Single");
         Assert (Repeat_Calls = 1, "029-AC7 Single: the repeated option is reported once");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Color (Policy => Occ.Repeatable);
      begin
         Root.Add_Option (App, Opt);
         Assert_Ok (Root.Run (App, Argv ("--color --color=never")), "029-AC7 Repeatable");
         Assert
           (Colors_Image (Opt) = "ALWAYS, NEVER",
            "029-AC7 Repeatable: the handler sees Always, Never, got " & Colors_Image (Opt));
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Color (Policy => Occ.Last_Wins);
      begin
         Root.Add_Option (App, Opt);
         Assert_Ok (Root.Run (App, Argv ("--color --color=never")), "029-AC7 Last_Wins");
         Assert (Colors_Image (Opt) = "NEVER", "029-AC7 Last_Wins: the handler sees Never, got " & Colors_Image (Opt));
      end;
   end Test_AC7_Occurrence_Policies;

   --  AC8 + FUNC-SHELL-002-H AC7: APP_COLOR=never binds Never; an empty
   --  APP_COLOR follows FUNC-SHELL-002-F and never yields Always.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-SHELL-002-H) @relation(FUNC-SHELL-002-F)
   procedure Test_AC8_Environment_Is_Always_A_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.6 llr_8_parse.47
      pragma Unreferenced (T);
   begin
      Set_Env ("APP_COLOR", "never");
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Color;
      begin
         Root.Set_Env_Prefix (App, +ENV_PREFIX);
         Root.Add_Option (App, Opt);
         Assert_Ok (Root.Run (App, Argv ("")), "029-AC8 APP_COLOR=never");
         Assert
           (Colors_Image (Opt) = "NEVER", "029-AC8 / 002-H AC7: the handler sees Never, got " & Colors_Image (Opt));
         Assert (Args.Get_Value_Source (Opt) = VS.Environment, "029-AC8: value source environment");
      end;

      --  Empty variable, not accepted as empty: treated as unset (default)
      Reset_Spies;
      Set_Env ("APP_COLOR", "");
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Color;
      begin
         Root.Set_Env_Prefix (App, +ENV_PREFIX);
         Root.Add_Option (App, Opt);
         Assert_Ok (Root.Run (App, Argv ("")), "029-AC8 APP_COLOR=''");
         Assert
           (Colors_Image (Opt) = "AUTO",
            "029-AC8 / 002-F: an empty APP_COLOR is unset, the default Auto applies, got " & Colors_Image (Opt));
         Assert (Args.Get_Value_Source (Opt) = VS.Default, "029-AC8: value source default");
      end;

      --  Empty variable accepted as empty (Allow_Empty_Env): the empty value
      --  is a value, its conversion fails; never the implicit Always
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Color (Allow_Empty => True);
      begin
         Root.Set_Env_Prefix (App, +ENV_PREFIX);
         Root.Add_Option (App, Opt);
         Assert_Usage_Error (Root.Run (App, Argv ("")), "029-AC8 APP_COLOR='' with Allow_Empty_Env");
         Assert
           (not (Color_Args.Has_Value (Opt)
                 and then Args.Get_Value_Source (Opt) = VS.Environment
                 and then Color_Args.Get_Value (Opt) = Always),
            "029-AC8: an empty APP_COLOR never yields Always");
      end;
      Clear_Env ("APP_COLOR");
   end Test_AC8_Environment_Is_Always_A_Value;

   --  AC9: string --tags with implicit values a, b, delimiter ',', 1 or more.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-015)
   procedure Test_AC9_Implicit_Value_List (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.18 llr_8_parse.46
      pragma Unreferenced (T);
   begin
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Tags : constant Args.Argument_Access := New_Tags;
      begin
         Root.Add_Option (App, Tags);
         Assert_Ok (Root.Run (App, Argv ("--tags")), "029-AC9 --tags");
         Assert (Values_Image (Tags) = "a, b", "029-AC9: --tags binds 'a, b', got '" & Values_Image (Tags) & "'");
         Assert (Args.Get_Value_Source (Tags) = VS.CLI, "029-AC9: value source command line");
      end;
      Reset_Spies;
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Tags : constant Args.Argument_Access := New_Tags;
      begin
         Root.Add_Option (App, Tags);
         Assert_Ok (Root.Run (App, Argv ("--tags=x,y,z")), "029-AC9 --tags=x,y,z");
         Assert
           (Values_Image (Tags) = "x, y, z",
            "029-AC9: --tags=x,y,z binds 'x, y, z', got '" & Values_Image (Tags) & "'");
      end;
      Reset_Spies;
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Tags : constant Args.Argument_Access := New_Tags;
         Rest : constant Args.Argument_Access := New_Variadic_Pos ("rest");
      begin
         Root.Set_Direct_Mode (App);
         Root.Add_Option (App, Tags);
         Root.Add_Argument (App, Rest);
         Assert_Ok (Root.Run (App, Argv ("--tags x")), "029-AC9 --tags x");
         Assert (Values_Image (Tags) = "a, b", "029-AC9: --tags x binds 'a, b', got '" & Values_Image (Tags) & "'");
         Assert (Values_Image (Rest) = "x", "029-AC9: 'x' is handed on, got '" & Values_Image (Rest) & "'");
      end;
   end Test_AC9_Implicit_Value_List;

   --  AC11: a Required optional-value option is satisfied by a bare --color.
   --  @relation(FUNC-PARSE-029) @relation(FUNC-PARSE-026)
   procedure Test_AC11_Bare_Occurrence_Satisfies_Required (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.37 llr_8_parse.47
      pragma Unreferenced (T);

      function New_Required_Color return Args.Argument_Access
      is (Color_Args.Create_Optional_Value_Option
            (Long_Name => "color", Short_Name => 'c', Implicit_Value => Always, Required => True));
   begin
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Required_Color;
      begin
         Root.Add_Option (App, Opt);
         Assert_Ok (Root.Run (App, Argv ("--color")), "029-AC11 --color");
         Assert (Colors_Image (Opt) = "ALWAYS", "029-AC11: the handler sees Always");
      end;
      Reset_Spies;
      declare
         App : constant Root.Root_Command_Access := New_App;
      begin
         Root.Add_Option (App, New_Required_Color);
         Assert_Usage_Error (Root.Run (App, Argv ("")), "029-AC11 absent");
         Assert (Required_Calls = 1, "029-AC11 control: the absent Required option is reported");
      end;
   end Test_AC11_Bare_Occurrence_Satisfies_Required;

   --  AC12: after --, --color is an operand; the option is not set.
   --  @relation(FUNC-PARSE-029)
   procedure Test_AC12_Operand_After_Double_Dash (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.8 llr_8_parse.47
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Opt  : constant Args.Argument_Access := New_Color;
      Rest : constant Args.Argument_Access := New_Variadic_Pos ("rest");
   begin
      Root.Set_Direct_Mode (App);
      Root.Add_Option (App, Opt);
      Root.Add_Argument (App, Rest);
      Assert_Ok (Root.Run (App, Argv ("-- --color")), "029-AC12");
      Assert (Values_Image (Rest) = "--color", "029-AC12: '--color' is an operand, got '" & Values_Image (Rest) & "'");
      Assert (Args.Get_Value_Source (Opt) /= VS.CLI, "029-AC12: the option is not set from the command line");
      Assert (Colors_Image (Opt) = "AUTO", "029-AC12: the option keeps its default Auto");
   end Test_AC12_Operand_After_Double_Dash;

   --  Overload D at run time: the defaults apply when absent, the implicit
   --  values on a bare occurrence (they differ); the integer generic binds
   --  its implicit value through the standard conversion.
   --  @relation(FUNC-PARSE-029)
   procedure Test_Default_Independent_Of_Implicit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.47
      pragma Unreferenced (T);

      function New_D return Args.Argument_Access
      is (String_Args.Create_Optional_Value_Option
            (Long_Name       => "tags",
             Arity_In        => Ari.One_Plus,
             Delimiters      => ",",
             Implicit_Values => Str_Values ("a", "b"),
             Defaults        => Str_Values ("c")));
   begin
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Tags : constant Args.Argument_Access := New_D;
      begin
         Root.Add_Option (App, Tags);
         Assert_Ok (Root.Run (App, Argv ("")), "029 D absent");
         Assert (Values_Image (Tags) = "c", "029 D: absent binds the defaults 'c', got '" & Values_Image (Tags) & "'");
         Assert (Args.Get_Value_Source (Tags) = VS.Default, "029 D: absent: value source default");
      end;
      Reset_Spies;
      declare
         App  : constant Root.Root_Command_Access := New_App;
         Tags : constant Args.Argument_Access := New_D;
      begin
         Root.Add_Option (App, Tags);
         Assert_Ok (Root.Run (App, Argv ("--tags")), "029 D bare");
         Assert
           (Values_Image (Tags) = "a, b", "029 D: bare binds the implicit 'a, b', got '" & Values_Image (Tags) & "'");
      end;
      Reset_Spies;
      declare
         App   : constant Root.Root_Command_Access := New_App;
         Level : constant Args.Argument_Access :=
           Int_Args.Create_Optional_Value_Option (Long_Name => "level", Implicit_Value => 3, Default => 1);
      begin
         Root.Add_Option (App, Level);
         Assert_Ok (Root.Run (App, Argv ("--level")), "029 integer bare");
         Assert (Int_Args.Get_Value (Level) = 3, "029 integer: --level binds the implicit value 3");
         Assert (Args.Get_Value_Source (Level) = VS.CLI, "029 integer: value source command line");
      end;
   end Test_Default_Independent_Of_Implicit;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Optional_Value_Test) is
      use AUnit.Test_Cases;
   begin
      --  Unit: factories and accessors
      Add_Routine
        (T, (Test_String_Overloads_Declare'Access, AUnit.Format ("029: string overloads A/B/C/D declare and store")));
      Add_Routine
        (T,
         (Test_Enumeration_Overloads_Declare'Access,
          AUnit.Format ("029: enumeration overloads A/B/C/D declare and store")));
      Add_Routine
        (T,
         (Test_Numeric_Generics_Declare'Access,
          AUnit.Format ("029: integers / floats / fixed-point / modular declare")));
      Add_Routine
        (T,
         (Test_No_Implicit_Values_Declare'Access,
          AUnit.Format ("029-D16a: No_Implicit_Values declares a zero-implicit option")));
      Add_Routine
        (T,
         (Test_No_Implicit_Values_Preconditions'Access,
          AUnit.Format ("029-D16a: No_Implicit_Values keeps the arity for an attached value")));
      Add_Routine
        (T,
         (Test_No_Implicit_Values_Parse'Access,
          AUnit.Format ("029-D16a: a bare zero-implicit option takes no operand")));
      Add_Routine
        (T,
         (Test_Typed_Accessors_Bare_Hides_Default'Access,
          AUnit.Format ("D16h: typed accessors hide the default from a bare occurrence, every family")));
      Add_Routine
        (T,
         (Test_Implicit_Value_As_String'Access,
          AUnit.Format ("029: Get_Implicit_Value_As_String joins with the canonical delimiter")));
      Add_Routine
        (T,
         (Test_Join_Keeps_Empty_Values'Access,
          AUnit.Format ("029: an empty implicit or default value joins as nothing, last or not")));
      Add_Routine
        (T,
         (Test_Display_Reads_Each_Default_Once'Access,
          AUnit.Format ("020: the default display reads each declared default value once")));
      Add_Routine
        (T,
         (Test_Implicit_And_Display_Non_ASCII'Access,
          AUnit.Format ("029: the implicit text and the display default keep non-ASCII octets")));
      Add_Routine
        (T,
         (Test_Several_Values_Need_Delimiter'Access,
          AUnit.Format ("029: several implicit values need a declared delimiter (Pre of Set_Optional_Value)")));
      Add_Routine
        (T,
         (Test_Clearing_Delimiter_Needs_At_Most_One_Value'Access,
          AUnit.Format ("029: clearing the delimiter needs at most one implicit value (Pre of Set_Delimiters)")));
      Add_Routine
        (T,
         (Test_Implicit_Join_Multibyte_Delimiter'Access,
          AUnit.Format ("029: implicit values joined by a multi-byte delimiter (octets, U+00B7)")));
      Add_Routine
        (T,
         (Test_Captures_Following_Words_False'Access,
          AUnit.Format ("029: an optional-value option never captures following words")));
      Add_Routine
        (T,
         (Test_Consistent_Value_Surface'Access,
          AUnit.Format ("029: Has_Consistent_Value_Surface for optional values")));
      Add_Routine
        (T,
         (Test_Add_Option_Rejects_Inconsistent_Surface'Access,
          AUnit.Format ("029: Add_Option rejects an inconsistent value surface")));
      Add_Routine
        (T, (Test_AC10_Declaration_Preconditions'Access, AUnit.Format ("029-AC10: declaration preconditions")));
      Add_Routine
        (T,
         (Test_Spelling_Shape_Declarations'Access,
          AUnit.Format ("029 / 028: one spelling, two token shapes: same command vs related levels")));
      Add_Routine
        (T,
         (Test_Spelling_Shape_Nearest_Declaration_Decides'Access,
          AUnit.Format ("029 / 027: the nearest declaration decides the token shape")));
      --  Unit: parse tree and parser
      Add_Routine
        (T, (Test_Make_Option_No_Value_Fields'Access, AUnit.Format ("AST: Make_Option_No_Value bare occurrence")));
      Add_Routine
        (T,
         (Test_Def_Option_Optional_Value'Access,
          AUnit.Format ("Parser: Def_* Optional_Value, Options_Equal compares it")));
      Add_Routine
        (T,
         (Test_Parser_Bare_Long_Does_Not_Consume'Access,
          AUnit.Format ("Parser: bare --color does not consume the next word")));
      Add_Routine
        (T,
         (Test_Parser_Attached_Forms'Access, AUnit.Format ("Parser: --color=never, -cnever, -c=never, --color=, -c=")));
      Add_Routine
        (T,
         (Test_Parser_Absent_Empty_Bare_Distinct'Access,
          AUnit.Format ("Parser: absent, --color= and bare --color differ by Has_Value")));
      Add_Routine (T, (Test_Parser_Short_Cluster'Access, AUnit.Format ("Parser: -vc bare, -cv attached")));
      Add_Routine
        (T,
         (Test_Parser_Same_Element_Rule'Access,
          AUnit.Format ("Parser: a separate Option_Value word is not attached (same-element rule)")));
      --  Run: acceptance criteria
      Add_Routine
        (T, (Test_AC1_Bare_Occurrence_Binds_Implicit'Access, AUnit.Format ("029-AC1: --color / -c bind Always")));
      Add_Routine
        (T, (Test_AC2_Attached_Value'Access, AUnit.Format ("029-AC2: --color=never / -cnever / -c=never bind Never")));
      Add_Routine (T, (Test_AC3_Absent_Option_Default'Access, AUnit.Format ("029-AC3: absent option: default Auto")));
      Add_Routine
        (T, (Test_AC4_No_Greedy_Capture'Access, AUnit.Format ("029-AC4: --color never does not capture 'never'")));
      Add_Routine (T, (Test_AC5_Short_Clusters'Access, AUnit.Format ("029-AC5: -vc bare, -cv conversion error")));
      Add_Routine
        (T, (Test_AC6_Empty_Attached_Value'Access, AUnit.Format ("029-AC6: --color= / -c= conversion error")));
      Add_Routine
        (T,
         (Test_AC7_Occurrence_Policies'Access,
          AUnit.Format ("029-AC7: Single / Repeatable / Last_Wins with a bare occurrence")));
      Add_Routine
        (T,
         (Test_AC8_Environment_Is_Always_A_Value'Access,
          AUnit.Format ("029-AC8 / 002-H AC7: environment value, never the implicit value")));
      Add_Routine (T, (Test_AC9_Implicit_Value_List'Access, AUnit.Format ("029-AC9: --tags implicit values a, b")));
      Add_Routine
        (T,
         (Test_AC11_Bare_Occurrence_Satisfies_Required'Access,
          AUnit.Format ("029-AC11: a bare occurrence satisfies Required")));
      Add_Routine
        (T, (Test_AC12_Operand_After_Double_Dash'Access, AUnit.Format ("029-AC12: -- --color is an operand")));
      Add_Routine
        (T,
         (Test_Default_Independent_Of_Implicit'Access,
          AUnit.Format ("029: default and implicit values are independent")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Optional_Value_Test));
      return Result;
   end Suite;

end Aclida_Optional_Value_Tests;
