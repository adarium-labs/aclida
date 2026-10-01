-------------------------------------------------------------------------------
--  aclida_docgen - Options: the tool's own command-line surface (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  One parse run ON TOP OF THE ACLIDA CLI LIBRARY ITSELF (dogfooding,
--  ADR-0028): the argv token walk, flag matching, typed option binding
--  (enum --format, integer --section 1..9, boolean --verbose) and the
--  --help / unknown-flag diagnostics are the framework's (driven through
--  Aclida_Docgen.Command); interpretation failures print the framework's
--  own diagnostic and surface here as a non-zero run exit.
--
--  This body keeps the semantic layer NOT expressible as typed options:
--
--    * --help always wins (pre-emptive scan, exit 0 even among invalid
--      arguments);
--    * an EMPTY argv is a usage error;
--    * --output-dir is required when the run completed;
--    * the man-only flags are rejected under --format markdown (explicit,
--      order-independent);
--    * separator = 1..4 printable-ASCII chars excluding '/' '.' '\' ' '
--      and controls (charset beyond value-typed domains);
--    * --date must be structurally YYYY-MM-DD;
--    * the resolved date is --date > SOURCE_DATE_EPOCH (seconds, UTC,
--      invalid = usage error even when overridden) > today (UTC);
--    * --see-also parses NAME or NAME(S) and binds bare names to the FINAL
--      --section of the run, deduplicated by name+section;
--    * --no-section is repeatable and comma-separated; mandatory sections
--      rejected at parse time.
--
--  Every failure is a Result Failure (Kind K_Usage); no exceptions
--  anywhere (Parse_Nonnegative_Integer and the civil-calendar conversion
--  avoid Integer'Value; the clock default uses the UTC-shifted
--  Ada.Calendar field extraction only).

with Ada.Calendar;
with Ada.Calendar.Formatting;

with String_Types;

with Aclida.Containers.String_Vectors;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Diagnostics.Rendering;
with Aclida.CLI.Types;
with Aclida.CLI.Commands.Root_Command;

with Aclida_Docgen.Command;

package body Aclida_Docgen.Options
  with SPARK_Mode => Off
