-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test-side seam over the parsing API of the UTF-8 migration (ADR-0045,
--  O-U5c-5).
--
--  @description
--  The AST and token texts are UTF-8 now, held in private carriers; the
--  tests state their expectations with String_Type literals. These wrappers
--  keep the test profiles: String_Type in, String_Type out, with the same
--  parameter names as the Aclida.CLI.Parsing.AST and Tokens operations they
--  wrap. The conversions are to and from octets of ASCII test literals.

with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Parsing.Tokens;
with Aclida.CLI.Short_Names;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;
with String_Types; use String_Types;

package Aclida_Parse_Support is

   --  The well-formed UTF-8 text of a String_Type test value: total for every
   --  input of length at most MAX_INPUT_LENGTH (the Pre); the test literals are
   --  far below it.
   function To_UTF (Item : String_Type) return Aclida.UTF_8.UTF_8_String
   with Pre => Length (Item) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH;

   --  The String_Type text of a UTF-8 value
   function To_Text (Item : Aclida.UTF_8.UTF_8_String) return String_Type;

   ---------------------------------------------------------------------------
   --  Parse tree queries
   ---------------------------------------------------------------------------

   function Flag_Present (Tree : Aclida.CLI.Parsing.AST.Parse_Tree; Name : String_Type) return Boolean;

   function Option_Present (Tree : Aclida.CLI.Parsing.AST.Parse_Tree; Name : String_Type) return Boolean;

   function Argument_Text (Tree : Aclida.CLI.Parsing.AST.Parse_Tree; Index : Positive) return String_Type;

   ---------------------------------------------------------------------------
   --  Node texts
   ---------------------------------------------------------------------------

   function Name_Text (Opt : Aclida.CLI.Parsing.AST.Parsed_Option) return String_Type;
   function Value_Text (Opt : Aclida.CLI.Parsing.AST.Parsed_Option) return String_Type;
   function Name_Text (Flag : Aclida.CLI.Parsing.AST.Parsed_Flag) return String_Type;
   function Value_Text (Arg : Aclida.CLI.Parsing.AST.Parsed_Argument) return String_Type;
   function Name_Text (Param : Aclida.CLI.Parsing.AST.Unknown_Parameter) return String_Type;
   function Value_Text (Param : Aclida.CLI.Parsing.AST.Unknown_Parameter) return String_Type;
   function Value_Text (Tk : Aclida.CLI.Parsing.Tokens.Token) return String_Type;

   ---------------------------------------------------------------------------
   --  Node constructors (String_Type profiles of the AST constructors)
   ---------------------------------------------------------------------------

   function Make_Opt
     (Name            : String_Type;
      Value           : String_Type;
      Is_Long         : Boolean := True;
      Is_Continuation : Boolean := False;
      Position        : Natural := 0;
      Name_Loc        : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc;
      Value_Loc       : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc;
      Tag             : Natural := 0) return Aclida.CLI.Parsing.AST.Parsed_Option;

   function Make_Opt_No_Value
     (Name     : String_Type;
      Is_Long  : Boolean := True;
      Position : Natural := 0;
      Name_Loc : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc;
      Tag      : Natural := 0) return Aclida.CLI.Parsing.AST.Parsed_Option;

   function Make_Flag_T
     (Name     : String_Type;
      Is_Long  : Boolean := True;
      Present  : Boolean := True;
      Position : Natural := 0;
      Loc      : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc) return Aclida.CLI.Parsing.AST.Parsed_Flag;

   function Make_Arg
     (Position : Positive; Value : String_Type; Loc : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc)
      return Aclida.CLI.Parsing.AST.Parsed_Argument;

   function Make_Unknown_T
     (Name          : String_Type;
      Value         : String_Type;
      Is_Long       : Boolean;
      Position      : Natural;
      Loc           : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc;
      Is_Positional : Boolean := False) return Aclida.CLI.Parsing.AST.Unknown_Parameter;

   ---------------------------------------------------------------------------
   --  Token constructors (String_Type profiles of the token constructors)
   ---------------------------------------------------------------------------

   function Tok_Argument (Value : String_Type) return Aclida.CLI.Parsing.Tokens.Token;

   function Tok_Long_Option (Name : String_Type) return Aclida.CLI.Parsing.Tokens.Token;

   ---------------------------------------------------------------------------
   --  Option definitions (String_Type profiles of the Parser.Def_* functions;
   --  the texts are converted with To_UTF)
   ---------------------------------------------------------------------------

   function Def_Option
     (Short          : Aclida.CLI.Short_Names.Optional_Short_Name;
      Long           : String_Type;
      Requires_Value : Boolean := True;
      Description    : String_Type := Empty_String;
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : String_Type := Empty_String) return Aclida.CLI.Parsing.Parser.Option_Def;

   function Def_Long_Option
     (Long           : String_Type;
      Requires_Value : Boolean := True;
      Description    : String_Type := Empty_String;
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : String_Type := Empty_String) return Aclida.CLI.Parsing.Parser.Option_Def;

   function Def_Short_Option
     (Short          : Aclida.CLI.Short_Names.Optional_Short_Name;
      Requires_Value : Boolean := True;
      Description    : String_Type := Empty_String;
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : String_Type := Empty_String) return Aclida.CLI.Parsing.Parser.Option_Def;

   function Def_Flag
     (Short : Aclida.CLI.Short_Names.Optional_Short_Name; Long : String_Type; Description : String_Type := Empty_String)
      return Aclida.CLI.Parsing.Parser.Option_Def;

end Aclida_Parse_Support;
