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
--  The AST and token texts are UTF-8 now, held in private carriers. These
--  wrappers take the test inputs as raw octets (String, so that an ill-formed
--  literal reaches the substitution) and return UTF-8_String, with the same
--  parameter names as the Aclida.CLI.Parsing.AST and Tokens operations they
--  wrap.

with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Parsing.Tokens;
with Aclida.CLI.Short_Names;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;

package Aclida_Parse_Support is

   --  The well-formed UTF-8 text of a raw octet test value: total for every
   --  input of length at most MAX_INPUT_LENGTH (the Pre); the test literals are
   --  far below it.
   function To_UTF (Item : String) return Aclida.UTF_8.UTF_8_String
   with Pre => Item'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH;

   ---------------------------------------------------------------------------
   --  Parse tree queries
   ---------------------------------------------------------------------------

   function Flag_Present (Tree : Aclida.CLI.Parsing.AST.Parse_Tree; Name : String) return Boolean;

   function Option_Present (Tree : Aclida.CLI.Parsing.AST.Parse_Tree; Name : String) return Boolean;

   function Argument_Text (Tree : Aclida.CLI.Parsing.AST.Parse_Tree; Index : Positive) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Node texts
   ---------------------------------------------------------------------------

   function Name_Text (Opt : Aclida.CLI.Parsing.AST.Parsed_Option) return Aclida.UTF_8.UTF_8_String;
   function Value_Text (Opt : Aclida.CLI.Parsing.AST.Parsed_Option) return Aclida.UTF_8.UTF_8_String;
   function Name_Text (Flag : Aclida.CLI.Parsing.AST.Parsed_Flag) return Aclida.UTF_8.UTF_8_String;
   function Value_Text (Arg : Aclida.CLI.Parsing.AST.Parsed_Argument) return Aclida.UTF_8.UTF_8_String;
   function Name_Text (Param : Aclida.CLI.Parsing.AST.Unknown_Parameter) return Aclida.UTF_8.UTF_8_String;
   function Value_Text (Param : Aclida.CLI.Parsing.AST.Unknown_Parameter) return Aclida.UTF_8.UTF_8_String;
   function Value_Text (Tk : Aclida.CLI.Parsing.Tokens.Token) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Node constructors (raw octet profiles of the AST constructors)
   ---------------------------------------------------------------------------

   function Make_Opt
     (Name            : String;
      Value           : String;
      Is_Long         : Boolean := True;
      Is_Continuation : Boolean := False;
      Position        : Natural := 0;
      Name_Loc        : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc;
      Value_Loc       : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc;
      Tag             : Natural := 0) return Aclida.CLI.Parsing.AST.Parsed_Option;

   function Make_Opt_No_Value
     (Name     : String;
      Is_Long  : Boolean := True;
      Position : Natural := 0;
      Name_Loc : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc;
      Tag      : Natural := 0) return Aclida.CLI.Parsing.AST.Parsed_Option;

   function Make_Flag_T
     (Name     : String;
      Is_Long  : Boolean := True;
      Present  : Boolean := True;
      Position : Natural := 0;
      Loc      : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc) return Aclida.CLI.Parsing.AST.Parsed_Flag;

   function Make_Arg
     (Position : Positive; Value : String; Loc : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc)
      return Aclida.CLI.Parsing.AST.Parsed_Argument;

   function Make_Unknown_T
     (Name          : String;
      Value         : String;
      Is_Long       : Boolean;
      Position      : Natural;
      Loc           : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc;
      Is_Positional : Boolean := False) return Aclida.CLI.Parsing.AST.Unknown_Parameter;

   ---------------------------------------------------------------------------
   --  Token constructors (raw octet profiles of the token constructors)
   ---------------------------------------------------------------------------

   function Tok_Argument (Value : String) return Aclida.CLI.Parsing.Tokens.Token;

   function Tok_Long_Option (Name : String) return Aclida.CLI.Parsing.Tokens.Token;

   ---------------------------------------------------------------------------
   --  Option definitions (raw octet profiles of the Parser.Def_* functions;
   --  the texts are converted with To_UTF)
   ---------------------------------------------------------------------------

   function Def_Option
     (Short          : Aclida.CLI.Short_Names.Optional_Short_Name;
      Long           : String;
      Requires_Value : Boolean := True;
      Description    : String := "";
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : String := "") return Aclida.CLI.Parsing.Parser.Option_Def;

   function Def_Long_Option
     (Long           : String;
      Requires_Value : Boolean := True;
      Description    : String := "";
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : String := "") return Aclida.CLI.Parsing.Parser.Option_Def;

   function Def_Short_Option
     (Short          : Aclida.CLI.Short_Names.Optional_Short_Name;
      Requires_Value : Boolean := True;
      Description    : String := "";
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : String := "") return Aclida.CLI.Parsing.Parser.Option_Def;

   function Def_Flag
     (Short : Aclida.CLI.Short_Names.Optional_Short_Name; Long : String; Description : String := "")
      return Aclida.CLI.Parsing.Parser.Option_Def;

end Aclida_Parse_Support;
