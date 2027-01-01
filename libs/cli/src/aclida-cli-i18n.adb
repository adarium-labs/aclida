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
with Aclida.CLI.Seam_Installer;
with Aclida.OS_Ingress;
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

   ---------------------------------------------------------------------------
   --  Translation requests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-I18N-001)
   function Make_Request
     (Kind              : Translation_Kind;
      Msgid_Text        : Aclida.UTF_8.UTF_8_String;
      Msgctxt_Text      : Aclida.UTF_8.UTF_8_String := "";
      Msgid_Plural_Text : Aclida.UTF_8.UTF_8_String := "";
      Count             : Natural := 0) return Translation_Request
   with SPARK_Mode => On
   is
      Empty : constant Storage.Stored_String := Storage.To_Stored ("");
   begin
      return
        (Kind   => Kind,
         N      => Count,
         Texts  =>
           (Msgid        => Storage.To_Stored (Msgid_Text),
            Msgctxt      => Storage.To_Stored (Msgctxt_Text),
            Msgid_Plural => Storage.To_Stored (Msgid_Plural_Text)),
         Params => (Cells => [others => Empty], Count => 0));
   end Make_Request;

   function Msgid (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      return Storage.Value (Request.Texts.Msgid);
   end Msgid;

   function Msgctxt (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      return Storage.Value (Request.Texts.Msgctxt);
   end Msgctxt;

   function Msgid_Plural (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      return Storage.Value (Request.Texts.Msgid_Plural);
   end Msgid_Plural;

   function Param_Count (Request : Translation_Request) return Translation_Param_Count is
   begin
      return Request.Params.Count;
   end Param_Count;

   function Param (Request : Translation_Request; Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Storage.Value (Request.Params.Cells (Index));
   end Param;

   procedure Add_Param (Request : in out Translation_Request; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Request.Params.Count := Request.Params.Count + 1;
      Request.Params.Cells (Request.Params.Count) := Storage.To_Stored (Value);
   end Add_Param;

   procedure Set_Param (Request : in out Translation_Request; Index : Positive; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Request.Params.Cells (Index) := Storage.To_Stored (Value);
   end Set_Param;

   ---------------------------------------------------------------------------
   --  Translated texts
   ---------------------------------------------------------------------------

   function Make_Translated
     (Msgid_Text   : Aclida.UTF_8.UTF_8_String;
      Msgctxt_Text : Aclida.UTF_8.UTF_8_String;
      Text_Value   : Aclida.UTF_8.UTF_8_String) return Translated_Text
   with SPARK_Mode => On
   is
      Empty : constant Storage.Stored_String := Storage.To_Stored ("");
   begin
      return
        (Msgid   => Storage.To_Stored (Msgid_Text),
         Msgctxt => Storage.To_Stored (Msgctxt_Text),
         Params  => (Cells => [others => Empty], Count => 0),
         Text    => Storage.To_Stored (Text_Value));
   end Make_Translated;

   procedure Add_Text_Param (Item : in out Translated_Text; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Item.Params.Count := Item.Params.Count + 1;
      Item.Params.Cells (Item.Params.Count) := Storage.To_Stored (Value);
   end Add_Text_Param;

   function Msgid (Item : Translated_Text) return Aclida.UTF_8.UTF_8_String is
   begin
      return Storage.Value (Item.Msgid);
   end Msgid;

   function Msgctxt (Item : Translated_Text) return Aclida.UTF_8.UTF_8_String is
   begin
      return Storage.Value (Item.Msgctxt);
   end Msgctxt;

   function Text (Item : Translated_Text) return Aclida.UTF_8.UTF_8_String is
   begin
      return Storage.Value (Item.Text);
   end Text;

   function Param_Count (Item : Translated_Text) return Translation_Param_Count is
   begin
      return Item.Params.Count;
   end Param_Count;

   function Param (Item : Translated_Text; Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Storage.Value (Item.Params.Cells (Index));
   end Param;

   ---------------------------------------------------------------------------
   --  Seam
   ---------------------------------------------------------------------------

   --  Install the active translation seam.  Null Translator installs the
   --  identity mapping — the Deactivate equivalent (callback and locale
   --  both cleared).
   --  @relation(FUNC-I18N-003)
   procedure Activate (Translator : Translation_Func; Locale : Aclida.UTF_8.UTF_8_String) is
   begin
      --  A direct installation takes the seam over: the root that installed the previous one no longer owns it.
      Aclida.CLI.Seam_Installer.Clear;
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
      Aclida.CLI.Seam_Installer.Clear;
      Active_Translator := null;
      Active_Locale := Storage.To_Stored ("");
   end Deactivate;

   --  Consult the seam: identity when no callback is active; otherwise the
   --  callback's result, rendered verbatim by the caller (FUNC-I18N-004).
   --  @relation(FUNC-I18N-001) @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   function Translate (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      if Active_Translator = null then
         return Msgid (Request);  --  identity, never Msgid_Plural

      end if;

      return Active_Translator (Request);
   end Translate;

   --  @relation(FUNC-I18N-003)
   function Active_Translation_Installed return Boolean is
   begin
      return Active_Translator /= null;
   end Active_Translation_Installed;

   ---------------------------------------------------------------------------
   --  Composition
   ---------------------------------------------------------------------------

   --  Append Piece to Target when the result stays within the length bound;
   --  Ok tells whether it did (no truncation, no exception).  A small unit of
   --  its own so the composition loop carries no UTF-8 slice in its context.
   procedure Append_Piece (Target : in out Storage.Stored_String; Piece : Aclida.UTF_8.UTF_8_String; Ok : out Boolean)
   with SPARK_Mode => On, Global => null, Post => Ok = (Piece'Length <= Natural'Last - Storage.Length (Target)'Old);

   procedure Append_Piece (Target : in out Storage.Stored_String; Piece : Aclida.UTF_8.UTF_8_String; Ok : out Boolean)
   with SPARK_Mode => On
   is
   begin
      Ok := Piece'Length <= Natural'Last - Storage.Length (Target);
      if Ok then
         Storage.Append (Target, Piece);
      end if;
   end Append_Piece;

   --  Append the plain run Template (Low + 1 .. High) as one whole UTF-8
   --  slice; an empty run appends nothing.
   procedure Append_Run
     (Target : in out Storage.Stored_String;
      Source : Aclida.UTF_8.UTF_8_String;
      Low    : Natural;
      High   : Natural;
      Ok     : out Boolean)
   with
     SPARK_Mode => On,
     Global     => null,
     Pre        =>
       Low <= High
       and then High <= Source'Length
       and then Cuts.Is_Boundary (Source, Low)
       and then Cuts.Is_Boundary (Source, High);

   procedure Append_Run
     (Target : in out Storage.Stored_String;
      Source : Aclida.UTF_8.UTF_8_String;
      Low    : Natural;
      High   : Natural;
      Ok     : out Boolean)
   with SPARK_Mode => On
   is
   begin
      if Low < High then
         Append_Piece (Target, Cuts.Cut (Source, Low, High), Ok);
      else
         Ok := True;
      end if;
   end Append_Run;

   --  Append the Index-th parameter of Request.
   procedure Append_Param
     (Target : in out Storage.Stored_String; Request : Translation_Request; Index : Positive; Ok : out Boolean)
   with SPARK_Mode => On, Global => null, Pre => Index <= Param_Count (Request);

   procedure Append_Param
     (Target : in out Storage.Stored_String; Request : Translation_Request; Index : Positive; Ok : out Boolean)
   with SPARK_Mode => On
   is
   begin
      Append_Piece (Target, Param (Request, Index), Ok);
   end Append_Param;

   --  The first in-range token of Text at or after offset From: Pos is the
   --  zero-based offset of its opening brace, Tok its scan.  Plain String work
   --  (token octets are ASCII), kept apart from the UTF-8 slices of the caller.
   procedure Find_Next (Text : String; From : Natural; Count : Natural; Pos : out Natural; Tok : out Token_Scan)
   with
     SPARK_Mode => On,
     Global     => null,
     Pre        => Text'First = 1 and then From <= Text'Length,
     Post       =>
       (if Tok.Found
        then
          From <= Pos
          and then Pos < Text'Length
          and then Text (Pos + 1) = '{'
          and then Tok.Last in Pos + 2 .. Text'Length
          and then Text (Tok.Last) = '}'
          and then Tok.Index < Count);

   procedure Find_Next (Text : String; From : Natural; Count : Natural; Pos : out Natural; Tok : out Token_Scan)
   with SPARK_Mode => On
   is
   begin
      Pos := From;
      Tok := (Found => False, Last => 0, Index => 0);
      while Pos < Text'Length loop
         pragma Loop_Invariant (From <= Pos and then Pos <= Text'Length);
         pragma Loop_Invariant (not Tok.Found);
         pragma Loop_Variant (Increases => Pos);
         if Text (Pos + 1) = '{' then
            declare
               Candidate : constant Token_Scan := Scan_Token (Text, Pos + 1);
            begin
               if Candidate.Found and then Candidate.Index < Count then
                  Tok := Candidate;
                  return;
               end if;
            end;
         end if;
         Pos := Pos + 1;
      end loop;
   end Find_Next;

   --  The offset after the closing brace at index Last is a boundary: the
   --  brace is ASCII.  Kept apart so the proof context stays small.
   procedure Lemma_Closing_Boundary (Source : Aclida.UTF_8.UTF_8_String; Last : Positive)
   with
     Ghost      => Static,
     SPARK_Mode => On,
     Global     => null,
     Pre        => Source'First = 1 and then Last <= Source'Length and then Source (Last) = '}',
     Post       => Cuts.Is_Boundary (Source, Last);

   procedure Lemma_Closing_Boundary (Source : Aclida.UTF_8.UTF_8_String; Last : Positive) with SPARK_Mode => On is
   begin
      Cuts.Lemma_Boundary_After_ASCII (Source, Last - 1);
   end Lemma_Closing_Boundary;

   --  The end of the text is a boundary.
   procedure Lemma_End_Boundary (Source : Aclida.UTF_8.UTF_8_String; Offset : Natural)
   with
     Ghost      => Static,
     SPARK_Mode => On,
     Global     => null,
     Pre        => Offset = Source'Length,
     Post       => Cuts.Is_Boundary (Source, Offset);

   procedure Lemma_End_Boundary (Source : Aclida.UTF_8.UTF_8_String; Offset : Natural) with SPARK_Mode => On is
   begin
      null;
   end Lemma_End_Boundary;

   --  The template composed: Msgid, or for a plural request with N /= 1
   --  Msgid_Plural (the count-driven pick, FUNC-I18N-006).
   function Selected_Template (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      if Request.Kind = Message_Plural and then Request.N /= 1 then
         return Msgid_Plural (Request);
      end if;
      return Msgid (Request);
   end Selected_Template;

   --  Identity composition for a translation callback that overrides only
   --  some msgids and delegates every other request to it (llr_16_i18n.7).
   --
   --  The template is scanned octet by octet: `{`, the digits and `}` are
   --  ASCII, so every token boundary is a character boundary, and the plain
   --  runs between tokens are copied as whole UTF-8 slices.  Each append is
   --  guarded by a length test; a composition that would exceed the length bound
   --  returns the selected template intact.
   --  @relation(FUNC-I18N-007)
   function Compose_Identity (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String with SPARK_Mode => On is
      Template        : constant Aclida.UTF_8.UTF_8_String := Selected_Template (Request);
      Template_Length : constant Natural := Template'Length;
      Result          : Storage.Stored_String;
      Ok              : Boolean;
      Tok             : Token_Scan;
      --  Zero-based offsets: Run is the first octet of the plain run not yet
      --  appended, Pos the offset of the next in-range token's brace.
      Run             : Natural := 0;
      Pos             : Natural;
   begin
      --  Without parameters no `{k}` token is in range: the selected template
      --  is returned as is, byte for byte.
      if Param_Count (Request) = 0 then
         return Template;
      end if;

      Cuts.Lemma_Boundary_At_Start (Template);

      loop
         pragma Loop_Invariant (Run <= Template_Length);
         pragma Loop_Invariant (Cuts.Is_Boundary (Template, Run));
         pragma Loop_Variant (Increases => Run);
         Find_Next (Template, Run, Param_Count (Request), Pos, Tok);
         exit when not Tok.Found;
         pragma Assert (Tok.Last in 1 .. Template_Length and then Template (Tok.Last) = '}');

         --  The brace at offset Pos is ASCII, so Pos is a boundary: the plain
         --  run that precedes the token, then the parameter.
         pragma Assert (Cuts.Is_Boundary (Template, Pos));
         Append_Run (Result, Template, Run, Pos, Ok);
         if not Ok then
            return Template;
         end if;
         Append_Param (Result, Request, Tok.Index + 1, Ok);
         if not Ok then
            return Template;
         end if;

         --  The closing brace at index Tok.Last is ASCII: the offset after it
         --  is a boundary.
         Lemma_Closing_Boundary (Template, Tok.Last);
         Run := Tok.Last;
      end loop;

      --  The plain run that ends the template.
      Lemma_End_Boundary (Template, Template_Length);
      Append_Run (Result, Template, Run, Template_Length, Ok);
      if not Ok then
         return Template;
      end if;
      return Storage.Value (Result);
   end Compose_Identity;

   --  Scan a `{` + one or two decimal digits + `}` token at First.  Anything
   --  else sets Found = False, and the caller copies the `{` verbatim.
   --  @relation(FUNC-I18N-007)
   function Scan_Token (Text : String; First : Positive) return Token_Scan with SPARK_Mode => On is
      Result      : Token_Scan;
      I           : Positive := First;   --  index of the last character consumed
      Digit_Count : Natural := 0;        --  digits consumed so far, at most two
      Value       : Natural := 0;        --  decimal value of the digits consumed

      function Is_Digit (C : Character) return Boolean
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
         Value := Value * 10 + (Character'Pos (Text (I)) - Character'Pos ('0'));
         Digit_Count := Digit_Count + 1;
      end loop;

      if Digit_Count >= 1 and then I < Text'Last and then Text (I + 1) = '}' then
         Result.Found := True;
         Result.Last := I + 1;
         Result.Index := Value;
      end if;
      return Result;
   end Scan_Token;

   ---------------------------------------------------------------------------
   --  Locale metadata
   ---------------------------------------------------------------------------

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
   --  Only ASCII letters are folded here; every other octet is unchanged, so
   --  a non-ASCII octet never equals an ASCII sub-tag (c, posix).
   --  @relation(FUNC-I18N-002)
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
   --  the shared environment reader (Aclida.CLI.Env_Text, as
   --  Completion.Shells.Detect does; NEVER Ada.Environment_Variables);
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

end Aclida.CLI.I18n;
