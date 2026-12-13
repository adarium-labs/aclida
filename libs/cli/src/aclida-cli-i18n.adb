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

with Aclida.CLI.Env_Text;
with Aclida.OS_Ingress;
with Aclida.UTF_8;
with Aclida.CLI.Ingress;

package body Aclida.CLI.I18n is

   --  Active-seam package state (process-wide; single-rooted architecture,
   --  Current_Root precedent).  Not thread-safe by design.
   Active_Translator : Translation_Func := null;
   Active_Locale     : String_Type := Empty_String;

   --  Environment variable names, LC_ALL > LC_MESSAGES > LANG precedence
   --  (FUNC-I18N-002).  Read only through Aclida.CLI.Env_Text.
   LC_All_Var      : constant String_Type := To_String_Type ("LC_ALL");
   LC_Messages_Var : constant String_Type := To_String_Type ("LC_MESSAGES");
   Lang_Var        : constant String_Type := To_String_Type ("LANG");

   --  gettext "untranslated" markers, compared against the backend-lowered
   --  value (lowercase c/posix accepted via Simple_To_Lower, tech-spec i18n.md
   --  §4.3).
   C_Locale         : constant String_Type := To_String_Type ("c");
   C_Dot_Prefix     : constant String_Type := To_String_Type ("c.");
   Posix_Locale     : constant String_Type := To_String_Type ("posix");
   Posix_Dot_Prefix : constant String_Type := To_String_Type ("posix.");

   --  Lazy detection cache (FUNC-I18N-002, "lazy, side-effect free"): the
   --  environment is read at most once per process — the environment is
   --  process-stable during a run (the framework never mutates it) — and
   --  the normalized resolution is cached after the first query.
   Detection_Cached : Boolean := False;
   Detected_Cache   : String_Type := Empty_String;

   --  Install the active translation seam.  Null Translator installs the
   --  identity mapping — the Deactivate equivalent (callback and locale
   --  both cleared).
   --  @relation(FUNC-I18N-003)
   procedure Activate (Translator : Translation_Func; Locale : String_Type) is
   begin
      if Translator = null then
         Active_Translator := null;
         Active_Locale := Empty_String;
      else
         Active_Translator := Translator;
         Active_Locale := Locale;
      end if;
   end Activate;

   --  Remove the active seam (identity restored).
   --  @relation(FUNC-I18N-003)
   procedure Deactivate is
   begin
      Active_Translator := null;
      Active_Locale := Empty_String;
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
   function Get_Active_Locale return String_Type is
   begin
      return Active_Locale;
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
   function Normalize_Locale (Raw : String_Type) return String_Type is
   begin
      if Length (Raw) = 0 then
         return Empty_String;
      end if;

      declare
         Lower : constant String_Type := Simple_To_Lower (Raw);
      begin
         if Lower = C_Locale
           or else Lower = Posix_Locale
           or else Starts_With (Lower, C_Dot_Prefix)
           or else Starts_With (Lower, Posix_Dot_Prefix)
         then
            return Empty_String;
         end if;
      end;

      declare
         Len : constant Natural := Length (Raw);
      begin
         for I in 1 .. Len loop
            declare
               C : constant Character_Type := Element (Raw, I);
            begin
               if C = '.' or else C = '@' or else C = '_' then
                  if I = 1 then
                     return Empty_String;
                  end if;
                  return Slice (Raw, 1, I - 1);
               end if;
            end;
         end loop;
      end;

      return Raw;
   end Normalize_Locale;

   --  Environment detection, LC_ALL > LC_MESSAGES > LANG: the first
   --  variable that is set AND non-empty wins; none -> "".  Read through
   --  the project-standard anystrings bridge (Aclida.CLI.Env_Text — the
   --  Completion.Shells.Detect precedent; NEVER Ada.Environment_Variables);
   --  the environment is never mutated.  The normalized value is computed
   --  once and cached (lazy detection, FUNC-I18N-002).
   --  @relation(FUNC-I18N-002)
   function Detect_Locale return String_Type is
      --  Read one variable through the anystrings bridge; empty means
      --  "unset or empty".
      --  One read of the variable Key, then its text (one read per lookup).
      function Read_Value (Key : String) return Aclida.UTF_8.UTF_8_String is
         Outcome : Aclida.OS_Ingress.Environment_Results.Result;
      begin
         --  An OS failure of the read (Windows only) is read as "absent": the locale candidate is
         --  skipped like an unset one (Aclida.CLI.Env_Text.Value_Outcome, A-U3w-10).
         Aclida.OS_Ingress.Read_Environment (Key, Outcome);
         return Aclida.CLI.Env_Text.Value_Outcome (Outcome, Aclida.CLI.Ingress.Argv_Limit);
      end Read_Value;

      --  An oversized value is skipped like an empty one (Q-U3-3, A3): its text
      --  is Empty_String, so the next candidate is chosen.
      function Read (Name : String_Type) return String_Type is
      begin
         return To_String_Type (Read_Value (String_Types.To_UTF_8 (Name)));
      end Read;

      Chosen : String_Type;
   begin
      if Detection_Cached then
         return Detected_Cache;
      end if;

      Chosen :=
        To_String_Type
          (Aclida.CLI.Env_Text.First_Non_Empty
             (String_Types.To_UTF_8 (Read (LC_All_Var)),
              String_Types.To_UTF_8 (Read (LC_Messages_Var)),
              String_Types.To_UTF_8 (Read (Lang_Var))));
      if Length (Chosen) > 0 then
         Detected_Cache := Normalize_Locale (Chosen);
      else
         Detected_Cache := Empty_String;
      end if;

      Detection_Cached := True;
      return Detected_Cache;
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
