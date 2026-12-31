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
--    @relation(FUNC-HELP-021) -- delimiter annotation msgid and joining
--                                msgids (AC4, ADR-0031)
--
--  Call-site sweep (I18N-LOCALIZATION follow-up): the second half of this
--  body pins identity goldens (current en-US bytes, FUNC-I18N-001) and raw
--  callback parameter order (FUNC-I18N-004) for the remaining user-facing
--  message families.  Comment-skipped here (see the sweep section header):
--  the root Run "shortcut add: no provider registered" diagnostic (stderr
--  not byte-capturable in-process; Phase-7 live check), the "Constraint
--  violation" fallback and the "Validation failed: {0}" wrapper (no public
--  path), and the "unconditional failure" Typed_Rules sentinel (must stay
--  untranslated).

with Aclida.UTF_8;
with Ada.Containers.Indefinite_Holders;
with Ada.Containers.Indefinite_Vectors;
with Ada.Strings.Fixed;
with Ada.Environment_Variables;

with AUnit.Assertions;
with AUnit.Test_Caller;

with Aclida.UTF_8.Substitution;

with Aclida.Errors;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Completion.Install;
with Aclida.CLI.Completion.Shells;
with Aclida.CLI.Context;
with Aclida.CLI.I18n;
with Aclida.CLI.I18n.Parse_Messages;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Lexer.Test_Seam;
with Aclida.CLI.Parsing.Parser;
with Aclida_Parse_Support;
with Aclida.CLI.Prerequisites;
with Aclida.CLI.Prerequisites.Predicates;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Validation;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.CLI.Validation.Effect_Interface;
with Aclida.CLI.Validation.Typed_Rules;

with Aclida_UTF8_Test_Text;
with Aclida_Value_Support;

