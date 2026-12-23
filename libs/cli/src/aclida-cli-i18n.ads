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
--      which gettext primitive the call corresponds to; unused fields are
--      Empty_String / 0 by convention.
--    * D2 (active seam as process state): the currently-active
--      Translation_Func + resolved locale live as package state installed
--      at pipeline entry, mirroring the existing Current_Root package
--      variable in Root_Command — the framework is explicitly not
--      thread-safe and single-rooted.  Consultation sites (annotation
--      helpers inside the renderer, Errors factories) do not receive the
--      root, so threading Root_Command_Access through them would couple
--      Errors to Root_Command (cycle risk).
--    * msgid = source string (never an invented key): every IR-carried
--      translatable datum already carries its msgid, so this package owns
--      no message inventory and no key registry (FUNC-I18N-001).
--    * The callback structurally cannot receive the locale:
--      Translation_Request has no locale field (FUNC-I18N-002).  Locale is
--      metadata for the host, read via Get_Active_Locale or
--      Root_Command.Get_Locale.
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
--                   Translation_Request (definite record),
--                   Normalize_Locale (pure function of its input) and
--                   Active_Translation_Installed.  Indirect calls
--                   (Translate), package-state mutation (Activate,
--                   Deactivate) and environment reads (Detect_Locale) are
--                   isolated in subprogram-level SPARK_Mode => Off islands,
--                   following the Renderer_Func / Invoke_Hook_Internal seam
--                   pattern (ADR-0003).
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
--    - ADR-0006: String_Type-only public API; Aclida.CLI.Env_Text as
--      the sole environment bridge
--    - ADR-0003: SPARK_Mode island pattern for access-to-function seams
--    - ADR-0015: captured callback handles, no name/index lookup
--    - ADR-0023/0024/0025: extraction and doc-tool output stay external

with Aclida.UTF_8;
with String_Types; use String_Types;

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

   --  Ordered parameters for templated messages (FUNC-I18N-004): values,
   --  counters, names — unformatted, unlocalized, in the fixed per-msgid
   --  order of the published message inventory.  Only the prefix
   --  Params (1 .. Param_Count) is meaningful.
   type Message_Param_Array is array (1 .. Max_Translation_Params) of String_Type;

   --  One translation request: everything a host catalog needs.  Msgid is
   --  the canonical en-US source string (a template with {N} slots when
   --  parameterized); Msgctxt is non-empty only for Message_Contextual;
   --  the (Msgid, Msgid_Plural, N) tuple is complete only for
   --  Message_Plural — N travels AS-IS and is never used by the framework
   --  to pre-select a plural form (FUNC-I18N-004).  The record has no
   --  locale field: the callback structurally cannot receive the locale
   --  (FUNC-I18N-002).  @relation(FUNC-I18N-001) @relation(FUNC-I18N-004)
   type Translation_Request is record
      Kind         : Translation_Kind := Message_Simple;
      Msgid        : String_Type;                     --  canonical en-US source string
      Msgctxt      : String_Type := Empty_String;     --  non-empty only for Message_Contextual
      Msgid_Plural : String_Type := Empty_String;     --  non-empty only for Message_Plural
      N            : Natural := 0;                --  count for Message_Plural (as-is, never used to select)
      Params       : Message_Param_Array;             --  ordered parameters (FUNC-I18N-004)
      Param_Count  : Translation_Param_Count := 0;
   end record;

   --  Host-installed translation callback.  Follows the Renderer_Func
   --  precedent (access-to-subprogram types are named *_Func; *_Ptr is
   --  reserved for access-to-object).  Declared in the spec so Root_Command
   --  (storage) and every call site share the type without a package
   --  cycle.  @relation(FUNC-I18N-003)
   type Translation_Func is access function (Request : Translation_Request) return String_Type;

   --  Identity composition for a translation callback that overrides only
   --  some msgids and delegates every other request to it (llr_16_i18n.7).
   --
   --  Selects Request.Msgid, or for a Message_Plural request Request.Msgid
   --  when Request.N = 1 and Request.Msgid_Plural otherwise, and returns it
   --  with every `{k}` token whose decimal index k is less than
   --  Request.Param_Count replaced by Request.Params (k + 1) and every other
   --  character — an out-of-range or malformed token included — copied
   --  verbatim.  Total, with no precondition: if the composed result would
   --  exceed the representational length limit of String_Type, the selected
   --  template is returned unchanged (a defined, non-raising fallback).
   --
   --  @param Request The message to compose (Msgid or plural pick + params)
   --  @return The selected template with in-range {k} tokens substituted
   function Compose_Identity (Request : Translation_Request) return String_Type
   with
     SPARK_Mode => On,
     --@covers llr_16_i18n.7
     Post       =>
       (if Request.Param_Count = 0 and then Request.Kind /= Message_Plural
        then Length (Compose_Identity'Result) = Length (Request.Msgid));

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
   type Translated_Text is record
      Msgid       : String_Type := Empty_String;
      Msgctxt     : String_Type := Empty_String;
      Params      : Message_Param_Array;
      Param_Count : Translation_Param_Count := 0;
      Text        : String_Type := Empty_String;
   end record;

   --  The empty text (no label, no message).
   No_Text : constant Translated_Text := (others => <>);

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
   --       return Request.Msgid;                 --  identity, never Msgid_Plural
   --    else
   --       return Active_Translator (Request);   --  verbatim, no post-processing
   --    end if;
   --
   --  With no active callback the result is Request.Msgid unchanged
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
   function Translate (Request : Translation_Request) return String_Type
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
   --  message.  Installed by the run.  It must not call the translator (it
   --  would recurse into the same failure).  An observer that raises is
   --  ignored: the translator stays disabled and the call returns its default.
   type Failure_Observer is access procedure (Name : String_Type; Message : String_Type);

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
   --  Post: when Found, Last is an in-range index after First and Index is
   --  below 100 (at most two digits rule out overflow by construction).
   --
   --  @param Text  The template being scanned
   --  @param First The index of the opening '{'
   --  @return The scan result
   function Scan_Token (Text : Wide_Wide_String; First : Positive) return Token_Scan
   with
     SPARK_Mode => On,
     Pre        => First in Text'Range and then Text (First) = '{',
     --@covers llr_16_i18n.7
     Post       =>
       (if Scan_Token'Result.Found
        then
          Scan_Token'Result.Last in Text'Range
          and then Scan_Token'Result.Last > First
          and then Scan_Token'Result.Index < 100);

end Aclida.CLI.I18n;
