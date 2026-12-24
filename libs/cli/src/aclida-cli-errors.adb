--  Aclida.CLI.Errors - Comprehensive CLI err msg System (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
--  T8 migration (ADR-0019):
--  This body no longer uses Ada.Strings.Unbounded byte buffers and no
--  longer splices ANSI escape sequences directly into String / String_Type
--  buffers. The styled error path builds a Terminal_Buffer with semantic
--  spans (the Error_Styles palette) and renders it via
--  Aclida.CLI.Terminal_Seam.Render_To_String_Type, so the resolved capabilities
--  decide whether ANSI is emitted. The Latin-1 "ANSI" inline package
--  that bypassed capability detection (Bucket F bug) is gone.
--
--  @relation(FUNC-VAL-005)

with Ada.Strings.Fixed;
with Aclida.Errors;
with Aclida.CLI.Text_Seam;
with Aclida.CLI.I18n;
with Aclida.CLI.I18n.Call_Sites;
with Termicap.Capabilities;
with Termicap.Color;

with Aclida.CLI.Terminal_Seam;

package body Aclida.CLI.Errors is

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   --  -------------------------------------------------------------------
   --  Helpers
   --  -------------------------------------------------------------------

   --  Convert Natural to String without leading space.
   function Natural_Image (N : Natural) return String is
      Img : constant String := Natural'Image (N);
   begin
      if Img'Length > 0 and then Img (Img'First) = ' ' then
         return Img (Img'First + 1 .. Img'Last);
      else
         return Img;
      end if;
   end Natural_Image;

   --  Build a capabilities snapshot whose Color field is forced to None,
   --  so that Render_To_String_Type emits no ANSI escapes. All other
   --  fields are copied from the live snapshot (irrelevant for the
   --  plain-text render path).
   function Plain_Caps return Termicap.Capabilities.Terminal_Capabilities is
      Live : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      return
        Termicap.Capabilities.Assemble
          (TTY_Stdin  => Live.TTY_Stdin,
           TTY_Stdout => Live.TTY_Stdout,
           TTY_Stderr => Live.TTY_Stderr,
           Color      => Termicap.Color.None,
           Size       => Live.Size,
           Unicode    => Live.Unicode,
           Identity   => Live.Identity,
           DA1        => Live.DA1,
           Hyperlinks => Live.Hyperlinks);
   end Plain_Caps;

   --  -------------------------------------------------------------------
   --  Error palette
   --  -------------------------------------------------------------------

   --  The default error palette (llr_19_config.14): red+bold Error_Message,
   --  bright-blue+bold Command_Name, bright magenta Argument_Name, green
   --  Suggestion.
   function Default_Error_Styles return Error_Styles is
   begin
      return
        (Error_Message =>
           Aclida.Style.With_Bold (Aclida.Style.With_Foreground (Aclida.Style.Default_Style, Aclida.Style.Red)),
         Command_Name  =>
           Aclida.Style.With_Bold (Aclida.Style.With_Foreground (Aclida.Style.Default_Style, Aclida.Style.Bright_Blue)),
         Argument_Name => Aclida.Style.With_Foreground (Aclida.Style.Default_Style, Aclida.Style.Bright_Magenta),
         Suggestion    => Aclida.Style.With_Foreground (Aclida.Style.Default_Style, Aclida.Style.Green));
   end Default_Error_Styles;

   --  -------------------------------------------------------------------
   --  Buffer Constructors (private helpers, used by the public Format_*)
   --  -------------------------------------------------------------------

   --  Build a Terminal_Buffer carrying "a similar name exists: ..." with
   --  each suggestion styled via Help_Styles.Suggestion_Valid.
   function Build_Suggestions_Buffer
     (Suggestions : Suggestion_Storage; Count : Natural; Styles : Error_Styles)
      return Aclida.CLI.Terminal_Seam.Terminal_Buffer
   is
      use type Aclida.CLI.Terminal_Seam.Terminal_Buffer;
      Sug_Style : constant Aclida.Style.Style_Type := Styles.Suggestion;
      Result    : Aclida.CLI.Terminal_Seam.Terminal_Buffer := Aclida.CLI.Terminal_Seam.Empty_Buffer;
   begin
      if Count = 0 then
         return Result;
      end if;

      --  §4.6.G (FUNC-I18N-003/FUNC-I18N-004): with a translation callback
      --  active, the phrasing template ("a similar name exists: '{0}'" /
      --  "similar names exist: {0}") is translated as a whole and the result is
      --  rendered verbatim — plain, since re-styling host text would be
      --  post-processing.  The joined list is framework-composed from the
      --  suggestion names (each name passes through as-is; §4.6.G
      --  limitation).
      if Aclida.CLI.I18n.Active_Translation_Installed then
         if Count = 1 then
            Result :=
              Aclida.CLI.Terminal_Seam.Plain
                (String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "a similar name exists: '{0}'",
                       Ctxt    => "suggestion",
                       Params  =>
                         [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Suggestions (1).Name))],
                       Default => Aclida.CLI.Text_Seam.Message_Text_Of (Empty_String))));
         else
            declare
               Joined : String_Type := Empty_String;
            begin
               for I in 1 .. Count loop
                  if I > 1 then
                     Joined := Joined & To_String_Type (", ");
                  end if;
                  Joined := Joined & To_String_Type ("'") & Suggestions (I).Name & To_String_Type ("'");
               end loop;
               Result :=
                 Aclida.CLI.Terminal_Seam.Plain
                   (String_Types.To_String_Type
                      (I18n_Calls.Tr_Template
                         (Msgid   => "similar names exist: {0}",
                          Ctxt    => "suggestion",
                          Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Joined))],
                          Default => Aclida.CLI.Text_Seam.Message_Text_Of (Empty_String))));
            end;
         end if;
         return Result;
      end if;

      --  Identity path — historical composition, byte-identical
      --  (per-name Suggestion_Valid styling preserved).
      if Count = 1 then
         Result :=
           Aclida.CLI.Terminal_Seam.Plain (To_String_Type ("a similar name exists: '"))
           & Aclida.CLI.Terminal_Seam.Styled (Sug_Style, Suggestions (1).Name)
           & Aclida.CLI.Terminal_Seam.Plain (To_String_Type ("'"));
         return Result;
      else
         Result := Aclida.CLI.Terminal_Seam.Plain (To_String_Type ("similar names exist: "));
         for I in 1 .. Count loop
            if I > 1 then
               Result := Result & Aclida.CLI.Terminal_Seam.Plain (To_String_Type (", "));
            end if;
            Result :=
              Result
              & Aclida.CLI.Terminal_Seam.Plain (To_String_Type ("'"))
              & Aclida.CLI.Terminal_Seam.Styled (Sug_Style, Suggestions (I).Name)
              & Aclida.CLI.Terminal_Seam.Plain (To_String_Type ("'"));
         end loop;
         return Result;
      end if;
   end Build_Suggestions_Buffer;

   --  Build a Terminal_Buffer representing the formatted error. Styled
   --  spans use Help_Styles for semantic colour. The same buffer is used
   --  by both Format_Error (rendered with Color=None) and
   --  Format_Error_Color (rendered with the live capabilities).
   function Build_Error_Buffer
     (Error : CLI_Error; Styles : Error_Styles) return Aclida.CLI.Terminal_Seam.Terminal_Buffer
   is
      use type Aclida.CLI.Terminal_Seam.Terminal_Buffer;
      Header_Style : constant Aclida.Style.Style_Type := Styles.Error_Message;
      Cmd_Style    : constant Aclida.Style.Style_Type := Styles.Command_Name;
      Arg_Style    : constant Aclida.Style.Style_Type := Styles.Argument_Name;
      Result       : Aclida.CLI.Terminal_Seam.Terminal_Buffer := Aclida.CLI.Terminal_Seam.Empty_Buffer;
   begin
      --  Custom message: return as-is, no styling.
      if Error.Has_Custom then
         return Aclida.CLI.Terminal_Seam.Plain (Error.Custom_Message);
      end if;

      --  Header: the lowercase severity word "error: " (same msgid as the
      --  diagnostic renderer, ctxt "severity").
      Result :=
        Aclida.CLI.Terminal_Seam.Styled (Header_Style, To_String_Type (I18n_Calls.Tr ("error", "severity")))
        & Aclida.CLI.Terminal_Seam.Plain (To_String_Type (": "));

      --  Command path context (styled like a command name).
      if not Is_Empty (Error.Command_Path) then
         if Aclida.CLI.I18n.Active_Translation_Installed then
            --  §4.6.F (D4): with a callback the whole "in command '{0}': "
            --  template is translated and rendered verbatim (plain).
            Result :=
              Result
              & Aclida.CLI.Terminal_Seam.Plain
                  (String_Types.To_String_Type
                     (I18n_Calls.Tr_Template
                        (Msgid   => "in command '{0}': ",
                         Ctxt    => "error",
                         Params  =>
                           [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Error.Command_Path))],
                         Default => Aclida.CLI.Text_Seam.Message_Text_Of (Empty_String))));
         else
            Result :=
              Result
              & Aclida.CLI.Terminal_Seam.Plain (To_String_Type ("in command '"))
              & Aclida.CLI.Terminal_Seam.Styled (Cmd_Style, Error.Command_Path)
              & Aclida.CLI.Terminal_Seam.Plain (To_String_Type ("': "));
         end if;
      end if;

      --  Argument context for relevant categories.
      if not Is_Empty (Error.Argument_Name) and then Error.Category not in Unknown_Command | Unknown_Option then
         case Error.Category is
            when Missing_Required | Arity_Mismatch | Invalid_Value | Validation_Error =>
               if Aclida.CLI.I18n.Active_Translation_Installed then
                  --  §4.6.F (D4): "argument '{0}': " as a whole.
                  Result :=
                    Result
                    & Aclida.CLI.Terminal_Seam.Plain
                        (String_Types.To_String_Type
                           (I18n_Calls.Tr_Template
                              (Msgid   => "argument '{0}': ",
                               Ctxt    => "error",
                               Params  =>
                                 [1 =>
                                    I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Error.Argument_Name))],
                               Default => Aclida.CLI.Text_Seam.Message_Text_Of (Empty_String))));
               else
                  Result :=
                    Result
                    & Aclida.CLI.Terminal_Seam.Plain (To_String_Type ("argument '"))
                    & Aclida.CLI.Terminal_Seam.Styled (Arg_Style, Error.Argument_Name)
                    & Aclida.CLI.Terminal_Seam.Plain (To_String_Type ("': "));
               end if;

            when others                                                               =>
               null;
         end case;
      end if;

      --  Main message body.
      Result := Result & Aclida.CLI.Terminal_Seam.Plain (Error.Message);

      --  Suggestions, in parentheses after the message (one line).
      if Error.Suggestion_Count > 0 then
         Result :=
           Result
           & Aclida.CLI.Terminal_Seam.Plain (To_String_Type (" ("))
           & Build_Suggestions_Buffer (Error.Suggestions, Error.Suggestion_Count, Styles)
           & Aclida.CLI.Terminal_Seam.Plain (To_String_Type (")"));
      end if;

      --  No "Use --help" hint: the message states the failure only.

      return Result;
   end Build_Error_Buffer;

   --  Build a capabilities snapshot whose Color field is forced to
   --  True_Color, so callers of the _Color variants always get ANSI
   --  output independent of TTY detection (preserves the historical
   --  behaviour that "_Color" suffix means "force colour").
   function Forced_Color_Caps return Termicap.Capabilities.Terminal_Capabilities is
      Live : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      return
        Termicap.Capabilities.Assemble
          (TTY_Stdin  => Live.TTY_Stdin,
           TTY_Stdout => Live.TTY_Stdout,
           TTY_Stderr => Live.TTY_Stderr,
           Color      => Termicap.Color.True_Color,
           Size       => Live.Size,
           Unicode    => Live.Unicode,
           Identity   => Live.Identity,
           DA1        => Live.DA1,
           Hyperlinks => Live.Hyperlinks);
   end Forced_Color_Caps;

   --  Render with Color forced to True_Color.
   function To_Output_String_Colored (B : Aclida.CLI.Terminal_Seam.Terminal_Buffer) return String_Type is
      Caps : constant Termicap.Capabilities.Terminal_Capabilities := Forced_Color_Caps;
   begin
      return
        Aclida.CLI.Terminal_Seam.Render_To_String_Type
          (B, Caps, Aclida.CLI.Terminal_Seam.Resolve_Background_Mode (B, Caps));
   end To_Output_String_Colored;

   --  Render with Color forced to None (no SGR, so the background mode is
   --  never consulted).
   function To_Output_String_Plain (B : Aclida.CLI.Terminal_Seam.Terminal_Buffer) return String_Type is
   begin
      return Aclida.CLI.Terminal_Seam.Render_To_String_Type (B, Plain_Caps, Aclida.Style.Unknown);
   end To_Output_String_Plain;

   --  -------------------------------------------------------------------
   --  Error Construction
   --  -------------------------------------------------------------------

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
         Has_Custom       => False);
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

   function Unknown_Command_Error (Input : String_Type; Valid_Commands : Sug.String_Array) return CLI_Error is
      Suggestions : constant Sug.Suggestion_Array :=
        Sug.Suggest_Command (Input, Valid_Commands, Sug.Default_Suggestion_Policy);
      --  §4.6.H: contextual factory template (ctxt "error"), D4 identity.
      Result      : CLI_Error :=
        Make_Error
          (Unknown_Command,
           String_Types.To_String_Type
             (I18n_Calls.Tr_Template
                (Msgid   => "unknown command '{0}'",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Input))],
                 Default =>
                   Aclida.CLI.Text_Seam.Message_Text_Of
                     (To_String_Type ("unknown command '") & Input & To_String_Type ("'")))));
   begin
      Result.Provided_Value := Input;
      Result.Suggestion_Count := Suggestions'Length;
      for I in 1 .. Result.Suggestion_Count loop
         if I <= Max_Error_Suggestions then
            Result.Suggestions (I) := Suggestions (I);
         end if;
      end loop;
      return Result;
   end Unknown_Command_Error;

   function Unknown_Option_Error (Input : String_Type; Valid_Options : Sug.String_Array) return CLI_Error is
      Suggestions : constant Sug.Suggestion_Array :=
        Sug.Suggest_Option (Input, Valid_Options, Sug.Default_Suggestion_Policy);
      --  §4.6.H: contextual factory template (ctxt "error"), D4 identity.
      Result      : CLI_Error :=
        Make_Error
          (Unknown_Option,
           String_Types.To_String_Type
             (I18n_Calls.Tr_Template
                (Msgid   => "unknown option '{0}'",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Input))],
                 Default =>
                   Aclida.CLI.Text_Seam.Message_Text_Of
                     (To_String_Type ("unknown option '") & Input & To_String_Type ("'")))));
   begin
      Result.Provided_Value := Input;
      Result.Argument_Name := Input;
      Result.Suggestion_Count := Suggestions'Length;
      for I in 1 .. Result.Suggestion_Count loop
         if I <= Max_Error_Suggestions then
            Result.Suggestions (I) := Suggestions (I);
         end if;
      end loop;
      return Result;
   end Unknown_Option_Error;

   function Missing_Required_Error (Argument_Name : String_Type; Is_Option : Boolean := False) return CLI_Error is
      --  §4.6.H: the required-missing message is split into option/argument
      --  msgids so no embedded English word travels as a parameter (ctxt
      --  "error", D4 identity).  Argument_Name is the display form.
      Result : CLI_Error :=
        Make_Error
          (Missing_Required,
           (if Is_Option
            then
              String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "the option '{0}' is required",
                    Ctxt    => "error",
                    Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Argument_Name))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type ("the option '") & Argument_Name & To_String_Type ("' is required"))))
            else
              String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "the argument '{0}' is required",
                    Ctxt    => "error",
                    Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Argument_Name))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type ("the argument '") & Argument_Name & To_String_Type ("' is required"))))));
   begin
      Result.Argument_Name := Argument_Name;
      return Result;
   end Missing_Required_Error;

   function Arity_Error (Argument_Name : String_Type; Expected : String_Type; Got : Natural) return CLI_Error is
      --  §4.6.H: params travel (name, expected, got) in the fixed order;
      --  got is a trimmed decimal (D4 identity keeps today's composition).
      Result : CLI_Error :=
        Make_Error
          (Arity_Mismatch,
           String_Types.To_String_Type
             (I18n_Calls.Tr_Template
                (Msgid   => "the number of values of '{0}' must be {1}, got {2}",
                 Ctxt    => "error",
                 Params  =>
                   [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Argument_Name)),
                    2 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Expected)),
                    3 =>
                      I18n_Calls.To_Param
                        (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Natural_Image (Got))))],
                 Default =>
                   Aclida.CLI.Text_Seam.Message_Text_Of
                     (To_String_Type ("the number of values of '")
                      & Argument_Name
                      & To_String_Type ("' must be ")
                      & Expected
                      & To_String_Type (", got " & Natural_Image (Got))))));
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
      --  §4.6.H: expected-type words currently travel as untranslated
      --  params (documented mixed-language risk, tech-spec §8).
      Result : CLI_Error :=
        Make_Error
          (Invalid_Value,
           String_Types.To_String_Type
             (I18n_Calls.Tr_Template
                (Msgid   => "value '{0}' is not of the type '{1}'",
                 Ctxt    => "error",
                 Params  =>
                   [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Value)),
                    2 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Expected_Type))],
                 Default =>
                   Aclida.CLI.Text_Seam.Message_Text_Of
                     (To_String_Type ("value '")
                      & Value
                      & To_String_Type ("' is not of the type '")
                      & Expected_Type
                      & To_String_Type ("'")))));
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
      --  §4.6.H: "{0} (at position {1})" (ctxt "error", D4 identity).
      Full_Message : constant String_Type :=
        (if Position > 0
         then
           String_Types.To_String_Type
             (I18n_Calls.Tr_Template
                (Msgid   => "{0} (at position {1})",
                 Ctxt    => "error",
                 Params  =>
                   [1 =>
                      I18n_Calls.To_Param
                        (Aclida.CLI.I18n.Call_Sites.Opaque (Aclida.CLI.Text_Seam.Message_Text_Of (Message))),
                    2 =>
                      I18n_Calls.To_Param
                        (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Natural_Image (Position))))],
                 Default =>
                   Aclida.CLI.Text_Seam.Message_Text_Of
                     (Message & To_String_Type (" (at position " & Natural_Image (Position) & ")"))))
         else Message);
   begin
      return Make_Error (Parsing_Error, Full_Message);
   end Parsing_Error_Create;

   --  -------------------------------------------------------------------
   --  Validation Integration
   --  -------------------------------------------------------------------

   function From_Validation_Result
     (Result : Val.Validation_Result; Argument_Name : String_Type; Value : String_Type := Empty_String) return CLI_Error
   is
      use Val.Single_Results;
   begin
      if Is_Success (Result) then
         return No_Error;
      else
         declare
            Err_Msg : constant String := As_UTF_8 (Aclida.CLI.Text_Seam.Error_Text (Get_Error (Result)));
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
               Msg : constant String := As_UTF_8 (Aclida.CLI.Text_Seam.Error_Text (Err));
            begin
               Errors (I) := Validation_Error_Create (Argument_Name, Value, To_String_Type (Msg));
            end;
         end loop;
         return Errors;
      end;
   end From_Aggregate_Result;

   --  -------------------------------------------------------------------
   --  Custom Message Support
   --  -------------------------------------------------------------------

   function Set_Custom_Message (Error : CLI_Error; Message : String_Type) return CLI_Error is
      Result : CLI_Error := Error;
   begin
      Result.Custom_Message := Message;
      Result.Has_Custom := True;
      return Result;
   end Set_Custom_Message;

   function Make_Sub (Placeholder, Value : Aclida.UTF_8.UTF_8_String) return Substitution is
   begin
      return
        (Placeholder_Text => Aclida.UTF_8_Storage.To_Stored (Placeholder),
         Value_Text       => Aclida.UTF_8_Storage.To_Stored (Value));
   end Make_Sub;

   function Placeholder (Sub : Substitution) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Sub.Placeholder_Text);
   end Placeholder;

   function Value (Sub : Substitution) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Sub.Value_Text);
   end Value;

   function Format_With_Template
     (Template : Aclida.UTF_8.UTF_8_String; Subs : Substitution_Array) return Aclida.UTF_8.UTF_8_String
   is
      Result : Aclida.UTF_8_Storage.Stored_String := Aclida.UTF_8_Storage.To_Stored (Template);
   begin
      for Sub of Subs loop
         declare
            Key         : constant Aclida.UTF_8.UTF_8_String := Placeholder (Sub);
            Replacement : constant Aclida.UTF_8.UTF_8_String := Value (Sub);
         begin
            loop
               declare
                  Current : constant Aclida.UTF_8.UTF_8_String := Aclida.UTF_8_Storage.Value (Result);
                  Pos     : constant Natural := Ada.Strings.Fixed.Index (Current, Key);
               begin
                  exit when Pos = 0;
                  declare
                     --  The empty suffix is decided before any addition: the match ends the text.
                     Tail : constant Aclida.UTF_8.UTF_8_String :=
                       (if Current'Last - Pos + 1 = Key'Length then "" else Current (Pos + Key'Length .. Current'Last));
                  begin
                     Result := Aclida.UTF_8_Storage.To_Stored (Current (Current'First .. Pos - 1) & Replacement & Tail);
                  end;
               end;
            end loop;
         end;
      end loop;
      return Aclida.UTF_8_Storage.Value (Result);
   end Format_With_Template;

   --  -------------------------------------------------------------------
   --  Error Formatting (public API)
   --  -------------------------------------------------------------------

   function Format_Suggestions
     (Suggestions : Suggestion_Storage; Count : Natural; Styles : Error_Styles := Default_Error_Styles)
      return String_Type
   is
      Live : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      if Count = 0 then
         return Empty_String;
      end if;
      declare
         Buffer : constant Aclida.CLI.Terminal_Seam.Terminal_Buffer :=
           Build_Suggestions_Buffer (Suggestions, Count, Styles);
      begin
         return
           Aclida.CLI.Terminal_Seam.Render_To_String_Type
             (Buffer, Live, Aclida.CLI.Terminal_Seam.Resolve_Background_Mode (Buffer, Live));
      end;
   end Format_Suggestions;

   function Format_Error (Error : CLI_Error) return String_Type is
   begin
      if Error.Has_Custom then
         return Error.Custom_Message;
      end if;
      return To_Output_String_Plain (Build_Error_Buffer (Error, Default_Error_Styles));
   end Format_Error;

   function Format_Error_Color (Error : CLI_Error; Styles : Error_Styles := Default_Error_Styles) return String_Type is
   begin
      if Error.Has_Custom then
         return Error.Custom_Message;
      end if;
      return To_Output_String_Colored (Build_Error_Buffer (Error, Styles));
   end Format_Error_Color;

   --  -------------------------------------------------------------------
   --  Inspection / Modification
   --  -------------------------------------------------------------------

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

   function Get_Message (Error : CLI_Error) return String_Type is
   begin
      return Error.Message;
   end Get_Message;

   function Get_Command_Path (Error : CLI_Error) return String_Type is
   begin
      return Error.Command_Path;
   end Get_Command_Path;

   function Get_Argument_Name (Error : CLI_Error) return String_Type is
   begin
      return Error.Argument_Name;
   end Get_Argument_Name;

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

   --  -------------------------------------------------------------------
   --  Environment variable error constructors (FUNC-SHELL-002)
   --  -------------------------------------------------------------------

   function Invalid_Env_Value_Error
     (Argument_Name : String_Type;
      Env_Name      : String_Type;
      Value         : String_Type;
      Expected_Type : String_Type;
      Sensitive     : Boolean := False) return CLI_Error
   is
      Displayed_Value : constant String_Type := (if Sensitive then To_String_Type ("<redacted>") else Value);
      --  §4.6.H: params travel (name, env name, displayed value, expected
      --  type) in the fixed order (ctxt "error", D4 identity).
      Msg             : constant String_Type :=
        String_Types.To_String_Type
          (I18n_Calls.Tr_Template
             (Msgid   =>
                "option '--{0}': environment variable '{1}' has the value '{2}', which is not of the type '{3}'",
              Ctxt    => "error",
              Params  =>
                [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Argument_Name)),
                 2 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Env_Name)),
                 3 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Displayed_Value)),
                 4 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Expected_Type))],
              Default =>
                Aclida.CLI.Text_Seam.Message_Text_Of
                  (To_String_Type ("option '--")
                   & Argument_Name
                   & To_String_Type ("': environment variable '")
                   & Env_Name
                   & To_String_Type ("' has the value '")
                   & Displayed_Value
                   & To_String_Type ("', which is not of the type '")
                   & Expected_Type
                   & To_String_Type ("'"))));
   begin
      return
        Make_Error
          (Category => Invalid_Env_Value, Message => Msg, Command_Path => Empty_String, Arg_Name => Argument_Name);
   end Invalid_Env_Value_Error;

   function Missing_Required_With_Env_Hint_Error
     (Argument_Name : String_Type; Is_Option : Boolean := False; Effective_Env_Name : String_Type := Empty_String)
      return CLI_Error
   is
      --  §4.6.H: split option/argument msgids plus the env-hint suffix —
      --  translated part-by-part (ctxt "error", D4 identity).
      Prefix : constant String_Type :=
        (if Is_Option
         then
           String_Types.To_String_Type
             (I18n_Calls.Tr_Template
                (Msgid   => "the option '--{0}' is required",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Argument_Name))],
                 Default =>
                   Aclida.CLI.Text_Seam.Message_Text_Of
                     (To_String_Type ("the option '--") & Argument_Name & To_String_Type ("' is required"))))
         else
           String_Types.To_String_Type
             (I18n_Calls.Tr_Template
                (Msgid   => "the argument '{0}' is required",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Argument_Name))],
                 Default =>
                   Aclida.CLI.Text_Seam.Message_Text_Of
                     (To_String_Type ("the argument '") & Argument_Name & To_String_Type ("' is required")))));
      Hint   : constant String_Type :=
        (if Length (Effective_Env_Name) > 0
         then
           String_Types.To_String_Type
             (I18n_Calls.Tr_Template
                (Msgid   => " (or set the environment variable '{0}')",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Effective_Env_Name))],
                 Default =>
                   Aclida.CLI.Text_Seam.Message_Text_Of
                     (To_String_Type (" (or set the environment variable '")
                      & Effective_Env_Name
                      & To_String_Type ("')"))))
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
