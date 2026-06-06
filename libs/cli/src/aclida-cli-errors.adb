-------------------------------------------------------------------------------
--  Aclida.CLI.Errors - Comprehensive CLI Error Message System Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-005)

with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Characters.Latin_1;
with Aclida.Errors;
with Aclida.Style;
with Termicap.Capabilities;

package body Aclida.CLI.Errors is

   package UB renames Ada.Strings.Unbounded;

   --  ANSI escape codes for colored output
   package ANSI is
      Reset  : constant String := Ada.Characters.Latin_1.ESC & "[0m";
      Bold   : constant String := Ada.Characters.Latin_1.ESC & "[1m";
      Yellow : constant String := Ada.Characters.Latin_1.ESC & "[33m";
      Cyan   : constant String := Ada.Characters.Latin_1.ESC & "[36m";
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

   function Make_Error (Category : Error_Category; Message : String_Type) return CLI_Error is
   begin
      return
        (Category         => Category,
         Message          => Message,
         Command_Path     => Empty_String,
         Argument_Name    => Empty_String,
         Provided_Value   => Empty_String,
         Expected         => Empty_String,
         Got              => Empty_String,
         Suggestions      => [others => Sug.No_Suggestion],
         Suggestion_Count => 0,
         Custom_Message   => Empty_String,
         Has_Custom       => False,
         Show_Help_Hint   => True);
   end Make_Error;

   function Make_Error
     (Category     : Error_Category;
      Message      : String_Type;
      Command_Path : String_Type;
      Arg_Name     : String_Type := Empty_String) return CLI_Error
   is
      Result : CLI_Error := Make_Error (Category, Message);
   begin
      Result.Command_Path := Command_Path;
      Result.Argument_Name := Arg_Name;
      return Result;
   end Make_Error;

   ---------------------------------------------------------------------------
   --  Error Factory Functions
   ---------------------------------------------------------------------------

   function Unknown_Command_Error (Input : String_Type; Valid_Commands : Sug.String_Array) return CLI_Error is
      Suggestions : constant Sug.Suggestion_Array := Sug.Suggest_Command (Input, Valid_Commands);
      Result      : CLI_Error :=
        Make_Error (Unknown_Command, To_String_Type ("'") & Input & To_String_Type ("' is not a recognized command"));
   begin
      Result.Provided_Value := Input;

      --  Copy suggestions
      Result.Suggestion_Count := Sug.Suggestion_Count (Suggestions);
      for I in 1 .. Result.Suggestion_Count loop
         if I <= Max_Error_Suggestions then
            Result.Suggestions (I) := Suggestions (I);
         end if;
      end loop;

      return Result;
   end Unknown_Command_Error;

   function Unknown_Option_Error (Input : String_Type; Valid_Options : Sug.String_Array) return CLI_Error is
      Suggestions : constant Sug.Suggestion_Array := Sug.Suggest_Option (Input, Valid_Options);
      Result      : CLI_Error :=
        Make_Error (Unknown_Option, To_String_Type ("'") & Input & To_String_Type ("' is not a recognized option"));
   begin
      Result.Provided_Value := Input;
      Result.Argument_Name := Input;

      --  Copy suggestions
      Result.Suggestion_Count := Sug.Suggestion_Count (Suggestions);
      for I in 1 .. Result.Suggestion_Count loop
         if I <= Max_Error_Suggestions then
            Result.Suggestions (I) := Suggestions (I);
         end if;
      end loop;

      return Result;
   end Unknown_Option_Error;

   function Missing_Required_Error (Argument_Name : String_Type; Is_Option : Boolean := False) return CLI_Error is
      Kind   : constant String := (if Is_Option then "option" else "argument");
      Result : CLI_Error :=
        Make_Error
          (Missing_Required,
           To_String_Type ("Required " & Kind & " '") & Argument_Name & To_String_Type ("' was not provided"));
   begin
      Result.Argument_Name := Argument_Name;
      return Result;
   end Missing_Required_Error;

   function Arity_Error (Argument_Name : String_Type; Expected : String_Type; Got : Natural) return CLI_Error is
      Result : CLI_Error :=
        Make_Error
          (Arity_Mismatch,
           To_String_Type ("Argument '")
           & Argument_Name
           & To_String_Type ("' expects ")
           & Expected
           & To_String_Type (" value(s), but got " & Natural_Image (Got)));
   begin
      Result.Argument_Name := Argument_Name;
      Result.Expected := Expected;
      Result.Got := To_String_Type (Natural_Image (Got));
      return Result;
   end Arity_Error;

   function Validation_Error_Create
     (Argument_Name : String_Type; Value : String_Type; Message : String_Type) return CLI_Error
   is
      Result : CLI_Error := Make_Error (Validation_Error, Message);
   begin
      Result.Argument_Name := Argument_Name;
      Result.Provided_Value := Value;
      return Result;
   end Validation_Error_Create;

   function Invalid_Value_Error
     (Argument_Name : String_Type; Value : String_Type; Expected_Type : String_Type) return CLI_Error
   is
      Result : CLI_Error :=
        Make_Error (Invalid_Value, To_String_Type ("'") & Value & To_String_Type ("' is not a valid ") & Expected_Type);
   begin
      Result.Argument_Name := Argument_Name;
      Result.Provided_Value := Value;
      Result.Expected := Expected_Type;
      return Result;
   end Invalid_Value_Error;

   function Relationship_Error (Message : String_Type; Involved_Args : String_Type := Empty_String) return CLI_Error is
      Result : CLI_Error := Make_Error (Relationship_Violation, Message);
   begin
      if not Is_Empty (Involved_Args) then
         Result.Argument_Name := Involved_Args;
      end if;
      return Result;
   end Relationship_Error;

   function Parsing_Error_Create (Message : String_Type; Position : Natural := 0) return CLI_Error is
      Full_Message : constant String_Type :=
        (if Position > 0
         then Message & To_String_Type (" (at position " & Natural_Image (Position) & ")")
         else Message);
   begin
      return Make_Error (Parsing_Error, Full_Message);
   end Parsing_Error_Create;

   ---------------------------------------------------------------------------
   --  Validation Integration
   ---------------------------------------------------------------------------

   function From_Validation_Result
     (Result : Val.Validation_Result; Argument_Name : String_Type; Value : String_Type := Empty_String) return CLI_Error
   is
      use Val.Single_Results;
   begin
      if Is_Success (Result) then
         return No_Error;
      else
         declare
            Err_Msg : constant String := Aclida.Errors.Get_Message (Get_Error (Result));
         begin
            return Validation_Error_Create (Argument_Name, Value, To_String_Type (Err_Msg));
         end;
      end if;
   end From_Validation_Result;

   function From_Aggregate_Result
     (Result : Val.Aggregate_Result; Argument_Name : String_Type; Value : String_Type := Empty_String)
      return CLI_Error_Array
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
               Err : constant Aclida.Errors.String_Error := Val.Get_Error (Result, I);
               Msg : constant String := Aclida.Errors.Get_Message (Err);
            begin
               Errors (I) := Validation_Error_Create (Argument_Name, Value, To_String_Type (Msg));
            end;
         end loop;
         return Errors;
      end;
   end From_Aggregate_Result;

   ---------------------------------------------------------------------------
   --  Custom Message Support
   ---------------------------------------------------------------------------

   function Set_Custom_Message (Error : CLI_Error; Message : String_Type) return CLI_Error is
      Result : CLI_Error := Error;
   begin
      Result.Custom_Message := Message;
      Result.Has_Custom := True;
      return Result;
   end Set_Custom_Message;

   function Make_Sub (Key, Value : String_Type) return Substitution is
   begin
      return (Placeholder => Key, Value => Value);
   end Make_Sub;

   function Format_With_Template (Template : String_Type; Subs : Substitution_Array) return String is
      Result : UB.Unbounded_String := UB.To_Unbounded_String (To_Latin_1 (Template));
   begin
      for Sub of Subs loop
         declare
            Placeholder : constant String := To_Latin_1 (Sub.Placeholder);
            Replacement : constant String := To_Latin_1 (Sub.Value);
            Pos         : Natural;
         begin
            --  Replace all occurrences of placeholder
            loop
               Pos := Ada.Strings.Fixed.Index (UB.To_String (Result), Placeholder);
               exit when Pos = 0;

               Result :=
                 UB.To_Unbounded_String
                   (UB.To_String (Result) (1 .. Pos - 1)
                    & Replacement
                    & UB.To_String (Result) (Pos + Placeholder'Length .. UB.Length (Result)));
            end loop;
         end;
      end loop;

      return UB.To_String (Result);
   end Format_With_Template;

   ---------------------------------------------------------------------------
   --  Error Formatting
   ---------------------------------------------------------------------------

   function Format_Suggestions (Suggestions : Suggestion_Storage; Count : Natural) return String is
      Caps : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      if Count = 0 then
         return "";
      elsif Count = 1 then
         return
           "Did you mean '"
           & To_Latin_1 (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Suggestion_Valid, Suggestions (1).Name, Caps))
           & "'?";
      else
         declare
            Result : UB.Unbounded_String := UB.To_Unbounded_String ("Did you mean one of: ");
         begin
            for I in 1 .. Count loop
               if I > Max_Display_Suggestions then
                  exit;
               end if;

               if I > 1 then
                  UB.Append (Result, ", ");
               end if;
               UB.Append (Result, "'");
               UB.Append
                 (Result,
                  To_Latin_1
                    (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Suggestion_Valid, Suggestions (I).Name, Caps)));
               UB.Append (Result, "'");
            end loop;
            UB.Append (Result, "?");
            return UB.To_String (Result);
         end;
      end if;
   end Format_Suggestions;

   function Format_Error (Error : CLI_Error) return String is
      Result : UB.Unbounded_String;
   begin
      --  Use custom message if set
      if Error.Has_Custom then
         return To_Latin_1 (Error.Custom_Message);
      end if;

      --  Build error message: "Error: <message>"
      UB.Append (Result, "Error: ");

      --  Add command path context if available
      if not Is_Empty (Error.Command_Path) then
         UB.Append (Result, "in command '");
         UB.Append (Result, To_Latin_1 (Error.Command_Path));
         UB.Append (Result, "': ");
      end if;

      --  Add argument context for relevant categories
      if not Is_Empty (Error.Argument_Name) and then Error.Category not in Unknown_Command | Unknown_Option then
         case Error.Category is
            when Missing_Required | Arity_Mismatch | Invalid_Value | Validation_Error =>
               UB.Append (Result, "argument '");
               UB.Append (Result, To_Latin_1 (Error.Argument_Name));
               UB.Append (Result, "': ");

            when others                                                               =>
               null;
         end case;
      end if;

      --  Add main message
      UB.Append (Result, To_Latin_1 (Error.Message));

      --  Add suggestions if available
      if Error.Suggestion_Count > 0 then
         UB.Append (Result, " ");
         UB.Append (Result, Format_Suggestions (Error.Suggestions, Error.Suggestion_Count));
      end if;

      --  Add help hint if enabled
      if Error.Show_Help_Hint then
         UB.Append (Result, " Use --help for more information.");
      end if;

      return UB.To_String (Result);
   end Format_Error;

   function Format_Error_Color (Error : CLI_Error) return String is
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Result : UB.Unbounded_String;
   begin
      --  Use custom message if set (no coloring for custom)
      if Error.Has_Custom then
         return To_Latin_1 (Error.Custom_Message);
      end if;

      --  Build colored error message
      UB.Append
        (Result,
         To_Latin_1
           (Aclida.Style.Render (Aclida.Defaults.Help_Styles.Error_Message, To_String_Type ("Error: "), Caps)));

      --  Add command path context if available (cyan)
      if not Is_Empty (Error.Command_Path) then
         UB.Append (Result, "in command ");
         UB.Append (Result, ANSI.Cyan);
         UB.Append (Result, "'");
         UB.Append (Result, To_Latin_1 (Error.Command_Path));
         UB.Append (Result, "'");
         UB.Append (Result, ANSI.Reset);
         UB.Append (Result, ": ");
      end if;

      --  Add argument context for relevant categories (yellow)
      if not Is_Empty (Error.Argument_Name) and then Error.Category not in Unknown_Command | Unknown_Option then
         case Error.Category is
            when Missing_Required | Arity_Mismatch | Invalid_Value | Validation_Error =>
               UB.Append (Result, "argument ");
               UB.Append (Result, ANSI.Yellow);
               UB.Append (Result, "'");
               UB.Append (Result, To_Latin_1 (Error.Argument_Name));
               UB.Append (Result, "'");
               UB.Append (Result, ANSI.Reset);
               UB.Append (Result, ": ");

            when others                                                               =>
               null;
         end case;
      end if;

      --  Add main message
      UB.Append (Result, To_Latin_1 (Error.Message));

      --  Add suggestions if available (bold)
      if Error.Suggestion_Count > 0 then
         UB.Append (Result, " ");
         UB.Append (Result, ANSI.Bold);
         UB.Append (Result, Format_Suggestions (Error.Suggestions, Error.Suggestion_Count));
         UB.Append (Result, ANSI.Reset);
      end if;

      --  Add help hint if enabled
      if Error.Show_Help_Hint then
         UB.Append
           (Result,
            To_Latin_1
              (Aclida.Style.Render
                 (Aclida.Defaults.Help_Styles.Error_Hint, To_String_Type (" Use --help for more information."), Caps)));
      end if;

      return UB.To_String (Result);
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
      return To_Latin_1 (Error.Message);
   end Get_Message;

   function Get_Command_Path (Error : CLI_Error) return String is
   begin
      return To_Latin_1 (Error.Command_Path);
   end Get_Command_Path;

   function Get_Argument_Name (Error : CLI_Error) return String is
   begin
      return To_Latin_1 (Error.Argument_Name);
   end Get_Argument_Name;

   ---------------------------------------------------------------------------
   --  Error Modification
   ---------------------------------------------------------------------------

   function With_Command_Path (Error : CLI_Error; Path : String_Type) return CLI_Error is
      Result : CLI_Error := Error;
   begin
      Result.Command_Path := Path;
      return Result;
   end With_Command_Path;

   function With_Argument_Name (Error : CLI_Error; Name : String_Type) return CLI_Error is
      Result : CLI_Error := Error;
   begin
      Result.Argument_Name := Name;
      return Result;
   end With_Argument_Name;

   function With_Help_Hint (Error : CLI_Error; Show : Boolean) return CLI_Error is
      Result : CLI_Error := Error;
   begin
      Result.Show_Help_Hint := Show;
      return Result;
   end With_Help_Hint;

   ---------------------------------------------------------------------------
   --  Environment Variable Error Constructors — Stub bodies (FUNC-SHELL-002)
   ---------------------------------------------------------------------------

   function Invalid_Env_Value_Error
     (Argument_Name : String_Type;
      Env_Name      : String_Type;
      Value         : String_Type;
      Expected_Type : String_Type;
      Sensitive     : Boolean := False) return CLI_Error
   is
      Displayed_Value : constant String_Type := (if Sensitive then To_String_Type ("<redacted>") else Value);
      Msg             : constant String_Type :=
        To_String_Type ("Invalid value for option '--")
        & Argument_Name
        & To_String_Type ("': environment variable ")
        & Env_Name
        & To_String_Type ("=")
        & Displayed_Value
        & To_String_Type (" is not a ")
        & Expected_Type;
   begin
      return
        Make_Error
          (Category => Invalid_Env_Value, Message => Msg, Command_Path => Empty_String, Arg_Name => Argument_Name);
   end Invalid_Env_Value_Error;

   function Missing_Required_With_Env_Hint_Error
     (Argument_Name : String_Type; Is_Option : Boolean := False; Effective_Env_Name : String_Type := Empty_String)
      return CLI_Error
   is
      Prefix : constant String_Type :=
        (if Is_Option
         then To_String_Type ("Missing required option '--") & Argument_Name & To_String_Type ("'")
         else To_String_Type ("Missing required argument '") & Argument_Name & To_String_Type ("'"));
      Hint   : constant String_Type :=
        (if Length (Effective_Env_Name) > 0
         then To_String_Type (" (or set environment variable ") & Effective_Env_Name & To_String_Type (")")
         else Empty_String);
   begin
      return
        Make_Error
          (Category     => Missing_Required_With_Env_Hint,
           Message      => Prefix & Hint,
           Command_Path => Empty_String,
           Arg_Name     => Argument_Name);
   end Missing_Required_With_Env_Hint_Error;

end Aclida.CLI.Errors;
