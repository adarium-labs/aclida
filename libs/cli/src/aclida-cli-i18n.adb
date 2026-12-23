-------------------------------------------------------------------------------
--  Aclida.CLI.I18n - gettext-Friendly Translation Seam and Locale Metadata
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Body of the translation seam (ADR-0027).  The consultation contract is
--  implemented in Translate: identity when no callback is active
--  (byte-identical default, FUNC-I18N-003); an installed callback's
--  result is returned verbatim — the framework never formats,
--  interpolates, or selects plural forms (FUNC-I18N-004).
--
--  Locale metadata: Normalize_Locale is the pure, SPARK-provable primary
--  language subtag rule; Detect_Locale reads the process environment
--  exclusively through Aclida.CLI.Env_Text (the
--  Completion.Shells.Detect bridge — NEVER Ada.Environment_Variables) in
--  LC_ALL > LC_MESSAGES > LANG precedence, lazily cached after the first
--  query (FUNC-I18N-002).
--
--  Requirements Implementation:
--    @relation(FUNC-I18N-001)
--    @relation(FUNC-I18N-002)
--    @relation(FUNC-I18N-003)
--    @relation(FUNC-I18N-004)

with Aclida.CLI.Boundary_Cuts;
with Aclida.CLI.Env_Text;
with Aclida.OS_Ingress;
with Aclida.UTF_8_Storage;
with Aclida.CLI.Ingress;