package body Aclida_I18n_Tests is
   package Text_Holders is new Ada.Containers.Indefinite_Holders (Aclida.UTF_8.UTF_8_String);
   package Param_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, Aclida.UTF_8.UTF_8_String);

   --  The historical Latin-1 projection of a UTF-8 text (code points above U+00FF rendered as '?').
   function To_Latin_1 (Text : Aclida.UTF_8.UTF_8_String) return String renames Aclida_UTF8_Test_Text.To_Latin_1;

   package Sup renames Aclida_Parse_Support;

   --  The Latin-1 rendering of a UTF-8 message (the octets are the message's own).
   function Latin_1_Text (Text : Aclida.UTF_8.UTF_8_String) return String
   is (To_Latin_1 (Text));

   use AUnit.Assertions;

   package I18n renames Aclida.CLI.I18n;
   package Root renames Aclida.CLI.Commands.Root_Command;

   --  Call-site sweep renames
   package Args renames Aclida.CLI.Arguments;
   package Ary renames Aclida.CLI.Arity;

   --  The description of an arity as Aclida.UTF_8.UTF_8_String (the golden texts are Aclida.UTF_8.UTF_8_String).
   function Ary_Describe (Spec : Ary.Arity) return Aclida.UTF_8.UTF_8_String
   is (Ary.Describe_Arity (Spec));

   --  The message of a failed arity validation as UTF_8_String (the goldens are UTF_8_String).
   function Error_Text (Result : Ary.Arity_Result) return Aclida.UTF_8.UTF_8_String
   is (Ary.Error_Message_Of (Result));
   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;
   package Errs renames Aclida.Errors;
   package Install renames Aclida.CLI.Completion.Install;
   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Lex_Seam renames Aclida.CLI.Parsing.Lexer.Test_Seam;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Pri renames Aclida.CLI.Prerequisites;
   package SC renames Aclida.CLI.Shortcuts;
   package Shells renames Aclida.CLI.Completion.Shells;
   package Val renames Aclida.CLI.Validation;
   package Eff_If renames Aclida.CLI.Validation.Effect_Interface;
   package Eff renames Aclida.CLI.Validation.Concrete_Effects;
   package Cond renames Aclida.CLI.Validation.Concrete_Conditions;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;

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
   Last_Kind         : I18n.Translation_Kind := I18n.Message_Simple;
   Last_Msgid        : Text_Holders.Holder := Text_Holders.To_Holder ("");
   Last_Msgctxt      : Text_Holders.Holder := Text_Holders.To_Holder ("");
   Last_Msgid_Plural : Text_Holders.Holder := Text_Holders.To_Holder ("");
   Last_N            : Natural := 0;

   Last_Params      : Param_Vectors.Vector := Param_Vectors.To_Vector ("", 8);
   Last_Param_Count : I18n.Translation_Param_Count := 0;

   procedure Reset_Recording is
   begin
      Callback_Call_Count := 0;
      Last_Kind := I18n.Message_Simple;
      Last_Msgid.Replace_Element ("");
      Last_Msgctxt.Replace_Element ("");
      Last_Msgid_Plural.Replace_Element ("");
      Last_N := 0;
      Last_Params := Param_Vectors.To_Vector ("", 8);
      Last_Param_Count := 0;
   end Reset_Recording;

   --  Record every request field verbatim and return a fixed marker.  The
   --  marker is not the msgid, so an assertion on "RECORDED" proves the
   --  framework rendered the callback's return value verbatim.
   function Recording_Translate (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      Callback_Call_Count := Callback_Call_Count + 1;
      Last_Kind := Request.Kind;
      Last_Msgid.Replace_Element (I18n.Msgid (Request));
      Last_Msgctxt.Replace_Element (I18n.Msgctxt (Request));
      Last_Msgid_Plural.Replace_Element (I18n.Msgid_Plural (Request));
      Last_N := Request.N;
      Last_Params := Param_Vectors.To_Vector ("", 8);
      for I in 1 .. I18n.Param_Count (Request) loop
         Last_Params.Replace_Element (I, I18n.Param (Request, I));
      end loop;
      Last_Param_Count := I18n.Param_Count (Request);
      return "RECORDED";
   end Recording_Translate;

   --  Return a value full of placeholder-like tokens: the framework must
   --  render it verbatim without expanding anything (FUNC-I18N-004).
   function Marker_Translate (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Request);
   begin
      return "[verbatim] {0} %s {1} <n>";
   end Marker_Translate;

   --  Stub French catalog backed by a small in-test table, keyed the way a
   --  host gettext catalog would be.  Unknown msgids — and unknown
   --  (msgctxt, msgid) pairs — return the msgid VERBATIM: that is the
   --  host-side pass-through convention (gettext returns the msgid when no
   --  translation exists), and the framework must render that fallback
   --  verbatim (FUNC-I18N-003, FUNC-I18N-004).  All entries are ASCII so
   --  the To_Latin_1 assertions are lossless on every backend.
   function Fr_Translate (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      case Request.Kind is
         when I18n.Message_Contextual =>
            if To_Latin_1 (I18n.Msgctxt (Request)) = "usage-prefix"
              and then To_Latin_1 (I18n.Msgid (Request)) = "Usage:"
            then
               return "Utilisation :";
            elsif To_Latin_1 (I18n.Msgctxt (Request)) = "builtin-description"
              and then To_Latin_1 (I18n.Msgid (Request)) = "Display this help message and exit"
            then
               return "Affiche ce message d'aide et quitte";
            else
               return I18n.Msgid (Request);  --  unknown (msgctxt, msgid) pair -> msgid verbatim
            end if;

         when I18n.Message_Simple     =>
            if To_Latin_1 (I18n.Msgid (Request)) = "Show verbose output" then
               return "Affiche la sortie verbeuse";
            else
               return I18n.Msgid (Request);  --  unknown msgid -> verbatim
            end if;

         when I18n.Message_Plural     =>
            return I18n.Msgid (Request);
      end case;
   end Fr_Translate;

   ---------------------------------------------------------------------------
   --  Request Builder Helpers
   ---------------------------------------------------------------------------

   --  Simple gettext(msgid) request; Msgctxt / Msgid_Plural empty by
   --  convention, N = 0, no parameters.
   function Make_Simple (Msgid : String) return I18n.Translation_Request
   is (I18n.Make_Request (Kind => I18n.Message_Simple, Msgid_Text => Msgid));

   --  pgettext(msgctxt, msgid) request.
   function Make_Contextual (Msgctxt : String; Msgid : String) return I18n.Translation_Request
   is (I18n.Make_Request (Kind => I18n.Message_Contextual, Msgid_Text => Msgid, Msgctxt_Text => Msgctxt));

   --  ngettext(msgid, msgid_plural, n) request: the count travels AS-IS and
   --  the framework must never pre-select a plural form (FUNC-I18N-004).
   function Make_Plural (Msgid : String; Msgid_Plural : String; N : Natural) return I18n.Translation_Request
   is (I18n.Make_Request
         (Kind => I18n.Message_Plural, Msgid_Text => Msgid, Msgid_Plural_Text => Msgid_Plural, Count => N));

   --  Parameterized request mirroring a published-inventory entry
   --  (tech-spec i18n.md §4.6.H): the arity template carries (name,
   --  expected, got) in that fixed order, as a contextual message.
   function Make_Parameterized
     (Msgid : String; Param_1 : String; Param_2 : String; Param_3 : String) return I18n.Translation_Request
   is
      Request : I18n.Translation_Request :=
        I18n.Make_Request (Kind => I18n.Message_Contextual, Msgid_Text => Msgid, Msgctxt_Text => "error");
   begin
      I18n.Add_Param (Request, Param_1);
      I18n.Add_Param (Request, Param_2);
      I18n.Add_Param (Request, Param_3);
      return Request;
   end Make_Parameterized;

   --  The translation of Request as a Aclida.UTF_8.UTF_8_String, for assertions that compare
   --  it with Aclida.UTF_8.UTF_8_String texts (the seam itself returns UTF-8).
   function Translate_Str (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String
   is (I18n.Translate (Request));

   ---------------------------------------------------------------------------
   --  Call-Site Sweep Infrastructure
   ---------------------------------------------------------------------------

   --  Drop the leading blank of an 'Image result (N >= 0 always has a
   --  non-empty image body).
   function Trimmed_Image (N : Natural) return String is
      Image : constant String := Natural'Image (N);
   begin
      return Image (2 .. Image'Last);
   end Trimmed_Image;

   --  Replace every occurrence of Pattern (non-empty) in Source by By.
   --  Pure Standard.String text plumbing on ASCII test data: all sweep
   --  templates and parameters are ASCII, so the Latin-1 round-trip is
   --  lossless on the single UTF-8 text contract.
   function Replace_All (Source : String; Pattern : String; By : String) return String is
   begin
      if Pattern'Length = 0 or else Source'Length < Pattern'Length then
         return Source;
      end if;
      for I in Source'First .. Source'Last - Pattern'Length + 1 loop
         if Source (I .. I + Pattern'Length - 1) = Pattern then
            return
              Source (Source'First .. I - 1)
              & By
              & Replace_All (Source (I + Pattern'Length .. Source'Last), Pattern, By);
         end if;
      end loop;
      return Source;
   end Replace_All;

   --  Host-side positional substitution ({N} -> Params (N + 1)): exactly
   --  what a real host i18n framework does with a translated template
   --  (FUNC-I18N-004 puts substitution on the host, never the framework).
   --  The parameters of Request, in the layout the sweep helpers read.
   function Params_Of (Request : I18n.Translation_Request) return Param_Vectors.Vector is
      Result : Param_Vectors.Vector := Param_Vectors.To_Vector ("", 8);
   begin
      for I in 1 .. I18n.Param_Count (Request) loop
         Result.Replace_Element (I, I18n.Param (Request, I));
      end loop;
      return Result;
   end Params_Of;

   function Substitute_Tokens (Template : String; Params : Param_Vectors.Vector; Param_Count : Natural) return String is
      --  Recursive accumulator: each substitution step returns a dynamically
      --  sized String (Replace_All is not length-preserving), so no step may
      --  assign into a variable constrained by a previous step's length.
      function Do_Sub (Source : String; Index : Natural) return String is
      begin
         if Index > Param_Count then
            return Source;
         end if;
         return
           Do_Sub (Replace_All (Source, "{" & Trimmed_Image (Index - 1) & "}", To_Latin_1 (Params (Index))), Index + 1);
      end Do_Sub;
   begin
      return Do_Sub (Template, 1);
   end Substitute_Tokens;

   --  Recording callback that ALSO substitutes the recorded params into the
   --  msgid and returns the composed text.  Used by the sweep callback
   --  tests: rendering stays byte-identical to the identity golden both
   --  before routing (the callback is not consulted at all) and after
   --  routing (the callback substitutes), so only the template/param
   --  assertions fail until the implementation phase routes the call site.
   function Substituting_Translate (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      Composed : constant String :=
        Substitute_Tokens (To_Latin_1 (I18n.Msgid (Request)), Params_Of (Request), I18n.Param_Count (Request));
   begin
      Callback_Call_Count := Callback_Call_Count + 1;
      Last_Kind := Request.Kind;
      Last_Msgid.Replace_Element (I18n.Msgid (Request));
      Last_Msgctxt.Replace_Element (I18n.Msgctxt (Request));
      Last_Msgid_Plural.Replace_Element (I18n.Msgid_Plural (Request));
      Last_N := Request.N;
      Last_Params := Param_Vectors.To_Vector ("", 8);
      for I in 1 .. I18n.Param_Count (Request) loop
         Last_Params.Replace_Element (I, I18n.Param (Request, I));
      end loop;
      Last_Param_Count := I18n.Param_Count (Request);
      return Composed;
   end Substituting_Translate;

   --  Extract the failure message of a Validation_Result ("" on success).
   --  Guarded so a precondition never blows up when an earlier assert
   --  already recorded the failure (AUnit continues past failed asserts).
   function Validation_Result_Message (R : Val.Validation_Result) return String is
   begin
      if Val.Single_Results.Is_Failure (R) then
         return Latin_1_Text (Errs.Get_Message (Val.Single_Results.Get_Error (R)));
      else
         return "";
      end if;
   end Validation_Result_Message;

   --  Add Value to the typed argument and return the diagnostic of the
   --  rejected conversion ("" when the value was accepted). The rejection is
   --  the failure outcome of Add_Value_From_String (ADR-0041), not an
   --  exception.
   function Add_Value_Raised_Message (Arg : Args.Argument_Access; Value : String) return String is
   begin
      return Aclida_Value_Support.Rejection_Message (Arg, Value);
   end Add_Value_Raised_Message;

   --  Validate the typed argument and return its failure message ("" when it
   --  validates cleanly).
   function Validate_Failure_Message (Arg : Args.Argument_Access) return String is
      Result : constant Aclida.CLI.Types.Validation_Result := Args.Validate (Arg);
   begin
      if Aclida.CLI.Types.Validation_Results.Is_Failure (Result) then
         return (Errs.Get_Message (Aclida.CLI.Types.Validation_Results.Get_Error (Result)));
      end if;
      return "";
   end Validate_Failure_Message;

   ---------------------------------------------------------------------------
   --  Call-Site Sweep Test Data (library-level, captured-handle discipline)
   ---------------------------------------------------------------------------

   --  Constrained scalar types for the type-message sweep
   type I18n_Test_Level is range 1 .. 10;
   package Level_Args is new Aclida.CLI.Types.Constrained.Integers (T => I18n_Test_Level);

   type I18n_Test_Ratio is digits 6 range 0.0 .. 10.0;
   package Ratio_Args is new Aclida.CLI.Types.Constrained.Floats (T => I18n_Test_Ratio);

   package Format_Args is new Aclida.CLI.Types.Constrained.Strings;

   type I18n_Test_Mode is (Start, Stop);
   package Mode_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => I18n_Test_Mode);

   --  Mock arguments for the typed-rule sweep: 'gamma' plays the present
   --  option; 'alpha' and 'beta' are the missing ones.
   Alpha_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag (Long_Name => "alpha", Description => "Alpha"));

   Beta_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag (Long_Name => "beta", Description => "Beta"));

   Gamma_Arg : constant Args.Argument_Access :=
     Args.Argument_Access (Args.New_Flag (Long_Name => "gamma", Description => "Gamma"));

   --  Presence mock: only 'gamma' is recognized as present.
   function Rule_Is_Present (Argument_Ref : Args.Argument_Access) return Boolean is
      Name : constant String := Args.Get_Name (Argument_Ref);
   begin
      return Name = "gamma";
   end Rule_Is_Present;

   --  Value mock: no values needed by the presence-only sweep rules.
   function Rule_Get_Value (Argument_Ref : Args.Argument_Access) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Argument_Ref);
   begin
      return "";
   end Rule_Get_Value;

   --  Always-failing predicate for the deterministic prerequisite identity
   --  case (no filesystem, no environment access).
   function Failing_Predicate (Context : Ctx.Execution_Context) return Boolean is
      pragma Unreferenced (Context);
   begin
      return False;
   end Failing_Predicate;

   --  Execution context for Evaluate_Predicate, mirroring the established
   --  Aclida_CLI_Prerequisites_Tests helper pattern.
   function Make_Prereq_Context (Command_Definition : Cmd.Command) return Ctx.Execution_Context is
      Path    : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Context : Ctx.Execution_Context;
   begin
      Cmd.Path_Vectors.Append (Path, 1);
      Context := Ctx.Create_Context (1, Path);
      Context.Command_Definition := Command_Definition;
      Ctx.Set_Command_Name (Context, Cmd.Get_Name (Command_Definition));
      return Context;
   end Make_Prereq_Context;

   ---------------------------------------------------------------------------
   --  Environment Expectation Helper
   --
   --  READ-ONLY replica of the documented detection algorithm
   --  (FUNC-I18N-002): LC_ALL > LC_MESSAGES > LANG, the first variable
   --  that is set AND non-empty wins, normalized.  The suite never mutates
   --  the environment (Ada.Environment_Variables cannot be sandboxed
   --  per-process; no Set_Env / Clear_Env here), so detection assertions
   --  compare against this replica and stay environment-independent: both
   --  sides are "" in a bare CI environment.
   ---------------------------------------------------------------------------

   --  The value of the environment variable Name, or "" when it is unset. The
   --  octets are sanitized by U+FFFD substitution of maximal subparts (ADR-0045
   --  D3): an ill-formed value cannot be a UTF_8_String, so it is substituted,
   --  as the former environment adapter did (Replace_Ill_Formed).
   function Env_Value (Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8.Substitution.To_Well_Formed (Ada.Environment_Variables.Value (Name));
   exception
      when others =>
         return "";
   end Env_Value;

   --  The normalized value of the environment variable Name, as Aclida.UTF_8.UTF_8_String.
   function Normalized_Env (Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      return (I18n.Normalize_Locale (Env_Value (Name)));
   end Normalized_Env;

   function Env_Expected_Locale return Aclida.UTF_8.UTF_8_String is
   begin
      if not (Env_Value ("LC_ALL") = "") then
         return Normalized_Env ("LC_ALL");
      end if;
      if not (Env_Value ("LC_MESSAGES") = "") then
         return Normalized_Env ("LC_MESSAGES");
      end if;
      if not (Env_Value ("LANG") = "") then
         return Normalized_Env ("LANG");
      end if;
      return "";
   end Env_Expected_Locale;

   ---------------------------------------------------------------------------
   --  Test Cases - Identity by Default (FUNC-I18N-003)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-I18N-003)
   procedure Test_Translate_Identity_When_No_Callback_Installed (T : in out I18n_Test) is
      --@covers llr_16_i18n.3
      pragma Unreferenced (T);
      Result : Text_Holders.Holder;
   begin
      I18n.Deactivate;
      Result := Text_Holders.To_Holder (Translate_Str (Make_Simple ("Options:")));
      Assert
        (To_Latin_1 (Result.Element) = "Options:",
         String'("Identity default: Translate shall return the msgid unchanged,")
         & String'(" got '")
         & To_Latin_1 (Result.Element)
         & String'("'"));
   end Test_Translate_Identity_When_No_Callback_Installed;

   --  @relation(FUNC-I18N-003)
   procedure Test_Translate_Identity_Returns_Msgid_Never_Msgid_Plural (T : in out I18n_Test) is
      --@covers llr_16_i18n.3
      pragma Unreferenced (T);
      Result : Text_Holders.Holder;
   begin
      I18n.Deactivate;
      Result := Text_Holders.To_Holder (Translate_Str (Make_Plural ("file", "files", 2)));
      Assert
        (To_Latin_1 (Result.Element) = "file",
         String'("Identity default shall return Msgid, never Msgid_Plural,")
         & String'(" got '")
         & To_Latin_1 (Result.Element)
         & String'("'"));
   end Test_Translate_Identity_Returns_Msgid_Never_Msgid_Plural;

   --  @relation(FUNC-I18N-003)
   procedure Test_Active_Translation_Installed_False_By_Default (T : in out I18n_Test) is
      --@covers llr_16_i18n.3
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      Assert
        (not I18n.Active_Translation_Installed,
         "Active_Translation_Installed shall be False with no callback installed");
   end Test_Active_Translation_Installed_False_By_Default;

   --  @relation(FUNC-I18N-002)
   procedure Test_Active_Locale_Empty_When_No_Seam_Active (T : in out I18n_Test) is
      --@covers llr_16_i18n.2
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      Assert (I18n.Get_Active_Locale = "", "Get_Active_Locale shall be empty when no seam is active");
   end Test_Active_Locale_Empty_When_No_Seam_Active;

   ---------------------------------------------------------------------------
   --  Test Cases - Callback Round-Trip with a Stub fr Catalog
   --  (FUNC-I18N-003, FUNC-I18N-004)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   procedure Test_Translate_Invokes_Installed_Callback_Simple_Msgid (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      Result : Text_Holders.Holder;
   begin
      I18n.Deactivate;
      I18n.Activate (Fr_Translate'Access, "fr");
      Result := Text_Holders.To_Holder (Translate_Str (Make_Simple ("Show verbose output")));
      Assert
        (To_Latin_1 (Result.Element) = "Affiche la sortie verbeuse",
         String'("An installed callback shall map a simple message by msgid,")
         & String'(" got '")
         & To_Latin_1 (Result.Element)
         & String'("'"));
      I18n.Deactivate;
   end Test_Translate_Invokes_Installed_Callback_Simple_Msgid;

   --  @relation(FUNC-I18N-001) @relation(FUNC-I18N-003)
   procedure Test_Translate_Contextual_Matches_Msgctxt_And_Msgid (T : in out I18n_Test) is
      --@covers llr_16_i18n.1 llr_16_i18n.3
      pragma Unreferenced (T);
      Result : Text_Holders.Holder;
   begin
      I18n.Deactivate;
      I18n.Activate (Fr_Translate'Access, "fr");
      Result := Text_Holders.To_Holder (Translate_Str (Make_Contextual ("usage-prefix", "Usage:")));
      Assert
        (To_Latin_1 (Result.Element) = "Utilisation :",
         String'("A contextual message shall match on (msgctxt, msgid),")
         & String'(" got '")
         & To_Latin_1 (Result.Element)
         & String'("'"));
      I18n.Deactivate;
   end Test_Translate_Contextual_Matches_Msgctxt_And_Msgid;

   --  @relation(FUNC-I18N-003)
   --  Same msgid, different msgctxt: the pair is unknown in the stub
   --  catalog, so the HOST falls back to the msgid verbatim (host-side
   --  pass-through convention).  The framework must render that fallback
   --  verbatim — it never invents a translation of its own.
   procedure Test_Translate_Context_Mismatch_Returns_Msgid_Verbatim (T : in out I18n_Test) is
      --@covers llr_16_i18n.3
      pragma Unreferenced (T);
      Result : Text_Holders.Holder;
   begin
      I18n.Deactivate;
      I18n.Activate (Fr_Translate'Access, "fr");
      Result := Text_Holders.To_Holder (Translate_Str (Make_Contextual ("error", "Usage:")));
      Assert
        (To_Latin_1 (Result.Element) = "Usage:",
         String'("Unknown (msgctxt, msgid) pair shall render the msgid verbatim,")
         & String'(" got '")
         & To_Latin_1 (Result.Element)
         & String'("'"));
      I18n.Deactivate;
   end Test_Translate_Context_Mismatch_Returns_Msgid_Verbatim;

   --  @relation(FUNC-I18N-003)
   procedure Test_Translate_Unknown_Msgid_Returned_Verbatim (T : in out I18n_Test) is
      --@covers llr_16_i18n.3
      pragma Unreferenced (T);
      Result : Text_Holders.Holder;
   begin
      I18n.Deactivate;
      I18n.Activate (Fr_Translate'Access, "fr");
      Result := Text_Holders.To_Holder (Translate_Str (Make_Simple ("This msgid has no catalog entry")));
      Assert
        (To_Latin_1 (Result.Element) = "This msgid has no catalog entry",
         String'("Unknown msgid shall be returned verbatim (host pass-through convention),")
         & String'(" got '")
         & To_Latin_1 (Result.Element)
         & String'("'"));
      I18n.Deactivate;
   end Test_Translate_Unknown_Msgid_Returned_Verbatim;

   --  @relation(FUNC-I18N-003)
   procedure Test_Deactivate_Restores_Identity_Mapping (T : in out I18n_Test) is
      --@covers llr_16_i18n.3
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      I18n.Activate (Fr_Translate'Access, "fr");
      I18n.Deactivate;
      Assert (not I18n.Active_Translation_Installed, "Deactivate shall clear the active seam");
      Assert
        (To_Latin_1 (Translate_Str (Make_Simple ("Options:"))) = "Options:",
         "Deactivate shall restore the identity mapping");
   end Test_Deactivate_Restores_Identity_Mapping;

   --  @relation(FUNC-I18N-003)
   --  Per the .ads contract a null Translator installs the identity
   --  mapping — the Deactivate equivalent.
   procedure Test_Activate_Null_Translator_Behaves_As_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.3
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      I18n.Activate (null, "fr");
      Assert
        (not I18n.Active_Translation_Installed,
         "Activate with a null Translator is the Deactivate equivalent: no callback active");
      Assert
        (To_Latin_1 (Translate_Str (Make_Simple ("Options:"))) = "Options:",
         "Activate with a null Translator shall behave as identity");
      I18n.Deactivate;
   end Test_Activate_Null_Translator_Behaves_As_Identity;

   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-002)
   procedure Test_Active_Translation_Installed_True_After_Activate (T : in out I18n_Test) is
      --@covers llr_16_i18n.2 llr_16_i18n.3
      pragma Unreferenced (T);
      Active_Locale : Text_Holders.Holder;
   begin
      I18n.Deactivate;
      I18n.Activate (Fr_Translate'Access, "fr");
      Assert (I18n.Active_Translation_Installed, "Activate with a callback shall install the seam");
      Active_Locale := Text_Holders.To_Holder (I18n.Get_Active_Locale);
      Assert
        (To_Latin_1 (Active_Locale.Element) = "fr",
         String'("Activate shall expose the effective locale metadata,")
         & String'(" got '")
         & To_Latin_1 (Active_Locale.Element)
         & String'("'"));
      I18n.Deactivate;
   end Test_Active_Translation_Installed_True_After_Activate;

   ---------------------------------------------------------------------------
   --  Test Cases - Plural Tuple Transmission (FUNC-I18N-004)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-I18N-004)
   procedure Test_Plural_Tuple_Transmitted_Exactly_As_Sent (T : in out I18n_Test) is
      --@covers llr_16_i18n.4
      pragma Unreferenced (T);
      Result : Text_Holders.Holder;
   begin
      I18n.Deactivate;
      I18n.Activate (Recording_Translate'Access, "fr");
      Reset_Recording;
      Result := Text_Holders.To_Holder (Translate_Str (Make_Plural ("file", "files", 1)));
      Assert (Callback_Call_Count = 1, "Translate shall invoke the callback exactly once for a plural request");
      Assert (Last_Kind = I18n.Message_Plural, "A plural request shall arrive with Kind = Message_Plural");
      Assert (To_Latin_1 (Last_Msgid.Element) = "file", "The msgid shall be transmitted exactly as sent");
      Assert
        (To_Latin_1 (Last_Msgid_Plural.Element) = "files", "The msgid_plural shall be transmitted exactly as sent");
      Assert (Last_N = 1, "The count n shall be transmitted exactly as sent");
      Assert
        (To_Latin_1 (Result.Element) = "RECORDED",
         String'("The callback's return value shall be rendered verbatim")
         & String'(" (not the msgid, not a selected plural form)"));
      I18n.Deactivate;
   end Test_Plural_Tuple_Transmitted_Exactly_As_Sent;

   --  @relation(FUNC-I18N-004)
   --  The framework never pre-selects a plural form: the callback receives
   --  n as-is for every value and its return is rendered verbatim.
   procedure Test_Plural_Count_Forwarded_As_Is_For_All_Values (T : in out I18n_Test) is
      --@covers llr_16_i18n.4
      pragma Unreferenced (T);
      Counts : constant array (1 .. 4) of Natural := [0, 1, 2, 100];
      Result : Text_Holders.Holder;
   begin
      I18n.Deactivate;
      I18n.Activate (Recording_Translate'Access, "fr");
      for C of Counts loop
         Reset_Recording;
         Result := Text_Holders.To_Holder (Translate_Str (Make_Plural ("file", "files", C)));
         Assert
           (Last_N = C,
            String'("The count n shall arrive as-is for n =")
            & Natural'Image (C)
            & String'(", got")
            & Natural'Image (Last_N));
         Assert
           (To_Latin_1 (Result.Element) = "RECORDED",
            String'("The callback's return shall be rendered verbatim for n =") & Natural'Image (C));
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
      --@covers llr_16_i18n.4
      pragma Unreferenced (T);
      Result : Text_Holders.Holder;
   begin
      I18n.Deactivate;
      I18n.Activate (Recording_Translate'Access, "fr");
      Reset_Recording;
      Result :=
        Text_Holders.To_Holder
          (Translate_Str
             (Make_Parameterized
                (Msgid   => "Argument '{0}' expects {1} value(s), but got {2}",
                 Param_1 => "verbose",
                 Param_2 => "2",
                 Param_3 => "5")));
      Assert (Callback_Call_Count = 1, "Translate shall invoke the callback exactly once for a parameterized message");
      Assert (Last_Param_Count = 3, "Param_Count shall arrive as sent (3 parameters)");
      Assert (To_Latin_1 (Last_Params (1)) = "verbose", "Parameter 1 (name) shall arrive first, AS-IS and unformatted");
      Assert (To_Latin_1 (Last_Params (2)) = "2", "Parameter 2 (expected) shall arrive second, AS-IS and unformatted");
      Assert (To_Latin_1 (Last_Params (3)) = "5", "Parameter 3 (got) shall arrive third, AS-IS and unformatted");
      Assert
        (To_Latin_1 (Last_Msgid.Element) = "Argument '{0}' expects {1} value(s), but got {2}",
         String'("The msgid template shall travel untouched:")
         & String'(" the framework never substitutes {N} tokens itself"));
      Assert
        (To_Latin_1 (Result.Element) = "RECORDED",
         String'("The callback's return value shall be rendered verbatim:")
         & String'(" no framework-side interpolation"));
      I18n.Deactivate;
   end Test_Params_Arrive_As_Is_In_Documented_Order;

   --  @relation(FUNC-I18N-004)
   procedure Test_Full_Capacity_Params_Keep_Order_And_Content (T : in out I18n_Test) is
      --@covers llr_16_i18n.4
      pragma Unreferenced (T);
      E_Acute : constant String := [Character'Val (16#C3#), Character'Val (16#A9#)];   --  U+00E9
      Euro    : constant String := [Character'Val (16#E2#), Character'Val (16#82#), Character'Val (16#AC#)];  --  U+20AC
      Values  : constant Param_Vectors.Vector :=
        ["p1", "caf" & E_Acute, "p3", Euro & "100", "p5", "p6", "{0}", "p8" & E_Acute & Euro];
      Req     : I18n.Translation_Request := Make_Simple ("template");
      Item    : I18n.Translated_Text := I18n.No_Text;
   begin
      Assert
        (Natural (Values.Length) = I18n.Max_Translation_Params,
         "The fixture shall hold Max_Translation_Params values, or the loops below would skip some");
      for K in 1 .. I18n.Max_Translation_Params loop
         I18n.Add_Param (Req, Values (K));
         I18n.Add_Text_Param (Item, Values (K));
      end loop;
      Assert (I18n.Param_Count (Req) = I18n.Max_Translation_Params, "Request shall hold all eight parameters");
      Assert (I18n.Param_Count (Item) = I18n.Max_Translation_Params, "Text shall hold all eight parameters");
      for K in 1 .. I18n.Max_Translation_Params loop
         Assert (I18n.Param (Req, K) = Values (K), "Request parameter" & K'Image & " shall keep its order and octets");
         Assert (I18n.Param (Item, K) = Values (K), "Text parameter" & K'Image & " shall keep its order and octets");
      end loop;
   end Test_Full_Capacity_Params_Keep_Order_And_Content;

   --  @relation(FUNC-I18N-004)
   procedure Test_Callback_Receives_Exactly_Count_Params (T : in out I18n_Test) is
      --@covers llr_16_i18n.4
      pragma Unreferenced (T);
      Req    : I18n.Translation_Request := Make_Simple ("{0}-only template");
      Result : Text_Holders.Holder;
   begin
      --  The collection holds exactly Param_Count cells: no value can sit
      --  beyond the count, so the callback sees exactly the parameters added.
      I18n.Add_Param (Req, "only-value");
      I18n.Deactivate;
      I18n.Activate (Recording_Translate'Access, "fr");
      Reset_Recording;
      Result := Text_Holders.To_Holder (Translate_Str (Req));
      Assert (Last_Param_Count = 1, "Param_Count shall be forwarded as-is when it is below Max_Translation_Params");
      Assert
        (To_Latin_1 (Last_Params (1)) = "only-value",
         "The meaningful prefix Params (1 .. Param_Count) shall arrive as sent");
      Assert
        (To_Latin_1 (Result.Element) = "RECORDED",
         String'("The callback's return value shall be rendered verbatim")
         & String'(" even with a partial parameter prefix"));
      I18n.Deactivate;
   end Test_Callback_Receives_Exactly_Count_Params;

   --  @relation(FUNC-I18N-004)
   procedure Test_Callback_Return_Rendered_Verbatim_No_Token_Expansion (T : in out I18n_Test) is
      --@covers llr_16_i18n.4
      pragma Unreferenced (T);
      Result : Text_Holders.Holder;
   begin
      I18n.Deactivate;
      I18n.Activate (Marker_Translate'Access, "fr");
      Result := Text_Holders.To_Holder (Translate_Str (Make_Simple ("anything")));
      Assert
        (To_Latin_1 (Result.Element) = "[verbatim] {0} %s {1} <n>",
         String'("The callback's return shall be rendered verbatim: no {N}/%s token expansion,")
         & String'(" got '")
         & To_Latin_1 (Result.Element)
         & String'("'"));
      I18n.Deactivate;
   end Test_Callback_Return_Rendered_Verbatim_No_Token_Expansion;

   --  @relation(FUNC-I18N-001) @relation(FUNC-I18N-004)
   procedure Test_Simple_Request_Fields_Forwarded_Without_Post_Processing (T : in out I18n_Test) is
      --@covers llr_16_i18n.1 llr_16_i18n.4
      pragma Unreferenced (T);
      Result : Text_Holders.Holder;
   begin
      I18n.Deactivate;
      I18n.Activate (Recording_Translate'Access, "fr");
      Reset_Recording;
      Result := Text_Holders.To_Holder (Translate_Str (Make_Simple ("Plain message")));
      Assert (Callback_Call_Count = 1, "Translate shall invoke the callback exactly once for a simple request");
      Assert (Last_Kind = I18n.Message_Simple, "A simple request shall arrive with Kind = Message_Simple");
      Assert
        (To_Latin_1 (Last_Msgid.Element) = "Plain message", "The msgid shall be forwarded without post-processing");
      Assert
        (To_Latin_1 (Last_Msgctxt.Element) = "", "Msgctxt shall remain empty for a simple request (never synthesized)");
      Assert (To_Latin_1 (Last_Msgid_Plural.Element) = "", "Msgid_Plural shall remain empty for a simple request");
      Assert (Last_N = 0, "N shall remain 0 for a simple request");
      Assert (Last_Param_Count = 0, "Param_Count shall remain 0 for a simple request");
      Assert (To_Latin_1 (Result.Element) = "RECORDED", "The callback's return value shall be rendered verbatim");
      I18n.Deactivate;
   end Test_Simple_Request_Fields_Forwarded_Without_Post_Processing;

   ---------------------------------------------------------------------------
   --  Test Cases - Locale Detection, Override, Normalization (FUNC-I18N-002)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-I18N-002)
   procedure Test_Normalize_Locale_Primary_Subtag_Table (T : in out I18n_Test) is
      --@covers llr_16_i18n.2
      pragma Unreferenced (T);

      type Locale_Case is record
         Raw      : Text_Holders.Holder;
         Expected : Text_Holders.Holder;
      end record;

      function Pair (Raw, Expected : Aclida.UTF_8.UTF_8_String) return Locale_Case
      is ((Raw => Text_Holders.To_Holder (Raw), Expected => Text_Holders.To_Holder (Expected)));

      --  Table-driven cases from the approved spec (FUNC-I18N-002 + tech
      --  spec i18n.md §4.3): territory subtags dropped, codeset and
      --  modifier stripped, C/POSIX -> "" (gettext "untranslated"
      --  semantics, lowercase c/posix accepted via backend To_Lower).
      --  UTF-8 octets of U+00E9 (e acute) and U+00C4 (A diaeresis).
      E_Acute     : constant String := [Character'Val (16#C3#), Character'Val (16#A9#)];
      A_Diaeresis : constant String := [Character'Val (16#C3#), Character'Val (16#84#)];
      --  UTF-8 octets of U+0130 (I dot above): two octets, lower-cased to 'i' by
      --  no same-length mapping, so "POS<I dot>X" is not the untranslated "posix".
      I_Dot_Above : constant String := [Character'Val (16#C4#), Character'Val (16#B0#)];
      --  UTF-8 octets of U+212A (KELVIN SIGN): it lower-cases to 'k' under a case fold, so
      --  "POS<Kelvin>X" must stay as it is (the same argument as U+0130 above, revue Terra P2).
      Kelvin_Sign : constant String := [Character'Val (16#E2#), Character'Val (16#84#), Character'Val (16#AA#)];

      Locale_Table : constant array (1 .. 19) of Locale_Case :=
        [Pair ("fr_FR.UTF-8", "fr"),
         Pair ("en_US.UTF-8", "en"),
         Pair ("de_DE", "de"),
         Pair ("C", ""),
         Pair ("POSIX", ""),
         Pair ("C.UTF-8", ""),
         Pair ("c.UTF-8", ""),
         Pair ("c", ""),
         Pair ("posix", ""),
         Pair ("", ""),
         Pair ("fr_FR@euro", "fr"),
         Pair ("fr", "fr"),
         Pair ("sr_RS@latin", "sr"),
         --  Non-ASCII octets: the cut is at an ASCII separator, after whole sequences.
         --  The octets are spelled out: with -gnatW8 a non-ASCII character literal is
         --  one Latin-1 octet, not its UTF-8 sequence.
         Pair (("fr_FR@" & E_Acute), "fr"),
         Pair ((E_Acute & "_FR.UTF-8"), E_Acute),
         Pair (A_Diaeresis, A_Diaeresis),
         --  Frozen against the former Simple_To_Lower result (9d4a41b8~1): "POS<I dot>X" is kept as is.
         Pair (("POS" & I_Dot_Above & "X"), ("POS" & I_Dot_Above & "X")),
         Pair (("POS" & Kelvin_Sign & "X"), ("POS" & Kelvin_Sign & "X")),
         Pair (("POS" & I_Dot_Above & "X.UTF-8"), ("POS" & I_Dot_Above & "X"))];

      Result : Text_Holders.Holder;
   begin
      for Lc of Locale_Table loop
         Result := Text_Holders.To_Holder (I18n.Normalize_Locale (Lc.Raw.Element));
         Assert
           (To_Latin_1 (Result.Element) = To_Latin_1 (Lc.Expected.Element),
            String'("Normalize_Locale ('")
            & To_Latin_1 (Lc.Raw.Element)
            & String'("') expected '")
            & To_Latin_1 (Lc.Expected.Element)
            & String'("', got '")
            & To_Latin_1 (Result.Element)
            & String'("'"));
      end loop;
   end Test_Normalize_Locale_Primary_Subtag_Table;

   --  @relation(FUNC-I18N-002)
   --  Read-only environment access (no mutation): the expectation is a
   --  test-side replica of the documented precedence algorithm, so the
   --  assertion holds whatever the environment contains ("" in bare CI).
   --  llr_17_env.42 and .45, layer 2: an empty or absent candidate is skipped for the next one (.42) and no
   --  candidate gives the empty locale (.45); a value above the ingress limit is read as empty (unit test of
   --  Env_Text, injected limit).
   --  Detect_Locale caches its first result for the process, so the live state is the one the process started with.
   procedure Test_Detect_Locale_Follows_Documented_Precedence (T : in out I18n_Test) is
      --@covers llr_16_i18n.2, llr_17_env.42, llr_17_env.45
      pragma Unreferenced (T);
      Expected : constant Aclida.UTF_8.UTF_8_String := Env_Expected_Locale;
      First    : Text_Holders.Holder;
      Second   : Text_Holders.Holder;
   begin
      First := Text_Holders.To_Holder (I18n.Detect_Locale);
      Second := Text_Holders.To_Holder (I18n.Detect_Locale);
      Assert
        (To_Latin_1 (First.Element) = To_Latin_1 (Second.Element),
         String'("Detect_Locale shall be stable across consecutive queries,")
         & String'(" got '")
         & To_Latin_1 (First.Element)
         & String'("' then '")
         & To_Latin_1 (Second.Element)
         & String'("'"));
      Assert
        (To_Latin_1 (First.Element) = To_Latin_1 (Expected),
         String'("Detect_Locale shall follow LC_ALL > LC_MESSAGES > LANG precedence with normalization,")
         & String'(" expected '")
         & To_Latin_1 (Expected)
         & String'("', got '")
         & To_Latin_1 (First.Element)
         & String'("'"));
   end Test_Detect_Locale_Follows_Documented_Precedence;

   --  @relation(FUNC-I18N-002)
   procedure Test_Root_Set_Locale_Override_Roundtrip (T : in out I18n_Test) is
      --@covers llr_16_i18n.2
      pragma Unreferenced (T);
      R   : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Got : Text_Holders.Holder;
   begin
      Root.Set_Locale (R, "fr");
      Got := Text_Holders.To_Holder (Root.Get_Locale (R));
      Assert
        (To_Latin_1 (Got.Element) = "fr",
         String'("Set_Locale override shall be readable via Get_Locale,")
         & String'(" got '")
         & To_Latin_1 (Got.Element)
         & String'("'"));
      --  "fr-FR" carries no documented separator (no '.', '_', '@'), so it
      --  round-trips as stored under both the raw-storage and the
      --  normalized-storage readings of the contract.
      Root.Set_Locale (R, "fr-FR");
      Got := Text_Holders.To_Holder (Root.Get_Locale (R));
      Assert
        (To_Latin_1 (Got.Element) = "fr-FR",
         String'("A second override shall replace the first as stored,")
         & String'(" got '")
         & To_Latin_1 (Got.Element)
         & String'("'"));
   end Test_Root_Set_Locale_Override_Roundtrip;

   --  @relation(FUNC-I18N-002)
   procedure Test_Root_Set_Locale_Empty_Restores_Detection (T : in out I18n_Test) is
      --@covers llr_16_i18n.2
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Expected : constant Aclida.UTF_8.UTF_8_String := Env_Expected_Locale;
      Got      : Text_Holders.Holder;
   begin
      Root.Set_Locale (R, "de");
      Assert (Root.Get_Locale (R) = "de", "An explicit override shall take precedence over environment detection");
      Root.Set_Locale (R, "");
      Got := Text_Holders.To_Holder (Root.Get_Locale (R));
      Assert
        (To_Latin_1 (Got.Element) = To_Latin_1 (Expected),
         String'("Setting an empty locale shall restore environment detection")
         & String'(" (LC_ALL > LC_MESSAGES > LANG; '' in a bare CI env),")
         & String'(" expected '")
         & To_Latin_1 (Expected)
         & String'("', got '")
         & To_Latin_1 (Got.Element)
         & String'("'"));
   end Test_Root_Set_Locale_Empty_Restores_Detection;

   --  @relation(FUNC-I18N-002)
   procedure Test_Root_Default_Locale_Matches_Environment_Contract (T : in out I18n_Test) is
      --@covers llr_16_i18n.2
      pragma Unreferenced (T);
      R        : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
      Expected : constant Aclida.UTF_8.UTF_8_String := Env_Expected_Locale;
      Got      : Text_Holders.Holder;
   begin
      Got := Text_Holders.To_Holder (Root.Get_Locale (R));
      Assert
        (To_Latin_1 (Got.Element) = To_Latin_1 (Expected),
         String'("A fresh root's effective locale shall be the normalized detected")
         & String'(" environment locale ('' when none of")
         & String'(" LC_ALL/LC_MESSAGES/LANG is set),")
         & String'(" expected '")
         & To_Latin_1 (Expected)
         & String'("', got '")
         & To_Latin_1 (Got.Element)
         & String'("'"));
   end Test_Root_Default_Locale_Matches_Environment_Contract;

   --  @relation(FUNC-I18N-002)
   procedure Test_Root_Locale_Override_Is_Per_Root (T : in out I18n_Test) is
      --@covers llr_16_i18n.2
      pragma Unreferenced (T);
      R1       : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app-one", Description => "");
      R2       : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app-two", Description => "");
      Expected : constant Aclida.UTF_8.UTF_8_String := Env_Expected_Locale;
      Got      : Text_Holders.Holder;
   begin
      Root.Set_Locale (R1, "fr");
      Assert (Root.Get_Locale (R1) = "fr", "The root that set the override shall read it back");
      Got := Text_Holders.To_Holder (Root.Get_Locale (R2));
      Assert
        (To_Latin_1 (Got.Element) = To_Latin_1 (Expected),
         String'("The override lives on the root that set it: another root")
         & String'(" keeps its own effective locale,")
         & String'(" got '")
         & To_Latin_1 (Got.Element)
         & String'("'"));
   end Test_Root_Locale_Override_Is_Per_Root;

   ---------------------------------------------------------------------------
   --  Test Cases - Root_Command Wiring (FUNC-I18N-002, FUNC-I18N-003)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-I18N-003)
   procedure Test_Root_Get_Translation_Function_Default_Null (T : in out I18n_Test) is
      --@covers none: a getter of the default callback pointer; no framework-rendered message is routed through the seam
      --  (llr_16_i18n.3)
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      Assert
        (Root.Get_Translation_Function (R) = null, "The default translation callback shall be null (identity default)");
   end Test_Root_Get_Translation_Function_Default_Null;

   --  @relation(FUNC-I18N-003)
   procedure Test_Root_Set_Get_Translation_Function_Roundtrip (T : in out I18n_Test) is
      --@covers none: setter/getter storage of a callback pointer; no framework-rendered message is routed through the
      --  seam (llr_16_i18n.3)
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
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
      --@covers none: clearing a callback pointer; no framework-rendered message is routed through the seam
      --  (llr_16_i18n.3)
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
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
      --@covers none: an installation-timing detail absent from llr_16_i18n.3; the routine asserts no callback
      --  invocation or framework-rendered output
      pragma Unreferenced (T);
      R : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "");
   begin
      I18n.Deactivate;
      Root.Set_Translation_Function (R, Fr_Translate'Access);
      Assert
        (not I18n.Active_Translation_Installed,
         "Set_Translation_Function alone shall not activate the process-wide seam before pipeline entry");
      Assert
        (To_Latin_1 (Translate_Str (Make_Simple ("Options:"))) = "Options:",
         "Translate shall stay identity until the pipeline entry activates the seam");
      Root.Clear_Translation_Function (R);
   end Test_Root_Set_Translation_Function_Does_Not_Activate_Seam_Yet;

   ---------------------------------------------------------------------------
   --  Test Cases - Call-Site Sweep: Identity Goldens (FUNC-I18N-001)
   --  and Callback Parameter Order (FUNC-I18N-004)
   --
   --  Identity goldens pin the EXACT current en-US bytes of every family:
   --  they must pass NOW (before the sweep implementation routes the call
   --  sites) and stay green after routing (FUNC-I18N-003 byte-identity).
   --  Callback tests assert the published template + raw param order; their
   --  template assertions FAIL BY DESIGN until the routing lands.
   --
   --  Comment-skipped families (no test here):
   --    * Root Run "shortcut add: no provider registered" — Run's stderr
   --      sink is not byte-capturable in-process (Aclida_Env_Prefix_Runtime_
   --      Tests precedent) and the provider-less handler state is not
   --      reachable through the public builder API; live-checked Phase 7.
   --    * "Constraint violation" (typed-rule fallback) and "Validation
   --      failed: {0}" (type-parse wrapper) — no public .ads path reaches
   --      an empty inner description, so the composition cannot be pinned
   --      without reading implementation bodies.
   --    * "Constraint violated: {0}" — the public Typed_Rules.Evaluate
   --      path composes "<effect> [when <condition>]" for a non-sentinel
   --      effect (pinned below); the "Constraint violated: " wrapper only
   --      arises through the excluded sentinel Fail effect.
   --    * "unconditional failure" — INTERNAL sentinel compared by
   --      Typed_Rules; it must NOT be translated (exclusion marker, not an
   --      inventory row) and is deliberately untested.
   --    * Describe_Arity "none" inventory row — the arity-kind mapping of
   --      that row is ambiguous from the public surface; the remaining
   --      branches' current bytes are pinned below and by Aclida_Arity_Tests.
   --    * Prerequisite file/directory/env-equals/metadata-equals templates —
   --      the two deterministic kinds below already pin the shape and the
   --      callback parameter order; the others only vary the requirement
   --      noun.
   ---------------------------------------------------------------------------

   --  @relation(FUNC-I18N-001)
   --  Identity goldens for the arity-validation family.  Published
   --  templates: "expected exactly {0} value(s), got {1}" (singular for
   --  N = 1), "requires at least {0} value(s)" (no count for One_Plus),
   --  "requires at least {0} values, got {1}", "accepts at most 1 value,
   --  got {0}", "accepts at most {0} values, got {1}", "accepts no values,
   --  got {0}".
   --  The inherited constructors are qualified with Ary.Arity'(...):
   --  Option_Arity inherits every constructor and query (ADR-0031 §1,
   --  FUNC-PARSE-024), so Validate_Arity (Exactly (1), 2) is ambiguous.
   procedure Test_Arity_Validation_Messages_Identity_Exact (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      R : Ary.Arity_Result;
   begin
      I18n.Deactivate;

      R := Ary.Validate_Arity (Ary.Arity'(Ary.Exactly (1)), 2);
      Assert (not Ary.Is_Valid_Of (R), "Exactly (1) with 2 values shall fail");
      Assert
        (To_Latin_1 (Error_Text (R)) = "expected exactly 1 value, got 2",
         String'("Arity identity golden for Exactly(1)/2 mismatch, got '")
         & To_Latin_1 (Error_Text (R))
         & String'("'"));

      R := Ary.Validate_Arity (Ary.Arity'(Ary.Exactly (3)), 2);
      Assert (not Ary.Is_Valid_Of (R), "Exactly (3) with 2 values shall fail");
      Assert
        (To_Latin_1 (Error_Text (R)) = "expected exactly 3 values, got 2",
         String'("Arity identity golden for Exactly(3)/2 mismatch, got '")
         & To_Latin_1 (Error_Text (R))
         & String'("'"));

      R := Ary.Validate_Arity (Ary.Arity'(Ary.One_Plus), 0);
      Assert (not Ary.Is_Valid_Of (R), "One_Plus with 0 values shall fail");
      Assert
        (To_Latin_1 (Error_Text (R)) = "expected at least 1 value, got none",
         String'("Arity identity golden for One_Plus/0 mismatch (no count), got '")
         & To_Latin_1 (Error_Text (R))
         & String'("'"));

      R := Ary.Validate_Arity (Ary.Arity'(Ary.At_Least (3)), 1);
      Assert (not Ary.Is_Valid_Of (R), "At_Least (3) with 1 value shall fail");
      Assert
        (To_Latin_1 (Error_Text (R)) = "expected at least 3 values, got 1",
         String'("Arity identity golden for At_Least(3)/1 mismatch, got '")
         & To_Latin_1 (Error_Text (R))
         & String'("'"));

      R := Ary.Validate_Arity (Ary.Optional, 2);
      Assert (not Ary.Is_Valid_Of (R), "Optional with 2 values shall fail");
      Assert
        (To_Latin_1 (Error_Text (R)) = "expected at most 1 value, got 2",
         String'("Arity identity golden for Optional/2 mismatch, got '") & To_Latin_1 (Error_Text (R)) & String'("'"));

      R := Ary.Validate_Arity (Ary.At_Most (3), 5);
      Assert (not Ary.Is_Valid_Of (R), "At_Most (3) with 5 values shall fail");
      Assert
        (To_Latin_1 (Error_Text (R)) = "expected at most 3 values, got 5",
         String'("Arity identity golden for At_Most(3)/5 mismatch, got '")
         & To_Latin_1 (Error_Text (R))
         & String'("'"));

      R := Ary.Validate_Arity (Ary.At_Most (0), 1);
      Assert (not Ary.Is_Valid_Of (R), "At_Most (0) with 1 value shall fail");
      Assert
        (To_Latin_1 (Error_Text (R)) = "expected no value, got 1",
         String'("Arity identity golden for At_Most(0)/1 mismatch, got '")
         & To_Latin_1 (Error_Text (R))
         & String'("'"));
   end Test_Arity_Validation_Messages_Identity_Exact;

   --  @relation(FUNC-I18N-001)
   --  Identity goldens for the parameterizable Describe_Arity branches.
   procedure Test_Describe_Arity_Messages_Identity_Exact (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      Assert
        (To_Latin_1 (Ary_Describe (Ary.Arity'(Ary.Exactly (1)))) = "exactly 1",
         String'("Describe_Arity identity golden for Exactly(1) mismatch, got '")
         & To_Latin_1 (Ary_Describe (Ary.Arity'(Ary.Exactly (1))))
         & String'("'"));
      Assert
        (To_Latin_1 (Ary_Describe (Ary.Arity'(Ary.Exactly (3)))) = "exactly 3",
         String'("Describe_Arity identity golden for Exactly(3) mismatch, got '")
         & To_Latin_1 (Ary_Describe (Ary.Arity'(Ary.Exactly (3))))
         & String'("'"));
      Assert
        (To_Latin_1 (Ary_Describe (Ary.Arity'(Ary.At_Least (2)))) = "at least 2",
         String'("Describe_Arity identity golden for At_Least(2) mismatch, got '")
         & To_Latin_1 (Ary_Describe (Ary.Arity'(Ary.At_Least (2))))
         & String'("'"));
      Assert
        (To_Latin_1 (Ary_Describe (Ary.At_Most (4))) = "at most 4",
         String'("Describe_Arity identity golden for At_Most(4) mismatch, got '")
         & To_Latin_1 (Ary_Describe (Ary.At_Most (4)))
         & String'("'"));
      Assert
        (To_Latin_1 (Ary_Describe (Ary.Any_Count)) = "any number",
         String'("Describe_Arity identity golden for Any_Count mismatch, got '")
         & To_Latin_1 (Ary_Describe (Ary.Any_Count))
         & String'("'"));
   end Test_Describe_Arity_Messages_Identity_Exact;

   --  @relation(FUNC-I18N-004)
   --  The arity mismatch msgid carries (Spec_N, Value_Count) in that fixed
   --  order, AS-IS.  The rendered message stays byte-identical to the
   --  identity golden both before and after routing (the host callback
   --  substitutes); the template/param assertions fail until routing.
   procedure Test_Arity_Validate_Callback_Params_In_Documented_Order (T : in out I18n_Test) is
      --@covers llr_16_i18n.4
      pragma Unreferenced (T);
      R : Ary.Arity_Result;
   begin
      I18n.Deactivate;
      I18n.Activate (Substituting_Translate'Access, "fr");
      Reset_Recording;

      R := Ary.Validate_Arity (Ary.Arity'(Ary.Exactly (3)), 2);

      Assert
        (To_Latin_1 (Error_Text (R)) = "expected exactly 3 values, got 2",
         String'("Rendered arity message with substituting host callback mismatch, got '")
         & To_Latin_1 (Error_Text (R))
         & String'("'"));
      Assert
        (Callback_Call_Count = 1,
         "Validate_Arity shall consult the translation seam exactly once (fails until the call site is routed)");
      Assert
        (To_Latin_1 (Last_Msgid.Element) = "expected exactly {0} values, got {1}",
         String'("The arity msgid template shall travel untouched, got '")
         & To_Latin_1 (Last_Msgid.Element)
         & String'("'"));
      Assert (Last_Param_Count = 2, "The arity mismatch template carries exactly two parameters");
      Assert (To_Latin_1 (Last_Params (1)) = "3", "Parameter 1 (Spec_N) shall arrive first, AS-IS and unformatted");
      Assert
        (To_Latin_1 (Last_Params (2)) = "2", "Parameter 2 (Value_Count) shall arrive second, AS-IS and unformatted");

      I18n.Deactivate;
   end Test_Arity_Validate_Callback_Params_In_Documented_Order;

   --  @relation(FUNC-I18N-001)
   --  Parser missing-value identity.  Current composition renders the
   --  option name WITHOUT dashes: "Option 'out' requires a value".
   procedure Test_Parser_Missing_Value_Message_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--out");
      Options    : Par.Option_Vector (Par.Max_Options);
      Result     : Par.Parse_Result;
   begin
      I18n.Deactivate;
      Assert (Lex.Is_Success (Lex_Result), "The lexer shall succeed for '--out'");
      Par.Option_Vectors.Append (Options, Sup.Def_Option ('o', "out", True, "Output file"));
      Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      Assert (Par.Is_Error (Result), "A value-taking option without a value shall fail to parse");
      Assert
        (To_Latin_1 ((Aclida.CLI.Parsing.Get_Message (Par.Error_Of (Result)))) = "the option '--out' has no value",
         String'("Parser missing-value identity golden mismatch, got '")
         & To_Latin_1 ((Aclida.CLI.Parsing.Get_Message (Par.Error_Of (Result))))
         & String'("'"));
   end Test_Parser_Missing_Value_Message_Identity;

   --  @relation(FUNC-I18N-001)
   --  Parser unknown-option identity.
   procedure Test_Parser_Unknown_Option_Message_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--bogus");
      Options    : Par.Option_Vector (Par.Max_Options);
      Result     : Par.Parse_Result;
   begin
      I18n.Deactivate;
      Assert (Lex.Is_Success (Lex_Result), "The lexer shall succeed for '--bogus'");
      Par.Option_Vectors.Append (Options, Sup.Def_Flag ('v', "verbose", "Enable verbose output"));
      Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      Assert (Par.Is_Error (Result), "An unregistered option shall fail to parse");
      Assert
        (To_Latin_1 ((Aclida.CLI.Parsing.Get_Message (Par.Error_Of (Result)))) = "the option '--bogus' is not defined",
         String'("Parser unknown-option identity golden mismatch, got '")
         & To_Latin_1 ((Aclida.CLI.Parsing.Get_Message (Par.Error_Of (Result))))
         & String'("'"));
   end Test_Parser_Unknown_Option_Message_Identity;

   --  @relation(FUNC-I18N-004)
   --  The parser missing-value msgid carries the option name as typed (with
   --  its dashes) as its single parameter, consulted at render time.
   procedure Test_Parser_Missing_Value_Callback_Params (T : in out I18n_Test) is
      --@covers llr_16_i18n.4
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--out");
      Options    : Par.Option_Vector (Par.Max_Options);
      Result     : Par.Parse_Result;
      Rendered   : Text_Holders.Holder;
   begin
      I18n.Deactivate;
      I18n.Activate (Substituting_Translate'Access, "fr");
      Reset_Recording;

      Par.Option_Vectors.Append (Options, Sup.Def_Option ('o', "out", True, "Output file"));
      Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);

      Assert (Par.Is_Error (Result), "A value-taking option without a value shall fail to parse");
      Assert (Callback_Call_Count = 0, "The parser shall never consult the translation seam (ADR-0003 SPARK island)");
      Assert
        (To_Latin_1 ((Aclida.CLI.Parsing.Get_Message (Par.Error_Of (Result)))) = "the option '--out' has no value",
         String'("Parser diagnostic must store the untranslated default, got '")
         & To_Latin_1 ((Aclida.CLI.Parsing.Get_Message (Par.Error_Of (Result))))
         & String'("'"));

      --  The translation happens at render time, through the seam, exactly once.
      Rendered := Text_Holders.To_Holder ((Aclida.CLI.I18n.Parse_Messages.Localized_Message (Par.Error_Of (Result))));
      Assert
        (To_Latin_1 (Rendered.Element) = "the option '--out' has no value",
         String'("Rendered parser message with substituting host callback mismatch, got '")
         & To_Latin_1 (Rendered.Element)
         & String'("'"));
      Assert (Callback_Call_Count = 1, "The rendered parser message shall consult the translation seam exactly once");
      Assert
        (To_Latin_1 (Last_Msgid.Element) = "the option '{0}' has no value",
         String'("The parser missing-value msgid template shall travel untouched, got '")
         & To_Latin_1 (Last_Msgid.Element)
         & String'("'"));
      Assert (Last_Param_Count = 1, "The parser missing-value template carries exactly one parameter");
      Assert
        (To_Latin_1 (Last_Params (1)) = "--out",
         "Parameter 1 (option name, as typed) shall arrive AS-IS and unformatted");

      I18n.Deactivate;
   end Test_Parser_Missing_Value_Callback_Params;

   --  The unknown-option diagnostic renders through the seam with the option as
   --  typed (dashes included) as its only parameter; the parser never consults it.
   procedure Test_Localized_Unknown_Option_Consults_Seam (T : in out I18n_Test) is
      --@covers llr_16_i18n.4
      pragma Unreferenced (T);
      Lex_Result : constant Lex.Tokenize_Result := Lex_Seam.Tokenize ("--bogus");
      Options    : Par.Option_Vector (Par.Max_Options);
      Result     : Par.Parse_Result;
      Rendered   : Text_Holders.Holder;
   begin
      I18n.Deactivate;
      I18n.Activate (Substituting_Translate'Access, "fr");
      Reset_Recording;

      Par.Option_Vectors.Append (Options, Sup.Def_Option ('o', "out", True, "Output file"));
      Result := Par.Parse_With_Options (Lex_Result.Tokens, Options);
      Assert (Par.Is_Error (Result), "An unregistered option shall fail to parse");
      Assert (Callback_Call_Count = 0, "The parser shall never consult the translation seam");

      Rendered := Text_Holders.To_Holder ((Aclida.CLI.I18n.Parse_Messages.Localized_Message (Par.Error_Of (Result))));
      Assert
        (To_Latin_1 (Rendered.Element) = "the option '--bogus' is not defined",
         String'("Rendered unknown-option message mismatch, got '") & To_Latin_1 (Rendered.Element) & String'("'"));
      Assert (Callback_Call_Count = 1, "The rendered unknown-option message shall consult the seam exactly once");
      Assert
        (To_Latin_1 (Last_Msgid.Element) = "the option '{0}' is not defined",
         String'("The unknown-option msgid template shall travel untouched, got '")
         & To_Latin_1 (Last_Msgid.Element)
         & String'("'"));
      Assert (Last_Param_Count = 1, "The unknown-option template carries exactly one parameter");
      Assert (To_Latin_1 (Last_Params (1)) = "--bogus", "Parameter 1 (option name, as typed) shall arrive AS-IS");

      I18n.Deactivate;
   end Test_Localized_Unknown_Option_Consults_Seam;

   --  @relation(FUNC-I18N-001)
   --  Prerequisite default-failure identity for the two deterministic
   --  kinds (metadata key, custom predicate).  Published templates:
   --  "'{0}' requires metadata key '{1}'" and "'{0}' failed prerequisite
   --  '{1}'" with (command name, requirement) in that fixed order.
   procedure Test_Prerequisite_Default_Messages_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy application");
      Context            : Ctx.Execution_Context := Make_Prereq_Context (Command_Definition);
      Result             : Pri.Evaluation_Result;
   begin
      I18n.Deactivate;

      Cmd.Add_Prerequisite (Command_Definition, Pri.Require_Metadata ("config_loaded"));
      Context.Command_Definition := Command_Definition;
      Pri.Predicates.Evaluate_Predicate (Command_Definition, Context, 1, Result);
      Assert (not Pri.Is_Satisfied (Result), "A missing metadata key shall fail the prerequisite chain");
      Assert
        (To_Latin_1 (Pri.Error_Message_Of (Result)) = "the command 'deploy' requires the metadata key 'config_loaded'",
         String'("Prerequisite metadata-key identity golden mismatch, got '")
         & To_Latin_1 (Pri.Error_Message_Of (Result))
         & String'("'"));

      Command_Definition := Cmd.Make_Command ("deploy", "Deploy application");
      Context := Make_Prereq_Context (Command_Definition);
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Predicates.Require_Predicate (Failing_Predicate'Access, Predicate_Name => "workspace_clean"));
      Context.Command_Definition := Command_Definition;
      Pri.Predicates.Evaluate_Predicate (Command_Definition, Context, 1, Result);
      Assert (not Pri.Is_Satisfied (Result), "A failing predicate shall fail the prerequisite chain");
      Assert
        (To_Latin_1 (Pri.Error_Message_Of (Result)) = "the command 'deploy' failed the prerequisite 'workspace_clean'",
         String'("Prerequisite predicate identity golden mismatch, got '")
         & To_Latin_1 (Pri.Error_Message_Of (Result))
         & String'("'"));
   end Test_Prerequisite_Default_Messages_Identity;

   --  @relation(FUNC-I18N-004)
   --  The prerequisite msgid carries (command name, requirement) in that
   --  fixed order, per the published inventory template
   --  "'{0}' requires metadata key '{1}'".  NOTE: the current Default
   --  composition carries a "command " prefix OUTSIDE the template slots
   --  ("command 'deploy' requires metadata key 'config_loaded'"); the host
   --  callback's rendering is its own business (FUNC-I18N-004), so no
   --  byte-equality is asserted for the rendered message here — the
   --  identity Default is pinned by Test_Prerequisite_Default_Messages_
   --  Identity instead.  Template assertions fail until routing.
   procedure Test_Prerequisite_Callback_Params_In_Documented_Order (T : in out I18n_Test) is
      --@covers llr_16_i18n.4
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy application");
      Context            : Ctx.Execution_Context := Make_Prereq_Context (Command_Definition);
      Result             : Pri.Evaluation_Result;
   begin
      I18n.Deactivate;
      I18n.Activate (Substituting_Translate'Access, "fr");
      Reset_Recording;

      Cmd.Add_Prerequisite (Command_Definition, Pri.Require_Metadata ("config_loaded"));
      Context.Command_Definition := Command_Definition;
      Pri.Predicates.Evaluate_Predicate (Command_Definition, Context, 1, Result);

      Assert
        (not Pri.Is_Satisfied (Result),
         "The evaluation outcome shall not change while a translation callback is installed");
      Assert
        (Callback_Call_Count = 1,
         String'("Prerequisite evaluation shall consult the translation seam exactly once")
         & String'(" (fails until the call site is routed)"));
      Assert
        (To_Latin_1 (Last_Msgid.Element) = "the command '{0}' requires the metadata key '{1}'",
         String'("The prerequisite msgid template shall travel untouched, got '")
         & To_Latin_1 (Last_Msgid.Element)
         & String'("'"));
      Assert (Last_Param_Count = 2, "The prerequisite template carries exactly two parameters");
      Assert
        (To_Latin_1 (Last_Params (1)) = "deploy",
         "Parameter 1 (command name) shall arrive first, AS-IS and unformatted");
      Assert
        (To_Latin_1 (Last_Params (2)) = "config_loaded",
         "Parameter 2 (requirement key) shall arrive second, AS-IS and unformatted");

      I18n.Deactivate;
   end Test_Prerequisite_Callback_Params_In_Documented_Order;

   --  @relation(FUNC-I18N-004)
   --  The two value-comparison prerequisite kinds (metadata and environment
   --  variable "equals") must carry the expected value as a THIRD template
   --  parameter and must use their own msgid, distinct from the matching
   --  presence-kind msgid.  Together this lets a translation name the
   --  expected value and lets a translator tell the present check from the
   --  equals check.  Tagged with the prerequisites default-message LLR
   --  (llr_2_cmd_prerequisites.4).
   procedure Test_Prerequisite_Equals_Callback_Params_Include_Expected_Value (T : in out I18n_Test) is
      --@covers llr_2_cmd_prerequisites.4 llr_16_i18n.4
      pragma Unreferenced (T);
      Command_Definition : Cmd.Command := Cmd.Make_Command ("deploy", "Deploy application");
      Context            : Ctx.Execution_Context := Make_Prereq_Context (Command_Definition);
      Result             : Pri.Evaluation_Result;
   begin
      I18n.Deactivate;
      I18n.Activate (Substituting_Translate'Access, "fr");

      --  Metadata_Key_Equals: the expected value is the third parameter and
      --  the msgid is the equals-specific template.
      Reset_Recording;
      Cmd.Add_Prerequisite
        (Command_Definition, Pri.Require_Metadata_Value (Key => "profile", Expected_Value => "release"));
      Context.Command_Definition := Command_Definition;
      Pri.Predicates.Evaluate_Predicate (Command_Definition, Context, 1, Result);

      Assert (not Pri.Is_Satisfied (Result), "A missing metadata value shall fail the prerequisite chain");
      Assert
        (To_Latin_1 (Last_Msgid.Element) = "the command '{0}' requires the metadata '{1}' = '{2}'",
         String'("The metadata-equals msgid shall be the value-bearing template, got '")
         & To_Latin_1 (Last_Msgid.Element)
         & String'("'"));
      Assert
        (To_Latin_1 (Last_Msgid.Element) /= "the command '{0}' requires the metadata key '{1}'",
         "The metadata-equals msgid shall differ from the metadata-present msgid");
      Assert (Last_Param_Count = 3, "The metadata-equals template shall carry exactly three parameters");
      Assert
        (To_Latin_1 (Last_Params (1)) = "deploy",
         "Parameter 1 (command name) shall arrive first, AS-IS and unformatted");
      Assert
        (To_Latin_1 (Last_Params (2)) = "profile",
         "Parameter 2 (metadata key) shall arrive second, AS-IS and unformatted");
      Assert
        (To_Latin_1 (Last_Params (3)) = "release",
         "Parameter 3 (expected value) shall arrive third, AS-IS and unformatted");
      Assert
        (Ada.Strings.Fixed.Index (To_Latin_1 (Pri.Error_Message_Of (Result)), "release") > 0,
         String'("The rendered metadata-equals failure shall name the expected value, got '")
         & To_Latin_1 (Pri.Error_Message_Of (Result))
         & String'("'"));

      --  Environment_Variable_Equals: same shape, its own msgid.  The name
      --  is deliberately absent from any sane environment so the check
      --  fails deterministically.
      Command_Definition := Cmd.Make_Command ("deploy", "Deploy application");
      Context := Make_Prereq_Context (Command_Definition);
      Reset_Recording;
      Cmd.Add_Prerequisite
        (Command_Definition,
         Pri.Require_Environment_Value (Variable_Name => "ACLIDA_W2RE_ABSENT_MODE", Expected_Value => "release"));
      Context.Command_Definition := Command_Definition;
      Pri.Predicates.Evaluate_Predicate (Command_Definition, Context, 1, Result);

      Assert (not Pri.Is_Satisfied (Result), "A missing environment variable shall fail the prerequisite chain");
      Assert
        (To_Latin_1 (Last_Msgid.Element) = "the command '{0}' requires the environment variable '{1}' = '{2}'",
         String'("The environment-equals msgid shall be the value-bearing template, got '")
         & To_Latin_1 (Last_Msgid.Element)
         & String'("'"));
      Assert
        (To_Latin_1 (Last_Msgid.Element) /= "the command '{0}' requires the environment variable '{1}'",
         "The environment-equals msgid shall differ from the environment-present msgid");
      Assert (Last_Param_Count = 3, "The environment-equals template shall carry exactly three parameters");
      Assert
        (To_Latin_1 (Last_Params (1)) = "deploy",
         "Parameter 1 (command name) shall arrive first, AS-IS and unformatted");
      Assert
        (To_Latin_1 (Last_Params (2)) = "ACLIDA_W2RE_ABSENT_MODE",
         "Parameter 2 (variable name) shall arrive second, AS-IS and unformatted");
      Assert
        (To_Latin_1 (Last_Params (3)) = "release",
         "Parameter 3 (expected value) shall arrive third, AS-IS and unformatted");
      Assert
        (Ada.Strings.Fixed.Index (To_Latin_1 (Pri.Error_Message_Of (Result)), "release") > 0,
         String'("The rendered environment-equals failure shall name the expected value, got '")
         & To_Latin_1 (Pri.Error_Message_Of (Result))
         & String'("'"));

      I18n.Deactivate;
   end Test_Prerequisite_Equals_Callback_Params_Include_Expected_Value;

   --  @relation(FUNC-I18N-001)
   --  Identity goldens for the built-in value validators.  NOTE: the
   --  Max_Length golden has exactly one space before the 5 — the current
   --  composition feeds Positive'Image (" 5") straight into the message.
   procedure Test_Validation_Value_Check_Messages_Identity_Exact (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      Assert
        (Validation_Result_Message (Val.Not_Empty ("")) = "the value is empty",
         String'("Validation identity golden for empty mismatch, got '")
         & Validation_Result_Message (Val.Not_Empty (""))
         & String'("'"));
      Assert
        (Validation_Result_Message (Val.Not_Blank ("")) = "the value is empty",
         String'("Validation identity golden for blank mismatch, got '")
         & Validation_Result_Message (Val.Not_Blank (""))
         & String'("'"));
      Assert
        (Validation_Result_Message (Val.Not_Blank ("   ")) = "the value contains only whitespace",
         String'("Validation identity golden for all-whitespace mismatch, got '")
         & Validation_Result_Message (Val.Not_Blank ("   "))
         & String'("'"));
      Assert
        (Validation_Result_Message (Val.Max_Length ("hello!", 5)) = "the value is longer than 5 characters",
         String'("Validation identity golden for max-length mismatch, got '")
         & Validation_Result_Message (Val.Max_Length ("hello!", 5))
         & String'("'"));
      Assert
        (Validation_Result_Message (Val.Min_Length ("ab", 3)) = "the value is shorter than 3 characters",
         String'("Validation identity golden for min-length mismatch, got '")
         & Validation_Result_Message (Val.Min_Length ("ab", 3))
         & String'("'"));
      Assert
        (Validation_Result_Message (Val.Alphanumeric_Only ("hello!"))
         = "the value contains characters that are not letters or digits",
         String'("Validation identity golden for alphanumeric mismatch, got '")
         & Validation_Result_Message (Val.Alphanumeric_Only ("hello!"))
         & String'("'"));
   end Test_Validation_Value_Check_Messages_Identity_Exact;

   --  @relation(FUNC-I18N-004)
   --  The pattern-validator msgid carries the raw pattern as its single
   --  parameter.  Template assertions fail until routing.
   procedure Test_Validation_Pattern_Callback_Params (T : in out I18n_Test) is
      --@covers llr_16_i18n.4
      pragma Unreferenced (T);
      Result : Val.Validation_Result;
   begin
      I18n.Deactivate;
      I18n.Activate (Substituting_Translate'Access, "fr");
      Reset_Recording;

      Result := Val.Matches_Pattern ("HELLO", "^[a-z]+$");

      Assert
        (Validation_Result_Message (Result) = "the value does not match the pattern '^[a-z]+$'",
         String'("Rendered pattern message with substituting host callback mismatch, got '")
         & Validation_Result_Message (Result)
         & String'("'"));
      Assert
        (Callback_Call_Count = 1,
         "The pattern validator shall consult the translation seam exactly once (fails until the call site is routed)");
      Assert
        (To_Latin_1 (Last_Msgid.Element) = "the value does not match the pattern '{0}'",
         String'("The pattern msgid template shall travel untouched, got '")
         & To_Latin_1 (Last_Msgid.Element)
         & String'("'"));
      Assert (Last_Param_Count = 1, "The pattern template carries exactly one parameter");
      Assert (To_Latin_1 (Last_Params (1)) = "^[a-z]+$", "Parameter 1 (pattern) shall arrive AS-IS and unformatted");

      I18n.Deactivate;
   end Test_Validation_Pattern_Callback_Params;

   --  @relation(FUNC-I18N-001)
   --  Must_Have_One effect surfaces: the To_String description is the
   --  lowercase "at least one of ... and ..." composition, while the
   --  evaluation failure message capitalizes it; both join option names
   --  (with dashes) by " and ".
   procedure Test_Typed_Effect_At_Least_One_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      Effect      : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have_One (Eff.Argument_Access_Array'[1 => Alpha_Arg, 2 => Beta_Arg]);
      Description : constant String := Eff_If.To_String (Effect.all);
      Result      : constant Val.Validation_Result := Effect.Evaluate (Rule_Is_Present'Access, Rule_Get_Value'Access);
   begin
      I18n.Deactivate;
      Assert
        (Description = "at least one of '--alpha', '--beta' must be present",
         String'("Effect description identity golden mismatch, got '") & Description & String'("'"));
      Assert (Val.Single_Results.Is_Failure (Result), "Must_Have_One with neither option present shall fail");
      Assert
        (Validation_Result_Message (Result) = "at least one of the options '--alpha', '--beta' is required",
         String'("Effect evaluation identity golden mismatch, got '")
         & Validation_Result_Message (Result)
         & String'("'"));
   end Test_Typed_Effect_At_Least_One_Identity;

   --  @relation(FUNC-I18N-001)
   --  Typed-rule auto-message identity: with no custom message,
   --  Typed_Rules.Evaluate composes "<effect description> [when
   --  <condition description>]".
   --  EXCLUSION: the Fail effect's "unconditional failure" description is
   --  an internal sentinel compared by Typed_Rules — it must NOT be
   --  translated and is deliberately not tested here.  The
   --  "Constraint violated: {0}" wrapper is likewise unreachable from the
   --  public Evaluate path with a non-sentinel effect (it would require
   --  the excluded sentinel Fail effect) and is therefore not pinned.
   procedure Test_Typed_Rule_Wrapper_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      Effect : constant Eff_If.Effect_Interface_Ref :=
        Eff.Must_Have_One (Eff.Argument_Access_Array'[1 => Alpha_Arg, 2 => Beta_Arg]);
      Rule_1 : constant Rules.Typed_Rule := Rules.Rule (Cond.Present (Gamma_Arg), Effect);
      Result : constant Val.Validation_Result := Rules.Evaluate (Rule_1, Rule_Is_Present'Access, Rule_Get_Value'Access);
   begin
      I18n.Deactivate;
      Assert (Val.Single_Results.Is_Failure (Result), "A rule whose condition holds and whose effect fails shall fail");
      Assert
        (Validation_Result_Message (Result)
         = "at least one of the options '--alpha', '--beta' is required when '--gamma' is present",
         String'("Typed-rule auto-message identity golden mismatch, got '")
         & Validation_Result_Message (Result)
         & String'("'"));
   end Test_Typed_Rule_Wrapper_Identity;

   --  @relation(FUNC-I18N-001)
   --  Constrained-integer identity: parse failure of a range-constrained
   --  integer surfaces (input, range description) in the exact current
   --  composition.  Range description per the existing describe functions:
   --  "1 .. 10".
   procedure Test_Constrained_Integer_Invalid_Value_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      Arg     : constant Level_Args.Argument_Access := Level_Args.Create_Option (Long_Name => "level");
      Message : constant String := Add_Value_Raised_Message (Arg, "abc");
   begin
      I18n.Deactivate;
      Assert (Message'Length > 0, "Parsing 'abc' into a 1 .. 10 integer shall be reported as a rejection");
      Assert
        (Message = "value 'abc' is not an integer in the range 1 .. 10",
         String'("Integer invalid-value identity golden mismatch, got '") & Message & String'("'"));
   end Test_Constrained_Integer_Invalid_Value_Identity;

   --  @relation(FUNC-I18N-001)
   --  Enumeration close-miss identity: the listing carries (the did-you-mean
   --  is a help line of the run diagnostic, FUNC-DIAG-008)
   --  (input, canonical values).
   procedure Test_Constrained_Enum_Suggestion_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      Arg     : constant Mode_Args.Argument_Access := Mode_Args.Create_Option (Long_Name => "mode");
      Message : constant String := Add_Value_Raised_Message (Arg, "stat");
   begin
      I18n.Deactivate;
      Assert (Message'Length > 0, "Parsing 'stat' into a Start/Stop enumeration shall be reported as a rejection");
      Assert
        (Message = "value 'stat' is not one of the allowed values: 'start', 'stop'",
         String'("Enumeration suggestion identity golden mismatch, got '") & Message & String'("'"));
   end Test_Constrained_Enum_Suggestion_Identity;

   --  @relation(FUNC-I18N-001)
   --  Enumeration far-miss identity: the valid-values listing carries
   --  (input, canonical values).
   procedure Test_Constrained_Enum_No_Suggestion_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      Arg     : constant Mode_Args.Argument_Access := Mode_Args.Create_Option (Long_Name => "mode");
      Message : constant String := Add_Value_Raised_Message (Arg, "zzz");
   begin
      I18n.Deactivate;
      Assert (Message'Length > 0, "Parsing 'zzz' into a Start/Stop enumeration shall be reported as a rejection");
      Assert
        (Message = "value 'zzz' is not one of the allowed values: 'start', 'stop'",
         String'("Enumeration valid-values identity golden mismatch, got '") & Message & String'("'"));
   end Test_Constrained_Enum_No_Suggestion_Identity;

   --  @relation(FUNC-I18N-001)
   --  Constrained-string identity: a value outside the allowed set surfaces
   --  (input, quoted allowed values) in the exact current composition — the
   --  message carries a "Value " prefix and the allowed set is rendered
   --  quoted (per Aclida_Types_Constrained_Strings_Tests).
   procedure Test_Constrained_String_Not_In_Allowed_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      Arg     : constant Format_Args.Argument_Access := Format_Args.Create_Option (Long_Name => "format");
      Allowed : Format_Args.Value_Vector := Format_Args.Value_Vectors.Empty_Vector;
   begin
      I18n.Deactivate;
      Format_Args.Value_Vectors.Append (Allowed, "a");
      Format_Args.Value_Vectors.Append (Allowed, "b");
      Format_Args.Allow_Values (Arg, Allowed);
      Aclida_Value_Support.Add_Accepted (Arg.all, "x");
      declare
         Message : constant String := Validate_Failure_Message (Arg);
      begin
         Assert (Message'Length > 0, "A value outside the allowed set shall return a validation failure on Validate");
         Assert
           (Message = "value 'x' is not one of the allowed values: 'a', 'b'",
            String'("String allowed-values identity golden mismatch, got '") & Message & String'("'"));
      end;
   end Test_Constrained_String_Not_In_Allowed_Identity;

   --  @relation(FUNC-I18N-001)
   --  Constrained-float identity: out-of-range parse surfaces (input, range
   --  description) in the exact current composition.  The range description
   --  uses the type's 'Image rendering (scientific notation for a
   --  digits-6 float).
   procedure Test_Constrained_Float_Out_Of_Range_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      Arg     : constant Ratio_Args.Argument_Access := Ratio_Args.Create_Option (Long_Name => "ratio");
      Message : constant String := Add_Value_Raised_Message (Arg, "99.0");
   begin
      I18n.Deactivate;
      Assert (Message'Length > 0, "Parsing '99.0' into a 0.0 .. 10.0 float shall be reported as a rejection");
      declare
         --  NOTE: the value is quoted without escapes (KI-029) and the
         --  range uses the decimal notation, without trailing zeros.
         Golden   : constant String := "value '99.0' is not in the range 0 .. 10";
         Diff_Pos : Natural := 0;
      begin
         if Message'Length = Golden'Length then
            for I in Golden'Range loop
               if Message (I) /= Golden (I) then
                  Diff_Pos := I;
                  exit;
               end if;
            end loop;
         end if;
         if Diff_Pos = 0 then
            Assert
              (Message = Golden,
               String'("Float out-of-range identity golden mismatch: lengths")
               & Natural'Image (Message'Length)
               & String'(" vs")
               & Natural'Image (Golden'Length)
               & String'(", got '")
               & Message
               & String'("'"));
         else
            Assert
              (Message = Golden,
               String'("Float out-of-range identity golden mismatch at position")
               & Natural'Image (Diff_Pos)
               & String'(": got code")
               & Natural'Image (Character'Pos (Message (Diff_Pos)))
               & String'(" want code")
               & Natural'Image (Character'Pos (Golden (Diff_Pos))));
         end if;
      end;
   end Test_Constrained_Float_Out_Of_Range_Identity;

   --  @relation(FUNC-I18N-001)
   --  Shortcut Add empty-token rejection identity (public Static provider).
   procedure Test_Shortcut_Add_Empty_Token_Message_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      P      : SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Exp    : SC.Token_Vector := SC.Empty_Tokens;
      Result : SC.Result_Type := SC.Make_Success;
   begin
      I18n.Deactivate;
      SC.Append (Exp, "remote");
      SC.Add (P, "", Exp, Result);
      Assert (SC.Is_Failure (Result), "Add with an empty Token shall fail");
      if SC.Is_Failure (Result) then
         Assert
           (Latin_1_Text (Errs.Get_Message (SC.Get_Error (Result))) = "the shortcut token is empty",
            String'("Shortcut Add empty-token identity golden mismatch, got '")
            & Latin_1_Text (Errs.Get_Message (SC.Get_Error (Result)))
            & String'("'"));
      end if;
   end Test_Shortcut_Add_Empty_Token_Message_Identity;

   --  @relation(FUNC-I18N-001)
   --  Shortcut Remove unregistered-token rejection identity.
   procedure Test_Shortcut_Remove_Unregistered_Token_Message_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      P      : SC.Static_Shortcut_Provider := SC.Make ("app.static");
      Result : SC.Result_Type := SC.Make_Success;
   begin
      I18n.Deactivate;
      SC.Remove (P, "never-registered", Result);
      Assert (SC.Is_Failure (Result), "Remove of an unregistered Token shall fail");
      if SC.Is_Failure (Result) then
         Assert
           (Latin_1_Text (Errs.Get_Message (SC.Get_Error (Result))) = "the shortcut token is not registered",
            String'("Shortcut Remove unregistered identity golden mismatch, got '")
            & Latin_1_Text (Errs.Get_Message (SC.Get_Error (Result)))
            & String'("'"));
      end if;
   end Test_Shortcut_Remove_Unregistered_Token_Message_Identity;

   --  @relation(FUNC-I18N-001)
   --  PowerShell completion-install unsupported-message identity (public
   --  Install.Unsupported_Message surface; the trailing slot carries the
   --  full follow-up command example).
   procedure Test_Completion_PowerShell_Unsupported_Message_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
      Message : constant String := To_Latin_1 (Install.Unsupported_Message (Shells.Powershell, "myapp"));
   begin
      I18n.Deactivate;
      Assert
        (Message
         = "automatic installation is not available for PowerShell: append the script with "
           & "'myapp completion powershell >> $PROFILE'",
         String'("PowerShell unsupported-message identity golden mismatch, got '") & Message & String'("'"));
   end Test_Completion_PowerShell_Unsupported_Message_Identity;

   --  @relation(FUNC-I18N-001)
   --  Shell-catalog Kind_Description identity (public getter, FUNC-SHELL-009
   --  catalog single source of truth).
   procedure Test_Completion_Shell_Descriptions_Identity (T : in out I18n_Test) is
      --@covers llr_16_i18n.1
      pragma Unreferenced (T);
   begin
      I18n.Deactivate;
      Assert
        ((Shells.Kind_Description (Shells.Bash)) = "Bash completion script",
         String'("Kind_Description identity golden for Bash mismatch, got '")
         & (Shells.Kind_Description (Shells.Bash))
         & String'("'"));
      Assert
        ((Shells.Kind_Description (Shells.Zsh)) = "Zsh completion script",
         String'("Kind_Description identity golden for Zsh mismatch, got '")
         & (Shells.Kind_Description (Shells.Zsh))
         & String'("'"));
   end Test_Completion_Shell_Descriptions_Identity;

   ---------------------------------------------------------------------------
   --  Delimiter Annotation Messages (FUNC-HELP-021 AC4, tech spec
   --  option-value-surface.md section 4.13)
   --
   --  The help routes "values separated by {0}" (ctxt "annotation")
   --  and the joining msgids "{0}, {1}" / "{0} or {1}" (ctxt "annotation")
   --  through the seam.  The spy records every request and returns the
   --  host-substituted template, as a real host catalogue does, so the
   --  joined list it receives as {0} of the outer msgid is the composed text.
   ---------------------------------------------------------------------------

   Max_Delim_Records : constant := 128;

   type Delim_Record is record
      Msgid       : Text_Holders.Holder;
      Msgctxt     : Text_Holders.Holder;
      Param_Count : Natural;
      Param_1     : Text_Holders.Holder;
      Param_2     : Text_Holders.Holder;
   end record;

   Delim_Records : array (1 .. Max_Delim_Records) of Delim_Record;
   Delim_Count   : Natural := 0;

   function Delim_Spy (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      if Delim_Count < Max_Delim_Records then
         Delim_Count := Delim_Count + 1;
         Delim_Records (Delim_Count) :=
           (Msgid       => Text_Holders.To_Holder (I18n.Msgid (Request)),
            Msgctxt     => Text_Holders.To_Holder (I18n.Msgctxt (Request)),
            Param_Count => I18n.Param_Count (Request),
            Param_1     =>
              Text_Holders.To_Holder (if I18n.Param_Count (Request) >= 1 then I18n.Param (Request, 1) else ""),
            Param_2     =>
              Text_Holders.To_Holder (if I18n.Param_Count (Request) >= 2 then I18n.Param (Request, 2) else ""));
      end if;
      return Substitute_Tokens (I18n.Msgid (Request), Params_Of (Request), I18n.Param_Count (Request));
   end Delim_Spy;

   --  Index of the first recorded request with Msgid and the parameters
   --  P1 (and P2 when non-empty); 0 when none.
   function Find_Delim (Msgid : String; P1 : String; P2 : String := "") return Natural is
   begin
      for I in 1 .. Delim_Count loop
         if To_Latin_1 (Delim_Records (I).Msgid.Element) = Msgid
           and then To_Latin_1 (Delim_Records (I).Param_1.Element) = P1
           and then (P2 = "" or else To_Latin_1 (Delim_Records (I).Param_2.Element) = P2)
         then
            return I;
         end if;
      end loop;
      return 0;
   end Find_Delim;

   --  Number of recorded requests with Msgid.
   function Count_Delim (Msgid : String) return Natural is
      N : Natural := 0;
   begin
      for I in 1 .. Delim_Count loop
         if To_Latin_1 (Delim_Records (I).Msgid.Element) = Msgid then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Count_Delim;

   --  Help text (UTF-8 bytes) of a fresh root carrying one delimited option
   --  "--tag" with the given delimiter set, rendered with Delim_Spy
   --  installed; the recording is reset first.
   function Delimited_Help (Delimiters : String) return String is
      App : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "myapp", Description => "Test app");
   begin
      Root.Add_Option
        (App,
         Format_Args.Create_Option
           (Long_Name   => "tag",
            Description => "Tag",
            Arity_In    => Ary.One_Plus,
            Delimiters  => Args.Delimiters (Delimiters)));
      Delim_Count := 0;
      Root.Set_Translation_Function (App, Delim_Spy'Access);
      declare
         Text : constant String := Root.Generate_Help (App, Width => 120);
      begin
         I18n.Deactivate;
         return Text;
      end;
   end Delimited_Help;

   VALUES_MSGID : constant String := "values separated by {0}";
   OR_MSGID     : constant String := "{0} or {1}";
   COMMA_MSGID  : constant String := "{0}, {1}";

   --  @relation(FUNC-HELP-021) @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   procedure Test_Delimiter_Annotation_Msgid_Through_Seam (T : in out I18n_Test) is
      --@covers llr_12_help.20 llr_16_i18n.3 llr_16_i18n.4
      pragma Unreferenced (T);
      Text : constant String := Delimited_Help (",");
      I    : constant Natural := Find_Delim (VALUES_MSGID, "','");
   begin
      Assert (I > 0, "021-AC4: the callback must receive msgid 'values separated by {0}' with {0} = the quoted ','");
      if I > 0 then
         Assert
           (To_Latin_1 (Delim_Records (I).Msgctxt.Element) = "annotation",
            "021-AC4: msgid 'values separated by {0}' travels with ctxt 'annotation', got '"
            & To_Latin_1 (Delim_Records (I).Msgctxt.Element)
            & "'");
         Assert (Delim_Records (I).Param_Count = 1, "021-AC4: 'values separated by {0}' carries exactly 1 parameter");
      end if;
      Assert
        (Count_Delim (OR_MSGID) = 0 and then Count_Delim (COMMA_MSGID) = 0,
         "021 (tech spec 4.13): a single delimiter needs no joining msgid");
      Assert
        (Ada.Strings.Fixed.Index (Text, "(values separated by ',')") > 0,
         "021-AC3: the help renders the parentheses around the translated annotation");
   end Test_Delimiter_Annotation_Msgid_Through_Seam;

   --  @relation(FUNC-HELP-021) @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   procedure Test_Delimiter_Joining_Msgids_Through_Seam (T : in out I18n_Test) is
      --@covers llr_12_help.20 llr_16_i18n.3 llr_16_i18n.4
      pragma Unreferenced (T);
   begin
      --  Two characters: "{0} or {1}" joins the pair.
      declare
         Text  : constant String := Delimited_Help (",;");
         I_Or  : constant Natural := Find_Delim (OR_MSGID, "','", "';'");
         I_Out : constant Natural := Find_Delim (VALUES_MSGID, "',' or ';'");
      begin
         Assert (I_Or > 0, "021 (tech spec 4.13): ',;' -> '{0} or {1}' with params (',' and ';' quoted)");
         if I_Or > 0 then
            Assert
              (To_Latin_1 (Delim_Records (I_Or).Msgctxt.Element) = "annotation"
               and then Delim_Records (I_Or).Param_Count = 2,
               "021 (tech spec 4.13): '{0} or {1}' travels with ctxt 'annotation' and 2 parameters");
         end if;
         Assert (Count_Delim (COMMA_MSGID) = 0, "021 (tech spec 4.13): two characters need no '{0}, {1}'");
         Assert (I_Out > 0, "021-AC4: the outer msgid receives the joined list (',' or ';' quoted) as its parameter");
         Assert
           (Ada.Strings.Fixed.Index (Text, "(values separated by ',' or ';')") > 0,
            "021-AC3: two delimiters render (values separated by ',' or ';')");
      end;

      --  Three characters: "{0}, {1}" for the earlier pair, then
      --  "{0} or {1}" with the list so far and the last character.
      declare
         Text    : constant String := Delimited_Help (",;:");
         I_Comma : constant Natural := Find_Delim (COMMA_MSGID, "','", "';'");
         I_Or    : constant Natural := Find_Delim (OR_MSGID, "',', ';'", "':'");
         I_Out   : constant Natural := Find_Delim (VALUES_MSGID, "',', ';' or ':'");
      begin
         Assert (I_Comma > 0, "021 (tech spec 4.13): ',;:' -> '{0}, {1}' with params (',' and ';' quoted)");
         if I_Comma > 0 then
            Assert
              (To_Latin_1 (Delim_Records (I_Comma).Msgctxt.Element) = "annotation"
               and then Delim_Records (I_Comma).Param_Count = 2,
               "021 (tech spec 4.13): '{0}, {1}' travels with ctxt 'annotation' and 2 parameters");
         end if;
         Assert (I_Or > 0, "021 (tech spec 4.13): ',;:' -> '{0} or {1}' with params (list so far, ':' quoted)");
         Assert
           (I_Out > 0, "021-AC4: the outer msgid receives the joined list (',', ';' or ':' quoted) as its parameter");
         Assert
           (Ada.Strings.Fixed.Index (Text, "(values separated by ',', ';' or ':')") > 0,
            "021-AC3: three delimiters render (values separated by ',', ';' or ':')");
      end;
   end Test_Delimiter_Joining_Msgids_Through_Seam;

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
           ("Test_Active_Locale_Empty_When_No_Seam_Active", Test_Active_Locale_Empty_When_No_Seam_Active'Access));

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
           ("Test_Translate_Unknown_Msgid_Returned_Verbatim", Test_Translate_Unknown_Msgid_Returned_Verbatim'Access));
      S.Add_Test
        (Caller.Create ("Test_Deactivate_Restores_Identity_Mapping", Test_Deactivate_Restores_Identity_Mapping'Access));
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
           ("Test_Plural_Tuple_Transmitted_Exactly_As_Sent", Test_Plural_Tuple_Transmitted_Exactly_As_Sent'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Plural_Count_Forwarded_As_Is_For_All_Values",
            Test_Plural_Count_Forwarded_As_Is_For_All_Values'Access));

      --  Parameter Passing tests (FUNC-I18N-004)
      S.Add_Test
        (Caller.Create
           ("Test_Params_Arrive_As_Is_In_Documented_Order", Test_Params_Arrive_As_Is_In_Documented_Order'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Full_Capacity_Params_Keep_Order_And_Content",
            Test_Full_Capacity_Params_Keep_Order_And_Content'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Callback_Receives_Exactly_Count_Params", Test_Callback_Receives_Exactly_Count_Params'Access));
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
           ("Test_Normalize_Locale_Primary_Subtag_Table", Test_Normalize_Locale_Primary_Subtag_Table'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Detect_Locale_Follows_Documented_Precedence",
            Test_Detect_Locale_Follows_Documented_Precedence'Access));
      S.Add_Test
        (Caller.Create ("Test_Root_Set_Locale_Override_Roundtrip", Test_Root_Set_Locale_Override_Roundtrip'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Root_Set_Locale_Empty_Restores_Detection", Test_Root_Set_Locale_Empty_Restores_Detection'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Root_Default_Locale_Matches_Environment_Contract",
            Test_Root_Default_Locale_Matches_Environment_Contract'Access));
      S.Add_Test
        (Caller.Create ("Test_Root_Locale_Override_Is_Per_Root", Test_Root_Locale_Override_Is_Per_Root'Access));

      --  Root_Command Wiring tests (FUNC-I18N-002, FUNC-I18N-003)
      S.Add_Test
        (Caller.Create
           ("Test_Root_Get_Translation_Function_Default_Null", Test_Root_Get_Translation_Function_Default_Null'Access));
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

      --  Call-Site Sweep: identity goldens (FUNC-I18N-001)
      S.Add_Test
        (Caller.Create
           ("Test_Arity_Validation_Messages_Identity_Exact", Test_Arity_Validation_Messages_Identity_Exact'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Describe_Arity_Messages_Identity_Exact", Test_Describe_Arity_Messages_Identity_Exact'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Parser_Missing_Value_Message_Identity", Test_Parser_Missing_Value_Message_Identity'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Parser_Unknown_Option_Message_Identity", Test_Parser_Unknown_Option_Message_Identity'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Prerequisite_Default_Messages_Identity", Test_Prerequisite_Default_Messages_Identity'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Validation_Value_Check_Messages_Identity_Exact",
            Test_Validation_Value_Check_Messages_Identity_Exact'Access));
      S.Add_Test
        (Caller.Create ("Test_Typed_Effect_At_Least_One_Identity", Test_Typed_Effect_At_Least_One_Identity'Access));
      S.Add_Test (Caller.Create ("Test_Typed_Rule_Wrapper_Identity", Test_Typed_Rule_Wrapper_Identity'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Constrained_Integer_Invalid_Value_Identity", Test_Constrained_Integer_Invalid_Value_Identity'Access));
      S.Add_Test
        (Caller.Create ("Test_Constrained_Enum_Suggestion_Identity", Test_Constrained_Enum_Suggestion_Identity'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Constrained_Enum_No_Suggestion_Identity", Test_Constrained_Enum_No_Suggestion_Identity'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Constrained_String_Not_In_Allowed_Identity", Test_Constrained_String_Not_In_Allowed_Identity'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Constrained_Float_Out_Of_Range_Identity", Test_Constrained_Float_Out_Of_Range_Identity'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Shortcut_Add_Empty_Token_Message_Identity", Test_Shortcut_Add_Empty_Token_Message_Identity'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Shortcut_Remove_Unregistered_Token_Message_Identity",
            Test_Shortcut_Remove_Unregistered_Token_Message_Identity'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Completion_PowerShell_Unsupported_Message_Identity",
            Test_Completion_PowerShell_Unsupported_Message_Identity'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Completion_Shell_Descriptions_Identity", Test_Completion_Shell_Descriptions_Identity'Access));

      --  Call-Site Sweep: callback parameter order (FUNC-I18N-004,
      --  fail-by-design until the call sites are routed)
      S.Add_Test
        (Caller.Create
           ("Test_Arity_Validate_Callback_Params_In_Documented_Order",
            Test_Arity_Validate_Callback_Params_In_Documented_Order'Access));
      S.Add_Test
        (Caller.Create ("Test_Parser_Missing_Value_Callback_Params", Test_Parser_Missing_Value_Callback_Params'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Localized_Unknown_Option_Consults_Seam", Test_Localized_Unknown_Option_Consults_Seam'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Prerequisite_Callback_Params_In_Documented_Order",
            Test_Prerequisite_Callback_Params_In_Documented_Order'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Prerequisite_Equals_Callback_Params_Include_Expected_Value",
            Test_Prerequisite_Equals_Callback_Params_Include_Expected_Value'Access));
      S.Add_Test
        (Caller.Create ("Test_Validation_Pattern_Callback_Params", Test_Validation_Pattern_Callback_Params'Access));

      --  Delimiter annotation messages (FUNC-HELP-021 AC4, ADR-0031)
      S.Add_Test
        (Caller.Create
           ("Test_Delimiter_Annotation_Msgid_Through_Seam", Test_Delimiter_Annotation_Msgid_Through_Seam'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Delimiter_Joining_Msgids_Through_Seam", Test_Delimiter_Joining_Msgids_Through_Seam'Access));

      return S;
   end Suite;

end Aclida_I18n_Tests;
