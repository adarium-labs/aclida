-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida_Parse_Support is

   package AST renames Aclida.CLI.Parsing.AST;
   package Tok renames Aclida.CLI.Parsing.Tokens;

   function To_UTF (Item : String_Type) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (Item));
   end To_UTF;

   function To_Text (Item : Aclida.UTF_8.UTF_8_String) return String_Type is
   begin
      return To_String_Type (Item);
   end To_Text;

   function Flag_Present (Tree : AST.Parse_Tree; Name : String_Type) return Boolean is
   begin
      return AST.Has_Flag (Tree, To_UTF (Name));
   end Flag_Present;

   function Option_Present (Tree : AST.Parse_Tree; Name : String_Type) return Boolean is
   begin
      return AST.Has_Option (Tree, To_UTF (Name));
   end Option_Present;

   function Argument_Text (Tree : AST.Parse_Tree; Index : Positive) return String_Type is
   begin
      return To_Text (AST.Get_Argument (Tree, Index));
   end Argument_Text;

   function Name_Text (Opt : AST.Parsed_Option) return String_Type is
   begin
      return To_Text (AST.Get_Name (Opt));
   end Name_Text;

   function Value_Text (Opt : AST.Parsed_Option) return String_Type is
   begin
      return To_Text (AST.Get_Value (Opt));
   end Value_Text;

   function Name_Text (Flag : AST.Parsed_Flag) return String_Type is
   begin
      return To_Text (AST.Get_Name (Flag));
   end Name_Text;

   function Value_Text (Arg : AST.Parsed_Argument) return String_Type is
   begin
      return To_Text (AST.Get_Value (Arg));
   end Value_Text;

   function Name_Text (Param : AST.Unknown_Parameter) return String_Type is
   begin
      return To_Text (AST.Get_Name (Param));
   end Name_Text;

   function Value_Text (Param : AST.Unknown_Parameter) return String_Type is
   begin
      return To_Text (AST.Get_Value (Param));
   end Value_Text;

   function Value_Text (Tk : Tok.Token) return String_Type is
   begin
      return To_Text (Tok.Get_Value (Tk));
   end Value_Text;

   function Make_Opt
     (Name            : String_Type;
      Value           : String_Type;
      Is_Long         : Boolean := True;
      Is_Continuation : Boolean := False;
      Position        : Natural := 0;
      Name_Loc        : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc;
      Value_Loc       : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc;
      Tag             : Natural := 0) return AST.Parsed_Option is
   begin
      return
        AST.Make_Option
          (Name            => To_UTF (Name),
           Value           => To_UTF (Value),
           Is_Long         => Is_Long,
           Is_Continuation => Is_Continuation,
           Position        => Position,
           Name_Loc        => Name_Loc,
           Value_Loc       => Value_Loc,
           Tag             => Tag);
   end Make_Opt;

   function Make_Opt_No_Value
     (Name     : String_Type;
      Is_Long  : Boolean := True;
      Position : Natural := 0;
      Name_Loc : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc;
      Tag      : Natural := 0) return AST.Parsed_Option is
   begin
      return
        AST.Make_Option_No_Value
          (Name => To_UTF (Name), Is_Long => Is_Long, Position => Position, Name_Loc => Name_Loc, Tag => Tag);
   end Make_Opt_No_Value;

   function Make_Flag_T
     (Name     : String_Type;
      Is_Long  : Boolean := True;
      Present  : Boolean := True;
      Position : Natural := 0;
      Loc      : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc) return AST.Parsed_Flag is
   begin
      return
        AST.Make_Flag (Name => To_UTF (Name), Is_Long => Is_Long, Present => Present, Position => Position, Loc => Loc);
   end Make_Flag_T;

   function Make_Arg
     (Position : Positive; Value : String_Type; Loc : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc)
      return AST.Parsed_Argument is
   begin
      return AST.Make_Argument (Position, To_UTF (Value), Loc);
   end Make_Arg;

   function Make_Unknown_T
     (Name          : String_Type;
      Value         : String_Type;
      Is_Long       : Boolean;
      Position      : Natural;
      Loc           : Aclida.CLI.Parsing.Source_Loc := Aclida.CLI.Parsing.No_Loc;
      Is_Positional : Boolean := False) return AST.Unknown_Parameter is
   begin
      return
        AST.Make_Unknown
          (Name          => To_UTF (Name),
           Value         => To_UTF (Value),
           Is_Long       => Is_Long,
           Position      => Position,
           Loc           => Loc,
           Is_Positional => Is_Positional);
   end Make_Unknown_T;

   function Tok_Argument (Value : String_Type) return Tok.Token is
   begin
      return Tok.Make_Argument (To_UTF (Value));
   end Tok_Argument;

   function Tok_Long_Option (Name : String_Type) return Tok.Token is
   begin
      return Tok.Make_Long_Option (To_UTF (Name));
   end Tok_Long_Option;

   function Def_Option
     (Short          : Aclida.CLI.Short_Names.Optional_Short_Name;
      Long           : String_Type;
      Requires_Value : Boolean := True;
      Description    : String_Type := Empty_String;
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : String_Type := Empty_String) return Aclida.CLI.Parsing.Parser.Option_Def is
   begin
      return
        Aclida.CLI.Parsing.Parser.Def_Option
          (Short,
           To_UTF (Long),
           Requires_Value,
           To_UTF (Description),
           Is_Variadic,
           Max_Values,
           Optional_Value,
           To_UTF (Delimiters));
   end Def_Option;

   function Def_Long_Option
     (Long           : String_Type;
      Requires_Value : Boolean := True;
      Description    : String_Type := Empty_String;
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : String_Type := Empty_String) return Aclida.CLI.Parsing.Parser.Option_Def is
   begin
      return
        Aclida.CLI.Parsing.Parser.Def_Long_Option
          (To_UTF (Long),
           Requires_Value,
           To_UTF (Description),
           Is_Variadic,
           Max_Values,
           Optional_Value,
           To_UTF (Delimiters));
   end Def_Long_Option;

   function Def_Short_Option
     (Short          : Aclida.CLI.Short_Names.Optional_Short_Name;
      Requires_Value : Boolean := True;
      Description    : String_Type := Empty_String;
      Is_Variadic    : Boolean := False;
      Max_Values     : Positive := Positive'Last;
      Optional_Value : Boolean := False;
      Delimiters     : String_Type := Empty_String) return Aclida.CLI.Parsing.Parser.Option_Def is
   begin
      return
        Aclida.CLI.Parsing.Parser.Def_Short_Option
          (Short, Requires_Value, To_UTF (Description), Is_Variadic, Max_Values, Optional_Value, To_UTF (Delimiters));
   end Def_Short_Option;

   function Def_Flag
     (Short : Aclida.CLI.Short_Names.Optional_Short_Name; Long : String_Type; Description : String_Type := Empty_String)
      return Aclida.CLI.Parsing.Parser.Option_Def is
   begin
      return Aclida.CLI.Parsing.Parser.Def_Flag (Short, To_UTF (Long), To_UTF (Description));
   end Def_Flag;

end Aclida_Parse_Support;
