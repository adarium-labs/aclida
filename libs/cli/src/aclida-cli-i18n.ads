-------------------------------------------------------------------------------
--  Aclida.CLI.I18n - gettext-Friendly Translation Seam and Locale Metadata
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.I18n
--
--  Purpose: Framework-agnostic localization extension point for user-visible
--  framework messages (help text, error messages) plus the associated locale
--  metadata.  The package defines the translation-callback contract, the
--  active-seam consultation point, and locale detection/normalization.  It
--  embeds NO i18n framework: no gettext linkage, no catalogs, no placeholder
--  expansion, no plural-rule tables — localization itself is the host
--  application's responsibility (master constraint, FUNC-I18N-001).
--
--  Responsibilities:
--    * Define Translation_Kind, Translation_Request, and Translation_Func:
--      one callback, one request record mapping 1:1 onto the gettext
--      primitives (gettext / pgettext / ngettext) (FUNC-I18N-001,
--      FUNC-I18N-003, FUNC-I18N-004).
--    * Provide the consultation point Translate: identity when no callback
--      is active (byte-identical default, FUNC-I18N-003); a callback's
--      result is rendered VERBATIM by callers — the framework never
--      formats, interpolates, or post-processes (FUNC-I18N-004).
--    * Provide the pipeline-entry seam installation (Activate /
--      Deactivate) used by Root_Command at Run/Generate_Help entry
--      (FUNC-I18N-003).
--    * Provide locale metadata: environment detection (LC_ALL >
--      LC_MESSAGES > LANG, read via Aclida.CLI.Env_Text only), pure
--      normalization to the primary language subtag, and the effective
--      active-locale query (FUNC-I18N-002).
--    * Support extraction by construction: msgid = the canonical en-US
--      source string, msgctxt supplied at call sites; no .pot extractor,
--      catalog loader, or translation-file support lives here
--      (FUNC-I18N-005, ADR-0023/0024/0025).
--
--  Design Notes:
--    * D1 (one callback, one request record): a single access-to-function
--      over a flat, definite, default-constructible Translation_Request —
--      not three access types (three null states per host) and not tagged
--      dispatching (class-wide access lacks a visible "=").  Kind selects
--      which gettext primitive the call corresponds to; the texts that a
--      kind does not use are empty.
--    * D2 (active seam as process state): the currently-active
--      Translation_Func + resolved locale live as package state installed
--      at pipeline entry, mirroring the existing Current_Root package
--      variable in Root_Command — the framework is explicitly not
--      thread-safe and single-rooted.  Consultation sites (annotation
--      helpers inside the renderer, Errors factories) do not receive the
--      root, so threading Root_Command_Access through them would couple
--      Errors to Root_Command (cycle risk).
--    * D3 (UTF-8 texts, private storage, ADR-0045): every text of the seam
--      is UTF-8 (Aclida.UTF_8.UTF_8_String).  The texts of a request and of
--      a translated text are stored in private components (Stored_String
--      cells, well-formed by invariant); clients read them through the
--      functions below and build them through Make_Request, Add_Param and
--      Make_Translated.
--    * msgid = source string (never an invented key): every IR-carried
--      translatable datum already carries its msgid, so this package owns
--      no message inventory and no key registry (FUNC-I18N-001).
--    * The callback structurally cannot receive the locale: the request
--      has no locale field (FUNC-I18N-002).  Locale is metadata for the
--      host, read via Get_Active_Locale or Root_Command.Get_Locale.
--    * Parameters travel to the callback AS-IS in a fixed, documented
--      per-msgid order (the published message inventory, tech-spec
--      docs/tech-specs/i18n.md §4.6); the framework never selects plural
--      forms.  Count-ordered messages use Message_Plural through
--      Call_Sites.Tr_Plural (FUNC-I18N-006): the full (msgctxt, msgid,
--      msgid_plural, N, params) tuple reaches the callback, which owns
--      per-language plural-rule selection (master constraint,
--      FUNC-I18N-001/FUNC-I18N-004).
--    * Naming: Translation_Func follows the Renderer_Func precedent —
--      access-to-subprogram types are named *_Func; *_Ptr is reserved for
--      access-to-object.
--
--  External Effects: Activate/Deactivate/Translate read and mutate the
--                    process-wide active-seam package state.
--                    Detect_Locale reads the process environment via
--                    Aclida.CLI.Env_Text (Aclida.CLI.Env_Text — the
--                    Completion.Shells.Detect bridge; NEVER
--                    Ada.Environment_Variables) and mutates nothing.
--  Thread Safety:   Not thread-safe — process-wide active seam, consistent
--                   with the single-rooted Root_Command architecture
--                   (Current_Root precedent).
--  SPARK Status:    SPARK_Mode On; the pure core is provable:
--                   Translation_Request accessors, Compose_Identity,
--                   Normalize_Locale and Active_Translation_Installed.
--                   Indirect calls (Translate), package-state mutation
--                   (Activate, Deactivate) and environment reads
--                   (Detect_Locale) are isolated in subprogram-level
--                   SPARK_Mode => Off islands, following the
--                   Renderer_Func / Invoke_Hook_Internal seam pattern
--                   (ADR-0003).
--
--  Requirements Coverage:
--    - FUNC-I18N-001: gettext-friendly extension point, msgid = source
--      string @relation(FUNC-I18N-001)
--    - FUNC-I18N-002: locale detection, normalization, and query; the
--      callback never receives the locale @relation(FUNC-I18N-002)
--    - FUNC-I18N-003: translation callback seam, identity by default
--      @relation(FUNC-I18N-003)
--    - FUNC-I18N-004: parameters passed AS-IS, framework never formats
--      @relation(FUNC-I18N-004)
--    - FUNC-I18N-005: extraction-friendly msgid/msgctxt metadata; no
--      extractor here @relation(FUNC-I18N-005)
--
--  Architecture:
--    - ADR-0027: Framework-Agnostic Translation Seam for User-Visible
--      Messages (primary)
--    - ADR-0045: one UTF-8 text representation (this package's texts)
--    - ADR-0006: String_Type-only public API of the Call_Sites helpers;
--      Aclida.CLI.Env_Text as the sole environment bridge
--    - ADR-0003: SPARK_Mode island pattern for access-to-function seams
--    - ADR-0015: captured callback handles, no name/index lookup
--    - ADR-0023/0024/0025: extraction and doc-tool output stay external

with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.I18n is

   ---------------------------------------------------------------------------
   --  Translation Callback Contract  @relation(FUNC-I18N-001)
   ---------------------------------------------------------------------------

   --  Which gettext primitive the call corresponds to: Message_Simple ->
   --  gettext (Msgid); Message_Contextual -> pgettext (Msgctxt, Msgid);
   --  Message_Plural -> ngettext (Msgid, Msgid_Plural, N).
   --  @relation(FUNC-I18N-001)
   type Translation_Kind is (Message_Simple, Message_Contextual, Message_Plural);

   --  Maximum number of ordered message parameters passed to the callback.
   Max_Translation_Params : constant := 8;

   subtype Translation_Param_Count is Natural range 0 .. Max_Translation_Params;

   --  The texts and the ordered parameters of a request.  Both are private:
   --  they are built by Make_Request and Add_Param and read by the functions
   --  of this package (Msgid, Msgctxt, Msgid_Plural, Param_Count, Param).
   type Request_Texts is private;

   type Param_Collection is private;

   --  One translation request: everything a host catalog needs.  Msgid is
   --  the canonical en-US source string (a template with {N} slots when
   --  parameterized); Msgctxt is non-empty only for Message_Contextual;
   --  the (Msgid, Msgid_Plural, N) tuple is complete only for
   --  Message_Plural — N travels AS-IS and is never used by the framework
   --  to pre-select a plural form (FUNC-I18N-004).  The record has no
   --  locale field: the callback structurally cannot receive the locale
   --  (FUNC-I18N-002).  Kind and N are public; the texts and the parameters
   --  are private.  @relation(FUNC-I18N-001) @relation(FUNC-I18N-004)
   type Translation_Request is record
      Kind   : Translation_Kind := Message_Simple;
      N      : Natural := 0;   --  count for Message_Plural (as-is, never used to select)
      Texts  : Request_Texts;  --  Msgid, Msgctxt and Msgid_Plural (UTF-8, private)
      Params : Param_Collection;  --  ordered parameters (UTF-8, private, FUNC-I18N-004)
   end record;

   --  Build a request with no parameter.  Msgid_Text is the canonical en-US
   --  source string; Msgctxt_Text and Msgid_Plural_Text are kept only when the
   --  kind uses them (the caller passes "" otherwise).
   --
   --  @param Kind The gettext primitive the request corresponds to
   --  @param Msgid_Text The canonical en-US source string
   --  @param Msgctxt_Text The msgctxt, or ""
   --  @param Msgid_Plural_Text The plural source string, or ""
   --  @param Count The count of a Message_Plural request (AS-IS)
   --  @return The request, with Param_Count = 0
   --  @relation(FUNC-I18N-001)
   function Make_Request
     (Kind              : Translation_Kind;
      Msgid_Text        : Aclida.UTF_8.UTF_8_String;
      Msgctxt_Text      : Aclida.UTF_8.UTF_8_String := "";
      Msgid_Plural_Text : Aclida.UTF_8.UTF_8_String := "";
      Count             : Natural := 0) return Translation_Request
   with SPARK_Mode => On, Post => Make_Request'Result.Kind = Kind and then Make_Request'Result.N = Count;

   --  The canonical en-US source string of Request.  Its lower bound is 1.
   --  @relation(FUNC-I18N-001)
   function Msgid (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => On, Global => null, Post => Msgid'Result'First = 1;

   --  The msgctxt of Request ("" unless the kind is Message_Contextual).
   --  @relation(FUNC-I18N-005)
   function Msgctxt (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => On, Global => null, Post => Msgctxt'Result'First = 1;

   --  The plural source string of Request ("" unless the kind is Message_Plural).
   --  @relation(FUNC-I18N-001)
   function Msgid_Plural (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => On, Global => null, Post => Msgid_Plural'Result'First = 1;

   --  Number of ordered parameters of Request (0 .. Max_Translation_Params).
   function Param_Count (Request : Translation_Request) return Translation_Param_Count
   with SPARK_Mode => On, Global => null;

   --  The Index-th parameter of Request, in the per-msgid order (FUNC-I18N-004).
   --  Its lower bound is 1.
   --  @relation(FUNC-I18N-004)
   function Param (Request : Translation_Request; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => On, Global => null, Pre => Index <= Param_Count (Request), Post => Param'Result'First = 1;

   --  Append Value as the next parameter of Request.  The caller keeps the
   --  count within Max_Translation_Params (the message inventory has at most
   --  eight parameters per msgid).
   --  @relation(FUNC-I18N-004)
   procedure Add_Param (Request : in out Translation_Request; Value : Aclida.UTF_8.UTF_8_String)
   with
     SPARK_Mode => On,
     Global     => null,
     Pre        => Param_Count (Request) < Max_Translation_Params,
     Post       =>
       Param_Count (Request) = Param_Count (Request)'Old + 1 and then Param (Request, Param_Count (Request)) = Value;

   --  Replace the Index-th parameter of Request by Value (the framework's
   --  redaction, llr_16_i18n.11).  The count does not change.
   procedure Set_Param (Request : in out Translation_Request; Index : Positive; Value : Aclida.UTF_8.UTF_8_String)
   with
     SPARK_Mode => On,
     Global     => null,
     Pre        => Index <= Param_Count (Request),
     Post       => Param_Count (Request) = Param_Count (Request)'Old and then Param (Request, Index) = Value;

   --  Host-installed translation callback.  Follows the Renderer_Func
   --  precedent (access-to-subprogram types are named *_Func; *_Ptr is
   --  reserved for access-to-object).  Declared in the spec so Root_Command
   --  (storage) and every call site share the type without a package
   --  cycle.  Its result is UTF-8.  @relation(FUNC-I18N-003)
   type Translation_Func is access function (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String;

   --  Identity composition for a translation callback that overrides only
   --  some msgids and delegates every other request to it (llr_16_i18n.7).
   --
   --  Selects Msgid, or for a Message_Plural request Msgid when N = 1 and
   --  Msgid_Plural otherwise, and returns it with every `{k}` token whose
   --  decimal index k is less than Param_Count replaced by the k + 1-th
   --  parameter and every other character — an out-of-range or malformed
   --  token included — copied verbatim.  The plain runs are copied as whole
   --  UTF-8 slices (a token is an ASCII brace, digits, a brace).  Total, with
   --  no precondition: if the composed result would exceed the representational
   --  length limit, the selected template is returned unchanged (a defined,
   --  non-raising fallback).
   --
   --  @param Request The message to compose (Msgid or plural pick + params)
   --  @return The selected template with in-range {k} tokens substituted
   function Compose_Identity (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String
   with
     SPARK_Mode => On,
     --@covers llr_16_i18n.7
     Post       =>
       (if Param_Count (Request) = 0 and then Request.Kind /= Message_Plural
        then Compose_Identity'Result = Msgid (Request));

   ---------------------------------------------------------------------------
   --  Translated Text  @relation(FUNC-DIAG-001)
   ---------------------------------------------------------------------------

   --  One displayed message kept as data: the untranslated msgid, its
   --  msgctxt and ordered parameters beside Text, the text that a renderer
   --  shows (the callback's translation, or the identity composition).  An
   --  application text (With_Message, validator messages) has an empty
   --  Msgid: the application owns its catalogue.  Built by
   --  Call_Sites.Tr_Text / Tr_Text_Plural / App_Text.
   --  @relation(FUNC-DIAG-001)
   type Translated_Text is private;

   --  The empty text (no label, no message).
   No_Text : constant Translated_Text;

   --  Build a translated text with no parameter, from its msgid, msgctxt and
   --  rendered text (the caller passes "" for the parts it does not have).
   --  @relation(FUNC-DIAG-001)
   function Make_Translated
     (Msgid_Text   : Aclida.UTF_8.UTF_8_String;
      Msgctxt_Text : Aclida.UTF_8.UTF_8_String;
      Text_Value   : Aclida.UTF_8.UTF_8_String) return Translated_Text
   with SPARK_Mode => On, Global => null;

   --  Append Value as the next parameter kept beside the text.
   --  @relation(FUNC-DIAG-001)
   procedure Add_Text_Param (Item : in out Translated_Text; Value : Aclida.UTF_8.UTF_8_String)
   with
     SPARK_Mode => On,
     Global     => null,
     Pre        => Param_Count (Item) < Max_Translation_Params,
     Post       => Param_Count (Item) = Param_Count (Item)'Old + 1;

   --  Readers of a translated text.  Their results have lower bound 1.
   function Msgid (Item : Translated_Text) return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => On, Global => null, Post => Msgid'Result'First = 1;

   function Msgctxt (Item : Translated_Text) return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => On, Global => null, Post => Msgctxt'Result'First = 1;

   function Text (Item : Translated_Text) return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => On, Global => null, Post => Text'Result'First = 1;

   function Param_Count (Item : Translated_Text) return Translation_Param_Count
   with SPARK_Mode => On, Global => null;

   function Param (Item : Translated_Text; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => On, Global => null, Pre => Index <= Param_Count (Item), Post => Param'Result'First = 1;

   ---------------------------------------------------------------------------
   --  Active Seam (Pipeline-Entry Installation)  @relation(FUNC-I18N-003)
   ---------------------------------------------------------------------------

   --  Install the active translation seam (called by Root_Command at
   --  pipeline entry, mirroring the Current_Root precedent).  A null
   --  Translator installs the identity mapping (Deactivate equivalent),
   --  so no precondition is needed.
   --
   --  Side Effects: replaces the process-wide active seam (callback and
   --                effective locale).
   --
   --  @param Translator The host callback, or null for identity
   --  @param Locale     Effective locale metadata (empty when
   --                    detected-empty); never passed to the callback
   --  @relation(FUNC-I18N-003)
   procedure Activate (Translator : Translation_Func; Locale : Aclida.UTF_8.UTF_8_String)
   with SPARK_Mode => Off;

   --  Remove the active seam (identity restored).
   --
   --  Side Effects: clears the process-wide active seam.
   --  @relation(FUNC-I18N-003)
   procedure Deactivate
   with SPARK_Mode => Off;

   --  Consult the seam — the byte-identity guarantee lives in one function.
   --
   --  Contract (whole FUNC-I18N-004 boundary):
   --    if no callback is active then
   --       return Msgid (Request);              --  identity, never Msgid_Plural
   --    else
   --       return Active_Translator (Request);  --  verbatim, no post-processing
   --    end if;
   --
   --  With no active callback the result is Msgid unchanged
   --  (identity default, FUNC-I18N-003).  With a callback installed, the
   --  result is the callback's return value, to be rendered VERBATIM by the
   --  caller: the framework never post-processes, substitutes {N} tokens,
   --  or selects plural forms (FUNC-I18N-004).  The seam is total — no
   --  failure path, no exceptions; a callback that raises propagates to the
   --  caller like any Renderer_Func override (documented posture, not
   --  policed by the framework).
   --
   --  @param Request The message to translate (Kind, Msgid, and — per
   --                    Kind — Msgctxt / Msgid_Plural + N / Params)
   --  @return The text the caller must render verbatim
   --  @relation(FUNC-I18N-001) @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   function Translate (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => Off;

   --  True when a callback is currently active (installed via Activate and
   --  not yet deactivated).  @relation(FUNC-I18N-003)
   function Active_Translation_Installed return Boolean;

   ---------------------------------------------------------------------------
   --  Translator Failure Containment  @relation(FUNC-I18N-003)
   ---------------------------------------------------------------------------

   --  What a call-site helper does when the translator raises
   --  (Call_Sites.Consult, ADR-0042).  Propagate: the exception reaches the
   --  caller, as Translate always did (standalone Generate_Help).  Fallback:
   --  the helper returns its own Default, the translator is disabled for the
   --  rest of the run, and the observer (when installed) is told.  Set by the
   --  run; outside a run the policy is Propagate.
   type Failure_Policy is (Propagate, Fallback);

   --  Receives the name of the exception a translator raised and its bounded
   --  message, both UTF-8.  Installed by the run.  It must not call the
   --  translator (it would recurse into the same failure).  An observer that
   --  raises is ignored: the translator stays disabled and the call returns
   --  its default.
   type Failure_Observer is access procedure (Name : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String);

   ---------------------------------------------------------------------------
   --  Locale Metadata  @relation(FUNC-I18N-002)
   ---------------------------------------------------------------------------

   --  Effective locale of the active seam (empty when no seam is active or
   --  the resolved locale is empty).  Pure metadata: rendering never varies
   --  with the locale while the identity mapping is in effect
   --  (FUNC-I18N-002).
   --
   --  @return The active seam's locale, or "" when none/detected-empty
   --  @relation(FUNC-I18N-002)
   function Get_Active_Locale return Aclida.UTF_8.UTF_8_String;

   --  Pure normalization: primary language subtag of a POSIX locale value.
   --
   --  "fr_FR.UTF-8" -> "fr"; "sr_RS@latin" -> "sr"; "C", "POSIX", and any
   --  value starting "C." / "POSIX." -> "" (gettext "untranslated"
   --  semantics; lowercase "c" / "posix" accepted, ASCII letters folded);
   --  "" -> "".  Territory subtags are dropped: applications needing
   --  territory-specific catalogs (pt_BR vs pt_PT) read the raw environment
   --  themselves — the framework does not consult LANGUAGE.  No side
   --  effects, no environment access.
   --
   --  SPARK Verification: pure function over its input; ASCII-bound index
   --  arithmetic via Character_Type ('Val/'Pos) only; backend-portable by
   --  construction.
   --
   --  @param Raw Raw locale value (e.g. "fr_FR.UTF-8")
   --  @return The normalized primary language subtag (possibly empty)
   --  @relation(FUNC-I18N-002)
   function Normalize_Locale (Raw : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => On, Post => Normalize_Locale'Result'Length <= Raw'Length;

   --  Environment detection, LC_ALL > LC_MESSAGES > LANG: the first
   --  variable that is set and non-empty wins; none -> "".  Read through
   --  Aclida.CLI.Env_Text (Aclida.CLI.Env_Text — the
   --  Completion.Shells.Detect bridge).  Never mutates the environment.
   --  Returns the normalized value (Normalize_Locale applied).
   --
   --  Side Effects: reads the process environment (external effect).
   --
   --  @return The normalized detected locale, or "" when unset
   --  @relation(FUNC-I18N-002)
   function Detect_Locale return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => Off;

private

   ---------------------------------------------------------------------------
   --  Stored Texts  (ADR-0045: the UTF-8 storage of the seam)
   ---------------------------------------------------------------------------

   --  The texts of a request: Msgid, Msgctxt and Msgid_Plural.
   type Request_Texts is record
      Msgid        : Aclida.UTF_8_Storage.Stored_String;
      Msgctxt      : Aclida.UTF_8_Storage.Stored_String;
      Msgid_Plural : Aclida.UTF_8_Storage.Stored_String;
   end record;

   --  The ordered parameters: at most Max_Translation_Params cells, the first
   --  Count of them in use.  A cell past Count is never read.
   type Param_Cells is array (1 .. Max_Translation_Params) of Aclida.UTF_8_Storage.Stored_String;

   type Param_Collection is record
      Cells : Param_Cells;
      Count : Translation_Param_Count := 0;
   end record;

   --  A translated text: its msgid, msgctxt and parameters beside the
   --  rendered text.
   type Translated_Text is record
      Msgid   : Aclida.UTF_8_Storage.Stored_String;
      Msgctxt : Aclida.UTF_8_Storage.Stored_String;
      Params  : Param_Collection;
      Text    : Aclida.UTF_8_Storage.Stored_String;
   end record;

   No_Text : constant Translated_Text := (others => <>);

   ---------------------------------------------------------------------------
   --  Token Scan
   --
   --  Private scanning core of Compose_Identity: recognizes a `{` + one or
   --  two decimal digits + `}` token at First.  Anything else sets
   --  Found = False, and the caller copies the `{` verbatim.
   ---------------------------------------------------------------------------

   type Token_Scan is record
      Found : Boolean := False;
      Last  : Natural := 0;   --  index of the closing '}'
      Index : Natural := 0;   --  decimal k, < 100
   end record;

   --  Scan a token starting at Text (First).
   --
   --  Pre: First is in Text'Range and Text (First) = '{'.
   --  Post: when Found, Last is an in-range index after First that holds the
   --  closing '}', and Index is below 100 (at most two digits rule out
   --  overflow by construction).  Text is a plain String: only ASCII octets
   --  are read, so the scan needs no UTF-8 well-formedness fact.
   --
   --  @param Text  The template being scanned (ASCII token octets, UTF-8 elsewhere)
   --  @param First The index of the opening '{'
   --  @return The scan result
   function Scan_Token (Text : String; First : Positive) return Token_Scan
   with
     SPARK_Mode => On,
     Pre        => First in Text'Range and then Text (First) = '{',
     --@covers llr_16_i18n.7
     Post       =>
       (if Scan_Token'Result.Found
        then
          Scan_Token'Result.Last in Text'Range
          and then Scan_Token'Result.Last > First
          and then Text (Scan_Token'Result.Last) = '}'
          and then Scan_Token'Result.Index < 100);

   --  The text of Request selected for composition (Msgid, or Msgid_Plural for
   --  a plural request with N /= 1).
   function Selected_Template (Request : Translation_Request) return Aclida.UTF_8.UTF_8_String
   with
     SPARK_Mode => On,
     Global     => null,
     Post       =>
       Selected_Template'Result'First = 1
       and then Selected_Template'Result
                = (if Request.Kind = Message_Plural and then Request.N /= 1
                   then Msgid_Plural (Request)
                   else Msgid (Request));

end Aclida.CLI.I18n;
