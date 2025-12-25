-------------------------------------------------------------------------------
--  Aclida.CLI.Errors - Comprehensive CLI Error Message System Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;
with Ada.Characters.Latin_1;
with Aclida.Errors;

package body Aclida.CLI.Errors is

   use Ada.Strings.Fixed;

   --  ANSI escape codes for colored output
   package ANSI is
      Reset     : constant String := Ada.Characters.Latin_1.ESC & "[0m";
      Bold      : constant String := Ada.Characters.Latin_1.ESC & "[1m";
      Yellow    : constant String := Ada.Characters.Latin_1.ESC & "[33m";
      Cyan      : constant String := Ada.Characters.Latin_1.ESC & "[36m";
      Bold_Red  : constant String := Ada.Characters.Latin_1.ESC & "[1;31m";
   end ANSI;

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Convert Natural to String without leading space
   function Natural_Image (N : Natural) return String is
      Img : constant String := Natural'Image (N);
   begin
      if Img'Length > 0 and then Img (Img'First) = ' ' then
         return Img (Img'First + 1 .. Img'Last);
      else
         return Img;
      end if;
   end Natural_Image;

   ---------------------------------------------------------------------------
   --  Error Construction
   ---------------------------------------------------------------------------

   function Make_Error
     (Category : Error_Category;
      Message  : String) return CLI_Error
   is
   begin
      return
        (Category         => Category,
         Message          => To_Unbounded_String (Message),
         Command_Path     => Null_Unbounded_String,
         Argument_Name    => Null_Unbounded_String,
         Provided_Value   => Null_Unbounded_String,
         Expected         => Null_Unbounded_String,
         Got              => Null_Unbounded_String,
         Suggestions      => [others => Sug.No_Suggestion],
         Suggestion_Count => 0,
         Custom_Message   => Null_Unbounded_String,
         Has_Custom       => False,
         Show_Help_Hint   => True);
   end Make_Error;

   function Make_Error
     (Category     : Error_Category;
      Message      : String;
      Command_Path : String;
      Arg_Name     : String := "") return CLI_Error
   is
      Result : CLI_Error := Make_Error (Category, Message);
   begin
      Result.Command_Path := To_Unbounded_String (Command_Path);
      Result.Argument_Name := To_Unbounded_String (Arg_Name);
      return Result;
   end Make_Error;

   ---------------------------------------------------------------------------
   --  Error Factory Functions
   ---------------------------------------------------------------------------

   function Unknown_Command_Error
     (Input          : String;
      Valid_Commands : Sug.String_Array) return CLI_Error
   is
      Suggestions : constant Sug.Suggestion_Array :=
        Sug.Suggest_Command (Input, Valid_Commands);
      Result : CLI_Error := Make_Error
        (Unknown_Command, "'" & Input & "' is not a recognized command");
   begin
      Result.Provided_Value := To_Unbounded_String (Input);

      --  Copy suggestions
      Result.Suggestion_Count := Sug.Suggestion_Count (Suggestions);
      for I in 1 .. Result.Suggestion_Count loop
         if I <= Max_Error_Suggestions then
            Result.Suggestions (I) := Suggestions (I);
         end if;
      end loop;

      return Result;
   end Unknown_Command_Error;

   function Unknown_Option_Error
     (Input         : String;
      Valid_Options : Sug.String_Array) return CLI_Error
   is
      Suggestions : constant Sug.Suggestion_Array :=
        Sug.Suggest_Option (Input, Valid_Options);
      Result : CLI_Error := Make_Error
        (Unknown_Option, "'" & Input & "' is not a recognized option");
   begin
      Result.Provided_Value := To_Unbounded_String (Input);
      Result.Argument_Name := To_Unbounded_String (Input);

      --  Copy suggestions
      Result.Suggestion_Count := Sug.Suggestion_Count (Suggestions);
      for I in 1 .. Result.Suggestion_Count loop
         if I <= Max_Error_Suggestions then
            Result.Suggestions (I) := Suggestions (I);
         end if;
      end loop;

      return Result;
   end Unknown_Option_Error;

   function Missing_Required_Error
     (Argument_Name : String;
      Is_Option     : Boolean := False) return CLI_Error
   is
      Kind : constant String := (if Is_Option then "option" else "argument");
      Result : CLI_Error := Make_Error
        (Missing_Required,
         "Required " & Kind & " '" & Argument_Name & "' was not provided");
   begin
      Result.Argument_Name := To_Unbounded_String (Argument_Name);
      return Result;
   end Missing_Required_Error;

   function Arity_Error
     (Argument_Name : String;
      Expected      : String;
      Got           : Natural) return CLI_Error
   is
      Result : CLI_Error := Make_Error
        (Arity_Mismatch,
         "Argument '" & Argument_Name & "' expects " & Expected &
         " value(s), but got " & Natural_Image (Got));
   begin
      Result.Argument_Name := To_Unbounded_String (Argument_Name);
      Result.Expected := To_Unbounded_String (Expected);
      Result.Got := To_Unbounded_String (Natural_Image (Got));
      return Result;
   end Arity_Error;

   function Validation_Error_Create
     (Argument_Name : String;
      Value         : String;
      Message       : String) return CLI_Error
   is
      Result : CLI_Error := Make_Error
        (Validation_Error, Message);
   begin
      Result.Argument_Name := To_Unbounded_String (Argument_Name);
      Result.Provided_Value := To_Unbounded_String (Value);
      return Result;
   end Validation_Error_Create;

   function Invalid_Value_Error
     (Argument_Name : String;
      Value         : String;
      Expected_Type : String) return CLI_Error
   is
      Result : CLI_Error := Make_Error
        (Invalid_Value,
         "'" & Value & "' is not a valid " & Expected_Type);
   begin
      Result.Argument_Name := To_Unbounded_String (Argument_Name);
      Result.Provided_Value := To_Unbounded_String (Value);
      Result.Expected := To_Unbounded_String (Expected_Type);
      return Result;
   end Invalid_Value_Error;

   function Relationship_Error
     (Message       : String;
      Involved_Args : String := "") return CLI_Error
   is
      Result : CLI_Error := Make_Error (Relationship_Violation, Message);
   begin
      if Involved_Args'Length > 0 then
         Result.Argument_Name := To_Unbounded_String (Involved_Args);
      end if;
      return Result;
   end Relationship_Error;

   function Parsing_Error_Create
     (Message  : String;
      Position : Natural := 0) return CLI_Error
   is
      Full_Message : constant String :=
        (if Position > 0
         then Message & " (at position " & Natural_Image (Position) & ")"
         else Message);
   begin
      return Make_Error (Parsing_Error, Full_Message);
   end Parsing_Error_Create;

   ---------------------------------------------------------------------------
   --  Validation Integration
   ---------------------------------------------------------------------------

   function From_Validation_Result
     (Result        : Val.Validation_Result;
      Argument_Name : String;
      Value         : String := "") return CLI_Error
   is
      use Val.Single_Results;
   begin
      if Is_Success (Result) then
         return No_Error;
      else
         declare
            Err_Msg : constant String :=
              Aclida.Errors.Get_Message (Get_Error (Result));
         begin
            return Validation_Error_Create (Argument_Name, Value, Err_Msg);
         end;
      end if;
   end From_Validation_Result;

   function From_Aggregate_Result
     (Result        : Val.Aggregate_Result;
      Argument_Name : String;
      Value         : String := "") return CLI_Error_Array
   is
      Count : constant Natural := Val.Error_Count (Result);
   begin
      if Count = 0 then
         return CLI_Error_Array'(1 .. 0 => No_Error);
      end if;

      declare
         Errors : CLI_Error_Array (1 .. Count);
      begin
         for I in 1 .. Count loop
            declare
               Err : constant Aclida.Errors.String_Error :=
                 Val.Get_Error (Result, I);
               Msg : constant String := Aclida.Errors.Get_Message (Err);
            begin
               Errors (I) := Validation_Error_Create (Argument_Name, Value, Msg);
            end;
         end loop;
         return Errors;
      end;
   end From_Aggregate_Result;

   ---------------------------------------------------------------------------
   --  Custom Message Support
   ---------------------------------------------------------------------------

   function Set_Custom_Message
     (Error   : CLI_Error;
      Message : String) return CLI_Error
   is
      Result : CLI_Error := Error;
   begin
      Result.Custom_Message := To_Unbounded_String (Message);
      Result.Has_Custom := True;
      return Result;
   end Set_Custom_Message;

   function Make_Sub (Key, Value : String) return Substitution is
   begin
      return (Placeholder => To_Unbounded_String (Key),
              Value       => To_Unbounded_String (Value));
   end Make_Sub;

   function Format_With_Template
     (Template : String;
      Subs     : Substitution_Array) return String
   is
      Result : Unbounded_String := To_Unbounded_String (Template);
   begin
      for Sub of Subs loop
         declare
            Placeholder : constant String := To_String (Sub.Placeholder);
            Replacement : constant String := To_String (Sub.Value);
            Pos         : Natural;
         begin
            --  Replace all occurrences of placeholder
            loop
               Pos := Index (To_String (Result), Placeholder);
               exit when Pos = 0;

               Result := To_Unbounded_String
                 (To_String (Result) (1 .. Pos - 1) &
                  Replacement &
                  To_String (Result) (Pos + Placeholder'Length ..
                                      Length (Result)));
            end loop;
         end;
      end loop;

      return To_String (Result);
   end Format_With_Template;

   ---------------------------------------------------------------------------
   --  Error Formatting
   ---------------------------------------------------------------------------

   function Format_Suggestions
     (Suggestions : Suggestion_Storage;
      Count       : Natural) return String
   is
   begin
      if Count = 0 then
         return "";
      elsif Count = 1 then
         return "Did you mean '" &
                To_String (Suggestions (1).Name) & "'?";
      else
         declare
            Result : Unbounded_String :=
              To_Unbounded_String ("Did you mean one of: ");
         begin
            for I in 1 .. Count loop
               if I > Max_Display_Suggestions then
                  exit;
               end if;

               if I > 1 then
                  Append (Result, ", ");
               end if;
               Append (Result, "'");
               Append (Result, Suggestions (I).Name);
               Append (Result, "'");
            end loop;
            Append (Result, "?");
            return To_String (Result);
         end;
      end if;
   end Format_Suggestions;

   function Format_Error (Error : CLI_Error) return String is
      Result : Unbounded_String;
   begin
      --  Use custom message if set
      if Error.Has_Custom then
         return To_String (Error.Custom_Message);
      end if;

      --  Build error message: "Error: <message>"
      Append (Result, "Error: ");

      --  Add command path context if available
      if Length (Error.Command_Path) > 0 then
         Append (Result, "in command '");
         Append (Result, Error.Command_Path);
         Append (Result, "': ");
      end if;

      --  Add argument context for relevant categories
      if Length (Error.Argument_Name) > 0 and then
         Error.Category not in Unknown_Command | Unknown_Option
      then
         case Error.Category is
            when Missing_Required | Arity_Mismatch | Invalid_Value |
                 Validation_Error =>
               Append (Result, "argument '");
               Append (Result, Error.Argument_Name);
               Append (Result, "': ");
            when others =>
               null;
         end case;
      end if;

      --  Add main message
      Append (Result, Error.Message);

      --  Add suggestions if available
      if Error.Suggestion_Count > 0 then
         Append (Result, " ");
         Append (Result, Format_Suggestions
           (Error.Suggestions, Error.Suggestion_Count));
      end if;

      --  Add help hint if enabled
      if Error.Show_Help_Hint then
         Append (Result, " Use --help for more information.");
      end if;

      return To_String (Result);
   end Format_Error;

   function Format_Error_Color (Error : CLI_Error) return String is
      Result : Unbounded_String;
   begin
      --  Use custom message if set (no coloring for custom)
      if Error.Has_Custom then
         return To_String (Error.Custom_Message);
      end if;

      --  Build colored error message
      Append (Result, ANSI.Bold_Red);
      Append (Result, "Error: ");
      Append (Result, ANSI.Reset);

      --  Add command path context if available (cyan)
      if Length (Error.Command_Path) > 0 then
         Append (Result, "in command ");
         Append (Result, ANSI.Cyan);
         Append (Result, "'");
         Append (Result, Error.Command_Path);
         Append (Result, "'");
         Append (Result, ANSI.Reset);
         Append (Result, ": ");
      end if;

      --  Add argument context for relevant categories (yellow)
      if Length (Error.Argument_Name) > 0 and then
         Error.Category not in Unknown_Command | Unknown_Option
      then
         case Error.Category is
            when Missing_Required | Arity_Mismatch | Invalid_Value |
                 Validation_Error =>
               Append (Result, "argument ");
               Append (Result, ANSI.Yellow);
               Append (Result, "'");
               Append (Result, Error.Argument_Name);
               Append (Result, "'");
               Append (Result, ANSI.Reset);
               Append (Result, ": ");
            when others =>
               null;
         end case;
      end if;

      --  Add main message
      Append (Result, Error.Message);

      --  Add suggestions if available (bold)
      if Error.Suggestion_Count > 0 then
         Append (Result, " ");
         Append (Result, ANSI.Bold);
         Append (Result, Format_Suggestions
           (Error.Suggestions, Error.Suggestion_Count));
         Append (Result, ANSI.Reset);
      end if;

      --  Add help hint if enabled
      if Error.Show_Help_Hint then
         Append (Result, " Use ");
         Append (Result, ANSI.Cyan);
         Append (Result, "--help");
         Append (Result, ANSI.Reset);
         Append (Result, " for more information.");
      end if;

      return To_String (Result);
   end Format_Error_Color;

   ---------------------------------------------------------------------------
   --  Error Inspection
   ---------------------------------------------------------------------------

   function Has_Suggestions (Error : CLI_Error) return Boolean is
   begin
      return Error.Suggestion_Count > 0;
   end Has_Suggestions;

   function Get_Suggestion_Count (Error : CLI_Error) return Natural is
   begin
      return Error.Suggestion_Count;
   end Get_Suggestion_Count;

   function Has_Custom_Message (Error : CLI_Error) return Boolean is
   begin
      return Error.Has_Custom;
   end Has_Custom_Message;

   function Get_Category (Error : CLI_Error) return Error_Category is
   begin
      return Error.Category;
   end Get_Category;

   function Get_Message (Error : CLI_Error) return String is
   begin
      return To_String (Error.Message);
   end Get_Message;

   function Get_Command_Path (Error : CLI_Error) return String is
   begin
      return To_String (Error.Command_Path);
   end Get_Command_Path;

   function Get_Argument_Name (Error : CLI_Error) return String is
   begin
      return To_String (Error.Argument_Name);
   end Get_Argument_Name;

   ---------------------------------------------------------------------------
   --  Error Modification
   ---------------------------------------------------------------------------

   function With_Command_Path
     (Error : CLI_Error;
      Path  : String) return CLI_Error
   is
      Result : CLI_Error := Error;
   begin
      Result.Command_Path := To_Unbounded_String (Path);
      return Result;
   end With_Command_Path;

   function With_Argument_Name
     (Error : CLI_Error;
      Name  : String) return CLI_Error
   is
      Result : CLI_Error := Error;
   begin
      Result.Argument_Name := To_Unbounded_String (Name);
      return Result;
   end With_Argument_Name;

   function With_Help_Hint
     (Error : CLI_Error;
      Show  : Boolean) return CLI_Error
   is
      Result : CLI_Error := Error;
   begin
      Result.Show_Help_Hint := Show;
      return Result;
   end With_Help_Hint;

end Aclida.CLI.Errors;
