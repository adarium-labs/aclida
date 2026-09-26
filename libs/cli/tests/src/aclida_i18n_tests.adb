-------------------------------------------------------------------------------
--  Aclida_I18n_Tests - Unit Tests for the i18n Translation Seam (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-I18N-001) -- gettext-friendly extension point, msgid =
--                                source string
--    @relation(FUNC-I18N-002) -- locale detection, override, normalization
--    @relation(FUNC-I18N-003) -- translation callback seam, identity by
--                                default
--    @relation(FUNC-I18N-004) -- parameters passed AS-IS, framework never
--                                formats

with AUnit.Assertions;
with AUnit.Test_Caller;

with String_Types; use String_Types;
with String_Types.Environment;

with Aclida.CLI.I18n;
with Aclida.CLI.Commands.Root_Command;

package body Aclida_I18n_Tests is

   use AUnit.Assertions;

   package I18n renames Aclida.CLI.I18n;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Env renames String_Types.Environment;

   use type I18n.Translation_Kind;
   use type I18n.Translation_Func;

   ---------------------------------------------------------------------------
   --  Test Callbacks and Recording State
   --
   --  Library-level access-to-function callbacks (captured-handle
   --  discipline, ADR-0015).  Every test that installs a callback ends
   --  with I18n.Deactivate so the process-wide seam never leaks into
   --  another test.
   ---------------------------------------------------------------------------

   --  Number of times the recording callback was invoked.
   Callback_Call_Count : Natural := 0;

   --  Fields of the last request seen by the recording callback (the
   --  seam must forward every field exactly as sent).
   Last_Kind         : I18n.Translation_Kind        := I18n.Message_Simple;
   Last_Msgid        : String_Type                  := Empty_String;
   Last_Msgctxt      : String_Type                  := Empty_String;
   Last_Msgid_Plural : String_Type                  := Empty_String;
   Last_N            : Natural                      := 0;
   Last_Params       : I18n.Message_Param_Array     := [others => Empty_String];
   Last_Param_Count  : I18n.Translation_Param_Count := 0;

   procedure Reset_Recording is
   begin
      Callback_Call_Count := 0;
      Last_Kind           := I18n.Message_Simple;
      Last_Msgid          := Empty_String;
      Last_Msgctxt        := Empty_String;
      Last_Msgid_Plural   := Empty_String;
      Last_N              := 0;
      Last_Params         := [others => Empty_String];
      Last_Param_Count    := 0;
   end Reset_Recording;

   --  Record every request field verbatim and return a fixed marker.  The
   --  marker is not the msgid, so an assertion on "RECORDED" proves the
   --  framework rendered the callback's return value verbatim.
   function Recording_Translate (Request : I18n.Translation_Request) return String_Type is
   begin
      Callback_Call_Count := Callback_Call_Count + 1;
      Last_Kind           := Request.Kind;
      Last_Msgid          := Request.Msgid;
      Last_Msgctxt        := Request.Msgctxt;
      Last_Msgid_Plural   := Request.Msgid_Plural;
      Last_N              := Request.N;
      Last_Params         := Request.Params;
      Last_Param_Count    := Request.Param_Count;
      return To_String_Type ("RECORDED");
   end Recording_Translate;

   --  Return a value full of placeholder-like tokens: the framework must
   --  render it verbatim without expanding anything (FUNC-I18N-004).
   function Marker_Translate (Request : I18n.Translation_Request) return String_Type is
      pragma Unreferenced (Request);
   begin
      return To_String_Type ("[verbatim] {0} %s {1} <n>");
   end Marker_Translate;

   --  Stub French catalog backed by a small in-test table, keyed the way a
   --  host gettext catalog would be.  Unknown msgids — and unknown
   --  (msgctxt, msgid) pairs — return the msgid VERBATIM: that is the
   --  host-side pass-through convention (gettext returns the msgid when no
   --  translation exists), and the framework must render that fallback
   --  verbatim (FUNC-I18N-003, FUNC-I18N-004).  All entries are ASCII so
   --  the To_Latin_1 assertions are lossless on every backend.
   function Fr_Translate (Request : I18n.Translation_Request) return String_Type is
   begin
      case Request.Kind is
         when I18n.Message_Contextual =>
            if To_Latin_1 (Request.Msgctxt) = "usage-prefix"
              and then To_Latin_1 (Request.Msgid) = "Usage:"
            then
               return To_String_Type ("Utilisation :");
            elsif To_Latin_1 (Request.Msgctxt) = "builtin-description"
              and then To_Latin_1 (Request.Msgid) = "Display this help message and exit"
            then
               return To_String_Type ("Affiche ce message d'aide et quitte");
            else
               return Request.Msgid;  --  unknown (msgctxt, msgid) pair -> msgid verbatim
            end if;
         when I18n.Message_Simple =>
            if To_Latin_1 (Request.Msgid) = "Show verbose output" then
               return To_String_Type ("Affiche la sortie verbeuse");
            else
               return Request.Msgid;  --  unknown msgid -> verbatim
            end if;
         when I18n.Message_Plural =>
            return Request.Msgid;
      end case;
   end Fr_Translate;

   ---------------------------------------------------------------------------
   --  Request Builder Helpers
   ---------------------------------------------------------------------------

   --  Simple gettext(msgid) request; Msgctxt / Msgid_Plural empty by
   --  convention, N = 0, no parameters.
   function Make_Simple (Msgid : String) return I18n.Translation_Request is
     ((Kind         => I18n.Message_Simple,
       Msgid        => To_String_Type (Msgid),
       Msgctxt      => Empty_String,
       Msgid_Plural => Empty_String,
       N            => 0,
       Params       => [others => Empty_String],
       Param_Count  => 0));

   --  pgettext(msgctxt, msgid) request.
   function Make_Contextual (Msgctxt : String; Msgid : String) return I18n.Translation_Request is
     ((Kind         => I18n.Message_Contextual,
       Msgid        => To_String_Type (Msgid),
       Msgctxt      => To_String_Type (Msgctxt),
       Msgid_Plural => Empty_String,
       N            => 0,
       Params       => [others => Empty_String],
       Param_Count  => 0));

   --  ngettext(msgid, msgid_plural, n) request: the count travels AS-IS and
   --  the framework must never pre-select a plural form (FUNC-I18N-004).
   function Make_Plural (Msgid : String; Msgid_Plural : String; N : Natural) return I18n.Translation_Request is
     ((Kind         => I18n.Message_Plural,
       Msgid        => To_String_Type (Msgid),
       Msgctxt      => Empty_String,
       Msgid_Plural => To_String_Type (Msgid_Plural),
       N            => N,
       Params       => [others => Empty_String],
       Param_Count  => 0));

   --  Parameterized request mirroring a published-inventory entry
   --  (tech-spec i18n.md §4.6.H): the arity template carries (name,
   --  expected, got) in that fixed order, as a contextual message.
   function Make_Parameterized
     (Msgid   : String;
      Param_1 : String;
      Param_2 : String;
      Param_3 : String) return I18n.Translation_Request
   is
     ((Kind         => I18n.Message_Contextual,
       Msgid        => To_String_Type (Msgid),
       Msgctxt      => To_String_Type ("error"),
       Msgid_Plural => Empty_String,
       N            => 0,
       Params       => [1 => To_String_Type (Param_1),
                        2 => To_String_Type (Param_2),
                        3 => To_String_Type (Param_3),
                        others => Empty_String],
       Param_Count  => 3));

   ---------------------------------------------------------------------------
   --  Environment Expectation Helper
   --
   --  READ-ONLY replica of the documented detection algorithm
   --  (FUNC-I18N-002): LC_ALL > LC_MESSAGES > LANG, the first variable
   --  that is set AND non-empty wins, normalized.  The suite never mutates
   --  the environment (String_Types.Environment cannot be sandboxed
   --  per-process; no Set_Env / Clear_Env here), so detection assertions
   --  compare against this replica and stay environment-independent: both
   --  sides are "" in a bare CI environment.
   ---------------------------------------------------------------------------

   function Env_Expected_Locale return String_Type is
   begin
      if Env.Env_Exists (To_String_Type ("LC_ALL"))
        and then not Is_Empty (Env.Get_Env (To_String_Type ("LC_ALL")))
      then
         return I18n.Normalize_Locale (Env.Get_Env (To_String_Type ("LC_ALL")));
      end if;
      if Env.Env_Exists (To_String_Type ("LC_MESSAGES"))
        and then not Is_Empty (Env.Get_Env (To_String_Type ("LC_MESSAGES")))
      then
         return I18n.Normalize_Locale (Env.Get_Env (To_String_Type ("LC_MESSAGES")));
      end if;
      if Env.Env_Exists (To_String_Type ("LANG"))
        and then not Is_Empty (Env.Get_Env (To_String_Type ("LANG")))
      then
         return I18n.Normalize_Locale (Env.Get_Env (To_String_Type ("LANG")));
      end if;
      return Empty_String;
   end Env_Expected_Locale;

   ---------------------------------------------------------------------------
   --  Test Cases - Identity by Default (FUNC-I18N-003)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-I18N-003)
   procedure Test_Translate_Identity_When_No_Callback_Installed (T : in out I18n_Test) is
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      I18n.Deactivate;
      Result := I18n.Translate (Make_Simple ("Options:"));
      Assert
        (To_Latin_1 (Result) = "Options:",
         String'("Identity default: Translate shall return the msgid unchanged,")
           & String'(" got '") & To_Latin_1 (Result) & String'("'"));
   end Test_Translate_Identity_When_No_Callback_Installed;

   --  @relation(FUNC-I18N-003)
   procedure Test_Translate_Identity_Returns_Msgid_Never_Msgid_Plural (T : in out I18n_Test) is
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      I18n.Deactivate;
      Result := I18n.Translate (Make_Plural ("file", "files", 2));
      Assert
        (To_Latin_1 (Result) = "file",
         String'("Identity default shall return Msgid, never Msgid_Plural,")
           & String'(" got '") & To_Latin_1 (Result) & String'("'"));
   end Test_Translate_Identity_Returns_Msgid_Never_Msgid_Plural;

   --  @relation(FUNC-I18N-003)
   procedure Test_Active_Translation_Installed_False_By_Default (T : in out I18n_Test) is
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      Assert
        (not I18n.Active_Translation_Installed,
         "Active_Translation_Installed shall be False with no callback installed");
   end Test_Active_Translation_Installed_False_By_Default;

   --  @relation(FUNC-I18N-002)
   procedure Test_Active_Locale_Empty_When_No_Seam_Active (T : in out I18n_Test) is
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      Assert
        (To_Latin_1 (I18n.Get_Active_Locale) = "",
         "Get_Active_Locale shall be empty when no seam is active");
   end Test_Active_Locale_Empty_When_No_Seam_Active;

   ---------------------------------------------------------------------------
   --  Test Cases - Callback Round-Trip with a Stub fr Catalog
   --  (FUNC-I18N-003, FUNC-I18N-004)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   procedure Test_Translate_Invokes_Installed_Callback_Simple_Msgid (T : in out I18n_Test) is
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      I18n.Deactivate;
      I18n.Activate (Fr_Translate'Access, To_String_Type ("fr"));
      Result := I18n.Translate (Make_Simple ("Show verbose output"));
      Assert
        (To_Latin_1 (Result) = "Affiche la sortie verbeuse",
         String'("An installed callback shall map a simple message by msgid,")
           & String'(" got '") & To_Latin_1 (Result) & String'("'"));
      I18n.Deactivate;
   end Test_Translate_Invokes_Installed_Callback_Simple_Msgid;

   --  @relation(FUNC-I18N-001) @relation(FUNC-I18N-003)
   procedure Test_Translate_Contextual_Matches_Msgctxt_And_Msgid (T : in out I18n_Test) is
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      I18n.Deactivate;
      I18n.Activate (Fr_Translate'Access, To_String_Type ("fr"));
      Result := I18n.Translate (Make_Contextual ("usage-prefix", "Usage:"));
      Assert
        (To_Latin_1 (Result) = "Utilisation :",
         String'("A contextual message shall match on (msgctxt, msgid),")
           & String'(" got '") & To_Latin_1 (Result) & String'("'"));
      I18n.Deactivate;
   end Test_Translate_Contextual_Matches_Msgctxt_And_Msgid;

   --  @relation(FUNC-I18N-003)
   --  Same msgid, different msgctxt: the pair is unknown in the stub
   --  catalog, so the HOST falls back to the msgid verbatim (host-side
   --  pass-through convention).  The framework must render that fallback
   --  verbatim — it never invents a translation of its own.
   procedure Test_Translate_Context_Mismatch_Returns_Msgid_Verbatim (T : in out I18n_Test) is
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      I18n.Deactivate;
      I18n.Activate (Fr_Translate'Access, To_String_Type ("fr"));
      Result := I18n.Translate (Make_Contextual ("error", "Usage:"));
      Assert
        (To_Latin_1 (Result) = "Usage:",
         String'("Unknown (msgctxt, msgid) pair shall render the msgid verbatim,")
           & String'(" got '") & To_Latin_1 (Result) & String'("'"));
      I18n.Deactivate;
   end Test_Translate_Context_Mismatch_Returns_Msgid_Verbatim;

   --  @relation(FUNC-I18N-003)
   procedure Test_Translate_Unknown_Msgid_Returned_Verbatim (T : in out I18n_Test) is
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      I18n.Deactivate;
      I18n.Activate (Fr_Translate'Access, To_String_Type ("fr"));
      Result := I18n.Translate (Make_Simple ("This msgid has no catalog entry"));
      Assert
        (To_Latin_1 (Result) = "This msgid has no catalog entry",
         String'("Unknown msgid shall be returned verbatim (host pass-through convention),")
           & String'(" got '") & To_Latin_1 (Result) & String'("'"));
      I18n.Deactivate;
   end Test_Translate_Unknown_Msgid_Returned_Verbatim;

   --  @relation(FUNC-I18N-003)
   procedure Test_Deactivate_Restores_Identity_Mapping (T : in out I18n_Test) is
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      I18n.Activate (Fr_Translate'Access, To_String_Type ("fr"));
      I18n.Deactivate;
      Assert (not I18n.Active_Translation_Installed, "Deactivate shall clear the active seam");
      Assert
        (To_Latin_1 (I18n.Translate (Make_Simple ("Options:"))) = "Options:",
         "Deactivate shall restore the identity mapping");
   end Test_Deactivate_Restores_Identity_Mapping;

   --  @relation(FUNC-I18N-003)
   --  Per the .ads contract a null Translator installs the identity
   --  mapping — the Deactivate equivalent.
   procedure Test_Activate_Null_Translator_Behaves_As_Identity (T : in out I18n_Test) is
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      I18n.Activate (null, To_String_Type ("fr"));
      Assert
        (not I18n.Active_Translation_Installed,
         "Activate with a null Translator is the Deactivate equivalent: no callback active");
      Assert
        (To_Latin_1 (I18n.Translate (Make_Simple ("Options:"))) = "Options:",
         "Activate with a null Translator shall behave as identity");
      I18n.Deactivate;
   end Test_Activate_Null_Translator_Behaves_As_Identity;

   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-002)
   procedure Test_Active_Translation_Installed_True_After_Activate (T : in out I18n_Test) is
      pragma Unreferenced (T);
      Active_Locale : String_Type;
   begin
      I18n.Deactivate;
      I18n.Activate (Fr_Translate'Access, To_String_Type ("fr"));
      Assert (I18n.Active_Translation_Installed, "Activate with a callback shall install the seam");
      Active_Locale := I18n.Get_Active_Locale;
      Assert
        (To_Latin_1 (Active_Locale) = "fr",
         String'("Activate shall expose the effective locale metadata,")
           & String'(" got '") & To_Latin_1 (Active_Locale) & String'("'"));
      I18n.Deactivate;
   end Test_Active_Translation_Installed_True_After_Activate;

   ---------------------------------------------------------------------------
   --  Test Cases - Plural Tuple Transmission (FUNC-I18N-004)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-I18N-004)
   procedure Test_Plural_Tuple_Transmitted_Exactly_As_Sent (T : in out I18n_Test) is
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      I18n.Deactivate;
      I18n.Activate (Recording_Translate'Access, To_String_Type ("fr"));
      Reset_Recording;
      Result := I18n.Translate (Make_Plural ("file", "files", 1));
      Assert
        (Callback_Call_Count = 1,
         "Translate shall invoke the callback exactly once for a plural request");
      Assert (Last_Kind = I18n.Message_Plural, "A plural request shall arrive with Kind = Message_Plural");
      Assert (To_Latin_1 (Last_Msgid) = "file", "The msgid shall be transmitted exactly as sent");
      Assert (To_Latin_1 (Last_Msgid_Plural) = "files", "The msgid_plural shall be transmitted exactly as sent");
      Assert (Last_N = 1, "The count n shall be transmitted exactly as sent");
      Assert
        (To_Latin_1 (Result) = "RECORDED",
         String'("The callback's return value shall be rendered verbatim")
           & String'(" (not the msgid, not a selected plural form)"));
      I18n.Deactivate;
   end Test_Plural_Tuple_Transmitted_Exactly_As_Sent;

   --  @relation(FUNC-I18N-004)
   --  The framework never pre-selects a plural form: the callback receives
   --  n as-is for every value and its return is rendered verbatim.
   procedure Test_Plural_Count_Forwarded_As_Is_For_All_Values (T : in out I18n_Test) is
      pragma Unreferenced (T);
      Counts : constant array (1 .. 4) of Natural := [0, 1, 2, 100];
      Result : String_Type;
   begin
      I18n.Deactivate;
      I18n.Activate (Recording_Translate'Access, To_String_Type ("fr"));
      for C of Counts loop
         Reset_Recording;
         Result := I18n.Translate (Make_Plural ("file", "files", C));
         Assert
           (Last_N = C,
            String'("The count n shall arrive as-is for n =") & Natural'Image (C)
              & String'(", got") & Natural'Image (Last_N));
         Assert
           (To_Latin_1 (Result) = "RECORDED",
            String'("The callback's return shall be rendered verbatim for n =")
              & Natural'Image (C));
      end loop;
      I18n.Deactivate;
   end Test_Plural_Count_Forwarded_As_Is_For_All_Values;

   ---------------------------------------------------------------------------
   --  Test Cases - Parameter Passing (FUNC-I18N-004)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-I18N-004)
   --  The recording callback plays the role of a positional-echo callback:
   --  the recorded fields are asserted against the values sent, proving
   --  the parameters travel AS-IS in the documented (fixed) order.
   procedure Test_Params_Arrive_As_Is_In_Documented_Order (T : in out I18n_Test) is
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      I18n.Deactivate;
      I18n.Activate (Recording_Translate'Access, To_String_Type ("fr"));
      Reset_Recording;
      Result :=
        I18n.Translate
          (Make_Parameterized
             (Msgid   => "Argument '{0}' expects {1} value(s), but got {2}",
              Param_1 => "verbose",
              Param_2 => "2",
              Param_3 => "5"));
      Assert
        (Callback_Call_Count = 1,
         "Translate shall invoke the callback exactly once for a parameterized message");
      Assert (Last_Param_Count = 3, "Param_Count shall arrive as sent (3 parameters)");
      Assert
        (To_Latin_1 (Last_Params (1)) = "verbose",
         "Parameter 1 (name) shall arrive first, AS-IS and unformatted");
      Assert
        (To_Latin_1 (Last_Params (2)) = "2",
         "Parameter 2 (expected) shall arrive second, AS-IS and unformatted");
      Assert
        (To_Latin_1 (Last_Params (3)) = "5",
         "Parameter 3 (got) shall arrive third, AS-IS and unformatted");
      Assert
        (To_Latin_1 (Last_Msgid) = "Argument '{0}' expects {1} value(s), but got {2}",
         String'("The msgid template shall travel untouched:")
           & String'(" the framework never substitutes {N} tokens itself"));
      Assert
        (To_Latin_1 (Result) = "RECORDED",
         String'("The callback's return value shall be rendered verbatim:")
           & String'(" no framework-side interpolation"));
      I18n.Deactivate;
   end Test_Params_Arrive_As_Is_In_Documented_Order;

   --  @relation(FUNC-I18N-004)
   procedure Test_Unset_Params_Beyond_Count_Not_Repacked (T : in out I18n_Test) is
      pragma Unreferenced (T);
      Req    : I18n.Translation_Request := Make_Simple ("{0}-only template");
      Result : String_Type;
   begin
      Req.Param_Count := 1;
      Req.Params (1)  := To_String_Type ("only-value");
      Req.Params (2)  := To_String_Type ("UNSET-SENTINEL");
      I18n.Deactivate;
      I18n.Activate (Recording_Translate'Access, To_String_Type ("fr"));
      Reset_Recording;
      Result := I18n.Translate (Req);
      Assert
        (Last_Param_Count = 1,
         "Param_Count shall be forwarded as-is when it is below Max_Translation_Params");
      Assert
        (To_Latin_1 (Last_Params (1)) = "only-value",
         "The meaningful prefix Params (1 .. Param_Count) shall arrive as sent");
      Assert
        (To_Latin_1 (Result) = "RECORDED",
         String'("The callback's return value shall be rendered verbatim")
           & String'(" even with a partial parameter prefix"));
      --  Per the .ads contract only the prefix Params (1 .. Param_Count) is
      --  meaningful; the framework forwards the record as-is and never
      --  repacks or truncates the tail.
      I18n.Deactivate;
   end Test_Unset_Params_Beyond_Count_Not_Repacked;

   --  @relation(FUNC-I18N-004)
   procedure Test_Callback_Return_Rendered_Verbatim_No_Token_Expansion (T : in out I18n_Test) is
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      I18n.Deactivate;
      I18n.Activate (Marker_Translate'Access, To_String_Type ("fr"));
      Result := I18n.Translate (Make_Simple ("anything"));
      Assert
        (To_Latin_1 (Result) = "[verbatim] {0} %s {1} <n>",
         String'("The callback's return shall be rendered verbatim: no {N}/%s token expansion,")
           & String'(" got '") & To_Latin_1 (Result) & String'("'"));
      I18n.Deactivate;
   end Test_Callback_Return_Rendered_Verbatim_No_Token_Expansion;

   --  @relation(FUNC-I18N-001) @relation(FUNC-I18N-004)
   procedure Test_Simple_Request_Fields_Forwarded_Without_Post_Processing (T : in out I18n_Test) is
      pragma Unreferenced (T);
      Result : String_Type;
   begin
      I18n.Deactivate;
      I18n.Activate (Recording_Translate'Access, To_String_Type ("fr"));
      Reset_Recording;
      Result := I18n.Translate (Make_Simple ("Plain message"));
      Assert
        (Callback_Call_Count = 1,
         "Translate shall invoke the callback exactly once for a simple request");
      Assert
        (Last_Kind = I18n.Message_Simple,
         "A simple request shall arrive with Kind = Message_Simple");
      Assert
        (To_Latin_1 (Last_Msgid) = "Plain message",
         "The msgid shall be forwarded without post-processing");
      Assert
        (To_Latin_1 (Last_Msgctxt) = "",
         "Msgctxt shall remain empty for a simple request (never synthesized)");
      Assert
        (To_Latin_1 (Last_Msgid_Plural) = "",
         "Msgid_Plural shall remain empty for a simple request");
      Assert (Last_N = 0, "N shall remain 0 for a simple request");
      Assert (Last_Param_Count = 0, "Param_Count shall remain 0 for a simple request");
      Assert
        (To_Latin_1 (Result) = "RECORDED",
         "The callback's return value shall be rendered verbatim");
      I18n.Deactivate;
   end Test_Simple_Request_Fields_Forwarded_Without_Post_Processing;

   ---------------------------------------------------------------------------
   --  Test Cases - Locale Detection, Override, Normalization (FUNC-I18N-002)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-I18N-002)
   procedure Test_Normalize_Locale_Primary_Subtag_Table (T : in out I18n_Test) is
      pragma Unreferenced (T);

      type Locale_Case is record
         Raw      : String_Type;
         Expected : String_Type;
      end record;

      --  Table-driven cases from the approved spec (FUNC-I18N-002 + tech
      --  spec i18n.md §4.3): territory subtags dropped, codeset and
      --  modifier stripped, C/POSIX -> "" (gettext "untranslated"
      --  semantics, lowercase c/posix accepted via backend To_Lower).
      Locale_Table : constant array (1 .. 13) of Locale_Case :=
        [(To_String_Type ("fr_FR.UTF-8"), To_String_Type ("fr")),
         (To_String_Type ("en_US.UTF-8"), To_String_Type ("en")),
         (To_String_Type ("de_DE"), To_String_Type ("de")),
         (To_String_Type ("C"), Empty_String),
         (To_String_Type ("POSIX"), Empty_String),
         (To_String_Type ("C.UTF-8"), Empty_String),
         (To_String_Type ("c.UTF-8"), Empty_String),
         (To_String_Type ("c"), Empty_String),
         (To_String_Type ("posix"), Empty_String),
         (Empty_String, Empty_String),
         (To_String_Type ("fr_FR@euro"), To_String_Type ("fr")),
         (To_String_Type ("fr"), To_String_Type ("fr")),
         (To_String_Type ("sr_RS@latin"), To_String_Type ("sr"))];

      Result : String_Type;
   begin
      for Lc of Locale_Table loop
         Result := I18n.Normalize_Locale (Lc.Raw);
         Assert
           (To_Latin_1 (Result) = To_Latin_1 (Lc.Expected),
            String'("Normalize_Locale ('") & To_Latin_1 (Lc.Raw)
              & String'("') expected '") & To_Latin_1 (Lc.Expected)
              & String'("', got '") & To_Latin_1 (Result) & String'("'"));
      end loop;
   end Test_Normalize_Locale_Primary_Subtag_Table;

   --  @relation(FUNC-I18N-002)
   --  Read-only environment access (no mutation): the expectation is a
   --  test-side replica of the documented precedence algorithm, so the
   --  assertion holds whatever the environment contains ("" in bare CI).
   procedure Test_Detect_Locale_Follows_Documented_Precedence (T : in out I18n_Test) is
      pragma Unreferenced (T);
      Expected : constant String_Type := Env_Expected_Locale;
      First    : String_Type;
      Second   : String_Type;
   begin
      First  := I18n.Detect_Locale;
      Second := I18n.Detect_Locale;
      Assert
        (To_Latin_1 (First) = To_Latin_1 (Second),
         String'("Detect_Locale shall be stable across consecutive queries,")
           & String'(" got '") & To_Latin_1 (First) & String'("' then '")
           & To_Latin_1 (Second) & String'("'"));
      Assert
        (To_Latin_1 (First) = To_Latin_1 (Expected),
         String'("Detect_Locale shall follow LC_ALL > LC_MESSAGES > LANG precedence with normalization,")
           & String'(" expected '") & To_Latin_1 (Expected) & String'("', got '")
           & To_Latin_1 (First) & String'("'"));
   end Test_Detect_Locale_Follows_Documented_Precedence;

   --  @relation(FUNC-I18N-002)
   procedure Test_Root_Set_Locale_Override_Roundtrip (T : in out I18n_Test) is
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => Empty_String);
      Got : String_Type;
   begin
      Root.Set_Locale (R, To_String_Type ("fr"));
      Got := Root.Get_Locale (R);
      Assert
        (To_Latin_1 (Got) = "fr",
         String'("Set_Locale override shall be readable via Get_Locale,")
           & String'(" got '") & To_Latin_1 (Got) & String'("'"));
      --  "fr-FR" carries no documented separator (no '.', '_', '@'), so it
      --  round-trips as stored under both the raw-storage and the
      --  normalized-storage readings of the contract.
      Root.Set_Locale (R, To_String_Type ("fr-FR"));
      Got := Root.Get_Locale (R);
      Assert
        (To_Latin_1 (Got) = "fr-FR",
         String'("A second override shall replace the first as stored,")
           & String'(" got '") & To_Latin_1 (Got) & String'("'"));
   end Test_Root_Set_Locale_Override_Roundtrip;

   --  @relation(FUNC-I18N-002)
   procedure Test_Root_Set_Locale_Empty_Restores_Detection (T : in out I18n_Test) is
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => Empty_String);
      Expected : constant String_Type := Env_Expected_Locale;
      Got      : String_Type;
   begin
      Root.Set_Locale (R, To_String_Type ("de"));
      Assert
        (To_Latin_1 (Root.Get_Locale (R)) = "de",
         "An explicit override shall take precedence over environment detection");
      Root.Set_Locale (R, Empty_String);
      Got := Root.Get_Locale (R);
      Assert
        (To_Latin_1 (Got) = To_Latin_1 (Expected),
         String'("Setting an empty locale shall restore environment detection")
           & String'(" (LC_ALL > LC_MESSAGES > LANG; '' in a bare CI env),")
           & String'(" expected '") & To_Latin_1 (Expected) & String'("', got '")
           & To_Latin_1 (Got) & String'("'"));
   end Test_Root_Set_Locale_Empty_Restores_Detection;

   --  @relation(FUNC-I18N-002)
   procedure Test_Root_Default_Locale_Matches_Environment_Contract (T : in out I18n_Test) is
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => Empty_String);
      Expected : constant String_Type := Env_Expected_Locale;
      Got      : String_Type;
   begin
      Got := Root.Get_Locale (R);
      Assert
        (To_Latin_1 (Got) = To_Latin_1 (Expected),
         String'("A fresh root's effective locale shall be the normalized detected")
           & String'(" environment locale ('' when none of")
           & String'(" LC_ALL/LC_MESSAGES/LANG is set),")
           & String'(" expected '") & To_Latin_1 (Expected) & String'("', got '")
           & To_Latin_1 (Got) & String'("'"));
   end Test_Root_Default_Locale_Matches_Environment_Contract;

   --  @relation(FUNC-I18N-002)
   procedure Test_Root_Locale_Override_Is_Per_Root (T : in out I18n_Test) is
      pragma Unreferenced (T);
      R1       : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app-one"), Description => Empty_String);
      R2       : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app-two"), Description => Empty_String);
      Expected : constant String_Type := Env_Expected_Locale;
      Got      : String_Type;
   begin
      Root.Set_Locale (R1, To_String_Type ("fr"));
      Assert
        (To_Latin_1 (Root.Get_Locale (R1)) = "fr",
         "The root that set the override shall read it back");
      Got := Root.Get_Locale (R2);
      Assert
        (To_Latin_1 (Got) = To_Latin_1 (Expected),
         String'("The override lives on the root that set it: another root")
           & String'(" keeps its own effective locale,")
           & String'(" got '") & To_Latin_1 (Got) & String'("'"));
   end Test_Root_Locale_Override_Is_Per_Root;

   ---------------------------------------------------------------------------
   --  Test Cases - Root_Command Wiring (FUNC-I18N-002, FUNC-I18N-003)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-I18N-003)
   procedure Test_Root_Get_Translation_Function_Default_Null (T : in out I18n_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => Empty_String);
   begin
      Assert
        (Root.Get_Translation_Function (R) = null,
         "The default translation callback shall be null (identity default)");
   end Test_Root_Get_Translation_Function_Default_Null;

   --  @relation(FUNC-I18N-003)
   procedure Test_Root_Set_Get_Translation_Function_Roundtrip (T : in out I18n_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => Empty_String);
   begin
      Root.Set_Translation_Function (R, Fr_Translate'Access);
      Assert
        (Root.Get_Translation_Function (R) = Fr_Translate'Access,
         "The installed translation callback handle shall round-trip through Set/Get");
      Root.Set_Translation_Function (R, null);
      Assert
        (Root.Get_Translation_Function (R) = null,
         "Passing null to Set_Translation_Function is equivalent to Clear_Translation_Function");
   end Test_Root_Set_Get_Translation_Function_Roundtrip;

   --  @relation(FUNC-I18N-003)
   procedure Test_Root_Clear_Translation_Function_Restores_Null (T : in out I18n_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => Empty_String);
   begin
      Root.Set_Translation_Function (R, Fr_Translate'Access);
      Root.Clear_Translation_Function (R);
      Assert
        (Root.Get_Translation_Function (R) = null,
         "Clear_Translation_Function shall restore the null (identity) default");
   end Test_Root_Clear_Translation_Function_Restores_Null;

   --  @relation(FUNC-I18N-003)
   --  Per the .ads contract, installation takes effect at the next
   --  Run / Generate_Help pipeline entry — NOT at Set time.  (The Run-path
   --  activation itself is Phase-6 integration, asserted there.)
   procedure Test_Root_Set_Translation_Function_Does_Not_Activate_Seam_Yet (T : in out I18n_Test) is
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => Empty_String);
   begin
      I18n.Deactivate;
      Root.Set_Translation_Function (R, Fr_Translate'Access);
      Assert
        (not I18n.Active_Translation_Installed,
         "Set_Translation_Function alone shall not activate the process-wide seam before pipeline entry");
      Assert
        (To_Latin_1 (I18n.Translate (Make_Simple ("Options:"))) = "Options:",
         "Translate shall stay identity until the pipeline entry activates the seam");
      Root.Clear_Translation_Function (R);
   end Test_Root_Set_Translation_Function_Does_Not_Activate_Seam_Yet;

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (I18n_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Identity by Default tests (FUNC-I18N-003)
      S.Add_Test
        (Caller.Create
           ("Test_Translate_Identity_When_No_Callback_Installed",
            Test_Translate_Identity_When_No_Callback_Installed'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Translate_Identity_Returns_Msgid_Never_Msgid_Plural",
            Test_Translate_Identity_Returns_Msgid_Never_Msgid_Plural'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Active_Translation_Installed_False_By_Default",
            Test_Active_Translation_Installed_False_By_Default'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Active_Locale_Empty_When_No_Seam_Active",
            Test_Active_Locale_Empty_When_No_Seam_Active'Access));

      --  Callback Round-Trip with Stub fr Catalog tests (FUNC-I18N-003,
      --  FUNC-I18N-004)
      S.Add_Test
        (Caller.Create
           ("Test_Translate_Invokes_Installed_Callback_Simple_Msgid",
            Test_Translate_Invokes_Installed_Callback_Simple_Msgid'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Translate_Contextual_Matches_Msgctxt_And_Msgid",
            Test_Translate_Contextual_Matches_Msgctxt_And_Msgid'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Translate_Context_Mismatch_Returns_Msgid_Verbatim",
            Test_Translate_Context_Mismatch_Returns_Msgid_Verbatim'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Translate_Unknown_Msgid_Returned_Verbatim",
            Test_Translate_Unknown_Msgid_Returned_Verbatim'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Deactivate_Restores_Identity_Mapping",
            Test_Deactivate_Restores_Identity_Mapping'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Activate_Null_Translator_Behaves_As_Identity",
            Test_Activate_Null_Translator_Behaves_As_Identity'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Active_Translation_Installed_True_After_Activate",
            Test_Active_Translation_Installed_True_After_Activate'Access));

      --  Plural Tuple Transmission tests (FUNC-I18N-004)
      S.Add_Test
        (Caller.Create
           ("Test_Plural_Tuple_Transmitted_Exactly_As_Sent",
            Test_Plural_Tuple_Transmitted_Exactly_As_Sent'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Plural_Count_Forwarded_As_Is_For_All_Values",
            Test_Plural_Count_Forwarded_As_Is_For_All_Values'Access));

      --  Parameter Passing tests (FUNC-I18N-004)
      S.Add_Test
        (Caller.Create
           ("Test_Params_Arrive_As_Is_In_Documented_Order",
            Test_Params_Arrive_As_Is_In_Documented_Order'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Unset_Params_Beyond_Count_Not_Repacked",
            Test_Unset_Params_Beyond_Count_Not_Repacked'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Callback_Return_Rendered_Verbatim_No_Token_Expansion",
            Test_Callback_Return_Rendered_Verbatim_No_Token_Expansion'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Simple_Request_Fields_Forwarded_Without_Post_Processing",
            Test_Simple_Request_Fields_Forwarded_Without_Post_Processing'Access));

      --  Locale Detection, Override, Normalization tests (FUNC-I18N-002)
      S.Add_Test
        (Caller.Create
           ("Test_Normalize_Locale_Primary_Subtag_Table",
            Test_Normalize_Locale_Primary_Subtag_Table'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Detect_Locale_Follows_Documented_Precedence",
            Test_Detect_Locale_Follows_Documented_Precedence'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Root_Set_Locale_Override_Roundtrip",
            Test_Root_Set_Locale_Override_Roundtrip'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Root_Set_Locale_Empty_Restores_Detection",
            Test_Root_Set_Locale_Empty_Restores_Detection'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Root_Default_Locale_Matches_Environment_Contract",
            Test_Root_Default_Locale_Matches_Environment_Contract'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Root_Locale_Override_Is_Per_Root",
            Test_Root_Locale_Override_Is_Per_Root'Access));

      --  Root_Command Wiring tests (FUNC-I18N-002, FUNC-I18N-003)
      S.Add_Test
        (Caller.Create
           ("Test_Root_Get_Translation_Function_Default_Null",
            Test_Root_Get_Translation_Function_Default_Null'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Root_Set_Get_Translation_Function_Roundtrip",
            Test_Root_Set_Get_Translation_Function_Roundtrip'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Root_Clear_Translation_Function_Restores_Null",
            Test_Root_Clear_Translation_Function_Restores_Null'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Root_Set_Translation_Function_Does_Not_Activate_Seam_Yet",
            Test_Root_Set_Translation_Function_Does_Not_Activate_Seam_Yet'Access));

      return S;
   end Suite;

end Aclida_I18n_Tests;
