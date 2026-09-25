-------------------------------------------------------------------------------
--  aclida_docgen - Options: the tool's own command-line surface (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Strict argv validation per the tech spec section 4.7: unknown flags and
--  bare positionals are usage errors; --help always wins (even among other
--  invalid arguments); the resolved date is --date > SOURCE_DATE_EPOCH
--  (seconds since the epoch, UTC, an invalid value is a usage error) >
--  today (UTC).  No exceptions anywhere (Parse_Nonnegative_Integer and the
--  civil-calendar conversion avoid Integer'Value; the clock default uses
--  the UTC-shifted Ada.Calendar field extraction only).

with Ada.Calendar;
with Ada.Calendar.Formatting;

package body Aclida_Docgen.Options
  with SPARK_Mode => Off
is


   use Aclida_Docgen.Errors;

   --  ~66 years of epoch seconds; larger values exceed the reproducible
   --  date range and are rejected as usage errors (never silently cut).
   --  (Bounded by Natural's range; a Long_Integer widening would only
   --  invite silent 32/64-bit drift between backends.)
   Seconds_Cap : constant Natural := 2_100_000_000;

   ---------------------------------------------------------------------------
   --  Local helpers
   ---------------------------------------------------------------------------

   function Is_Digit (C : Character) return Boolean is
     (C in '0' .. '9');

   --  Non-padded decimal image.
   function Decimal_Image (N : Natural) return String is
      Reversed : String (1 .. 10) := [others => '0'];
      Tmp      : Natural          := N;
      Len      : Natural          := 0;
      Result   : String (1 .. 10);
   begin
      loop
         Len            := Len + 1;
         Reversed (Len) := Character'Val (Character'Pos ('0') + Tmp mod 10);
         Tmp            := Tmp / 10;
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
   function Parse_Nonnegative_Integer
     (Text : String; Value : out Natural) return Boolean
   is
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
      Yoe : constant Natural :=
        (Doe - Doe / 1_460 + Doe / 36_524 - Doe / 146_096) / 365;
      Y   : Natural := Yoe + Era * 400;
      Doy : constant Natural := Doe - (365 * Yoe + Yoe / 4 - Yoe / 100);
      Mp  : constant Natural := (5 * Doy + 2) / 153;
      D   : constant Natural := Doy - (153 * Mp + 2) / 5 + 1;
      M   : constant Natural := Mp + (if Mp < 10 then 3 else -9);
   begin
      if M <= 2 then
         Y := Y + 1;
      end if;
      return
        Padded_Image (Natural (Y mod 10_000))
        & "-" & Padded_Image (M) & "-" & Padded_Image (D);
   end Image_Of_Day_Number;

   --  Today's UTC date — the only wall-clock access of the option layer
   --  (spec External Effects note); never reads files or streams.
   function Today_Utc_Image return String is
      use Ada.Calendar;
      Now_UTC : constant Time     := Clock;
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
      return
        Padded_Image (Natural (Y))
        & "-" & Padded_Image (Natural (Mo))
        & "-" & Padded_Image (Natural (D));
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
      if Image (Image'First + 4) /= '-'
        or else Image (Image'First + 7) /= '-'
      then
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
        10 * (Character'Pos (Image (Image'First + 5)) - Character'Pos ('0'))
        + (Character'Pos (Image (Image'First + 6)) - Character'Pos ('0'));
      Day_Value :=
        10 * (Character'Pos (Image (Image'First + 8)) - Character'Pos ('0'))
        + (Character'Pos (Image (Image'First + 9)) - Character'Pos ('0'));
      return Month_Value in 1 .. 12 and then Day_Value in 1 .. 31;
   end Is_Well_Formed_Date;

   ---------------------------------------------------------------------------
   --  argv field parsing helpers
   ---------------------------------------------------------------------------

   function Usage_Failure (Msg : String) return Options_Results.Result is
      (Options_Results.Failure (Aclida_Docgen.Errors.Make_Error (K_Usage, Msg)));

   --  One SEE ALSO spec parsed from argv.  A bare NAME binds its section at
   --  END-OF-PARSE (a later --section still applies, FUNC-MAN-019); an
   --  explicit "(S)" is valid only for S in 1..9.
   type Parsed_Reference is record
      Name     : Unbounded_String;
      Section  : Section_Number := Default_Section;
      Explicit : Boolean        := False;
   end record;

   package Parsed_Ref_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Parsed_Reference);

   --  Parses NAME(S) images: bare non-empty name, or NAME + "(S)".
   function Parse_See_Also_Spec
     (Spec : String; Reference : out Parsed_Reference) return Boolean
   is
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
         Reference.Name     := To_Unbounded_String (Spec);
         Reference.Explicit := False;
         return True;
      end if;

      --  NAME(S): non-empty name, closing paren at the very end, digits
      --  inside, value within the 1..9 section domain.
      if Open_At = Spec'First or else Spec (Spec'Last) /= ')'
        or else Spec'Last <= Open_At
      then
         return False;
      end if;
      declare
         Section_Text : constant String := Spec (Open_At + 1 .. Spec'Last - 1);
         Section      : Natural         := 0;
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
            Section :=
              10 * Section
              + (Character'Pos (C) - Character'Pos ('0'));
         end loop;
         if Section not in 1 .. 9 then
            return False;                    --  "git(10)"
         end if;
         Reference.Name     := To_Unbounded_String (Spec (Spec'First
                                                           .. Open_At - 1));
         Reference.Section  := Section;
         Reference.Explicit := True;
         return True;
      end;
   end Parse_See_Also_Spec;

   --  One comma-separated field of a --no-section value.
   package Comma_Field_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Unbounded_String);

   --  Splits Text on ',' preserving empty fields.
   function Split_On_Comma (Text : String) return Comma_Field_Vectors.Vector
   is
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

   function Suppression_Slot
     (Name_Image : String; Slot : out Optional_Section) return Slot_Result
   is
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
      elsif Name_Image = "NAME" or else Name_Image = "SYNOPSIS"
        or else Name_Image = "DESCRIPTION" or else Name_Image = "OPTIONS"
      then
         return Slot_Mandatory_Rejected;
      else
         return Slot_Unknown;
      end if;
      return Slot_Known;
   end Suppression_Slot;

   ---------------------------------------------------------------------------
   --  Format selector image (REQ-MKDN-006)
   ---------------------------------------------------------------------------

   --  @relation(REQ-MKDN-006)
   function Format_Image (Format : Output_Format) return String is
     (case Format is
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
   function Parse
     (Arguments         : Argument_Array;
      Source_Date_Epoch : String := "") return Options_Results.Result
   is
      Result            : Tool_Options   := Tool_Options'(others => <>);
      Pending_Extras    : Parsed_Ref_Vectors.Vector;
      Man_Only_Used     : Boolean        := False;
   begin
      --  1. --help always wins: pre-emptive scan for the usage path (exit
      --     0) regardless of any other invalid argument.
      for Arg of Arguments loop
         if To_String (Arg) = "--help" then
            declare
               Help_Options : constant Tool_Options :=
                 Tool_Options'(Help_Requested => True, others => <>);
            begin
               return Options_Results.Ok (Help_Options);
            end;
         end if;
      end loop;

      --  2. Resolved date defaults: SOURCE_DATE_EPOCH (UTC) wins over
      --     "today (UTC)"; an explicit --date (step 3) wins over both.
      --     The epoch policy input is validated FIRST (determinism
      --     contract, section 4.5: an invalid value is a usage error even
      --     when --date would override it — a silent fallback would break
      --     reproducibility).
      declare
         Epoch_Days : Natural := 0;
      begin
         if Source_Date_Epoch'Length > 0 then
            declare
               Seconds : Natural := 0;
            begin
               if not Parse_Nonnegative_Integer (Source_Date_Epoch, Seconds)
               then
                  return Usage_Failure ("invalid SOURCE_DATE_EPOCH value");
               end if;
               if Seconds > Seconds_Cap then
                  return Usage_Failure ("SOURCE_DATE_EPOCH out of range");
               end if;
               Epoch_Days := Seconds / 86_400;
            end;
            Result.Resolved_Date :=
              To_Unbounded_String (Image_Of_Day_Number (Epoch_Days));
         else
            Result.Resolved_Date := To_Unbounded_String (Today_Utc_Image);
         end if;
      end;

      --  3. Token walk (flags consume their next token as the value,
      --     whatever its spelling; unknown flags and bare positionals are
      --     usage errors).
      declare
         Index : Natural := Arguments'First;
      begin
         while Arguments'Length > 0 and then Index <= Arguments'Last loop
            declare
               Token : constant String := To_String (Arguments (Index));
            begin
               if Token = "--output-dir" then
                  if Index >= Arguments'Last then
                     return
                       Usage_Failure
                         ("--output-dir requires a value");
                  end if;
                  Result.Output_Directory := Arguments (Index + 1);
                  Index                   := Index + 2;

               elsif Token = "--input" then
                  if Index >= Arguments'Last then
                     return Usage_Failure ("--input requires a value");
                  end if;
                  Result.Input_Path := Arguments (Index + 1);
                  Index             := Index + 2;

               elsif Token = "--format" then
                  if Index >= Arguments'Last then
                     return Usage_Failure ("--format requires a value");
                  end if;
                  declare
                     Value_Img : constant String :=
                       To_String (Arguments (Index + 1));
                  begin
                     if Value_Img = "man" then
                        Result.Format := Format_Man;
                     elsif Value_Img = "markdown" then
                        Result.Format := Format_Markdown;
                     else
                        return
                          Usage_Failure
                            ("--format must be man or markdown: " & Value_Img);
                     end if;
                  end;
                  Index := Index + 2;

               elsif Token = "--section" then
                  if Index >= Arguments'Last then
                     return Usage_Failure ("--section requires a value");
                  end if;
                  declare
                     Value_Img : constant String :=
                       To_String (Arguments (Index + 1));
                     Section_Value : Natural := 0;
                  begin
                     if not Parse_Nonnegative_Integer
                             (Value_Img, Section_Value)
                       or else Section_Value < 1
                       or else Section_Value > 9
                     then
                        return
                          Usage_Failure
                            ("--section must be an integer 1..9: "
                             & Value_Img);
                     end if;
                     Result.Section := Section_Value;
                  end;
                  Man_Only_Used := True;
                  Index := Index + 2;

               elsif Token = "--separator" then
                  if Index >= Arguments'Last then
                     return Usage_Failure ("--separator requires a value");
                  end if;
                  declare
                     Value_Img : constant String :=
                       To_String (Arguments (Index + 1));
                  begin
                     if not Is_Well_Formed_Separator (Value_Img) then
                        return
                          Usage_Failure
                            ("--separator must be 1..4 printable"
                             & " characters excluding / . \ SP and"
                             & " controls: " & Value_Img);
                     end if;
                     Result.Separator := To_Unbounded_String (Value_Img);
                  end;
                  Index := Index + 2;

               elsif Token = "--title" or else Token = "--source"
                 or else Token = "--manual"
               then
                  if Index >= Arguments'Last then
                     return Usage_Failure (Token & " requires a value");
                  end if;
                  if Token = "--title" then
                     Result.Title_Override := Arguments (Index + 1);
                  elsif Token = "--source" then
                     Result.Source_Override := Arguments (Index + 1);
                  else
                     Result.Manual_Override := Arguments (Index + 1);
                  end if;
                  Man_Only_Used := True;
                  Index := Index + 2;

               elsif Token = "--date" then
                  if Index >= Arguments'Last then
                     return Usage_Failure ("--date requires a value");
                  end if;
                  declare
                     Value_Img : constant String :=
                       To_String (Arguments (Index + 1));
                  begin
                     if not Is_Well_Formed_Date (Value_Img) then
                        return
                          Usage_Failure
                            ("--date must be YYYY-MM-DD: " & Value_Img);
                     end if;
                     Result.Resolved_Date := To_Unbounded_String (Value_Img);
                  end;
                  Index := Index + 2;

               elsif Token = "--see-also" then
                  if Index >= Arguments'Last then
                     return Usage_Failure ("--see-also requires a value");
                  end if;
                  declare
                     New_Reference : Parsed_Reference;
                  begin
                     if not Parse_See_Also_Spec
                             (To_String (Arguments (Index + 1)), New_Reference)
                     then
                        return
                          Usage_Failure
                            ("--see-also expects NAME or NAME(S), S in 1..9: "
                             & To_String (Arguments (Index + 1)));
                     end if;
                     Pending_Extras.Append (New_Reference);
                  end;
                  Man_Only_Used := True;
                  Index := Index + 2;

               elsif Token = "--no-section" then
                  if Index >= Arguments'Last then
                     return Usage_Failure ("--no-section requires a value");
                  end if;
                  declare
                     Value_Img : constant String :=
                       To_String (Arguments (Index + 1));
                     Fields : constant Comma_Field_Vectors.Vector :=
                       Split_On_Comma (Value_Img);
                  begin
                     for Field_It of Fields loop
                        declare
                           Name_Img : constant String := To_String (Field_It);
                           Slot     : Optional_Section;
                        begin
                           case Suppression_Slot (Name_Img, Slot) is
                              when Slot_Known =>
                                 Result.Suppress_Section (Slot) := True;
                              when Slot_Mandatory_Rejected =>
                                 return
                                   Usage_Failure
                                     ("--no-section cannot suppress the"
                                      & " mandatory section " & Name_Img);
                              when Slot_Unknown =>
                                 return
                                   Usage_Failure
                                     ("--no-section: unknown section name "
                                      & Name_Img);
                           end case;
                        end;
                     end loop;
                  end;
                  Man_Only_Used := True;
                  Index := Index + 2;

               elsif Token = "--verbose" then
                  Result.Verbose := True;
                  Index          := Index + 1;

               elsif Token'Length >= 2
                 and then Token (Token'First .. Token'First + 1) = "--"
               then
                  return Usage_Failure ("unknown flag " & Token);

               else
                  return Usage_Failure ("unexpected positional " & Token);
               end if;
            end;
         end loop;
      end;

      --  4. Required output directory.
      if Length (Result.Output_Directory) = 0 then
         return Usage_Failure ("missing required --output-dir");
      end if;

      --  4b. Man-only flags are rejected under --format markdown (REQ-MKDN-006):
      --      the rejection is explicit and order-independent (a later --format
      --      still sees an earlier --section), never a silent no-op.
      if Result.Format = Format_Markdown and then Man_Only_Used then
         return
           Usage_Failure
             ("man-only flags (--section, --title, --source, --manual,"
              & " --see-also, --no-section) are not valid with"
              & " --format markdown");
      end if;

      --  5. Bare-name SEE ALSO extras bind to the FINAL --section of the
      --     run; duplicates collapse by name+section (first occurrence,
      --     argument order preserved, FUNC-MAN-019).
      declare
         Resolved : Page_Reference;
      begin
         for Pending_Ref of Pending_Extras loop
            Resolved         := (Name => Pending_Ref.Name, others => <>);
            Resolved.Section :=
              (if Pending_Ref.Explicit
               then Pending_Ref.Section
               else Result.Section);
            declare
               Duplicate : Boolean := False;
            begin
               for Kept of Result.See_Also_Extras loop
                  if Kept.Name = Resolved.Name
                    and then Kept.Section = Resolved.Section
                  then
                     Duplicate := True;
                  end if;
               end loop;
               if not Duplicate then
                  Result.See_Also_Extras.Append (Resolved);
               end if;
            end;
         end loop;
      end;

      return Options_Results.Ok (Result);
   end Parse;

   ---------------------------------------------------------------------------
   --  Usage text
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-003)
   --  @relation(REQ-MKDN-006)
   function Usage_Text return String is
   begin
      return
        "usage: aclida-doc [options]" & ASCII.LF
        & ASCII.LF
        & "  --format FORMAT      output format: man | markdown"
        & " (default: man)" & ASCII.LF
        & "  --output-dir DIR     (REQUIRED) directory for generated pages"
        & " (created if missing)" & ASCII.LF
        & "  --input FILE         read the dump from FILE instead of"
        & " standard input" & ASCII.LF
        & "  --separator S        filename/reference separator"
        & " (default: ""-"")" & ASCII.LF
        & "  --date YYYY-MM-DD    reproducibility date (man .TH date;"
        & " accepted but unused by markdown)" & ASCII.LF
        & "  --verbose            surface unknown-member /"
        & " tolerated-content warnings" & ASCII.LF
        & "  --help               usage text (exit 0)" & ASCII.LF
        & ASCII.LF
        & "  man-only (rejected under --format markdown):" & ASCII.LF
        & "  --section N          man section 1..9 (default: 1)" & ASCII.LF
        & "  --title T            override the .TH title on the root page"
        & ASCII.LF
        & "  --source S           override .TH source (default:"
        & " ""<title> <version>"")" & ASCII.LF
        & "  --manual M           override .TH manual (default:"
        & " ""<title>"")" & ASCII.LF
        & "  --see-also NAME(S)   caller-supplied SEE ALSO entry,"
        & " repeatable (omitted section binds to --section)" & ASCII.LF
        & "  --no-section NAME    suppress one optional section;"
        & " repeatable / comma-separated:" & ASCII.LF
        & "                       ENVIRONMENT, EXAMPLES, EXIT_STATUS,"
        & " SEE_ALSO, AUTHORS, SUBCOMMANDS" & ASCII.LF
        & "                       (mandatory sections rejected ->"
        & " usage error)" & ASCII.LF;
   end Usage_Text;

end Aclida_Docgen.Options;