is

   use Aclida_Docgen.Errors;

   --  Render "/=" and "=" (and the rest of the equality operators) directly
   --  visible for the framework exit-code subtype.
   use type Aclida.CLI.Commands.Root_Command.Exit_Code;
   use type Aclida_Docgen.Defaults.Output_Format;

   --  ~66 years of epoch seconds; larger values exceed the reproducible
   --  date range and are rejected as usage errors (never silently cut).
   --  (Bounded by Natural's range; a Long_Integer widening would only
   --  invite silent 32/64-bit drift between backends.)
   Seconds_Cap : constant Natural := 2_100_000_000;

   ---------------------------------------------------------------------------
   --  Local helpers
   ---------------------------------------------------------------------------

   function Is_Digit (C : Character) return Boolean
   is (C in '0' .. '9');

   --  Non-padded decimal image.
   function Decimal_Image (N : Natural) return String is
      Reversed : String (1 .. 10) := [others => '0'];
      Tmp      : Natural := N;
      Len      : Natural := 0;
      Result   : String (1 .. 10);
   begin
      loop
         Len := Len + 1;
         Reversed (Len) := Character'Val (Character'Pos ('0') + Tmp mod 10);
         Tmp := Tmp / 10;
         exit when Tmp = 0;
      end loop;
      for J in 1 .. Len loop
         Result (J) := Reversed (Len - J + 1);
      end loop;
      return Result (1 .. Len);
   end Decimal_Image;

   --  Zero-padded two-digit image.
   function Padded_Image (N : Natural) return String is
   begin
      if N < 10 then
         return "0" & Decimal_Image (N);
      end if;
      return Decimal_Image (N);
   end Padded_Image;

   --  Strict non-negative integer parse WITHOUT Integer'Value (no
   --  exceptions): empty or non-digit text is rejected; accumulation
   --  saturates at Seconds_Cap so oversized values are range-rejected
   --  afterwards instead of wrapping.
   function Parse_Nonnegative_Integer (Text : String; Value : out Natural) return Boolean is
      Acc : Natural := 0;
   begin
      Value := 0;
      if Text'Length = 0 then
         return False;
      end if;
      for C of Text loop
         if not Is_Digit (C) then
            return False;
         end if;
         --  Saturation one digit ahead of Natural's overflow edge: any
         --  further growth exceeds 2.1e9 and is range-rejected below.
         if Acc >= 200_000_000 then
            Acc := Seconds_Cap;
         else
            Acc := Acc * 10 + (Character'Pos (C) - Character'Pos ('0'));
            if Acc > Seconds_Cap then
               Acc := Seconds_Cap;
            end if;
         end if;
      end loop;
      Value := Acc;
      return True;
   end Parse_Nonnegative_Integer;

   --  Standard civil-calendar inverse: day count since 1970-01-01 UTC ->
   --  "YYYY-MM-DD".  Pure integer arithmetic; no exceptions possible.  The
   --  caller bounds the day count to the representable range.
   function Image_Of_Day_Number (Days : Natural) return String is
      Z   : constant Natural := Days + 719_468;
      Era : constant Natural := Z / 146_097;
      Doe : constant Natural := Z - Era * 146_097;
      Yoe : constant Natural := (Doe - Doe / 1_460 + Doe / 36_524 - Doe / 146_096) / 365;
      Y   : Natural := Yoe + Era * 400;
      Doy : constant Natural := Doe - (365 * Yoe + Yoe / 4 - Yoe / 100);
      Mp  : constant Natural := (5 * Doy + 2) / 153;
      D   : constant Natural := Doy - (153 * Mp + 2) / 5 + 1;
      M   : constant Natural := Mp + (if Mp < 10 then 3 else -9);
   begin
      if M <= 2 then
         Y := Y + 1;
      end if;
      return Padded_Image (Natural (Y mod 10_000)) & "-" & Padded_Image (M) & "-" & Padded_Image (D);
   end Image_Of_Day_Number;

   --  Today's UTC date — the only wall-clock access of the option layer
   --  (spec External Effects note); never reads files or streams.
   function Today_Utc_Image return String is
      use Ada.Calendar;
      Now_UTC : constant Time := Clock;
      Y       : Year_Number;
      Mo      : Month_Number;
      D       : Day_Number;
      H       : Formatting.Hour_Number;
      Mi      : Formatting.Minute_Number;
      S       : Formatting.Second_Number;
      Sub     : Day_Duration;
      Leap    : Boolean;
      pragma Unreferenced (H, Mi, S, Sub, Leap);
   begin
      Formatting.Split (Now_UTC, Y, Mo, D, H, Mi, S, Sub, Leap, 0);
      return Padded_Image (Natural (Y)) & "-" & Padded_Image (Natural (Mo)) & "-" & Padded_Image (Natural (D));
   end Today_Utc_Image;

   ---------------------------------------------------------------------------
   --  Spec-level validation helpers
   ---------------------------------------------------------------------------

   --  1..4 characters in 0x21..0x7E excluding '/' '.' '\' and ' '.
   function Is_Well_Formed_Separator (Separator : String) return Boolean is
   begin
      if Separator'Length not in 1 .. 4 then
         return False;
      end if;
      for C of Separator loop
         if C < '!' or else C > '~' then
            return False;
         end if;
         if C = '/' or else C = '.' or else C = '\' or else C = ' ' then
            return False;
         end if;
      end loop;
      return True;
   end Is_Well_Formed_Separator;

   --  Structural "YYYY-MM-DD": digits in digit fields, hyphens at the
   --  fixed separators, month 01..12, day 01..31 (shape only; calendar
   --  exactness is the SOURCE_DATE_EPOCH conversion path's concern).
   function Is_Well_Formed_Date (Image : String) return Boolean is
      Month_Value : Natural := 0;
      Day_Value   : Natural := 0;
   begin
      if Image'Length /= 10 then
         return False;
      end if;
      for I in Image'First .. Image'First + 3 loop
         if not Is_Digit (Image (I)) then
            return False;
         end if;
      end loop;
      if Image (Image'First + 4) /= '-' or else Image (Image'First + 7) /= '-' then
         return False;
      end if;
      if not (Is_Digit (Image (Image'First + 5))
              and then Is_Digit (Image (Image'First + 6))
              and then Is_Digit (Image (Image'First + 8))
              and then Is_Digit (Image (Image'First + 9)))
      then
         return False;
      end if;
      Month_Value :=
        10
        * (Character'Pos (Image (Image'First + 5)) - Character'Pos ('0'))
        + (Character'Pos (Image (Image'First + 6)) - Character'Pos ('0'));
      Day_Value :=
        10
        * (Character'Pos (Image (Image'First + 8)) - Character'Pos ('0'))
        + (Character'Pos (Image (Image'First + 9)) - Character'Pos ('0'));
      return Month_Value in 1 .. 12 and then Day_Value in 1 .. 31;
   end Is_Well_Formed_Date;

   ---------------------------------------------------------------------------
   --  Semantic parsing helpers
   ---------------------------------------------------------------------------

   function Usage_Failure (Msg : String) return Options_Results.Result
   is (Options_Results.Failure (Make_Error (K_Usage, Msg)));

   --  One SEE ALSO spec parsed from a bound --see-also occurrence.  A bare
   --  NAME binds its section at END-OF-PARSE (a later --section still
   --  applies, FUNC-MAN-019); an explicit "(S)" is valid only for S in
   --  1..9.
   type Parsed_Reference is record
      Name     : Unbounded_String;
      Section  : Section_Number := Default_Section;
      Explicit : Boolean := False;
   end record;

   package Parsed_Ref_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Parsed_Reference);

   --  Parses NAME(S) images: bare non-empty name, or NAME + "(S)".
   function Parse_See_Also_Spec (Spec : String; Reference : out Parsed_Reference) return Boolean is
      Open_At : Natural := 0;
   begin
      if Spec'Length = 0 then
         return False;
      end if;
      for I in Spec'Range loop
         if Spec (I) = '(' then
            Open_At := I;
            exit;
         end if;
      end loop;

      if Open_At = 0 then
         --  Bare name: section resolved at end-of-parse.
         Reference.Name := To_Unbounded_String (Spec);
         Reference.Explicit := False;
         return True;
      end if;

      --  NAME(S): non-empty name, closing paren at the very end, digits
      --  inside, value within the 1..9 section domain.
      if Open_At = Spec'First or else Spec (Spec'Last) /= ')' or else Spec'Last <= Open_At then
         return False;
      end if;
      declare
         Section_Text : constant String := Spec (Open_At + 1 .. Spec'Last - 1);
         Section      : Natural := 0;
      begin
         if Section_Text'Length = 0 then
            return False;                    --  "git()"

         end if;
         for C of Section_Text loop
            if not Is_Digit (C) then
               return False;                 --  "git(1x)"

            end if;
         end loop;
         for C of Section_Text loop
            Section := 10 * Section + (Character'Pos (C) - Character'Pos ('0'));
         end loop;
         if Section not in 1 .. 9 then
            return False;                    --  "git(10)"

         end if;
         Reference.Name := To_Unbounded_String (Spec (Spec'First .. Open_At - 1));
         Reference.Section := Section;
         Reference.Explicit := True;
         return True;
      end;
   end Parse_See_Also_Spec;

   --  One comma-separated field of a --no-section value.
   package Comma_Field_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Unbounded_String);

   --  Splits Text on ',' preserving empty fields.
   function Split_On_Comma (Text : String) return Comma_Field_Vectors.Vector is
      Fields : Comma_Field_Vectors.Vector;
      Tail   : Unbounded_String := Null_Unbounded_String;
   begin
      for C of Text loop
         if C = ',' then
            Fields.Append (Tail);
            Tail := Null_Unbounded_String;
         else
            Append (Tail, C);
         end if;
      end loop;
      Fields.Append (Tail);
      return Fields;
   end Split_On_Comma;

   --  Slot resolution of one --no-section field name.  Mandatory section
   --  names and unknown names are distinct failure causes (both usage
   --  errors, FUNC-MAN-023).
   type Slot_Result is (Slot_Known, Slot_Mandatory_Rejected, Slot_Unknown);

   function Suppression_Slot (Name_Image : String; Slot : out Optional_Section) return Slot_Result is
   begin
      if Name_Image = "ENVIRONMENT" then
         Slot := Sec_Environment;
      elsif Name_Image = "EXAMPLES" then
         Slot := Sec_Examples;
      elsif Name_Image = "EXIT_STATUS" then
         Slot := Sec_Exit_Status;
      elsif Name_Image = "SEE_ALSO" then
         Slot := Sec_See_Also;
      elsif Name_Image = "AUTHORS" then
         Slot := Sec_Authors;
      elsif Name_Image = "SUBCOMMANDS" then
         Slot := Sec_Subcommands;
      elsif Name_Image = "NAME"
        or else Name_Image = "SYNOPSIS"
        or else Name_Image = "DESCRIPTION"
        or else Name_Image = "OPTIONS"
      then
         return Slot_Mandatory_Rejected;
      else
         return Slot_Unknown;
      end if;
      return Slot_Known;
   end Suppression_Slot;

   ---------------------------------------------------------------------------
   --  Value checks run by the framework (ADR-0030): a rejected value is a
   --  diagnostic on its token, in the style of the framework messages.
   ---------------------------------------------------------------------------

   function Failure (Text : String) return Aclida.CLI.Types.Validation_Result
   is (Aclida.CLI.Types.Validation_Failure (String_Types.Get_Value (String_Types.From_UTF_8 (Text))));

   function Check_Date (Value : String_Types.String_Type) return Aclida.CLI.Types.Validation_Result
   is (if Is_Well_Formed_Date (String_Types.To_UTF_8 (Value))
       then Aclida.CLI.Types.Validation_Success
       else Failure ("the date must have the form YYYY-MM-DD"));

   function Check_Separator (Value : String_Types.String_Type) return Aclida.CLI.Types.Validation_Result
   is (if Is_Well_Formed_Separator (String_Types.To_UTF_8 (Value))
       then Aclida.CLI.Types.Validation_Success
       else Failure ("the separator must have 1 to 4 printable characters, without '/', '.', '\' or a space"));

   function Check_See_Also (Value : String_Types.String_Type) return Aclida.CLI.Types.Validation_Result is
      Reference : Parsed_Reference;
   begin
      if Parse_See_Also_Spec (String_Types.To_UTF_8 (Value), Reference) then
         return Aclida.CLI.Types.Validation_Success;
      end if;
      return Failure ("a reference must have the form NAME or NAME(S), with S from 1 to 9");
   end Check_See_Also;

   function Check_No_Section (Value : String_Types.String_Type) return Aclida.CLI.Types.Validation_Result is
   begin
      for Field_It of Split_On_Comma (String_Types.To_UTF_8 (Value)) loop
         declare
            Name_Img : constant String := To_String (Field_It);
            Slot     : Optional_Section;
         begin
            case Suppression_Slot (Name_Img, Slot) is
               when Slot_Known              =>
                  null;

               when Slot_Mandatory_Rejected =>
                  return Failure ("the section '" & Name_Img & "' cannot be suppressed");

               when Slot_Unknown            =>
                  return Failure ("unknown section name '" & Name_Img & "'");
            end case;
         end;
      end loop;
      return Aclida.CLI.Types.Validation_Success;
   end Check_No_Section;

   ---------------------------------------------------------------------------
   --  Format selector image (REQ-MKDN-006)
   ---------------------------------------------------------------------------

   --  @relation(REQ-MKDN-006)
   function Format_Image (Format : Output_Format) return String
   is (case Format is
         when Format_Man      => "man",
         when Format_Markdown => "markdown");

   ---------------------------------------------------------------------------
   --  Parse
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-003)
   --  @relation(FUNC-MAN-009)
   --  @relation(FUNC-MAN-011)
   --  @relation(FUNC-MAN-012)
   --  @relation(FUNC-MAN-019)
   --  @relation(FUNC-MAN-021)
   --  @relation(FUNC-MAN-023)
   --  @relation(FUNC-MKDN-003)
   --  @relation(REQ-MKDN-006)
   function Parse (Arguments : Argument_Array; Source_Date_Epoch : String := "") return Options_Results.Result is
      Result         : Tool_Options := Tool_Options'(others => <>);
      Pending_Extras : Parsed_Ref_Vectors.Vector;
   begin
      --  1. --help always wins: pre-emptive scan for the usage path (exit
      --     0) regardless of any other invalid argument.
      for Arg of Arguments loop
         if To_String (Arg) = "--help" then
            declare
               Help_Options : constant Tool_Options := Tool_Options'(Help_Requested => True, others => <>);
            begin
               return Options_Results.Ok (Help_Options);
            end;
         end if;
      end loop;

      --  2. Resolved date base: SOURCE_DATE_EPOCH (UTC) is validated
      --     FIRST — even when an explicit --date would override it —
      --     because a silent fallback would break reproducibility
      --     (determinism contract, section 4.5).  The explicit --date
      --     (below) wins over the epoch, which wins over "today (UTC)".
      declare
         Epoch_Seconds : Natural := 0;
         Epoch_Days    : Natural;
         Epoch_Set     : constant Boolean := Source_Date_Epoch'Length > 0;
         Epoch_Image   : String (1 .. 10) := [others => '0'];
      begin
         if Epoch_Set then
            if not Parse_Nonnegative_Integer (Source_Date_Epoch, Epoch_Seconds) then
               return Usage_Failure ("the value of the environment variable 'SOURCE_DATE_EPOCH' is not a number");
            end if;
            if Epoch_Seconds > Seconds_Cap then
               return Usage_Failure ("the value of the environment variable 'SOURCE_DATE_EPOCH' is too large");
            end if;
            Epoch_Days := Epoch_Seconds / 86_400;
            Epoch_Image := Image_Of_Day_Number (Epoch_Days);
            Result.Resolved_Date := To_Unbounded_String (Epoch_Image);
         else
            Result.Resolved_Date := To_Unbounded_String (Today_Utc_Image);
         end if;
      end;

      --  3. An EMPTY argv goes through the framework too: --output-dir is a
      --     required option, reported as a framework diagnostic.

      --  4. Token walk on the framework machinery: marshal argv, allocate
      --     a fresh command, dispatch.  Interpretation errors print their
      --     own framework diagnostic; the tool exit contract is recreated
      --     below (0 ok / 1 usage / 2 invalid dump / 3 I-O).
      declare
         --  Bounded vector: size it to argv (the default capacity is 10,
         --  which a real invocation easily exceeds).
         Marshal : Aclida.Containers.String_Vectors.Vector :=
           Aclida.Containers.String_Vectors.Empty_Vector
             (Aclida.Containers.String_Vectors.Capacity_Range (Natural'Max (1, Arguments'Length)));
      begin
         --  argv bytes are UTF-8: decode them (To_String_Type would read
         --  them as Latin-1 on the wide backends and double-encode every
         --  non-ASCII path or title on the way back out).
         for Index in Arguments'Range loop
            declare
               Decoded : constant String_Types.UTF_8_Decode_Result :=
                 String_Types.From_UTF_8 (To_String (Arguments (Index)));
            begin
               if not String_Types.Is_Ok (Decoded) then
                  return
                    Usage_Failure
                      ("the argument"
                       & Positive'Image (Index - Arguments'First + 1)
                       & " of the command line is not valid UTF-8");
               end if;
               Aclida.Containers.String_Vectors.Append (Marshal, String_Types.Get_Value (Decoded));
            end;
         end loop;
         Command.New_Run;
         Command.Set_Value_Checks
           (Date       => Check_Date'Access,
            Separator  => Check_Separator'Access,
            See_Also   => Check_See_Also'Access,
            No_Section => Check_No_Section'Access);
         Command.Run_Parse (Marshal);
      end;

      --  5. A framework usage error is a usage error (its diagnostic has
      --      been printed; no message is re-emitted here).  Exit-code
      --      mapping: the tool's (0/1/2/3) mapping belongs to main.
      if Command.Exit_Status /= Command.Status_Success then
         return Usage_Failure ("");
      end if;

      --  6. A framework early exit (-h, --version/-V, the help / version /
      --     completion subcommands) has already written its output: report
      --     it so main exits 0 WITHOUT printing anything more.
      if not Command.Handler_Did_Run then
         declare
            Exit_Options : constant Tool_Options := Tool_Options'(Early_Exit => True, others => <>);
         begin
            return Options_Results.Ok (Exit_Options);
         end;
      end if;

      --  7. Semantic mapping of the bound values.  The framework already
      --     checked them: --output-dir is required, the man-only options are
      --     rejected with --format markdown (a rule), and the value checks
      --     of Set_Value_Checks passed.
      Result.Format := Command.Format_Value;
      Result.Section := Section_Number (Command.Section_Value);
      Result.Verbose := Command.Verbose_Value;
      Result.Output_Directory := To_Unbounded_String (Command.Output_Dir_Value);

      if Command.Input_Path_Bound then
         Result.Input_Path := To_Unbounded_String (Command.Input_Path_Value);
      end if;

      --  .TH overrides carried through as-is (FUNC-MAN-012); their
      --  derivation defaults are the renderer's concern.
      if Command.Title_Bound then
         Result.Title_Override := To_Unbounded_String (Command.Title_Value);
      end if;

      if Command.Source_Bound then
         Result.Source_Override := To_Unbounded_String (Command.Source_Value);
      end if;

      if Command.Manual_Bound then
         Result.Manual_Override := To_Unbounded_String (Command.Manual_Value);
      end if;

      if Command.Separator_Bound then
         Result.Separator := To_Unbounded_String (Command.Separator_Value);
      end if;

      --  7b. Explicit --date (checked by Check_Date) wins over the epoch base.
      if Command.Date_Bound then
         Result.Resolved_Date := To_Unbounded_String (Command.Date_Value);
      end if;

      --  8. SEE ALSO extras: NAME(S) parse, final-section binding of bare
      --     names, dedup by name+section (first occurrence, argument order
      --     preserved, FUNC-MAN-019).
      for I in 1 .. Command.See_Also_Count loop
         declare
            New_Reference : Parsed_Reference;
         begin
            --  Check_See_Also accepted every value.
            if Parse_See_Also_Spec (Command.See_Also_Value_At (I), New_Reference) then
               Pending_Extras.Append (New_Reference);
            end if;
         end;
      end loop;

      declare
         Resolved : Page_Reference;
         Found    : Boolean := False;
      begin
         for Pending_Ref of Pending_Extras loop
            Resolved := (Name => Pending_Ref.Name, others => <>);
            Resolved.Section := (if Pending_Ref.Explicit then Pending_Ref.Section else Result.Section);
            Found := False;
            for Kept of Result.See_Also_Extras loop
               if Kept.Name = Resolved.Name and then Kept.Section = Resolved.Section then
                  Found := True;
               end if;
            end loop;
            if not Found then
               Result.See_Also_Extras.Append (Resolved);
            end if;
         end loop;
      end;

      --  9. Optional man section suppressions (comma-split already done by
      --     the multi bound occurrences).
      for I in 1 .. Command.No_Section_Count loop
         declare
            Fields : constant Comma_Field_Vectors.Vector := Split_On_Comma (Command.No_Section_Value_At (I));
         begin
            for Field_It of Fields loop
               declare
                  Name_Img : constant String := To_String (Field_It);
                  Slot     : Optional_Section;
               begin
                  --  Check_No_Section rejected the other names.
                  if Suppression_Slot (Name_Img, Slot) = Slot_Known then
                     Result.Suppress_Section (Slot) := True;
                  end if;
               end;
            end loop;
         end;
      end loop;

      return Options_Results.Ok (Result);
   end Parse;

   ---------------------------------------------------------------------------
   --  Usage text
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-003)
   --  @relation(REQ-MKDN-006)
   function Usage_Text return String is
      Framework : constant String_Types.String_Type := Aclida_Docgen.Command.Generate_Help;
   begin
      return String_Types.To_UTF_8 (Framework);
   end Usage_Text;

   ---------------------------------------------------------------------------
   --  Diagnostics of the tool (ADR-0030)
   ---------------------------------------------------------------------------

   function Text (S : String) return String_Types.String_Type
   is (String_Types.Get_Value (String_Types.From_UTF_8 (S)));

   procedure Report_Error (E : Error_Record) is
      Message : constant String := Message_Image (E);
      Path    : constant String := Path_Image (E);
   begin
      if Message'Length = 0 then
         return;
      end if;
      declare
         D : Aclida.CLI.Diagnostics.Diagnostic := Aclida.CLI.Diagnostics.Error ("docgen-error", Text (Message));
      begin
         if Path'Length > 0 then
            Aclida.CLI.Diagnostics.Add_Note
              (D,
               Text
                 (if E.Kind = K_Invalid_Dump
                  then "the error is at '" & Path & "' in the dump"
                  else "the path is '" & Path & "'"));
         end if;
         Aclida.CLI.Diagnostics.Rendering.Emit_On_Stderr (D);
      end;
   end Report_Error;

   procedure Report_Warning (Message : String) is
   begin
      Aclida.CLI.Diagnostics.Rendering.Emit_On_Stderr
        (Aclida.CLI.Diagnostics.Warning ("docgen-warning", Text (Message)));
   end Report_Warning;

end Aclida_Docgen.Options;
