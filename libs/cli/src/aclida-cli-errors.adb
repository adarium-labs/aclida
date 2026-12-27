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
--  ADR-0045: the texts of an error are stored as Stored_String and cross the
--  API as UTF_8_String. The terminal buffers stay String_Type (the rendering
--  seam): a UTF-8 text enters them unchanged (To_String_Type), and the
--  rendered text leaves them through Message_Text_Of.
--
--  @relation(FUNC-VAL-005)

with Ada.Strings.Fixed;
with Aclida.Errors;
with Aclida.CLI.Text_Seam;
with Aclida.CLI.I18n;
with Aclida.CLI.I18n.Call_Sites;
with String_Types; use String_Types;
with Termicap.Capabilities;
with Termicap.Color;

with Aclida.CLI.Terminal_Seam;

package body Aclida.CLI.Errors is

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;
   package Store renames Aclida.UTF_8_Storage;

   subtype UTF_8 is Aclida.UTF_8.UTF_8_String;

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

   --  The stored text as a String_Type value for the rendering seam (the
   --  octets are unchanged).
   function Stored_Text (Item : Store.Stored_String) return String_Type is
   begin
      return To_String_Type (Store.Value (Item));
   end Stored_Text;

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
   --  Suggestions
   --  -------------------------------------------------------------------

   function Make_Suggestion (Name : UTF_8; Distance : Natural) return Error_Suggestion is
   begin
      return (Name_Text => Store.To_Stored (Name), Distance_Value => Distance);
   end Make_Suggestion;

   function Name (Item : Error_Suggestion) return UTF_8 is
   begin
      return Store.Value (Item.Name_Text);
   end Name;

   function Distance (Item : Error_Suggestion) return Natural is
   begin
      return Item.Distance_Value;
   end Distance;

   --  A suggestion of the suggestion module, as a stored UTF-8 suggestion
   --  (the name is converted with the total seam conversion).
   function Adapt (Item : Sug.Suggestion) return Error_Suggestion is
   begin
      return Make_Suggestion (Sug.Name_Of (Item), Sug.Distance_Of (Item));
   end Adapt;

   --  Store every suggestion of Suggestions in Result. The caller bounds the
   --  count (the suggestion engine returns at most its policy Max_Count).
   procedure Store_Suggestions (Result : in out CLI_Error; Suggestions : Sug.Suggestion_Array)
   with Pre => Suggestions'Length <= Max_Error_Suggestions
   is
   begin
      for I in 1 .. Suggestions'Length loop
         Result.Content.Suggestions (I) := Adapt (Suggestions (Suggestions'First + (I - 1)));
      end loop;
      Result.Content.Suggestion_Count := Suggestions'Length;
   end Store_Suggestions;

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
                (To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "a similar name exists: '{0}'",
                       Ctxt    => "suggestion",
                       Params  => [1 => I18n_Calls.To_Param (Name (Suggestions (1)))],
                       Default => "")));
         else
            declare
               Joined : String_Type := Empty_String;
            begin
               for I in 1 .. Count loop
                  if I > 1 then
                     Joined := Joined & To_String_Type (", ");
                  end if;
                  Joined :=
                    Joined & To_String_Type ("'") & To_String_Type (Name (Suggestions (I))) & To_String_Type ("'");
               end loop;
               Result :=
                 Aclida.CLI.Terminal_Seam.Plain
                   (To_String_Type
                      (I18n_Calls.Tr_Template
                         (Msgid   => "similar names exist: {0}",
                          Ctxt    => "suggestion",
                          Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Joined))],
                          Default => "")));
            end;
         end if;
         return Result;
      end if;

      --  Identity path — historical composition, byte-identical
      --  (per-name Suggestion_Valid styling preserved).
      if Count = 1 then
         Result :=
           Aclida.CLI.Terminal_Seam.Plain (To_String_Type ("a similar name exists: '"))
           & Aclida.CLI.Terminal_Seam.Styled (Sug_Style, To_String_Type (Name (Suggestions (1))))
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
              & Aclida.CLI.Terminal_Seam.Styled (Sug_Style, To_String_Type (Name (Suggestions (I))))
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
      Command_Path : constant UTF_8 := Aclida.UTF_8_Storage.Value (Error.Content.Command_Path);
      Argument     : constant UTF_8 := Aclida.UTF_8_Storage.Value (Error.Content.Argument_Name);
      Result       : Aclida.CLI.Terminal_Seam.Terminal_Buffer := Aclida.CLI.Terminal_Seam.Empty_Buffer;
   begin
      --  Custom message: return as-is, no styling.
      if Error.Has_Custom then
         return Aclida.CLI.Terminal_Seam.Plain (Stored_Text (Error.Content.Custom_Message));
      end if;

      --  Header: the lowercase severity word "error: " (same msgid as the
      --  diagnostic renderer, ctxt "severity").
      Result :=
        Aclida.CLI.Terminal_Seam.Styled (Header_Style, To_String_Type (I18n_Calls.Tr ("error", "severity")))
        & Aclida.CLI.Terminal_Seam.Plain (To_String_Type (": "));

      --  Command path context (styled like a command name).
      if Command_Path'Length > 0 then
         if Aclida.CLI.I18n.Active_Translation_Installed then
            --  §4.6.F (D4): with a callback the whole "in command '{0}': "
            --  template is translated and rendered verbatim (plain).
            Result :=
              Result
              & Aclida.CLI.Terminal_Seam.Plain
                  (To_String_Type
                     (I18n_Calls.Tr_Template
                        (Msgid   => "in command '{0}': ",
                         Ctxt    => "error",
                         Params  => [1 => I18n_Calls.To_Param (Command_Path)],
                         Default => "")));
         else
            Result :=
              Result
              & Aclida.CLI.Terminal_Seam.Plain (To_String_Type ("in command '"))
              & Aclida.CLI.Terminal_Seam.Styled (Cmd_Style, To_String_Type (Command_Path))
              & Aclida.CLI.Terminal_Seam.Plain (To_String_Type ("': "));
         end if;
      end if;

      --  Argument context for relevant categories.
      if Argument'Length > 0 and then Error.Category not in Unknown_Command | Unknown_Option then
         case Error.Category is
            when Missing_Required | Arity_Mismatch | Invalid_Value | Validation_Error =>
               if Aclida.CLI.I18n.Active_Translation_Installed then
                  --  §4.6.F (D4): "argument '{0}': " as a whole.
                  Result :=
                    Result
                    & Aclida.CLI.Terminal_Seam.Plain
                        (To_String_Type
                           (I18n_Calls.Tr_Template
                              (Msgid   => "argument '{0}': ",
                               Ctxt    => "error",
                               Params  => [1 => I18n_Calls.To_Param (Argument)],
                               Default => "")));
               else
                  Result :=
                    Result
                    & Aclida.CLI.Terminal_Seam.Plain (To_String_Type ("argument '"))
                    & Aclida.CLI.Terminal_Seam.Styled (Arg_Style, To_String_Type (Argument))
                    & Aclida.CLI.Terminal_Seam.Plain (To_String_Type ("': "));
               end if;

            when others                                                               =>
               null;
         end case;
      end if;

      --  Main message body.
      Result := Result & Aclida.CLI.Terminal_Seam.Plain (Stored_Text (Error.Content.Message));

      --  Suggestions, in parentheses after the message (one line).
      if Error.Content.Suggestion_Count > 0 then
         Result :=
           Result
           & Aclida.CLI.Terminal_Seam.Plain (To_String_Type (" ("))
           & Build_Suggestions_Buffer (Error.Content.Suggestions, Error.Content.Suggestion_Count, Styles)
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
   function To_Output_String_Colored (B : Aclida.CLI.Terminal_Seam.Terminal_Buffer) return UTF_8 is
      Caps : constant Termicap.Capabilities.Terminal_Capabilities := Forced_Color_Caps;
   begin
      return
        Aclida.CLI.Text_Seam.Message_Text_Of
          (Aclida.CLI.Terminal_Seam.Render_To_String_Type
             (B, Caps, Aclida.CLI.Terminal_Seam.Resolve_Background_Mode (B, Caps)));
   end To_Output_String_Colored;

   --  Render with Color forced to None (no SGR, so the background mode is
   --  never consulted).
   function To_Output_String_Plain (B : Aclida.CLI.Terminal_Seam.Terminal_Buffer) return UTF_8 is
   begin
      return
        Aclida.CLI.Text_Seam.Message_Text_Of
          (Aclida.CLI.Terminal_Seam.Render_To_String_Type (B, Plain_Caps, Aclida.Style.Unknown));
   end To_Output_String_Plain;

   --  -------------------------------------------------------------------
   --  Error Construction
   --  -------------------------------------------------------------------

   function Make_Error (Category : Error_Category; Message : UTF_8) return CLI_Error is
      Result : CLI_Error := No_Error;
   begin
      Result.Category := Category;
      Result.Content.Message := Store.To_Stored (Message);
      return Result;
   end Make_Error;

   function Make_Error
     (Category : Error_Category; Message : UTF_8; Command_Path : UTF_8; Arg_Name : UTF_8 := "") return CLI_Error
   is
      Result : CLI_Error := Make_Error (Category, Message);
   begin
      Result.Content.Command_Path := Store.To_Stored (Command_Path);
      Result.Content.Argument_Name := Store.To_Stored (Arg_Name);
      return Result;
   end Make_Error;

   function Unknown_Command_Error
     (Input : UTF_8; Valid_Commands : Aclida.Containers.String_Vectors.Vector) return CLI_Error
   is
      Suggestions : constant Sug.Suggestion_Array :=
        Sug.Suggest_Command (Input, Valid_Commands, Sug.Default_Suggestion_Policy);
      --  §4.6.H: contextual factory template (ctxt "error"), D4 identity.
      Result      : CLI_Error :=
        Make_Error
          (Unknown_Command,
           I18n_Calls.Tr_Template
             (Msgid   => "unknown command '{0}'",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Input)],
              Default => "unknown command '" & Input & "'"));
   begin
      Result.Content.Provided_Value := Store.To_Stored (Input);
      Store_Suggestions (Result, Suggestions);
      return Result;
   end Unknown_Command_Error;

   function Unknown_Option_Error
     (Input : UTF_8; Valid_Options : Aclida.Containers.String_Vectors.Vector) return CLI_Error
   is
      Suggestions : constant Sug.Suggestion_Array :=
        Sug.Suggest_Option (Input, Valid_Options, Sug.Default_Suggestion_Policy);
      --  §4.6.H: contextual factory template (ctxt "error"), D4 identity.
      Result      : CLI_Error :=
        Make_Error
          (Unknown_Option,
           I18n_Calls.Tr_Template
             (Msgid   => "unknown option '{0}'",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Input)],
              Default => "unknown option '" & Input & "'"));
   begin
      Result.Content.Provided_Value := Store.To_Stored (Input);
      Result.Content.Argument_Name := Store.To_Stored (Input);
      Store_Suggestions (Result, Suggestions);
      return Result;
   end Unknown_Option_Error;

   function Missing_Required_Error (Argument_Name : UTF_8; Is_Option : Boolean := False) return CLI_Error is
      --  §4.6.H: the required-missing message is split into option/argument
      --  msgids so no embedded English word travels as a parameter (ctxt
      --  "error", D4 identity).  Argument_Name is the display form.
      Text   : constant UTF_8 :=
        (if Is_Option
         then
           I18n_Calls.Tr_Template
             (Msgid   => "the option '{0}' is required",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Argument_Name)],
              Default => "the option '" & Argument_Name & "' is required")
         else
           I18n_Calls.Tr_Template
             (Msgid   => "the argument '{0}' is required",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Argument_Name)],
              Default => "the argument '" & Argument_Name & "' is required"));
      Result : CLI_Error := Make_Error (Missing_Required, Text);
   begin
      Result.Content.Argument_Name := Store.To_Stored (Argument_Name);
      return Result;
   end Missing_Required_Error;

   function Arity_Error (Argument_Name : UTF_8; Expected : UTF_8; Got : Natural) return CLI_Error is
      --  §4.6.H: params travel (name, expected, got) in the fixed order;
      --  got is a trimmed decimal (D4 identity keeps today's composition).
      Got_Text : constant UTF_8 := Natural_Image (Got);
      Result   : CLI_Error :=
        Make_Error
          (Arity_Mismatch,
           I18n_Calls.Tr_Template
             (Msgid   => "the number of values of '{0}' must be {1}, got {2}",
              Ctxt    => "error",
              Params  =>
                [1 => I18n_Calls.To_Param (Argument_Name),
                 2 => I18n_Calls.To_Param (Expected),
                 3 => I18n_Calls.To_Param (Got_Text)],
              Default => "the number of values of '" & Argument_Name & "' must be " & Expected & ", got " & Got_Text));
   begin
      Result.Content.Argument_Name := Store.To_Stored (Argument_Name);
      Result.Content.Expected := Store.To_Stored (Expected);
      Result.Content.Got := Store.To_Stored (Got_Text);
      return Result;
   end Arity_Error;

   function Validation_Error_Create (Argument_Name : UTF_8; Value : UTF_8; Message : UTF_8) return CLI_Error is
      Result : CLI_Error := Make_Error (Validation_Error, Message);
   begin
      Result.Content.Argument_Name := Store.To_Stored (Argument_Name);
      Result.Content.Provided_Value := Store.To_Stored (Value);
      return Result;
   end Validation_Error_Create;

   function Invalid_Value_Error (Argument_Name : UTF_8; Value : UTF_8; Expected_Type : UTF_8) return CLI_Error is
      --  §4.6.H: expected-type words currently travel as untranslated
      --  params (documented mixed-language risk, tech-spec §8).
      Result : CLI_Error :=
        Make_Error
          (Invalid_Value,
           I18n_Calls.Tr_Template
             (Msgid   => "value '{0}' is not of the type '{1}'",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Value), 2 => I18n_Calls.To_Param (Expected_Type)],
              Default => "value '" & Value & "' is not of the type '" & Expected_Type & "'"));
   begin
      Result.Content.Argument_Name := Store.To_Stored (Argument_Name);
      Result.Content.Provided_Value := Store.To_Stored (Value);
      Result.Content.Expected := Store.To_Stored (Expected_Type);
      return Result;
   end Invalid_Value_Error;

   function Relationship_Error (Message : UTF_8; Involved_Args : UTF_8 := "") return CLI_Error is
      Result : CLI_Error := Make_Error (Relationship_Violation, Message);
   begin
      if Involved_Args'Length > 0 then
         Result.Content.Argument_Name := Store.To_Stored (Involved_Args);
      end if;
      return Result;
   end Relationship_Error;

   function Parsing_Error_Create (Message : UTF_8; Position : Natural := 0) return CLI_Error is
      --  §4.6.H: "{0} (at position {1})" (ctxt "error", D4 identity).
      Full_Message : constant UTF_8 :=
        (if Position > 0
         then
           I18n_Calls.Tr_Template
             (Msgid   => "{0} (at position {1})",
              Ctxt    => "error",
              Params  =>
                [1 => I18n_Calls.To_Param (I18n_Calls.Opaque (Message)),
                 2 =>
                   I18n_Calls.To_Param
                     (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Natural_Image (Position))))],
              Default => Message & " (at position " & Natural_Image (Position) & ")")
         else Message);
   begin
      return Make_Error (Parsing_Error, Full_Message);
   end Parsing_Error_Create;

   --  -------------------------------------------------------------------
   --  Validation Integration
   --  -------------------------------------------------------------------

   function From_Validation_Result
     (Result : Val.Validation_Result; Argument_Name : UTF_8; Value : UTF_8 := "") return CLI_Error
   is
      use Val.Single_Results;
   begin
      if Is_Success (Result) then
         return No_Error;
      else
         return Validation_Error_Create (Argument_Name, Value, Aclida.Errors.Message (Get_Error (Result)));
      end if;
   end From_Validation_Result;

   function From_Aggregate_Result
     (Result : Val.Aggregate_Result; Argument_Name : UTF_8; Value : UTF_8 := "") return CLI_Error_Array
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
            Errors (I) :=
              Validation_Error_Create (Argument_Name, Value, Aclida.Errors.Message (Val.Get_Error (Result, I)));
         end loop;
         return Errors;
      end;
   end From_Aggregate_Result;

   --  -------------------------------------------------------------------
   --  Custom Message Support
   --  -------------------------------------------------------------------

   function Set_Custom_Message (Error : CLI_Error; Message : UTF_8) return CLI_Error is
      Result : CLI_Error := Error;
   begin
      Result.Content.Custom_Message := Store.To_Stored (Message);
      Result.Has_Custom := True;
      return Result;
   end Set_Custom_Message;

   function Make_Sub (Placeholder, Value : UTF_8) return Substitution is
   begin
      return (Placeholder_Text => Store.To_Stored (Placeholder), Value_Text => Store.To_Stored (Value));
   end Make_Sub;

   function Placeholder (Sub : Substitution) return UTF_8 is
   begin
      return Store.Value (Sub.Placeholder_Text);
   end Placeholder;

   function Value (Sub : Substitution) return UTF_8 is
   begin
      return Store.Value (Sub.Value_Text);
   end Value;

   function Format_With_Template (Template : UTF_8; Subs : Substitution_Array) return UTF_8 is
      Result : Store.Stored_String := Store.To_Stored (Template);
   begin
      for Sub of Subs loop
         declare
            Key         : constant UTF_8 := Placeholder (Sub);
            Replacement : constant UTF_8 := Value (Sub);
         begin
            loop
               declare
                  Current : constant UTF_8 := Store.Value (Result);
                  Pos     : constant Natural := Ada.Strings.Fixed.Index (Current, Key);
               begin
                  exit when Pos = 0;
                  declare
                     --  The empty suffix is decided before any addition: the match ends the text.
                     Tail : constant UTF_8 :=
                       (if Current'Last - Pos + 1 = Key'Length then "" else Current (Pos + Key'Length .. Current'Last));
                  begin
                     Result := Store.To_Stored (Current (Current'First .. Pos - 1) & Replacement & Tail);
                  end;
               end;
            end loop;
         end;
      end loop;
      return Store.Value (Result);
   end Format_With_Template;

   --  -------------------------------------------------------------------
   --  Error Formatting (public API)
   --  -------------------------------------------------------------------

   function Format_Suggestions
     (Suggestions : Suggestion_Storage; Count : Natural; Styles : Error_Styles := Default_Error_Styles) return UTF_8
   is
      Live : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
   begin
      if Count = 0 then
         return "";
      end if;
      declare
         Buffer : constant Aclida.CLI.Terminal_Seam.Terminal_Buffer :=
           Build_Suggestions_Buffer (Suggestions, Count, Styles);
      begin
         return
           Aclida.CLI.Text_Seam.Message_Text_Of
             (Aclida.CLI.Terminal_Seam.Render_To_String_Type
                (Buffer, Live, Aclida.CLI.Terminal_Seam.Resolve_Background_Mode (Buffer, Live)));
      end;
   end Format_Suggestions;

   function Format_Error (Error : CLI_Error) return UTF_8 is
   begin
      if Error.Has_Custom then
         return Store.Value (Error.Content.Custom_Message);
      end if;
      return To_Output_String_Plain (Build_Error_Buffer (Error, Default_Error_Styles));
   end Format_Error;

   function Format_Error_Color (Error : CLI_Error; Styles : Error_Styles := Default_Error_Styles) return UTF_8 is
   begin
      if Error.Has_Custom then
         return Store.Value (Error.Content.Custom_Message);
      end if;
      return To_Output_String_Colored (Build_Error_Buffer (Error, Styles));
   end Format_Error_Color;

   --  -------------------------------------------------------------------
   --  Inspection / Modification
   --  -------------------------------------------------------------------

   function Has_Suggestions (Error : CLI_Error) return Boolean is
   begin
      return Error.Content.Suggestion_Count > 0;
   end Has_Suggestions;

   function Get_Suggestion_Count (Error : CLI_Error) return Natural is
   begin
      return Error.Content.Suggestion_Count;
   end Get_Suggestion_Count;

   function Get_Suggestion (Error : CLI_Error; Index : Positive) return Error_Suggestion is
   begin
      return Error.Content.Suggestions (Index);
   end Get_Suggestion;

   function Has_Custom_Message (Error : CLI_Error) return Boolean is
   begin
      return Error.Has_Custom;
   end Has_Custom_Message;

   function Get_Category (Error : CLI_Error) return Error_Category is
   begin
      return Error.Category;
   end Get_Category;

   function Get_Message (Error : CLI_Error) return UTF_8 is
   begin
      return Store.Value (Error.Content.Message);
   end Get_Message;

   function Get_Command_Path (Error : CLI_Error) return UTF_8 is
   begin
      return Store.Value (Error.Content.Command_Path);
   end Get_Command_Path;

   function Get_Argument_Name (Error : CLI_Error) return UTF_8 is
   begin
      return Store.Value (Error.Content.Argument_Name);
   end Get_Argument_Name;

   function Get_Provided_Value (Error : CLI_Error) return UTF_8 is
   begin
      return Store.Value (Error.Content.Provided_Value);
   end Get_Provided_Value;

   function Get_Expected (Error : CLI_Error) return UTF_8 is
   begin
      return Store.Value (Error.Content.Expected);
   end Get_Expected;

   function Get_Got (Error : CLI_Error) return UTF_8 is
   begin
      return Store.Value (Error.Content.Got);
   end Get_Got;

   function Get_Custom_Message (Error : CLI_Error) return UTF_8 is
   begin
      return Store.Value (Error.Content.Custom_Message);
   end Get_Custom_Message;

   function With_Command_Path (Error : CLI_Error; Path : UTF_8) return CLI_Error is
      Result : CLI_Error := Error;
   begin
      Result.Content.Command_Path := Store.To_Stored (Path);
      return Result;
   end With_Command_Path;

   function With_Argument_Name (Error : CLI_Error; Name : UTF_8) return CLI_Error is
      Result : CLI_Error := Error;
   begin
      Result.Content.Argument_Name := Store.To_Stored (Name);
      return Result;
   end With_Argument_Name;

   --  -------------------------------------------------------------------
   --  Environment variable error constructors (FUNC-SHELL-002)
   --  -------------------------------------------------------------------

   function Invalid_Env_Value_Error
     (Argument_Name : UTF_8; Env_Name : UTF_8; Value : UTF_8; Expected_Type : UTF_8; Sensitive : Boolean := False)
      return CLI_Error
   is
      Displayed_Value : constant UTF_8 := (if Sensitive then "<redacted>" else Value);
      --  §4.6.H: params travel (name, env name, displayed value, expected
      --  type) in the fixed order (ctxt "error", D4 identity).
      Msg             : constant UTF_8 :=
        I18n_Calls.Tr_Template
          (Msgid   => "option '--{0}': environment variable '{1}' has the value '{2}', which is not of the type '{3}'",
           Ctxt    => "error",
           Params  =>
             [1 => I18n_Calls.To_Param (Argument_Name),
              2 => I18n_Calls.To_Param (Env_Name),
              3 => I18n_Calls.To_Param (Displayed_Value),
              4 => I18n_Calls.To_Param (Expected_Type)],
           Default =>
             "option '--"
             & Argument_Name
             & "': environment variable '"
             & Env_Name
             & "' has the value '"
             & Displayed_Value
             & "', which is not of the type '"
             & Expected_Type
             & "'");
   begin
      return Make_Error (Category => Invalid_Env_Value, Message => Msg, Command_Path => "", Arg_Name => Argument_Name);
   end Invalid_Env_Value_Error;

   function Missing_Required_With_Env_Hint_Error
     (Argument_Name : UTF_8; Is_Option : Boolean := False; Effective_Env_Name : UTF_8 := "") return CLI_Error
   is
      --  §4.6.H: split option/argument msgids plus the env-hint suffix —
      --  translated part-by-part (ctxt "error", D4 identity).
      Prefix : constant UTF_8 :=
        (if Is_Option
         then
           I18n_Calls.Tr_Template
             (Msgid   => "the option '--{0}' is required",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Argument_Name)],
              Default => "the option '--" & Argument_Name & "' is required")
         else
           I18n_Calls.Tr_Template
             (Msgid   => "the argument '{0}' is required",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Argument_Name)],
              Default => "the argument '" & Argument_Name & "' is required"));
      Hint   : constant UTF_8 :=
        (if Effective_Env_Name'Length > 0
         then
           I18n_Calls.Tr_Template
             (Msgid   => " (or set the environment variable '{0}')",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Effective_Env_Name)],
              Default => " (or set the environment variable '" & Effective_Env_Name & "')")
         else "");
   begin
      return
        Make_Error
          (Category     => Missing_Required_With_Env_Hint,
           Message      => Prefix & Hint,
           Command_Path => "",
           Arg_Name     => Argument_Name);
   end Missing_Required_With_Env_Hint_Error;

end Aclida.CLI.Errors;