package body Aclida.CLI.I18n is

   package Storage renames Aclida.UTF_8_Storage;
   package Cuts renames Aclida.CLI.Boundary_Cuts;

   --  Active-seam package state (process-wide; single-rooted architecture,
   --  Current_Root precedent).  Not thread-safe by design.
   Active_Translator : Translation_Func := null;
   Active_Locale     : Storage.Stored_String := Storage.To_Stored ("");

   --  gettext "untranslated" markers (lowercase c/posix accepted, tech-spec
   --  i18n.md §4.3): compared with ASCII letters folded to lowercase.
   C_Locale         : constant String := "c";
   C_Dot_Prefix     : constant String := "c.";
   Posix_Locale     : constant String := "posix";
   Posix_Dot_Prefix : constant String := "posix.";

   --  Lazy detection cache (FUNC-I18N-002, "lazy, side-effect free"): the
   --  environment is read at most once per process — the environment is
   --  process-stable during a run (the framework never mutates it) — and
   --  the normalized resolution is cached after the first query.
   Detection_Cached : Boolean := False;
   Detected_Cache   : Storage.Stored_String := Storage.To_Stored ("");

   --  Install the active translation seam.  Null Translator installs the
   --  identity mapping — the Deactivate equivalent (callback and locale
   --  both cleared).
   --  @relation(FUNC-I18N-003)
   procedure Activate (Translator : Translation_Func; Locale : Aclida.UTF_8.UTF_8_String) is
   begin
      if Translator = null then
         Active_Translator := null;
         Active_Locale := Storage.To_Stored ("");
      else
         Active_Translator := Translator;
         Active_Locale := Storage.To_Stored (Locale);
      end if;
   end Activate;

   --  Remove the active seam (identity restored).
   --  @relation(FUNC-I18N-003)
   procedure Deactivate is
   begin
      Active_Translator := null;
      Active_Locale := Storage.To_Stored ("");
   end Deactivate;

   --  Consult the seam: identity when no callback is active; otherwise the
   --  callback's result, rendered verbatim by the caller (FUNC-I18N-004).
   --  @relation(FUNC-I18N-001) @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   function Translate (Request : Translation_Request) return String_Type is
   begin
      if Active_Translator = null then
         return Request.Msgid;  --  identity, never Msgid_Plural

      end if;

      return Active_Translator (Request);
   end Translate;

   --  @relation(FUNC-I18N-003)
   function Active_Translation_Installed return Boolean is
   begin
      return Active_Translator /= null;
   end Active_Translation_Installed;

   --  True when the concatenation Left & Right cannot exceed the underlying
   --  string-length bound (i.e. when the concatenation precondition holds).
   --  Keeps Compose_Identity total even at the representational length limit.
   function Can_Append (Left, Right : String_Type) return Boolean
   is (Length (Left) <= Natural'Last - Length (Right))
   with SPARK_Mode => On;

   --  Identity composition for a translation callback that overrides only
   --  some msgids and delegates every other request to it (llr_16_i18n.7).
   --  @relation(FUNC-I18N-007)
   function Compose_Identity (Request : Translation_Request) return String_Type with SPARK_Mode => On is
      Template : constant String_Type :=
        (if Request.Kind = Message_Plural and then Request.N /= 1 then Request.Msgid_Plural else Request.Msgid);
      W        : constant Wide_Wide_String := To_Wide_Wide_String (Template);
      Result   : String_Type := Empty_String;
      Skip     : Natural := 0;   --  characters of a substituted token still to pass over
   begin
      --  Without parameters no `{k}` token is in range: the selected template
      --  is returned as is, byte for byte.
      if Request.Param_Count = 0 then
         return Template;
      end if;

      --  One pass over the code points.  After a substituted token `{k}` the
      --  Tok.Last - I characters that follow its brace are passed over.  Every
      --  append is guarded by Can_Append so the underlying concatenation
      --  length precondition is discharged at each step.
      --
      --  Overflow behaviour (practically unreachable here, the request and
      --  parameter strings come from the small framework message inventory):
      --  a composition that would exceed Natural'Last is not representable as
      --  a String_Type, so the function returns the selected template
      --  unchanged instead of a truncated substitution.  The llr_16_i18n.7
      --  Post only constrains the no-parameter case, which returns before any
      --  append, so it holds for this fallback too.
      for I in W'Range loop
         if Skip > 0 then
            Skip := Skip - 1;
         else
            declare
               Piece : String_Type := From_Wide_Wide_String ([1 => W (I)]);
            begin
               if W (I) = '{' then
                  declare
                     Tok : constant Token_Scan := Scan_Token (W, I);
                  begin
                     if Tok.Found and then Tok.Index < Request.Param_Count then
                        Piece := Request.Params (Tok.Index + 1);
                        Skip := Tok.Last - I;
                     end if;
                  end;
               end if;
               if not Can_Append (Result, Piece) then
                  return Template;
               end if;
               Result := Result & Piece;
            end;
         end if;
      end loop;

      return Result;
   end Compose_Identity;

   --  @relation(FUNC-I18N-002)
   function Get_Active_Locale return Aclida.UTF_8.UTF_8_String is
   begin
      return Storage.Value (Active_Locale);
   end Get_Active_Locale;

   --  Pure normalization: primary language subtag of a POSIX locale value
   --  (FUNC-I18N-002, tech-spec i18n.md §4.3):
   --    1. "C" / "POSIX" (case-insensitive) and their codeset-carrying
   --       forms "C.<codeset>" / "POSIX.<codeset>" -> "" (gettext
   --       "untranslated" semantics);
   --    2. cut at the first codeset separator ('.'), modifier separator
   --       ('@') or territory separator ('_') — truncation at the earliest
   --       of the three is equivalent to the documented two-step
   --       (codeset/modifier first, then territory): the surviving prefix
   --       is the same primary language subtag either way;
   --    3. "" -> "".
   --  Case folding is delegated to the backend Simple_To_Lower; character
   --  comparisons are Character_Type work portable across the four
   --  anystrings backends.
   --  @relation(FUNC-I18N-002)
   --  Equivalence with Simple_To_Lower (the former backend mapping): Simple_Lower
   --  folds only sequences of the same byte length, so no non-ASCII octet
   --  becomes ASCII; the comparison to the ASCII sub-tags c and posix therefore
   --  gives the same result as an ASCII fold.  Only ASCII letters are folded
   --  here; every other octet is unchanged.
   function Fold (C : Character) return Character
   is (if C in 'A' .. 'Z' then Character'Val (Character'Pos (C) + 32) else C)
   with SPARK_Mode => On;

   --  Separator that ends the primary language subtag: codeset, modifier or
   --  territory.  Each is an ASCII octet.
   function Is_Separator (C : Character) return Boolean
   is (C = '.' or else C = '@' or else C = '_')
   with SPARK_Mode => On;

   --  Text is exactly Target, ASCII letters folded.
   function Matches (Text : Aclida.UTF_8.UTF_8_String; Target : String) return Boolean
   is (Text'Length = Target'Length
       and then (for all K in 0 .. Target'Length - 1 => Fold (Text (Text'First + K)) = Target (Target'First + K)))
   with SPARK_Mode => On;

   --  Text starts with Target, ASCII letters folded.
   function Starts_With_Folded (Text : Aclida.UTF_8.UTF_8_String; Target : String) return Boolean
   is (Text'Length >= Target'Length
       and then (for all K in 0 .. Target'Length - 1 => Fold (Text (Text'First + K)) = Target (Target'First + K)))
   with SPARK_Mode => On;

   --  Index of the first separator of Raw, or 0 when there is none.
   function First_Separator (Raw : Aclida.UTF_8.UTF_8_String) return Natural
   with
     SPARK_Mode => On,
     Post       =>
       (First_Separator'Result = 0
        or else (First_Separator'Result in Raw'Range and then Is_Separator (Raw (First_Separator'Result))));

   function First_Separator (Raw : Aclida.UTF_8.UTF_8_String) return Natural with SPARK_Mode => On is
      Found : Natural := 0;
   begin
      for I in Raw'Range loop
         pragma Loop_Invariant (Found = 0);
         if Is_Separator (Raw (I)) then
            Found := I;
            exit;
         end if;
      end loop;
      return Found;
   end First_Separator;

   --  The primary language subtag: the text before the first separator.  The
   --  cut is at an ASCII octet, so both ends are character boundaries and the
   --  text kept is well-formed UTF-8 (Cut proves it).
   function Normalize_Locale (Raw : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String with SPARK_Mode => On is
      Cut_At : constant Natural := First_Separator (Raw);
   begin
      if Matches (Raw, C_Locale)
        or else Matches (Raw, Posix_Locale)
        or else Starts_With_Folded (Raw, C_Dot_Prefix)
        or else Starts_With_Folded (Raw, Posix_Dot_Prefix)
      then
         return "";
      end if;

      if Cut_At = 0 then
         return Raw;
      elsif Cut_At = Raw'First then
         return "";
      end if;

      Cuts.Lemma_Boundary_At_Start (Raw);
      return Cuts.Cut (Raw, 0, Cut_At - Raw'First);
   end Normalize_Locale;

   --  Environment detection, LC_ALL > LC_MESSAGES > LANG: the first
   --  variable that is set AND non-empty wins; none -> "".  Read through
   --  the project-standard anystrings bridge (Aclida.CLI.Env_Text — the
   --  Completion.Shells.Detect precedent; NEVER Ada.Environment_Variables);
   --  the environment is never mutated.  The normalized value is computed
   --  once and cached (lazy detection, FUNC-I18N-002).
   --  @relation(FUNC-I18N-002)
   function Detect_Locale return Aclida.UTF_8.UTF_8_String is
      --  One read of the variable Key, then its text (one read per lookup).
      --  An OS failure of the read (Windows only) is read as "absent": the
      --  locale candidate is skipped like an unset one
      --  (Aclida.CLI.Env_Text.Value_Outcome, A-U3w-10).  An oversized value is
      --  skipped like an empty one (Q-U3-3, A3): its text is empty, so the next
      --  candidate is chosen.
      function Read_Value (Key : String) return Aclida.UTF_8.UTF_8_String is
         Outcome : Aclida.OS_Ingress.Environment_Results.Result;
      begin
         Aclida.OS_Ingress.Read_Environment (Key, Outcome);
         return Aclida.CLI.Env_Text.Value_Outcome (Outcome, Aclida.CLI.Ingress.Argv_Limit);
      end Read_Value;

   begin
      if Detection_Cached then
         return Storage.Value (Detected_Cache);
      end if;

      declare
         Chosen : constant Aclida.UTF_8.UTF_8_String :=
           Aclida.CLI.Env_Text.First_Non_Empty (Read_Value ("LC_ALL"), Read_Value ("LC_MESSAGES"), Read_Value ("LANG"));
      begin
         if Chosen'Length > 0 then
            Detected_Cache := Storage.To_Stored (Normalize_Locale (Chosen));
         else
            Detected_Cache := Storage.To_Stored ("");
         end if;
      end;

      Detection_Cached := True;
      return Storage.Value (Detected_Cache);
   end Detect_Locale;

   --  Scan a `{` + one or two decimal digits + `}` token at First.  Anything
   --  else sets Found = False, and the caller copies the `{` verbatim.
   --  @relation(FUNC-I18N-007)
   function Scan_Token (Text : Wide_Wide_String; First : Positive) return Token_Scan with SPARK_Mode => On is
      Result      : Token_Scan;
      I           : Positive := First;   --  index of the last character consumed
      Digit_Count : Natural := 0;        --  digits consumed so far, at most two
      Value       : Natural := 0;        --  decimal value of the digits consumed

      function Is_Digit (C : Wide_Wide_Character) return Boolean
      is (C in '0' .. '9');
   begin
      --  Consume the digits that follow the brace.  I never passes Text'Last,
      --  so I + 1 cannot overflow even when Text'Last = Positive'Last.
      while I < Text'Last and then Is_Digit (Text (I + 1)) loop
         pragma Loop_Invariant (I in First .. Text'Last - 1);
         pragma Loop_Invariant (Digit_Count = I - First);
         pragma Loop_Invariant (Digit_Count <= 2);
         pragma
           Loop_Invariant (if Digit_Count = 0 then Value = 0 elsif Digit_Count = 1 then Value <= 9 else Value <= 99);
         pragma Loop_Variant (Increases => I);
         if Digit_Count = 2 then
            --  A third digit: not a token.
            return Result;
         end if;
         I := I + 1;
         Value := Value * 10 + (Wide_Wide_Character'Pos (Text (I)) - Wide_Wide_Character'Pos ('0'));
         Digit_Count := Digit_Count + 1;
      end loop;

      if Digit_Count >= 1 and then I < Text'Last and then Text (I + 1) = '}' then
         Result.Found := True;
         Result.Last := I + 1;
         Result.Index := Value;
      end if;
      return Result;
   end Scan_Token;

end Aclida.CLI.I18n;
