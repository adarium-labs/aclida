-------------------------------------------------------------------------------
--  Aclida.CLI.Commands.Root_Command - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-CMD-010)
--    @relation(FUNC-CMD-011)
--    @relation(FUNC-CMD-012)
--    @relation(FUNC-CMD-013)
--    @relation(FUNC-CMD-014)
--    @relation(FUNC-CMD-015)
--    @relation(FUNC-CMD-003)
--    @relation(FUNC-HELP-010)
--    @relation(FUNC-HELP-011)
--    @relation(FUNC-HELP-012)
--    @relation(FUNC-PARSE-024)
--    @relation(FUNC-PARSE-025)
--    @relation(FUNC-PARSE-026)
--    @relation(FUNC-PARSE-027)

with Ada.Containers;
with Ada.Containers.Vectors;
with Ada.Directories;
with Ada.Exceptions;
with Ada.Streams.Stream_IO;
with Aclida.CLI.Arity;
with Aclida.CLI.Code_Point_Slice;
with Aclida.CLI.Conversion_Boundary;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.I18n.Parse_Messages;
with Anystrings_UTF_8_Replace;
with Aclida.CLI.Command_Lookup;
with Aclida.CLI.Env_Decisions;
with Aclida.CLI.Env_Diagnostics;
with Aclida.CLI.Env_Fields;
with Aclida.CLI.Env_Reader;
with Aclida.CLI.Commands.Root_Command.Internal;
with Aclida.CLI.Env_Text;
with Aclida.CLI.Environment;
with Aclida.CLI.Types.Constrained.Booleans;
with Aclida.CLI.Value_Source;
with Aclida.CLI.Value_State;
with Aclida.CLI.Ingress;
with Aclida.CLI.Ingress_Rejection;
with Aclida.CLI.String_Type_Text;
with Aclida.CLI.Text_Seam;
with Aclida.Errors;
with Aclida.CLI.Value_Slices;
with Aclida.OS_Ingress;
with Aclida.Conversion;
with Aclida.OS_Ingress_Decoding;
with Aclida.UTF_8.Simple_Case;
with Aclida.UTF_8.Substitution;
with Aclida.CLI.Completion.Engine;
with Aclida.CLI.Completion.Shells;
with Aclida.CLI.Completion.Shells.Builtins;
with Aclida.CLI.Completion.Shells.Detect;
with Aclida.CLI.Completion.Install;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Descriptions;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Effect_Interface;
with Aclida.CLI.Diagnostics.Rendering;
with Aclida.CLI.Recording;
with Aclida.CLI.Rule_Witnesses;
with Aclida.CLI.Translator_Failure;
with Aclida.CLI.Parsing;
with Termicap.Dimensions;

with Aclida.CLI.Help.Builder;
with Aclida.CLI.Help.Renderer;
with Aclida.CLI.Shortcuts.Handle.Callbacks;
with Aclida.CLI.Value_Providers.Handle.Callbacks;
with Aclida.CLI.Types.Constrained.Strings;

with Aclida.CLI.Terminal_Seam;

package body Aclida.CLI.Commands.Root_Command is

   package Cmd renames Aclida.CLI.Command;
   package CO renames Aclida.CLI.Callback_Outcome;
   package Exec renames Aclida.CLI.Execution;
   package Hks renames Aclida.CLI.Hooks;
   package Args renames Aclida.CLI.Arguments;

   --  Exec.Command_Handler visibility comes from the spec's
   --  use_type_clause (needed by the Add_Subcommand / Set_Handler
   --  preconditions @relation(REQ-TOPIC-003)).
   use type Args.Argument_Access;
   use type Aclida.CLI.Shortcuts.Nullable_Shortcut_Provider_Access;
   use type Cmd.Exit_Code_Style;
   use type Cmd.Exit_Code_Declaration_Status;
   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Par renames Aclida.CLI.Parsing.Parser;
   package AST renames Aclida.CLI.Parsing.AST;
   package Ctx renames Aclida.CLI.Context;
   package Opt renames Aclida.CLI.Command.Options;
   package Ser renames Aclida.CLI.Command.Serialization;
   package Ari renames Aclida.CLI.Arity;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   use type Ada.Containers.Count_Type;
   use type Aclida.CLI.Completion.Shells.Backend.Nullable_Shell_Backend_Access;
   use type AST.AST_Node_Kind;
   use type Aclida.CLI.Parsing.Parse_Error_Kind;
   use type Aclida.CLI.Help.Section_Kind;
   package Parsing renames Aclida.CLI.Parsing;
   package Str_Vec renames Aclida.Containers.String_Vectors;
   package Val renames Aclida.CLI.Validation;
   --  Note: Rel (Relationships) is renamed in the spec and visible here
   package Sug renames Aclida.CLI.Suggestions;
   package Booleans renames Aclida.CLI.Types.Constrained.Booleans;
   package Env renames Aclida.CLI.Environment;
   package Env_Internal renames Aclida.CLI.Env_Decisions;
   package Root_Internal renames Aclida.CLI.Commands.Root_Command.Internal;
   package Inst renames Aclida.CLI.Completion.Install;
   package Shell_Detect renames Aclida.CLI.Completion.Shells.Detect;
   package Shell_Backend renames Aclida.CLI.Completion.Shells.Backend;
   package Shell_Registry renames Aclida.CLI.Completion.Shells.Registry;
   package Shell_Registry_Results renames Shell_Registry.Registry_Results;
   package Shell_Builtins renames Aclida.CLI.Completion.Shells.Builtins;
   --  The native octets of each argv element, beside the decoded text (ADR-0045 section 4).
   package Native_Vectors renames Aclida.CLI.Native_Vectors;

   --  Where a bound value sits in the argv (ADR-0045 section 4, provenance rule). Arg is the
   --  element of the argv the parser read (0: no origin, the raw value is the text). Before is the
   --  number of scalars of that element's decoded text that come before the value; the value ends
   --  after Through scalars, or at the end of the element when To_End. An empty value has
   --  Through = Before.
   type Value_Origin is record
      Arg     : Natural := 0;
      Before  : Natural := 0;
      Through : Natural := 0;
      To_End  : Boolean := True;
   end record;

   --  The origin of a value with no place in the argv: a bare option's implicit value.
   No_Origin : constant Value_Origin := (Arg => 0, Before => 0, Through => 0, To_End => True);

   --  The origin of the value of Value_Loc, whole or attached: Loc.First is the code point where an
   --  attached value starts (`--name=`, `-x`, after any prefix), 0 for a whole element. An attached
   --  value runs to the end of its element.
   function Token_Origin (Value_Loc : Aclida.CLI.Parsing.Source_Loc) return Value_Origin is
   begin
      return
        (Arg     => Value_Loc.Arg,
         Before  => (if Value_Loc.First = 0 then 0 else Value_Loc.First - 1),
         Through => 0,
         To_End  => True);
   end Token_Origin;

   --  The native octets of a value bound from argv (ADR-0045 section 4): the octets of its element
   --  from those consumed by the first Before scalars up to those consumed by the first Through
   --  scalars, cut by Aclida.OS_Ingress_Decoding.Raw_Slice (proved: the octets between the two
   --  decoding boundaries Octets_Before (Before) and Octets_Before (Through)). Whatever precedes the
   --  value (a non-ASCII prefix included), and the value of each delimited field (empty fields
   --  included), keeps the octets received. Without an origin, the raw value is the text's own
   --  octets.
   --
   --  Text is the decoded text of the value (the caller's To_UTF_8 of it), returned as is when
   --  there is no origin or the value is empty.
   --
   --  The lexer link is a precondition, not a proof (decision A12): the value's text is the slice
   --  [Before, Through) of its element's decoded text, an invariant of the lexer (Assign_Locations),
   --  TESTED, not proved. It makes Raw_Slice's precondition hold for every origin of an argv
   --  element: Before <= Through <= Scalar_Count (Element), and the element is at most the ingress
   --  limit MAX_INPUT_LENGTH. The caller establishes it; the lexer tests pin it. Tests:
   --  Aclida_Argv_Ingress_Tests Test_Short_Equals_Prefix_Locates_Value,
   --  Test_Short_Equals_Prefix_Multi_Scalar_Value, Test_Non_ASCII_Prefix, Test_Delimited_Each_Field,
   --  Test_Delimited_Last_Field_Edge, Test_Multibyte_Delimiter_Edge_Empty, Test_E2_82,
   --  Test_E0_80_80; Aclida.OS_Ingress_Tests (Raw_Slice).
   function Native_Value (Native_Argv : Native_Vectors.Vector; Text : String; Origin : Value_Origin) return String
   with
     SPARK_Mode => On,
     Global     => null,
     Pre        =>
       Text'First = 1
       and then (for all I in 1 .. Natural (Native_Vectors.Length (Native_Argv)) =>
                   Native_Vectors.Element (Native_Argv, Positive (I))'Length
                   <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH)
       and then (if Origin.Arg in 1 .. Natural (Native_Vectors.Length (Native_Argv))
                 then
                   (if Origin.To_End
                    then
                      Origin.Before
                      <= Aclida.OS_Ingress_Decoding.Scalar_Count
                           (Native_Vectors.Element (Native_Argv, Positive (Origin.Arg)))
                    else
                      Origin.Before <= Origin.Through
                      and then Origin.Through
                               <= Aclida.OS_Ingress_Decoding.Scalar_Count
                                    (Native_Vectors.Element (Native_Argv, Positive (Origin.Arg))))),
     --@covers llr_8_parse.70
     Post       => Native_Value'Result'First = 1
   is
   begin
      if Origin.Arg not in 1 .. Natural (Native_Vectors.Length (Native_Argv)) or else Text'Length = 0 then
         return Text;
      end if;
      declare
         Element : constant String := Native_Vectors.Element (Native_Argv, Positive (Origin.Arg));
         Through : constant Natural :=
           (if Origin.To_End then Aclida.OS_Ingress_Decoding.Scalar_Count (Element) else Origin.Through);
      begin
         return Aclida.OS_Ingress_Decoding.Raw_Slice (Element, Origin.Before, Through);
      end;
   end Native_Value;

   --  The text of a value bound from argv (ADR-0045 section 4, decision A-U5b-6.1, precedent A12): the
   --  typed slice of the element of the lexed argv, cut at the scalars of Origin by
   --  Aclida.CLI.Value_Slices.Scalar_Slice. The slice is well-formed and an exact substring of its
   --  element (proved). Its equality with Text, the value the lexer gave the AST, is a precondition of
   --  the bridge, not a proof: the lexer's Assign_Locations is not in SPARK. It is TESTED by the named
   --  tests of the lot (Aclida_Argv_Ingress_Tests, Test_Text_Bridge_*). Without an origin, or for an
   --  empty value, the text is Text's own: a transitional bridge (Text_Seam) for declared values.
   function Lexed_Text
     (Lexed_Argv : Str_Vec.Vector; Text : String_Type; Origin : Value_Origin) return Aclida.UTF_8.UTF_8_String
   with
     Pre  =>
       (for all I in 1 .. Natural (Str_Vec.Length (Lexed_Argv)) =>
          Str_Vec.Element (Lexed_Argv, Positive (I))'Length <= Aclida.Conversion.MAX_INPUT_LENGTH)
       and then (Origin.Arg in 1 .. Natural (Str_Vec.Length (Lexed_Argv)) or else Length (Text) = 0)
       and then (if Origin.Arg in 1 .. Natural (Str_Vec.Length (Lexed_Argv))
                 then
                   (if Origin.To_End
                    then
                      Origin.Before
                      <= Aclida.CLI.Value_Slices.Scalar_Count (Str_Vec.Element (Lexed_Argv, Positive (Origin.Arg)))
                    else
                      Origin.Before <= Origin.Through
                      and then Origin.Through
                               <= Aclida.CLI.Value_Slices.Scalar_Count
                                    (Str_Vec.Element (Lexed_Argv, Positive (Origin.Arg))))),
     Post => Lexed_Text'Result'First = 1
   is
   begin
      if Length (Text) = 0 then
         return "";
      end if;
      declare
         Element : constant Aclida.UTF_8.UTF_8_String := Str_Vec.Element (Lexed_Argv, Positive (Origin.Arg));
         Through : constant Natural :=
           (if Origin.To_End then Aclida.CLI.Value_Slices.Scalar_Count (Element) else Origin.Through);
      begin
         return Aclida.CLI.Value_Slices.Scalar_Slice (Element, Origin.Before, Through);
      end;
   end Lexed_Text;
   package VP renames Aclida.CLI.Value_Providers;
   package VPH renames Aclida.CLI.Value_Providers.Handle;
   package VPC renames Aclida.CLI.Value_Providers.Handle.Callbacks;
   package SPH renames Aclida.CLI.Shortcuts.Handle;
   package SPC renames Aclida.CLI.Shortcuts.Handle.Callbacks;
   package APH renames Aclida.CLI.Arguments.Handle;
   package Term renames Aclida.CLI.Terminal_Seam;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;
   package Parse_Messages renames Aclida.CLI.I18n.Parse_Messages;
   package Diag renames Aclida.CLI.Diagnostics;
   use type Diag.Sequence_Number;
   package Diag_Render renames Aclida.CLI.Diagnostics.Rendering;

   --  Exception messages raised by the typed argument factories are built
   --  with As_UTF_8 (UTF-8 bytes) and may embed the offending user value.
   --  Decode them with U+FFFD substitution (one per ill-formed subpart) rather
   --  than re-reading the bytes as Latin-1 (To_String_Type), which
   --  double-encodes non-ASCII text on the wide backends.
   function Message_Of (Occurrence : Ada.Exceptions.Exception_Occurrence) return String_Type is
   begin
      return
        String_Types.From_Wide_Wide_String
          (Anystrings_UTF_8_Replace.Decode_Replacing (Ada.Exceptions.Exception_Message (Occurrence)));
   end Message_Of;

   --  The translated diagnostic of a rejected value conversion (ADR-0041):
   --  the failure outcome of Add_Value_From_String carries the message that a
   --  source boundary appends.
   function Conversion_Message (Outcome : Aclida.CLI.Types.Validation_Result) return String_Type is
   begin
      return To_String_Type (Aclida.Errors.Get_Message (Aclida.CLI.Types.Validation_Results.Get_Error (Outcome)));
   end Conversion_Message;

   --  Identity of an unexpected exception for the loud internal-error
   --  diagnostic: the exception name, then its decoded message when present.
   function Exception_Identity_Text (Occurrence : Ada.Exceptions.Exception_Occurrence) return String_Type is
      Name : constant String := Ada.Exceptions.Exception_Name (Occurrence);
      Text : constant String_Type := Message_Of (Occurrence);
   begin
      if Length (Text) = 0 then
         return To_String_Type (Name);
      end if;
      return To_String_Type (Name) & String'(": ") & Text;
   end Exception_Identity_Text;

   --  T8c (ADR-0019): module-level Terminal sinks replace direct
   --  text-output calls. Open is called once at elaboration so the
   --  Termicap snapshot and NO_COLOR resolution happen once per
   --  process, not per write.
   Default_Stdout_Sink : aliased Term.Terminal := Term.Open (Term.Stdout);
   Default_Stderr_Sink : aliased Term.Terminal := Term.Open (Term.Stderr);

   --  FUNC-CMD-022: every write goes through the active sinks. They denote
   --  the defaults above, except during a Run with injected sinks, which
   --  points them at its actuals for the duration of the call.
   type Terminal_Ptr is access all Term.Terminal;
   Active_Stdout : Terminal_Ptr := Default_Stdout_Sink'Access;
   Active_Stderr : Terminal_Ptr := Default_Stderr_Sink'Access;

   ---------------------------------------------------------------------------
   --  Diagnostics of the current run (ADR-0030)
   ---------------------------------------------------------------------------

   --  Hook bookkeeping of one run (FUNC-HOOK-006, KI-025): On_Initialize
   --  ran without abort, On_Finalize already fired, the run ended in a topic
   --  dispatch (no On_Finalize, ADR-0022), the resolved command (recorded as
   --  soon as resolution succeeds), the last error and the diagnostic
   --  argv/path of the invocation are all kept together for the one active
   --  run.  A nested Run is rejected before it touches this state (ADR-0013).
   --  @relation(FUNC-HOOK-006) @relation(FUNC-DIAG-001)
   type Run_State is record
      Initialized     : Boolean;
      Finalized       : Boolean;
      Skip_Finalize   : Boolean;
      Finalize_Cmd_Id : Cmd.Command_Id_Extended;
      Last_Error      : String_Type;
      Argv            : Diag.String_List;
      Path            : Diag.String_List;
   end record;

   --  The state of the active Run.  Run_With_Argv installs a fresh record on
   --  entry; because a nested Run is rejected outright (A15, see
   --  Run_In_Progress) there is never a second record to reconcile, so this
   --  is the only run state the code has to keep.
   Current_Run : Run_State :=
     (Initialized     => False,
      Finalized       => False,
      Skip_Finalize   => False,
      Finalize_Cmd_Id => Cmd.No_Command,
      Last_Error      => Empty_String,
      Argv            => Diag.String_Lists.Empty_Vector,
      Path            => Diag.String_Lists.Empty_Vector);

   --  The process-wide "run in progress" flag (A15, llr_1_cmd.18): set at the
   --  very start of Run_With_Argv and cleared on every exit.  A nested Run
   --  (any overload, any root) is not supported: it would corrupt the outer
   --  run's parsed values and process-wide state (Current_Root, the reported
   --  diagnostics, the translation seam).  It is detected here and fails
   --  loudly without touching any of the outer run's state.
   Run_In_Progress : Boolean := False;

   --  Translator failure state of the current run (T3-11, ADR-0042, section 3.3).
   --  Decided_By is the recording number of the failure that decided the code of
   --  the run; 0 while no numbered failure has decided it.  Translator_Records
   --  holds the numbers of the callback-error records of the run: a record is
   --  written at the next drain of the reported list, or at the final reporting
   --  point of Run_With_Argv, and it decides the exit code by number.
   Decided_By : Diag.Sequence_Number := 0;

   package Sequence_Vectors is new
     Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Diag.Sequence_Number);

   Translator_Records : Sequence_Vectors.Vector;

   --  The observer of the translation seam (ADR-0042, record-and-contain): a
   --  translator raised, Call_Sites.Consult contained the failure and its default
   --  text stands.  Record it as a numbered callback-error with exit code 3 and
   --  the bounded identity text (llr_7_exit_codes.20).  It calls no translator.
   procedure Record_Translator_Failure (Name : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String) is
      Name_Text : constant String_Type := To_String_Type (Name);
      Text      : constant String_Type :=
        (if Message'Length = 0 then Name_Text else Name_Text & To_String_Type (": ") & To_String_Type (Message));
      D         : Diag.Diagnostic := Diag.Error ("callback-error", Aclida.CLI.String_Type_Text.Message_Text_Of (Text));
   begin
      Diag.Set_Exit_Code (D, Integer (Exit_Internal));
      Diag.Record_Reported (D);
      Translator_Records.Append (Diag.Sequence (Diag.Element (Diag.Reported, Diag.Length (Diag.Reported))));
   end Record_Translator_Failure;

   --  The lowest-numbered failure that ended the run decides its code
   --  (llr_7_exit_codes.20).  A number of 0 is no failure.
   procedure Decide (Number : Diag.Sequence_Number) is
   begin
      if Number > 0 and then (Decided_By = 0 or else Number < Decided_By) then
         Decided_By := Number;
      end if;
   end Decide;

   --  Add D to List with the number Number, taken with Recording.Take_Sequence
   --  before the text of the failure was built (T3-11 H.Q3): a translator that
   --  fails while the text is built is numbered after D, and the help and version
   --  drain, which orders the failures by their numbers, sees the same order as the
   --  exit decision.
   procedure Append_Reserved (List : in out Diag.Diagnostic_List; D : Diag.Diagnostic; Number : Diag.Sequence_Number) is
      Item : Diag.Diagnostic := D;
   begin
      Aclida.CLI.Recording.Set_Sequence (Item, Number);
      Diag.Append (List, Item);
   end Append_Reserved;

   --  The number of the first error of List, 0 when it holds none.
   function Lowest_Error_Number (List : Diag.Diagnostic_List) return Diag.Sequence_Number is
      Lowest : Diag.Sequence_Number := 0;
   begin
      for K in 1 .. Diag.Length (List) loop
         declare
            D : constant Diag.Diagnostic := Diag.Element (List, K);
         begin
            if Diag."=" (Diag.Severity (D), Diag.Error) and then (Lowest = 0 or else Diag.Sequence (D) < Lowest) then
               Lowest := Diag.Sequence (D);
            end if;
         end;
      end loop;
      return Lowest;
   end Lowest_Error_Number;

   --  The lowest number of a translator record that is still reported; 0 when none.
   function Lowest_Translator_Record return Diag.Sequence_Number is
      Reported : constant Diag.Diagnostic_List := Diag.Reported;
      Lowest   : Diag.Sequence_Number := 0;
   begin
      for K in 1 .. Diag.Length (Reported) loop
         declare
            Number : constant Diag.Sequence_Number := Diag.Sequence (Diag.Element (Reported, K));
         begin
            if Translator_Records.Contains (Number) and then (Lowest = 0 or else Number < Lowest) then
               Lowest := Number;
            end if;
         end;
      end loop;
      return Lowest;
   end Lowest_Translator_Record;

   --  Put the translation seam back to its state outside a run: the guard is
   --  cleared, the policy is Propagate, no observer is installed and no sensitive
   --  value is registered (ADR-0042, section 3.3).  Called on every exit of
   --  Run_With_Argv.
   procedure Leave_Translator_Run is
   begin
      Aclida.CLI.Translator_Failure.Set_Translator_Disabled (False);
      Aclida.CLI.Translator_Failure.Set_Policy (Aclida.CLI.I18n.Propagate);
      Aclida.CLI.Translator_Failure.Set_Observer (null);
      Aclida.CLI.Translator_Failure.Clear_Sensitive_Values;
   end Leave_Translator_Run;

   --  The translation seam of this run (ADR-0042, section 3.3): the guard is off,
   --  a raising translator is contained and recorded (Fallback), no record yet.
   --  Called by Run_Core right after Recording.Start_Run, so that the numbers
   --  restart before the seam can record anything: the shortcut providers run
   --  before that point, with the seam still in the state of Leave_Translator_Run
   --  (a translator that raises there propagates to the provider's own boundary,
   --  as before) and no record or guard of theirs survives the restart.
   procedure Enter_Translator_Run is
   begin
      Decided_By := 0;
      Translator_Records.Clear;
      Aclida.CLI.Translator_Failure.Set_Translator_Disabled (False);
      Aclida.CLI.Translator_Failure.Clear_Sensitive_Values;
      Aclida.CLI.Translator_Failure.Set_Policy (Aclida.CLI.I18n.Fallback);
      Aclida.CLI.Translator_Failure.Set_Observer (Record_Translator_Failure'Access);
   end Enter_Translator_Run;

   subtype Source_Loc is Aclida.CLI.Parsing.Source_Loc;
   subtype Translated_Text is Aclida.CLI.I18n.Translated_Text;

   --  The rendered text of a translated text, as the String_Type of the run state and the hooks.
   function Rendered (Item : Translated_Text) return String_Type
   is (To_String_Type (Aclida.CLI.I18n.Text (Item)));

   --  The width a diagnostic is fitted to (FUNC-DIAG-004): the terminal
   --  width, or the Termicap default for a Capture sink.
   use type Term.Sink_Kind;

   function Diagnostic_Width return Positive
   is (if Term.Kind_Of (Active_Stderr.all) = Term.Capture
       then Termicap.Dimensions.DEFAULT_COLUMNS
       else Aclida.Defaults.Resolved_Terminal_Width);

   --  A86/llr_15_diagnostics.14: mark the value tokens of every effectively
   --  sensitive argument of the current run for redaction in the excerpt.
   --  The body sits after Run_Locations / Current_Root (declared later).
   procedure Mark_Redacted_Values (D : in out Diag.Diagnostic);

   --  D with the argv and the command path of the current run.
   function Completed (D : Diag.Diagnostic) return Diag.Diagnostic is
      Result : Diag.Diagnostic := D;
   begin
      Diag.Set_Argv (Result, Current_Run.Argv);
      Diag.Set_Command_Path (Result, Current_Run.Path);
      --  A86/llr_15_diagnostics.14: every diagnostic that renders the argv
      --  excerpt redacts the value tokens of every effectively sensitive
      --  argument, whatever span it was built for — a relationship span on
      --  another argument must not expose a sensitive value elsewhere on the
      --  command line.
      Mark_Redacted_Values (Result);
      return Result;
   end Completed;

   function Callback_Error_Diagnostic (Message : String_Type) return Diag.Diagnostic is
   begin
      return Diag.Error ("callback-error", Aclida.CLI.String_Type_Text.Message_Text_Of (Message));
   end Callback_Error_Diagnostic;

   --  A user validator of Arg raised on its last Validate (ADR-0042 layer 8,
   --  llr_9_val.33): the run reports callback-error with Exit_Internal instead
   --  of the validation diagnostic.
   function Validator_Raised (Arg : Aclida.CLI.Arguments.Argument_Access) return Boolean
   is (not Aclida.CLI.Callback_Outcome.Is_Ok (Arg.Last_Validator_Outcome));

   --  Message of a user validator that raised (llr_9_val.33, ADR-0042 § 3): the
   --  exception name and its message. For a sensitive argument the message is
   --  replaced by the redaction marker (llr_17_env.23); the name is still shown.
   function Validator_Raised_Text
     (Exception_Name, Exception_Message : String_Type; Sensitive : Boolean) return String_Type
   is
      Shown : constant String_Type := (if Sensitive then To_String_Type ("<redacted>") else Exception_Message);
   begin
      if Length (Exception_Message) = 0 then
         return
           String_Types.To_String_Type
             (I18n_Calls.Tr_Template
                (Msgid   => "the validator raised the exception '{0}'",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Exception_Name))],
                 Default =>
                   Aclida.CLI.String_Type_Text.Message_Text_Of
                     (To_String_Type ("the validator raised the exception '")
                      & Exception_Name
                      & To_String_Type ("'"))));
      end if;
      return
        String_Types.To_String_Type
          (I18n_Calls.Tr_Template
             (Msgid   => "the validator raised the exception '{0}': {1}",
              Ctxt    => "error",
              Params  =>
                [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Exception_Name)),
                 2 => I18n_Calls.To_Param (I18n_Calls.Opaque (Aclida.CLI.String_Type_Text.Message_Text_Of (Shown)))],
              Default =>
                Aclida.CLI.String_Type_Text.Message_Text_Of
                  (To_String_Type ("the validator raised the exception '")
                   & Exception_Name
                   & To_String_Type ("': ")
                   & Shown)));
   end Validator_Raised_Text;

   function Validator_Error (Arg : Aclida.CLI.Arguments.Argument_Access) return Diag.Diagnostic is
      Outcome : constant Aclida.CLI.Callback_Outcome.Outcome := Arg.Last_Validator_Outcome;
      D       : Diag.Diagnostic :=
        Callback_Error_Diagnostic
          (Validator_Raised_Text
             (To_String_Type (Aclida.CLI.Callback_Outcome.Exception_Name_Of (Outcome)),
              To_String_Type (Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome)),
              Aclida.CLI.Arguments.Is_Sensitive (Arg)));
   begin
      Diag.Set_Exit_Code (D, Integer (Exit_Internal));
      return D;
   end Validator_Error;

   --  Message of a value provider that raised (llr_20_shell.54): the exception
   --  name and its message. The provider's name is not used: Name may be the
   --  operation that raised.
   function Value_Provider_Raised_Message (Exception_Name, Exception_Message : String_Type) return String_Type is
   begin
      return
        String_Types.To_String_Type
          (I18n_Calls.Tr_Template
             (Msgid   => "the value provider raised the exception '{0}': {1}",
              Ctxt    => "error",
              Params  =>
                [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Exception_Name)),
                 2 =>
                   I18n_Calls.To_Param
                     (I18n_Calls.Opaque (Aclida.CLI.String_Type_Text.Message_Text_Of (Exception_Message)))],
              Default =>
                Aclida.CLI.String_Type_Text.Message_Text_Of
                  (To_String_Type ("the value provider raised the exception '")
                   & Exception_Name
                   & To_String_Type ("': ")
                   & Exception_Message)));
   end Value_Provider_Raised_Message;

   --  Message of a shortcut provider that raised (llr_20_shell.55).
   function Shortcut_Provider_Raised_Message (Exception_Name, Exception_Message : String_Type) return String_Type is
   begin
      return
        String_Types.To_String_Type
          (I18n_Calls.Tr_Template
             (Msgid   => "the shortcut provider raised the exception '{0}': {1}",
              Ctxt    => "error",
              Params  =>
                [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Exception_Name)),
                 2 =>
                   I18n_Calls.To_Param
                     (I18n_Calls.Opaque (Aclida.CLI.String_Type_Text.Message_Text_Of (Exception_Message)))],
              Default =>
                Aclida.CLI.String_Type_Text.Message_Text_Of
                  (To_String_Type ("the shortcut provider raised the exception '")
                   & Exception_Name
                   & To_String_Type ("': ")
                   & Exception_Message)));
   end Shortcut_Provider_Raised_Message;

   --  Message of a provider that raised while the registry was serialized by
   --  the __dump-registry command (llr_20_shell.60). The serializer does not
   --  say which kind of provider raised.
   function Dump_Provider_Raised_Message (Exception_Name, Exception_Message : String_Type) return String_Type is
   begin
      return
        String_Types.To_String_Type
          (I18n_Calls.Tr_Template
             (Msgid   => "a provider raised the exception '{0}': {1}",
              Ctxt    => "error",
              Params  =>
                [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Exception_Name)),
                 2 =>
                   I18n_Calls.To_Param
                     (I18n_Calls.Opaque (Aclida.CLI.String_Type_Text.Message_Text_Of (Exception_Message)))],
              Default =>
                Aclida.CLI.String_Type_Text.Message_Text_Of
                  (To_String_Type ("a provider raised the exception '")
                   & Exception_Name
                   & To_String_Type ("': ")
                   & Exception_Message)));
   end Dump_Provider_Raised_Message;

   --  The expansion of Argv (1) through the registered shortcut providers: the
   --  public Bind_Shortcuts and the run's expansion. A provider that raises is
   --  caught at the Try boundary (B-CB-1): Outcome is Callback_Raised with the
   --  exception name and message, the argv is returned unexpanded, and no
   --  exception leaves the function (ADR-0042 layer 7, llr_20_shell.55 and
   --  llr_20_shell.58).
   function Bind_Shortcuts
     (Root_Cmd          : Root_Command_Access;
      Argv              : Str_Vec.Vector;
      Validation_Errors : in out Val.Aggregate_Result;
      Expanded          : out Boolean;
      Original_Token    : out String_Type;
      Provider_Name     : out String_Type;
      Outcome           : out CO.Outcome) return Str_Vec.Vector
   is
      package Shr renames Aclida.CLI.Shortcuts;

      Input_Length : constant Natural := Natural (Str_Vec.Length (Argv));

      function Clone_Argv return Str_Vec.Vector is
         Cap : constant Str_Vec.Capacity_Range := Str_Vec.Capacity_Range (Natural'Max (1, Input_Length));
         V   : Str_Vec.Vector := Str_Vec.Empty_Vector (Cap);
      begin
         for I in 1 .. Input_Length loop
            Str_Vec.Append (V, Str_Vec.Element (Argv, I));
         end loop;
         return V;
      end Clone_Argv;

      --  Name of a shortcut provider, through the Callbacks dispatch (B-CB-1).
      --  A raise is reported through Outcome; the caller returns at once.
      procedure Name_Of (Handle : Shortcut_Provider_Handle; Name : out String_Type) is
         Name_Text   : SPC.Callback_Text;
         Name_Raised : Boolean := False;
         Exc_Name    : SPC.Callback_Text;
         Exc_Message : SPC.Callback_Text;
      begin
         SPC.Try_Name (Handle.Ptr, Name_Text, Name_Raised, Exc_Name, Exc_Message);
         Name := To_String_Type (SPC.Value (Name_Text));
         if Name_Raised then
            Outcome := CO.Raised_Outcome (SPC.Value (Exc_Name), SPC.Value (Exc_Message));
         end if;
      end Name_Of;
   begin
      Expanded := False;
      Original_Token := Empty_String;
      Provider_Name := Empty_String;
      Outcome := CO.Success;

      if not Root_Cmd.Shortcuts_Enabled or else Input_Length = 0 then
         return Clone_Argv;
      end if;

      declare
         First_Token : constant String_Type := To_String_Type (Aclida.Containers.String_Vectors.Element (Argv, 1));
      begin
         if First_Token = To_String_Type ("--") then
            return Clone_Argv;
         end if;

         declare
            Provider_Count : constant Natural :=
              Natural (Shortcut_Provider_Vectors.Length (Root_Cmd.Shortcut_Providers));
            Winner_Tokens  : Shr.Token_Vector := Shr.Empty_Tokens;
            Winner_Name    : String_Type := Empty_String;
            Found_Provider : Boolean := False;
         begin
            for I in 1 .. Provider_Count loop
               exit when Found_Provider;
               declare
                  Handle        : constant Shortcut_Provider_Handle :=
                    Shortcut_Provider_Vectors.Element (Root_Cmd.Shortcut_Providers, I);
                  Lookup        : Shr.Lookup_Result;
                  Failing_Name  : String_Type := Empty_String;
                  Lookup_Raised : Boolean := False;
                  Exc_Name      : SPC.Callback_Text;
                  Exc_Message   : SPC.Callback_Text;
               begin
                  SPC.Try_Lookup
                    (Handle.Ptr,
                     Aclida.CLI.String_Type_Text.Message_Text_Of (First_Token),
                     Lookup,
                     Lookup_Raised,
                     Exc_Name,
                     Exc_Message);
                  if Lookup_Raised then
                     Outcome := CO.Raised_Outcome (SPC.Value (Exc_Name), SPC.Value (Exc_Message));
                     return Clone_Argv;
                  end if;

                  case Shr.Status (Lookup) is
                     when Shr.Found  =>
                        Winner_Tokens := Shr.Tokens (Lookup);
                        Name_Of (Handle, Winner_Name);
                        if not CO.Is_Ok (Outcome) then
                           return Clone_Argv;
                        end if;
                        Found_Provider := True;

                     when Shr.Failed =>
                        --  Aggregate failure and continue with the next
                        --  provider.  Matches Bind_Config_Providers.
                        --  @relation(FUNC-SHELL-011-G)
                        Name_Of (Handle, Failing_Name);
                        if not CO.Is_Ok (Outcome) then
                           return Clone_Argv;
                        end if;
                        --  Collection rule shared by Validate_All and
                        --  Root_Command.Bind_Shortcuts (A-U5b-45): add the error while a
                        --  place is left, otherwise mark the cut and go on with the next
                        --  source.
                        if Val.Error_Count (Validation_Errors) < Validation_Errors.Max_Errors then
                           Val.Add_Error
                             (Validation_Errors,
                              Aclida.CLI.String_Type_Text.Message_Text_Of
                                (To_String_Type ("shortcut expansion of '")
                                 & First_Token
                                 & To_String_Type ("' failed at provider ")
                                 & Failing_Name
                                 & To_String_Type (": ")
                                 & To_String_Type (Aclida.Errors.Get_Message (Shr.Error (Lookup)))));
                        else
                           Val.Mark_Truncated (Validation_Errors);
                        end if;

                     when Shr.Absent =>
                        null;
                  end case;
               end;
            end loop;

            if not Found_Provider then
               return Clone_Argv;
            end if;

            declare
               Expansion_Length : constant Natural := Shr.Length (Winner_Tokens);
               Trailing_Length  : constant Natural := Input_Length - 1;
               Total_Capacity   : constant Positive := Positive'Max (1, Expansion_Length + Trailing_Length);
               Rewritten        : Str_Vec.Vector := Str_Vec.Empty_Vector (Str_Vec.Capacity_Range (Total_Capacity));
            begin
               for K in 1 .. Expansion_Length loop
                  Str_Vec.Append (Rewritten, Shr.Element (Winner_Tokens, K));
               end loop;
               for K in 2 .. Input_Length loop
                  Str_Vec.Append (Rewritten, Str_Vec.Element (Argv, K));
               end loop;
               Expanded := True;
               Original_Token := First_Token;
               Provider_Name := Winner_Name;
               return Rewritten;
            end;
         end;
      end;
   end Bind_Shortcuts;

   --  The native octets of the rewritten argv of a shortcut expansion (ADR-0045 section 4): an argument
   --  that the expansion passes through from the source argv keeps its octets (argument K of Raw_Argv,
   --  K >= 2); a literal token of the expansion has the octets of its text. Empty when the run has no
   --  native vector.
   function Expanded_Native
     (Rewritten : Str_Vec.Vector; Raw_Argv : Str_Vec.Vector; Native_Argv : Native_Vectors.Vector)
      return Native_Vectors.Vector
   is
      Input_Length  : constant Natural := Natural (Str_Vec.Length (Raw_Argv));
      Literal_Count : constant Natural := Natural (Str_Vec.Length (Rewritten)) - (Input_Length - 1);
      Result        : Native_Vectors.Vector := Native_Vectors.Empty_Vector;
   begin
      if Native_Vectors.Length (Native_Argv) = 0 then
         return Result;
      end if;
      for K in 1 .. Literal_Count loop
         Native_Vectors.Append (Result, Str_Vec.Element (Rewritten, K));
      end loop;
      for K in 2 .. Input_Length loop
         Native_Vectors.Append (Result, Native_Vectors.Element (Native_Argv, K));
      end loop;
      return Result;
   end Expanded_Native;

   --  Render one diagnostic on the active stderr sink.  @relation(FUNC-DIAG-002)
   procedure Emit_Diagnostic (D : Diag.Diagnostic) is
   begin
      if Diag."=" (Diag.Severity (D), Diag.Error) then
         Current_Run.Last_Error := Rendered (Diag.Message (D));
      end if;
      Term.Emit (Active_Stderr.all, Diag_Render.Render (Completed (D), Diagnostic_Width));
   end Emit_Diagnostic;

   --  A hook raised an exception, caught at the dispatch boundary (ADR-0042,
   --  § 3, human decision 2026-11-05): report it as the callback-error
   --  internal error on stderr, and mark the run. The original error of the
   --  run, if any, keeps its diagnostic and its exit code (see Run_With_Argv).
   --  Raised is the run's own flag (Run_With_Argv), passed down: no package
   --  state is written on the hook path (ADR-0042, P-CB).
   procedure Report_Raised_Hook (Error_Msg : String_Type; Raised : access Boolean) is
   begin
      Emit_Diagnostic (Callback_Error_Diagnostic (Error_Msg));
      Raised.all := True;
   end Report_Raised_Hook;

   --  The same, for the text a hook point returned.
   procedure Report_Raised_Hook (Error_Msg : Hks.Callback_Text; Raised : access Boolean) is
   begin
      Emit_Diagnostic (Diag.Error ("callback-error", Hks.Value (Error_Msg)));
      Raised.all := True;
   end Report_Raised_Hook;

   --  Render every diagnostic of List, sorted by position, on the active
   --  stderr sink.  @relation(FUNC-DIAG-006)
   procedure Emit_Diagnostics (List : Diag.Diagnostic_List) is
      Sorted : Diag.Diagnostic_List := List;
   begin
      for K in 1 .. Diag.Length (Sorted) loop
         Diag.Replace_Element (Sorted, K, Completed (Diag.Element (Sorted, K)));
         if Diag."=" (Diag.Severity (Diag.Element (Sorted, K)), Diag.Error) then
            Current_Run.Last_Error := Rendered (Diag.Message (Diag.Element (Sorted, K)));
         end if;
      end loop;
      Diag.Sort_By_Position (Sorted);
      Term.Emit (Active_Stderr.all, Diag_Render.Render_All (Sorted, Diagnostic_Width));
   end Emit_Diagnostics;

   --  The loud, state-free failure of a nested Run (A15 / A17,
   --  llr_1_cmd.18): a FIXED, untranslated line goes straight to the
   --  already-active stderr sink of the outer run, without recording it in
   --  Current_Run.Last_Error, without consulting the translation seam
   --  (Diag_Render.Render calls Calls.Tr, which a host callback could make
   --  raise) and without otherwise touching the outer run's bookkeeping.
   --  The text is byte-identical to the previous Render output; the
   --  diagnostic code is still internal-error at the source level.
   procedure Emit_Nested_Run_Rejection is
   begin
      Term.Emit (Active_Stderr.all, Term.Append_Newline (Term.Plain ("error: nested Run is not supported")));
   end Emit_Nested_Run_Rejection;

   --  The one nested-Run gate every public Run overload calls before it
   --  reads or changes any state (A17): True means a Run is already in
   --  progress, the rejection has been emitted on the outer run's stderr
   --  sink, and the caller must return Exit_Internal.  Factored so no
   --  overload can diverge from the shared Run_With_Argv contract.
   function Nested_Run_Rejected return Boolean is
   begin
      if not Run_In_Progress then
         return False;
      end if;
      Emit_Nested_Run_Rejection;
      return True;
   end Nested_Run_Rejected;

   --  A span over the token at Loc.
   function Span_Of
     (Loc : Source_Loc; Kind : Diag.Span_Kind := Diag.Primary; Label : Translated_Text := Aclida.CLI.I18n.No_Text)
      return Diag.Span
   is ((Kind => Kind, Token => Loc.Arg, First => Loc.First, Last => Loc.Last, Insertion => False, Label => Label));

   --  Value_Loc narrowed to one delimited field (code-point Span inside the
   --  value word; FUNC-PARSE-015 AC8).  A whole-element location (First = 0)
   --  counts from code point 1; an empty field, or an unknown location,
   --  keeps the whole Value_Loc.
   --  @relation(FUNC-PARSE-015)
   function Field_Loc (Value_Loc : Source_Loc; Span : Ari.Field_Span) return Source_Loc is
      Base : constant Positive := (if Value_Loc.First = 0 then 1 else Value_Loc.First);
   begin
      if Value_Loc.Arg = 0 or else Span.First > Span.Last then
         return Value_Loc;
      end if;
      return (Arg => Value_Loc.Arg, First => Base + Span.First - 1, Last => Base + Span.Last - 1);
   end Field_Loc;

   --  The origin of Value_Loc narrowed to one delimited field: the scalars of the field in the decoded
   --  text of its element, empty fields included (Span.Last = Span.First - 1).
   function Field_Origin (Value_Loc : Source_Loc; Span : Ari.Field_Span) return Value_Origin is
      Base : constant Positive := (if Value_Loc.First = 0 then 1 else Value_Loc.First);
   begin
      return
        (Arg => Value_Loc.Arg, Before => Base - 1 + Span.First - 1, Through => Base - 1 + Span.Last, To_End => False);
   end Field_Origin;

   --  "'--x'" from "--x".
   function Quoted (S : String_Type) return String_Type
   is (To_String_Type ("'") & S & To_String_Type ("'"));

   --  The exit code of a usage error of the command Id: 64 (EX_USAGE) when
   --  the command's installed style is Style_Sysexits, Exit_Usage_Error
   --  otherwise, so that the declared table is true (FUNC-DIAG-011, KI-033,
   --  llr_15_diagnostics.11).  The style of the command whose help/declared
   --  table applies is authoritative (llr_7_exit_codes.16):
   --    * before the command path is resolved (On_Initialize, On_Pre_Parse,
   --      an error raised before the path is known) Id is the root's;
   --    * once resolved (a parse error, a validation error, a handler hook
   --      point) Id is the leaf of the resolved command path.
   --  Codes are per command with no inheritance, so a subcommand left at
   --  Style_None returns the plain Exit_Usage_Error even under a sysexits
   --  root.  An application can no longer redeclare 64 and shadow this
   --  guarantee (llr_7_exit_codes.16).
   --  @relation(FUNC-DIAG-011)
   function Usage_Code (Root : Root_Command_Access; Id : Cmd.Command_Id) return Exit_Code is
      EX_USAGE : constant := 64;
   begin
      if Get_Exit_Code_Style (Root, Id) = Cmd.Style_Sysexits then
         return EX_USAGE;
      end if;
      return Exit_Usage_Error;
   end Usage_Code;

   --  The exit code of the error diagnostic D: its explicit code if it has one (a
   --  validator or provider that raised: Exit_Internal), else the usage code.
   function Error_Exit_Code (Root : Root_Command_Access; Id : Cmd.Command_Id; D : Diag.Diagnostic) return Exit_Code
   is (if Diag.Has_Explicit_Exit_Code (D) then Exit_Code (Diag.Exit_Code (D)) else Usage_Code (Root, Id));

   --  The exit code of a failed parse or binding (first failure wins): the FIRST
   --  error diagnostic decides, by Error_Exit_Code. Warnings do not count. A later
   --  error never overrides the first one's code.
   function Failure_Exit_Code
     (Root : Root_Command_Access; Id : Cmd.Command_Id; Diags : Diag.Diagnostic_List) return Exit_Code
   with Pre => Diag.Has_Errors (Diags)
   is
      First : Natural := 0;
   begin
      Decide (Lowest_Error_Number (Diags));
      for K in 1 .. Diag.Length (Diags) loop
         if Diag."=" (Diag.Severity (Diag.Element (Diags, K)), Diag.Error) then
            First := K;
            exit;
         end if;
      end loop;
      return Error_Exit_Code (Root, Id, Diag.Element (Diags, First));
   end Failure_Exit_Code;

   --  A parse error found after the run's earlier diagnostics (the binding ones
   --  are not emitted yet). The first failure decides the exit code: when the
   --  first earlier error is a callback error (an explicit code: a validator or
   --  provider that raised), it is emitted and its code is returned, so the
   --  late error does not override it. Otherwise the earlier diagnostics stay
   --  unemitted, as before, and the usage code is returned. The late error
   --  itself was emitted by the caller.
   function Late_Failure_Exit_Code
     (Root : Root_Command_Access; Id : Cmd.Command_Id; Earlier : Diag.Diagnostic_List) return Exit_Code is
   begin
      for K in 1 .. Diag.Length (Earlier) loop
         if Diag."=" (Diag.Severity (Diag.Element (Earlier, K)), Diag.Error) then
            if Diag.Has_Explicit_Exit_Code (Diag.Element (Earlier, K)) then
               Emit_Diagnostics (Earlier);
               return Failure_Exit_Code (Root, Id, Earlier);
            end if;
            exit;
         end if;
      end loop;
      return Usage_Code (Root, Id);
   end Late_Failure_Exit_Code;

   --  The recorded failure's text, then the later text after "; " (llr_1_cmd.22):
   --  the joining rule of the run's failure message, reused through a scratch
   --  execution context, so that no joining text or msgid is added here.
   function Joined_Failure (Recorded : String_Type; Later : String_Type) return String_Type is
      Scratch : Ctx.Execution_Context := Ctx.Create_Context;
   begin
      Ctx.Set_Error (Scratch, Aclida.CLI.String_Type_Text.Message_Text_Of (Recorded));
      Ctx.Set_Error (Scratch, Aclida.CLI.String_Type_Text.Message_Text_Of (Later));
      return To_String_Type (Ctx.Get_Error_Message (Scratch));
   end Joined_Failure;

   --  The exit code of a hook rejection of the command Id: 78 (EX_CONFIG)
   --  when the command's installed style is Style_Sysexits, otherwise
   --  Exit_Hook_Rejected, so that the declared table is true
   --  (llr_3_hooks.14, llr_7_exit_codes.16).  The same root-before-resolution /
   --  resolved-command-after rule as Usage_Code applies; no inheritance, so a
   --  Style_None subcommand keeps the plain 4 under a sysexits root.
   function Hook_Rejection_Code (Root : Root_Command_Access; Id : Cmd.Command_Id) return Exit_Code is
      EX_CONFIG : constant := 78;
   begin
      if Get_Exit_Code_Style (Root, Id) = Cmd.Style_Sysexits then
         return EX_CONFIG;
      end if;
      return Exit_Hook_Rejected;
   end Hook_Rejection_Code;

   --  Surface the message of a hook rejection on stderr.  The hook-outcome
   --  channel now guarantees a non-empty message for every terminating
   --  rejection (Error, or Short_Circuit at a Lifecycle point): the hook's
   --  own message when it set one, else the generic point message
   --  (llr_3_hooks.4/.14).  An empty translation of the generic message falls
   --  back to its default text (llr_16_i18n.3), so the message is never empty.
   procedure Emit_Hook_Rejection (Error_Msg : String_Type) is
   begin
      Emit_Diagnostic (Diag.Error ("hook-error", Aclida.CLI.String_Type_Text.Message_Text_Of (Error_Msg)));
   end Emit_Hook_Rejection;

   --  The same, for the text a hook point returned.
   procedure Emit_Hook_Rejection (Error_Msg : Hks.Callback_Text) is
   begin
      Emit_Diagnostic (Diag.Error ("hook-error", Hks.Value (Error_Msg)));
   end Emit_Hook_Rejection;

   --  The current run's argument vector, space-joined (program name first),
   --  as exposed to error hooks under metadata key "argument-vector"
   --  (ADR-0030: a diagnostic is data for a second consumer).
   function Argument_Vector_Text return Aclida.UTF_8.UTF_8_String is
      --  A Stored_String accumulates the text: a UTF_8_String object is constrained by its initial value.
      Result : Aclida.UTF_8_Storage.Stored_String := Aclida.UTF_8_Storage.To_Stored ("");
   begin
      for I in 1 .. Natural (Current_Run.Argv.Length) loop
         if I > 1 then
            Aclida.UTF_8_Storage.Append (Result, " ");
         end if;
         Aclida.UTF_8_Storage.Append (Result, Current_Run.Argv.Element (I));
      end loop;
      return Aclida.UTF_8_Storage.Value (Result);
   end Argument_Vector_Text;

   --  Report a hook Error that an Event or Finalizer point does NOT turn
   --  into a rejection (On_Parse_Error, On_Validation_Failure,
   --  On_Command_Not_Found, On_Finalize): a warning naming the point and the
   --  hook's message, while every hook keeps running and the exit code is
   --  unchanged (llr_3_hooks.12, Q11-c).
   procedure Emit_Hook_Point_Warning (Point : Hks.Hook_Point_Name; Error_Msg : Hks.Callback_Text) is
      Point_Name : constant String := Hks.Hook_Point_Name_Text (Point);
   begin
      Emit_Diagnostic
        (Diag.Warning
           ("hook-error",
            I18n_Calls.Tr_Template
              (Msgid   => "a hook at {0} reported an error: {1}",
               Ctxt    => "warning",
               Params  =>
                 [1 => I18n_Calls.To_Param (Point_Name),
                  2 => I18n_Calls.To_Param (I18n_Calls.Opaque (Hks.Value (Error_Msg)))],
               Default => "a hook at " & Point_Name & " reported an error: " & Hks.Value (Error_Msg))));
   end Emit_Hook_Point_Warning;

   function Find_Category_Priority_Index
     (Priorities : Category_Priority_Vectors.Vector; Category : String_Type) return Natural
   is
      Count : constant Natural := Natural (Category_Priority_Vectors.Length (Priorities));
   begin
      for I in 1 .. Count loop
         declare
            Priority_Entry : constant Category_Priority_Entry :=
              Category_Priority_Vectors.Element (Priorities, Category_Priority_Vectors.Extended_Index (I));
         begin
            if String_Types."=" (Priority_Entry.Category, Category) then
               return I;
            end if;
         end;
      end loop;
      return 0;
   end Find_Category_Priority_Index;

   procedure Set_Category_Priority
     (Priorities : in out Category_Priority_Vectors.Vector; Category : String_Type; Priority : Integer)
   is
      Index : constant Natural := Find_Category_Priority_Index (Priorities, Category);
   begin
      if Index = 0 then
         Category_Priority_Vectors.Append (Priorities, (Category => Category, Priority => Priority));
      else
         declare
            Updated : Category_Priority_Entry :=
              Category_Priority_Vectors.Element (Priorities, Category_Priority_Vectors.Extended_Index (Index));
         begin
            Updated.Priority := Priority;
            Category_Priority_Vectors.Replace_Element
              (Priorities, Category_Priority_Vectors.Extended_Index (Index), Updated);
         end;
      end if;
   end Set_Category_Priority;

   function Get_Category_Priority (Priorities : Category_Priority_Vectors.Vector; Category : String_Type) return Integer
   is
      Index : constant Natural := Find_Category_Priority_Index (Priorities, Category);
   begin
      if Index = 0 then
         return 0;
      end if;
      return Category_Priority_Vectors.Element (Priorities, Category_Priority_Vectors.Extended_Index (Index)).Priority;
   end Get_Category_Priority;

   ---------------------------------------------------------------------------
   --  Internal Helper Functions
   ---------------------------------------------------------------------------

   --  Collect subcommand names from a command for typo suggestion matching
   function Collect_Subcommand_Names
     (Registry : Cmd.Command_Registry; Command_Id : Cmd.Command_Id) return Aclida.Containers.String_Vectors.Vector
   is
      The_Command : constant Cmd.Command := Cmd.Get_Command (Registry, Command_Id);
      Count       : constant Natural := Cmd.Subcommand_Count (The_Command);

      --  Count visible (non-hidden) subcommands first
      Visible_Count : Natural := 0;
   begin
      if Count = 0 then
         return Aclida.Containers.String_Vectors.Empty_Vector (0);
      end if;

      for I in 1 .. Count loop
         declare
            Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Command, I);
            Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
         begin
            if not Cmd.Is_Hidden (Sub_Cmd) then
               Visible_Count := Visible_Count + 1;
            end if;
         end;
      end loop;

      if Visible_Count = 0 then
         return Aclida.Containers.String_Vectors.Empty_Vector (0);
      end if;

      declare
         Result : Aclida.Containers.String_Vectors.Vector :=
           Aclida.Containers.String_Vectors.Empty_Vector
             (Aclida.Containers.String_Vectors.Capacity_Range (Visible_Count));
      begin
         for I in 1 .. Count loop
            declare
               Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Command, I);
               Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
            begin
               if not Cmd.Is_Hidden (Sub_Cmd) then
                  Aclida.Containers.String_Vectors.Append (Result, Cmd.Get_Name (Sub_Cmd));
               end if;
            end;
         end loop;
         return Result;
      end;
   end Collect_Subcommand_Names;

   --  Long option names visible at level Level of Path (declared on that
   --  level, or inheritable on an ancestor), with their dashes, each once,
   --  plus the built-in --help (and --version at the root): the candidates of an unknown
   --  option (FUNC-DIAG-008, KI-029).
   function Visible_Option_Names
     (Root : Root_Command_Access; Path : Cmd.Command_Path; Level : Natural)
      return Aclida.Containers.String_Vectors.Vector
   is
      Result : Aclida.Containers.String_Vectors.Vector :=
        Aclida.Containers.String_Vectors.Empty_Vector
          (Aclida.Containers.String_Vectors.Capacity_Range (Root.Custom_Args.Count + 2));

      procedure Add (Name : Aclida.UTF_8.UTF_8_String) is
      begin
         if Name'Length > 2
           and then not (for some K in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Result)) =>
                           Aclida.Containers.String_Vectors.Element (Result, K) = Name)
         then
            Aclida.Containers.String_Vectors.Append (Result, Name);
         end if;
      end Add;
   begin
      for I in 1 .. Root.Custom_Args.Count loop
         declare
            Reg_Arg : constant Args.Argument_Access := Root.Custom_Args.Args (I).Arg;
         begin
            if not Args.Is_Argument (Reg_Arg) and then not Args.Is_Hidden (Reg_Arg) then
               for Depth in 0 .. Natural'Min (Level, Cmd.Path_Length (Path) - 1) loop
                  if Root.Custom_Args.Args (I).Command_Id = Cmd.Command_Id_Extended (Cmd.Path_Element (Path, Depth + 1))
                    and then (Depth = Level or else Args.Is_Inheritable (Reg_Arg))
                  then
                     Add ("--" & Args.Get_Name (Reg_Arg));
                  end if;
               end loop;
            end if;
         end;
      end loop;
      Add ("--help");
      --  KI-048 D-h: the built-in --version is a candidate at the root only,
      --  where it is answered; below the root it is an unknown option.
      if Level = 0 then
         Add ("--version");
      end if;
      return Result;
   end Visible_Option_Names;

   --  What a did-you-mean suggestion names (one msgid set per kind).
   type Suggestion_Kind is (Option_Suggestion, Command_Suggestion, Value_Suggestion);

   --  The suggestions as one help line of D (FUNC-DIAG-008): "a similar
   --  option exists: '--json'", or "similar options exist: '--all',
   --  '--allow'".
   --  @relation(FUNC-DIAG-008)
   procedure Add_Suggestions (D : in out Diag.Diagnostic; Suggestions : Sug.Suggestion_Array; Kind : Suggestion_Kind) is
      Count  : constant Natural := Suggestions'Length;
      First  : constant String_Type :=
        (if Count > 0 then To_String_Type (Sug.Name_Of (Suggestions (Suggestions'First))) else Empty_String);
      Joined : String_Type := Empty_String;
   begin
      if Count = 0 then
         return;
      end if;
      for I in Suggestions'Range loop
         Diag.Add_Highlight (D, Sug.Name_Of (Suggestions (I)), Diag.Highlight_Valid);
         if Length (Joined) > 0 then
            Joined := Joined & To_String_Type (", ");
         end if;
         Joined := Joined & Quoted (To_String_Type (Sug.Name_Of (Suggestions (I))));
      end loop;

      if Count = 1 then
         case Kind is
            when Option_Suggestion  =>
               Diag.Add_Help
                 (D,
                  I18n_Calls.Tr_Text
                    (Msgid   => "a similar option exists: '{0}'",
                     Ctxt    => "help",
                     Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (First))],
                     Default =>
                       Aclida.CLI.String_Type_Text.Message_Text_Of
                         (To_String_Type ("a similar option exists: ") & Quoted (First))));

            when Command_Suggestion =>
               Diag.Add_Help
                 (D,
                  I18n_Calls.Tr_Text
                    (Msgid   => "a similar command exists: '{0}'",
                     Ctxt    => "help",
                     Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (First))],
                     Default =>
                       Aclida.CLI.String_Type_Text.Message_Text_Of
                         (To_String_Type ("a similar command exists: ") & Quoted (First))));

            when Value_Suggestion   =>
               Diag.Add_Help
                 (D,
                  I18n_Calls.Tr_Text
                    (Msgid   => "a similar value exists: '{0}'",
                     Ctxt    => "help",
                     Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (First))],
                     Default =>
                       Aclida.CLI.String_Type_Text.Message_Text_Of
                         (To_String_Type ("a similar value exists: ") & Quoted (First))));
         end case;
      else
         case Kind is
            when Option_Suggestion  =>
               Diag.Add_Help
                 (D,
                  I18n_Calls.Tr_Text
                    (Msgid   => "similar options exist: {0}",
                     Ctxt    => "help",
                     Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Joined))],
                     Default =>
                       Aclida.CLI.String_Type_Text.Message_Text_Of
                         (To_String_Type ("similar options exist: ") & Joined)));

            when Command_Suggestion =>
               Diag.Add_Help
                 (D,
                  I18n_Calls.Tr_Text
                    (Msgid   => "similar commands exist: {0}",
                     Ctxt    => "help",
                     Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Joined))],
                     Default =>
                       Aclida.CLI.String_Type_Text.Message_Text_Of
                         (To_String_Type ("similar commands exist: ") & Joined)));

            when Value_Suggestion   =>
               Diag.Add_Help
                 (D,
                  I18n_Calls.Tr_Text
                    (Msgid   => "similar values exist: {0}",
                     Ctxt    => "help",
                     Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Joined))],
                     Default =>
                       Aclida.CLI.String_Type_Text.Message_Text_Of
                         (To_String_Type ("similar values exist: ") & Joined)));
         end case;
      end if;
   end Add_Suggestions;

   --  The accepted values of Arg, aliases included, green where the message
   --  or a line quotes them (FUNC-DIAG-002).
   procedure Add_Accepted_Highlights (D : in out Diag.Diagnostic; Arg : Args.Argument_Access) is
      Values : constant Aclida.Containers.String_Vectors.Vector := Args.Get_Accepted_Values (Arg.all);
   begin
      for K in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Values)) loop
         Diag.Add_Highlight (D, Aclida.Containers.String_Vectors.Element (Values, K), Diag.Highlight_Valid);
      end loop;
   end Add_Accepted_Highlights;

   --  A did-you-mean help line for a rejected value of an argument with a
   --  closed set of values (allowed values, enumeration literals).
   --  @relation(FUNC-DIAG-008)
   procedure Add_Value_Suggestion
     (D : in out Diag.Diagnostic; Arg : Args.Argument_Access; Value : String_Type; Policy : Sug.Suggestion_Policy)
   is
      Values : constant Aclida.Containers.String_Vectors.Vector := Args.Get_Accepted_Values (Arg.all);
      Count  : constant Natural := Natural (Aclida.Containers.String_Vectors.Length (Values));
   begin
      if Count > 0 then
         declare
         begin
            Add_Accepted_Highlights (D, Arg);
            Add_Suggestions
              (D,
               Sug.Suggest_Command (Aclida.CLI.String_Type_Text.To_UTF_8_Text (Value), Values, Policy),
               Value_Suggestion);
         end;
      end if;
   end Add_Value_Suggestion;

   function Parsed_Value_Count (Arg : Args.Argument_Access) return Natural is
   begin
      return Natural (Aclida.Containers.String_Vectors.Length (Args.Get_Values (Arg)));
   end Parsed_Value_Count;

   function Minimum_Remaining_Positionals
     (Root_Cmd : Root_Command_Access; Command_Id : Cmd.Command_Id; Start_After : Natural) return Natural
   is
      Result : Natural := 0;
   begin
      if Start_After > Root_Cmd.Custom_Args.Count then
         return 0;
      end if;

      for I in Start_After .. Root_Cmd.Custom_Args.Count loop
         declare
            Reg_Arg : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (I).Arg;
         begin
            if Root_Cmd.Custom_Args.Args (I).Command_Id = Cmd.Command_Id_Extended (Command_Id)
              and then Args.Is_Argument (Reg_Arg)
            then
               Result := Result + Ari.Minimum_Required (Args.Get_Arity (Reg_Arg));
            end if;
         end;
      end loop;

      return Result;
   end Minimum_Remaining_Positionals;

   --  True when at least one registered positional argument belongs to
   --  Command_Id (used by the hybrid-mode "Unknown command" fallback).
   --  @relation(FUNC-PARSE-023)
   function Has_Positional_Arguments (Root_Cmd : Root_Command_Access; Command_Id : Cmd.Command_Id) return Boolean is
   begin
      for I in 1 .. Root_Cmd.Custom_Args.Count loop
         if Root_Cmd.Custom_Args.Args (I).Command_Id = Cmd.Command_Id_Extended (Command_Id)
           and then Args.Is_Argument (Root_Cmd.Custom_Args.Args (I).Arg)
         then
            return True;
         end if;
      end loop;

      return False;
   end Has_Positional_Arguments;

   --  Built-in flag long names, shared by the flag factories and by
   --  Builtin_Help_Long_Name / Builtin_Version_Long_Name (plan P5).
   Builtin_Help_Long    : constant String := "help";
   Builtin_Version_Long : constant String := "version";

   function Create_Help_Flag return Args.Flag_Access is
   begin
      return
        Args.New_Flag
          (Long_Name          => Builtin_Help_Long,
           Short_Name         => 'h',
           Description        => "Display this help message and exit",
           Default_Value      => False,
           No_Negation        => True,
           Hide_Default_Value => True);
   end Create_Help_Flag;

   function Create_Version_Flag return Args.Flag_Access is
   begin
      return
        Args.New_Flag
          (Long_Name          => Builtin_Version_Long,
           Short_Name         => 'V',
           Description        => "Display version information and exit",
           Default_Value      => False,
           No_Negation        => True,
           Hide_Default_Value => True,
           Inheritable        => False);
   end Create_Version_Flag;

   function Create_Version_Flag_Long_Only return Args.Flag_Access is
   begin
      --  Version flag without short form when -V is already taken by user
      return
        Args.New_Flag
          (Long_Name          => Builtin_Version_Long,
           Description        => "Display version information and exit",
           Default_Value      => False,
           No_Negation        => True,
           Hide_Default_Value => True,
           Inheritable        => False);
   end Create_Version_Flag_Long_Only;

   ---------------------------------------------------------------------------
   --  Module-Level State for Built-in Handlers
   ---------------------------------------------------------------------------

   --  Current root command being executed (set during Run, used by handlers)
   Current_Root : Root_Command_Access := null;

   --  A91: the parse tree of the current run (the parser's own record of
   --  every classified token), and the argv token that aborted parsing
   --  (0 = success).  Used to redact sensitive values from any diagnostic,
   --  pre-bind included.
   Current_Parse_Tree        : AST.Parse_Tree := AST.Empty_Tree;
   Current_Parse_Error_Token : Natural := 0;
   --  A92: the resolved command path (for positional scope) and the number
   --  of leading positional words that are command words, not scope values.
   Current_Path_Ids          : Cmd.Command_Path (Cmd.Max_Path_Depth);
   Current_Command_Words     : Natural := 0;

   --  Built-in surface of the running root, read by the built-in handlers
   --  (only called while a root runs: Current_Root is set by Run_Core).
   function Running_Builtins return Builtin_Surface
   is (Current_Root.Builtins)
   with Pre => Current_Root /= null;

   --  Slots of Root's Custom_Args taken by the framework's own declarations
   --  (llr_8_parse.43, KI-048 P7e-15a): Count = User_Count + Built_In_Slots.
   function Built_In_Slots (Root : Root_Command_Access) return Natural
   is (Root.Custom_Args.Count - Root.Custom_Args.User_Count)
   with Pre => Root.Custom_Args.Count >= Root.Custom_Args.User_Count;

   --  Claims the three completion slots, once per root (llr_8_parse.43).
   --  Declared here, before Run, which calls it; the body is below.
   procedure Add_Builtin_Completion_Subcommand (Root : Root_Command_Access)
   with
     Pre  => not Root.Builtins.Completion_Installed and then Built_In_Slots (Root) + 3 <= BUILTIN_DECLARATIONS,
     Post => Root.Builtins.Completion_Installed;

   --  The built-in handlers run only inside Run, after Run_Core has set
   --  Current_Root and the built-in handles they read are registered.
   --  Both shortcut add/remove are attached after the provider is set; the
   --  provider and the handles are per root (Builtin_Surface, llr_20_shell.22).
   procedure Handle_Shortcut_Add (Context : in out Ctx.Execution_Context)
   with
     Pre =>
       Current_Root /= null
       and then Running_Builtins.Shortcut_Provider /= null
       and then Running_Builtins.Shortcut_Add_Args_Arg /= null;
   procedure Handle_Shortcut_Remove (Context : in out Ctx.Execution_Context)
   with
     Pre =>
       Current_Root /= null
       and then Running_Builtins.Shortcut_Provider /= null
       and then Running_Builtins.Shortcut_Remove_Token_Arg /= null;
   procedure Handle_Shortcut_List (Context : in out Ctx.Execution_Context)
   with Pre => Current_Root /= null;

   --  Built-in handlers.  Declared here rather than in the spec: their
   --  preconditions read the running root and the built-in handles, which
   --  are body-private.  Each one runs only inside Run, after Run_Core has
   --  set Current_Root and registered the handles it reads.

   --  Handler for the built-in 'help' subcommand: takes optional positional
   --  arguments (a command path, e.g. "remote add"); no argument shows the
   --  root help, an argument resolves the path and shows its help.
   procedure Handle_Help (Context : in out Ctx.Execution_Context)
   with Pre => Current_Root /= null and then Running_Builtins.Help_Command_Path_Arg /= null;

   --  Handler for the built-in 'version' subcommand: prints the version.
   procedure Handle_Version (Context : in out Ctx.Execution_Context)
   with Pre => Current_Root /= null;

   --  Handler for the built-in 'completion' subcommand: takes an optional
   --  shell name (bash, zsh, fish, powershell); with a shell it outputs the
   --  completion script, without one it shows the installation usage.
   procedure Handle_Completion (Context : in out Ctx.Execution_Context)
   with
     Pre =>
       Current_Root /= null
       and then Running_Builtins.Completion_Shell_Arg /= null
       and then Running_Builtins.Completion_Install_Flag /= null;

   --  Handler for the built-in '__complete' hidden subcommand: accepts the
   --  partial command line words after -- and returns the candidates.
   procedure Handle_Complete (Context : in out Ctx.Execution_Context)
   with Pre => Current_Root /= null and then Running_Builtins.Complete_Words_Arg /= null;

   --  Handler for the built-in '__dump-registry' hidden subcommand: prints
   --  the Command IR JSON document of the current root; exits 0.
   --  @relation(REQ-IRJSON-008)
   procedure Handle_Dump_Registry (Context : in out Ctx.Execution_Context)
   with Pre => Current_Root /= null;

   --  Lookup function for completion engine — resolves an option long name
   --  to its Argument_Access from the current root's Custom_Args.
   --  Package-level to satisfy Ada accessibility rules for access types.
   function Lookup_Argument_By_Long_Name (Long_Name : Aclida.UTF_8.UTF_8_String) return Args.Nullable_Argument_Access
   with Pre => Current_Root /= null
   is
   begin
      for I in 1 .. Current_Root.Custom_Args.Count loop
         declare
            Arg : constant Args.Argument_Access := Current_Root.Custom_Args.Args (I).Arg;
         begin
            if not Args.Is_Argument (Arg) and then Args.Get_Long_Name (Arg) = Long_Name then
               return Arg;
            end if;
         end;
      end loop;

      return null;
   end Lookup_Argument_By_Long_Name;

   --  Completion callback (FUNC-SHELL-019): the positional of Command_Id
   --  that receives its Index-th positional word, from the current root's
   --  Custom_Args (the last one when it is variadic).
   function Lookup_Positional (Command_Id : Cmd.Command_Id; Index : Positive) return Args.Nullable_Argument_Access
   with Pre => Current_Root /= null
   is
      Seen : Natural := 0;
      Last : Args.Nullable_Argument_Access := null;
   begin

      for I in 1 .. Current_Root.Custom_Args.Count loop
         declare
            Entry_Rec : constant Custom_Arg_Entry := Current_Root.Custom_Args.Args (I);
         begin
            if Entry_Rec.Command_Id = Cmd.Command_Id_Extended (Command_Id) and then Args.Is_Argument (Entry_Rec.Arg)
            then
               Seen := Seen + 1;
               Last := Entry_Rec.Arg;
               if Seen = Index then
                  return Entry_Rec.Arg;
               end if;
            end if;
         end;
      end loop;

      return (if Last /= null and then Args.Is_Variadic (Last) then Last else null);
   end Lookup_Positional;

   ---------------------------------------------------------------------------
   --  The text of a short name: its UTF-8 bytes, never a Character'Val of the code point.
   function Short_Text (Short : Aclida.CLI.Short_Names.Optional_Short_Name) return String_Type
   is (To_String_Type (Aclida.UTF_8.Simple_Case.UTF_8_Of (Wide_Wide_Character'Pos (Short))));

   --  The argv spelling of a short name: "-" followed by its text.
   function Short_Argv (Short : Aclida.CLI.Short_Names.Optional_Short_Name) return String_Type
   is (String_Types."&" (To_String_Type ("-"), Short_Text (Short)));

   --  Should_Early_Exit — Pure helper for Run early-exit detection
   ---------------------------------------------------------------------------

   function Should_Early_Exit
     (Arguments     : Aclida.Containers.String_Vectors.Vector;
      Help_Short    : Aclida.CLI.Short_Names.Optional_Short_Name;
      Version_Short : Aclida.CLI.Short_Names.Optional_Short_Name) return Early_Exit_Kind
   is
      Count : constant Natural := Natural (Aclida.Containers.String_Vectors.Length (Arguments));

      --  The argument at Index, as String_Type: the argv layer is String_Type (ADR-0045).
      function Arg_At (Index : Positive) return String_Type
      is (To_String_Type (Aclida.Containers.String_Vectors.Element (Arguments, Index)))
      with Pre => Index <= Count;

      function Matches_Short_Char (Arg : String_Type; Short : Aclida.CLI.Short_Names.Optional_Short_Name) return Boolean
      is
      begin
         return Short /= Aclida.CLI.Short_Names.No_Short and then String_Types."=" (Arg, Short_Argv (Short));
      end Matches_Short_Char;
   begin
      --  If first argument is __complete or __dump-registry, bypass early
      --  exit entirely (hidden built-in dev surfaces, REQ-IRJSON-008)
      if Count > 0
        and then (String_Types."=" (Arg_At (1), To_String_Type ("__complete"))
                  or else String_Types."=" (Arg_At (1), To_String_Type ("__dump-registry")))
      then
         return Continue;
      end if;

      --  Check for --version (scans args up to the first "--" delimiter:
      --  anything after it is an operand) @relation(FUNC-PARSE-006)
      for I in 1 .. Count loop
         exit when String_Types."=" (Arg_At (I), To_String_Type ("--"));

         if String_Types."=" (Arg_At (I), To_String_Type ("--version"))
           or else Matches_Short_Char (Arg_At (I), Version_Short)
         then
            return Show_Version;
         end if;
      end loop;

      --  Check for --help (stops at first non-option or at "--", like Run does)
      for I in 1 .. Count loop
         declare
            Arg : constant String_Type := Arg_At (I);
         begin
            exit when String_Types."=" (Arg, To_String_Type ("--"));

            if String_Types."=" (Arg, To_String_Type ("--help")) or else Matches_Short_Char (Arg, Help_Short) then
               return Show_Help;
            end if;

            --  Stop at first non-option argument (may be subcommand)
            if String_Types.Length (Arg) > 0 and then String_Types.Element (Arg, 1) /= '-' then
               exit;
            end if;
         end;
      end loop;

      return Continue;
   end Should_Early_Exit;

   ---------------------------------------------------------------------------
   --  Stateless Relationship Validation Callbacks (FUNC-VCAR-004) @relation(FUNC-VCAR-004)
   ---------------------------------------------------------------------------

   --  Callback: check if a registered argument was provided by the user.
   --  Stateless: identity carried by the captured Argument_Access handle.
   --  @relation(FUNC-VCAR-001)
   --  Present: a value from the command line, the environment or a
   --  configuration provider; a declared default does not count
   --  (FUNC-VAL-003 amended, KI-032).  @relation(FUNC-VAL-003)
   function Rel_Is_Argument_Present (Argument_Ref : Args.Argument_Access) return Boolean is
      use type Aclida.CLI.Value_Source.Value_Source;
      Source : constant Aclida.CLI.Value_Source.Value_Source := Args.Get_Value_Source (Argument_Ref);
   begin
      return
        Args.Is_Set (Argument_Ref)
        and then (Source = Aclida.CLI.Value_Source.CLI
                  or else Source = Aclida.CLI.Value_Source.Environment
                  or else Source = Aclida.CLI.Value_Source.Configuration_Provider);
   end Rel_Is_Argument_Present;

   ---------------------------------------------------------------------------
   --  Conflict Detection Helpers
   ---------------------------------------------------------------------------

   --  True when a declaration visible at Command_Id's level already uses
   --  Short_Name: the command's own declaration, or an inheritable one on
   --  one of its ancestors (llr_8_parse.39/.41).  A child's declaration
   --  never changes an ancestor's or a sibling's spelling (follow-up D
   --  review).
   function Has_Visible_Short_Name
     (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Short_Name : Wide_Wide_Character) return Boolean
   is
      --  True when Ancestor is on the parent chain of Descendant.
      function Is_Ancestor (Ancestor : Cmd.Command_Id; Descendant : Cmd.Command_Id) return Boolean is
         Id : Cmd.Command_Id_Extended := Cmd.Get_Parent_Command (Root.Registry, Descendant);
      begin
         while Id /= Cmd.No_Command loop
            if Id = Cmd.Command_Id_Extended (Ancestor) then
               return True;
            end if;
            Id := Cmd.Get_Parent_Command (Root.Registry, Id);
         end loop;
         return False;
      end Is_Ancestor;
   begin
      for I in 1 .. Root.Custom_Args.Count loop
         if Args.Get_Short_Name (Root.Custom_Args.Args (I).Arg) = Short_Name then
            declare
               Owner : constant Cmd.Command_Id_Extended := Root.Custom_Args.Args (I).Command_Id;
            begin
               if Owner = Cmd.Command_Id_Extended (Command_Id) then
                  return True;
               elsif Owner /= Cmd.No_Command
                 and then Args.Is_Inheritable (Root.Custom_Args.Args (I).Arg)
                 and then Is_Ancestor (Cmd.Command_Id (Owner), Command_Id)
               then
                  return True;
               end if;
            end;
         end if;
      end loop;
      return False;
   end Has_Visible_Short_Name;

   --  Create the built-in flag objects once, on the first Run.  Their
   --  identity is stable for the whole lifetime of the root: Get_Help_Flag /
   --  Get_Version_Flag always return the same access value, and the objects
   --  are never freed or replaced.  The effective short spelling is resolved
   --  per command level on demand (Builtin_Help_Short_Name /
   --  Builtin_Version_Short_Name); the objects keep their framework default
   --  short names ('h' / 'V').
   procedure Setup_Builtin_Flags (Root : Root_Command_Access) is
   begin
      if Root.Help_Flag = null then
         Root.Help_Flag := Create_Help_Flag;
      end if;
      if Root.Version_Flag = null then
         Root.Version_Flag := Create_Version_Flag;
      end if;
   end Setup_Builtin_Flags;

   ---------------------------------------------------------------------------
   --  Root Command Creation
   ---------------------------------------------------------------------------

   function New_Root_Command
     (Name        : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String := "";
      Handler     : Exec.Command_Handler := null) return Root_Command_Access
   is
      Result   : constant Root_Command_Access := new Root_Command;
      Root_Cmd : Cmd.Command;
      Root_Id  : Cmd.Command_Id;
   begin
      --  Result.Registry is empty by default initialisation (no temporary, KI-037)

      --  Create the root command entry
      Root_Cmd := Cmd.Make_Root_Command (Name => Name, Description => Description);

      --  Add root command to registry
      Cmd.Initialize_Root (Result.Registry, Root_Cmd, Root_Id);
      Result.Root_Id := Root_Id;

      --  Create execution engine
      Result.Engine := Exec.Create_Engine;

      --  Register handler if provided
      if Handler /= null then
         Exec.Attach_Handler (Result.Engine, Root_Id, Handler);
      end if;

      --  Built-in flags will be created at Run() time with conflict resolution
      --  (see Setup_Builtin_Flags procedure)
      Result.Help_Flag := null;
      Result.Version_Flag := null;

      --  Help palette: assigned here, not a component default (plan P12).
      Result.Help_Style_Palette := Aclida.CLI.Help.Default_Help_Styles;

      --  Initialize metadata containers
      --  Authors vector is already initialized empty
      --  Metadata_Map is already initialized empty

      --  Built-in subcommands (help and version) are added at Run() time
      --  to ensure they don't interfere with user's subcommand setup

      --  Pre-register the four built-in shell backends, in the fixed order
      --  Bash, Zsh, Fish, PowerShell (llr_20_shell.39).  This must happen at
      --  creation, before any application backend, so the listing and the
      --  detection order are built-ins first (llr_20_shell.45/.49).
      declare
         Ignored : Aclida.CLI.Completion.Shells.Registry.Result_Type;
      begin
         for K in Aclida.CLI.Completion.Shells.Shell_Kind loop
            Shell_Registry.Register (Result.Shell_Backends, Shell_Builtins.Backend (K), Ignored);
         end loop;
      end;

      return Result;
   end New_Root_Command;

   ---------------------------------------------------------------------------
   --  Command Property Accessors
   ---------------------------------------------------------------------------

   function Get_Name (Root : Root_Command_Access) return String_Type is
      Root_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return To_String_Type (Cmd.Get_Name (Root_Cmd));
   end Get_Name;

   function Get_Description (Root : Root_Command_Access) return String_Type is
      Root_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return To_String_Type (Cmd.Get_Description (Root_Cmd));
   end Get_Description;

   function Get_Long_Description (Root : Root_Command_Access) return String_Type is
      Root_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return To_String_Type (Cmd.Get_Long_Description (Root_Cmd));
   end Get_Long_Description;

   procedure Set_Long_Description (Root : Root_Command_Access; Long_Description : Aclida.UTF_8.UTF_8_String) is
      Root_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      Cmd.Set_Long_Description (Root_Cmd, Long_Description);
      Cmd.Update_Command (Root.Registry, Root.Root_Id, Root_Cmd);
   end Set_Long_Description;

   --  Store the mode on the root command.  Callers have validated it.
   procedure Store_Root_Mode (Root : Root_Command_Access; Mode : Aclida.CLI.Command.Command_Mode) is
      Root_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      Cmd.Set_Mode (Root_Cmd, Mode);
      Cmd.Update_Command (Root.Registry, Root.Root_Id, Root_Cmd);
   end Store_Root_Mode;

   function Set_Mode
     (Root : Root_Command_Access; Mode : Aclida.CLI.Command.Command_Mode) return Aclida.CLI.Types.Validation_Result is
   begin
      case Mode is
         when Aclida.CLI.Command.Mode_Topic                                                                    =>
            return
              Aclida.CLI.Types.Validation_Results.Err
                (Aclida.CLI.Text_Seam.Make_Error ("the root command cannot be a topic (Mode_Topic)"));

         when Aclida.CLI.Command.Mode_Normal | Aclida.CLI.Command.Mode_Direct | Aclida.CLI.Command.Mode_Hybrid =>
            Store_Root_Mode (Root, Mode);
            return Aclida.CLI.Types.Validation_Results.Ok (True);
      end case;
   end Set_Mode;

   procedure Set_Direct_Mode (Root : Root_Command_Access) is
   begin
      Store_Root_Mode (Root, Aclida.CLI.Command.Mode_Direct);
   end Set_Direct_Mode;

   procedure Set_Hybrid_Mode (Root : Root_Command_Access) is
   begin
      Store_Root_Mode (Root, Aclida.CLI.Command.Mode_Hybrid);
   end Set_Hybrid_Mode;

   function Get_Command_Id (Root : Root_Command_Access) return Cmd.Command_Id is
   begin
      return Root.Root_Id;
   end Get_Command_Id;

   function Has_Root (Root : Root_Command_Access) return Boolean is
   begin
      return Cmd.Has_Root (Root.Registry);
   end Has_Root;

   function Command_Count (Root : Root_Command_Access) return Natural is
   begin
      return Cmd.Command_Count (Root.Registry);
   end Command_Count;

   function Get_Command (Root : Root_Command_Access; Id : Cmd.Command_Id) return Cmd.Command is
   begin
      return Cmd.Get_Command (Root.Registry, Id);
   end Get_Command;

   function Is_Topic_Command (Root : Root_Command_Access; Command_Id : Cmd.Command_Id) return Boolean is
   begin
      return Cmd.Is_Topic_Mode (Cmd.Get_Command (Root.Registry, Command_Id));
   end Is_Topic_Command;

   ---------------------------------------------------------------------------
   --  Hook Registration (FUNC-HOOK-001..007)
   ---------------------------------------------------------------------------

   procedure Register_Global_Hook
     (Root       : Root_Command_Access;
      Hook_Point : Hks.Hook_Point_Name;
      Hook       : Hks.Hook_Procedure;
      Priority   : Natural := 100) is
   begin
      Hks.Register_Global_Hook_In_Vector
        (Hooks => Root.Engine.Hooks, Hook_Point => Hook_Point, Hook => Hook, Priority => Priority);
   end Register_Global_Hook;

   procedure Register_Hook
     (Root       : Root_Command_Access;
      Hook_Point : Hks.Hook_Point_Name;
      Hook       : Hks.Hook_Procedure;
      Command_Id : Cmd.Command_Id;
      Priority   : Natural := 100) is
   begin
      Hks.Register_Hook_In_Vector
        (Hooks      => Root.Engine.Hooks,
         Hook_Point => Hook_Point,
         Hook       => Hook,
         Command_Id => Cmd.Command_Id_Extended (Command_Id),
         Priority   => Priority);
   end Register_Hook;

   function Get_Hook_Count (Root : Root_Command_Access; Hook_Point : Hks.Hook_Point_Name) return Natural is
   begin
      return Hks.Hook_Count_In_Vector (Root.Engine.Hooks, Hook_Point);
   end Get_Hook_Count;

   function Total_Hook_Count (Root : Root_Command_Access) return Natural is
   begin
      return Hks.Hook_Total_Count (Root.Engine.Hooks);
   end Total_Hook_Count;

   ---------------------------------------------------------------------------
   --  Built-in Flag Accessors
   ---------------------------------------------------------------------------

   function Get_Help_Flag (Root : Root_Command_Access) return Args.Flag_Access is
   begin
      return Root.Help_Flag;
   end Get_Help_Flag;

   function Get_Version_Flag (Root : Root_Command_Access) return Args.Flag_Access is
   begin
      return Root.Version_Flag;
   end Get_Version_Flag;

   --  The built-in help is -h, or long-only (--help) when a visible declaration already uses h.
   function Builtin_Help_Short_Name
     (Root : Root_Command_Access; Command_Id : Cmd.Command_Id) return Aclida.CLI.Short_Names.Optional_Short_Name
   is (if Has_Visible_Short_Name (Root, Command_Id, 'h') then Aclida.CLI.Short_Names.No_Short else 'h');

   function Builtin_Version_Short_Name (Root : Root_Command_Access) return Aclida.CLI.Short_Names.Optional_Short_Name
   is (if Has_Visible_Short_Name (Root, Root.Root_Id, 'V') then Aclida.CLI.Short_Names.No_Short else 'V');

   function Builtin_Help_Long_Name (Root : Root_Command_Access) return String_Type
   is (if Get_Help_Flag (Root) /= null
       then To_String_Type (Args.Get_Long_Name (Get_Help_Flag (Root)))
       else To_String_Type (Builtin_Help_Long));

   function Builtin_Version_Long_Name (Root : Root_Command_Access) return String_Type
   is (if Get_Version_Flag (Root) /= null
       then To_String_Type (Args.Get_Long_Name (Get_Version_Flag (Root)))
       else To_String_Type (Builtin_Version_Long));

   ---------------------------------------------------------------------------
   --  Argument, Flag, and Option Management
   ---------------------------------------------------------------------------

   --  Sync an argument into the command's Option_Vector so that the completion
   --  engine (which reads Cmd.Options) can see user-defined flags and options.
   --  A positional argument registered through Add_Option is not an option:
   --  it has no Option_Def (the parser reads positionals from Custom_Args),
   --  otherwise the completion engine and the IR dump (REQ-IRJSON-003) would
   --  show it as a fake "--name" option.
   procedure Sync_Option_To_Command
     (Registry : in out Cmd.Command_Registry; Command_Id : Cmd.Command_Id; Arg : Args.Argument_Access)
   is
      The_Command : Cmd.Command := Cmd.Get_Command (Registry, Command_Id);
      Short       : constant Aclida.CLI.Short_Names.Optional_Short_Name := Args.Get_Short_Name (Arg);
      Long        : constant Aclida.UTF_8.UTF_8_String := Args.Get_Long_Name (Arg);
      Desc        : constant Aclida.UTF_8.UTF_8_String := Args.Get_Description (Arg);
   begin
      if Args.Is_Argument (Arg) then
         return;
      elsif Args.Is_Flag (Arg) then
         Cmd.Add_Option (The_Command, Par.Def_Flag (Short, Long, Desc));
      elsif Short = Aclida.CLI.Short_Names.No_Short then
         --  The optional-value and delimiter facts feed the completion
         --  engine (FUNC-SHELL-020)
         Cmd.Add_Option
           (The_Command,
            Par.Def_Long_Option
              (Long,
               Description    => Desc,
               Optional_Value => Args.Is_Optional_Value (Arg),
               Delimiters     => Args.Get_Delimiters (Arg)));
      else
         Cmd.Add_Option
           (The_Command,
            Par.Def_Option
              (Short,
               Long,
               Description    => Desc,
               Optional_Value => Args.Is_Optional_Value (Arg),
               Delimiters     => Args.Get_Delimiters (Arg)));
      end if;
      Cmd.Update_Command (Registry, Command_Id, The_Command);
   end Sync_Option_To_Command;

   --  Capacity by construction (llr_8_parse.43, KI-048 P7e-15a).  Invariant:
   --  Custom_Args.Count = User_Count + Built_In_Slots, where the built-in
   --  installers (Add_Builtin_Help_Subcommand, Add_Builtin_Completion_Subcommand,
   --  Install_Shortcut_Subcommands) keep Built_In_Slots <= BUILTIN_DECLARATIONS
   --  through their preconditions and each claims its slots once.  A public
   --  Add_* precondition gives User_Count < MAX_DECLARATIONS, so the Count
   --  before the write is at most 63 + 6 = 69 < Max_Custom_Args and the
   --  Args index below is in range.  The six Add_* bodies carry no guard.
   procedure Add_Argument (Root : Root_Command_Access; Arg : Args.Argument_Access) is
   begin
      Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
      Root.Custom_Args.User_Count := Root.Custom_Args.User_Count + 1;
      Root.Custom_Args.Args (Root.Custom_Args.Count) :=
        (Arg => Arg, Command_Id => Cmd.Command_Id_Extended (Root.Root_Id));
   end Add_Argument;

   procedure Add_Flag (Root : Root_Command_Access; Flag : Args.Flag_Access) is
   begin
      Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
      Root.Custom_Args.User_Count := Root.Custom_Args.User_Count + 1;
      Root.Custom_Args.Args (Root.Custom_Args.Count) :=
        (Arg => Args.Argument_Access (Flag), Command_Id => Cmd.Command_Id_Extended (Root.Root_Id));
      Sync_Option_To_Command (Root.Registry, Root.Root_Id, Args.Argument_Access (Flag));
   end Add_Flag;

   procedure Add_Option (Root : Root_Command_Access; Opt : Args.Argument_Access) is
   begin
      Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
      Root.Custom_Args.User_Count := Root.Custom_Args.User_Count + 1;
      Root.Custom_Args.Args (Root.Custom_Args.Count) :=
        (Arg => Opt, Command_Id => Cmd.Command_Id_Extended (Root.Root_Id));
      Sync_Option_To_Command (Root.Registry, Root.Root_Id, Opt);
   end Add_Option;

   --  Standalone env entity registration @relation(FUNC-ENV-002) @relation(FUNC-ENV-013)
   procedure Add_Environment_Variable
     (Root : Root_Command_Access; Var : Args.Argument_Access; Inheritable : Boolean := True) is
   begin
      Env_Entity_Vectors.Append
        (Root.Env_Entities, (Ptr => APH.To_Handle (Var), Owner => Root.Root_Id, Inheritable => Inheritable));
   end Add_Environment_Variable;

   --  Command-scoped standalone entity  @relation(FUNC-ENV-014)
   procedure Add_Environment_Variable
     (Root        : Root_Command_Access;
      Command_Id  : Cmd.Command_Id;
      Var         : Args.Argument_Access;
      Inheritable : Boolean := True) is
   begin
      Env_Entity_Vectors.Append
        (Root.Env_Entities, (Ptr => APH.To_Handle (Var), Owner => Command_Id, Inheritable => Inheritable));
   end Add_Environment_Variable;

   function Get_Env_Entity_Count (Root : Root_Command_Access) return Natural is
   begin
      return Natural (Env_Entity_Vectors.Length (Root.Env_Entities));
   end Get_Env_Entity_Count;

   function Get_Env_Entity (Root : Root_Command_Access; Index : Positive) return Args.Argument_Access is
   begin
      return APH.Target (Env_Entity_Vectors.Element (Root.Env_Entities, Env_Entity_Vectors.Extended_Index (Index)).Ptr);
   end Get_Env_Entity;

   function Get_Env_Entity_Owner (Root : Root_Command_Access; Index : Positive) return Cmd.Command_Id is
   begin
      return Env_Entity_Vectors.Element (Root.Env_Entities, Env_Entity_Vectors.Extended_Index (Index)).Owner;
   end Get_Env_Entity_Owner;

   function Is_Env_Entity_Inheritable (Root : Root_Command_Access; Index : Positive) return Boolean is
   begin
      return Env_Entity_Vectors.Element (Root.Env_Entities, Env_Entity_Vectors.Extended_Index (Index)).Inheritable;
   end Is_Env_Entity_Inheritable;

   --  @relation(FUNC-ENV-014)
   function Is_Registered_Command (Root : Root_Command_Access; Command_Id : Cmd.Command_Id) return Boolean
   is (Natural (Command_Id) <= Cmd.Command_Count (Root.Registry));

   --  True when Ancestor is a strict ancestor of Descendant in Root's
   --  registry.  The walk is bounded by Max_Commands (the registry rejects
   --  cycles; the bound keeps the loop total anyway) and every Id it reads
   --  is checked against the registry first (AoRTE).
   function Is_Strict_Ancestor (Root : Root_Command_Access; Ancestor, Descendant : Cmd.Command_Id) return Boolean
   with Pre => Is_Registered_Command (Root, Descendant)
   is
      Current : Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Descendant);
   begin
      for Step in 1 .. Cmd.Max_Commands loop
         exit when Current = Cmd.No_Command;
         Current := Cmd.Get_Parent_Command (Root.Registry, Current);
         if Current /= Cmd.No_Command and then Current = Cmd.Command_Id_Extended (Ancestor) then
            return True;
         end if;
      end loop;
      return False;
   end Is_Strict_Ancestor;

   --  Scope membership of one (owner, inheritable) pair (FUNC-ENV-014).
   function In_Scope
     (Root : Root_Command_Access; Owner : Cmd.Command_Id; Inheritable : Boolean; Target : Cmd.Command_Id) return Boolean
   is (Owner = Target or else (Inheritable and then Is_Strict_Ancestor (Root, Owner, Target)));

   function Is_Env_Entity_In_Scope
     (Root : Root_Command_Access; Index : Positive; Command_Id : Cmd.Command_Id) return Boolean is
   begin
      return
        Is_Registered_Command (Root, Command_Id)
        and then In_Scope
                   (Root, Get_Env_Entity_Owner (Root, Index), Is_Env_Entity_Inheritable (Root, Index), Command_Id);
   end Is_Env_Entity_In_Scope;

   --  Two scopes overlap when one command sees both entities: same owner,
   --  or one owner is an ancestor of the other and inheritable.
   --  @relation(FUNC-ENV-014)
   function Has_Conflicting_Environment_Variable
     (Root        : Root_Command_Access;
      Command_Id  : Cmd.Command_Id;
      Var         : Args.Argument_Access;
      Inheritable : Boolean := True) return Boolean
   is
      Name : constant String_Type := To_String_Type (Args.Get_Env_Name (Var));
   begin
      if not Is_Registered_Command (Root, Command_Id) then
         return False;
      end if;
      for I in 1 .. Get_Env_Entity_Count (Root) loop
         declare
            Other_Owner : constant Cmd.Command_Id := Get_Env_Entity_Owner (Root, I);
         begin
            if String_Types."=" (To_String_Type (Args.Get_Env_Name (Get_Env_Entity (Root, I))), Name)
              and then (In_Scope (Root, Other_Owner, Is_Env_Entity_Inheritable (Root, I), Command_Id)
                        or else In_Scope (Root, Command_Id, Inheritable, Other_Owner))
            then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Has_Conflicting_Environment_Variable;

   function Has_Conflicting_Environment_Variable
     (Root : Root_Command_Access; Var : Args.Argument_Access; Inheritable : Boolean := True) return Boolean
   is (Has_Conflicting_Environment_Variable (Root, Root.Root_Id, Var, Inheritable));

   --  Value provider registration @relation(FUNC-SHELL-003-B)
   procedure Register_Value_Provider
     (Root : in out Root_Command; Provider : Aclida.CLI.Value_Providers.Value_Provider_Access) is
   begin
      Value_Provider_Vectors.Append (Root.Value_Providers, (Ptr => VPH.To_Handle (Provider)));
   end Register_Value_Provider;

   procedure Register_Value_Provider
     (Root : Root_Command_Access; Provider : Aclida.CLI.Value_Providers.Value_Provider_Access) is
   begin
      Value_Provider_Vectors.Append (Root.Value_Providers, (Ptr => VPH.To_Handle (Provider)));
   end Register_Value_Provider;

   --  Shell backend registration (llr_20_shell.42-.44) @relation(FUNC-SHELL-009)
   procedure Register_Shell_Backend
     (Root    : in out Root_Command;
      Backend : Aclida.CLI.Completion.Shells.Backend.Shell_Backend_Access;
      Result  : out Aclida.CLI.Completion.Shells.Registry.Result_Type) is
   begin
      --  Registration is application setup time only: the first Run seals
      --  the registry (llr_20_shell.44), a late call fails without touching
      --  the registry.
      if Root.Shell_Backends_Sealed then
         Result :=
           Shell_Registry_Results.Failure
             (Aclida.CLI.String_Type_Text.Make_Error
                (To_String_Type ("the shell backend registry is sealed; register before the first Run")));
         return;
      end if;

      Shell_Registry.Register (Root.Shell_Backends, Backend, Result);
   end Register_Shell_Backend;

   function Register_Shell_Backend
     (Root : Root_Command_Access; Backend : Aclida.CLI.Completion.Shells.Backend.Shell_Backend_Access)
      return Aclida.CLI.Completion.Shells.Registry.Result_Type
   is
      Result : Aclida.CLI.Completion.Shells.Registry.Result_Type;
   begin
      Register_Shell_Backend (Root.all, Backend, Result);
      return Result;
   end Register_Shell_Backend;

   function Shell_Backend_Count (Root : Root_Command_Access) return Natural
   is (Shell_Registry.Length (Root.Shell_Backends));

   function Shell_Backend_At
     (Root : Root_Command_Access; Index : Positive) return Aclida.CLI.Completion.Shells.Backend.Shell_Backend_Access
   is (Shell_Registry.Element (Root.Shell_Backends, Index));

   --  Per-command argument registration @relation(FUNC-PARSE-002) @relation(FUNC-PARSE-005)
   procedure Add_Argument (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Arg : Args.Argument_Access) is
   begin
      Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
      Root.Custom_Args.User_Count := Root.Custom_Args.User_Count + 1;
      Root.Custom_Args.Args (Root.Custom_Args.Count) :=
        (Arg => Arg, Command_Id => Cmd.Command_Id_Extended (Command_Id));
   end Add_Argument;

   --  Per-command flag registration @relation(FUNC-PARSE-005)
   procedure Add_Flag (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Flag : Args.Flag_Access) is
   begin
      Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
      Root.Custom_Args.User_Count := Root.Custom_Args.User_Count + 1;
      Root.Custom_Args.Args (Root.Custom_Args.Count) :=
        (Arg => Args.Argument_Access (Flag), Command_Id => Cmd.Command_Id_Extended (Command_Id));
      Sync_Option_To_Command (Root.Registry, Command_Id, Args.Argument_Access (Flag));
   end Add_Flag;

   --  Per-command option registration @relation(FUNC-PARSE-005)
   procedure Add_Option (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Opt : Args.Argument_Access) is
   begin
      Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
      Root.Custom_Args.User_Count := Root.Custom_Args.User_Count + 1;
      Root.Custom_Args.Args (Root.Custom_Args.Count) :=
        (Arg => Opt, Command_Id => Cmd.Command_Id_Extended (Command_Id));
      Sync_Option_To_Command (Root.Registry, Command_Id, Opt);
   end Add_Option;

   --  @relation(FUNC-PARSE-005)
   procedure Set_Conflict_Strategy (Root : Root_Command_Access; Strategy : Aclida.CLI.Command.Options.Conflict_Strategy)
   is
   begin
      Root.Conflict := Strategy;
   end Set_Conflict_Strategy;

   --  @relation(FUNC-PARSE-005)
   function Get_Conflict_Strategy (Root : Root_Command_Access) return Aclida.CLI.Command.Options.Conflict_Strategy is
   begin
      return Root.Conflict;
   end Get_Conflict_Strategy;

   ---------------------------------------------------------------------------
   --  Default Occurrence Policy (FUNC-PARSE-025)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-025)
   procedure Set_Default_Occurrence_Policy
     (Root : Root_Command_Access; Policy : Aclida.CLI.Occurrences.Occurrence_Policy) is
   begin
      Root.Default_Occurrences := Policy;
   end Set_Default_Occurrence_Policy;

   --  @relation(FUNC-PARSE-025)
   function Get_Default_Occurrence_Policy (Root : Root_Command_Access) return Aclida.CLI.Occurrences.Occurrence_Policy
   is
   begin
      return Root.Default_Occurrences;
   end Get_Default_Occurrence_Policy;

   ---------------------------------------------------------------------------
   --  Inherited Options Display
   ---------------------------------------------------------------------------

   procedure Set_Show_Inherited_Options (Root : Root_Command_Access; Enabled : Boolean) is
   begin
      Root.Show_Inherited_Options := Enabled;
   end Set_Show_Inherited_Options;

   function Has_Show_Inherited_Options (Root : Root_Command_Access) return Boolean is
   begin
      return Root.Show_Inherited_Options;
   end Has_Show_Inherited_Options;

   ---------------------------------------------------------------------------
   --  Typed Constraint API Implementation
   ---------------------------------------------------------------------------

   --  A root-level rule is global: owned by the root, inheritable
   --  (FUNC-VAL-017).  It is evaluated after parsing, in Run.
   procedure Add_Constraint (Root : Root_Command_Access; Rule : Aclida.CLI.Validation.Typed_Rules.Typed_Rule) is
   begin
      Typed_Rule_Vectors.Append
        (Root.Typed_Rules, Constraint_Registration'(Rule => Rule, Owner => Root.Root_Id, Inheritable => True));
   end Add_Constraint;

   --  @relation(FUNC-VAL-017)
   procedure Add_Constraint
     (Root        : Root_Command_Access;
      Command_Id  : Cmd.Command_Id;
      Rule        : Aclida.CLI.Validation.Typed_Rules.Typed_Rule;
      Inheritable : Boolean := True) is
   begin
      Typed_Rule_Vectors.Append
        (Root.Typed_Rules, Constraint_Registration'(Rule => Rule, Owner => Command_Id, Inheritable => Inheritable));
   end Add_Constraint;

   --  True when Handle is visible from Command_Id: registered on it, an
   --  inheritable option or flag of a strict ancestor, or a standalone
   --  entity in scope on it (FUNC-VAL-017).
   function Is_Visible_Argument
     (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Handle : Args.Argument_Access) return Boolean is
   begin
      for I in 1 .. Root.Custom_Args.Count loop
         declare
            Owner : constant Cmd.Command_Id_Extended := Root.Custom_Args.Args (I).Command_Id;
         begin
            if Root.Custom_Args.Args (I).Arg = Handle then
               if Owner = Cmd.Command_Id_Extended (Command_Id) then
                  return True;
               elsif not Args.Is_Argument (Handle)
                 and then Args.Is_Inheritable (Handle)
                 and then Is_Strict_Ancestor (Root, Cmd.Command_Id (Owner), Command_Id)
               then
                  return True;
               end if;
            end if;
         end;
      end loop;
      for I in 1 .. Get_Env_Entity_Count (Root) loop
         if Get_Env_Entity (Root, I) = Handle and then Is_Env_Entity_In_Scope (Root, I, Command_Id) then
            return True;
         end if;
      end loop;
      return False;
   end Is_Visible_Argument;

   --  @relation(FUNC-VAL-017)
   function Has_Unreachable_Member
     (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Rule : Aclida.CLI.Validation.Typed_Rules.Typed_Rule)
      return Boolean
   is
      package Cond_If renames Aclida.CLI.Validation.Condition_Interface;

      --  True when one handle of Handles is not visible.
      function Any_Unreachable (Handles : Cond_If.Handle_Vectors.Vector) return Boolean is
      begin
         for H of Handles loop
            if not Is_Visible_Argument (Root, Command_Id, H) then
               return True;
            end if;
         end loop;
         return False;
      end Any_Unreachable;

      function Is_Hidden (Arg : Args.Argument_Access) return Boolean
      is (not Is_Visible_Argument (Root, Command_Id, Arg));

      function Hidden_In_Tree is new Aclida.CLI.Validation.Descriptions.Some_Handle (Is_Hidden);
   begin
      if not Is_Registered_Command (Root, Command_Id) then
         return False;
      end if;
      return
        Any_Unreachable (Rule.Members)
        or else Hidden_In_Tree (Aclida.CLI.Validation.Typed_Rules.Describe_Condition (Rule))
        or else Hidden_In_Tree (Aclida.CLI.Validation.Typed_Rules.Describe_Effect (Rule));
   end Has_Unreachable_Member;

   function Constraint_Count (Root : Root_Command_Access) return Natural
   is (Natural (Typed_Rule_Vectors.Length (Root.Typed_Rules)));

   function Get_Constraint
     (Root : Root_Command_Access; Index : Positive) return Aclida.CLI.Validation.Typed_Rules.Typed_Rule
   is (Typed_Rule_Vectors.Element (Root.Typed_Rules, Index).Rule);

   function Get_Constraint_Owner (Root : Root_Command_Access; Index : Positive) return Cmd.Command_Id
   is (Typed_Rule_Vectors.Element (Root.Typed_Rules, Index).Owner);

   function Is_Constraint_Inheritable (Root : Root_Command_Access; Index : Positive) return Boolean
   is (Typed_Rule_Vectors.Element (Root.Typed_Rules, Index).Inheritable);

   --  @relation(FUNC-VAL-017)
   function Is_Constraint_In_Scope
     (Root : Root_Command_Access; Index : Positive; Command_Id : Cmd.Command_Id) return Boolean
   is (Is_Registered_Command (Root, Command_Id)
       and then In_Scope
                  (Root, Get_Constraint_Owner (Root, Index), Is_Constraint_Inheritable (Root, Index), Command_Id));

   ---------------------------------------------------------------------------
   --  Subcommand Management
   ---------------------------------------------------------------------------
   --  Subcommand Management
   ---------------------------------------------------------------------------

   procedure Add_Subcommand (Root : Root_Command_Access; Cmd : in out Aclida.CLI.Command.Command) is
      Child_Id : Aclida.CLI.Command.Command_Id;
   begin
      Aclida.CLI.Command.Add_Subcommand
        (Registry => Root.Registry, Parent_Id => Root.Root_Id, Cmd => Cmd, Child_Id => Child_Id);
   end Add_Subcommand;

   procedure Add_Subcommand
     (Root : Root_Command_Access; Cmd : in out Aclida.CLI.Command.Command; Handler : Exec.Command_Handler)
   is
      Child_Id : Aclida.CLI.Command.Command_Id;
   begin
      Aclida.CLI.Command.Add_Subcommand
        (Registry => Root.Registry, Parent_Id => Root.Root_Id, Cmd => Cmd, Child_Id => Child_Id);

      --  Register handler for this subcommand
      if Handler /= null then
         Exec.Attach_Handler (Root.Engine, Child_Id, Handler);
      end if;
   end Add_Subcommand;

   procedure Add_Subcommand
     (Root     : Root_Command_Access;
      Cmd      : in out Aclida.CLI.Command.Command;
      Child_Id : out Aclida.CLI.Command.Command_Id;
      Handler  : Exec.Command_Handler := null) is
   begin
      Aclida.CLI.Command.Add_Subcommand
        (Registry => Root.Registry, Parent_Id => Root.Root_Id, Cmd => Cmd, Child_Id => Child_Id);

      --  Register handler if provided
      if Handler /= null then
         Exec.Attach_Handler (Root.Engine, Child_Id, Handler);
      end if;
   end Add_Subcommand;

   ---------------------------------------------------------------------------
   --  Nested Subcommand Management
   ---------------------------------------------------------------------------

   procedure Add_Subcommand
     (Root      : Root_Command_Access;
      Parent_Id : Cmd.Command_Id;
      Cmd       : in out Aclida.CLI.Command.Command;
      Handler   : Exec.Command_Handler := null)
   is
      Child_Id : Aclida.CLI.Command.Command_Id;
   begin
      Aclida.CLI.Command.Add_Subcommand
        (Registry => Root.Registry, Parent_Id => Parent_Id, Cmd => Cmd, Child_Id => Child_Id);

      --  Register handler if provided
      if Handler /= null then
         Exec.Attach_Handler (Root.Engine, Child_Id, Handler);
      end if;
   end Add_Subcommand;

   procedure Add_Subcommand
     (Root      : Root_Command_Access;
      Parent_Id : Cmd.Command_Id;
      Cmd       : in out Aclida.CLI.Command.Command;
      Child_Id  : out Aclida.CLI.Command.Command_Id;
      Handler   : Exec.Command_Handler := null) is
   begin
      Aclida.CLI.Command.Add_Subcommand
        (Registry => Root.Registry, Parent_Id => Parent_Id, Cmd => Cmd, Child_Id => Child_Id);

      --  Register handler if provided
      if Handler /= null then
         Exec.Attach_Handler (Root.Engine, Child_Id, Handler);
      end if;
   end Add_Subcommand;

   function Find_Subcommand
     (Root : Root_Command_Access; Name : Aclida.UTF_8.UTF_8_String) return Cmd.Command_Id_Extended is
   begin
      return Cmd.Find_Subcommand (Registry => Root.Registry, Parent_Id => Root.Root_Id, Name => Name);
   end Find_Subcommand;

   function Find_Subcommand
     (Root : Root_Command_Access; Parent_Id : Cmd.Command_Id; Name : Aclida.UTF_8.UTF_8_String)
      return Cmd.Command_Id_Extended is
   begin
      return Cmd.Find_Subcommand (Registry => Root.Registry, Parent_Id => Parent_Id, Name => Name);
   end Find_Subcommand;

   function Subcommand_Count (Root : Root_Command_Access) return Natural is
      Root_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return Cmd.Subcommand_Count (Root_Cmd);
   end Subcommand_Count;

   function Subcommand_Count (Root : Root_Command_Access; Command_Id : Cmd.Command_Id) return Natural is
      The_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Command_Id);
   begin
      return Cmd.Subcommand_Count (The_Cmd);
   end Subcommand_Count;

   ---------------------------------------------------------------------------
   --  Handler Registration
   ---------------------------------------------------------------------------

   procedure Set_Handler (Root : Root_Command_Access; Handler : Exec.Handler_Procedure) is
   begin
      Exec.Attach_Handler (Engine => Root.Engine, Command_Id => Root.Root_Id, Handler => Handler);
   end Set_Handler;

   procedure Set_Handler (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Handler : Exec.Handler_Procedure) is
   begin
      Exec.Attach_Handler (Engine => Root.Engine, Command_Id => Command_Id, Handler => Handler);
   end Set_Handler;

   ---------------------------------------------------------------------------
   --  Command Category Management
   ---------------------------------------------------------------------------

   procedure Set_Category
     (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Category : Aclida.CLI.Arguments.Category_Access)
   is
      Command : Cmd.Command := Cmd.Get_Command (Root.Registry, Command_Id);
   begin
      Cmd.Set_Category (Command, Category);
      Cmd.Update_Command (Root.Registry, Command_Id, Command);
   end Set_Category;

   function Get_Category
     (Root : Root_Command_Access; Command_Id : Cmd.Command_Id) return Aclida.CLI.Arguments.Category_Access
   is
      Command : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Command_Id);
   begin
      return Cmd.Get_Category (Command);
   end Get_Category;

   ---------------------------------------------------------------------------
   --  Version Metadata
   ---------------------------------------------------------------------------

   procedure Set_Version (Root : Root_Command_Access; Version : Aclida.UTF_8.UTF_8_String) is
   begin
      Root.Version := Aclida.UTF_8_Storage.To_Stored (Version);
   end Set_Version;

   function Get_Version (Root : Root_Command_Access) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Root.Version);
   end Get_Version;

   ---------------------------------------------------------------------------
   --  Author Metadata
   ---------------------------------------------------------------------------

   procedure Set_Authors (Root : Root_Command_Access; Authors : Aclida.Containers.String_Vectors.Vector) is
   begin
      --  Clear existing authors and add new ones
      Author_Vectors.Clear (Root.Authors);
      for I in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Authors)) loop
         Author_Vectors.Append
           (Root.Authors, Aclida.UTF_8_Storage.To_Stored (Aclida.Containers.String_Vectors.Element (Authors, I)));
      end loop;
   end Set_Authors;

   procedure Add_Author (Root : Root_Command_Access; Author : Aclida.UTF_8.UTF_8_String) is
   begin
      Author_Vectors.Append (Root.Authors, Aclida.UTF_8_Storage.To_Stored (Author));
   end Add_Author;

   function Get_Authors (Root : Root_Command_Access) return Aclida.Containers.String_Vectors.Vector is
      Count : constant Natural := Natural (Author_Vectors.Length (Root.Authors));
   begin
      if Count = 0 then
         return Aclida.Containers.String_Vectors.Empty_Vector (0);
      end if;

      declare
         Result : Aclida.Containers.String_Vectors.Vector :=
           Aclida.Containers.String_Vectors.Empty_Vector (Ada.Containers.Count_Type (Count));
      begin
         for I in 1 .. Count loop
            pragma
              Loop_Invariant (Aclida.Containers.String_Vectors.Length (Result) = Ada.Containers.Count_Type (I - 1));
            Aclida.Containers.String_Vectors.Append
              (Result,
               Aclida.UTF_8_Storage.Value (Author_Vectors.Element (Root.Authors, Author_Vectors.Extended_Index (I))));
         end loop;
         return Result;
      end;
   end Get_Authors;

   ---------------------------------------------------------------------------
   --  Localization (FUNC-I18N-001..003)
   --
   --  Builder-pattern storage on the root command (the two private fields
   --  Translator / Locale_Override) plus the effective-locale resolution.
   --  The stored callback takes effect at the next Run / Generate_Help
   --  pipeline entry, which activates the process-wide seam
   --  (Aclida.CLI.I18n.Activate) — Set_* alone never touches the seam.
   --  Routing of framework literals through Aclida.CLI.I18n.Translate
   --  follows the published message inventory (tech-spec i18n.md §4.6).
   ---------------------------------------------------------------------------

   --  Storage wiring; activation happens at pipeline entry (Run /
   --  Generate_Help).
   --  @relation(FUNC-I18N-003)
   procedure Set_Translation_Function (Root : Root_Command_Access; Translator : Aclida.CLI.I18n.Translation_Func) is
   begin
      Root.Translator := Translator;
   end Set_Translation_Function;

   --  @relation(FUNC-I18N-003)
   procedure Clear_Translation_Function (Root : Root_Command_Access) is
   begin
      Root.Translator := null;
   end Clear_Translation_Function;

   --  @relation(FUNC-I18N-003)
   function Get_Translation_Function (Root : Root_Command_Access) return Aclida.CLI.I18n.Translation_Func is
   begin
      return Root.Translator;
   end Get_Translation_Function;

   --  Explicit override; an empty Locale clears it, restoring environment
   --  detection for the next Get_Locale.  @relation(FUNC-I18N-002)
   procedure Set_Locale (Root : Root_Command_Access; Locale : Aclida.UTF_8.UTF_8_String) is
   begin
      Root.Locale_Override := Aclida.UTF_8_Storage.To_Stored (Locale);
   end Set_Locale;

   --  Effective locale: the explicit override when set, else the lazily
   --  detected + cached environment locale (LC_ALL > LC_MESSAGES > LANG,
   --  normalized — the lazy cache lives in Aclida.CLI.I18n.Detect_Locale,
   --  "lazy, side-effect free" per FUNC-I18N-002).
   --  @relation(FUNC-I18N-002)
   function Get_Locale (Root : Root_Command_Access) return Aclida.UTF_8.UTF_8_String is
   begin
      if Aclida.UTF_8_Storage.Length (Root.Locale_Override) > 0 then
         return Aclida.UTF_8_Storage.Value (Root.Locale_Override);
      end if;

      return Aclida.CLI.I18n.Detect_Locale;
   end Get_Locale;

   ---------------------------------------------------------------------------
   --  Extensible Metadata (Key-Value Store)
   ---------------------------------------------------------------------------

   --  The index of the first entry whose key is not below Key (the entries are
   --  kept in key order, as the former ordered map did), or 0 when every key is
   --  below Key (the position is then past the end, and no index is computed).
   function Metadata_Position (Entries : Metadata_Vectors.Vector; Key : Aclida.UTF_8.UTF_8_String) return Natural is
      Count : constant Natural := Natural (Metadata_Vectors.Length (Entries));
   begin
      for I in 1 .. Count loop
         if Aclida.UTF_8_Storage.Value (Metadata_Vectors.Element (Entries, Metadata_Vectors.Extended_Index (I)).Key)
           >= Key
         then
            return I;
         end if;
      end loop;
      return 0;
   end Metadata_Position;

   function Metadata_Found
     (Entries : Metadata_Vectors.Vector; Key : Aclida.UTF_8.UTF_8_String; Position : Natural) return Boolean
   is (Position /= 0
       and then Aclida.UTF_8_Storage.Value
                  (Metadata_Vectors.Element (Entries, Metadata_Vectors.Extended_Index (Position)).Key)
                = Key);

   procedure Set_Metadata
     (Root : Root_Command_Access; Key : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String)
   is
      Position : constant Natural := Metadata_Position (Root.Metadata_Map, Key);
      Entry_Of : constant Metadata_Entry :=
        (Key => Aclida.UTF_8_Storage.To_Stored (Key), Value => Aclida.UTF_8_Storage.To_Stored (Value));
   begin
      if Position = 0 then
         Metadata_Vectors.Append (Root.Metadata_Map, Entry_Of);
      elsif Metadata_Found (Root.Metadata_Map, Key, Position) then
         Metadata_Vectors.Replace_Element (Root.Metadata_Map, Metadata_Vectors.Extended_Index (Position), Entry_Of);
      else
         Metadata_Vectors.Insert (Root.Metadata_Map, Metadata_Vectors.Extended_Index (Position), Entry_Of);
      end if;
   end Set_Metadata;

   function Get_Metadata (Root : Root_Command_Access; Key : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      Position : constant Natural := Metadata_Position (Root.Metadata_Map, Key);
   begin
      if Metadata_Found (Root.Metadata_Map, Key, Position) then
         return
           Aclida.UTF_8_Storage.Value
             (Metadata_Vectors.Element (Root.Metadata_Map, Metadata_Vectors.Extended_Index (Position)).Value);
      else
         return "";
      end if;
   end Get_Metadata;

   function Has_Metadata (Root : Root_Command_Access; Key : Aclida.UTF_8.UTF_8_String) return Boolean
   is (Metadata_Found (Root.Metadata_Map, Key, Metadata_Position (Root.Metadata_Map, Key)));

   ---------------------------------------------------------------------------
   --  Epilogue (Bottom-of-Help Text)
   ---------------------------------------------------------------------------

   procedure Set_Epilogue (Root : Root_Command_Access; Epilogue : Aclida.UTF_8.UTF_8_String) is
   begin
      Root.Epilogue := Aclida.UTF_8_Storage.To_Stored (Epilogue);
   end Set_Epilogue;

   function Get_Epilogue (Root : Root_Command_Access) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Root.Epilogue);
   end Get_Epilogue;

   ---------------------------------------------------------------------------
   --  Exit Code Declarations @relation(REQ-EXIT-002) @relation(REQ-EXIT-004)
   ---------------------------------------------------------------------------

   --  Copy a command's declared exit codes into a result array sorted
   --  ascending by Code (deterministic help order).  Internal helper shared
   --  by the Get_Exit_Codes accessors.
   function Sorted_Exit_Codes (Source : Cmd.Command) return Cmd.Exit_Code_Entry_Array is
      Count  : constant Natural := Cmd.Get_Exit_Code_Count (Source);
      Sorted : Cmd.Exit_Code_Entry_Array (1 .. Cmd.Max_Exit_Codes);
      Result : Cmd.Exit_Code_Entry_Array (1 .. Count);
      use type Cmd.Exit_Code;
   begin
      --  Insert each declared entry at its ascending-code position
      for Source_Idx in 1 .. Count loop
         declare
            Entry_In  : constant Cmd.Exit_Code_Entry := Cmd.Get_Exit_Code_Entry (Source, Source_Idx);
            Insert_At : Positive := Source_Idx;
         begin
            while Insert_At > 1 and then Cmd.Entry_Code (Sorted (Insert_At - 1)) > Cmd.Entry_Code (Entry_In) loop
               Sorted (Insert_At) := Sorted (Insert_At - 1);
               Insert_At := Insert_At - 1;
            end loop;
            Sorted (Insert_At) := Entry_In;
         end;
      end loop;
      for Idx in 1 .. Count loop
         Result (Idx) := Sorted (Idx);
      end loop;
      return Result;
   end Sorted_Exit_Codes;

   procedure Add_Exit_Code (Root : Root_Command_Access; Code : Exit_Code; Description : Aclida.UTF_8.UTF_8_String) is
      Root_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      Cmd.Add_Exit_Code (Root_Cmd, Code, Description);
      Cmd.Update_Command (Root.Registry, Root.Root_Id, Root_Cmd);
   end Add_Exit_Code;

   procedure Add_Exit_Code
     (Root        : Root_Command_Access;
      Id          : Aclida.CLI.Command.Command_Id;
      Code        : Exit_Code;
      Description : Aclida.UTF_8.UTF_8_String)
   is
      Target_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry, Id);
   begin
      Cmd.Add_Exit_Code (Target_Cmd, Code, Description);
      Cmd.Update_Command (Root.Registry, Id, Target_Cmd);
   end Add_Exit_Code;

   procedure Add_Exit_Code
     (Root        : Root_Command_Access;
      Code        : Exit_Code;
      Description : Aclida.UTF_8.UTF_8_String;
      Status      : out Aclida.CLI.Command.Exit_Code_Declaration_Status)
   is
      Root_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      Cmd.Add_Exit_Code (Root_Cmd, Code, Description, Status);
      if Status = Cmd.Declared then
         Cmd.Update_Command (Root.Registry, Root.Root_Id, Root_Cmd);
      end if;
   end Add_Exit_Code;

   procedure Add_Exit_Code
     (Root        : Root_Command_Access;
      Id          : Aclida.CLI.Command.Command_Id;
      Code        : Exit_Code;
      Description : Aclida.UTF_8.UTF_8_String;
      Status      : out Aclida.CLI.Command.Exit_Code_Declaration_Status)
   is
      Target_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry, Id);
   begin
      Cmd.Add_Exit_Code (Target_Cmd, Code, Description, Status);
      if Status = Cmd.Declared then
         Cmd.Update_Command (Root.Registry, Id, Target_Cmd);
      end if;
   end Add_Exit_Code;

   function Get_Exit_Code_Style (Root : Root_Command_Access) return Aclida.CLI.Command.Exit_Code_Style is
      Root_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return Cmd.Get_Exit_Code_Style (Root_Cmd);
   end Get_Exit_Code_Style;

   function Get_Exit_Code_Style
     (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id) return Aclida.CLI.Command.Exit_Code_Style
   is
      Target_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Id);
   begin
      return Cmd.Get_Exit_Code_Style (Target_Cmd);
   end Get_Exit_Code_Style;

   function Can_Set_Exit_Code_Style
     (Root : Root_Command_Access; Style : Aclida.CLI.Command.Exit_Code_Style) return Boolean
   is
      Root_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return Cmd.Can_Set_Exit_Code_Style (Root_Cmd, Style);
   end Can_Set_Exit_Code_Style;

   function Can_Set_Exit_Code_Style
     (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Style : Aclida.CLI.Command.Exit_Code_Style)
      return Boolean
   is
      Target_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Id);
   begin
      return Cmd.Can_Set_Exit_Code_Style (Target_Cmd, Style);
   end Can_Set_Exit_Code_Style;

   procedure Set_Exit_Code_Style (Root : Root_Command_Access; Style : Aclida.CLI.Command.Exit_Code_Style) is
      Root_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      Cmd.Set_Exit_Code_Style (Root_Cmd, Style);
      Cmd.Update_Command (Root.Registry, Root.Root_Id, Root_Cmd);
   end Set_Exit_Code_Style;

   procedure Set_Exit_Code_Style
     (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Style : Aclida.CLI.Command.Exit_Code_Style)
   is
      Target_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry, Id);
   begin
      Cmd.Set_Exit_Code_Style (Target_Cmd, Style);
      Cmd.Update_Command (Root.Registry, Id, Target_Cmd);
   end Set_Exit_Code_Style;

   function Get_Exit_Codes (Root : Root_Command_Access) return Cmd.Exit_Code_Entry_Array is
      Root_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return Sorted_Exit_Codes (Root_Cmd);
   end Get_Exit_Codes;

   function Get_Exit_Codes
     (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id) return Cmd.Exit_Code_Entry_Array
   is
      Target_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Id);
   begin
      return Sorted_Exit_Codes (Target_Cmd);
   end Get_Exit_Codes;

   ---------------------------------------------------------------------------
   --  Usage Examples  @relation(FUNC-HELP-019)
   ---------------------------------------------------------------------------

   function Example_Count (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id) return Natural is
      Result : Natural := 0;
   begin
      for I in 1 .. Natural (Command_Example_Vectors.Length (Root.Examples)) loop
         declare
            E : constant Command_Example := Command_Example_Vectors.Element (Root.Examples, I);
         begin
            if E.Command_Id = Cmd.Command_Id_Extended (Id) then
               Result := Result + 1;
            end if;
         end;
      end loop;
      return Result;
   end Example_Count;

   function Example_At
     (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Position : Positive)
      return Aclida.CLI.Help.Example_Entry
   is
      Seen  : Natural := 0;
      Found : Natural := 0;
   begin
      --  Found is the storage index of the Position-th entry of Id; the
      --  precondition Position <= Example_Count (Root, Id) guarantees it is set.
      for I in 1 .. Natural (Command_Example_Vectors.Length (Root.Examples)) loop
         declare
            E : constant Command_Example := Command_Example_Vectors.Element (Root.Examples, I);
         begin
            if E.Command_Id = Cmd.Command_Id_Extended (Id) then
               Seen := Seen + 1;
               if Seen = Position then
                  Found := I;
                  exit;
               end if;
            end if;
         end;
      end loop;
      return Command_Example_Vectors.Element (Root.Examples, Found).Example;
   end Example_At;

   procedure Add_Example
     (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Example : Aclida.CLI.Help.Example_Entry) is
   begin
      Command_Example_Vectors.Append (Root.Examples, (Command_Id => Cmd.Command_Id_Extended (Id), Example => Example));
   end Add_Example;

   procedure Add_Example (Root : Root_Command_Access; Example : Aclida.CLI.Help.Example_Entry) is
   begin
      Add_Example (Root, Root.Root_Id, Example);
   end Add_Example;

   ---------------------------------------------------------------------------
   --  Documentation Facts (FUNC-DOCF-001..004, ADR-0035)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-DOCF-001)
   procedure Set_License
     (Root       : Root_Command_Access;
      Name       : Aclida.UTF_8.UTF_8_String;
      Identifier : Aclida.UTF_8.UTF_8_String := "";
      Url        : Aclida.UTF_8.UTF_8_String := "") is
   begin
      Ser.Set_License_Name (Root.Info_Docs, Name);
      Ser.Set_License_Identifier (Root.Info_Docs, Identifier);
      Ser.Set_License_Url (Root.Info_Docs, Url);
   end Set_License;

   --  @relation(FUNC-DOCF-001)
   procedure Set_Contact
     (Root  : Root_Command_Access;
      Name  : Aclida.UTF_8.UTF_8_String := "";
      Url   : Aclida.UTF_8.UTF_8_String := "";
      Email : Aclida.UTF_8.UTF_8_String := "") is
   begin
      Ser.Set_Contact_Name (Root.Info_Docs, Name);
      Ser.Set_Contact_Url (Root.Info_Docs, Url);
      Ser.Set_Contact_Email (Root.Info_Docs, Email);
   end Set_Contact;

   --  @relation(FUNC-DOCF-002)
   procedure Set_Man_Section (Root : Root_Command_Access; Section : Man_Section) is
   begin
      Root.Info_Docs.Man_Section := Section;
   end Set_Man_Section;

   procedure Set_Man_Title (Root : Root_Command_Access; Title : Aclida.UTF_8.UTF_8_String) is
   begin
      Ser.Set_Man_Title (Root.Info_Docs, Title);
   end Set_Man_Title;

   procedure Set_Man_Source (Root : Root_Command_Access; Source : Aclida.UTF_8.UTF_8_String) is
   begin
      Ser.Set_Man_Source (Root.Info_Docs, Source);
   end Set_Man_Source;

   procedure Set_Man_Manual (Root : Root_Command_Access; Manual : Aclida.UTF_8.UTF_8_String) is
   begin
      Ser.Set_Man_Manual (Root.Info_Docs, Manual);
   end Set_Man_Manual;

   --  A per-command fact of Kind.
   function Make_Doc_Fact
     (Command_Id : Cmd.Command_Id;
      Kind       : Ser.Doc_Fact_Kind;
      Text       : Aclida.UTF_8.UTF_8_String;
      Detail     : Aclida.UTF_8.UTF_8_String;
      Section    : Natural) return Ser.Doc_Fact_Entry
   is
      Fact : Ser.Doc_Fact_Entry := (Command_Id => Command_Id, Kind => Kind, Texts => <>, Section => Section);
   begin
      Ser.Set_Text (Fact, Text);
      Ser.Set_Detail (Fact, Detail);
      return Fact;
   end Make_Doc_Fact;

   --  Append a per-command fact; a single-valued kind (bugs, history)
   --  replaces the command's previous one.  @relation(FUNC-DOCF-003)
   procedure Store_Doc_Fact (Root : Root_Command_Access; Fact : Ser.Doc_Fact_Entry) is
      use type Ser.Doc_Fact_Kind;
   begin
      if Fact.Kind = Ser.Fact_Bugs or else Fact.Kind = Ser.Fact_History then
         for I in 1 .. Natural (Ser.Doc_Fact_Feed_Vectors.Length (Root.Doc_Facts)) loop
            declare
               Stored : constant Ser.Doc_Fact_Entry := Ser.Doc_Fact_Feed_Vectors.Element (Root.Doc_Facts, I);
            begin
               if Stored.Command_Id = Fact.Command_Id and then Stored.Kind = Fact.Kind then
                  Ser.Doc_Fact_Feed_Vectors.Replace_Element (Root.Doc_Facts, I, Fact);
                  return;
               end if;
            end;
         end loop;
      end if;
      Ser.Doc_Fact_Feed_Vectors.Append (Root.Doc_Facts, Fact);
   end Store_Doc_Fact;

   procedure Add_See_Also
     (Root       : Root_Command_Access;
      Command_Id : Cmd.Command_Id;
      Name       : Aclida.UTF_8.UTF_8_String;
      Section    : See_Also_Section := 0) is
   begin
      Store_Doc_Fact (Root, Make_Doc_Fact (Command_Id, Ser.Fact_See_Also, Name, "", Section));
   end Add_See_Also;

   procedure Add_File
     (Root        : Root_Command_Access;
      Command_Id  : Cmd.Command_Id;
      Path        : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String := "") is
   begin
      Store_Doc_Fact (Root, Make_Doc_Fact (Command_Id, Ser.Fact_File, Path, Description, 0));
   end Add_File;

   procedure Add_Standard (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Text : Aclida.UTF_8.UTF_8_String) is
   begin
      Store_Doc_Fact (Root, Make_Doc_Fact (Command_Id, Ser.Fact_Standard, Text, "", 0));
   end Add_Standard;

   procedure Set_Bugs (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Text : Aclida.UTF_8.UTF_8_String) is
   begin
      Store_Doc_Fact (Root, Make_Doc_Fact (Command_Id, Ser.Fact_Bugs, Text, "", 0));
   end Set_Bugs;

   procedure Set_History (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Text : Aclida.UTF_8.UTF_8_String) is
   begin
      Store_Doc_Fact (Root, Make_Doc_Fact (Command_Id, Ser.Fact_History, Text, "", 0));
   end Set_History;

   procedure Add_Custom_Section
     (Root       : Root_Command_Access;
      Command_Id : Cmd.Command_Id;
      Title      : Aclida.UTF_8.UTF_8_String;
      Content    : Aclida.UTF_8.UTF_8_String) is
   begin
      Store_Doc_Fact (Root, Make_Doc_Fact (Command_Id, Ser.Fact_Custom_Section, Title, Content, 0));
   end Add_Custom_Section;

   ---------------------------------------------------------------------------
   --  Recursive Help Flag Addition
   ---------------------------------------------------------------------------

   procedure Add_Builtin_Help_Arg_Recursive (Root : Root_Command_Access; Command_Id : Cmd.Command_Id) is

      The_Command : Cmd.Command := Cmd.Get_Command (Root.Registry, Command_Id);

      --  The short spelling resolved for THIS command's level (follow-up D
      --  review): a child's -h never moves an ancestor's built-in help.
      Help_Short : constant Aclida.CLI.Short_Names.Optional_Short_Name := Builtin_Help_Short_Name (Root, Command_Id);

      --  Position of this pass's own built-in help definition in Options (0 =
      --  absent), remembered in the private Builtin_Surface index array so no
      --  public Option_Def field can be forged by an application.
      Help_Index : constant Natural := Root.Builtins.Help_Def_Index (Command_Id);
   begin
      if Help_Index = 0 or else Help_Index > Cmd.Option_Definition_Count (The_Command) then
         declare
            D : constant Par.Option_Def := Par.Def_Flag (Help_Short, "help", "Display this help message and exit");
         begin
            Cmd.Add_Option (The_Command, D);
         end;
         Root.Builtins.Help_Def_Index (Command_Id) := Cmd.Option_Definition_Count (The_Command);
         Cmd.Update_Command (Root.Registry, Command_Id, The_Command);
      elsif Cmd.Get_Option_Definition (The_Command, Help_Index).Short_Name /= Help_Short then
         --  The spelling changed since the definition was written: update it
         --  in place so the help row, the IR dump and completion stay in step
         --  with the parser, without registering a second definition.
         declare
            D : Par.Option_Def := Cmd.Get_Option_Definition (The_Command, Help_Index);
         begin
            D.Short_Name := Help_Short;
            Cmd.Replace_Option_Definition (The_Command, Help_Index, D);
         end;
         Cmd.Update_Command (Root.Registry, Command_Id, The_Command);
      end if;

      --  Recursively process all subcommands
      for I in 1 .. Cmd.Subcommand_Count (The_Command) loop
         declare
            Sub_Id : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Command, I);
         begin
            Add_Builtin_Help_Arg_Recursive (Root, Sub_Id);
         end;
      end loop;
   end Add_Builtin_Help_Arg_Recursive;

   ---------------------------------------------------------------------------
   --  Built-in Handlers
   ---------------------------------------------------------------------------

   --  Internal: emit a declared topic's long description raw to stdout.
   --  The single dispatch-bypass surface, shared by Run (REQ-TOPIC-004)
   --  and the built-in help routing (REQ-TOPIC-007).  "Raw" (REQ-TOPIC-004):
   --  the author-supplied text, unmodified — no word-wrap, no Help IR
   --  builder, no usage/options rendering; no trailing newline beyond what
   --  the description itself provides.  @relation(REQ-TOPIC-004)
   procedure Emit_Topic_Description (Root : Root_Command_Access; Topic_Id : Cmd.Command_Id) is
      Topic_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Topic_Id);
   begin
      Term.Emit (Active_Stdout.all, Term.Plain (Cmd.Get_Long_Description (Topic_Cmd)));
   end Emit_Topic_Description;

   --  One command-line token of a bound argument: the option word (No_Loc
   --  for a positional) and one value (No_Loc for a flag).
   type Arg_Location is record
      Word  : Source_Loc := Aclida.CLI.Parsing.No_Loc;
      Value : Source_Loc := Aclida.CLI.Parsing.No_Loc;
   end record;

   package Arg_Location_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Arg_Location);

   --  Per Custom_Args index, the tokens of the current run in command-line
   --  order, and whether a value failed conversion (KI-023: no arity error
   --  follows it).  Reset by Run_With_Argv.  @relation(FUNC-DIAG-009)
   Run_Locations         : array (1 .. Max_Custom_Args) of Arg_Location_Vectors.Vector;
   Run_Conversion_Failed : array (1 .. Max_Custom_Args) of Boolean := [others => False];

   function Index_Of (Root_Cmd : Root_Command_Access; Handle : Args.Nullable_Argument_Access) return Natural is
   begin
      for J in 1 .. Root_Cmd.Custom_Args.Count loop
         if Root_Cmd.Custom_Args.Args (J).Arg = Handle then
            return J;
         end if;
      end loop;
      return 0;
   end Index_Of;

   --  Argv location of the word Index of the built-in help command (the
   --  Index-th value of its captured path argument).
   function Help_Word_Loc (Index : Positive) return Source_Loc
   with
     Pre =>
       Index_Of (Current_Root, Running_Builtins.Help_Command_Path_Arg) > 0
       and then Index
                <= Natural (Run_Locations (Index_Of (Current_Root, Running_Builtins.Help_Command_Path_Arg)).Length);

   --  A built-in handler failure: one span-less error diagnostic on stderr,
   --  exit code 1 (unchanged).  @relation(FUNC-DIAG-010)
   procedure Builtin_Failure (Context : in out Ctx.Execution_Context; D : Diag.Diagnostic) is
   begin
      Emit_Diagnostic (D);
      Ctx.Set_Exit_Code (Context, 1);
   end Builtin_Failure;

   --  A missing argument of a built-in shortcut command, with its usage form.
   function Shortcut_Usage_Error (Message : Translated_Text; Form : String) return Diag.Diagnostic is
      D : Diag.Diagnostic := Diag.Error ("missing-argument", Message);
   begin
      Diag.Add_Help
        (D,
         I18n_Calls.Tr_Text
           (Msgid   => "use the form '{0}'",
            Ctxt    => "help",
            Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Form))],
            Default => Aclida.CLI.Text_Seam.Message_Text_Of ("use the form '" & Form & "'")));
      return D;
   end Shortcut_Usage_Error;

   --  A provider failure: the provider's (already translated) message is a note.
   function Shortcut_Failure (Message : Translated_Text; Reason : String_Type) return Diag.Diagnostic is
      D : Diag.Diagnostic := Diag.Error ("shortcut-error", Message);
   begin
      Diag.Add_Note (D, Aclida.CLI.String_Type_Text.Message_Text_Of (Reason));
      return D;
   end Shortcut_Failure;

   procedure Handle_Help (Context : in out Ctx.Execution_Context) is

      Path_Values : constant Aclida.Containers.String_Vectors.Vector :=
        Args.Get_Values (Running_Builtins.Help_Command_Path_Arg);
      Arg_Count   : constant Natural := Natural (Aclida.Containers.String_Vectors.Length (Path_Values));
   begin
      if Arg_Count = 0 then
         --  No arguments: show root help
         Term.Emit
           (Active_Stdout.all, Term.Plain (Aclida.CLI.String_Type_Text.Message_Text_Of (Generate_Help (Current_Root))));
      else
         --  Resolve command path from positional arguments
         declare
            Current_Id : Cmd.Command_Id := Current_Root.Root_Id;
            Path       : Cmd.Command_Path (Cmd.Max_Path_Depth);
            Found      : Boolean := True;
         begin
            --  Start path with root
            Cmd.Path_Vectors.Append (Path, Current_Id);

            --  Walk through arguments to resolve command path
            for I in 1 .. Arg_Count loop
               declare
                  Arg_Value : constant String_Type :=
                    To_String_Type (Aclida.Containers.String_Vectors.Element (Path_Values, I));
                  Sub_Id    : Cmd.Command_Id_Extended;
               begin
                  if Length (Arg_Value) > 0 then
                     --  Look for subcommand with this name
                     Sub_Id :=
                       Aclida.CLI.Command_Lookup.Find_Subcommand_Text
                         (Current_Root.Registry, Current_Id, Aclida.CLI.String_Type_Text.Message_Text_Of (Arg_Value));

                     if Sub_Id = Cmd.No_Command then
                        --  Unknown command: the same diagnostic as the run's,
                        --  on the word of the help command (a usage error).
                        --  @relation(FUNC-DIAG-008)
                        declare
                           Available   : constant Aclida.Containers.String_Vectors.Vector :=
                             Collect_Subcommand_Names (Current_Root.Registry, Current_Id);
                           Suggestions : constant Sug.Suggestion_Array :=
                             Sug.Suggest_Command
                               (Aclida.CLI.String_Type_Text.To_UTF_8_Text (Arg_Value),
                                Available,
                                Get_Suggestion_Policy (Current_Root));
                           D           : Diag.Diagnostic :=
                             Diag.Error
                               ("unknown-command",
                                I18n_Calls.Tr_Text
                                  (Msgid   => "unknown command '{0}'",
                                   Ctxt    => "error",
                                   Params  =>
                                     [1 =>
                                        I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Arg_Value))],
                                   Default =>
                                     Aclida.CLI.String_Type_Text.Message_Text_Of
                                       (To_String_Type ("unknown command ") & Quoted (Arg_Value))));
                        begin
                           Diag.Add_Span (D, Span_Of (Help_Word_Loc (I)));
                           Add_Suggestions (D, Suggestions, Command_Suggestion);
                           Ctx.Report (Context, D);
                        end;
                        Found := False;
                        exit;
                     else
                        Current_Id := Sub_Id;
                        Cmd.Path_Vectors.Append (Path, Current_Id);

                        --  REQ-TOPIC-007: a resolved topic name routes to the
                        --  same raw-emission bypass as direct dispatch — the
                        --  Help IR builder is never re-entered for a topic.
                        --  Exit code untouched: the built-in help command is
                        --  itself deemed successful (@relation(REQ-TOPIC-004)).
                        if Cmd.Is_Topic_Mode (Cmd.Get_Command (Current_Root.Registry, Sub_Id)) then
                           Emit_Topic_Description (Current_Root, Sub_Id);
                           return;
                        end if;
                     end if;
                  end if;
               end;
            end loop;

            if Found then
               --  Generate help for the resolved command with full path
               Term.Emit
                 (Active_Stdout.all,
                  Term.Plain
                    (Aclida.CLI.String_Type_Text.Message_Text_Of (Generate_Help (Current_Root, Current_Id, Path))));
            end if;
         end;
      end if;
   end Handle_Help;

   procedure Handle_Version (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      declare
         Ver      : constant Aclida.UTF_8.UTF_8_String := Get_Version (Current_Root);
         App_Name : constant String_Type := Get_Name (Current_Root);
      begin
         if Ver'Length > 0 then
            Term.Emit_Line
              (Active_Stdout.all, Term.Plain (Aclida.CLI.String_Type_Text.Message_Text_Of (App_Name) & " " & Ver));
         else
            --  §4.6.I: "{0} (no version set)" (ctxt info), D4 identity.
            Term.Emit_Line
              (Active_Stdout.all,
               Term.Plain
                 (I18n_Calls.Tr_Template
                    (Msgid   => "{0} (no version set)",
                     Ctxt    => "info",
                     Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (App_Name))],
                     Default =>
                       Aclida.CLI.String_Type_Text.Message_Text_Of (App_Name & To_String_Type (" (no version set)")))));
         end if;
      end;
   end Handle_Version;

   procedure Handle_Shortcut_Add (Context : in out Ctx.Execution_Context) is
      package Shr renames Aclida.CLI.Shortcuts;
      --  The captured handle is set with the tree (Pre of this handler).
      Values : constant Aclida.Containers.String_Vectors.Vector :=
        Args.Get_Values (Running_Builtins.Shortcut_Add_Args_Arg);
      Count  : constant Natural := Natural (Aclida.Containers.String_Vectors.Length (Values));
   begin
      --  I18N-LOCALIZATION (§4.6.I sweep, ctxt "error"/"info", D4
      --  identity): the built-in shortcut handler diagnostics route
      --  through the seam; identity keeps today's bytes.
      if Count < 2 then
         Builtin_Failure
           (Context,
            Shortcut_Usage_Error
              (I18n_Calls.Tr_Text
                 (Msgid   => "a token and an expansion are required",
                  Ctxt    => "error",
                  Params  => [],
                  Default => "a token and an expansion are required"),
               "shortcut add <token> <expansion...>"));
         return;
      end if;
      declare
         Tok : constant String_Type := To_String_Type (Aclida.Containers.String_Vectors.Element (Values, 1));
         Exp : Shr.Token_Vector := Shr.Empty_Tokens;
         R   : Shr.Result_Type;
      begin
         for I in 2 .. Count loop
            --  frontière U5c: String_Type to UTF-8 (ADR-0045 A9).
            Shr.Append
              (Exp, Aclida.CLI.Text_Seam.Message_Text_Of (Aclida.Containers.String_Vectors.Element (Values, I)));
         end loop;
         Running_Builtins.Shortcut_Provider.all.Add (Aclida.CLI.String_Type_Text.Message_Text_Of (Tok), Exp, R);
         if Shr.Is_Failure (R) then
            --  The provider's (already seam-translated) message travels
            --  AS-IS as the parameter (single consultation per layer).
            Builtin_Failure
              (Context,
               Shortcut_Failure
                 (I18n_Calls.Tr_Text
                    (Msgid   => "cannot add the shortcut '{0}'",
                     Ctxt    => "error",
                     Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Tok))],
                     Default =>
                       Aclida.CLI.String_Type_Text.Message_Text_Of
                         (To_String_Type ("cannot add the shortcut ") & Quoted (Tok))),
                  To_String_Type (Aclida.Errors.Get_Message (Shr.Get_Error (R)))));
         else
            Term.Emit_Line
              (Active_Stdout.all,
               Term.Plain
                 (I18n_Calls.Tr_Template
                    (Msgid   => "Shortcut '{0}' registered.",
                     Ctxt    => "info",
                     Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Tok))],
                     Default =>
                       Aclida.CLI.String_Type_Text.Message_Text_Of
                         (To_String_Type ("Shortcut '") & Tok & To_String_Type ("' registered.")))));
         end if;
      end;
   end Handle_Shortcut_Add;

   procedure Handle_Shortcut_Remove (Context : in out Ctx.Execution_Context) is
      package Shr renames Aclida.CLI.Shortcuts;
      --  The captured handle is set with the tree (Pre of this handler).
      Values : constant Aclida.Containers.String_Vectors.Vector :=
        Args.Get_Values (Running_Builtins.Shortcut_Remove_Token_Arg);
      Count  : constant Natural := Natural (Aclida.Containers.String_Vectors.Length (Values));
   begin
      if Count = 0 then
         Builtin_Failure
           (Context,
            Shortcut_Usage_Error
              (I18n_Calls.Tr_Text
                 (Msgid => "a token is required", Ctxt => "error", Params => [], Default => "a token is required"),
               "shortcut remove <token>"));
         return;
      end if;
      declare
         Tok : constant String_Type := To_String_Type (Aclida.Containers.String_Vectors.Element (Values, 1));
         R   : Shr.Result_Type;
      begin
         Running_Builtins.Shortcut_Provider.all.Remove (Aclida.CLI.String_Type_Text.Message_Text_Of (Tok), R);
         if Shr.Is_Failure (R) then
            Builtin_Failure
              (Context,
               Shortcut_Failure
                 (I18n_Calls.Tr_Text
                    (Msgid   => "cannot remove the shortcut '{0}'",
                     Ctxt    => "error",
                     Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Tok))],
                     Default =>
                       Aclida.CLI.String_Type_Text.Message_Text_Of
                         (To_String_Type ("cannot remove the shortcut ") & Quoted (Tok))),
                  To_String_Type (Aclida.Errors.Get_Message (Shr.Get_Error (R)))));
         else
            Term.Emit_Line
              (Active_Stdout.all,
               Term.Plain
                 (I18n_Calls.Tr_Template
                    (Msgid   => "Shortcut '{0}' removed.",
                     Ctxt    => "info",
                     Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Tok))],
                     Default =>
                       Aclida.CLI.String_Type_Text.Message_Text_Of
                         (To_String_Type ("Shortcut '") & Tok & To_String_Type ("' removed.")))));
         end if;
      end;
   end Handle_Shortcut_Remove;

   procedure Handle_Shortcut_List (Context : in out Ctx.Execution_Context) is
      package Shr renames Aclida.CLI.Shortcuts;
   begin
      declare
         Prov_Count : constant Natural := Natural (Shortcut_Provider_Vectors.Length (Current_Root.Shortcut_Providers));

         type List_Row is record
            Row_Token         : String_Type := Empty_String;
            Row_Expansion     : Shr.Token_Vector := Shr.Empty_Tokens;
            Row_Provider_Name : String_Type := Empty_String;
         end record;

         Max_Rows  : constant Positive := 1024;
         Rows      : array (1 .. Max_Rows) of List_Row;
         Row_Count : Natural := 0;

         Show_Suffix : constant Boolean := Prov_Count > 1;
      begin
         for P in 1 .. Prov_Count loop
            declare
               H           : constant Shortcut_Provider_Handle :=
                 Shortcut_Provider_Vectors.Element (Current_Root.Shortcut_Providers, P);
               E           : Shr.Entries := Shr.Empty_Entries;
               Pn          : String_Type := Empty_String;
               Pn_Text     : SPC.Callback_Text;
               Raised      : Boolean := False;
               Exc_Name    : SPC.Callback_Text;
               Exc_Message : SPC.Callback_Text;
            begin
               --  A provider that raised is an error of the handler (errors as values,
               --  ADR-0042 layer 7): the listing stops and the exit code is 3.
               SPC.Try_List (H.Ptr, E, Raised, Exc_Name, Exc_Message);
               if Raised then
                  Ctx.Record_Failure
                    (Context,
                     Aclida.CLI.String_Type_Text.Message_Text_Of
                       (Shortcut_Provider_Raised_Message
                          (To_String_Type (SPC.Value (Exc_Name)), To_String_Type (SPC.Value (Exc_Message)))),
                     Integer (Exit_Internal));
                  return;
               end if;
               SPC.Try_Name (H.Ptr, Pn_Text, Raised, Exc_Name, Exc_Message);
               if Raised then
                  Ctx.Record_Failure
                    (Context,
                     Aclida.CLI.String_Type_Text.Message_Text_Of
                       (Shortcut_Provider_Raised_Message
                          (To_String_Type (SPC.Value (Exc_Name)), To_String_Type (SPC.Value (Exc_Message)))),
                     Integer (Exit_Internal));
                  return;
               end if;
               Pn := To_String_Type (SPC.Value (Pn_Text));
               for I in 1 .. Shr.Length (E) loop
                  exit when Row_Count >= Max_Rows;
                  Row_Count := Row_Count + 1;
                  Rows (Row_Count) :=
                    (Row_Token         => To_String_Type (Shr.Token (E, I)),
                     Row_Expansion     => Shr.Expansion (E, I),
                     Row_Provider_Name => Pn);
               end loop;
            end;
         end loop;

         --  Insertion sort by Token ascending; Row_Count bounded.
         for I in 2 .. Row_Count loop
            declare
               Key : constant List_Row := Rows (I);
               J   : Integer := I - 1;
            begin
               while J >= 1 and then Rows (J).Row_Token > Key.Row_Token loop
                  Rows (J + 1) := Rows (J);
                  J := J - 1;
               end loop;
               Rows (J + 1) := Key;
            end;
         end loop;

         for I in 1 .. Row_Count loop
            declare
               Line : String_Type := Rows (I).Row_Token & To_String_Type ("  ");
               Exp  : constant Shr.Token_Vector := Rows (I).Row_Expansion;
            begin
               for M in 1 .. Shr.Length (Exp) loop
                  if M > 1 then
                     Line := Line & To_String_Type (" ");
                  end if;
                  Line := Line & To_String_Type (Shr.Element (Exp, M));
               end loop;
               if Show_Suffix then
                  --  §4.6.I sweep: the provider-name suffix is routed; the
                  --  two-space column separator stays structural.
                  Line :=
                    Line
                    & To_String_Type ("  ")
                    & String_Types.To_String_Type
                        (I18n_Calls.Tr_Template
                           (Msgid   => "(from {0})",
                            Ctxt    => "info",
                            Params  =>
                              [1 =>
                                 I18n_Calls.To_Param
                                   (Aclida.CLI.String_Type_Text.Message_Text_Of (Rows (I).Row_Provider_Name))],
                            Default =>
                              Aclida.CLI.String_Type_Text.Message_Text_Of
                                (To_String_Type ("(from ") & Rows (I).Row_Provider_Name & To_String_Type (")"))));
               end if;
               Term.Emit_Line (Active_Stdout.all, Term.Plain (Aclida.CLI.String_Type_Text.Message_Text_Of (Line)));
            end;
         end loop;
      end;
   end Handle_Shortcut_List;

   ---------------------------------------------------------------------------
   --  Built-in Subcommand Creation
   ---------------------------------------------------------------------------

   --  Claims one built-in slot, once per root: its Pre keeps the built-in
   --  count within BUILTIN_DECLARATIONS (llr_8_parse.43, KI-048 P7e-15a).
   procedure Add_Builtin_Help_Subcommand (Root : Root_Command_Access)
   with
     Pre  => not Root.Builtins.Help_Installed and then Built_In_Slots (Root) + 1 <= BUILTIN_DECLARATIONS,
     Post => Root.Builtins.Help_Installed
   is
      Help_Cmd : Cmd.Command := Cmd.Make_Direct_Command ("help", "Display help for a command");
      Child_Id : Cmd.Command_Id;
   begin
      --  Set long description for the help command
      Cmd.Set_Long_Description (Help_Cmd, "Display help information for any command.");

      --  Add the help subcommand to root
      Cmd.Add_Subcommand (Registry => Root.Registry, Parent_Id => Root.Root_Id, Cmd => Help_Cmd, Child_Id => Child_Id);
      Root.Builtins.Help_Id := Cmd.Command_Id_Extended (Child_Id);

      --  Usage examples, spelled with the program's name (FUNC-HELP-019).
      declare
         App : constant String_Type := Get_Name (Root);

         procedure Example (Description : String; Arguments : String) is
         begin
            Add_Example
              (Root,
               Child_Id,
               Aclida.CLI.Help.Make_Example
                 (Description, Aclida.CLI.String_Type_Text.Message_Text_Of (App) & Arguments));
         end Example;
      begin
         Example ("Show the help of the program", " help");
         Example ("Show the help of a command", " help COMMAND");
         Example ("Show the help of a nested command", " help COMMAND SUBCOMMAND");
      end;

      --  Register handler
      Exec.Attach_Handler (Root.Engine, Child_Id, Handle_Help'Access);

      --  Register captured variadic command-path argument for the built-in handler.
      Root.Builtins.Help_Command_Path_Arg :=
        String_Args.Create_Argument
          (Name => "command", Description => "Command path to show help for", Arity_In => Ari.Any_Count);

      --  One built-in slot, claimed once: the Pre keeps the built-in count
      --  within BUILTIN_DECLARATIONS (llr_8_parse.43, KI-048 P7e-15a).
      Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
      Root.Custom_Args.Args (Root.Custom_Args.Count) :=
        (Arg => Root.Builtins.Help_Command_Path_Arg, Command_Id => Cmd.Command_Id_Extended (Child_Id));
      Root.Builtins.Help_Installed := True;
   end Add_Builtin_Help_Subcommand;

   procedure Add_Builtin_Version_Subcommand (Root : Root_Command_Access) is
      Version_Cmd : Cmd.Command := Cmd.Make_Direct_Command ("version", "Display version information");
      Child_Id    : Cmd.Command_Id;
   begin
      --  Add the version subcommand to root
      Cmd.Add_Subcommand
        (Registry => Root.Registry, Parent_Id => Root.Root_Id, Cmd => Version_Cmd, Child_Id => Child_Id);

      --  Register handler
      Exec.Attach_Handler (Root.Engine, Child_Id, Handle_Version'Access);

      --  Store the ID for future reference
      Root.Builtins.Version_Id := Child_Id;
   end Add_Builtin_Version_Subcommand;

   ---------------------------------------------------------------------------
   --  Command Path Utilities
   ---------------------------------------------------------------------------

   function Get_Path_String (Root_Cmd : Root_Command_Access; Path : Cmd.Command_Path) return String_Type is
      Result   : String_Type := Empty_String;
      Path_Len : constant Natural := Cmd.Path_Length (Path);
   begin
      for I in 1 .. Path_Len loop
         declare
            Cmd_Id  : constant Cmd.Command_Id := Cmd.Path_Element (Path, I);
            The_Cmd : constant Cmd.Command := Cmd.Get_Command (Root_Cmd.Registry, Cmd_Id);
         begin
            if I > 1 then
               Result := Result & To_String_Type (" ");
            end if;
            Result := Result & Cmd.Get_Name (The_Cmd);
         end;
      end loop;

      return Result;
   end Get_Path_String;

   function Get_Path_String (Root_Cmd : Root_Command_Access; Context : Ctx.Execution_Context) return String_Type is
   begin
      return Get_Path_String (Root_Cmd, Ctx.Get_Command_Path (Context));
   end Get_Path_String;

   ---------------------------------------------------------------------------
   --  Help Generation
   --  Generate_Help_Internal was deleted as part of HELP-PIPELINE-REDESIGN.
   --  Public overloads are thin wrappers over Help.Builder + Help.Renderer.
   ---------------------------------------------------------------------------

   --  String_Type overloads (new pipeline — thin wrappers)

   --  One factored pipeline for every Generate_Help overload: build into an
   --  owning handle, activate the I18n seam, render, and release the heap IR
   --  on every path — normal and exceptional (build, Activate, render, or an
   --  application section renderer that raises).  The original exception
   --  propagates unchanged after the release, and Free is idempotent so no
   --  path releases twice (Track 2 / A22, W2-RL2 R1).
   function Generate_Help_Core
     (Root_Cmd   : Root_Command_Access;
      Command_Id : Cmd.Command_Id;
      Path       : Cmd.Command_Path;
      Use_Path   : Boolean;
      Width      : Positive) return String_Type
   is
      Document : Aclida.CLI.Help.Help_Document;
      Result   : String_Type;
   begin
      --  Pipeline-entry seam activation (FUNC-I18N-003): the root's callback
      --  + effective locale become the process-wide active seam *before* the
      --  builder bakes framework literals (section titles, usage prefix,
      --  built-in descriptions) and the annotation templates, so a callback
      --  can rename them (llr_19_config.5, llr_16_i18n.4).  A null Translator
      --  installs the identity mapping: the default output stays
      --  byte-identical (FUNC-I18N-003).
      --  @relation(FUNC-I18N-003) @relation(llr_19_config.5) @relation(llr_16_i18n.4)
      Aclida.CLI.I18n.Activate (Root_Cmd.Translator, Get_Locale (Root_Cmd));
      begin
         Aclida.CLI.Help.Builder.Build_Help_Document
           (Root_Cmd   => Root_Cmd,
            Command_Id => Command_Id,
            Path       => Path,
            Use_Path   => Use_Path,
            Width      => Width,
            Document   => Document);
         Result := String_Types.To_String_Type (Aclida.CLI.Help.Renderer.Render (Document, Root_Cmd));
      exception
         when others =>
            Aclida.CLI.Help.Free (Document);
            raise;
      end;
      Aclida.CLI.Help.Free (Document);
      return Result;
   end Generate_Help_Core;

   function Generate_Help
     (Root_Cmd : Root_Command_Access; Width : Positive := Aclida.Defaults.Resolved_Terminal_Width) return String_Type is
   begin
      return
        Generate_Help_Core
          (Root_Cmd   => Root_Cmd,
           Command_Id => Root_Cmd.Root_Id,
           Path       => Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth),
           Use_Path   => False,
           Width      => Width);
   end Generate_Help;

   function Generate_Help
     (Root_Cmd   : Root_Command_Access;
      Command_Id : Cmd.Command_Id;
      Width      : Positive := Aclida.Defaults.Resolved_Terminal_Width) return String_Type is
   begin
      return
        Generate_Help_Core
          (Root_Cmd   => Root_Cmd,
           Command_Id => Command_Id,
           Path       => Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth),
           Use_Path   => False,
           Width      => Width);
   end Generate_Help;

   function Generate_Help
     (Root_Cmd   : Root_Command_Access;
      Command_Id : Cmd.Command_Id;
      Path       : Cmd.Command_Path;
      Width      : Positive := Aclida.Defaults.Resolved_Terminal_Width) return String_Type is
   begin
      return
        Generate_Help_Core
          (Root_Cmd => Root_Cmd, Command_Id => Command_Id, Path => Path, Use_Path => True, Width => Width);
   end Generate_Help;

   ---------------------------------------------------------------------------
   --  Section-Level Customization API (FUNC-HELP-004)
   ---------------------------------------------------------------------------

   procedure Set_Section_Order (Root : Root_Command_Access; Order : Section_Order_Array) is
   begin
      Root.Section_Order.Set := True;
      Root.Section_Order.Length := Order'Length;
      for I in Order'Range loop
         Root.Section_Order.Order (I - Order'First + 1) := Order (I);
      end loop;
   end Set_Section_Order;

   procedure Hide_Section (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind) is
   begin
      if Kind = Aclida.CLI.Help.Section_Usage or else Kind = Aclida.CLI.Help.Section_Header then
         return;
      end if;

      Root.Hidden_Sections (Kind) := True;
   end Hide_Section;

   procedure Show_Section (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind) is
   begin
      Root.Hidden_Sections (Kind) := False;
   end Show_Section;

   procedure Set_Section_Renderer
     (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind; Renderer : Aclida.CLI.Help.Renderer_Func) is
   begin
      Root.Section_Renderers (Kind) := Renderer;
   end Set_Section_Renderer;

   procedure Clear_Section_Renderer (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind) is
   begin
      Root.Section_Renderers (Kind) := null;
   end Clear_Section_Renderer;

   function Get_Section_Renderer
     (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind) return Aclida.CLI.Help.Renderer_Func is
   begin
      return Root.Section_Renderers (Kind);
   end Get_Section_Renderer;

   function Has_Section_Order (Root : Root_Command_Access) return Boolean is
   begin
      return Root.Section_Order.Set;
   end Has_Section_Order;

   function Get_Section_Order_Array (Root : Root_Command_Access) return Section_Order_Array is
      Len    : constant Natural := Root.Section_Order.Length;
      Result : Section_Order_Array (1 .. Len);
   begin
      for I in 1 .. Len loop
         Result (I) := Root.Section_Order.Order (I);
      end loop;
      return Result;
   end Get_Section_Order_Array;

   function Is_Section_Hidden (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind) return Boolean is
   begin
      return Root.Hidden_Sections (Kind);
   end Is_Section_Hidden;

   ---------------------------------------------------------------------------
   --  Category Display-Priority API (FUNC-HELP-009)
   ---------------------------------------------------------------------------

   procedure Set_Command_Category_Display_Priority
     (Root : Root_Command_Access; Category : String_Type; Priority : Integer) is
   begin
      Set_Category_Priority (Root.Command_Category_Priorities, Category, Priority);
   end Set_Command_Category_Display_Priority;

   procedure Set_Option_Category_Display_Priority
     (Root : Root_Command_Access; Category : String_Type; Priority : Integer) is
   begin
      Set_Category_Priority (Root.Option_Category_Priorities, Category, Priority);
   end Set_Option_Category_Display_Priority;

   --  @relation(FUNC-HELP-007)
   function Get_Command_Category_Display_Priority (Root : Root_Command_Access; Category : String_Type) return Integer is
   begin
      return Get_Category_Priority (Root.Command_Category_Priorities, Category);
   end Get_Command_Category_Display_Priority;

   --  @relation(FUNC-HELP-007)
   function Get_Option_Category_Display_Priority (Root : Root_Command_Access; Category : String_Type) return Integer is
   begin
      return Get_Category_Priority (Root.Option_Category_Priorities, Category);
   end Get_Option_Category_Display_Priority;

   ---------------------------------------------------------------------------
   --  Custom Argument Iteration (for Help Builder)
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   function Get_Custom_Arg_Count (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id) return Natural
   is
      Target : constant Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Command_Id);
      Count  : Natural := 0;
   begin
      for I in 1 .. Root.Custom_Args.Count loop
         if Root.Custom_Args.Args (I).Command_Id = Target then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Get_Custom_Arg_Count;

   --  Registry slot of the Index-th custom arg registered under Command_Id.
   --  Under the precondition the loop always returns; the fall-through is
   --  unreachable but still yields a valid in-range slot of Command_Id (the
   --  last match seen), so no path returns an invalid value (AoRTE, KI-018).
   --  @relation(FUNC-HELP-001)
   function Custom_Arg_Slot
     (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id; Index : Positive) return Positive
   with
     Pre  => Index <= Get_Custom_Arg_Count (Root, Command_Id),
     Post =>
       Custom_Arg_Slot'Result <= Root.Custom_Args.Count
       and then Root.Custom_Args.Args (Custom_Arg_Slot'Result).Command_Id = Cmd.Command_Id_Extended (Command_Id)
   is
      Target : constant Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Command_Id);
      Count  : Natural := 0;
      Found  : Natural := 0;
   begin
      for I in 1 .. Root.Custom_Args.Count loop
         if Root.Custom_Args.Args (I).Command_Id = Target then
            Count := Count + 1;
            if Count = Index then
               Found := I;
               exit;
            end if;
         end if;
         pragma Loop_Invariant (Count < Index);
      end loop;
      return Positive (Found);
   end Custom_Arg_Slot;

   function Get_Custom_Arg
     (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id; Index : Positive)
      return Args.Argument_Access is
   begin
      return Root.Custom_Args.Args (Custom_Arg_Slot (Root, Command_Id, Index)).Arg;
   end Get_Custom_Arg;

   ---------------------------------------------------------------------------
   --  Options Formatter Configuration (Pass B — §4.7)
   --  @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   --  Structural equality. Predefined "=" cannot be used directly because the
   --  test suite invokes "=" via dotted-prefix without a `use type` clause; an
   --  explicit declaration in the spec resolves visibility.
   --  @relation(FUNC-HELP-004)
   overriding
   function "=" (Left, Right : Options_Format_Config) return Boolean is
   begin
      if Left.Length /= Right.Length then
         return False;
      end if;
      for I in 1 .. Left.Length loop
         if Left.Fields (I).Field /= Right.Fields (I).Field
           or else Left.Fields (I).Placement /= Right.Fields (I).Placement
           or else not String_Types."=" (Left.Fields (I).Separator, Right.Fields (I).Separator)
         then
            return False;
         end if;
      end loop;
      return True;
   end "=";

   --  @relation(FUNC-HELP-004)
   function Default_Options_Format_Config return Options_Format_Config is
      Config : Options_Format_Config;
      K      : Positive := 1;

      procedure Add (F : Option_Field; P : Field_Placement; Sep : String) is
      begin
         Config.Fields (K) := (Field => F, Placement => P, Separator => To_String_Type (Sep));
         K := K + 1;
         Config.Length := Config.Length + 1;
      end Add;

   begin
      --  Left column: short flag, long flag, value placeholder
      Add (Field_Short_Flag, Placement_Left, "");
      Add (Field_Long_Flag, Placement_Left, ", ");
      Add (Field_Value_Placeholder, Placement_Left, " ");
      --  Right column: deprecated first, then description, then remaining annotations.
      Add (Field_Deprecated, Placement_Right, "");
      Add (Field_Description, Placement_Right, "  ");
      Add (Field_Arity, Placement_Right, "  ");
      Add (Field_Default, Placement_Right, "  ");
      Add (Field_Allowed, Placement_Right, "  ");
      Add (Field_Env, Placement_Right, "  ");
      return Config;
   end Default_Options_Format_Config;

   --  @relation(FUNC-HELP-004)
   function Is_Valid_Options_Format_Config (Config : Options_Format_Config) return Boolean is
      Seen        : array (Option_Field) of Boolean := [others => False];
      Has_Left_Id : Boolean := False;
   begin
      --  Rule 1: length bound
      if Config.Length > Max_Option_Field_Specs then
         return False;
      end if;
      --  Length = 0 → treated as "use default" → valid
      if Config.Length = 0 then
         return True;
      end if;
      for I in 1 .. Config.Length loop
         declare
            Spec : constant Option_Field_Spec := Config.Fields (I);
         begin
            --  Rule 4: no duplicates
            if Seen (Spec.Field) then
               return False;
            end if;
            Seen (Spec.Field) := True;
            --  Rule 3: description may only appear on the right or on a new line.
            if Spec.Field = Field_Description
              and then Spec.Placement /= Placement_Right
              and then Spec.Placement /= Placement_New_Line
            then
               return False;
            end if;
            --  Rule 5: only flag/placeholder fields may use Placement_Left
            if Spec.Placement = Placement_Left then
               if Spec.Field = Field_Short_Flag
                 or else Spec.Field = Field_Long_Flag
                 or else Spec.Field = Field_Value_Placeholder
               then
                  Has_Left_Id := True;
               else
                  return False;
               end if;
            end if;
         end;
      end loop;
      --  Rule 2: at least one identifier on the left
      if not Has_Left_Id then
         return False;
      end if;
      return True;
   end Is_Valid_Options_Format_Config;

   --  @relation(FUNC-HELP-004)
   function Set_Options_Format_Config
     (Root : Root_Command_Access; Config : Options_Format_Config) return Aclida.CLI.Types.Validation_Result is
   begin
      if not Is_Valid_Options_Format_Config (Config) then
         return
           Aclida.CLI.Types.Validation_Results.Err (Aclida.CLI.Text_Seam.Make_Error ("invalid Options_Format_Config"));
      end if;

      Root.Opt_Format_Config := Config;
      return Aclida.CLI.Types.Validation_Results.Ok (True);
   end Set_Options_Format_Config;

   --  @relation(FUNC-HELP-004)
   function Get_Options_Format_Config (Root : Root_Command_Access) return Options_Format_Config is
   begin
      if Root.Opt_Format_Config.Length = 0 then
         return Default_Options_Format_Config;
      end if;
      return Root.Opt_Format_Config;
   end Get_Options_Format_Config;

   ---------------------------------------------------------------------------
   --  Help layout, help palette and suggestion policy
   --  (llr_19_config.3 / .8 / .13)
   ---------------------------------------------------------------------------

   procedure Set_Help_Layout (Root : Root_Command_Access; Layout : Aclida.CLI.Help.Help_Layout) is
   begin
      Root.Help_Layout_Setting := Layout;
   end Set_Help_Layout;

   function Get_Help_Layout (Root : Root_Command_Access) return Aclida.CLI.Help.Help_Layout is
   begin
      return Root.Help_Layout_Setting;
   end Get_Help_Layout;

   procedure Set_Help_Styles (Root : Root_Command_Access; Styles : Aclida.CLI.Help.Help_Styles) is
   begin
      Root.Help_Style_Palette := Styles;
   end Set_Help_Styles;

   function Get_Help_Styles (Root : Root_Command_Access) return Aclida.CLI.Help.Help_Styles is
   begin
      return Root.Help_Style_Palette;
   end Get_Help_Styles;

   procedure Set_Suggestion_Policy (Root : Root_Command_Access; Policy : Aclida.CLI.Suggestions.Suggestion_Policy) is
   begin
      Root.Suggestion_Settings := Policy;
   end Set_Suggestion_Policy;

   function Get_Suggestion_Policy (Root : Root_Command_Access) return Aclida.CLI.Suggestions.Suggestion_Policy is
   begin
      return Root.Suggestion_Settings;
   end Get_Suggestion_Policy;

   ---------------------------------------------------------------------------
   --  Main Entry Point
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Option Definition Builder (Extracted from Run)
   ---------------------------------------------------------------------------

   --  Per-occurrence value maximum of a registered option (the arity
   --  maximum, Positive'Last when unbounded; at least 1).
   --  @relation(FUNC-PARSE-024)
   function Option_Max_Values (Arg : Args.Argument_Access) return Positive is
      Max : constant Natural := Ari.Maximum_Allowed (Args.Get_Arity (Arg));
   begin
      return Positive'Max (1, Max);
   end Option_Max_Values;

   --  True when A shares its long name with B.
   function Same_Long_Name (A, B : Args.Argument_Access) return Boolean
   is (Length (To_String_Type (Args.Get_Name (A))) > 0
       and then String_Types."=" (To_String_Type (Args.Get_Name (A)), To_String_Type (Args.Get_Name (B))));

   --  @relation(FUNC-PARSE-028)
   function Has_Declaration_Capacity (Root : Root_Command_Access) return Boolean
   is (Root.Custom_Args.User_Count < MAX_DECLARATIONS);

   --  @relation(FUNC-PARSE-028) @relation(FUNC-PARSE-027)
   function Has_Conflicting_Declaration
     (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Arg : Args.Argument_Access) return Boolean
   is
      NUL : constant Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;
   begin
      if Args.Is_Argument (Arg) then
         return False;
      end if;
      for I in 1 .. Root.Custom_Args.Count loop
         declare
            Other : constant Args.Argument_Access := Root.Custom_Args.Args (I).Arg;
         begin
            if Root.Custom_Args.Args (I).Command_Id = Cmd.Command_Id_Extended (Command_Id)
              and then not Args.Is_Argument (Other)
              and then (Same_Long_Name (Arg, Other)
                        or else (Args.Get_Short_Name (Arg) /= NUL
                                 and then Args.Get_Short_Name (Arg) = Args.Get_Short_Name (Other)))
            then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Has_Conflicting_Declaration;

   --  @relation(FUNC-PARSE-028)
   function Has_Conflicting_Declaration (Root : Root_Command_Access; Arg : Args.Argument_Access) return Boolean
   is (Has_Conflicting_Declaration (Root, Root.Root_Id, Arg));

   --  @relation(FUNC-PARSE-028)
   function Has_Duplicate_Argument
     (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Arg : Args.Argument_Access) return Boolean
   is
      Target : constant Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Command_Id);
   begin
      if not Args.Is_Argument (Arg) then
         return False;
      end if;
      for I in 1 .. Root.Custom_Args.Count loop
         declare
            Entry_Arg : constant Args.Argument_Access := Root.Custom_Args.Args (I).Arg;
         begin
            if Root.Custom_Args.Args (I).Command_Id = Target
              and then Args.Is_Argument (Entry_Arg)
              and then Same_Long_Name (Arg, Entry_Arg)
            then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Has_Duplicate_Argument;

   --  @relation(FUNC-PARSE-028)
   function Has_Duplicate_Argument (Root : Root_Command_Access; Arg : Args.Argument_Access) return Boolean
   is (Has_Duplicate_Argument (Root, Root.Root_Id, Arg));

   --  Depth of the command Id on Path (0 = root), NOT_ON_PATH otherwise.
   NOT_ON_PATH : constant Natural := Natural'Last;

   function Path_Depth (Path : Cmd.Command_Path; Id : Cmd.Command_Id_Extended) return Natural is
   begin
      for K in 1 .. Cmd.Path_Length (Path) loop
         if Cmd.Command_Id_Extended (Cmd.Path_Element (Path, K)) = Id then
            return K - 1;
         end if;
      end loop;
      return NOT_ON_PATH;
   end Path_Depth;

   --  Build the lexer and parser option tables for the command path Path
   --  (classification by level, FUNC-PARSE-027 amended): every option and
   --  flag of a command on the path carries the depth of that command and
   --  its Inheritable property; the built-in help flag carries the spelling
   --  resolved for each path level and the built-in version flag is at the
   --  root level.  Declarations of commands off the path
   --  are never visible (level NOT_ON_PATH) and only give the token shape
   --  of an out-of-scope occurrence.  Two declarations of one spelling on
   --  the same command cannot reach this point: Add_Argument, Add_Flag and
   --  Add_Option refuse them (Has_Conflicting_Declaration in their Pre).
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-027)
   procedure Build_Option_Definitions
     (Root_Cmd        : Root_Command_Access;
      Path            : Cmd.Command_Path;
      Help_Short      : Aclida.CLI.Short_Names.Optional_Short_Name;
      Version_Short   : Aclida.CLI.Short_Names.Optional_Short_Name;
      Lexer_Defs      : in out Lex.Leveled_Option_Def_Array;
      Lexer_Def_Count : in out Natural;
      Parser_Defs     : in out Par.Option_Vector)
   is

      procedure Add_Lexer_Def
        (Short : Aclida.CLI.Short_Names.Optional_Short_Name; Requires : Boolean; Level : Natural; Inherited : Boolean)
      is
      begin
         if Short /= Aclida.CLI.Short_Names.No_Short then
            Lexer_Def_Count := Lexer_Def_Count + 1;
            Lexer_Defs (Lexer_Def_Count) :=
              (Def => (Short_Name => Short, Requires_Value => Requires), Level => Level, Inherited => Inherited);
         end if;
      end Add_Lexer_Def;
   begin
      --  Built-in help: one definition per command on the path, with the
      --  spelling resolved for that level (follow-up D review).  The nearest
      --  visible definition wins, so a sub-command's -h shadows only its own
      --  level; an ancestor keeps the built-in -h.
      Add_Lexer_Def (Help_Short, False, 0, True);
      Par.Option_Vectors.Append (Parser_Defs, Par.Def_Flag (Help_Short, "help", ""));
      for I in 2 .. Cmd.Path_Length (Path) loop
         declare
            Path_Cmd : constant Cmd.Command_Id := Cmd.Path_Element (Path, I);
            Help_S   : constant Aclida.CLI.Short_Names.Optional_Short_Name :=
              Builtin_Help_Short_Name (Root_Cmd, Path_Cmd);
         begin
            Add_Lexer_Def (Help_S, False, I - 1, True);
            Par.Option_Vectors.Append (Parser_Defs, Par.With_Level (Par.Def_Flag (Help_S, "help", ""), I - 1, True));
         end;
      end loop;

      --  Built-in version flag: root-only (its spelling is resolved from the
      --  root's own visible declarations).
      Add_Lexer_Def (Version_Short, False, 0, True);
      Par.Option_Vectors.Append (Parser_Defs, Par.Def_Flag (Version_Short, "version", ""));

      --  Custom options and flags, with the level of their command
      for I in 1 .. Root_Cmd.Custom_Args.Count loop
         declare
            Reg_Arg    : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (I).Arg;
            Long_Name  : constant Aclida.UTF_8.UTF_8_String := Args.Get_Name (Reg_Arg);
            Short_Name : constant Aclida.CLI.Short_Names.Optional_Short_Name := Args.Get_Short_Name (Reg_Arg);
            Depth      : constant Natural := Path_Depth (Path, Root_Cmd.Custom_Args.Args (I).Command_Id);
            Inherited  : constant Boolean := Depth /= NOT_ON_PATH and then Args.Is_Inheritable (Reg_Arg);
         begin
            if not Args.Is_Argument (Reg_Arg) then
               Add_Lexer_Def (Short_Name, not Args.Is_Flag (Reg_Arg), Depth, Inherited);
               declare
                  D : Par.Option_Def;
               begin
                  if Args.Is_Flag (Reg_Arg) then
                     D := Par.Def_Flag (Short_Name, Long_Name, "");
                  else
                     --  Bounded variadic capture: one occurrence takes at most
                     --  the arity maximum (FUNC-PARSE-024).  Only an option that
                     --  captures the following words is variadic for the parser
                     --  (FUNC-PARSE-015 One_Word / Variadic, FUNC-PARSE-029).
                     D :=
                       Par.Def_Option
                         (Short_Name,
                          Long_Name,
                          True,
                          "",
                          Is_Variadic    => Args.Captures_Following_Words (Reg_Arg),
                          Max_Values     => Option_Max_Values (Reg_Arg),
                          Optional_Value => Args.Is_Optional_Value (Reg_Arg),
                          Delimiters     => Args.Get_Delimiters (Reg_Arg));
                  end if;
                  --  A91: the declaration index is the redaction identity.
                  D.Tag := I;
                  Par.Option_Vectors.Append (Parser_Defs, Par.With_Level (D, Depth, Inherited));
               end;
            end if;
         end;
      end loop;
   end Build_Option_Definitions;

   --  Classification by level (FUNC-PARSE-027 amended, FUNC-CMD-006
   --  amended): lex and parse Argv with the definitions of the known path,
   --  then take the first positional of the deepest level (before "--") as
   --  a command word when it names a sub-command of the leaf, and repeat
   --  with the longer path.  Words is the number of command words (the
   --  first Words positionals); Levels (I) the level of the argv element I;
   --  Result the parse of the final pass (an error of that pass included).
   --  @relation(FUNC-PARSE-027) @relation(FUNC-CMD-006)
   procedure Classify_Levels
     (Root_Cmd      : Root_Command_Access;
      Argv          : Str_Vec.Vector;
      Help_Short    : Aclida.CLI.Short_Names.Optional_Short_Name;
      Version_Short : Aclida.CLI.Short_Names.Optional_Short_Name;
      Path          : in out Cmd.Command_Path;
      Words         : out Natural;
      Levels        : out Lex.Level_Array;
      Result        : out Par.Parse_Result)
   with Pre => Levels'First = 1 and then Levels'Length = Natural (Str_Vec.Length (Argv))
   is
      Word_Args : array (1 .. Cmd.Max_Path_Depth) of Natural := [others => 0];
   begin
      Cmd.Path_Vectors.Clear (Path);
      Cmd.Path_Vectors.Append (Path, Root_Cmd.Root_Id);
      Words := 0;
      loop
         for I in Levels'Range loop
            Levels (I) := 0;
            for K in 1 .. Words loop
               if Word_Args (K) < I then
                  Levels (I) := Levels (I) + 1;
               end if;
            end loop;
         end loop;

         declare
            Lexer_Defs  : Lex.Leveled_Option_Def_Array (1 .. Root_Cmd.Custom_Args.Count + Cmd.Max_Path_Depth + 1);
            Def_Count   : Natural := 0;
            Parser_Defs : Par.Option_Vector (Par.Max_Options);
         begin
            Build_Option_Definitions (Root_Cmd, Path, Help_Short, Version_Short, Lexer_Defs, Def_Count, Parser_Defs);
            declare
               Lex_Result : constant Lex.Tokenize_Result :=
                 Lex.Tokenize_Args_Leveled (Argv, Lexer_Defs (1 .. Def_Count), Levels);
            begin
               if not Lex.Is_Success (Lex_Result) then
                  --  The lexer refused the command line (capacity overflow,
                  --  llr_8_parse.50): carry its diagnostic into the same
                  --  parse-error path as the parser's own errors.
                  Result := (Status => Par.Parse_Error, Tree => AST.Empty_Tree, Error => Lex.Error_Of (Lex_Result));
               else
                  Result := Par.Parse_With_Options (Lex_Result.Tokens, Parser_Defs, Root_Cmd.Unknown_Mode);
               end if;
            end;
         end;

         exit when Cmd.Path_Length (Path) >= Cmd.Max_Path_Depth;
         exit when Words + 1 > AST.Command_Word_Limit (Result.Tree);
         declare
            Leaf_Id : constant Cmd.Command_Id := Cmd.Path_Leaf (Path);
            Found   : Cmd.Command_Id_Extended;
         begin
            exit when Cmd.Is_Topic_Mode (Cmd.Get_Command (Root_Cmd.Registry, Leaf_Id));
            Found :=
              Aclida.CLI.Command_Lookup.Find_Subcommand_Text
                (Root_Cmd.Registry, Leaf_Id, AST.Get_Argument (Result.Tree, Words + 1));
            exit when Found = Cmd.No_Command;
            Cmd.Path_Vectors.Append (Path, Cmd.Command_Id (Found));
            Words := Words + 1;
            Word_Args (Words) := AST.Get_Argument_Loc (Result.Tree, Words).Arg;
         end;
      end loop;
   end Classify_Levels;

   ---------------------------------------------------------------------------
   --  Early Exit Processor (Extracted from Run)
   ---------------------------------------------------------------------------

   procedure Process_Early_Exit
     (Root_Cmd      : Root_Command_Access;
      Raw_Argv      : Str_Vec.Vector;
      Argv          : Str_Vec.Vector;
      Levels        : Lex.Level_Array;
      Help_Short    : Aclida.CLI.Short_Names.Optional_Short_Name;
      Version_Short : Aclida.CLI.Short_Names.Optional_Short_Name;
      Should_Return : out Boolean;
      Exit_Code_Out : out Exit_Code)
   with Pre => Current_Root /= null and then Levels'First = 1 and then Levels'Length = Natural (Str_Vec.Length (Argv))
   is
      Arg_Count : constant Natural := Natural (Str_Vec.Length (Argv));
   begin
      Should_Return := False;
      Exit_Code_Out := Exit_Success;

      if Arg_Count > 0 then
         declare
            Cmd_Args     : Aclida.Containers.String_Vectors.Vector :=
              Aclida.Containers.String_Vectors.Empty_Vector (Ada.Containers.Count_Type (Arg_Count));
            Dump_Context : Ctx.Execution_Context := Ctx.Create_Context;
         begin
            --  A version spelling below the root is not answered here
            --  (KI-048 D-h): blank it for the scan, the parser binds it to a
            --  user declaration visible at its level or reports it as an
            --  unknown option (llr_8_parse.40, llr_1_cmd.58). The root's own
            --  tokens (level 0) keep the early answer.
            for I in 1 .. Arg_Count loop
               pragma
                 Loop_Invariant
                   (Aclida.Containers.String_Vectors.Length (Cmd_Args) = Ada.Containers.Count_Type (I - 1));
               declare
                  Arg : constant String_Type := To_String_Type (Aclida.Containers.String_Vectors.Element (Argv, I));
               begin
                  if Levels (I) > 0
                    and then (String_Types."=" (Arg, To_String_Type ("--version"))
                              or else (Version_Short /= Aclida.CLI.Short_Names.No_Short
                                       and then String_Types."=" (Arg, Short_Argv (Version_Short))))
                  then
                     Aclida.Containers.String_Vectors.Append (Cmd_Args, "");
                  else
                     Aclida.Containers.String_Vectors.Append
                       (Cmd_Args,
                        Aclida.CLI.Text_Seam.Message_Text
                          (String_Types.To_UTF_8 (Arg), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH));
                  end if;
               end;
            end loop;

            --  Direct dispatch for the hidden __dump-registry dev surface
            --  (REQ-IRJSON-008): a handler-only root (a root positional
            --  absorbs the token during parsing; no user subcommands) never
            --  reaches the hidden-child dispatch, so the document would
            --  never be emitted.  Multi-command roots keep their normal
            --  hidden-child dispatch path; this branch covers only the
            --  shapes that cannot reach it.  Emission contract unchanged:
            --  stdout, exit 0, self-excluded.
            if String_Types."="
                 (To_String_Type (Aclida.Containers.String_Vectors.Element (Raw_Argv, 1)),
                  To_String_Type (Ser.Dump_Command_Name))
            then
               Handle_Dump_Registry (Dump_Context);
               Should_Return := True;
               if Ctx.Has_Error (Dump_Context) then
                  --  A provider raised while the registry was serialized (llr_20_shell.60):
                  --  callback-error with exit 3. Nothing failed earlier in this run.
                  Emit_Diagnostic (Callback_Error_Diagnostic (To_String_Type (Ctx.Get_Error_Message (Dump_Context))));
                  Exit_Code_Out := Exit_Internal;
               else
                  Exit_Code_Out := Exit_Success;
               end if;
               return;
            end if;

            case Should_Early_Exit (Cmd_Args, Help_Short, Version_Short) is
               when Show_Version =>
                  declare
                     Ver      : constant Aclida.UTF_8.UTF_8_String := Get_Version (Root_Cmd);
                     App_Name : constant String_Type := Get_Name (Root_Cmd);
                  begin
                     if Ver'Length > 0 then
                        Term.Emit_Line
                          (Active_Stdout.all,
                           Term.Plain (Aclida.CLI.String_Type_Text.Message_Text_Of (App_Name) & " " & Ver));
                     else
                        --  §4.6.I: "{0} (no version set)" (ctxt info), D4 identity.
                        Term.Emit_Line
                          (Active_Stdout.all,
                           Term.Plain
                             (I18n_Calls.Tr_Template
                                (Msgid   => "{0} (no version set)",
                                 Ctxt    => "info",
                                 Params  =>
                                   [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (App_Name))],
                                 Default =>
                                   Aclida.CLI.String_Type_Text.Message_Text_Of
                                     (App_Name & To_String_Type (" (no version set)")))));
                     end if;
                  end;
                  Should_Return := True;
                  Exit_Code_Out := Exit_Success;

               when Show_Help    =>
                  Term.Emit
                    (Active_Stdout.all,
                     Term.Plain (Aclida.CLI.String_Type_Text.Message_Text_Of (Generate_Help (Root_Cmd))));
                  Should_Return := True;
                  Exit_Code_Out := Exit_Success;

               when Continue     =>
                  null;  --  Proceed to full parsing
            end case;
         end;
      end if;
   end Process_Early_Exit;

   ---------------------------------------------------------------------------
   --  Occurrence Binding Helpers (OPTION-OCCURRENCE-POLICY, ADR-0029)
   ---------------------------------------------------------------------------

   --  Node_Target values besides a Custom_Args index: not an option/flag
   --  node (0), a built-in help/version flag, an out-of-scope occurrence.
   --  @relation(FUNC-PARSE-027)
   NO_TARGET           : constant Natural := 0;
   BUILTIN_TARGET      : constant Natural := Natural'Last;
   OUT_OF_SCOPE_TARGET : constant Natural := Natural'Last - 1;

   --  Declaration bound to each parse-tree node (Step 6.1)
   type Node_Target_Array is array (1 .. AST.Max_Nodes) of Natural;

   --  One option occurrence: the bound declaration and its value count
   type Occurrence_Entry is record
      Arg_Index   : Positive := 1;
      Value_Count : Natural := 0;
      --  Argv location of the option word of the occurrence (ADR-0030)
      Word_Loc    : Source_Loc := Aclida.CLI.Parsing.No_Loc;
      --  No attached value token: a bare occurrence (ADR-0043 D16a)
      Bare        : Boolean := False;
   end record;

   ---------------------------------------------------------------------------
   --  Token Locations of the Bound Arguments (ADR-0030)
   ---------------------------------------------------------------------------

   --  Per Custom_Args index, the Name of the value provider that supplied the
   --  current run's value (empty when it did not come from a provider).  Used
   --  by the validation-failure source note so it names the provider exactly
   --  as the conversion-failure note does (llr_20_shell.15).  Reset by
   --  Run_With_Argv.
   Run_Provider_Name : array (1 .. Max_Custom_Args) of String_Type;

   --  A86/A89/A91/A92/llr_15_diagnostics.14: mark every value token of every
   --  effectively sensitive argument of the current run so the renderer
   --  redacts it.  The parser records each classified option value's owner in
   --  the AST (Parsed_Option.Tag); positionals are attributed to the resolved
   --  command scope after the command words.  A simplified fallback redacts
   --  every token after a parse abort when any argument is sensitive.
   procedure Visit_Redacted_Tokens (Visit : not null access procedure (Token : Natural))
   with Pre => Current_Root /= null
   is
      Tree : constant AST.Parse_Tree := Current_Parse_Tree;

      --  True when any argument in the command tree is declared sensitive.
      function Any_Sensitive_Declared return Boolean is
      begin
         for J in 1 .. Current_Root.Custom_Args.Count loop
            if Args.Is_Sensitive (Current_Root.Custom_Args.Args (J).Arg) then
               return True;
            end if;
         end loop;
         return False;
      end Any_Sensitive_Declared;

      --  A92: true when the RESOLVED scope declares a sensitive positional
      --  (own scope, or an inherited one of an ancestor on the path).
      function Scope_Declares_Sensitive_Positional return Boolean is
      begin
         for J in 1 .. Current_Root.Custom_Args.Count loop
            declare
               A : constant Args.Argument_Access := Current_Root.Custom_Args.Args (J).Arg;
            begin
               if Args.Is_Argument (A) and then Args.Is_Sensitive (A) then
                  for K in 1 .. Cmd.Path_Length (Current_Path_Ids) loop
                     if Cmd.Command_Id_Extended (Cmd.Path_Element (Current_Path_Ids, K))
                       = Current_Root.Custom_Args.Args (J).Command_Id
                       and then (K = Cmd.Path_Length (Current_Path_Ids) or else Args.Is_Inheritable (A))
                     then
                        return True;
                     end if;
                  end loop;
               end if;
            end;
         end loop;
         return False;
      end Scope_Declares_Sensitive_Positional;
   begin
      --  Post-bind value locations (provider sensitivity included).
      for J in 1 .. Current_Root.Custom_Args.Count loop
         declare
            Arg : constant Args.Argument_Access := Current_Root.Custom_Args.Args (J).Arg;
         begin
            if Args.Is_Sensitive (Arg) then
               for Loc of Run_Locations (J) loop
                  if Loc.Value.Arg > 0 then
                     Visit.all (Loc.Value.Arg);
                  end if;
               end loop;
            end if;
         end;
      end loop;

      --  Parser-attributed option values (the single source of truth, pre-bind
      --  included) and the resolved scope's positionals.
      if not AST.Is_Empty (Tree.Nodes) then
         declare
            Positional_Ordinal : Natural := 0;
            Scope_Sensitive    : constant Boolean := Scope_Declares_Sensitive_Positional;
         begin
            for I in AST.First_Index (Tree.Nodes) .. AST.Last_Index (Tree.Nodes) loop
               declare
                  Node : constant AST.AST_Node := AST.Element (Tree.Nodes, I);
               begin
                  case Node.Kind is
                     when AST.Node_Option   =>
                        if Node.Option_Data.Has_Value
                          and then Node.Option_Data.Value_Loc.Arg > 0
                          and then Node.Option_Data.Tag > 0
                          and then Node.Option_Data.Tag <= Current_Root.Custom_Args.Count
                          and then Args.Is_Sensitive (Current_Root.Custom_Args.Args (Node.Option_Data.Tag).Arg)
                        then
                           Visit.all (Node.Option_Data.Value_Loc.Arg);
                        end if;

                     when AST.Node_Argument =>
                        if Node.Arg_Data.Loc.Arg > 0 then
                           Positional_Ordinal := Positional_Ordinal + 1;
                           --  Command words are not scope positionals.  When the
                           --  resolved scope declares any sensitive positional,
                           --  redact every positional of the scope (conservative
                           --  for optional/variadic shapes).
                           if Positional_Ordinal > Current_Command_Words and then Scope_Sensitive then
                              Visit.all (Node.Arg_Data.Loc.Arg);
                           end if;
                        end if;

                     when others            =>
                        null;
                  end case;
               end;
            end loop;
         end;
      end if;

      --  A92 simplified fallback: once a parse aborts and any argument in the
      --  command tree is sensitive, redact EVERY token after the abort token.
      --  No allowlist: a sensitive value spelled like a known option is
      --  redacted too.  Trade-off: trailing context becomes `***`.
      if Current_Parse_Error_Token > 0 and then Any_Sensitive_Declared then
         for T in Current_Parse_Error_Token + 1 .. Natural (Current_Run.Argv.Length) - 1 loop
            Visit.all (T);
         end loop;
      end if;
   end Visit_Redacted_Tokens;

   procedure Mark_Redacted_Values (D : in out Diag.Diagnostic) is
      procedure Mark (Token : Natural) is
      begin
         Diag.Add_Redacted_Token (D, Token);
      end Mark;
   begin
      Visit_Redacted_Tokens (Mark'Access);
   end Mark_Redacted_Values;

   --  The tokens that Mark_Redacted_Values redacts are the values of the
   --  effectively sensitive arguments of the run: the translator is told of none of
   --  them either (llr_16_i18n.11).  Called once the parser has attributed them.
   procedure Register_Sensitive_Tokens is
      procedure Register (Token : Natural) is
      begin
         Aclida.CLI.Translator_Failure.Add_Sensitive_Value (Current_Run.Argv.Element (Token + 1));
      end Register;
   begin
      Visit_Redacted_Tokens (Register'Access);
   end Register_Sensitive_Tokens;

   --  Register Value as a sensitive value of the run when Arg is effectively
   --  sensitive: every translator consultation of the run sees it redacted.
   procedure Note_Sensitive_Value (Arg : Args.Argument_Access; Value : String_Type) is
   begin
      if Args.Is_Sensitive (Arg) then
         Aclida.CLI.Translator_Failure.Add_Sensitive_Value (Aclida.CLI.String_Type_Text.Message_Text_Of (Value));
      end if;
   end Note_Sensitive_Value;

   --  Custom_Args index of Handle, 0 when it is not registered.
   function Help_Word_Loc (Index : Positive) return Source_Loc is
      J : constant Natural := Index_Of (Current_Root, Running_Builtins.Help_Command_Path_Arg);
   begin
      return Run_Locations (J).Element (Index).Value;
   end Help_Word_Loc;

   --  How a diagnostic names an argument: "--long" / "-c" for an option,
   --  "<name>" for a positional.  @relation(FUNC-DIAG-010)
   function Display_Name (Arg : Args.Argument_Access) return String_Type is
   begin
      if Args.Is_Argument (Arg) then
         return To_String_Type ("<") & To_String_Type (Args.Get_Name (Arg)) & To_String_Type (">");
      elsif Length (To_String_Type (Args.Get_Name (Arg))) > 0 then
         return To_String_Type ("--") & To_String_Type (Args.Get_Name (Arg));
      else
         return To_String_Type ("-") & Short_Text (Args.Get_Short_Name (Arg));
      end if;
   end Display_Name;

   --  How a sensitive-value diagnostic names where the value came from
   --  (llr_20_shell.14, A84): the option/argument name for CLI and default
   --  values, the environment variable for environment values, and the
   --  provider's display name for configuration-provider values.  A raw value
   --  is never used.
   function Sensitive_Source_Label
     (Arg : Args.Argument_Access; Env_Name : String_Type; Provider_Name : String_Type) return String_Type
   is
      use type Aclida.CLI.Value_Source.Value_Source;
      Source : constant Aclida.CLI.Value_Source.Value_Source := Args.Get_Value_Source (Arg);
   begin
      if Source = Aclida.CLI.Value_Source.Environment and then Length (Env_Name) > 0 then
         return Env_Name;
      elsif Source = Aclida.CLI.Value_Source.Configuration_Provider and then Length (Provider_Name) > 0 then
         return Provider_Name;
      else
         return Display_Name (Arg);
      end if;
   end Sensitive_Source_Label;

   --  A note that names where the value of Arg comes from, when it does not
   --  come from the command line (FUNC-DIAG-005).  Env_Name is the variable
   --  an environment value was read from.
   procedure Add_Source_Note
     (D             : in out Diag.Diagnostic;
      Arg           : Args.Argument_Access;
      Env_Name      : String_Type;
      Provider_Name : String_Type := Empty_String)
   is
      use type Aclida.CLI.Value_Source.Value_Source;
      Source : constant Aclida.CLI.Value_Source.Value_Source := Args.Get_Value_Source (Arg);
   begin
      if Source = Aclida.CLI.Value_Source.Environment and then Length (Env_Name) > 0 then
         Diag.Add_Note
           (D,
            I18n_Calls.Tr_Text
              (Msgid   => "the value comes from the environment variable '{0}'",
               Ctxt    => "note",
               Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Env_Name))],
               Default =>
                 Aclida.CLI.String_Type_Text.Message_Text_Of
                   (To_String_Type ("the value comes from the environment variable ") & Quoted (Env_Name))));
      elsif Source = Aclida.CLI.Value_Source.Configuration_Provider then
         if Length (Provider_Name) > 0 then
            --  Same msgid / wording as the conversion-failure Source_Note in
            --  Bind_Config_Providers (llr_20_shell.15).
            Diag.Add_Note
              (D,
               I18n_Calls.Tr_Text
                 (Msgid   => "the value of '{0}' comes from the configuration provider '{1}'",
                  Ctxt    => "note",
                  Params  =>
                    [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Display_Name (Arg))),
                     2 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Provider_Name))],
                  Default =>
                    Aclida.CLI.String_Type_Text.Message_Text_Of
                      (To_String_Type ("the value of ")
                       & Quoted (Display_Name (Arg))
                       & To_String_Type (" comes from the configuration provider ")
                       & Quoted (Provider_Name))));
         else
            Diag.Add_Note
              (D,
               I18n_Calls.Tr_Text
                 (Msgid   => "the value of '{0}' comes from a configuration provider",
                  Ctxt    => "note",
                  Params  =>
                    [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Display_Name (Arg)))],
                  Default =>
                    Aclida.CLI.String_Type_Text.Message_Text_Of
                      (To_String_Type ("the value of ")
                       & Quoted (Display_Name (Arg))
                       & To_String_Type (" comes from a configuration provider"))));
         end if;
      elsif Source = Aclida.CLI.Value_Source.Default then
         Diag.Add_Note
           (D,
            I18n_Calls.Tr_Text
              (Msgid   => "the value is the default of '{0}'",
               Ctxt    => "note",
               Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Display_Name (Arg)))],
               Default =>
                 Aclida.CLI.String_Type_Text.Message_Text_Of
                   (To_String_Type ("the value is the default of ") & Quoted (Display_Name (Arg)))));
      end if;
   end Add_Source_Note;

   --  Point D at the tokens of the argument J of the current run: the value
   --  of its last occurrence (primary, or secondary), with the option word
   --  as a secondary span; when the command line did not give it, a note
   --  names the source instead (FUNC-DIAG-005, FUNC-DIAG-009).
   procedure Point_At_Argument
     (Root_Cmd : Root_Command_Access;
      D        : in out Diag.Diagnostic;
      J        : Positive;
      Primary  : Boolean := True;
      Label    : Translated_Text := Aclida.CLI.I18n.No_Text;
      Env_Name : String_Type := Empty_String)
   is
      Kind : constant Diag.Span_Kind := (if Primary then Diag.Primary else Diag.Secondary);
   begin
      if not Run_Locations (J).Is_Empty then
         declare
            Last : constant Arg_Location := Run_Locations (J).Last_Element;
         begin
            if Last.Value.Arg > 0 then
               if Last.Word.Arg > 0 and then Primary then
                  Diag.Add_Span (D, Span_Of (Last.Word, Diag.Secondary));
               end if;
               Diag.Add_Span (D, Span_Of (Last.Value, Kind, Label));
            elsif Last.Word.Arg > 0 then
               Diag.Add_Span (D, Span_Of (Last.Word, Kind, Label));
            end if;
         end;
      else
         Add_Source_Note (D, Root_Cmd.Custom_Args.Args (J).Arg, Env_Name, Run_Provider_Name (J));
      end if;
   end Point_At_Argument;

   --  A value from the environment that failed conversion or validation:
   --  no span, the reason as the message and a note naming the variable;
   --  a sensitive value is never shown (FUNC-ENV-008, FUNC-ENV-011, KI-028).
   --  @relation(FUNC-ENV-008) @relation(FUNC-DIAG-005)
   function Env_Value_Error
     (Entity   : Args.Argument_Access;
      Var_Name : String_Type;
      Value    : String_Type;
      Outcome  : Aclida.CLI.Types.Validation_Result) return Diag.Diagnostic
   is
      D : Diag.Diagnostic;
   begin
      if Args.Is_Sensitive (Entity) then
         D :=
           Diag.Error
             ("invalid-env-value",
              I18n_Calls.Tr_Text
                (Msgid   => "the value of the environment variable '{0}' is not valid",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Var_Name))],
                 Default =>
                   Aclida.CLI.String_Type_Text.Message_Text_Of
                     (To_String_Type ("the value of the environment variable ")
                      & Quoted (Var_Name)
                      & To_String_Type (" is not valid"))));
      else
         D :=
           Diag.Error ("invalid-env-value", Aclida.CLI.String_Type_Text.Message_Text_Of (Conversion_Message (Outcome)));
         Add_Accepted_Highlights (D, Entity);
         Diag.Add_Highlight (D, Aclida.CLI.String_Type_Text.Message_Text_Of (Value), Diag.Highlight_Invalid);
         Diag.Add_Note
           (D,
            I18n_Calls.Tr_Text
              (Msgid   => "the value comes from the environment variable '{0}'",
               Ctxt    => "note",
               Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Var_Name))],
               Default =>
                 Aclida.CLI.String_Type_Text.Message_Text_Of
                   (To_String_Type ("the value comes from the environment variable ") & Quoted (Var_Name))));
      end if;
      return D;
   end Env_Value_Error;

   package Text_Element_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, Aclida.UTF_8.UTF_8_String);

   --  The text of each element of an environment value, typed (decision A-U5b-5): the well-formed text
   --  Value_Item gave (Text), cut at the ':' fields of a multi-value binding by Value_Slices.Cut. ':' is
   --  one octet, so a cut next to it is at a character boundary: each field is a well-formed exact substring.
   function Env_Element_Texts (Text : Aclida.UTF_8.UTF_8_String) return Text_Element_Vectors.Vector is
      Result : Text_Element_Vectors.Vector;
      Start  : Natural := 0;
   begin
      for I in Text'Range loop
         if Text (I) = Aclida.CLI.Env_Fields.Separator then
            Result.Append (Aclida.CLI.Value_Slices.Cut (Text, Start, I - 1));
            Start := I;
         end if;
      end loop;
      Result.Append (Aclida.CLI.Value_Slices.Cut (Text, Start, Text'Length));
      return Result;
   end Env_Element_Texts;

   --  The fields of one source element split on the declared delimiters (FUNC-PARSE-015), typed: the field
   --  ranges are those of Ari.Split_Delimited, the texts the scalar slices of the element, as for an argv value
   --  (Lexed_Text, decision A-U5b-6.1).
   function Split_Element_Texts
     (Entity : Args.Argument_Access; Element : Aclida.UTF_8.UTF_8_String) return Text_Element_Vectors.Vector
   is
      Delimiters : constant String_Type := To_String_Type (Args.Get_Delimiters (Entity));
      Result     : Text_Element_Vectors.Vector;
   begin
      if Length (Delimiters) = 0 then
         Result.Append (Element);
         return Result;
      end if;
      declare
         Pieces : constant Ari.Delimited_Split :=
           Ari.Split_Delimited
             (Element, Aclida.CLI.String_Type_Text.To_UTF_8_Text (Delimiters), Limit => Positive'Last);
      begin
         for K in 1 .. Natural (Ari.Delimited_Field_Vectors.Length (Pieces.Fields)) loop
            declare
               Span : constant Ari.Field_Span :=
                 Ari.Delimited_Fields.Span_Of (Ari.Delimited_Field_Vectors.Element (Pieces.Fields, K));
            begin
               Result.Append (Aclida.CLI.Value_Slices.Scalar_Slice (Element, Span.First - 1, Span.Last));
            end;
         end loop;
      end;
      return Result;
   end Split_Element_Texts;

   --  The completion cursor and the completion shell name of an environment reading (Q-U3-3, A3).
   --  The class of an environment reading, for the decisions of Aclida.CLI.Env_Decisions (Q-U3-3, A3).
   function Env_Class_Of (Source : Env.Env_Source) return Aclida.CLI.Env_Text.Env_Class is
   begin
      case Source is
         when Env.Unset     =>
            return Aclida.CLI.Env_Text.Unset;

         when Env.Empty     =>
            return Aclida.CLI.Env_Text.Empty;

         when Env.Present   =>
            return Aclida.CLI.Env_Text.Present;

         when Env.Oversized =>
            return Aclida.CLI.Env_Text.Oversized;
      end case;
   end Env_Class_Of;

   function Env_Cursor (Reading : Env.Env_Reading; Arg_Count : Natural) return Natural is
   begin
      return Env_Internal.Cursor_From_Env (Env_Class_Of (Reading.Source), Reading.Value, Arg_Count);
   end Env_Cursor;

   function Env_Shell_Name (Reading : Env.Env_Reading) return String_Type is
   begin
      return To_String_Type (Env_Internal.Shell_Name_From_Env (Env_Class_Of (Reading.Source), Reading.Value));
   end Env_Shell_Name;

   --  A value from a standalone environment entity that failed custom
   --  validation in the binding phase: the validator's message for a
   --  non-sensitive entity, a generic source-aware rejection for a sensitive
   --  one, always naming the variable (llr_17_env.26, llr_17_env.23).
   function Env_Validation_Error
     (Entity : Args.Argument_Access; Var_Name : String_Type; Result : Aclida.CLI.Types.Validation_Result)
      return Diag.Diagnostic
   is
      use type Aclida.CLI.Value_Source.Value_Source;
      D : Diag.Diagnostic;
   begin
      if Args.Is_Sensitive (Entity) then
         D :=
           Diag.Error
             ("invalid-value",
              I18n_Calls.Tr_Text
                (Msgid   => "the value of '{0}' does not pass validation",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Var_Name))],
                 Default =>
                   Aclida.CLI.String_Type_Text.Message_Text_Of
                     (To_String_Type ("the value of '") & Var_Name & To_String_Type ("' does not pass validation"))));
      else
         D :=
           Diag.Error
             ("invalid-value", Aclida.Errors.Get_Message (Aclida.CLI.Types.Validation_Results.Get_Error (Result)));
         if Args.Get_Value_Source (Entity) = Aclida.CLI.Value_Source.Default then
            Diag.Add_Note
              (D,
               I18n_Calls.Tr_Text
                 (Msgid   => "the value is the default of '{0}'",
                  Ctxt    => "note",
                  Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Var_Name))],
                  Default =>
                    Aclida.CLI.String_Type_Text.Message_Text_Of
                      (To_String_Type ("the value is the default of ") & Quoted (Var_Name))));
         else
            Diag.Add_Note
              (D,
               I18n_Calls.Tr_Text
                 (Msgid   => "the value comes from the environment variable '{0}'",
                  Ctxt    => "note",
                  Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Var_Name))],
                  Default =>
                    Aclida.CLI.String_Type_Text.Message_Text_Of
                      (To_String_Type ("the value comes from the environment variable ") & Quoted (Var_Name))));
         end if;
      end if;
      return D;
   end Env_Validation_Error;

   --  The text of the argv token at Loc (the character range when set).
   function Loc_Text (Loc : Source_Loc) return String_Type is
      Whole : constant String_Type := To_String_Type (Current_Run.Argv.Element (Loc.Arg + 1));
   begin
      --  The code-point slice (KI-046 L6): a byte slice would cut multibyte text.
      return
        To_String_Type
          (Aclida.CLI.Code_Point_Slice.Slice (Aclida.CLI.String_Type_Text.To_UTF_8_Text (Whole), Loc.First, Loc.Last));
   end Loc_Text;

   --  True for a spelling of the long form ("--name", "--no-name").
   function Is_Long_Spelling (Spelling : String_Type) return Boolean
   is (Length (Spelling) >= 2 and then Slice (Spelling, 1, 2) = To_String_Type ("--"));

   --  An option as the user typed it, quoted; a short form is followed by
   --  its long name: "'-n' ('--number')" (FUNC-DIAG-010).
   --  @relation(FUNC-DIAG-010)
   function Typed_Name (Spelling : String_Type; Arg : Args.Argument_Access) return String_Type is
      Long : constant String_Type := Display_Name (Arg);
   begin
      if not Is_Long_Spelling (Spelling) and then Is_Long_Spelling (Long) then
         return Quoted (Spelling) & To_String_Type (" (") & Quoted (Long) & To_String_Type (")");
      end if;
      return Quoted (Spelling);
   end Typed_Name;

   --  The same when only the spelling is known: the registered option with
   --  that short name gives the long name.
   function Typed_Name (Spelling : String_Type) return String_Type with Pre => Current_Root /= null is
   begin
      --  Only a two-character short spelling can equal "-" & Short, so a
      --  long or other spelling matches no option and no test is needed.
      for J in 1 .. Current_Root.Custom_Args.Count loop
         declare
            Arg : constant Args.Argument_Access := Current_Root.Custom_Args.Args (J).Arg;
         begin
            if not Args.Is_Argument (Arg)
              and then To_String_Type ("-") & Short_Text (Args.Get_Short_Name (Arg)) = Spelling
            then
               return Typed_Name (Spelling, Arg);
            end if;
         end;
      end loop;
      return Quoted (Spelling);
   end Typed_Name;

   --  The argument J of Root_Cmd as the user typed it on its last
   --  occurrence, else its display name (positionals, other sources).
   function Typed_Name_Of (Root_Cmd : Root_Command_Access; J : Positive) return String_Type is
      Arg : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
   begin
      if not Args.Is_Argument (Arg) and then not Run_Locations (J).Is_Empty then
         declare
            Last : constant Arg_Location := Run_Locations (J).Last_Element;
         begin
            if Last.Word.Arg > 0 then
               return Typed_Name (Loc_Text (Last.Word), Arg);
            end if;
         end;
      end if;
      return Quoted (Display_Name (Arg));
   end Typed_Name_Of;

   --  "wrong number of values for {0}" with the arity fragment as a note.
   function Arity_Error (Arg : Args.Argument_Access; Fragment : String_Type) return Diag.Diagnostic is
      Name : constant String_Type := Typed_Name_Of (Current_Root, Index_Of (Current_Root, Arg));
      D    : Diag.Diagnostic :=
        Diag.Error
          ("wrong-value-count",
           I18n_Calls.Tr_Text
             (Msgid   => "wrong number of values for {0}",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Name))],
              Default =>
                Aclida.CLI.String_Type_Text.Message_Text_Of (To_String_Type ("wrong number of values for ") & Name)));
   begin
      Diag.Add_Note (D, Aclida.CLI.String_Type_Text.Message_Text_Of (Fragment));
      return D;
   end Arity_Error;

   --  The last command-line token of the argument J (0 when none).
   function Last_Token_Of (J : Positive) return Natural is
   begin
      if Run_Locations (J).Is_Empty then
         return 0;
      end if;
      declare
         Last : constant Arg_Location := Run_Locations (J).Last_Element;
      begin
         return (if Last.Word.Arg > 0 then Last.Word.Arg else Last.Value.Arg);
      end;
   end Last_Token_Of;

   --  A span on the word of the argument J (the value for a positional),
   --  or the source note when the command line did not give it.
   procedure Point_At_Word
     (Root_Cmd : Root_Command_Access;
      D        : in out Diag.Diagnostic;
      J        : Positive;
      Kind     : Diag.Span_Kind;
      Label    : Translated_Text := Aclida.CLI.I18n.No_Text) is
   begin
      if Run_Locations (J).Is_Empty then
         Add_Source_Note (D, Root_Cmd.Custom_Args.Args (J).Arg, Empty_String, Run_Provider_Name (J));
      else
         declare
            Last : constant Arg_Location := Run_Locations (J).Last_Element;
         begin
            Diag.Add_Span (D, Span_Of ((if Last.Word.Arg > 0 then Last.Word else Last.Value), Kind, Label));
         end;
      end if;
   end Point_At_Word;

   --  Callback: true when the argument's value failed conversion during
   --  this run.  A value-dependent condition leaf that reads such an
   --  argument reports an Unknown outcome (Track 2 A14); a presence-only
   --  leaf never calls this.
   function Rel_Conversion_Failed (Argument_Ref : Args.Argument_Access) return Boolean is
      J : constant Natural := Index_Of (Current_Root, Argument_Ref);
   begin
      return J > 0 and then Run_Conversion_Failed (J);
   end Rel_Conversion_Failed;

   --  The arguments the effect of a failed rule involves (ADR-0030): the
   --  missing or forbidden options, or the present ones of an exclusion.  The
   --  condition's witnesses come from the evaluation, apart from these.
   function Effect_Involved_Of
     (Rule : Aclida.CLI.Validation.Typed_Rules.Typed_Rule)
      return Aclida.CLI.Validation.Condition_Interface.Involvement_List
   is
      package Cond_If renames Aclida.CLI.Validation.Condition_Interface;
      Result : Cond_If.Involvement_List;
   begin
      --  Invariant: Effect_Involved_Of is called only for a failed rule (see
      --  the call in the typed-rule loop), and a rule with no effect never
      --  fails (Evaluate_With_Witnesses returns success), so the effect is
      --  non-null.
      Aclida.CLI.Validation.Effect_Interface.Collect_Involved (Rule.Effect.all, Rel_Is_Argument_Present'Access, Result);
      return Result;
   end Effect_Involved_Of;

   --  An error of a relationship or typed rule (FUNC-DIAG-007): one span
   --  per argument involved.  Exclusion: the primary span on the last
   --  occurrence; requires: on the option that requires, with a help line
   --  naming what is missing; forbids: on the forbidden option; a
   --  condition on a value: on the value.  A With_Message text is the
   --  message line; positionals are named as arguments (KI-029).
   --  @relation(FUNC-DIAG-007) @relation(FUNC-VAL-003)
   function Constraint_Diagnostic
     (Root_Cmd  : Root_Command_Access;
      Rule      : Aclida.CLI.Validation.Typed_Rules.Typed_Rule;
      Result    : Val.Validation_Result;
      Witnesses : Aclida.CLI.Validation.Condition_Interface.Involvement_List) return Diag.Diagnostic
   is
      package Cond_If renames Aclida.CLI.Validation.Condition_Interface;
      use type Cond_If.Condition_Interface_Ref;
      use type Aclida.CLI.Validation.Typed_Rules.Severity_Level;
      use type Cond_If.Involvement_Role;

      Effect_Involved : constant Cond_If.Involvement_List := Effect_Involved_Of (Rule);

      type Index_Array is array (Positive range <>) of Natural;
      N_Conds, N_Missing, N_Forbidden : Natural := 0;
      Has_Value_Role                  : Boolean := False;  --  a condition reads an argument's value
      Has_Absence                     : Boolean := False;  --  a condition holds because an argument is absent
      Has_When                        : Boolean := False;  --  the message states the condition: "when ..."
      Any_Of                          : Boolean := False;  --  one of the missing arguments is enough
      Primary_Requirer                : Natural := 0;      --  the requiring option with the primary span (0: none)

      --  An exclusion names the options it finds present, not the condition's
      --  own presence witnesses (llr_15_diagnostics.7).
      Exclusion : constant Boolean :=
        (for some I in 1 .. Cond_If.Length (Effect_Involved) =>
           Cond_If.Element (Effect_Involved, I).Role = Cond_If.Role_Present);

      --  One entry per involvement of either list (an argument outside the
      --  root, or a repeated one, leaves its entry unused): no capacity, no
      --  clamp, and no count by role.
      Involved_Bound : constant Natural := Cond_If.Length (Witnesses) + Cond_If.Length (Effect_Involved);
      Conds          : Index_Array (1 .. Involved_Bound) := [others => 0];
      Missing        : Index_Array (1 .. Involved_Bound) := [others => 0];
      Forbidden      : Index_Array (1 .. Involved_Bound) := [others => 0];

      --  The condition argument J takes part through its value.
      function Is_Value (J : Positive) return Boolean
      is (for some I in 1 .. Cond_If.Length (Witnesses) =>
            Index_Of (Root_Cmd, Cond_If.Element (Witnesses, I).Arg) = J
            and then Cond_If.Element (Witnesses, I).Role = Cond_If.Role_Value);

      --  The condition as the message states it: the absence of its only
      --  argument, else the condition's rule text.  An absent argument has no
      --  token, so it is named here and carries no span (llr_15_diagnostics.7).
      function When_Phrase return String_Type is
      begin
         if Cond_If.Length (Witnesses) = 1 and then Cond_If.Element (Witnesses, 1).Role = Cond_If.Role_Absent then
            declare
               Name : constant String_Type :=
                 To_String_Type (Args.Get_Display_Name (Cond_If.Element (Witnesses, 1).Arg));
            begin
               return
                 String_Types.To_String_Type
                   (I18n_Calls.Tr_Template
                      (Msgid   => "'{0}' is absent",
                       Ctxt    => "error",
                       Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Name))],
                       Default =>
                         Aclida.CLI.String_Type_Text.Message_Text_Of
                           (To_String_Type ("'") & Name & To_String_Type ("' is absent"))));
            end;
         end if;
         return To_String_Type (Aclida.CLI.Validation.Concrete_Conditions.Rule_Text (Rule.Condition.all));
      end When_Phrase;

      procedure Add_Cond (J : Positive) is
      begin
         if not (for some I in 1 .. N_Conds => Conds (I) = J) then
            N_Conds := N_Conds + 1;
            Conds (N_Conds) := J;
         end if;
      end Add_Cond;

      function Names (Items : Index_Array; Count : Natural) return String_Type is
         Joined : String_Type := Empty_String;
      begin
         for K in 1 .. Count loop
            if K > 1 then
               Joined := Joined & To_String_Type (", ");
            end if;
            Joined := Joined & Typed_Name_Of (Root_Cmd, Items (K));
         end loop;
         return Joined;
      end Names;

      --  The index in Items (1 .. Count) of the argument that comes first on
      --  the command line (least last token; rule order breaks a tie), or 0
      --  when Count is 0.  It takes the primary span among several forbidden
      --  or several requiring arguments (llr_15_diagnostics.7).
      function First_In_Line (Items : Index_Array; Count : Natural) return Natural is
         Best : Natural := 0;
      begin
         for K in 1 .. Count loop
            if Best = 0 or else Last_Token_Of (Items (K)) < Last_Token_Of (Items (Best)) then
               Best := K;
            end if;
         end loop;
         return Best;
      end First_In_Line;

      --  One involvement of either list, by its role.  The condition's presence
      --  is named unless an exclusion names the present options instead; an
      --  effect's presence is always named (llr_15_diagnostics.7).
      procedure Take (Item : Cond_If.Involvement; From_Effect : Boolean) is
         J : constant Natural := Index_Of (Root_Cmd, Item.Arg);
      begin
         case Item.Role is
            when Cond_If.Role_Present                                                     =>
               if J > 0 and then (From_Effect or else not Exclusion) then
                  Add_Cond (J);
               end if;

            when Cond_If.Role_Value                                                       =>
               if J > 0 then
                  Has_Value_Role := True;
                  Add_Cond (J);
               end if;

            when Cond_If.Role_Absent                                                      =>
               Has_Absence := True;

            when Cond_If.Role_Missing | Cond_If.Role_Missing_Any | Cond_If.Role_Forbidden =>
               --  one guard for the effect's named arguments: an argument of
               --  the root has an index (the others are not named)
               if J > 0 then
                  if Item.Role = Cond_If.Role_Forbidden then
                     N_Forbidden := N_Forbidden + 1;
                     Forbidden (N_Forbidden) := J;
                  else
                     N_Missing := N_Missing + 1;
                     Missing (N_Missing) := J;
                     Any_Of := Any_Of or else Item.Role = Cond_If.Role_Missing_Any;
                  end if;
               end if;
         end case;
      end Take;

      D : Diag.Diagnostic;
   begin
      --  The condition's witnesses, then the effect's involvements, go through
      --  Take: one case on the role, in which each arm is reached by the list
      --  that carries its role (a condition holds no effect role and an effect
      --  no condition role), so no arm is dead.
      for K in 1 .. Cond_If.Length (Witnesses) loop
         Take (Cond_If.Element (Witnesses, K), From_Effect => False);
      end loop;

      for K in 1 .. Cond_If.Length (Effect_Involved) loop
         Take (Cond_If.Element (Effect_Involved, K), From_Effect => True);
      end loop;

      Has_When := Has_Value_Role or else Has_Absence;

      --  The message: the rule's own text, else one built from the roles
      if Val.Typed_Rules.Message_Of (Rule)'Length > 0 then
         D := Diag.Error ("constraint", Val.Typed_Rules.Message_Of (Rule));
      --  Invariant: Has_When holds only with a condition, since its witnesses
      --  come from Explain, which Evaluate_With_Witnesses calls only for a
      --  non-null condition (a rule with none succeeds, so is not diagnosed).
      elsif Has_When and then (N_Forbidden > 0 or else N_Missing > 0) then
         --  A condition on a value: the message says when the effect
         --  applies, condition first ("when '--age' < '18', '-n'
         --  ('--nightclub') cannot be used"); the options are not
         --  incompatible as such.  @relation(FUNC-DIAG-007)
         declare
            When_Text : constant String_Type := When_Phrase;
         begin
            Any_Of := Any_Of and then N_Missing > 1;
            if N_Forbidden > 0 then
               D :=
                 Diag.Error
                   ("constraint-forbids",
                    I18n_Calls.Tr_Text
                      (Msgid   => "when {0}, {1} cannot be used",
                       Ctxt    => "error",
                       Params  =>
                         [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (When_Text)),
                          2 =>
                            I18n_Calls.To_Param
                              (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Forbidden, N_Forbidden)))],
                       Default =>
                         Aclida.CLI.String_Type_Text.Message_Text_Of
                           (To_String_Type ("when ")
                            & When_Text
                            & To_String_Type (", ")
                            & Names (Forbidden, N_Forbidden)
                            & To_String_Type (" cannot be used"))));
            elsif Any_Of then
               D :=
                 Diag.Error
                   ("constraint-requires",
                    I18n_Calls.Tr_Text
                      (Msgid   => "when {0}, one of {1} is required",
                       Ctxt    => "error",
                       Params  =>
                         [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (When_Text)),
                          2 =>
                            I18n_Calls.To_Param
                              (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Missing, N_Missing)))],
                       Default =>
                         Aclida.CLI.String_Type_Text.Message_Text_Of
                           (To_String_Type ("when ")
                            & When_Text
                            & To_String_Type (", one of ")
                            & Names (Missing, N_Missing)
                            & To_String_Type (" is required"))));
            else
               D :=
                 Diag.Error
                   ("constraint-requires",
                    I18n_Calls.Tr_Text_Plural
                      (Msgid        => "when {0}, {1} is required",
                       Msgid_Plural => "when {0}, {1} are required",
                       Ctxt         => "error",
                       N            => N_Missing,
                       Params       =>
                         [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (When_Text)),
                          2 =>
                            I18n_Calls.To_Param
                              (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Missing, N_Missing)))],
                       Default      =>
                         Aclida.CLI.String_Type_Text.Message_Text_Of
                           (To_String_Type ("when ")
                            & When_Text
                            & To_String_Type (", ")
                            & Names (Missing, N_Missing)
                            & To_String_Type (if N_Missing = 1 then " is required" else " are required"))));
            end if;
         end;
      elsif N_Forbidden > 0 and then N_Conds > 0 then
         D :=
           Diag.Error
             ("constraint-forbids",
              I18n_Calls.Tr_Text
                (Msgid   => "{0} cannot be used with {1}",
                 Ctxt    => "error",
                 Params  =>
                   [1 =>
                      I18n_Calls.To_Param
                        (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Forbidden, N_Forbidden))),
                    2 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Conds, N_Conds)))],
                 Default =>
                   Aclida.CLI.String_Type_Text.Message_Text_Of
                     (Names (Forbidden, N_Forbidden)
                      & To_String_Type (" cannot be used with ")
                      & Names (Conds, N_Conds))));
      elsif N_Forbidden > 0 then
         D :=
           Diag.Error
             ("constraint-forbids",
              I18n_Calls.Tr_Text
                (Msgid   => "{0} cannot be used here",
                 Ctxt    => "error",
                 Params  =>
                   [1 =>
                      I18n_Calls.To_Param
                        (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Forbidden, N_Forbidden)))],
                 Default =>
                   Aclida.CLI.String_Type_Text.Message_Text_Of
                     (Names (Forbidden, N_Forbidden) & To_String_Type (" cannot be used here"))));
      elsif N_Missing > 0 and then N_Conds > 0 then
         Any_Of := Any_Of and then N_Missing > 1;
         D :=
           Diag.Error
             ("constraint-requires",
              (if Any_Of
               then
                 I18n_Calls.Tr_Text
                   (Msgid   => "{0} requires one of {1}",
                    Ctxt    => "error",
                    Params  =>
                      [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Conds, N_Conds))),
                       2 =>
                         I18n_Calls.To_Param
                           (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Missing, N_Missing)))],
                    Default =>
                      Aclida.CLI.String_Type_Text.Message_Text_Of
                        (Names (Conds, N_Conds) & To_String_Type (" requires one of ") & Names (Missing, N_Missing)))
               else
                 I18n_Calls.Tr_Text
                   (Msgid   => "{0} requires {1}",
                    Ctxt    => "error",
                    Params  =>
                      [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Conds, N_Conds))),
                       2 =>
                         I18n_Calls.To_Param
                           (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Missing, N_Missing)))],
                    Default =>
                      Aclida.CLI.String_Type_Text.Message_Text_Of
                        (Names (Conds, N_Conds) & To_String_Type (" requires ") & Names (Missing, N_Missing)))));
      elsif N_Missing > 0 then
         Any_Of := Any_Of and then N_Missing > 1;
         D :=
           Diag.Error
             ("constraint-requires",
              (if Any_Of
               then
                 I18n_Calls.Tr_Text
                   (Msgid   => "one of {0} is required",
                    Ctxt    => "error",
                    Params  =>
                      [1 =>
                         I18n_Calls.To_Param
                           (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Missing, N_Missing)))],
                    Default =>
                      Aclida.CLI.String_Type_Text.Message_Text_Of
                        (To_String_Type ("one of ") & Names (Missing, N_Missing) & To_String_Type (" is required")))
               else
                 I18n_Calls.Tr_Text_Plural
                   (Msgid        => "{0} is required",
                    Msgid_Plural => "{0} are required",
                    Ctxt         => "error",
                    N            => N_Missing,
                    Params       =>
                      [1 =>
                         I18n_Calls.To_Param
                           (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Missing, N_Missing)))],
                    Default      =>
                      Aclida.CLI.String_Type_Text.Message_Text_Of
                        (Names (Missing, N_Missing)
                         & To_String_Type (if N_Missing = 1 then " is required" else " are required")))));
      elsif N_Conds >= 2 and then not Has_When then
         D :=
           Diag.Error
             ("constraint-exclusive",
              I18n_Calls.Tr_Text
                (Msgid   => "options {0} cannot be used together",
                 Ctxt    => "error",
                 Params  =>
                   [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Conds, N_Conds)))],
                 Default =>
                   Aclida.CLI.String_Type_Text.Message_Text_Of
                     (To_String_Type ("options ")
                      & Names (Conds, N_Conds)
                      & To_String_Type (" cannot be used together"))));
      elsif Has_When then
         --  A condition on a value with no forbidden and no missing
         --  argument: the message states the condition (llr_15_diagnostics.7)
         declare
            When_Text : constant String_Type := When_Phrase;
         begin
            D :=
              Diag.Error
                ("constraint",
                 I18n_Calls.Tr_Text
                   (Msgid   => "when {0}, the command line is not allowed",
                    Ctxt    => "error",
                    Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (When_Text))],
                    Default =>
                      Aclida.CLI.String_Type_Text.Message_Text_Of
                        (To_String_Type ("when ") & When_Text & To_String_Type (", the command line is not allowed"))));
         end;
      else
         D := Diag.Error ("constraint", Aclida.Errors.Get_Message (Val.Single_Results.Get_Error (Result)));
      end if;

      --  The spans
      if N_Forbidden > 0 then
         for K in 1 .. N_Forbidden loop
            Point_At_Word
              (Root_Cmd,
               D,
               Forbidden (K),
               (if K = First_In_Line (Forbidden, N_Forbidden) then Diag.Primary else Diag.Secondary));
         end loop;
         for K in 1 .. N_Conds loop
            if Is_Value (Conds (K)) then
               Point_At_Argument (Root_Cmd, D, Conds (K), Primary => False);
            else
               Point_At_Word (Root_Cmd, D, Conds (K), Diag.Secondary);
            end if;
         end loop;
         Diag.Add_Help
           (D,
            I18n_Calls.Tr_Text
              (Msgid   => "remove {0}",
               Ctxt    => "help",
               Params  =>
                 [1 =>
                    I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Forbidden, N_Forbidden)))],
               Default =>
                 Aclida.CLI.String_Type_Text.Message_Text_Of
                   (To_String_Type ("remove ") & Names (Forbidden, N_Forbidden))));
      elsif N_Missing > 0 then
         --  Several requiring options: the primary span is on the first of
         --  them in command-line order.  A condition on a value: its span is
         --  secondary, the insertion is primary.
         Primary_Requirer := (if Has_Value_Role then 0 else First_In_Line (Conds, N_Conds));
         for K in 1 .. N_Conds loop
            if Is_Value (Conds (K)) then
               Point_At_Argument (Root_Cmd, D, Conds (K), Primary => False);
            else
               Point_At_Word (Root_Cmd, D, Conds (K), (if K = Primary_Requirer then Diag.Primary else Diag.Secondary));
            end if;
         end loop;
         --  The insertion point at the end of the command line: the primary
         --  span when no condition token exists or when a condition reads a
         --  value (the missing options are the fault).
         Diag.Add_Span
           (D,
            Diag.Insertion_Span
              (Natural (Current_Run.Argv.Length) - 1,
               (if N_Conds = 0 or else Has_Value_Role then Diag.Primary else Diag.Secondary),
               (if Any_Of
                then
                  I18n_Calls.Tr_Text
                    (Msgid => "add one of them here", Ctxt => "label", Params => [], Default => "add one of them here")
                else
                  I18n_Calls.Tr_Text_Plural
                    (Msgid        => "add it here",
                     Msgid_Plural => "add them here",
                     Ctxt         => "label",
                     N            => N_Missing,
                     Params       => [],
                     Default      =>
                       Aclida.CLI.Text_Seam.Message_Text_Of
                         (if N_Missing = 1 then "add it here" else "add them here")))));
         Diag.Add_Help
           (D,
            (if Any_Of
             then
               I18n_Calls.Tr_Text
                 (Msgid   => "add one of {0}",
                  Ctxt    => "help",
                  Params  =>
                    [1 =>
                       I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Missing, N_Missing)))],
                  Default =>
                    Aclida.CLI.String_Type_Text.Message_Text_Of
                      (To_String_Type ("add one of ") & Names (Missing, N_Missing)))
             else
               I18n_Calls.Tr_Text
                 (Msgid   => "add {0}",
                  Ctxt    => "help",
                  Params  =>
                    [1 =>
                       I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Names (Missing, N_Missing)))],
                  Default =>
                    Aclida.CLI.String_Type_Text.Message_Text_Of
                      (To_String_Type ("add ") & Names (Missing, N_Missing)))));
      elsif N_Conds > 0 then
         --  The fault: a value when the condition reads one, else the last
         --  occurrence on the command line
         declare
            Fault : Natural := 0;
         begin
            for K in 1 .. N_Conds loop
               declare
                  Is_Value : constant Boolean :=
                    (for some I in 1 .. Cond_If.Length (Witnesses) =>
                       Index_Of (Root_Cmd, Cond_If.Element (Witnesses, I).Arg) = Conds (K)
                       and then Cond_If.Element (Witnesses, I).Role = Cond_If.Role_Value);
               begin
                  if (Has_Value_Role and then Is_Value)
                    or else (not Has_Value_Role
                             and then (Fault = 0 or else Last_Token_Of (Conds (K)) > Last_Token_Of (Fault)))
                  then
                     Fault := Conds (K);
                  end if;
               end;
            end loop;
            for K in 1 .. N_Conds loop
               if Conds (K) = Fault and then Has_Value_Role then
                  Point_At_Argument (Root_Cmd, D, Fault, Primary => True);
               elsif Conds (K) = Fault then
                  Point_At_Word (Root_Cmd, D, Fault, Diag.Primary);
               else
                  Point_At_Word
                    (Root_Cmd,
                     D,
                     Conds (K),
                     Diag.Secondary,
                     (if Has_Value_Role
                      then Aclida.CLI.I18n.No_Text
                      else
                        I18n_Calls.Tr_Text
                          (Msgid   => "cannot be used with this",
                           Ctxt    => "label",
                           Params  => [],
                           Default => "cannot be used with this")));
               end if;
            end loop;
         end;
      end if;

      --  With a message of its own, each absence that the message does not
      --  name is noted, so that the cause stays visible (C.1 cas 11).
      if Val.Typed_Rules.Message_Of (Rule)'Length > 0 then
         for K in 1 .. Cond_If.Length (Witnesses) loop
            declare
               Item : constant Cond_If.Involvement := Cond_If.Element (Witnesses, K);
            begin
               if Item.Role = Cond_If.Role_Absent then
                  declare
                     Name : constant String_Type := To_String_Type (Args.Get_Display_Name (Item.Arg));
                  begin
                     if Index (To_String_Type (Val.Typed_Rules.Message_Of (Rule)), Name) = 0 then
                        Diag.Add_Note
                          (D,
                           I18n_Calls.Tr_Template
                             (Msgid   => "'{0}' is absent",
                              Ctxt    => "note",
                              Params  =>
                                [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Name))],
                              Default =>
                                Aclida.CLI.String_Type_Text.Message_Text_Of
                                  (To_String_Type ("'") & Name & To_String_Type ("' is absent"))));
                     end if;
                  end;
               end if;
            end;
         end loop;
      end if;

      --  A warning rule keeps the same message and spans but is not an
      --  error: it is reported and the run proceeds (llr_9_val.16).
      if Rule.Severity = Aclida.CLI.Validation.Typed_Rules.Warning then
         Diag.Set_Severity (D, Diag.Warning);
      end if;
      return D;
   end Constraint_Diagnostic;

   type Occurrence_Entry_Array is array (1 .. AST.Max_Nodes) of Occurrence_Entry;

   --  Option occurrences in command-line order (Step 7.4 -> Step 7.6)
   --  @relation(FUNC-PARSE-024)
   type Occurrence_Log_Type is record
      Entries : Occurrence_Entry_Array;
      Last    : Natural := 0;
   end record;

   --  Spelling of an option/flag node as typed ("--name", "-n", "--no-x"),
   --  rebuilt from the node (FUNC-PARSE-025 {0}).
   --  @relation(FUNC-PARSE-025)
   function Node_Spelling (Node : AST.AST_Node) return String_Type is
   begin
      if Node.Kind = AST.Node_Option then
         return
           String_Types."&"
             (String'(if Node.Option_Data.Is_Long then "--" else "-"),
              To_String_Type (AST.Get_Name (Node.Option_Data)));
      elsif Node.Flag_Data.Is_Long and then not Node.Flag_Data.Present then
         return String_Types."&" (String'("--no-"), To_String_Type (AST.Get_Name (Node.Flag_Data)));
      else
         return
           String_Types."&"
             (String'(if Node.Flag_Data.Is_Long then "--" else "-"), To_String_Type (AST.Get_Name (Node.Flag_Data)));
      end if;
   end Node_Spelling;

   --  Bare token text of an option/flag node, the parser's unknown-option
   --  form: the name, "no-" & name for a negated long flag, the short char.
   --  @relation(FUNC-PARSE-027)
   function Node_Bare_Name (Node : AST.AST_Node) return String_Type is
   begin
      if Node.Kind = AST.Node_Option then
         return To_String_Type (AST.Get_Name (Node.Option_Data));
      elsif Node.Flag_Data.Is_Long and then not Node.Flag_Data.Present then
         return String_Types."&" (String'("no-"), To_String_Type (AST.Get_Name (Node.Flag_Data)));
      else
         return To_String_Type (AST.Get_Name (Node.Flag_Data));
      end if;
   end Node_Bare_Name;

   --  Step 6.1: bind every option/flag node of the parse tree to the
   --  nearest visible declaration, walking up from the command level where
   --  the node appears (FUNC-PARSE-027).
   --
   --  The level of a node is Path (1 + min (Positionals_Seen, Path_Length -
   --  1)): the command words are the first Path_Length - 1 positional
   --  tokens.  At each command of the walk the first registered option (or
   --  flag, matching the node kind) with the node's spelling is taken when
   --  it is declared on the level itself or is Inheritable.  Built-in
   --  help/version flags are in scope everywhere.  Continuation nodes follow
   --  their occurrence start.  First_Out_Of_Scope is the index of the first
   --  occurrence start with no visible declaration (0 = none).
   --  @relation(FUNC-PARSE-027)
   procedure Bind_Node_Levels
     (Root_Cmd           : Root_Command_Access;
      Tree               : AST.Parse_Tree;
      Path               : Cmd.Command_Path;
      Help_Short         : Aclida.CLI.Short_Names.Optional_Short_Name;
      Version_Short      : Aclida.CLI.Short_Names.Optional_Short_Name;
      Node_Target        : out Node_Target_Array;
      First_Out_Of_Scope : out Natural)
   is
      NUL              : constant Aclida.CLI.Short_Names.Optional_Short_Name := Aclida.CLI.Short_Names.No_Short;
      Path_Len         : constant Natural := Cmd.Path_Length (Path);
      Positionals_Seen : Natural := 0;
      Start_Target     : Natural := NO_TARGET;

      --  KI-048 D-h: the version spellings are the built-in at the root level
      --  only (Level = 1). At a sub-command level they are not the built-in:
      --  they bind to a user declaration visible there, or are unknown options
      --  (llr_8_parse.40, llr_1_cmd.58).
      function Is_Builtin (Flag : AST.Parsed_Flag; Level : Positive) return Boolean is
         Name : constant String_Type := To_String_Type (AST.Get_Name (Flag));
      begin
         if Flag.Is_Long then
            return
              String_Types."=" (Name, To_String_Type ("help"))
              or else (Level = 1 and then String_Types."=" (Name, To_String_Type ("version")));
         else
            --  Help_Short is 'h' or No_Short (Builtin_Help_Short_Name). A NUL
            --  Version_Short (a user -V at the root) matches no flag name: argv
            --  holds no NUL byte, so the comparison is false, as the built-in is
            --  off. A short flag name is compared whole (no length test needed).
            return
              String_Types."=" (Name, Short_Text (Help_Short))
              or else (Level = 1 and then String_Types."=" (Name, Short_Text (Version_Short)));
         end if;
      end Is_Builtin;

      function Bind_Target
        (Level_Index : Positive; Name : String_Type; Is_Long : Boolean; Want_Flag : Boolean; Negated : Boolean)
         return Natural is
      begin
         for Level in reverse 1 .. Level_Index loop
            declare
               Level_Id : constant Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Cmd.Path_Element (Path, Level));
            begin
               for J in 1 .. Root_Cmd.Custom_Args.Count loop
                  declare
                     Reg_Arg : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
                     Matches : Boolean;
                  begin
                     if Root_Cmd.Custom_Args.Args (J).Command_Id = Level_Id
                       and then not Args.Is_Argument (Reg_Arg)
                       and then Args.Is_Flag (Reg_Arg) = Want_Flag
                       and then (Level = Level_Index or else Args.Is_Inheritable (Reg_Arg))
                     then
                        if not Is_Long then
                           Matches :=
                             Args.Get_Short_Name (Reg_Arg) /= NUL
                             and then Short_Text (Args.Get_Short_Name (Reg_Arg)) = Name;
                        elsif Negated then
                           Matches :=
                             String_Types."=" (To_String_Type (Args.Get_Name (Reg_Arg)), Name)
                             and then not Args.Has_Negation_Suppressed (Reg_Arg);
                        else
                           Matches :=
                             Length (Name) > 0
                             and then String_Types."=" (To_String_Type (Args.Get_Name (Reg_Arg)), Name);
                        end if;

                        if Matches then
                           return J;
                        end if;
                     end if;
                  end;
               end loop;
            end;
         end loop;
         return NO_TARGET;
      end Bind_Target;
   begin
      Node_Target := [others => NO_TARGET];
      First_Out_Of_Scope := 0;

      if AST.Is_Empty (Tree.Nodes) then
         return;
      end if;

      for I in AST.First_Index (Tree.Nodes) .. AST.Last_Index (Tree.Nodes) loop
         declare
            Node  : constant AST.AST_Node := AST.Element (Tree.Nodes, I);
            Level : constant Positive := 1 + Natural'Min (Positionals_Seen, Path_Len - 1);
         begin
            case Node.Kind is
               when AST.Node_Argument =>
                  Positionals_Seen := Positionals_Seen + 1;

               when AST.Node_Option   =>
                  if Node.Option_Data.Is_Continuation then
                     Node_Target (I) := Start_Target;
                  else
                     Start_Target :=
                       Bind_Target
                         (Level,
                          To_String_Type (AST.Get_Name (Node.Option_Data)),
                          Node.Option_Data.Is_Long,
                          Want_Flag => False,
                          Negated   => False);
                     if Start_Target = NO_TARGET then
                        Start_Target := OUT_OF_SCOPE_TARGET;
                        if First_Out_Of_Scope = 0 then
                           First_Out_Of_Scope := I;
                        end if;
                     end if;
                     Node_Target (I) := Start_Target;
                  end if;

               when AST.Node_Flag     =>
                  Start_Target :=
                    Bind_Target
                      (Level,
                       To_String_Type (AST.Get_Name (Node.Flag_Data)),
                       Node.Flag_Data.Is_Long,
                       Want_Flag => True,
                       Negated   => not Node.Flag_Data.Present);
                  --  A built-in spelling is the built-in unless a
                  --  sub-command declares it at a visible level
                  --  (FUNC-PARSE-027 amended, KI-024). A version spelling is
                  --  the built-in at the root level only (KI-048 D-h).
                  if Is_Builtin (Node.Flag_Data, Level)
                    and then (Start_Target = NO_TARGET
                              or else Path_Depth (Path, Root_Cmd.Custom_Args.Args (Start_Target).Command_Id) = 0)
                  then
                     Start_Target := BUILTIN_TARGET;
                  else
                     if Start_Target = NO_TARGET then
                        Start_Target := OUT_OF_SCOPE_TARGET;
                        if First_Out_Of_Scope = 0 then
                           First_Out_Of_Scope := I;
                        end if;
                     end if;
                  end if;
                  Node_Target (I) := Start_Target;

               when others            =>
                  null;
            end case;
         end;
      end loop;
   end Bind_Node_Levels;

   ---------------------------------------------------------------------------
   --  AST to Handles Synchronizer (Extracted from Run)
   ---------------------------------------------------------------------------

   procedure Sync_AST_To_Handles
     (Root_Cmd            : Root_Command_Access;
      Resolved_Cmd_Id     : Cmd.Command_Id;
      Parse_Tree          : AST.Parse_Tree;
      Native_Argv         : Native_Vectors.Vector;
      Lexed_Argv          : Str_Vec.Vector;
      Remaining_Args      : Natural;
      Context             : in out Ctx.Execution_Context;
      Diags               : in out Diag.Diagnostic_List;
      First_Surplus_Index : out Natural;
      Node_Target         : Node_Target_Array;
      Occurrence_Log      : out Occurrence_Log_Type;
      First_Repeat_Node   : out Natural;
      First_Of_Repeat     : out Natural;
      Context_Overflow    : out String_Type) is
   begin
      Occurrence_Log.Last := 0;
      Context_Overflow := Empty_String;
      First_Repeat_Node := 0;
      First_Of_Repeat := 0;

      --  Step 7.3: Bind positional tokens onto registered
      --  positional arguments in declaration order.  Tokens left over once
      --  every positional is at its maximum are surplus: the first one is
      --  reported through First_Surplus_Index (0 = all bound).
      --  @relation(FUNC-PARSE-023)
      declare
         Next_Positional_Index : Natural := Remaining_Args;
      begin
         for J in 1 .. Root_Cmd.Custom_Args.Count loop
            if Root_Cmd.Custom_Args.Args (J).Command_Id = Cmd.Command_Id_Extended (Resolved_Cmd_Id)
              and then Args.Is_Argument (Root_Cmd.Custom_Args.Args (J).Arg)
            then
               declare
                  Reg_Arg          : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
                  Remaining_Tokens : constant Natural :=
                    (if Next_Positional_Index <= Parse_Tree.Argument_Count
                     then Parse_Tree.Argument_Count - Next_Positional_Index + 1
                     else 0);
                  Min_For_Arg      : constant Natural := Ari.Minimum_Required (Args.Get_Arity (Reg_Arg));
                  Min_For_Later    : constant Natural :=
                    Minimum_Remaining_Positionals (Root_Cmd, Resolved_Cmd_Id, J + 1);
                  Max_For_Arg      : constant Natural := Ari.Maximum_Allowed (Args.Get_Arity (Reg_Arg));
                  Assign_Count     : constant Natural :=
                    (if Remaining_Tokens = 0
                     then 0
                     elsif Remaining_Tokens >= Min_For_Arg + Min_For_Later
                     then Natural'Min (Max_For_Arg, Remaining_Tokens - Min_For_Later)
                     else Natural'Min (Max_For_Arg, Remaining_Tokens));
               begin
                  for K in 1 .. Assign_Count loop
                     declare
                        Positional_Value : constant String_Type :=
                          To_String_Type (AST.Get_Argument (Parse_Tree, Next_Positional_Index));
                        Value_Loc        : constant Source_Loc :=
                          AST.Get_Argument_Loc (Parse_Tree, Next_Positional_Index);
                     begin
                        Next_Positional_Index := Next_Positional_Index + 1;
                        Run_Locations (J).Append (Arg_Location'(Word => Aclida.CLI.Parsing.No_Loc, Value => Value_Loc));
                        --  A supplied positional is a command-line value (ADR-0043 D15)
                        Args.Set_Value_Source (Reg_Arg.all, Aclida.CLI.Value_Source.CLI);
                        --  The first supplied value sets the state (ADR-0043 D15)
                        if K = 1 then
                           Args.Set_Value_State
                             (Reg_Arg.all,
                              (if Is_Empty (Positional_Value)
                               then Aclida.CLI.Value_State.Empty
                               else Aclida.CLI.Value_State.Given));
                        end if;

                        --  A registry-aware selector reports rejection through
                        --  Rejection_Message instead of raising (A68); the
                        --  parser emits the standard invalid-value diagnostic
                        --  and consults Add_Value_From_String only when the
                        --  query is empty.
                        Note_Sensitive_Value (Reg_Arg, Positional_Value);
                        declare
                           Reserve   : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                           Rejection : constant String_Type :=
                             To_String_Type
                               (Args.Rejection_Message
                                  (Reg_Arg.all, Lexed_Text (Lexed_Argv, Positional_Value, Token_Origin (Value_Loc))));
                        begin
                           if not Is_Empty (Rejection) then
                              declare
                                 D : Diag.Diagnostic;
                              begin
                                 if Args.Is_Sensitive (Reg_Arg) then
                                    --  A84 message masking; A86 redacts the
                                    --  value token in the snippet, so the span
                                    --  and suggestion stay.
                                    D :=
                                      Diag.Error
                                        ("invalid-value",
                                         I18n_Calls.Tr_Text
                                           (Msgid   => "the value of '{0}' is not valid",
                                            Ctxt    => "error",
                                            Params  =>
                                              [1 =>
                                                 I18n_Calls.To_Param
                                                   (Aclida.CLI.String_Type_Text.Message_Text_Of
                                                      (Sensitive_Source_Label (Reg_Arg, Empty_String, Empty_String)))],
                                            Default =>
                                              Aclida.CLI.String_Type_Text.Message_Text_Of
                                                (To_String_Type ("the value of ")
                                                 & Quoted (Sensitive_Source_Label (Reg_Arg, Empty_String, Empty_String))
                                                 & To_String_Type (" is not valid"))));
                                 else
                                    D :=
                                      Diag.Error
                                        ("invalid-value", Aclida.CLI.String_Type_Text.Message_Text_Of (Rejection));
                                 end if;
                                 Diag.Add_Span
                                   (D,
                                    Span_Of
                                      (Value_Loc,
                                       Diag.Primary,
                                       I18n_Calls.Tr_Text
                                         (Msgid   => "for the argument '{0}'",
                                          Ctxt    => "label",
                                          Params  =>
                                            [1 =>
                                               I18n_Calls.To_Param
                                                 (Aclida.CLI.String_Type_Text.Message_Text_Of
                                                    (Display_Name (Reg_Arg)))],
                                          Default =>
                                            Aclida.CLI.String_Type_Text.Message_Text_Of
                                              (To_String_Type ("for the argument ")
                                               & Quoted (Display_Name (Reg_Arg))))));
                                 Add_Value_Suggestion (D, Reg_Arg, Positional_Value, Root_Cmd.Suggestion_Settings);
                                 Append_Reserved (Diags, D, Reserve);
                                 Run_Conversion_Failed (J) := True;
                              end;
                           else
                              declare
                                 Outcome : Aclida.CLI.Types.Validation_Result;
                              begin
                                 Args.Add_Value_From_Ingress
                                   (Reg_Arg.all,
                                    Lexed_Text (Lexed_Argv, Positional_Value, Token_Origin (Value_Loc)),
                                    Native_Value (Native_Argv, To_UTF_8 (Positional_Value), Token_Origin (Value_Loc)),
                                    Outcome);
                                 if Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome) then
                                    --  A conversion error, on the value token
                                    --  (FUNC-DIAG-001); no arity error follows it
                                    --  (KI-023).
                                    declare
                                       D : Diag.Diagnostic;
                                    begin
                                       --  A84/A86: an effectively sensitive value
                                       --  keeps the value-free generic here too.
                                       if Args.Is_Sensitive (Reg_Arg) then
                                          D :=
                                            Diag.Error
                                              ("invalid-value",
                                               I18n_Calls.Tr_Text
                                                 (Msgid   => "the value of '{0}' is not valid",
                                                  Ctxt    => "error",
                                                  Params  =>
                                                    [1 =>
                                                       I18n_Calls.To_Param
                                                         (Aclida.CLI.String_Type_Text.Message_Text_Of
                                                            (Sensitive_Source_Label
                                                               (Reg_Arg, Empty_String, Empty_String)))],
                                                  Default =>
                                                    Aclida.CLI.String_Type_Text.Message_Text_Of
                                                      (To_String_Type ("the value of ")
                                                       & Quoted
                                                           (Sensitive_Source_Label
                                                              (Reg_Arg, Empty_String, Empty_String))
                                                       & To_String_Type (" is not valid"))));
                                       else
                                          D :=
                                            Diag.Error
                                              ("invalid-value",
                                               Aclida.CLI.String_Type_Text.Message_Text_Of
                                                 (Conversion_Message (Outcome)));
                                       end if;
                                       Diag.Add_Span
                                         (D,
                                          Span_Of
                                            (Value_Loc,
                                             Diag.Primary,
                                             I18n_Calls.Tr_Text
                                               (Msgid   => "for the argument '{0}'",
                                                Ctxt    => "label",
                                                Params  =>
                                                  [1 =>
                                                     I18n_Calls.To_Param
                                                       (Aclida.CLI.String_Type_Text.Message_Text_Of
                                                          (Display_Name (Reg_Arg)))],
                                                Default =>
                                                  Aclida.CLI.String_Type_Text.Message_Text_Of
                                                    (To_String_Type ("for the argument ")
                                                     & Quoted (Display_Name (Reg_Arg))))));
                                       Add_Value_Suggestion
                                         (D, Reg_Arg, Positional_Value, Root_Cmd.Suggestion_Settings);
                                       Append_Reserved (Diags, D, Reserve);
                                       Run_Conversion_Failed (J) := True;
                                    end;
                                 end if;
                              end;
                           end if;
                        end;
                     end;
                  end loop;

               end;
            end if;
         end loop;

         First_Surplus_Index :=
           (if Next_Positional_Index in 1 .. Parse_Tree.Argument_Count then Next_Positional_Index else 0);
      end;

      --  Step 7.4: Populate flags and options from the parse tree, binding
      --  each occurrence to the declaration chosen by Step 6.1 (Node_Target,
      --  FUNC-PARSE-027) and applying the effective occurrence policy
      --  (FUNC-PARSE-025).  Occurrence bookkeeping lives in locals only
      --  (never on a handle), so nothing needs a reset between runs.
      --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-027)
      declare
         use type Aclida.CLI.Occurrences.Occurrence_Policy;

         Occ_Count          : array (1 .. Max_Custom_Args) of Natural := [others => 0];
         --  Node index of the first occurrence of each declaration (FUNC-PARSE-025)
         First_Node         : array (1 .. Max_Custom_Args) of Natural := [others => 0];
         Skip_Continuations : Boolean := False;
         Open_Entry         : Natural := 0;
         --  State of the open occurrence and the number of its entries recorded
         --  so far: an entry after the first one is a continuation (ADR-0043 D2)
         Open_State         : Aclida.CLI.Value_State.Value_State := Aclida.CLI.Value_State.Absent;
         Open_Entries       : Natural := 0;

         --  Context mirror of one counted node, one entry per value (ADR-0043 D2,
         --  D14).  The caller gives the occurrence state and whether the entry is a
         --  continuation; Ctx.Record_Occurrence checks them.  The context holds at most
         --  Ctx.Max_Options entries: the first occurrence past that capacity is recorded
         --  in Context_Overflow (by its spelling Label) and mirrored nowhere, so the
         --  caller ends the run with a usage error (llr_8_parse.53).
         procedure Mirror
           (Short            : Aclida.CLI.Short_Names.Optional_Short_Name;
            Long             : Aclida.UTF_8.UTF_8_String;
            Is_Flag_Node     : Boolean;
            Origin_Id        : Cmd.Command_Id_Extended;
            Occurrence_State : Aclida.CLI.Value_State.Value_State;
            Has_Value        : Boolean;
            Value            : Aclida.UTF_8.UTF_8_String;
            Raw              : String;
            Is_Continuation  : Boolean;
            Label            : String_Type;
            Is_Negated       : Boolean := False)
         is
            Added : Boolean;
         begin
            Ctx.Record_Occurrence
              (Ctx              => Context,
               Short            => Short,
               Long             => Long,
               Origin_Id        => Origin_Id,
               Is_Flag_Node     => Is_Flag_Node,
               Occurrence_State => Occurrence_State,
               Has_Value        => Has_Value,
               Value            => Value,
               Raw              => Raw,
               Is_Continuation  => Is_Continuation,
               Is_Negated       => Is_Negated,
               Added            => Added);
            if not Added then
               --  The first and only overflow: every binder stops at it.
               Context_Overflow := Label;
            end if;
         end Mirror;

         --  Bind one value (a field after splitting) onto the handle of
         --  Custom_Args (J): counted toward the open occurrence (Step 7.6),
         --  located, converted, mirrored.
         --  Text_Value is the text of the value as UTF-8 (the typed slice of the lexed element for
         --  an argv value, Lexed_Text; the declared text for an implicit value); Value is its String_Type view.
         procedure Bind_One_Value
           (J                   : Positive;
            Value               : String_Type;
            Text_Value          : Aclida.UTF_8.UTF_8_String;
            Word_Loc, Value_Loc : Source_Loc;
            Origin              : Value_Origin)
         with Pre => Open_Entry > 0
         is
            Reg_Arg    : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
            --  The octets the value was received as (ADR-0045 section 4), by provenance
            Raw_Octets : constant String := Native_Value (Native_Argv, To_UTF_8 (Value), Origin);
         begin
            --  Open_Entry is the entry of the open occurrence (precondition).
            Occurrence_Log.Entries (Open_Entry).Value_Count := Occurrence_Log.Entries (Open_Entry).Value_Count + 1;
            Run_Locations (J).Append (Arg_Location'(Word => Word_Loc, Value => Value_Loc));
            --  A registry-aware selector reports rejection through
            --  Rejection_Message instead of raising (A68); the parser emits
            --  the standard invalid-value diagnostic and consults
            --  Add_Value_From_String only when the query is empty.
            Note_Sensitive_Value (Reg_Arg, Value);
            declare
               Reserve   : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
               Rejection : constant String_Type := To_String_Type (Args.Rejection_Message (Reg_Arg.all, Text_Value));
            begin
               if not Is_Empty (Rejection) then
                  declare
                     D : Diag.Diagnostic;
                  begin
                     if Args.Is_Sensitive (Reg_Arg) then
                        --  A84 message masking; the A86 renderer redacts the
                        --  value token in the snippet, so the spans and the
                        --  suggestion stay (llr_15_diagnostics.7/.14).
                        D :=
                          Diag.Error
                            ("invalid-value",
                             I18n_Calls.Tr_Text
                               (Msgid   => "the value of '{0}' is not valid",
                                Ctxt    => "error",
                                Params  =>
                                  [1 =>
                                     I18n_Calls.To_Param
                                       (Aclida.CLI.String_Type_Text.Message_Text_Of
                                          (Sensitive_Source_Label (Reg_Arg, Empty_String, Empty_String)))],
                                Default =>
                                  Aclida.CLI.String_Type_Text.Message_Text_Of
                                    (To_String_Type ("the value of ")
                                     & Quoted (Sensitive_Source_Label (Reg_Arg, Empty_String, Empty_String))
                                     & To_String_Type (" is not valid"))));
                     else
                        D := Diag.Error ("invalid-value", Aclida.CLI.String_Type_Text.Message_Text_Of (Rejection));
                     end if;
                     Diag.Add_Span (D, Span_Of (Word_Loc, Diag.Secondary));
                     Diag.Add_Span (D, Span_Of (Value_Loc));
                     Add_Value_Suggestion (D, Reg_Arg, Value, Root_Cmd.Suggestion_Settings);
                     Append_Reserved (Diags, D, Reserve);
                     Run_Conversion_Failed (J) := True;
                  end;
               else
                  declare
                     Outcome : Aclida.CLI.Types.Validation_Result;
                  begin
                     Args.Add_Value_From_Ingress (Reg_Arg.all, Text_Value, Raw_Octets, Outcome);
                     if Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome) then
                        --  A conversion error: primary on the value, secondary on
                        --  the option word (FUNC-DIAG-001); no arity error follows
                        --  it (KI-023).
                        declare
                           D : Diag.Diagnostic;
                        begin
                           --  A84/A86: an effectively sensitive value keeps the
                           --  value-free generic here too.
                           if Args.Is_Sensitive (Reg_Arg) then
                              D :=
                                Diag.Error
                                  ("invalid-value",
                                   I18n_Calls.Tr_Text
                                     (Msgid   => "the value of '{0}' is not valid",
                                      Ctxt    => "error",
                                      Params  =>
                                        [1 =>
                                           I18n_Calls.To_Param
                                             (Aclida.CLI.String_Type_Text.Message_Text_Of
                                                (Sensitive_Source_Label (Reg_Arg, Empty_String, Empty_String)))],
                                      Default =>
                                        Aclida.CLI.String_Type_Text.Message_Text_Of
                                          (To_String_Type ("the value of ")
                                           & Quoted (Sensitive_Source_Label (Reg_Arg, Empty_String, Empty_String))
                                           & To_String_Type (" is not valid"))));
                           else
                              D :=
                                Diag.Error
                                  ("invalid-value",
                                   Aclida.CLI.String_Type_Text.Message_Text_Of (Conversion_Message (Outcome)));
                           end if;
                           Diag.Add_Span (D, Span_Of (Word_Loc, Diag.Secondary));
                           Diag.Add_Span (D, Span_Of (Value_Loc));
                           Add_Value_Suggestion (D, Reg_Arg, Value, Root_Cmd.Suggestion_Settings);
                           Append_Reserved (Diags, D, Reserve);
                           Run_Conversion_Failed (J) := True;
                        end;
                     end if;
                  end;
               end if;
            end;
            Mirror
              (Args.Get_Short_Name (Reg_Arg),
               Args.Get_Name (Reg_Arg),
               Is_Flag_Node     => False,
               Origin_Id        => Root_Cmd.Custom_Args.Args (J).Command_Id,
               Occurrence_State => Open_State,
               Has_Value        => True,
               Value            => Text_Value,
               Raw              => Raw_Octets,
               Is_Continuation  => Open_Entries > 0,
               Label            => Display_Name (Reg_Arg));
            Open_Entries := Open_Entries + 1;
         end Bind_One_Value;

         --  Bind one option value node onto the handle of Custom_Args (J):
         --  split on the declared delimiters, one conversion of the value,
         --  each field with its own location (FUNC-PARSE-015, ADR-0031).
         --  The first Max_Options + 1 fields suffice: that many overflow the
         --  context, and nothing after the overflow is bound.
         --  @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-030)
         procedure Bind_Option_Value (J : Positive; Value : String_Type; Word_Loc, Value_Loc : Source_Loc) is
            Delimiters : constant String_Type :=
              To_String_Type (Args.Get_Delimiters (Root_Cmd.Custom_Args.Args (J).Arg));
            Pieces     : constant Ari.Delimited_Split :=
              Ari.Split_Delimited
                (Aclida.CLI.String_Type_Text.To_UTF_8_Text (Value),
                 Aclida.CLI.String_Type_Text.To_UTF_8_Text (Delimiters),
                 Limit => Ctx.Max_Options + 1);
            Count      : constant Natural := Natural (Ari.Delimited_Field_Vectors.Length (Pieces.Fields));
         begin
            if Count = 1 then
               Bind_One_Value
                 (J,
                  Value,
                  Lexed_Text (Lexed_Argv, Value, Token_Origin (Value_Loc)),
                  Word_Loc,
                  Value_Loc,
                  Token_Origin (Value_Loc));
               return;
            end if;
            for K in 1 .. Count loop
               --  Past the capacity nothing more is bound.
               exit when not Is_Empty (Context_Overflow);
               declare
                  Field       : constant Ari.Delimited_Field := Ari.Delimited_Field_Vectors.Element (Pieces.Fields, K);
                  Field_Text  : constant String_Type := To_String_Type (Ari.Delimited_Fields.Value_Of (Field));
                  Field_Range : constant Ari.Field_Span := Ari.Delimited_Fields.Span_Of (Field);
               begin
                  Bind_One_Value
                    (J,
                     Field_Text,
                     Lexed_Text (Lexed_Argv, Field_Text, Field_Origin (Value_Loc, Field_Range)),
                     Word_Loc,
                     Field_Loc (Value_Loc, Field_Range),
                     Field_Origin (Value_Loc, Field_Range));
               end;
            end loop;
         end Bind_Option_Value;

         --  Bare occurrence of an optional-value option: bind the declared
         --  implicit values as if attached, with the command line as source
         --  (FUNC-PARSE-029).  No splitting; every value is located on the
         --  option word.
         --  @relation(FUNC-PARSE-029)
         procedure Bind_Implicit_Values (J : Positive; Word_Loc : Source_Loc) is
            Reg_Arg : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
         begin
            for K in 1 .. Args.Implicit_Count (Reg_Arg) loop
               exit when not Is_Empty (Context_Overflow);
               declare
                  --  The implicit value is UTF-8 from its factory: no String_Type to UTF-8 conversion here
                  Text : constant Aclida.UTF_8.UTF_8_String := Args.Get_Implicit_Value (Reg_Arg, K);
               begin
                  Bind_One_Value (J, To_String_Type (Text), Text, Word_Loc, Word_Loc, No_Origin);
               end;
            end loop;
            --  No implicit value: the bare occurrence is recorded once, without a
            --  value (ADR-0043 D16e, through the Record_Occurrence shim)
            if Args.Implicit_Count (Reg_Arg) = 0 then
               Mirror
                 (Args.Get_Short_Name (Reg_Arg),
                  Args.Get_Name (Reg_Arg),
                  Is_Flag_Node     => False,
                  Origin_Id        => Root_Cmd.Custom_Args.Args (J).Command_Id,
                  Occurrence_State => Aclida.CLI.Value_State.Bare,
                  Has_Value        => False,
                  Value            => "",
                  Raw              => "",
                  Is_Continuation  => False,
                  Label            => Display_Name (Reg_Arg));
            end if;
         end Bind_Implicit_Values;

         --  Apply one flag occurrence onto the handle of Custom_Args (J).
         --  A negated occurrence resets the count and records False under
         --  every policy; a positive one counts (FUNC-PARSE-010/025).
         --  @relation(FUNC-HCAA-003) @relation(FUNC-HCAA-004)
         procedure Bind_Flag (J : Positive; Present : Boolean; Word_Loc : Source_Loc) is
            Reg_Arg : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
            Outcome : Aclida.CLI.Types.Validation_Result;
         begin
            Run_Locations (J).Append (Arg_Location'(Word => Word_Loc, Value => Aclida.CLI.Parsing.No_Loc));
            if Present then
               Args.Add_Value_From_String (Reg_Arg.all, "", Outcome);
            else
               Args.Reset (Reg_Arg.all);
               Args.Set_Flag_Value (Args.Flag (Reg_Arg.all), False);
            end if;
            Mirror
              (Args.Get_Short_Name (Reg_Arg),
               Args.Get_Name (Reg_Arg),
               Is_Flag_Node     => True,
               Origin_Id        => Root_Cmd.Custom_Args.Args (J).Command_Id,
               Occurrence_State => Aclida.CLI.Value_State.Given,
               Has_Value        => False,
               Value            => "",
               Raw              => (if Present then "true" else "false"),
               Is_Continuation  => False,
               Label            => Display_Name (Reg_Arg),
               Is_Negated       => not Present);
         end Bind_Flag;

         --  Whether a built-in flag node is the version flag (its long spelling, or the version short name);
         --  the other built-in is help.
         function Is_Version_Spelling (Flag : AST.Parsed_Flag) return Boolean
         is (if Flag.Is_Long
             then String_Types."=" (To_String_Type (AST.Get_Name (Flag)), To_String_Type (Builtin_Version_Long))
             else
               String_Types."="
                 (To_String_Type (AST.Get_Name (Flag)), Short_Text (Builtin_Version_Short_Name (Root_Cmd))));

         --  The name the context records for a built-in flag node: the spelling read, as a literal (a long
         --  built-in is "help" or "version"; a short one is "h" for help, "V" for version), so no AST
         --  text is converted.
         function Builtin_Mirror_Name (Flag : AST.Parsed_Flag) return Aclida.UTF_8.UTF_8_String
         is (if Flag.Is_Long
             then (if Is_Version_Spelling (Flag) then Builtin_Version_Long else Builtin_Help_Long)
             elsif Is_Version_Spelling (Flag)
             then "V"
             else "h");

         --  State of a counted occurrence, read from its first node
         --  (ADR-0043 D1, D9): a flag is Given; an option with no value token
         --  is Bare; an empty value token is Empty; any other is Given.
         function Occurrence_State (Node : AST.AST_Node) return Aclida.CLI.Value_State.Value_State is
         begin
            if Node.Kind = AST.Node_Flag then
               return Opt.Classify_Occurrence (Is_Flag_Node => True, Has_Token => False, Token => "");
            elsif not Node.Option_Data.Has_Value then
               return Opt.Classify_Occurrence (Is_Flag_Node => False, Has_Token => False, Token => "");
            else
               return
                 Opt.Classify_Occurrence
                   (Is_Flag_Node => False,
                    Has_Token    => True,
                    Token        =>
                      Lexed_Text
                        (Lexed_Argv,
                         To_String_Type (AST.Get_Value (Node.Option_Data)),
                         Token_Origin (Node.Option_Data.Value_Loc)));
            end if;
         end Occurrence_State;
      begin
         for I in AST.First_Index (Parse_Tree.Nodes) .. AST.Last_Index (Parse_Tree.Nodes) loop
            exit when not Is_Empty (Context_Overflow);
            --  One log entry per option opening, at most one per node visited, so the
            --  log holds at most I - First nodes before node I; the AST vector is bounded
            --  by Max_Nodes (ast.ads:353, Add_* preconditions 424-466).  Makes the append
            --  below unconditional.
            pragma Loop_Invariant (Occurrence_Log.Last <= I - AST.First_Index (Parse_Tree.Nodes));
            declare
               Node   : constant AST.AST_Node := AST.Element (Parse_Tree.Nodes, I);
               Target : constant Natural := Node_Target (I);
            begin
               if Node.Kind = AST.Node_Option and then Node.Option_Data.Is_Continuation then
                  --  Values 2..n of the current occurrence
                  if not Skip_Continuations and then Target in 1 .. Root_Cmd.Custom_Args.Count then
                     Bind_Option_Value
                       (Target,
                        To_String_Type (AST.Get_Value (Node.Option_Data)),
                        Node.Option_Data.Name_Loc,
                        Node.Option_Data.Value_Loc);
                  end if;

               elsif Node.Kind = AST.Node_Option or else Node.Kind = AST.Node_Flag then
                  --  Start of an occurrence
                  Skip_Continuations := False;
                  Open_Entry := 0;
                  Open_Entries := 0;

                  if Target = BUILTIN_TARGET then
                     --  Built-in help/version flags: no handle, context
                     --  mirror only (Step 7.5 reads them from the AST).
                     if Node.Kind = AST.Node_Flag and then Node.Flag_Data.Present then
                        Mirror
                          (Aclida.CLI.Short_Names.No_Short,
                           Builtin_Mirror_Name (Node.Flag_Data),
                           Is_Flag_Node     => True,
                           Origin_Id        => Cmd.No_Command,
                           Occurrence_State => Aclida.CLI.Value_State.Given,
                           Has_Value        => False,
                           Value            => "",
                           Raw              => "true",
                           Is_Continuation  => False,
                           Label            => To_String_Type ("--") & To_String_Type (AST.Get_Name (Node.Flag_Data)));
                     end if;

                  elsif Target in 1 .. Root_Cmd.Custom_Args.Count then
                     declare
                        Reg_Arg : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (Target).Arg;
                        Policy  : constant Aclida.CLI.Occurrences.Occurrence_Policy :=
                          Args.Effective_Occurrences (Reg_Arg, Root_Cmd.Default_Occurrences);
                        Bind_It : Boolean := True;
                     begin
                        Occ_Count (Target) := Occ_Count (Target) + 1;
                        if Occ_Count (Target) = 1 then
                           First_Node (Target) := I;
                        end if;

                        if Occ_Count (Target) > 1 then
                           case Policy is
                              when Aclida.CLI.Occurrences.Single     =>
                                 --  Repeat of a Single option/flag: reported
                                 --  at Step 7.5.2 with the spelling of the
                                 --  first repeat (FUNC-PARSE-025).
                                 if First_Repeat_Node = 0 then
                                    First_Repeat_Node := I;
                                    First_Of_Repeat := First_Node (Target);
                                 end if;
                                 Bind_It := False;

                              when Aclida.CLI.Occurrences.Last_Wins  =>
                                 --  A later occurrence replaces every earlier
                                 --  value: validate the replaced values first
                                 --  (llr_8_parse.32/.34, FUNC-PARSE-025), then
                                 --  reset (dispatching reset clears typed
                                 --  vectors and flag state).
                                 if not Run_Conversion_Failed (Target) then
                                    declare
                                       Reserve  : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                                       V_Result : constant Aclida.CLI.Types.Validation_Result :=
                                         Args.Validate (Reg_Arg);
                                    begin
                                       if Validator_Raised (Reg_Arg) then
                                          Append_Reserved (Diags, Validator_Error (Reg_Arg), Reserve);
                                       elsif Aclida.CLI.Types.Validation_Results.Is_Failure (V_Result) then
                                          declare
                                             D : Diag.Diagnostic :=
                                               Diag.Error
                                                 ("invalid-value",
                                                  Aclida.Errors.Get_Message
                                                    (Aclida.CLI.Types.Validation_Results.Get_Error (V_Result)));
                                          begin
                                             Point_At_Argument (Root_Cmd, D, Target);
                                             Append_Reserved (Diags, D, Reserve);
                                          end;
                                       end if;
                                    end;
                                 end if;
                                 --  The superseded occurrences leave the context too (ADR-0043 D2 i)
                                 Ctx.Remove_Option_Entries
                                   (Context,
                                    Short     => Args.Get_Short_Name (Reg_Arg),
                                    Long      => Args.Get_Name (Reg_Arg),
                                    Origin_Id => Root_Cmd.Custom_Args.Args (Target).Command_Id);
                                 Args.Reset (Reg_Arg.all);

                              when Aclida.CLI.Occurrences.Repeatable =>
                                 null;
                           end case;
                        end if;

                        if not Bind_It then
                           Skip_Continuations := True;
                        elsif Node.Kind = AST.Node_Flag then
                           Bind_Flag (Target, Node.Flag_Data.Present, Node.Flag_Data.Loc);
                        else
                           --  Open the occurrence log entry (per-occurrence
                           --  arity, Step 7.6)
                           Occurrence_Log.Last := Occurrence_Log.Last + 1;
                           Occurrence_Log.Entries (Occurrence_Log.Last) :=
                             (Arg_Index   => Target,
                              Value_Count => 0,
                              Word_Loc    => Node.Option_Data.Name_Loc,
                              Bare        => not Node.Option_Data.Has_Value);
                           Open_Entry := Occurrence_Log.Last;
                           Open_State := Occurrence_State (Node);
                           if Node.Option_Data.Has_Value then
                              Bind_Option_Value
                                (Target,
                                 To_String_Type (AST.Get_Value (Node.Option_Data)),
                                 Node.Option_Data.Name_Loc,
                                 Node.Option_Data.Value_Loc);
                           else
                              Bind_Implicit_Values (Target, Node.Option_Data.Name_Loc);
                           end if;
                        end if;

                        --  One CLI stamp per counted occurrence, bare included (ADR-0043 D12).
                        --  The state: the last occurrence under Last_Wins (reset above),
                        --  the first under Repeatable.
                        if Bind_It then
                           Args.Set_Value_Source (Reg_Arg.all, Aclida.CLI.Value_Source.CLI);
                           --  A flag is Given on every occurrence; an option takes the state of
                           --  its first counted occurrence (Repeatable) or of its last (Last_Wins).
                           if Node.Kind = AST.Node_Flag
                             or else Policy = Aclida.CLI.Occurrences.Last_Wins
                             or else Occ_Count (Target) = 1
                           then
                              Args.Set_Value_State (Reg_Arg.all, Occurrence_State (Node));
                           end if;
                        end if;
                     end;

                  else
                     --  Out of scope (Permissive / Collector): ignored here,
                     --  collected at Step 7.4.1 in Collector mode.
                     Skip_Continuations := True;
                  end if;
               end if;
            end;
         end loop;
      end;
   end Sync_AST_To_Handles;

   ---------------------------------------------------------------------------
   --  Standalone Env Entity Binding Driver  @relation(FUNC-ENV-004)
   ---------------------------------------------------------------------------

   --  Only the entities in scope on the resolved command are read
   --  (FUNC-ENV-014): the others stay Unset and report nothing.
   --  @relation(FUNC-ENV-004) @relation(FUNC-ENV-007) @relation(FUNC-ENV-014)
   procedure Bind_Env_Entities
     (Root_Cmd        : Root_Command_Access;
      Resolved_Cmd_Id : Cmd.Command_Id;
      Diags           : in out Diag.Diagnostic_List;
      Limit           : Natural;
      Env_Rejected    : in out Boolean)
   is
      use type Aclida.CLI.Value_Source.Value_Source;
      use type Env_Internal.Binding_Action;
   begin
      for I in 1 .. Get_Env_Entity_Count (Root_Cmd) loop
         declare
            Entity   : constant Args.Argument_Access := Get_Env_Entity (Root_Cmd, I);
            Env_Name : constant String_Type := To_String_Type (Args.Get_Env_Name (Entity));
            Bound    : Boolean := False;
         begin
            if not Is_Env_Entity_In_Scope (Root_Cmd, I, Resolved_Cmd_Id)
              or else String_Types."=" (Env_Name, Empty_String)
              or else Args.Get_Value_Source (Entity) = Aclida.CLI.Value_Source.CLI
            then
               null;
            elsif Entity.all in Booleans.Boolean_Presence_Environment_Variable'Class then
               --  Presence mode: a set variable gives Presence_Means; an
               --  unset one (or an empty one without Allow_Empty_Env) gives
               --  nothing, so the source stays Unset or becomes Default
               --  (FUNC-ENV-004 amended, KI-028 point 3).
               declare
                  Presence_Means : constant Boolean :=
                    Booleans.Get_Presence_Means (Booleans.Boolean_Presence_Environment_Variable (Entity.all));
                  Lookup         : constant Env_Reader.Raw_Reading :=
                    Env_Reader.Read_Raw (String_Types.To_UTF_8 (Env_Name), Limit);
                  Reading        : constant Env.Env_Reading := Env_Reader.Reading_Of (Lookup);
                  Action         : constant Env_Internal.Binding_Action :=
                    Env_Internal.Binding_Of_Read
                      (Env_Reader.Is_Failed (Lookup),
                       Env_Class_Of (Reading.Source),
                       True,
                       Args.Has_Allow_Empty_Env (Entity));
               begin
                  if Action = Env_Internal.Reject_Failed then
                     Append_Reserved
                       (Diags,
                        Aclida.CLI.Env_Diagnostics.Read_Failed (String_Types.To_UTF_8 (Env_Name), Lookup.Code),
                        Aclida.CLI.Recording.Take_Sequence);
                     Env_Rejected := True;
                  elsif Action = Env_Internal.Bind then
                     declare
                        Reserve : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                        Outcome : Aclida.CLI.Types.Validation_Result;
                     begin
                        Args.Add_Value_From_String (Entity.all, (if Presence_Means then "true" else "false"), Outcome);
                        if Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome) then
                           Append_Reserved
                             (Diags,
                              Env_Value_Error (Entity, Env_Name, To_String_Type (Reading.Value), Outcome),
                              Reserve);
                        else
                           Args.Set_Value_Source (Entity.all, Aclida.CLI.Value_Source.Environment);
                           Bound := True;
                        end if;
                     end;
                  end if;
               end;
            else
               declare
                  Lookup  : constant Env_Reader.Raw_Reading :=
                    Env_Reader.Read_Raw (String_Types.To_UTF_8 (Env_Name), Limit);
                  Reading : constant Env.Env_Reading := Env_Reader.Reading_Of (Lookup);
                  Action  : constant Env_Internal.Binding_Action :=
                    Env_Internal.Binding_Of_Read
                      (Env_Reader.Is_Failed (Lookup),
                       Env_Class_Of (Reading.Source),
                       Args.Is_Flag (Entity),
                       Args.Has_Allow_Empty_Env (Entity));
               begin
                  if Action = Env_Internal.Reject_Failed then
                     Append_Reserved
                       (Diags,
                        Aclida.CLI.Env_Diagnostics.Read_Failed (String_Types.To_UTF_8 (Env_Name), Lookup.Code),
                        Aclida.CLI.Recording.Take_Sequence);
                     Env_Rejected := True;
                  elsif Action = Env_Internal.Reject_Oversized then
                     Append_Reserved
                       (Diags, Root_Internal.Oversized_Env_Diagnostic, Aclida.CLI.Recording.Take_Sequence);
                     Env_Rejected := True;
                  elsif Action = Env_Internal.Bind then
                     if Args.Is_Variadic (Entity) then
                        declare
                           Values : constant Text_Element_Vectors.Vector := Env_Element_Texts (Lookup.Text);
                           Stored : Boolean := False;
                        begin
                           for J in 1 .. Natural (Text_Element_Vectors.Length (Values)) loop
                              declare
                                 Reserve : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                                 Outcome : Aclida.CLI.Types.Validation_Result;
                              begin
                                 Note_Sensitive_Value (Entity, To_String_Type (Values (J)));
                                 --  ADR-0045 section 4: the field keeps its own raw octets.
                                 Args.Add_Value_From_Ingress
                                   (Entity.all, Values (J), Aclida.CLI.Env_Fields.Field_Raw (Lookup.Raw, J), Outcome);
                                 if Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome) then
                                    Append_Reserved
                                      (Diags,
                                       Env_Value_Error (Entity, Env_Name, To_String_Type (Reading.Value), Outcome),
                                       Reserve);
                                 else
                                    Stored := True;
                                 end if;
                              end;
                           end loop;
                           if Stored then
                              Args.Set_Value_Source (Entity.all, Aclida.CLI.Value_Source.Environment);
                              Bound := True;
                           end if;
                        end;
                     else
                        declare
                           Reserve : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                           Outcome : Aclida.CLI.Types.Validation_Result;
                        begin
                           Note_Sensitive_Value (Entity, To_String_Type (Reading.Value));
                           Args.Add_Value_From_Ingress (Entity.all, Lookup.Text, Lookup.Raw, Outcome);
                           if Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome) then
                              Append_Reserved
                                (Diags,
                                 Env_Value_Error (Entity, Env_Name, To_String_Type (Reading.Value), Outcome),
                                 Reserve);
                           else
                              Args.Set_Value_Source (Entity.all, Aclida.CLI.Value_Source.Environment);
                              Bound := True;
                           end if;
                        end;
                     end if;
                  end if;
               end;
            end if;

            --  llr_17_env.26: a standalone entity's custom validators (and
            --  type-level checks) run in the binding phase, once the value is
            --  converted; a failure is reported like an option's validation
            --  diagnostic (A48 masks a sensitive value).
            if Bound then
               declare
                  Reserve  : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                  V_Result : constant Aclida.CLI.Types.Validation_Result := Args.Validate (Entity);
               begin
                  if Validator_Raised (Entity) then
                     Append_Reserved (Diags, Validator_Error (Entity), Reserve);
                  elsif Aclida.CLI.Types.Validation_Results.Is_Failure (V_Result) then
                     Append_Reserved (Diags, Env_Validation_Error (Entity, Env_Name, V_Result), Reserve);
                  end if;
               end;
            end if;
         end;
      end loop;
   end Bind_Env_Entities;

   ---------------------------------------------------------------------------
   --  Declared Command Path Builder  @relation(FUNC-SHELL-003-A)
   ---------------------------------------------------------------------------

   --  Build the DECLARED command scope of an entity as a Value_Providers
   --  Command_Path.  Root-level entities yield Empty_Path; an entity declared
   --  on a subcommand yields the chain of command names from the outermost
   --  subcommand (just under the root) down to the declaring command.  The
   --  root command's own name is intentionally excluded so the path mirrors
   --  the command-line invocation tokens a provider would key on.
   --
   --  @param Root_Cmd The owning root command (carries the registry).
   --  @param Cmd_Id   The declaring command's id (may be No_Command).
   --  @return The declared scope path.
   --  @relation(FUNC-SHELL-003-A)
   function Build_Declared_Path
     (Root_Cmd : Root_Command_Access; Cmd_Id : Cmd.Command_Id_Extended) return VP.Command_Path
   is
      Path     : VP.Command_Path := VP.Empty_Path;
      Segments : String_Type_Vectors.Vector;
      Current  : Cmd.Command_Id_Extended := Cmd_Id;
   begin
      --  Walk from the declaring command up to (but excluding) the root,
      --  collecting names innermost-first.
      while Current /= Cmd.Command_Id_Extended (Root_Cmd.Root_Id) loop
         declare
            Cmd_Name : constant String_Type :=
              To_String_Type (Cmd.Get_Name (Cmd.Get_Command (Root_Cmd.Registry, Cmd.Command_Id (Current))));
         begin
            String_Type_Vectors.Append (Segments, Cmd_Name);
         end;
         Current := Cmd.Get_Parent_Command (Root_Cmd.Registry, Cmd.Command_Id (Current));
      end loop;

      --  Re-emit outermost-first to honour the documented segment order.
      for J in reverse 1 .. Natural (String_Type_Vectors.Length (Segments)) loop
         Path :=
           VP.Append_Segment
             (Path,
              String_Types.To_UTF_8 (String_Type_Vectors.Element (Segments, String_Type_Vectors.Extended_Index (J))));
      end loop;

      return Path;
   end Build_Declared_Path;

   ---------------------------------------------------------------------------
   --  Source Arity (environment / value provider)
   ---------------------------------------------------------------------------

   --  An environment or provider value list is ONE occurrence of a Single or
   --  Last_Wins option: its length is checked against the per-occurrence
   --  arity.  For a Repeatable option each value is one occurrence of one
   --  value (already converted one by one), so no list-level check runs.
   --  Positionals and flags are not concerned.  The fragment carries counts
   --  only (redaction-safe).
   --  @relation(FUNC-PARSE-024) @relation(FUNC-SHELL-002-H)
   procedure Validate_Source_Arity
     (Root_Cmd    : Root_Command_Access;
      Entity      : Args.Argument_Access;
      Count       : Natural;
      Source_Note : Translated_Text;
      Diags       : in out Diag.Diagnostic_List)
   is
      use type Aclida.CLI.Occurrences.Occurrence_Declaration;
   begin
      if Args.Is_Option (Entity)
        and then Args.Effective_Occurrences (Entity, Root_Cmd.Default_Occurrences) /= Aclida.CLI.Occurrences.Repeatable
      then
         declare
            Result : constant Ari.Arity_Result := Ari.Validate_Arity (Args.Get_Arity (Entity), Count);
         begin
            if not Ari.Is_Valid_Of (Result) then
               declare
                  Reserve : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                  D       : Diag.Diagnostic := Arity_Error (Entity, To_String_Type (Ari.Error_Message_Of (Result)));
               begin
                  Diag.Add_Note (D, Source_Note);
                  Append_Reserved (Diags, D, Reserve);
               end;
            end if;
         end;
      end if;
   end Validate_Source_Arity;

   ---------------------------------------------------------------------------
   --  Source Elements (environment / value provider)
   ---------------------------------------------------------------------------

   --  Bind the elements of one environment variable (after ':' decoding) or
   --  of one provider answer onto Entity: split -> count -> convert, as on
   --  the command line (ADR-0031 principle 1).  Each element is split on the
   --  declared delimiters; every field is converted through
   --  Add_Value_From_String.  Arity: a Single / Last_Wins option checks the
   --  TOTAL field count (the whole source is one occurrence); a Repeatable
   --  option with delimiters checks each element's field count (each element
   --  is one occurrence); a Repeatable option without delimiters is not
   --  checked.  Implicit values never apply here (no bare element).
   --  Env_Var names the variable for the conversion diagnostic ("" for a
   --  provider, whose diagnostic carries Source_Note).  Stamp_Always: keep
   --  counting the arity when a conversion failed (multi-element sources).
   --  The source is stamped only when a value was stored (ADR-0043 D18): a
   --  provider answer with no value leaves the entity Unset, so the default
   --  applies.
   --  @relation(FUNC-SHELL-002-H) @relation(FUNC-SHELL-003-F) @relation(FUNC-PARSE-015)
   package Raw_Element_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, String);

   --  The raw octets of each element of an environment value (ADR-0045 section 4): one
   --  element for a single value, one per ':' field for a multi-value binding.
   function Env_Element_Raws (Raw : String; Multi : Boolean) return Raw_Element_Vectors.Vector is
      Result : Raw_Element_Vectors.Vector;
   begin
      if Multi then
         for J in 1 .. Aclida.CLI.Env_Fields.Field_Count (Raw) loop
            Result.Append (Aclida.CLI.Env_Fields.Field_Raw (Raw, J));
         end loop;
      else
         Result.Append (Raw);
      end if;
      return Result;
   end Env_Element_Raws;

   procedure Bind_Source_Elements
     (Root_Cmd     : Root_Command_Access;
      Entity       : Args.Argument_Access;
      Elements     : Text_Element_Vectors.Vector;
      Source       : Aclida.CLI.Value_Source.Value_Source;
      Source_Note  : Translated_Text;
      Env_Var      : String_Type;
      Env_Value    : String_Type := Empty_String;
      Stamp_Always : Boolean;
      Source_Label : String_Type := Empty_String;
      Element_Raws : Raw_Element_Vectors.Vector := Raw_Element_Vectors.Empty_Vector;
      Diags        : in out Diag.Diagnostic_List)
   is
      use type Aclida.CLI.Occurrences.Occurrence_Declaration;
      Repeatable : constant Boolean :=
        Args.Is_Option (Entity)
        and then Args.Effective_Occurrences (Entity, Root_Cmd.Default_Occurrences) = Aclida.CLI.Occurrences.Repeatable;
      Total      : Natural := 0;
      Stored     : Boolean := False;
      Failed     : Boolean := False;
      Index      : Natural := 0;
   begin
      for Element of Elements loop
         Index := Index + 1;
         Note_Sensitive_Value (Entity, To_String_Type (Element));
         declare
            Fields : constant Text_Element_Vectors.Vector := Split_Element_Texts (Entity, Element);
            Count  : constant Natural := Natural (Text_Element_Vectors.Length (Fields));
         begin
            Total := Total + Count;
            for Field of Fields loop
               declare
                  Reserve : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                  Outcome : Aclida.CLI.Types.Validation_Result;
               begin
                  Note_Sensitive_Value (Entity, To_String_Type (Field));
                  --  A single-field element keeps its raw octets (ADR-0045 section 4); a
                  --  further split (declared delimiters) keeps the text of each field.
                  if Count = 1 and then Index <= Natural (Element_Raws.Length) and then Field = Element then
                     Args.Add_Value_From_Ingress (Entity.all, Field, Element_Raws (Index), Outcome);
                  else
                     Args.Add_Value_From_String (Entity.all, Field, Outcome);
                  end if;
                  if Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome) then
                     Failed := True;
                     if Length (Env_Var) > 0 then
                        Append_Reserved (Diags, Env_Value_Error (Entity, Env_Var, Env_Value, Outcome), Reserve);
                     else
                        --  llr_20_shell.14 (A84): an effectively sensitive value
                        --  must not leak through the coercion error either; emit
                        --  a generic line naming the source (the provider display
                        --  name when given) and keep the source note.
                        --  Non-sensitive provider values keep the rich coercion
                        --  message verbatim.
                        declare
                           D : Diag.Diagnostic;
                        begin
                           if Args.Is_Sensitive (Entity) then
                              declare
                                 Label : constant String_Type :=
                                   (if Length (Source_Label) > 0 then Source_Label else Display_Name (Entity));
                              begin
                                 D :=
                                   Diag.Error
                                     ("invalid-value",
                                      I18n_Calls.Tr_Text
                                        (Msgid   => "the value of '{0}' is not valid",
                                         Ctxt    => "error",
                                         Params  =>
                                           [1 =>
                                              I18n_Calls.To_Param
                                                (Aclida.CLI.String_Type_Text.Message_Text_Of (Label))],
                                         Default =>
                                           Aclida.CLI.String_Type_Text.Message_Text_Of
                                             (To_String_Type ("the value of ")
                                              & Quoted (Label)
                                              & To_String_Type (" is not valid"))));
                              end;
                           else
                              D :=
                                Diag.Error
                                  ("invalid-value",
                                   Aclida.CLI.String_Type_Text.Message_Text_Of (Conversion_Message (Outcome)));
                           end if;
                           Diag.Add_Note (D, Source_Note);
                           Append_Reserved (Diags, D, Reserve);
                        end;
                     end if;
                  else
                     Stored := True;
                  end if;
               end;
            end loop;
            --  A Repeatable delimited option: each element is one occurrence
            if Repeatable and then Args.Has_Delimiters (Entity) then
               declare
                  Result : constant Ari.Arity_Result := Ari.Validate_Arity (Args.Get_Arity (Entity), Count);
               begin
                  if not Ari.Is_Valid_Of (Result) then
                     declare
                        Reserve : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                        D       : Diag.Diagnostic :=
                          Arity_Error (Entity, To_String_Type (Ari.Error_Message_Of (Result)));
                     begin
                        Diag.Add_Note (D, Source_Note);
                        Append_Reserved (Diags, D, Reserve);
                     end;
                  end if;
               end;
            end if;
         end;
      end loop;
      --  D19: stamp as soon as one field is stored, even when a later field failed
      --  (the run still reports the conversion error; the lower sources then do not apply)
      if Stored then
         Args.Set_Value_Source (Entity.all, Source);
      end if;
      if Failed and then not Stamp_Always then
         return;
      end if;
      --  Single / Last_Wins: the whole source is ONE occurrence
      Validate_Source_Arity (Root_Cmd, Entity, Total, Source_Note, Diags);
   end Bind_Source_Elements;

   ---------------------------------------------------------------------------
   --  Pluggable Value Provider Binding Driver
   --    @relation(FUNC-SHELL-003-C) @relation(FUNC-SHELL-003-D)
   --    @relation(FUNC-SHELL-003-E) @relation(FUNC-SHELL-003-F)
   ---------------------------------------------------------------------------

   --  Consult every registered Value_Provider, in registration order, for each
   --  argument/option/flag still Unset after the CLI and environment phases.
   --  The first provider returning Found supplies the value(s) and stamps the
   --  Configuration_Provider source (first-Found-wins, no cross-provider
   --  merging).  Absent and Skipped fall through to the next provider; Failed
   --  is aggregated as a diagnostic (provider Name + entity long name only,
   --  never the resolved value) and does NOT abort — the next provider is
   --  still consulted.
   --  @relation(FUNC-SHELL-003-C) @relation(FUNC-SHELL-003-D)
   --  Raised is True when a provider raised (ADR-0042 layer 7): the consultation
   --  stops at that call and Raised_Message names the exception (llr_20_shell.54,
   --  llr_20_shell.56). The run then reports callback-error.
   procedure Bind_Config_Providers
     (Root_Cmd       : Root_Command_Access;
      Diags          : in out Diag.Diagnostic_List;
      Limit          : Natural;
      Raised         : out Boolean;
      Raised_Message : out String_Type;
      Rejected       : out Boolean)
   is
      use type Aclida.CLI.Value_Source.Value_Source;
      Provider_Count : constant Natural := Natural (Value_Provider_Vectors.Length (Root_Cmd.Value_Providers));

      --  Name of a provider through the Try boundary. A raise is recorded in
      --  Raised; the caller leaves the consultation (exit when Raised).
      procedure Read_Name (Handle : Value_Provider_Handle; Name : out String_Type) is
         Name_Raised : Boolean;
         Name_Text   : VPC.Callback_Text;
         Exc_Name    : VPC.Callback_Text;
         Exc_Message : VPC.Callback_Text;
      begin
         VPC.Try_Name (Handle.Ptr, Name_Text, Name_Raised, Exc_Name, Exc_Message);
         Name := To_String_Type (VPC.Value (Name_Text));
         if Name_Raised then
            Raised := True;
            Raised_Message :=
              Value_Provider_Raised_Message
                (To_String_Type (VPC.Value (Exc_Name)), To_String_Type (VPC.Value (Exc_Message)));
         end if;
      end Read_Name;
   begin
      Raised := False;
      Raised_Message := Empty_String;
      Rejected := False;

      if Provider_Count = 0 then
         return;
      end if;

      for J in 1 .. Root_Cmd.Custom_Args.Count loop
         exit when Raised or else Rejected;

         declare
            Entity : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
         begin
            if Args.Get_Value_Source (Entity) = Aclida.CLI.Value_Source.Unset then
               declare
                  Long_Name : constant String_Type := To_String_Type (Args.Get_Long_Name (Entity));
                  Path      : constant VP.Command_Path :=
                    Build_Declared_Path (Root_Cmd, Root_Cmd.Custom_Args.Args (J).Command_Id);
                  Resolved  : Boolean := False;
               begin
                  for P in 1 .. Provider_Count loop
                     --  A raise leaves the loop where it is read, and a rejected value is a resolved one.
                     exit when Resolved;
                     declare
                        Handle        : constant Value_Provider_Handle :=
                          Value_Provider_Vectors.Element (Root_Cmd.Value_Providers, P);
                        Result        : VP.Lookup_Result;
                        Lookup_Raised : Boolean := False;
                        Exc_Name      : VPC.Callback_Text;
                        Exc_Message   : VPC.Callback_Text;
                        --  Name is called where the binding always called it (T3-5 review P1):
                        --  Name_Param and Name_Default for a note or diagnostic, Name_Source for
                        --  the source label, Name_Run for the run's provider name.
                        Name_Param    : String_Type := Empty_String;
                        Name_Default  : String_Type := Empty_String;
                        Name_Source   : String_Type := Empty_String;
                        Name_Run      : String_Type := Empty_String;
                     begin
                        VPC.Try_Lookup
                          (Handle.Ptr,
                           String_Types.To_UTF_8 (Long_Name),
                           Path,
                           Result,
                           Lookup_Raised,
                           Exc_Name,
                           Exc_Message);
                        if Lookup_Raised then
                           Raised := True;
                           Raised_Message :=
                             Value_Provider_Raised_Message
                               (To_String_Type (VPC.Value (Exc_Name)), To_String_Type (VPC.Value (Exc_Message)));
                           exit;
                        end if;
                        if VP.Is_Found (Result) then
                           --  A provider-reported sensitive value marks the
                           --  target argument run-sensitive (llr_20_shell.14).
                           --  The effective flag is declared OR run-provider;
                           --  Reset_Run_State drops the run half so a later Run
                           --  without a sensitive value is not over-masked.
                           if VP.Is_Sensitive (Result) and then not Args.Is_Sensitive (Entity) then
                              Root_Cmd.Provider_Sensitive (J) := True;
                              Args.Set_Sensitive (Entity.all, True);
                           end if;
                           declare
                              Vals          : constant VP.Value_Vector := VP.Values (Result);
                              --  The source of these values, for the
                              --  diagnostics (FUNC-DIAG-005)
                              Provider_Note : Translated_Text;
                              Elements      : Text_Element_Vectors.Vector;
                              Raws          : Raw_Element_Vectors.Vector;
                              --  A value above the ingress limit (A-U5b-6.2) is not bound.
                              Too_Long      : Boolean := False;
                           begin
                              --  The note names the provider twice, Params first: Name is called here,
                              --  before the note is built, as the binding always did.
                              Read_Name (Handle, Name_Param);
                              exit when Raised;
                              Read_Name (Handle, Name_Default);
                              exit when Raised;
                              Provider_Note :=
                                I18n_Calls.Tr_Text
                                  (Msgid   => "the value of '{0}' comes from the configuration provider '{1}'",
                                   Ctxt    => "note",
                                   Params  =>
                                     [1 =>
                                        I18n_Calls.To_Param
                                          (Aclida.CLI.String_Type_Text.Message_Text_Of (Display_Name (Entity))),
                                      2 =>
                                        I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Name_Param))],
                                   Default =>
                                     Aclida.CLI.String_Type_Text.Message_Text_Of
                                       (To_String_Type ("the value of ")
                                        & Quoted (Display_Name (Entity))
                                        & To_String_Type (" comes from the configuration provider ")
                                        & Quoted (Name_Default)));
                              --  A value is an external input, as an argv value is at the ingress (A-U5b-6.2):
                              --  above the limit it is rejected, and nothing is bound; within it, its text is
                              --  well-formed UTF-8 by type, and its raw octets are that text (ADR-0045 section 4).
                              for K in 1 .. VP.Length (Vals) loop
                                 declare
                                    Value : constant Aclida.UTF_8.UTF_8_String := VP.Element (Vals, K);
                                 begin
                                    if Aclida.CLI.Ingress.Length_OK (Value'Length, Limit) then
                                       Text_Element_Vectors.Append (Elements, Value);
                                       Raw_Element_Vectors.Append (Raws, Value);
                                    else
                                       Too_Long := True;
                                    end if;
                                 end;
                              end loop;
                              --  Split -> count -> convert; source arity: the
                              --  provider list is ONE occurrence of a Single /
                              --  Last_Wins option (FUNC-PARSE-024 AC10/11,
                              --  FUNC-SHELL-003-F).
                              --  The source label names the provider once, after the elements are built.
                              if Too_Long then
                                 --  The usage diagnostic of an oversized env value (Oversized_Env_Diagnostic):
                                 --  the run ends with it (Rejected).
                                 Append_Reserved
                                   (Diags,
                                    Diag.Error ("invalid-provider-value", Aclida.CLI.Ingress.Oversized_Message),
                                    Aclida.CLI.Recording.Take_Sequence);
                                 Rejected := True;
                              else
                                 Read_Name (Handle, Name_Source);
                                 exit when Raised;
                                 Bind_Source_Elements
                                   (Root_Cmd,
                                    Entity,
                                    Elements,
                                    Aclida.CLI.Value_Source.Configuration_Provider,
                                    Provider_Note,
                                    Env_Var      => Empty_String,
                                    Stamp_Always => True,
                                    Source_Label => Name_Source,
                                    Element_Raws => Raws,
                                    Diags        => Diags);
                              end if;
                           end;
                           --  The validation-failure source note must name this
                           --  provider too (llr_20_shell.15).
                           Read_Name (Handle, Name_Run);
                           exit when Raised;
                           Run_Provider_Name (J) := Name_Run;
                           Resolved := True;
                        elsif VP.Is_Failed (Result) then
                           --  Aggregate the failure but keep consulting later
                           --  providers.  Redaction: only the provider Name and
                           --  the entity long name are exposed — never a value.
                           Read_Name (Handle, Name_Param);
                           exit when Raised;
                           Read_Name (Handle, Name_Default);
                           exit when Raised;
                           declare
                              Reserve : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                              D       : Diag.Diagnostic :=
                                Diag.Error
                                  ("provider-failed",
                                   I18n_Calls.Tr_Text
                                     (Msgid   => "the configuration provider '{0}' failed for '{1}'",
                                      Ctxt    => "error",
                                      Params  =>
                                        [1 =>
                                           I18n_Calls.To_Param
                                             (Aclida.CLI.String_Type_Text.Message_Text_Of (Name_Param)),
                                         2 =>
                                           I18n_Calls.To_Param
                                             (Aclida.CLI.String_Type_Text.Message_Text_Of (Display_Name (Entity)))],
                                      Default =>
                                        Aclida.CLI.String_Type_Text.Message_Text_Of
                                          (To_String_Type ("the configuration provider ")
                                           & Quoted (Name_Default)
                                           & To_String_Type (" failed for ")
                                           & Quoted (Display_Name (Entity)))));
                           begin
                              --  A80/llr_20_shell.14: a provider whose Failed
                              --  error message embeds or references the raw
                              --  value marks the result Sensitive; keep the
                              --  value-free generic line above and suppress the
                              --  note that carries the provider's text.  A
                              --  non-sensitive Failed keeps the note verbatim.
                              if not VP.Is_Sensitive (Result) then
                                 Diag.Add_Note (D, Aclida.Errors.Get_Message (VP.Error (Result)));
                              end if;
                              Append_Reserved (Diags, D, Reserve);
                           end;
                        else
                           --  Absent or Skipped: fall through to next provider.
                           null;
                        end if;
                     end;
                  end loop;
               end;
            end if;
         end;
      end loop;
   end Bind_Config_Providers;

   -------------------------------------------------------------------------
   --  Option-Bound Environment Variable Binding Driver
   --    @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-C)
   -------------------------------------------------------------------------

   --  Consult the process environment for every Option/Argument/Flag in the
   --  custom-argument registry that is still Unset after the CLI binding
   --  phase.  The effective variable name resolves through
   --  Aclida.CLI.Environment.Resolve_Effective_Name — the single resolution
   --  point shared with help rendering and the IR dump (REQ-ENVPREF-002).
   --  Present (and Allow_Empty_Env-opted empty) variables bind in the
   --  Environment precedence slot (FUNC-SHELL-002-C: CLI → Environment →
   --  Configuration_Provider → Default); the later provider/default phases
   --  are Unset-gated, so an entity bound here is skipped automatically.
   --  Standalone Add_Environment_Variable entities keep their explicit-name-
   --  only path (Bind_Env_Entities, FUNC-ENV-004) and are intentionally NOT
   --  iterated here — prefix derivation SHALL NOT apply to them.
   --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-C)
   procedure Bind_Option_Env_Bindings
     (Root_Cmd     : Root_Command_Access;
      Diags        : in out Diag.Diagnostic_List;
      Limit        : Natural;
      Env_Rejected : in out Boolean)
   is
      use type Aclida.CLI.Value_Source.Value_Source;
      use type Env_Internal.Binding_Action;
      use type Aclida.CLI.Occurrences.Occurrence_Declaration;

      --  The source note of an environment value (FUNC-DIAG-005)
      function Env_Note (Var_Name : String_Type) return Translated_Text
      is (I18n_Calls.Tr_Text
            (Msgid   => "the value comes from the environment variable '{0}'",
             Ctxt    => "note",
             Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Var_Name))],
             Default =>
               Aclida.CLI.String_Type_Text.Message_Text_Of
                 (To_String_Type ("the value comes from the environment variable ") & Quoted (Var_Name))));
   begin
      for J in 1 .. Root_Cmd.Custom_Args.Count loop
         declare
            Entity : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
         begin
            if Args.Get_Value_Source (Entity) = Aclida.CLI.Value_Source.Unset then
               declare
                  Effective : constant String_Type :=
                    String_Types.To_String_Type
                      (Env.Resolve_Effective_Name
                         (Long_Name       => Args.Get_Long_Name (Entity),
                          Prefix          => String_Types.To_UTF_8 (Get_Env_Prefix (Root_Cmd)),
                          Env_Name        => Args.Get_Env_Name (Entity),
                          Env_Is_Explicit => Args.Is_Env_Explicit (Entity)));
               begin
                  if Length (Effective) > 0 then
                     declare
                        Lookup  : constant Env_Reader.Raw_Reading :=
                          Env_Reader.Read_Raw (String_Types.To_UTF_8 (Effective), Limit);
                        Reading : constant Env.Env_Reading := Env_Reader.Reading_Of (Lookup);
                        Action  : constant Env_Internal.Binding_Action :=
                          Env_Internal.Binding_Of_Read
                            (Env_Reader.Is_Failed (Lookup),
                             Env_Class_Of (Reading.Source),
                             Args.Is_Flag (Entity),
                             Args.Has_Allow_Empty_Env (Entity));
                     begin
                        --  FUNC-SHELL-002-F: Unset variables and empty values
                        --  without Allow_Empty_Env are treated as not provided.
                        if Action = Env_Internal.Reject_Failed then
                           Append_Reserved
                             (Diags,
                              Aclida.CLI.Env_Diagnostics.Read_Failed (String_Types.To_UTF_8 (Effective), Lookup.Code),
                              Aclida.CLI.Recording.Take_Sequence);
                           Env_Rejected := True;
                        elsif Action = Env_Internal.Reject_Oversized then
                           Append_Reserved
                             (Diags, Root_Internal.Oversized_Env_Diagnostic, Aclida.CLI.Recording.Take_Sequence);
                           Env_Rejected := True;
                        elsif Action = Env_Internal.Bind then
                           --  FUNC-SHELL-002-H: ':' decoding applies to
                           --  multi-value entities (arity maximum > 1) and
                           --  to Repeatable options (one value per
                           --  occurrence); flags keep pure presence.
                           if Args.Is_Variadic (Entity)
                             or else (Args.Is_Option (Entity)
                                      and then Args.Effective_Occurrences (Entity, Root_Cmd.Default_Occurrences)
                                               = Aclida.CLI.Occurrences.Repeatable)
                           then
                              --  FUNC-SHELL-002-H: ':' is the multi-value
                              --  delimiter; elements bind in appearance order.
                              --  The elements are then split on the declared
                              --  delimiters (second stage, FUNC-SHELL-002-H).
                              Bind_Source_Elements
                                (Root_Cmd,
                                 Entity,
                                 Env_Element_Texts (Lookup.Text),
                                 Aclida.CLI.Value_Source.Environment,
                                 Env_Note (Effective),
                                 Env_Var      => Effective,
                                 Env_Value    => To_String_Type (Reading.Value),
                                 Element_Raws => Env_Element_Raws (Lookup.Raw, Multi => True),
                                 Stamp_Always => True,
                                 Diags        => Diags);
                           else
                              --  Flags fall through the same path:
                              --  Add_Value_From_String ignores the value for
                              --  Flag entities — pure presence semantics.
                              declare
                                 Single : Text_Element_Vectors.Vector;
                              begin
                                 Text_Element_Vectors.Append (Single, Lookup.Text);
                                 Bind_Source_Elements
                                   (Root_Cmd,
                                    Entity,
                                    Single,
                                    Aclida.CLI.Value_Source.Environment,
                                    Env_Note (Effective),
                                    Env_Var      => Effective,
                                    Env_Value    => To_String_Type (Reading.Value),
                                    Element_Raws => Env_Element_Raws (Lookup.Raw, Multi => False),
                                    Stamp_Always => False,
                                    Diags        => Diags);
                              end;
                           end if;
                        end if;
                     end;
                  end if;
               end;
            end if;
         end;
      end loop;
   end Bind_Option_Env_Bindings;

   ---------------------------------------------------------------------------
   --  Declared Default Application Driver (Gap A)
   --    @relation(FUNC-SHELL-002-C)
   ---------------------------------------------------------------------------

   --  Apply each entity's declared default value(s) when no higher-priority
   --  source (CLI, Environment, Configuration_Provider) has supplied a value.
   --  Defaults re-enter the standard coercion path via Add_Value_From_String.
   --  An absent flag takes the Default source with no value (ADR-0043 D17).
   --  A value source that is not Unset (a command-line occurrence, bare or
   --  valued, or a bound environment or provider value) blocks the default.
   --  and stamp the Default source.  Covers the registered options, flags and
   --  positionals and the standalone environment entities (FUNC-ENV-004:
   --  an unset variable with a default records Value_Source.Default, KI-028)
   --  in scope on the resolved command (FUNC-ENV-014).
   --  @relation(FUNC-SHELL-002-C) @relation(FUNC-ENV-004) @relation(FUNC-ENV-014)
   procedure Apply_Defaults
     (Root_Cmd : Root_Command_Access; Resolved_Cmd_Id : Cmd.Command_Id; Diags : in out Diag.Diagnostic_List)
   is
      use type Aclida.CLI.Value_Source.Value_Source;

      procedure Apply (Entity : Args.Argument_Access) is
         Failed : Boolean := False;
      begin
         --  A flag carries a declared default (the value Get_Flag returns when it
         --  is absent; False unless declared True), so an absent flag takes the
         --  Default source with no value bound (ADR-0043 D17, clap SetTrue, click DEFAULT).
         if Args.Get_Value_Source (Entity) = Aclida.CLI.Value_Source.Unset and then Entity.all in Args.Flag'Class then
            Args.Set_Value_Source (Entity.all, Aclida.CLI.Value_Source.Default);
         end if;
         if Args.Get_Value_Source (Entity) = Aclida.CLI.Value_Source.Unset and then Args.Default_Count (Entity) > 0 then
            for I in 1 .. Args.Default_Count (Entity) loop
               declare
                  Reserve : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                  Outcome : Aclida.CLI.Types.Validation_Result;
               begin
                  Note_Sensitive_Value (Entity, To_String_Type (Args.Get_Default_Value (Entity, I)));
                  Args.Add_Value_From_String (Entity.all, Args.Get_Default_Value (Entity, I), Outcome);
                  if Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome) then
                     Failed := True;
                     --  A declared default that does not convert: a
                     --  developer error, reported with its source.  A84: a
                     --  sensitive argument keeps the value-free generic.
                     declare
                        D : Diag.Diagnostic;
                     begin
                        if Args.Is_Sensitive (Entity) then
                           D :=
                             Diag.Error
                               ("invalid-default",
                                I18n_Calls.Tr_Text
                                  (Msgid   => "the value of '{0}' is not valid",
                                   Ctxt    => "error",
                                   Params  =>
                                     [1 =>
                                        I18n_Calls.To_Param
                                          (Aclida.CLI.String_Type_Text.Message_Text_Of (Display_Name (Entity)))],
                                   Default =>
                                     Aclida.CLI.String_Type_Text.Message_Text_Of
                                       (To_String_Type ("the value of ")
                                        & Quoted (Display_Name (Entity))
                                        & To_String_Type (" is not valid"))));
                        else
                           D :=
                             Diag.Error
                               ("invalid-default",
                                Aclida.CLI.String_Type_Text.Message_Text_Of (Conversion_Message (Outcome)));
                        end if;
                        Diag.Add_Note
                          (D,
                           I18n_Calls.Tr_Text
                             (Msgid   => "the value is the default of '{0}'",
                              Ctxt    => "note",
                              Params  =>
                                [1 =>
                                   I18n_Calls.To_Param
                                     (Aclida.CLI.String_Type_Text.Message_Text_Of (Display_Name (Entity)))],
                              Default =>
                                Aclida.CLI.String_Type_Text.Message_Text_Of
                                  (To_String_Type ("the value is the default of ") & Quoted (Display_Name (Entity)))));
                        Append_Reserved (Diags, D, Reserve);
                     end;
                  end if;
               end;
            end loop;
            Args.Set_Value_Source (Entity.all, Aclida.CLI.Value_Source.Default);
            --  llr_17_env.26: a standalone entity's custom validators run on
            --  the selected default raw value too, once the environment and
            --  default binding is complete (exactly once per resolved value).
            if not Failed and then Entity.all in Args.Environment_Variable'Class then
               declare
                  Reserve  : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                  V_Result : constant Aclida.CLI.Types.Validation_Result := Args.Validate (Entity);
               begin
                  if Validator_Raised (Entity) then
                     Append_Reserved (Diags, Validator_Error (Entity), Reserve);
                  elsif Aclida.CLI.Types.Validation_Results.Is_Failure (V_Result) then
                     Append_Reserved
                       (Diags,
                        Env_Validation_Error (Entity, To_String_Type (Args.Get_Env_Name (Entity)), V_Result),
                        Reserve);
                  end if;
               end;
            end if;
         end if;
      end Apply;
   begin
      for J in 1 .. Root_Cmd.Custom_Args.Count loop
         Apply (Root_Cmd.Custom_Args.Args (J).Arg);
      end loop;
      for J in 1 .. Get_Env_Entity_Count (Root_Cmd) loop
         if Is_Env_Entity_In_Scope (Root_Cmd, J, Resolved_Cmd_Id) then
            Apply (Get_Env_Entity (Root_Cmd, J));
         end if;
      end loop;
   end Apply_Defaults;

   --  Clear what a previous Run bound on this root: the values, Value_Source,
   --  flag state and occurrence count of every registered option, flag and
   --  positional (built-in ones included) and of every standalone
   --  environment entity.  The parse, the occurrence counters and the
   --  execution context are already local to each Run (KI-009).
   --  @relation(FUNC-CMD-011)
   procedure Reset_Run_State (Root_Cmd : Root_Command_Access) is
      procedure Clear (Arg : Args.Argument_Access) is
      begin
         Args.Reset (Arg.all);
         Args.Set_Value_Source (Arg.all, Aclida.CLI.Value_Source.Unset);
      end Clear;
   begin
      for I in 1 .. Root_Cmd.Custom_Args.Count loop
         Clear (Root_Cmd.Custom_Args.Args (I).Arg);
         --  Provider sensitivity is run-scoped, not part of the argument's
         --  declaration: drop it so the next Run starts from the declared flag
         --  alone (llr_20_shell.14).  An application-declared sensitive
         --  argument is never entered here and is left untouched.
         if Root_Cmd.Provider_Sensitive (I) then
            Args.Set_Sensitive (Root_Cmd.Custom_Args.Args (I).Arg.all, False);
            Root_Cmd.Provider_Sensitive (I) := False;
         end if;
      end loop;
      for I in 1 .. Get_Env_Entity_Count (Root_Cmd) loop
         Clear (Get_Env_Entity (Root_Cmd, I));
      end loop;
   end Reset_Run_State;

   --  Run core shared by the two public Run overloads: dispatches Raw_Argv
   --  (user tokens only, no program-name slot) through shortcut expansion,
   --  early exits, lexing, parsing, resolution, and handler dispatch.
   --  @relation(FUNC-CMD-011) @relation(REQ-TOPIC-004) @relation(REQ-TOPIC-009)
   ---------------------------------------------------------------------------
   --  Parse Diagnostics (ADR-0030)
   ---------------------------------------------------------------------------

   --  N without the leading blank of 'Image.
   function Image (N : Natural) return String_Type is
      Img : constant String := N'Image;
   begin
      return To_String_Type (Img (Img'First + 1 .. Img'Last));
   end Image;

   --  Argv location of the option word (or flag word) of Node.
   function Word_Loc (Node : AST.AST_Node) return Source_Loc
   is (if Node.Kind = AST.Node_Option then Node.Option_Data.Name_Loc else Node.Flag_Data.Loc);

   --  A surplus positional token (FUNC-PARSE-023, amended by KI-007).  When
   --  the token directly follows an option occurrence that took all its
   --  values, the diagnostic points at that option and tells how to give
   --  more values: repeat the option, or use the list form when the option
   --  declares delimiters (joined with the canonical one, FUNC-PARSE-015).
   --  The "takes N values per occurrence" note is emitted only when it is
   --  true: a separate-form occurrence of an option that captures the
   --  following words or takes one value (tech spec §4.7.4).
   --  @relation(FUNC-PARSE-023) @relation(FUNC-DIAG-010) @relation(FUNC-PARSE-015)
   function Build_Unexpected_Argument
     (Root_Cmd : Root_Command_Access; Tree : AST.Parse_Tree; Node_Target : Node_Target_Array; Position : Positive)
      return Diag.Diagnostic
   is
      Token      : constant String_Type := To_String_Type (AST.Get_Argument (Tree, Position));
      Loc        : constant Source_Loc := AST.Get_Argument_Loc (Tree, Position);
      D          : Diag.Diagnostic :=
        Diag.Error
          ("unexpected-argument",
           I18n_Calls.Tr_Text
             (Msgid   => "unexpected argument '{0}'",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Token))],
              Default =>
                Aclida.CLI.String_Type_Text.Message_Text_Of
                  (To_String_Type ("unexpected argument ") & Quoted (Token))));
      Node_Index : Natural := 0;
   begin
      Diag.Add_Span (D, Span_Of (Loc));

      for I in AST.First_Index (Tree.Nodes) .. AST.Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST.AST_Node := AST.Element (Tree.Nodes, I);
         begin
            if Node.Kind = AST.Node_Argument and then Node.Arg_Data.Position = Position then
               Node_Index := I;
               exit;
            end if;
         end;
      end loop;

      if Node_Index > 1 then
         declare
            Prev : constant AST.AST_Node := AST.Element (Tree.Nodes, Node_Index - 1);
         begin
            if Prev.Kind = AST.Node_Option
              and then Prev.Option_Data.Has_Value
              and then Prev.Option_Data.Value_Loc.Arg + 1 = Loc.Arg
              and then Node_Target (Node_Index - 1) in 1 .. Root_Cmd.Custom_Args.Count
            then
               declare
                  Start     : Positive := Node_Index - 1;
                  Reg_Arg   : constant Args.Argument_Access :=
                    Root_Cmd.Custom_Args.Args (Node_Target (Node_Index - 1)).Arg;
                  Max       : constant Positive := Option_Max_Values (Reg_Arg);
                  Delimited : constant Boolean := Args.Has_Delimiters (Reg_Arg);
               begin
                  while Start > AST.First_Index (Tree.Nodes)
                    and then AST.Element (Tree.Nodes, Start).Kind = AST.Node_Option
                    and then AST.Element (Tree.Nodes, Start).Option_Data.Is_Continuation
                  loop
                     Start := Start - 1;
                  end loop;

                  declare
                     Opt_Node      : constant AST.AST_Node := AST.Element (Tree.Nodes, Start);
                     Spelling      : constant String_Type := Node_Spelling (Opt_Node);
                     Typed         : constant String_Type := Typed_Name (Spelling, Reg_Arg);
                     --  Separate form: the first value is another argv
                     --  element than the option word
                     Separate_Form : constant Boolean :=
                       Opt_Node.Option_Data.Value_Loc.Arg /= Opt_Node.Option_Data.Name_Loc.Arg;
                     Add_Note      : constant Boolean :=
                       Separate_Form and then (Args.Captures_Following_Words (Reg_Arg) or else Max = 1);
                  begin
                     Diag.Add_Span (D, Span_Of (Word_Loc (Opt_Node), Diag.Secondary));
                     if Delimited then
                        --  The list form: the value words of the occurrence
                        --  and the surplus token, joined by the canonical
                        --  delimiter
                        declare
                           Wide  : constant Wide_Wide_String :=
                             Aclida.CLI.Conversion_Boundary.To_Wide (To_String_Type (Args.Get_Delimiters (Reg_Arg)));
                           Joint : constant String_Type := From_Wide_Wide_String (Wide (Wide'First .. Wide'First));
                           List  : String_Type := Spelling & To_String_Type (" ");
                        begin
                           for K in Start .. Node_Index - 1 loop
                              List := List & AST.Get_Value (AST.Element (Tree.Nodes, K).Option_Data) & Joint;
                           end loop;
                           List := List & Token;
                           Diag.Add_Help
                             (D,
                              I18n_Calls.Tr_Text
                                (Msgid   => "repeat the option or use a list: '{0}'",
                                 Ctxt    => "help",
                                 Params  =>
                                   [1 =>
                                      I18n_Calls.To_Param
                                        (I18n_Calls.Opaque (Aclida.CLI.String_Type_Text.Message_Text_Of (List)))],
                                 Default =>
                                   Aclida.CLI.String_Type_Text.Message_Text_Of
                                     (To_String_Type ("repeat the option or use a list: ") & Quoted (List))));
                        end;
                     else
                        declare
                           Again : constant String_Type := Spelling & To_String_Type (" ") & Token;
                        begin
                           Diag.Add_Help
                             (D,
                              I18n_Calls.Tr_Text
                                (Msgid   => "repeat the option: '{0}'",
                                 Ctxt    => "help",
                                 Params  =>
                                   [1 =>
                                      I18n_Calls.To_Param
                                        (I18n_Calls.Opaque (Aclida.CLI.String_Type_Text.Message_Text_Of (Again)))],
                                 Default =>
                                   Aclida.CLI.String_Type_Text.Message_Text_Of
                                     (To_String_Type ("repeat the option: ") & Quoted (Again))));
                        end;
                     end if;
                     if Add_Note then
                        Diag.Add_Note
                          (D,
                           I18n_Calls.Tr_Text_Plural
                             (Msgid        => "option {0} takes one value per occurrence",
                              Msgid_Plural => "option {0} takes {1} values per occurrence",
                              Ctxt         => "note",
                              N            => Max,
                              Params       =>
                                [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Typed)),
                                 2 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Image (Max)))],
                              Default      =>
                                Aclida.CLI.String_Type_Text.Message_Text_Of
                                  (To_String_Type ("option ")
                                   & Typed
                                   & (if Max = 1
                                      then To_String_Type (" takes one value per occurrence")
                                      else
                                        To_String_Type (" takes ")
                                        & Image (Max)
                                        & To_String_Type (" values per occurrence")))));
                     end if;
                  end;
               end;
            end if;
         end;
      end if;

      return D;
   end Build_Unexpected_Argument;

   --  A second occurrence of a Single option or flag (FUNC-PARSE-025): the
   --  primary span on it, a secondary one on the first occurrence, and a
   --  note when the two spellings differ ('--verbose' / '--no-verbose',
   --  KI-029).  @relation(FUNC-PARSE-025) @relation(FUNC-DIAG-010)
   function Build_Repeated_Option
     (Tree : AST.Parse_Tree; First_Index : Positive; Repeat_Index : Positive) return Diag.Diagnostic
   is
      First_Node  : constant AST.AST_Node := AST.Element (Tree.Nodes, First_Index);
      Repeat_Node : constant AST.AST_Node := AST.Element (Tree.Nodes, Repeat_Index);
      First_Word  : constant String_Type := Node_Spelling (First_Node);
      Repeat_Word : constant String_Type := Node_Spelling (Repeat_Node);
      D           : Diag.Diagnostic :=
        Diag.Error
          ("repeated-option",
           I18n_Calls.Tr_Text
             (Msgid   => "option {0} cannot be used more than once",
              Ctxt    => "error",
              Params  =>
                [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Typed_Name (Repeat_Word)))],
              Default =>
                Aclida.CLI.String_Type_Text.Message_Text_Of
                  (To_String_Type ("option ")
                   & Typed_Name (Repeat_Word)
                   & To_String_Type (" cannot be used more than once"))));
   begin
      Diag.Add_Span
        (D,
         Span_Of
           (Word_Loc (First_Node),
            Diag.Secondary,
            I18n_Calls.Tr_Text
              (Msgid => "first occurrence", Ctxt => "label", Params => [], Default => "first occurrence")));
      Diag.Add_Span
        (D,
         Span_Of
           (Word_Loc (Repeat_Node),
            Diag.Primary,
            I18n_Calls.Tr_Text
              (Msgid => "second occurrence", Ctxt => "label", Params => [], Default => "second occurrence")));
      if not String_Types."=" (First_Word, Repeat_Word) then
         Diag.Add_Note
           (D,
            I18n_Calls.Tr_Text
              (Msgid   => "'{0}' and '{1}' set the same option",
               Ctxt    => "note",
               Params  =>
                 [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (First_Word)),
                  2 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Repeat_Word))],
               Default =>
                 Aclida.CLI.String_Type_Text.Message_Text_Of
                   (Quoted (First_Word)
                    & To_String_Type (" and ")
                    & Quoted (Repeat_Word)
                    & To_String_Type (" set the same option"))));
      end if;
      Diag.Add_Help
        (D,
         I18n_Calls.Tr_Text
           (Msgid => "remove one of them", Ctxt => "help", Params => [], Default => "remove one of them"));
      return D;
   end Build_Repeated_Option;

   --  Whether the root declares at least one sub-command of its own, that is
   --  a child which is not one of the framework's built-ins.  The built-in
   --  help/version registration is re-evaluated on every Run (W5-Q1), so on a
   --  later Run the framework's own children (completion, __complete,
   --  __dump-registry) must not count as application declarations.
   function Has_Application_Subcommand (Root_Cmd : Root_Command_Access) return Boolean is
      Root_Value : constant Cmd.Command := Cmd.Get_Command (Root_Cmd.Registry, Root_Cmd.Root_Id);
   begin
      for I in 1 .. Cmd.Subcommand_Count (Root_Value) loop
         declare
            Sub_Id     : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (Root_Value, I);
            Sub_Id_Ext : constant Cmd.Command_Id_Extended := Cmd.Command_Id_Extended (Sub_Id);
         begin
            if Sub_Id_Ext /= Root_Cmd.Builtins.Help_Id
              and then Sub_Id_Ext /= Root_Cmd.Builtins.Version_Id
              and then Sub_Id_Ext /= Root_Cmd.Builtins.Completion_Id
              and then Sub_Id_Ext /= Root_Cmd.Builtins.Complete_Id
              and then Sub_Id_Ext /= Root_Cmd.Builtins.Dump_Id
            then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Has_Application_Subcommand;

   --  The diagnostics that a handler or a hook reported (FUNC-DIAG-009; the
   --  unknown-target error of the built-in help command is one): their handle
   --  points become spans, then they are removed from the reported list and
   --  returned, in the order they were reported, each with its recording number.
   function Take_Reported_Diagnostics (Root_Cmd : Root_Command_Access) return Diag.Diagnostic_List is
      Reported : constant Diag.Diagnostic_List := Diag.Reported;
      Result   : Diag.Diagnostic_List := Diag.Empty_List;
   begin
      for K in 1 .. Diag.Length (Reported) loop
         declare
            D : Diag.Diagnostic := Diag.Element (Reported, K);
         begin
            for P in 1 .. Diag.Pending_Count (D) loop
               declare
                  Point : constant Diag.Pending_Point := Diag.Pending_At (D, P);
                  J     : constant Natural := Index_Of (Root_Cmd, Point.Handle);
               begin
                  if J > 0 then
                     Point_At_Argument (Root_Cmd, D, J, Point.Primary, Point.Label);
                  end if;
               end;
            end loop;
            Diag.Clear_Pending (D);
            Diag.Append (Result, D);
         end;
      end loop;
      Diag.Clear_Reported;
      return Result;
   end Take_Reported_Diagnostics;

   --  Writes the diagnostics of List, in order, each as Emit_Diagnostic renders it.
   procedure Emit_Each (List : Diag.Diagnostic_List) is
   begin
      for K in 1 .. Diag.Length (List) loop
         Emit_Diagnostic (Diag.Element (List, K));
      end loop;
   end Emit_Each;

   --  The diagnostics of Taken (in recording order) split at the number Number of the
   --  first binding error of a post-parse failure (llr_7_exit_codes.19): Before holds
   --  those numbered before it, After the others, both in recording order.
   procedure Split_Reported
     (Taken  : Diag.Diagnostic_List;
      Number : Diag.Sequence_Number;
      Before : out Diag.Diagnostic_List;
      After  : out Diag.Diagnostic_List) is
   begin
      Before := Diag.Empty_List;
      After := Diag.Empty_List;
      for K in 1 .. Diag.Length (Taken) loop
         declare
            D   : constant Diag.Diagnostic := Diag.Element (Taken, K);
            Seq : constant Diag.Sequence_Number := Diag.Sequence (D);
         begin
            if Seq < Number then
               Diag.Append (Before, D);
            else
               Diag.Append (After, D);
            end if;
         end;
      end loop;
   end Split_Reported;

   --  First, then Second, in their order.
   function Concat (First : Diag.Diagnostic_List; Second : Diag.Diagnostic_List) return Diag.Diagnostic_List is
      Result : Diag.Diagnostic_List := First;
   begin
      for K in 1 .. Diag.Length (Second) loop
         Diag.Append (Result, Diag.Element (Second, K));
      end loop;
      return Result;
   end Concat;

   --  The diagnostics of List after its first one, in their order: the binding errors that
   --  follow the one a post-parse failure is joined to (llr_7_exit_codes.19).
   function After_First (List : Diag.Diagnostic_List) return Diag.Diagnostic_List is
      Result : Diag.Diagnostic_List := Diag.Empty_List;
   begin
      for K in 2 .. Diag.Length (List) loop
         Diag.Append (Result, Diag.Element (List, K));
      end loop;
      return Result;
   end After_First;

   --  The reported diagnostics, rendered. Failed is True when one of them is an
   --  error, and Failure_Code is the exit code of the first such error, by
   --  Error_Exit_Code for the command Id.
   procedure Emit_Reported_Diagnostics
     (Root_Cmd       : Root_Command_Access;
      Id             : Cmd.Command_Id;
      Failed         : out Boolean;
      Failure_Code   : out Exit_Code;
      Failure_Number : out Diag.Sequence_Number)
   is
      Reported : constant Diag.Diagnostic_List := Take_Reported_Diagnostics (Root_Cmd);
   begin
      Failed := False;
      Failure_Code := Exit_Success;
      Failure_Number := 0;
      if Diag.Length (Reported) = 0 then
         return;
      end if;
      Emit_Diagnostics (Reported);
      for K in 1 .. Diag.Length (Reported) loop
         declare
            D : constant Diag.Diagnostic := Diag.Element (Reported, K);
         begin
            if Diag."=" (Diag.Severity (D), Diag.Error) then
               Failed := True;
               Failure_Code := Error_Exit_Code (Root_Cmd, Id, D);
               Failure_Number := Diag.Sequence (D);
               Decide (Failure_Number);
               return;
            end if;
         end;
      end loop;
   end Emit_Reported_Diagnostics;

   --  The translator records still reported, written in the order they were
   --  recorded (llr_7_exit_codes.20).  Only the callback-error records are written
   --  here: a reported entry of another kind that no drain took is still not
   --  written, as before.  No handler: on a normal return a failure of this write
   --  propagates; on an exceptional exit its call is protected (Emergency_Finalization).
   procedure Write_Pending_Translator_Records is
      Reported : constant Diag.Diagnostic_List := Diag.Reported;
      Pending  : Diag.Diagnostic_List := Diag.Empty_List;
   begin
      for K in 1 .. Diag.Length (Reported) loop
         if Translator_Records.Contains (Diag.Sequence (Diag.Element (Reported, K))) then
            Diag.Append (Pending, Diag.Element (Reported, K));
         end if;
      end loop;
      if Diag.Length (Pending) > 0 then
         Emit_Diagnostics (Pending);
      end if;
   end Write_Pending_Translator_Records;

   --  A failure recorded before the run's help or version output, that the output
   --  does not hide (human decisions 2026-11-13): a value provider that raised, or
   --  an On_Post_Parse hook that raised or rejected. The hook failures are reported
   --  after the output when a help or version request is handled, else where the
   --  run would have stopped. Sequence is its recording number (Aclida.CLI.Recording.Take_Sequence),
   --  taken when it was recorded.
   type Run_Failure_Kind is
     (No_Failure, Provider_Callback_Raised, Post_Parse_Hook_Raised, Post_Parse_Hook_Rejected, Env_Value_Rejected);

   type Run_Failure is record
      Kind     : Run_Failure_Kind := No_Failure;
      Message  : String_Type := Empty_String;
      Sequence : Diag.Sequence_Number := 0;
   end record;

   --  The end of a handled help or version request (the flags, the bundled
   --  forms, the built-in help command), whose output is already written. First
   --  failure wins everywhere (human decisions 2026-11-13, 2026-11-14). Every
   --  failure of the run is numbered when it is recorded (Aclida.CLI.Diagnostics,
   --  Sequence_Number): the binding errors (Diags), what the hooks and the help
   --  command reported (Diag.Reported), and Pending. They are reported in the order
   --  of their numbers, and the exit code is that of the lowest-numbered error,
   --  whatever its kind: an error with its explicit code (3 for a callback error) or
   --  else the usage code, a hook rejection's own code, 3 for a callback that raised.
   --  The order is decided here by sorting on the numbers, so that it does not depend
   --  on how the reported list was built or restored. The binding errors are rendered
   --  as one block, sorted by position as usual, placed at the number of its first
   --  entry; each reported diagnostic is rendered on its own, as recorded. What a hook
   --  removed from the reported list is gone, and the numbers of the others do not
   --  change. With no failure, the request's Success code stands.
   function Builtin_Request_Exit
     (Root        : Root_Command_Access;
      Id          : Cmd.Command_Id;
      Diags       : Diag.Diagnostic_List;
      Pending     : Run_Failure;
      Hook_Raised : access Boolean;
      Success     : Exit_Code) return Exit_Code
   is

      Binding     : constant Diag.Diagnostic_List := (if Diag.Has_Errors (Diags) then Diags else Diag.Empty_List);
      Reported    : constant Diag.Diagnostic_List := Take_Reported_Diagnostics (Root);
      Has_Binding : constant Boolean := Diag.Length (Binding) > 0;
      --  An oversized bound environment value (Env_Value_Rejected) is not a pending entry: its
      --  usage diagnostic is already in Diags, so the Binding block writes it once and decides the
      --  usage exit code, as for any other binding error (a help request does not hide it).
      Has_Pending : constant Boolean := Pending.Kind not in No_Failure | Env_Value_Rejected;

      --  What is written: the block of the binding errors, one reported diagnostic,
      --  or the pending failure. Index is the entry of Reported.
      type Item_Kind is (Binding_Block, Reported_Entry, Pending_Entry);

      type Item is record
         Kind   : Item_Kind := Binding_Block;
         Index  : Natural := 0;
         Number : Diag.Sequence_Number := 0;
      end record;

      Count : constant Natural :=
        (if Has_Binding then 1 else 0) + Diag.Length (Reported) + (if Has_Pending then 1 else 0);
      Items : array (1 .. Count) of Item;
      Last  : Natural := 0;

      Result        : Exit_Code := Success;
      Result_Number : Diag.Sequence_Number := 0;
      Decided       : Boolean := False;

      procedure Add (Kind : Item_Kind; Index : Natural; Number : Diag.Sequence_Number) is
      begin
         Last := Last + 1;
         Items (Last) := (Kind, Index, Number);
      end Add;

      --  An error numbered Number with exit code Code: the lowest number decides,
      --  and the first one considered at a tie.
      procedure Consider (Number : Diag.Sequence_Number; Code : Exit_Code) is
      begin
         if not Decided or else Number < Result_Number then
            Result := Code;
            Result_Number := Number;
            Decided := True;
         end if;
      end Consider;

      Pending_Code : constant Exit_Code :=
        (if Pending.Kind = Post_Parse_Hook_Rejected then Hook_Rejection_Code (Root, Id) else Exit_Internal);
   begin
      if Has_Binding then
         Add (Binding_Block, 0, Diag.Sequence (Diag.Element (Binding, 1)));
         for K in 1 .. Diag.Length (Binding) loop
            declare
               D : constant Diag.Diagnostic := Diag.Element (Binding, K);
            begin
               if Diag."=" (Diag.Severity (D), Diag.Error) then
                  Consider (Diag.Sequence (D), Error_Exit_Code (Root, Id, D));
               end if;
            end;
         end loop;
      end if;

      for K in 1 .. Diag.Length (Reported) loop
         declare
            D : constant Diag.Diagnostic := Diag.Element (Reported, K);
         begin
            Add (Reported_Entry, K, Diag.Sequence (D));
            if Diag."=" (Diag.Severity (D), Diag.Error) then
               Consider (Diag.Sequence (D), Error_Exit_Code (Root, Id, D));
            end if;
         end;
      end loop;

      if Has_Pending then
         Add (Pending_Entry, 0, Pending.Sequence);
         Consider (Pending.Sequence, Pending_Code);
      end if;

      --  Stable insertion sort by number: the lists are short and are not
      --  assumed to be in order.
      for I in 2 .. Count loop
         declare
            Key : constant Item := Items (I);
            J   : Natural := I - 1;
         begin
            while J >= 1 and then Items (J).Number > Key.Number loop
               Items (J + 1) := Items (J);
               J := J - 1;
            end loop;
            Items (J + 1) := Key;
         end;
      end loop;

      for I in 1 .. Count loop
         case Items (I).Kind is
            when Binding_Block  =>
               Emit_Diagnostics (Binding);

            when Reported_Entry =>
               declare
                  One : Diag.Diagnostic_List := Diag.Empty_List;
               begin
                  Diag.Append (One, Diag.Element (Reported, Items (I).Index));
                  Emit_Diagnostics (One);
               end;

            when Pending_Entry  =>
               if Pending.Kind = Post_Parse_Hook_Rejected then
                  Emit_Hook_Rejection (Pending.Message);
               else
                  Report_Raised_Hook (Pending.Message, Hook_Raised);
               end if;
         end case;
      end loop;
      if Decided then
         Decide (Result_Number);
      end if;
      return Result;
   end Builtin_Request_Exit;

   --  Hook_Raised is the run's flag: set when a hook raised and was caught.
   --  Run_With_Argv owns the flag and applies the first-failure rule.
   function Run_Core
     (Root_Cmd    : Root_Command_Access;
      Raw_Argv    : Str_Vec.Vector;
      Native_Argv : Native_Vectors.Vector;
      Hook_Raised : access Boolean;
      Limit       : Natural) return Exit_Code
   is

      --  Short names for help/version (set after Setup_Builtin_Flags)
      Help_Short    : Aclida.CLI.Short_Names.Optional_Short_Name;
      Version_Short : Aclida.CLI.Short_Names.Optional_Short_Name;

      --  Shortcut expansion state.  Args_Vector is initialised from a
      --  Bind_Shortcuts call so any argv[1] rewriting happens once,
      --  before the lexer, and the resulting expansion trace flows into
      --  downstream error paths (FUNC-SHELL-011-G).  Bind_Shortcuts is
      --  a no-op when Are_Shortcuts_Enabled is False, so the cost is a
      --  single vector copy for callers that never opt in.
      --  @relation(FUNC-SHELL-011-C) @relation(FUNC-SHELL-011-G)
      Shortcut_Errors : Val.Aggregate_Result := Val.Create_Aggregate;

      Shortcut_Expanded : Boolean := False;
      Original_Shortcut : String_Type := Empty_String;
      Winning_Provider  : String_Type := Empty_String;
      --  A shortcut provider that raised (llr_20_shell.55): the run ends at the
      --  first statement that reads the argv (see Step 1-6).
      Shortcut_Outcome  : CO.Outcome := CO.Success;
      --  A value provider that raised while the arguments were bound (llr_20_shell.54).
      Provider_Raised   : Boolean := False;
      Provider_Rejected : Boolean := False;
      Provider_Message  : String_Type := Empty_String;
      --  An oversized environment value bound to an entity (Q-U3-3, A3): the run stops after the
      --  usage diagnostic, with no provider or default substitution and no handler.
      Env_Rejected      : Boolean := False;
      --  The failure that ends the run once the help or version dispatch (Step 7.5)
      --  had its say: a provider or an On_Post_Parse hook that raised, or a hook
      --  that rejected.
      Pending_Failure   : Run_Failure;
      Args_Vector       : constant Str_Vec.Vector :=
        Bind_Shortcuts
          (Root_Cmd,
           Raw_Argv,
           Shortcut_Errors,
           Shortcut_Expanded,
           Original_Shortcut,
           Winning_Provider,
           Shortcut_Outcome);
      --  The native octets of the argv the parser reads: those of the rewritten argv after a
      --  shortcut expansion (ADR-0045 section 4), else the argv as received.
      Parse_Native_Argv : constant Native_Vectors.Vector :=
        (if Shortcut_Expanded then Expanded_Native (Args_Vector, Raw_Argv, Native_Argv) else Native_Argv);
      --  The lexed argv the parser reads as text, parallel to Parse_Native_Argv (the text of a bound value
      --  is cut from its element, see Lexed_Text).
      Parse_Lexed_Argv  : constant Str_Vec.Vector := (if Shortcut_Expanded then Args_Vector else Raw_Argv);

      --  The hooks of an error point (On_Parse_Error, On_Command_Not_Found),
      --  fired before the diagnostic is printed.  Their context carries what
      --  failed: the diagnostic text (the error channel), the run's argv
      --  (metadata key "argument-vector"), the command name and, when the
      --  path is already resolved, the resolved command (T3,
      --  llr_3_hooks.10).  An Event Error does not reject the run: every hook
      --  still runs and a warning names the point (F3, llr_3_hooks.12).
      --  @relation(FUNC-HOOK-006)
      procedure Fire_Error_Hooks
        (Point         : Hks.Hook_Point_Name;
         Error_Message : String_Type;
         Command_Id    : Cmd.Command_Id_Extended := Cmd.No_Command;
         Path          : Cmd.Command_Path := Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth))
      is
         Hook_Context : Ctx.Execution_Context :=
           (if Command_Id /= Cmd.No_Command
            then Ctx.Create_Context (Cmd.Command_Id (Command_Id), Path)
            else Ctx.Create_Context);
         Outcome      : Hks.Hook_Outcome;
         Outcome_Msg  : Hks.Callback_Text;
      begin
         --  The context is fresh (Metadata_Count = 0 < Max_Metadata): the argument vector is stored first,
         --  while the count is known from its creation.
         Ctx.Set_Metadata (Hook_Context, "argument-vector", Argument_Vector_Text);
         --  Build the context from what failed: the resolved command when
         --  the path is known, else the root (the command name always names
         --  the command the error belongs to).
         if Command_Id /= Cmd.No_Command then
            Ctx.Set_Command_Name
              (Hook_Context, Cmd.Get_Name (Cmd.Get_Command (Root_Cmd.Registry, Cmd.Command_Id (Command_Id))));
         else
            Ctx.Set_Command_Name (Hook_Context, Cmd.Get_Name (Cmd.Get_Command (Root_Cmd.Registry, Root_Cmd.Root_Id)));
         end if;
         Ctx.Set_Error (Hook_Context, Aclida.CLI.String_Type_Text.Message_Text_Of (Error_Message));
         Hks.Execute_Hooks_At_Point
           (Hooks      => Root_Cmd.Engine.Hooks,
            Hook_Point => Point,
            Command_Id => (if Command_Id = Cmd.No_Command then Root_Cmd.Root_Id else Cmd.Command_Id (Command_Id)),
            Context    => Hook_Context,
            Outcome    => Outcome,
            Error_Msg  => Outcome_Msg);
         if Outcome = Hks.Outcome_Error then
            Emit_Hook_Point_Warning (Point, Outcome_Msg);
         elsif Outcome = Hks.Outcome_Callback_Raised then
            Report_Raised_Hook (Outcome_Msg, Hook_Raised);
         end if;
      end Fire_Error_Hooks;

      --  The shortcut trace as a note of D (FUNC-SHELL-011-G).
      procedure Add_Shortcut_Note (D : in out Diag.Diagnostic) is
      begin
         if Shortcut_Expanded then
            Diag.Add_Note
              (D,
               I18n_Calls.Tr_Text
                 (Msgid   => "the command line comes from the shortcut '{0}' provided by {1}",
                  Ctxt    => "note",
                  Params  =>
                    [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Original_Shortcut)),
                     2 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Winning_Provider))],
                  Default =>
                    Aclida.CLI.String_Type_Text.Message_Text_Of
                      (To_String_Type ("the command line comes from the shortcut ")
                       & Quoted (Original_Shortcut)
                       & To_String_Type (" provided by ")
                       & Winning_Provider)));
         end if;
      end Add_Shortcut_Note;

      --  True when Prefix is the leading bytes of Whole: a short name's UTF-8 text
      --  against a bare token holds exactly when the token starts with that code point.
      function Is_Prefix (Prefix : String_Type; Whole : String_Type) return Boolean
      is (String_Types.Length (Prefix) <= String_Types.Length (Whole)
          and then (for all K in 1 .. String_Types.Length (Prefix) =>
                      String_Types.Element (Prefix, K) = String_Types.Element (Whole, K)));

      --  Unknown option, shared by a spelling declared nowhere (Step 6) and
      --  an out-of-scope occurrence (Step 6.1): Name is the bare token text
      --  (no dashes), Loc its argv location, Level its command level on
      --  Path.  A spelling declared on another command gets a note (or a
      --  help line when that command comes later on the path) instead of
      --  suggestions.  @relation(FUNC-PARSE-007) @relation(FUNC-PARSE-027)
      --  @relation(FUNC-DIAG-008) @relation(FUNC-DIAG-010)
      procedure Emit_Unknown_Option
        (Name : String_Type; Is_Long : Boolean; Loc : Source_Loc; Path : Cmd.Command_Path; Level : Natural)
      is
         Spelling : constant String_Type :=
           (if Is_Long then To_String_Type ("--") & Name else To_String_Type ("-") & Name);
         D        : Diag.Diagnostic :=
           Diag.Error
             ("unknown-option",
              I18n_Calls.Tr_Text
                (Msgid   => "unknown option '{0}'",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Spelling))],
                 Default =>
                   Aclida.CLI.String_Type_Text.Message_Text_Of
                     (To_String_Type ("unknown option ") & Quoted (Spelling))));
         Owner    : Cmd.Command_Id_Extended := Cmd.No_Command;
      begin
         Fire_Error_Hooks (Hks.On_Parse_Error, Rendered (Diag.Message (D)));
         Diag.Add_Span (D, Span_Of (Loc));

         for I in 1 .. Root_Cmd.Custom_Args.Count loop
            declare
               Reg_Arg : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (I).Arg;
            begin
               if not Args.Is_Argument (Reg_Arg)
                 and then (if Is_Long
                           then String_Types."=" (To_String_Type (Args.Get_Name (Reg_Arg)), Name)
                           else Is_Prefix (Short_Text (Args.Get_Short_Name (Reg_Arg)), Name))
               then
                  Owner := Root_Cmd.Custom_Args.Args (I).Command_Id;
                  exit;
               end if;
            end;
         end loop;

         if Owner /= Cmd.No_Command then
            declare
               Owner_Name : constant String_Type :=
                 To_String_Type (Cmd.Get_Name (Cmd.Get_Command (Root_Cmd.Registry, Cmd.Command_Id (Owner))));
               Depth      : constant Natural := Path_Depth (Path, Owner);
            begin
               if Depth /= NOT_ON_PATH and then Depth > Level then
                  Diag.Add_Help
                    (D,
                     I18n_Calls.Tr_Text
                       (Msgid   => "write '{0}' after the command '{1}'",
                        Ctxt    => "help",
                        Params  =>
                          [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Spelling)),
                           2 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Owner_Name))],
                        Default =>
                          Aclida.CLI.String_Type_Text.Message_Text_Of
                            (To_String_Type ("write ")
                             & Quoted (Spelling)
                             & To_String_Type (" after the command ")
                             & Quoted (Owner_Name))));
               else
                  Diag.Add_Note
                    (D,
                     I18n_Calls.Tr_Text
                       (Msgid   => "option {0} belongs to the command '{1}'",
                        Ctxt    => "note",
                        Params  =>
                          [1 =>
                             I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Typed_Name (Spelling))),
                           2 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Owner_Name))],
                        Default =>
                          Aclida.CLI.String_Type_Text.Message_Text_Of
                            (To_String_Type ("option ")
                             & Typed_Name (Spelling)
                             & To_String_Type (" belongs to the command ")
                             & Quoted (Owner_Name))));
               end if;
            end;
         elsif Is_Long then
            Add_Suggestions
              (D,
               Sug.Suggest_Option
                 (Aclida.CLI.String_Type_Text.To_UTF_8_Text (Spelling),
                  Visible_Option_Names (Root_Cmd, Path, Level),
                  Get_Suggestion_Policy (Root_Cmd)),
               Option_Suggestion);
         end if;

         Add_Shortcut_Note (D);
         Emit_Diagnostic (D);
      end Emit_Unknown_Option;
   begin
      --  Set current root for built-in handlers
      Current_Root := Root_Cmd;

      --  Seal the shell backend registry on entry: registration is
      --  application setup time only (llr_20_shell.44).  Idempotent across
      --  repeated Runs of the same root.
      Root_Cmd.Shell_Backends_Sealed := True;

      --  What the diagnostics of this run show (ADR-0030)
      Current_Run.Argv.Clear;
      Current_Run.Argv.Append (Aclida.CLI.String_Type_Text.Message_Text_Of (Get_Name (Root_Cmd)));
      for I in 1 .. Natural (Str_Vec.Length (Args_Vector)) loop
         Current_Run.Argv.Append (Aclida.Containers.String_Vectors.Element (Args_Vector, I));
      end loop;
      Current_Run.Path.Clear;
      Current_Run.Path.Append (Aclida.CLI.String_Type_Text.Message_Text_Of (Get_Name (Root_Cmd)));
      for J in Run_Locations'Range loop
         Run_Locations (J).Clear;
      end loop;
      Run_Conversion_Failed := [others => False];
      for J in Run_Provider_Name'Range loop
         Run_Provider_Name (J) := Empty_String;
      end loop;
      Aclida.CLI.Recording.Start_Run;
      Enter_Translator_Run;

      --  Activate the translation seam at pipeline entry (FUNC-I18N-003):
      --  the root's stored callback + effective locale become the
      --  process-wide active seam, mirroring the Current_Root precedent.
      --  A null Translator installs the identity mapping, so the default
      --  Run behaviour stays byte-identical (FUNC-I18N-003).  Locale is
      --  metadata only — never passed to the callback (FUNC-I18N-002).
      --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-002)
      Aclida.CLI.I18n.Activate (Root_Cmd.Translator, Get_Locale (Root_Cmd));

      --  Steps 0 to 0.2 install the built-in surface.  The completion and the
      --  hidden dump install once per root (KI-009); the help/version
      --  sub-commands re-evaluate the "root declares a sub-command of its
      --  own" rule on every Run (W5-Q1), because Add_Subcommand stays legal
      --  after a Run; and the built-in flag spellings are re-resolved on every
      --  Run (follow-up D).  A registered built-in is never registered again
      --  and never removed.

      --  Step 0: Setup the built-in flags and re-resolve their conflict with
      --  user declarations on every Run (follow-up D).  This must happen
      --  BEFORE early-exit checks so we know which short names to check for
      --  (-h or none for help, -V or none for version).
      Setup_Builtin_Flags (Root_Cmd);

      --  Step 0.1: Add built-in subcommands (help and version).  Human
      --  decision 2026-10-14, W5-Q1: the built-in help and version
      --  sub-commands exist only on a root that declares at least one
      --  sub-command of its own (clap and cobra register their help
      --  command only when the application does); on a leafless root the
      --  words remain available to the positionals.  The completion
      --  sub-command below is the deliberate exception: cobra keeps it
      --  reachable on a leafless root because it has no flag form.
      if Has_Application_Subcommand (Root_Cmd) then
         if not Root_Cmd.Builtins.Help_Installed then
            Add_Builtin_Help_Subcommand (Root_Cmd);
         end if;
         if not Root_Cmd.Builtins.Version_Installed then
            Add_Builtin_Version_Subcommand (Root_Cmd);
            Root_Cmd.Builtins.Version_Installed := True;
         end if;
      end if;

      --  Step 0.1.1: Add built-in completion subcommands if enabled
      if Root_Cmd.Completion_Enabled and then not Root_Cmd.Builtins.Completion_Installed then
         Add_Builtin_Completion_Subcommand (Root_Cmd);
      end if;

      --  Step 0.1.2: Add the hidden __dump-registry dev subcommand
      --  unconditionally (dev doc surface, not gated by Completion_Enabled;
      --  hidden registration keeps it out of help/completions).
      --  @relation(REQ-IRJSON-008)
      if not Root_Cmd.Builtins.Dump_Installed then
         Add_Builtin_Dump_Subcommand (Root_Cmd);
         Root_Cmd.Builtins.Dump_Installed := True;
      end if;

      --  Step 0.2: Make sure every command carries the built-in help flag with
      --  the current spelling.  The pass runs on every Run (W5-Q1 follow-up A)
      --  and re-spells the definition in place when the conflict resolution
      --  changed (follow-up D).
      Add_Builtin_Help_Arg_Recursive (Root_Cmd, Root_Cmd.Root_Id);

      --  Step 0.3: Start from a clean per-run state (KI-009)
      Reset_Run_State (Root_Cmd);

      --  The effective short spellings, resolved per command level on every
      --  Run (follow-up D review).  The flag objects keep their stable
      --  default short names; the parser and the early exit use these.
      Help_Short := Builtin_Help_Short_Name (Root_Cmd, Root_Cmd.Root_Id);
      Version_Short := Builtin_Version_Short_Name (Root_Cmd);

      --  Step 0.3: On_Initialize hooks (FUNC-HOOK-006)
      --  Create a preliminary context with root info for lifecycle hooks
      declare
         Init_Context : aliased Ctx.Execution_Context := Ctx.Create_Context;
         Outcome      : Hks.Hook_Outcome;
         Error_Msg    : Hks.Callback_Text;
      begin
         Ctx.Set_Command_Name (Init_Context, Cmd.Get_Name (Cmd.Get_Command (Root_Cmd.Registry, Root_Cmd.Root_Id)));
         Hks.Execute_Hooks_At_Point
           (Hooks      => Root_Cmd.Engine.Hooks,
            Hook_Point => Hks.On_Initialize,
            Command_Id => Root_Cmd.Root_Id,
            Context    => Init_Context,
            Outcome    => Outcome,
            Error_Msg  => Error_Msg);

         --  On_Initialize is Guaranteed: only an Error aborts.
         if Outcome = Hks.Outcome_Error then
            Decide (Aclida.CLI.Recording.Take_Sequence);
            Emit_Hook_Rejection (Error_Msg);
            return Hook_Rejection_Code (Root_Cmd, Root_Cmd.Root_Id);
         elsif Outcome = Hks.Outcome_Callback_Raised then
            Decide (Aclida.CLI.Recording.Take_Sequence);
            Report_Raised_Hook (Error_Msg, Hook_Raised);
            return Exit_Internal;
         end if;
         Current_Run.Initialized := True;

         --  On_Pre_Parse hooks (FUNC-HOOK-006 amended, KI-025): global hooks,
         --  before the early help / version exit and the classification; an
         --  Error or Short_Circuit ends the run with the hook-rejection code.
         --  @relation(FUNC-HOOK-006) @relation(FUNC-HOOK-003)
         Hks.Execute_Hooks_At_Point
           (Hooks      => Root_Cmd.Engine.Hooks,
            Hook_Point => Hks.On_Pre_Parse,
            Command_Id => Root_Cmd.Root_Id,
            Context    => Init_Context,
            Outcome    => Outcome,
            Error_Msg  => Error_Msg);
         if Outcome = Hks.Outcome_Callback_Raised then
            Decide (Aclida.CLI.Recording.Take_Sequence);
            Report_Raised_Hook (Error_Msg, Hook_Raised);
            return Exit_Internal;
         elsif Outcome /= Hks.Outcome_Continue then
            Decide (Aclida.CLI.Recording.Take_Sequence);
            Emit_Hook_Rejection (Error_Msg);
            return Hook_Rejection_Code (Root_Cmd, Root_Cmd.Root_Id);
         end if;
      end;

      --  Steps 1-6: classification by level (FUNC-PARSE-027 and FUNC-CMD-006,
      --  amended), then the early help / version exit, the shortcut errors,
      --  the parse errors and the command path.
      declare
         Classified_Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
         Command_Words   : Natural;
         Levels          : Lex.Level_Array (1 .. Natural (Str_Vec.Length (Args_Vector)));
         Classified      : Par.Parse_Result;

         --  Command level of the argv element Arg
         function Level_Of (Arg : Natural) return Natural
         is (Levels (Arg));
      begin
         --  A shortcut provider raised while the argv was expanded: the run ends
         --  before the argv is classified. An earlier shortcut failure (already
         --  aggregated) keeps the usage exit code (llr_20_shell.56).
         if not CO.Is_Ok (Shortcut_Outcome) then
            Decide (Aclida.CLI.Recording.Take_Sequence);
            for K in 1 .. Val.Error_Count (Shortcut_Errors) loop
               Emit_Diagnostic
                 (Diag.Error ("shortcut-error", Aclida.Errors.Get_Message (Val.Get_Error (Shortcut_Errors, K))));
            end loop;
            Report_Raised_Hook
              (Shortcut_Provider_Raised_Message
                 (To_String_Type (CO.Exception_Name_Of (Shortcut_Outcome)),
                  To_String_Type (CO.Exception_Message_Of (Shortcut_Outcome))),
               Hook_Raised);
            return
              (if Val.Has_Errors (Shortcut_Errors) then Usage_Code (Root_Cmd, Root_Cmd.Root_Id) else Exit_Internal);
         end if;

         Classify_Levels
           (Root_Cmd, Args_Vector, Help_Short, Version_Short, Classified_Path, Command_Words, Levels, Classified);

         --  A91: the parser's own attribution record for this run.
         Current_Parse_Tree := Classified.Tree;
         Current_Parse_Error_Token := (if Par.Is_Error (Classified) then Par.Error_Of (Classified).Loc.Arg else 0);
         Current_Path_Ids := Classified_Path;
         Current_Command_Words := Command_Words;
         Register_Sensitive_Tokens;

         --  The names of the command path, for the diagnostics
         Current_Run.Path.Clear;
         for K in 1 .. Cmd.Path_Length (Classified_Path) loop
            Current_Run.Path.Append
              (Cmd.Get_Name (Cmd.Get_Command (Root_Cmd.Registry, Cmd.Path_Element (Classified_Path, K))));
         end loop;

         --  Step 1-2: --version and --help early exit.  --version is answered
         --  only on the root's own tokens; --help at every level
         --  (llr_8_parse.15, KI-048 D-h).
         declare
            Should_Return : Boolean;
            Exit_Code_Out : Exit_Code;
         begin
            Process_Early_Exit
              (Root_Cmd, Raw_Argv, Args_Vector, Levels, Help_Short, Version_Short, Should_Return, Exit_Code_Out);
            if Should_Return then
               return Exit_Code_Out;
            end if;
         end;

         --  Step 3: Surface any errors accumulated during shortcut
         --  expansion.  Args_Vector has already been populated (with
         --  the possibly-rewritten argv) at Run's elaboration time.
         --  @relation(FUNC-SHELL-011-G)
         --  The messages come translated from the shortcut layer.
         if Val.Has_Errors (Shortcut_Errors) then
            Decide (Aclida.CLI.Recording.Take_Sequence);
         end if;
         for K in 1 .. Val.Error_Count (Shortcut_Errors) loop
            Emit_Diagnostic
              (Diag.Error ("shortcut-error", Aclida.Errors.Get_Message (Val.Get_Error (Shortcut_Errors, K))));
         end loop;

         declare
            Parse_Result : constant Par.Parse_Result := Classified;
         begin
            --  Step 6: parse errors.  An option token that matches no
            --  definition is an unknown option; its bare text comes from
            --  the token, never from the (possibly translated) parser
            --  message.  @relation(FUNC-PARSE-007) @relation(FUNC-I18N-004)
            if not Par.Is_Success (Parse_Result) then
               --  The number of this failure is taken before its text is built, so
               --  a translator failure raised while building it is numbered after
               --  it (llr_7_exit_codes.20, T3-11 H.Q3).
               Decide (Aclida.CLI.Recording.Take_Sequence);
               declare
                  Diagnostic : constant Par.Parse_Diagnostic := Par.Error_Of (Parse_Result);
               begin
                  if Diagnostic.Kind = Parsing.Error_Unknown_Option then
                     Emit_Unknown_Option
                       (To_String_Type (Parsing.Get_Token (Diagnostic)),
                        Diagnostic.Is_Long,
                        Diagnostic.Loc,
                        Classified_Path,
                        Level_Of (Diagnostic.Loc.Arg));

                  elsif Diagnostic.Kind = Parsing.Error_Missing_Value then
                     --  A value-taking option without its value: point after
                     --  the option token (FUNC-DIAG-005).  @relation(FUNC-DIAG-005)
                     declare
                        Spelling : constant String_Type :=
                          (if Diagnostic.Is_Long
                           then To_String_Type ("--") & To_String_Type (Parsing.Get_Token (Diagnostic))
                           else To_String_Type ("-") & To_String_Type (Parsing.Get_Token (Diagnostic)));
                        D        : Diag.Diagnostic :=
                          Diag.Error
                            ("missing-value",
                             I18n_Calls.Tr_Text
                               (Msgid   => "option {0} requires a value",
                                Ctxt    => "error",
                                Params  =>
                                  [1 =>
                                     I18n_Calls.To_Param
                                       (Aclida.CLI.String_Type_Text.Message_Text_Of (Typed_Name (Spelling)))],
                                Default =>
                                  Aclida.CLI.String_Type_Text.Message_Text_Of
                                    (To_String_Type ("option ")
                                     & Typed_Name (Spelling)
                                     & To_String_Type (" requires a value"))));
                     begin
                        Fire_Error_Hooks (Hks.On_Parse_Error, Rendered (Diag.Message (D)));
                        Diag.Add_Span (D, Diag.Insertion_Span (Diagnostic.Loc.Arg));
                        Diag.Add_Help
                          (D,
                           I18n_Calls.Tr_Text
                             (Msgid   => "write a value after '{0}'",
                              Ctxt    => "help",
                              Params  =>
                                [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Spelling))],
                              Default =>
                                Aclida.CLI.String_Type_Text.Message_Text_Of
                                  (To_String_Type ("write a value after ") & Quoted (Spelling))));
                        Add_Shortcut_Note (D);
                        Emit_Diagnostic (D);
                     end;

                  elsif Diagnostic.Kind = Parsing.Error_Unexpected_Value then
                     --  A flag declared without a value given an attached value
                     --  (B8/llr_8_parse.51): the parser's diagnostic already
                     --  names the flag; emit it on the same usage-error path.
                     declare
                        D : Diag.Diagnostic :=
                          Diag.Error ("unexpected-value", Parse_Messages.Localized_Message (Diagnostic));
                     begin
                        Fire_Error_Hooks (Hks.On_Parse_Error, Rendered (Diag.Message (D)));
                        Diag.Add_Span (D, Span_Of (Diagnostic.Loc));
                        Add_Shortcut_Note (D);
                        Emit_Diagnostic (D);
                     end;

                  else
                     declare
                        D : Diag.Diagnostic :=
                          Diag.Error ("parse-error", Parse_Messages.Localized_Message (Diagnostic));
                     begin
                        Fire_Error_Hooks (Hks.On_Parse_Error, Rendered (Diag.Message (D)));
                        Diag.Add_Span (D, Span_Of (Diagnostic.Loc));
                        Add_Shortcut_Note (D);
                        Emit_Diagnostic (D);
                     end;
                  end if;
                  return Usage_Code (Root_Cmd, Cmd.Path_Leaf (Classified_Path));
               end;
            end if;

            begin
               --  Step 6: the command path found by the classification
               declare
                  Resolution : constant Cmd.Resolution_Result :=
                    Cmd.Resolution_Success_Result (Classified_Path, Command_Words + 1);

                  --  Step 6.1 results (FUNC-PARSE-027)
                  Node_Target        : Node_Target_Array;
                  First_Out_Of_Scope : Natural;
               begin
                  --  Resolution succeeded: record the resolved command so
                  --  every finalizer — normal or exceptional — runs in its
                  --  scope; the root id applies only before this point.
                  Current_Run.Finalize_Cmd_Id := Cmd.Path_Leaf (Resolution.Path);

                  --  Step 6.1: Level-scoped binding (FUNC-PARSE-027).  The
                  --  command path is known: bind every option/flag node to
                  --  the nearest visible declaration.  An occurrence with no
                  --  visible declaration follows Unknown_Parameter_Mode,
                  --  exactly like a spelling declared nowhere: Strict
                  --  reports the first one (in command-line order) as an
                  --  unknown option; Permissive ignores it; Collector
                  --  collects it at Step 7.4.1.
                  --  @relation(FUNC-PARSE-027)
                  Bind_Node_Levels
                    (Root_Cmd,
                     Parse_Result.Tree,
                     Resolution.Path,
                     Help_Short,
                     Version_Short,
                     Node_Target,
                     First_Out_Of_Scope);

                  if First_Out_Of_Scope > 0 and then Par."=" (Root_Cmd.Unknown_Mode, Par.Mode_Strict) then
                     Decide (Aclida.CLI.Recording.Take_Sequence);
                     declare
                        Node : constant AST.AST_Node := AST.Element (Parse_Result.Tree.Nodes, First_Out_Of_Scope);
                        Loc  : constant Source_Loc :=
                          (if Node.Kind = AST.Node_Option then Node.Option_Data.Name_Loc else Node.Flag_Data.Loc);
                     begin
                        Emit_Unknown_Option
                          (Node_Bare_Name (Node),
                           (if Node.Kind = AST.Node_Option then Node.Option_Data.Is_Long else Node.Flag_Data.Is_Long),
                           Loc,
                           Resolution.Path,
                           Level_Of (Loc.Arg));
                     end;
                     return Usage_Code (Root_Cmd, Cmd.Path_Leaf (Resolution.Path));
                  end if;

                  --  Step 6.2: Declared-topic dispatch bypass.
                  --  @relation(REQ-TOPIC-004)
                  --  A resolved Mode_Topic leaf NEVER executes: its long
                  --  description is emitted raw and Run returns success,
                  --  before hooks, middleware, validation and help rendering
                  --  ("resolving a topic name ends the dispatch" — REQ-TOPIC-
                  --  001; leftover tokens are neither diagnosed nor
                  --  dispatched).  On_Finalize is deliberately suppressed
                  --  here (tech-spec O-1, ADR-0022 divergence).  The root is never
                  --  a topic: Set_Mode refuses Mode_Topic (llr_1_cmd.65).
                  declare
                     Topic_Id : constant Cmd.Command_Id := Cmd.Path_Leaf (Resolution.Path);
                  begin
                     if Cmd.Is_Topic_Mode (Cmd.Get_Command (Root_Cmd.Registry, Topic_Id)) then
                        Current_Run.Skip_Finalize := True;
                        Emit_Topic_Description (Root_Cmd, Topic_Id);
                        return Exit_Success;
                     end if;
                  end;

                  --  Step 6.5: Check for a potential unknown command.
                  --  When the resolved command (at any depth) has sub-commands
                  --  and the first unconsumed token comes before "--" and does
                  --  not look like an option, report "Unknown command" with
                  --  suggestions instead of binding it -- depending on mode
                  --  (FUNC-PARSE-023 exception):
                  --    * Normal: always (its positionals are reachable after "--");
                  --    * Hybrid: only if it declares no positional (FUNC-CMD-007);
                  --    * Direct: never, all args are positional (FUNC-CMD-006);
                  --    * Topic:  unreachable, Step 6.2 returned already.
                  --  @relation(FUNC-PARSE-023) @relation(FUNC-PARSE-006)
                  --  @relation(FUNC-CMD-006) @relation(FUNC-CMD-007)
                  declare
                     Resolved_Id        : constant Cmd.Command_Id := Cmd.Path_Leaf (Resolution.Path);
                     Resolved_Cmd_Check : constant Cmd.Command := Cmd.Get_Command (Root_Cmd.Registry, Resolved_Id);
                     Has_Subcommands    : constant Boolean := Cmd.Subcommand_Count (Resolved_Cmd_Check) > 0;
                     Mode_Allows_Check  : Boolean;
                  begin
                     case Cmd.Get_Mode (Resolved_Cmd_Check) is
                        when Cmd.Mode_Normal                  =>
                           Mode_Allows_Check := True;

                        when Cmd.Mode_Hybrid                  =>
                           Mode_Allows_Check := not Has_Positional_Arguments (Root_Cmd, Resolved_Id);

                        --  Mode_Topic: unreachable here (Step 6.2 returned; the root is never a topic).

                        when Cmd.Mode_Direct | Cmd.Mode_Topic =>
                           Mode_Allows_Check := False;
                     end case;

                     --  A command whose only sub-commands are the built-ins
                     --  (help, version, completion) reports an unexpected
                     --  argument, not an unknown command (KI-007).
                     --  @relation(FUNC-PARSE-023)
                     declare
                        Available  : constant Aclida.Containers.String_Vectors.Vector :=
                          Collect_Subcommand_Names (Root_Cmd.Registry, Resolved_Id);
                        User_Count : Natural := 0;
                     begin
                        for Index in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Available)) loop
                           declare
                              Name : constant Aclida.UTF_8.UTF_8_String :=
                                Aclida.Containers.String_Vectors.Element (Available, Index);
                           begin
                              if Resolved_Id /= Root_Cmd.Root_Id
                                or else not (Name = "help" or else Name = "version" or else Name = "completion")
                              then
                                 User_Count := User_Count + 1;
                              end if;
                           end;
                        end loop;

                        if Has_Subcommands
                          and then User_Count > 0
                          and then Mode_Allows_Check
                          and then Resolution.Remaining_Args in 1 .. AST.Command_Word_Limit (Parse_Result.Tree)
                        then
                           declare
                              First_Arg : constant String_Type :=
                                To_String_Type (AST.Get_Argument (Parse_Result.Tree, Resolution.Remaining_Args));
                           begin
                              --  A word that does not look like an option, or the empty word
                              --  (llr_8_parse.56: an empty word is never an option)
                              if Is_Empty (First_Arg) or else String_Types.Element (First_Arg, 1) /= '-' then
                                 Decide (Aclida.CLI.Recording.Take_Sequence);
                                 declare
                                    Suggestions : constant Sug.Suggestion_Array :=
                                      Sug.Suggest_Command
                                        (Aclida.CLI.String_Type_Text.To_UTF_8_Text (First_Arg),
                                         Available,
                                         Get_Suggestion_Policy (Root_Cmd));
                                    D           : Diag.Diagnostic :=
                                      Diag.Error
                                        ("unknown-command",
                                         I18n_Calls.Tr_Text
                                           (Msgid   => "unknown command '{0}'",
                                            Ctxt    => "error",
                                            Params  =>
                                              [1 =>
                                                 I18n_Calls.To_Param
                                                   (Aclida.CLI.String_Type_Text.Message_Text_Of (First_Arg))],
                                            Default =>
                                              Aclida.CLI.String_Type_Text.Message_Text_Of
                                                (To_String_Type ("unknown command ") & Quoted (First_Arg))));
                                    Path_Text   : constant String_Type := Get_Path_String (Root_Cmd, Resolution.Path);
                                 begin
                                    Fire_Error_Hooks
                                      (Hks.On_Command_Not_Found,
                                       Rendered (Diag.Message (D)),
                                       Cmd.Path_Leaf (Resolution.Path),
                                       Resolution.Path);
                                    Diag.Add_Span
                                      (D,
                                       Span_Of (AST.Get_Argument_Loc (Parse_Result.Tree, Resolution.Remaining_Args)));
                                    if Suggestions'Length > 0 then
                                       Add_Suggestions (D, Suggestions, Command_Suggestion);
                                    else
                                       Diag.Add_Help
                                         (D,
                                          I18n_Calls.Tr_Text
                                            (Msgid   => "to list the commands, run '{0} --help'",
                                             Ctxt    => "help",
                                             Params  =>
                                               [1 =>
                                                  I18n_Calls.To_Param
                                                    (Aclida.CLI.String_Type_Text.Message_Text_Of (Path_Text))],
                                             Default =>
                                               Aclida.CLI.String_Type_Text.Message_Text_Of
                                                 (To_String_Type ("to list the commands, run '")
                                                  & Path_Text
                                                  & To_String_Type (" --help'"))));
                                    end if;
                                    Add_Shortcut_Note (D);
                                    Emit_Diagnostic (D);
                                    return Usage_Code (Root_Cmd, Cmd.Path_Leaf (Resolution.Path));
                                 end;
                              end if;
                           end;
                        end if;
                     end;
                  end;

                  --  Step 7: Create execution context
                  declare
                     Resolved_Cmd_Id     : constant Cmd.Command_Id := Cmd.Path_Leaf (Resolution.Path);
                     Resolved_Cmd        : constant Cmd.Command := Cmd.Get_Command (Root_Cmd.Registry, Resolved_Cmd_Id);
                     Resolved_Name       : constant Aclida.UTF_8.UTF_8_String := Cmd.Get_Name (Resolved_Cmd);
                     Context             : aliased Ctx.Execution_Context :=
                       Ctx.Create_Context (Resolved_Cmd_Id, Resolution.Path);
                     Exec_Result         : Exec.Execution_Result;
                     --  The number of the failure the handler ended with (a Set_Error,
                     --  a prerequisite that raised, no handler), taken as soon as the
                     --  handler returns: the inline On_Finalize that follows can fail
                     --  with the translator after it (T3-11, ADR-0042 section 3.3).
                     Handler_Number      : Diag.Sequence_Number := 0;
                     --  The exit code the handler left, before the inline On_Finalize
                     --  and its reports can change it (Ctx.Report numbers an error with
                     --  the usage code): kept when the handler's failure decided first.
                     Handler_Exit        : Integer := 0;
                     --  Aggregate for collecting parse/validation errors
                     Diags               : Diag.Diagnostic_List;
                     --  First positional token left unbound (0 = none) @relation(FUNC-PARSE-023)
                     First_Surplus_Index : Natural := 0;
                     --  Option occurrences and the first Single repeat
                     --  (FUNC-PARSE-024 / FUNC-PARSE-025)
                     Occurrence_Log      : Occurrence_Log_Type;
                     Context_Overflow    : String_Type := Empty_String;
                     First_Repeat_Node   : Natural;
                     First_Of_Repeat     : Natural;

                     use type Aclida.CLI.Value_Source.Value_Source;

                     --  True when the command is on the resolved path
                     --  (Required scope, FUNC-PARSE-026)
                     function Is_On_Path (Id : Cmd.Command_Id_Extended) return Boolean is
                     begin
                        for K in 1 .. Cmd.Path_Length (Resolution.Path) loop
                           if Id = Cmd.Command_Id_Extended (Cmd.Path_Element (Resolution.Path, K)) then
                              return True;
                           end if;
                        end loop;
                        return False;
                     end Is_On_Path;
                  begin
                     --  Set command name in context
                     Ctx.Set_Command_Name (Context, Resolved_Name);
                     Context.Command_Definition := Resolved_Cmd;

                     --  On_Initialize hooks scoped to the resolved subcommand
                     --  (FUNC-HOOK-006, llr_3_hooks.9).  Global and root-scoped
                     --  hooks already fired exactly once before resolution;
                     --  here only the hooks registered on this resolved command
                     --  fire (Exact_Command_Scope excludes global and every
                     --  other command).  A root invocation is skipped because
                     --  its On_Initialize dispatch already happened above.
                     if Resolved_Cmd_Id /= Root_Cmd.Root_Id then
                        declare
                           Init_Outcome   : Hks.Hook_Outcome;
                           Init_Error_Msg : Hks.Callback_Text;
                        begin
                           Hks.Execute_Hooks_At_Point
                             (Hooks      => Root_Cmd.Engine.Hooks,
                              Hook_Point => Hks.On_Initialize,
                              Command_Id => Resolved_Cmd_Id,
                              Context    => Context,
                              Outcome    => Init_Outcome,
                              Error_Msg  => Init_Error_Msg,
                              Scope      => Hks.Exact_Command_Scope);
                           if Init_Outcome = Hks.Outcome_Callback_Raised then
                              Report_Raised_Hook (Init_Error_Msg, Hook_Raised);
                              return Exit_Internal;
                           elsif Init_Outcome = Hks.Outcome_Error then
                              Decide (Aclida.CLI.Recording.Take_Sequence);
                              Emit_Hook_Rejection (Init_Error_Msg);
                              return Hook_Rejection_Code (Root_Cmd, Resolved_Cmd_Id);
                           end if;
                        end;
                     end if;

                     --  Copy conflict resolution strategy to context @relation(FUNC-PARSE-005)
                     Context.Conflict_Strategy := Root_Cmd.Conflict;

                     --  Step 7.3 & 7.4: Sync AST to captured handles
                     Sync_AST_To_Handles
                       (Root_Cmd,
                        Resolved_Cmd_Id,
                        Parse_Result.Tree,
                        Parse_Native_Argv,
                        Parse_Lexed_Argv,
                        Resolution.Remaining_Args,
                        Context,
                        Diags,
                        First_Surplus_Index,
                        Node_Target,
                        Occurrence_Log,
                        First_Repeat_Node,
                        First_Of_Repeat,
                        Context_Overflow);

                     --  Step 7.4.1: Copy collected unknown parameters to context @relation(FUNC-PARSE-007)
                     if Par."=" (Root_Cmd.Unknown_Mode, Par.Mode_Collector) then
                        --  The total collector load is the parser-collected
                        --  unknowns plus the surplus positionals plus the
                        --  out-of-scope occurrences.  A load past the collector
                        --  capacity is a checked usage failure: report the
                        --  limit and add none of them (llr_8_parse.50;
                        --  RRA-F1).
                        declare
                           Parser_Collected   : constant Natural := AST.Unknown_Count (Parse_Result.Tree);
                           Surplus_Count      : constant Natural :=
                             (if First_Surplus_Index > 0
                              then Parse_Result.Tree.Argument_Count - First_Surplus_Index + 1
                              else 0);
                           Out_Of_Scope_Count : Natural := 0;
                        begin
                           if First_Out_Of_Scope > 0 then
                              for I in First_Out_Of_Scope .. AST.Last_Index (Parse_Result.Tree.Nodes) loop
                                 if Node_Target (I) = OUT_OF_SCOPE_TARGET then
                                    Out_Of_Scope_Count := Out_Of_Scope_Count + 1;
                                 end if;
                              end loop;
                           end if;

                           if Parser_Collected + Surplus_Count + Out_Of_Scope_Count > AST.MAX_UNKNOWN_PARAMETERS then
                              Decide (Aclida.CLI.Recording.Take_Sequence);
                              declare
                                 D : Diag.Diagnostic := Diag.Error ("parse-error", Par.Too_Many_Unknown_Message);
                              begin
                                 Fire_Error_Hooks
                                   (Hks.On_Parse_Error, Rendered (Diag.Message (D)), Resolved_Cmd_Id, Resolution.Path);
                                 if First_Surplus_Index > 0 then
                                    Diag.Add_Span
                                      (D, Span_Of (AST.Get_Argument_Loc (Parse_Result.Tree, First_Surplus_Index)));
                                 end if;
                                 Add_Shortcut_Note (D);
                                 Emit_Diagnostic (D);
                              end;
                              return Late_Failure_Exit_Code (Root_Cmd, Resolved_Cmd_Id, Diags);
                           end if;
                        end;

                        for I in 1 .. AST.Unknown_Count (Parse_Result.Tree) loop
                           Ctx.Add_Unknown_Parameter (Context, AST.Get_Unknown (Parse_Result.Tree, I));
                        end loop;

                        --  Surplus positional tokens, marked as positional
                        --  (FUNC-PARSE-023, amended, KI-023).
                        --  @relation(FUNC-PARSE-023)
                        if First_Surplus_Index > 0 then
                           for P in First_Surplus_Index .. Parse_Result.Tree.Argument_Count loop
                              Ctx.Add_Unknown_Parameter
                                (Context,
                                 AST.Make_Unknown
                                   (Name          => AST.Get_Argument (Parse_Result.Tree, P),
                                    Value         => "",
                                    Is_Long       => False,
                                    Position      => P,
                                    Loc           => AST.Get_Argument_Loc (Parse_Result.Tree, P),
                                    Is_Positional => True));
                           end loop;
                        end if;

                        --  Out-of-scope occurrences (Step 6.1): one entry per
                        --  value node (or flag node), after the parser-
                        --  collected ones, within the mode's bound.
                        --  @relation(FUNC-PARSE-027)
                        if First_Out_Of_Scope > 0 then
                           for I in First_Out_Of_Scope .. AST.Last_Index (Parse_Result.Tree.Nodes) loop
                              if Node_Target (I) = OUT_OF_SCOPE_TARGET then
                                 declare
                                    Node      : constant AST.AST_Node := AST.Element (Parse_Result.Tree.Nodes, I);
                                    Bare_Name : constant Aclida.UTF_8.UTF_8_String :=
                                      Aclida.CLI.String_Type_Text.Message_Text_Of (Node_Bare_Name (Node));
                                    Collected : constant AST.Unknown_Parameter :=
                                      (if Node.Kind = AST.Node_Option
                                       then
                                         AST.Make_Unknown
                                           (Name     => Bare_Name,
                                            Value    => AST.Get_Value (Node.Option_Data),
                                            Is_Long  => Node.Option_Data.Is_Long,
                                            Position => Node.Option_Data.Position)
                                       else
                                         AST.Make_Unknown
                                           (Name     => Bare_Name,
                                            Value    => "",
                                            Is_Long  => Node.Flag_Data.Is_Long,
                                            Position => Node.Flag_Data.Position));
                                 begin
                                    Ctx.Add_Unknown_Parameter (Context, Collected);
                                 end;
                              end if;
                           end loop;
                        end if;
                     end if;

                     --  Step 7.4.5: Bind option-bound environment variables
                     --  (every Option/Argument/Flag still Unset after the CLI
                     --  phase; Environment precedence slot).
                     --  @relation(REQ-ENVPREF-001) @relation(FUNC-SHELL-002-C)
                     Bind_Option_Env_Bindings (Root_Cmd, Diags, Limit, Env_Rejected);

                     --  Step 7.4.6: Bind standalone environment variable entities @relation(FUNC-ENV-004)
                     Bind_Env_Entities (Root_Cmd, Resolved_Cmd_Id, Diags, Limit, Env_Rejected);

                     --  Step 7.4.7: Consult registered value providers for any
                     --  argument still Unset after the CLI and environment
                     --  phases (Configuration_Provider precedence slot).
                     --  @relation(FUNC-SHELL-003-C) @relation(FUNC-SHELL-003-D)
                     if not Env_Rejected then
                        Bind_Config_Providers
                          (Root_Cmd, Diags, Limit, Provider_Raised, Provider_Message, Provider_Rejected);
                     end if;
                     --  A provider that raised ends the run (llr_20_shell.54, .56, .57). The
                     --  defaults and the post-parse hooks do not run for it; a help or
                     --  version request is still handled (Step 7.5), and the stop follows it.
                     if Env_Rejected or else Provider_Rejected then
                        Pending_Failure := (Env_Value_Rejected, Empty_String, Aclida.CLI.Recording.Take_Sequence);
                     elsif Provider_Raised then
                        Pending_Failure :=
                          (Provider_Callback_Raised, Provider_Message, Aclida.CLI.Recording.Take_Sequence);
                     else
                        --  Step 7.4.8: Apply declared defaults to anything still
                        --  Unset (lowest precedence). @relation(FUNC-SHELL-002-C)
                        Apply_Defaults (Root_Cmd, Resolved_Cmd_Id, Diags);

                        --  On_Post_Parse hooks (FUNC-HOOK-006 amended, KI-025):
                        --  the values are bound (command line, environment,
                        --  providers, defaults), validation has not run; global
                        --  hooks and those of the resolved command.  An abort or a
                        --  raise ends the run, after the help or version dispatch
                        --  below: that output is not hidden by it (human decision
                        --  2026-11-13, llr_7_exit_codes.19).
                        --  @relation(FUNC-HOOK-006) @relation(FUNC-HOOK-003)
                        declare
                           Outcome   : Hks.Hook_Outcome;
                           Error_Msg : Hks.Callback_Text;
                        begin
                           Hks.Execute_Hooks_At_Point
                             (Hooks      => Root_Cmd.Engine.Hooks,
                              Hook_Point => Hks.On_Post_Parse,
                              Command_Id => Resolved_Cmd_Id,
                              Context    => Context,
                              Outcome    => Outcome,
                              Error_Msg  => Error_Msg);
                           if Outcome = Hks.Outcome_Callback_Raised then
                              Pending_Failure :=
                                (Post_Parse_Hook_Raised,
                                 To_String_Type (Hks.Value (Error_Msg)),
                                 Aclida.CLI.Recording.Take_Sequence);
                           elsif Outcome /= Hks.Outcome_Continue then
                              Pending_Failure :=
                                (Post_Parse_Hook_Rejected,
                                 To_String_Type (Hks.Value (Error_Msg)),
                                 Aclida.CLI.Recording.Take_Sequence);
                           end if;
                        end;
                     end if;

                     --  Step 7.5: Built-in help/version dispatch — AST-based.
                     --
                     --  Should_Early_Exit handles unbundled -h / --help / -V /
                     --  --version at the root level before lexing.  This stage
                     --  picks up everything that misses that fast path:
                     --    * bundled short flags (-hV, -vh, -hvf foo, ...)
                     --    * help flags applied to a subcommand (e.g. "sub -h")
                     --
                     --  When both help and version flags appear in the same
                     --  invocation, help wins regardless of position (GNU
                     --  coreutils convention).
                     declare
                        Help_Long_Str           : constant String_Type := To_String_Type ("help");
                        Version_Long_Str        : constant String_Type := To_String_Type ("version");
                        --  The short spelling resolved for the RESOLVED command's
                        --  level (follow-up D review): an application -h must
                        --  not be mistaken for the built-in help of a command
                        --  whose own help is long-only.
                        Resolved_Help_Short_Str : constant String_Type :=
                          (if Builtin_Help_Short_Name (Root_Cmd, Resolved_Cmd_Id) /= Aclida.CLI.Short_Names.No_Short
                           then Short_Text (Builtin_Help_Short_Name (Root_Cmd, Resolved_Cmd_Id))
                           else Empty_String);
                        Version_Short_Str       : constant String_Type :=
                          (if Version_Short /= Aclida.CLI.Short_Names.No_Short
                           then Short_Text (Version_Short)
                           else Empty_String);

                        Help_Wanted : constant Boolean :=
                          AST.Has_Flag (Parse_Result.Tree, Aclida.CLI.String_Type_Text.Message_Text_Of (Help_Long_Str))
                          or else (String_Types.Length (Resolved_Help_Short_Str) > 0
                                   and then AST.Has_Flag
                                              (Parse_Result.Tree,
                                               Aclida.CLI.String_Type_Text.Message_Text_Of (Resolved_Help_Short_Str)));

                        Version_Wanted : constant Boolean :=
                          AST.Has_Flag
                            (Parse_Result.Tree, Aclida.CLI.String_Type_Text.Message_Text_Of (Version_Long_Str))
                          or else (String_Types.Length (Version_Short_Str) > 0
                                   and then AST.Has_Flag
                                              (Parse_Result.Tree,
                                               Aclida.CLI.String_Type_Text.Message_Text_Of (Version_Short_Str)));
                     begin
                        if Help_Wanted then
                           Term.Emit
                             (Active_Stdout.all,
                              Term.Plain
                                (Aclida.CLI.String_Type_Text.Message_Text_Of
                                   (Generate_Help (Root_Cmd, Resolved_Cmd_Id, Resolution.Path))));
                           return
                             Builtin_Request_Exit
                               (Root_Cmd, Resolved_Cmd_Id, Diags, Pending_Failure, Hook_Raised, Exit_Success);
                        elsif Version_Wanted and then Resolved_Cmd_Id = Root_Cmd.Root_Id then
                           declare
                              Ver      : constant Aclida.UTF_8.UTF_8_String := Get_Version (Root_Cmd);
                              App_Name : constant String_Type := Get_Name (Root_Cmd);
                           begin
                              if Ver'Length > 0 then
                                 Term.Emit_Line
                                   (Active_Stdout.all,
                                    Term.Plain (Aclida.CLI.String_Type_Text.Message_Text_Of (App_Name) & " " & Ver));
                              else
                                 --  §4.6.I: "{0} (no version set)" (ctxt info), D4 identity.
                                 Term.Emit_Line
                                   (Active_Stdout.all,
                                    Term.Plain
                                      (I18n_Calls.Tr_Template
                                         (Msgid   => "{0} (no version set)",
                                          Ctxt    => "info",
                                          Params  =>
                                            [1 =>
                                               I18n_Calls.To_Param
                                                 (Aclida.CLI.String_Type_Text.Message_Text_Of (App_Name))],
                                          Default =>
                                            Aclida.CLI.String_Type_Text.Message_Text_Of
                                              (App_Name & To_String_Type (" (no version set)")))));
                              end if;
                           end;
                           return
                             Builtin_Request_Exit
                               (Root_Cmd, Resolved_Cmd_Id, Diags, Pending_Failure, Hook_Raised, Exit_Success);
                        end if;
                     end;

                     --  The built-in help command (help SUB, help TOPIC) is a request for
                     --  output as well. When a failure was recorded before it (an error,
                     --  an error a hook reported, a provider or a post-parse hook that
                     --  raised, a hook rejection),
                     --  its output is written here together with the diagnostics, under
                     --  the same first-failure rule as the help flag (human decisions
                     --  2026-11-13). A diagnostic recorded before it, a warning included,
                     --  is written in its recording order by the same drain (llr_7_exit_codes.19).
                     --  Without such a diagnostic the command runs as a handler, below.
                     if Cmd.Command_Id_Extended (Resolved_Cmd_Id) = Root_Cmd.Builtins.Help_Id
                       and then (Diag.Has_Errors (Diags)
                                 or else Diag.Length (Diag.Reported) > 0
                                 or else Pending_Failure.Kind /= No_Failure)
                     then
                        Handle_Help (Context);
                        return
                          Builtin_Request_Exit
                            (Root_Cmd, Resolved_Cmd_Id, Diags, Pending_Failure, Hook_Raised, Exit_Success);
                     end if;

                     --  A provider or a post-parse hook that raised, or a hook that
                     --  rejected, ends the run here, when no help or version request was
                     --  handled above (llr_20_shell.54, .56, .57; llr_3_hooks). A provider
                     --  failure keeps an earlier error's diagnostic and its exit code
                     --  (first failure wins), else the run exits with the internal error.
                     --  A hook failure is reported first; the earlier errors follow it
                     --  only when the first of them is a callback error. A raise or a rejection after
                     --  a recorded binding error is written joined with that error's text (D-b).
                     case Pending_Failure.Kind is
                        when No_Failure               =>
                           null;

                        when Env_Value_Rejected       =>
                           Emit_Diagnostics (Diags);
                           return Failure_Exit_Code (Root_Cmd, Resolved_Cmd_Id, Diags);

                        when Provider_Callback_Raised =>
                           if Diag.Has_Errors (Diags) then
                              Emit_Diagnostics (Diags);
                              Report_Raised_Hook (Pending_Failure.Message, Hook_Raised);
                              return Failure_Exit_Code (Root_Cmd, Resolved_Cmd_Id, Diags);
                           end if;
                           Report_Raised_Hook (Pending_Failure.Message, Hook_Raised);
                           return Exit_Internal;

                        when Post_Parse_Hook_Raised   =>
                           --  A recorded binding error comes with the raise, joined after its text
                           --  (D-b, llr_7_exit_codes.19). The reported diagnostics are written in the
                           --  order of their numbers: those recorded before the binding error, then the
                           --  joined line, then the others. The first failure in that order decides the
                           --  exit code.
                           --  Invariant: at this point Diags holds only errors. Every append before it
                           --  (Append_Reserved, with the Env_Value_Error and Env_Validation_Error builders)
                           --  adds a Diag.Error; the warnings (Diag.Warning, Constraint_Diagnostic) are
                           --  produced after this arm. So the first entry is the first error.
                           if Diag.Has_Errors (Diags) then
                              declare
                                 Before : Diag.Diagnostic_List;
                                 After  : Diag.Diagnostic_List;
                              begin
                                 Split_Reported
                                   (Take_Reported_Diagnostics (Root_Cmd),
                                    Diag.Sequence (Diag.Element (Diags, 1)),
                                    Before,
                                    After);
                                 Emit_Each (Before);
                                 Report_Raised_Hook
                                   (Joined_Failure
                                      (Rendered (Diag.Message (Diag.Element (Diags, 1))), Pending_Failure.Message),
                                    Hook_Raised);
                                 Emit_Diagnostics (After_First (Diags));
                                 Emit_Each (After);
                                 return Failure_Exit_Code (Root_Cmd, Resolved_Cmd_Id, Concat (Before, Diags));
                              end;
                           end if;
                           Report_Raised_Hook (Pending_Failure.Message, Hook_Raised);
                           return Exit_Internal;

                        when Post_Parse_Hook_Rejected =>
                           --  The same rule for a rejection: the recorded text joined with the rejection,
                           --  and the reported diagnostics around it in the order of their numbers.
                           if Diag.Has_Errors (Diags) then
                              declare
                                 Before : Diag.Diagnostic_List;
                                 After  : Diag.Diagnostic_List;
                              begin
                                 Split_Reported
                                   (Take_Reported_Diagnostics (Root_Cmd),
                                    Diag.Sequence (Diag.Element (Diags, 1)),
                                    Before,
                                    After);
                                 Emit_Each (Before);
                                 Emit_Hook_Rejection
                                   (Joined_Failure
                                      (Rendered (Diag.Message (Diag.Element (Diags, 1))), Pending_Failure.Message));
                                 Emit_Diagnostics (After_First (Diags));
                                 Emit_Each (After);
                                 return Failure_Exit_Code (Root_Cmd, Resolved_Cmd_Id, Concat (Before, Diags));
                              end;
                           end if;
                           Emit_Hook_Rejection (Pending_Failure.Message);
                           return Hook_Rejection_Code (Root_Cmd, Resolved_Cmd_Id);
                     end case;

                     --  A command line that mirrors more occurrences than the
                     --  context holds is a checked usage failure naming the
                     --  limit and the first occurrence past it; nothing runs
                     --  (llr_8_parse.53).  After the help dispatch, so --help wins
                     --  as for the other usage checks (llr_8_parse.52).
                     if not Is_Empty (Context_Overflow) then
                        Decide (Aclida.CLI.Recording.Take_Sequence);
                        declare
                           D : Diag.Diagnostic :=
                             Diag.Error
                               ("parse-error",
                                I18n_Calls.Tr_Text
                                  (Msgid   => "too many options and values at '{0}' (limit {1})",
                                   Ctxt    => "error",
                                   Params  =>
                                     [1 =>
                                        I18n_Calls.To_Param
                                          (Aclida.CLI.String_Type_Text.Message_Text_Of (Context_Overflow)),
                                      2 =>
                                        I18n_Calls.To_Param
                                          (Aclida.CLI.String_Type_Text.Message_Text_Of (Image (Ctx.Max_Options)))],
                                   Default =>
                                     Aclida.CLI.String_Type_Text.Message_Text_Of
                                       (To_String_Type ("too many options and values at ")
                                        & Quoted (Context_Overflow)
                                        & To_String_Type (" (limit ")
                                        & Image (Ctx.Max_Options)
                                        & To_String_Type (")"))));
                        begin
                           Fire_Error_Hooks
                             (Hks.On_Parse_Error, Rendered (Diag.Message (D)), Resolved_Cmd_Id, Resolution.Path);
                           Add_Shortcut_Note (D);
                           Emit_Diagnostic (D);
                        end;
                        return Late_Failure_Exit_Code (Root_Cmd, Resolved_Cmd_Id, Diags);
                     end if;

                     --  Step 7.5.1: Surplus positional check.  Placed after the
                     --  help/version dispatch so --help wins, and before
                     --  validation, hooks and the handler.  Strict reports it;
                     --  Collector collected it at Step 7.4.1; Permissive
                     --  ignores it (FUNC-PARSE-023, amended).
                     --  @relation(FUNC-PARSE-023)
                     if First_Surplus_Index > 0 and then Par."=" (Root_Cmd.Unknown_Mode, Par.Mode_Strict) then
                        Decide (Aclida.CLI.Recording.Take_Sequence);
                        declare
                           D : constant Diag.Diagnostic :=
                             Build_Unexpected_Argument (Root_Cmd, Parse_Result.Tree, Node_Target, First_Surplus_Index);
                        begin
                           Fire_Error_Hooks
                             (Hks.On_Parse_Error, Rendered (Diag.Message (D)), Resolved_Cmd_Id, Resolution.Path);
                           Emit_Diagnostic (D);
                        end;
                        return Late_Failure_Exit_Code (Root_Cmd, Resolved_Cmd_Id, Diags);
                     end if;

                     --  Collector collected the surplus arguments at Step
                     --  7.4.1: one warning names them, unless the command or
                     --  the application turned it off; the run goes on.
                     --  @relation(FUNC-DIAG-013)
                     if First_Surplus_Index > 0
                       and then Par."=" (Root_Cmd.Unknown_Mode, Par.Mode_Collector)
                       and then (if Cmd.Has_Collected_Warning_Override (Resolved_Cmd)
                                 then Cmd.Get_Collected_Warning (Resolved_Cmd)
                                 else Root_Cmd.Collected_Warning)
                     then
                        declare
                           Last  : constant Natural := Parse_Result.Tree.Argument_Count;
                           Count : constant Positive := Last - First_Surplus_Index + 1;
                           Names : String_Type := Empty_String;
                           D     : Diag.Diagnostic;
                        begin
                           for P in First_Surplus_Index .. Last loop
                              if Length (Names) > 0 then
                                 Names := Names & To_String_Type (", ");
                              end if;
                              Names := Names & Quoted (To_String_Type (AST.Get_Argument (Parse_Result.Tree, P)));
                           end loop;
                           D :=
                             Diag.Warning
                               ("collected-argument",
                                I18n_Calls.Tr_Text_Plural
                                  (Msgid        => "unexpected argument {0}",
                                   Msgid_Plural => "unexpected arguments {0}",
                                   Ctxt         => "warning",
                                   N            => Count,
                                   Params       =>
                                     [1 =>
                                        I18n_Calls.To_Param
                                          (I18n_Calls.Opaque (Aclida.CLI.String_Type_Text.Message_Text_Of (Names)))],
                                   Default      =>
                                     Aclida.CLI.String_Type_Text.Message_Text_Of
                                       (To_String_Type
                                          (if Count = 1 then "unexpected argument " else "unexpected arguments ")
                                        & Names)));
                           for P in First_Surplus_Index .. Last loop
                              Diag.Add_Span (D, Span_Of (AST.Get_Argument_Loc (Parse_Result.Tree, P)));
                           end loop;
                           Diag.Add_Note
                             (D,
                              I18n_Calls.Tr_Text_Plural
                                (Msgid        => "the command collects it as an unknown parameter",
                                 Msgid_Plural => "the command collects them as unknown parameters",
                                 Ctxt         => "note",
                                 N            => Count,
                                 Params       => [],
                                 Default      =>
                                   Aclida.CLI.Text_Seam.Message_Text_Of
                                     (if Count = 1
                                      then "the command collects it as an unknown parameter"
                                      else "the command collects them as unknown parameters")));
                           Emit_Diagnostic (D);
                        end;
                     end if;

                     --  Step 7.5.2: Repeated Single option/flag
                     --  (FUNC-PARSE-025).  After the help/version dispatch
                     --  (help wins) and the surplus check, before
                     --  validation, hooks and the handler; regardless of
                     --  Unknown_Parameter_Mode.
                     --  @relation(FUNC-PARSE-025)
                     if First_Repeat_Node > 0 then
                        Decide (Aclida.CLI.Recording.Take_Sequence);
                        declare
                           D : constant Diag.Diagnostic :=
                             Build_Repeated_Option (Parse_Result.Tree, First_Of_Repeat, First_Repeat_Node);
                        begin
                           Fire_Error_Hooks
                             (Hks.On_Parse_Error, Rendered (Diag.Message (D)), Resolved_Cmd_Id, Resolution.Path);
                           Emit_Diagnostic (D);
                        end;
                        return Late_Failure_Exit_Code (Root_Cmd, Resolved_Cmd_Id, Diags);
                     end if;

                     --  Deprecation warnings (FUNC-DIAG-012, KI-034): a
                     --  deprecated command on the path or a deprecated option
                     --  on the command line gets a warning on stderr; the
                     --  command still runs.  @relation(FUNC-DIAG-012)
                     declare
                        Warnings : Diag.Diagnostic_List;

                        --  The text of the token at Loc, as typed
                        function Token_Text (Loc : Source_Loc) return String_Type is
                           Whole : constant String_Type :=
                             To_String_Type (Aclida.Containers.String_Vectors.Element (Args_Vector, Loc.Arg));
                        begin
                           --  The code-point slice (KI-046 L6; see Loc_Text).
                           return
                             To_String_Type
                               (Aclida.CLI.Code_Point_Slice.Slice
                                  (Aclida.CLI.String_Type_Text.To_UTF_8_Text (Whole), Loc.First, Loc.Last));
                        end Token_Text;
                     begin
                        for K in 2 .. Cmd.Path_Length (Resolution.Path) loop
                           declare
                              Path_Cmd : constant Cmd.Command :=
                                Cmd.Get_Command (Root_Cmd.Registry, Cmd.Path_Element (Resolution.Path, K));
                           begin
                              if Cmd.Is_Deprecated (Path_Cmd) then
                                 declare
                                    Loc  : constant Source_Loc := AST.Get_Argument_Loc (Parse_Result.Tree, K - 1);
                                    Word : constant String_Type :=
                                      To_String_Type (AST.Get_Argument (Parse_Result.Tree, K - 1));
                                    D    : Diag.Diagnostic :=
                                      Diag.Warning
                                        ("deprecated-command",
                                         I18n_Calls.Tr_Text
                                           (Msgid   => "command '{0}' is deprecated",
                                            Ctxt    => "warning",
                                            Params  =>
                                              [1 =>
                                                 I18n_Calls.To_Param
                                                   (Aclida.CLI.String_Type_Text.Message_Text_Of (Word))],
                                            Default =>
                                              Aclida.CLI.String_Type_Text.Message_Text_Of
                                                (To_String_Type ("command ")
                                                 & Quoted (Word)
                                                 & To_String_Type (" is deprecated"))));
                                 begin
                                    Diag.Add_Span (D, Span_Of (Loc, Diag.Secondary));
                                    if Length (To_String_Type (Cmd.Get_Deprecation_Message (Path_Cmd))) > 0 then
                                       Diag.Add_Note (D, Cmd.Get_Deprecation_Message (Path_Cmd));
                                    end if;
                                    Diag.Append_New (Warnings, D);
                                 end;
                              end if;
                           end;
                        end loop;

                        for J in 1 .. Root_Cmd.Custom_Args.Count loop
                           declare
                              Reg_Arg : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
                           begin
                              if Args.Is_Deprecated (Reg_Arg) and then not Run_Locations (J).Is_Empty then
                                 declare
                                    First : constant Arg_Location := Run_Locations (J).First_Element;
                                    Loc   : constant Source_Loc :=
                                      (if First.Word.Arg > 0 then First.Word else First.Value);
                                    Text  : constant String_Type := Token_Text (Loc);
                                    --  A positional names the argument (click:
                                    --  "The argument 'file' is deprecated"); the
                                    --  word token of an option is typed as written.
                                    D     : Diag.Diagnostic :=
                                      (if Args.Is_Argument (Reg_Arg)
                                       then
                                         Diag.Warning
                                           ("deprecated-argument",
                                            I18n_Calls.Tr_Text
                                              (Msgid   => "argument {0} is deprecated",
                                               Ctxt    => "warning",
                                               Params  =>
                                                 [1 =>
                                                    I18n_Calls.To_Param
                                                      (Aclida.CLI.String_Type_Text.Message_Text_Of
                                                         (Quoted (To_String_Type (Args.Get_Name (Reg_Arg)))))],
                                               Default =>
                                                 Aclida.CLI.String_Type_Text.Message_Text_Of
                                                   (To_String_Type ("argument ")
                                                    & Quoted (To_String_Type (Args.Get_Name (Reg_Arg)))
                                                    & To_String_Type (" is deprecated"))))
                                       else
                                         Diag.Warning
                                           ("deprecated-option",
                                            I18n_Calls.Tr_Text
                                              (Msgid   => "option {0} is deprecated",
                                               Ctxt    => "warning",
                                               Params  =>
                                                 [1 =>
                                                    I18n_Calls.To_Param
                                                      (Aclida.CLI.String_Type_Text.Message_Text_Of
                                                         (Typed_Name (Text, Reg_Arg)))],
                                               Default =>
                                                 Aclida.CLI.String_Type_Text.Message_Text_Of
                                                   (To_String_Type ("option ")
                                                    & Typed_Name (Text, Reg_Arg)
                                                    & To_String_Type (" is deprecated")))));
                                 begin
                                    Diag.Add_Span (D, Span_Of (Loc, Diag.Secondary));
                                    if Length (To_String_Type (Args.Get_Deprecation_Message (Reg_Arg))) > 0 then
                                       Diag.Add_Note (D, Args.Get_Deprecation_Message (Reg_Arg));
                                    end if;
                                    Diag.Append_New (Warnings, D);
                                 end;
                              end if;
                           end;
                        end loop;

                        if Diag.Length (Warnings) > 0 then
                           Emit_Diagnostics (Warnings);
                        end if;
                     end;

                     --  Step 7.6: Validate all registered typed arguments (arity,
                     --  required options, validators): one diagnostic per
                     --  error, pointed at its tokens (FUNC-DIAG-005/006).
                     declare
                        --  Where a missing option is expected: after the last
                        --  command word (FUNC-DIAG-005)
                        Command_Word_Token : constant Natural :=
                          (if Command_Words > 0
                           then AST.Get_Argument_Loc (Parse_Result.Tree, Command_Words).Arg
                           else 0);
                        Last_Token         : constant Natural := Natural (Str_Vec.Length (Args_Vector));
                     begin
                        for J in 1 .. Root_Cmd.Custom_Args.Count loop
                           declare
                              Reg_Arg      : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
                              Given_On_CLI : Boolean := False;
                              Env_Name     : constant String_Type :=
                                String_Types.To_String_Type
                                  (Env.Resolve_Effective_Name
                                     (Long_Name       => Args.Get_Long_Name (Reg_Arg),
                                      Prefix          => String_Types.To_UTF_8 (Get_Env_Prefix (Root_Cmd)),
                                      Env_Name        => Args.Get_Env_Name (Reg_Arg),
                                      Env_Is_Explicit => Args.Is_Env_Explicit (Reg_Arg)));
                           begin
                              --  (a) Positional arity.  A conversion error on
                              --  the argument is enough (KI-023).
                              if Root_Cmd.Custom_Args.Args (J).Command_Id = Cmd.Command_Id_Extended (Resolved_Cmd_Id)
                                and then Args.Is_Argument (Reg_Arg)
                                and then not Run_Conversion_Failed (J)
                              then
                                 declare
                                    Reserve      : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                                    Count        : constant Natural := Parsed_Value_Count (Reg_Arg);
                                    Arity_Result : constant Ari.Arity_Result :=
                                      Ari.Validate_Arity (Args.Get_Arity (Reg_Arg), Count);
                                 begin
                                    if not Ari.Is_Valid_Of (Arity_Result) and then Count = 0 then
                                       declare
                                          D : Diag.Diagnostic :=
                                            Diag.Error
                                              ("missing-argument",
                                               I18n_Calls.Tr_Text
                                                 (Msgid   => "the argument '{0}' is required",
                                                  Ctxt    => "error",
                                                  Params  =>
                                                    [1 =>
                                                       I18n_Calls.To_Param
                                                         (Aclida.CLI.String_Type_Text.Message_Text_Of
                                                            (Display_Name (Reg_Arg)))],
                                                  Default =>
                                                    Aclida.CLI.String_Type_Text.Message_Text_Of
                                                      (To_String_Type ("the argument ")
                                                       & Quoted (Display_Name (Reg_Arg))
                                                       & To_String_Type (" is required"))));
                                       begin
                                          Diag.Add_Span (D, Diag.Insertion_Span (Last_Token));
                                          Append_Reserved (Diags, D, Reserve);
                                       end;
                                    elsif not Ari.Is_Valid_Of (Arity_Result) then
                                       declare
                                          D : Diag.Diagnostic :=
                                            Arity_Error (Reg_Arg, To_String_Type (Ari.Error_Message_Of (Arity_Result)));
                                       begin
                                          Point_At_Argument (Root_Cmd, D, J, Env_Name => Env_Name);
                                          Append_Reserved (Diags, D, Reserve);
                                       end;
                                    end if;
                                 end;
                              end if;

                              --  (b) Option arity, checked for every occurrence
                              --  in command-line order, except the occurrences
                              --  a later one replaced under Last_Wins: only the
                              --  surviving occurrence is checked (KI-017).
                              --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-025)
                              declare
                                 use type Aclida.CLI.Occurrences.Occurrence_Policy;
                                 Last_K    : Natural := 0;
                                 Only_Last : Boolean := False;
                              begin
                                 for K in 1 .. Occurrence_Log.Last loop
                                    if Occurrence_Log.Entries (K).Arg_Index = J then
                                       Last_K := K;
                                    end if;
                                 end loop;

                                 if Last_K > 0 then
                                    Given_On_CLI := True;
                                    Only_Last :=
                                      Args.Effective_Occurrences (Reg_Arg, Root_Cmd.Default_Occurrences)
                                      = Aclida.CLI.Occurrences.Last_Wins;
                                 end if;

                                 for K in 1 .. Last_K loop
                                    --  A bare occurrence of an option with no implicit value binds
                                    --  nothing, so it has no arity to check (ADR-0043 D16a)
                                    if Occurrence_Log.Entries (K).Arg_Index = J
                                      and then (not Only_Last or else K = Last_K)
                                      and then not Run_Conversion_Failed (J)
                                      and then not (Occurrence_Log.Entries (K).Bare
                                                    and then Args.Implicit_Count (Reg_Arg) = 0)
                                    then
                                       declare
                                          Reserve      : constant Diag.Sequence_Number :=
                                            Aclida.CLI.Recording.Take_Sequence;
                                          Arity_Result : constant Ari.Arity_Result :=
                                            Ari.Validate_Arity
                                              (Args.Get_Arity (Reg_Arg), Occurrence_Log.Entries (K).Value_Count);
                                       begin
                                          if not Ari.Is_Valid_Of (Arity_Result) then
                                             declare
                                                D : Diag.Diagnostic :=
                                                  Arity_Error
                                                    (Reg_Arg, To_String_Type (Ari.Error_Message_Of (Arity_Result)));
                                             begin
                                                Diag.Add_Span (D, Span_Of (Occurrence_Log.Entries (K).Word_Loc));
                                                Append_Reserved (Diags, D, Reserve);
                                             end;
                                          end if;
                                       end;
                                    end if;
                                 end loop;
                              end;

                              --  (c) Required options declared on any command
                              --  of the resolved path: a CLI, environment or
                              --  provider value satisfies them, a default does
                              --  not.  @relation(FUNC-PARSE-026)
                              --  An occurrence on the command line satisfies it
                              --  even when its value failed conversion (that
                              --  error is already reported).
                              if Args.Is_Option (Reg_Arg)
                                and then not Given_On_CLI
                                and then Args.Is_Required (Reg_Arg)
                                and then Is_On_Path (Root_Cmd.Custom_Args.Args (J).Command_Id)
                                and then (Args.Get_Value_Source (Reg_Arg) = Aclida.CLI.Value_Source.Unset
                                          or else Args.Get_Value_Source (Reg_Arg) = Aclida.CLI.Value_Source.Default)
                              then
                                 declare
                                    Reserve : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                                    Name    : constant String_Type := Display_Name (Reg_Arg);
                                    D       : Diag.Diagnostic :=
                                      Diag.Error
                                        ("missing-required-option",
                                         I18n_Calls.Tr_Text
                                           (Msgid   => "the option '{0}' is required",
                                            Ctxt    => "error",
                                            Params  =>
                                              [1 =>
                                                 I18n_Calls.To_Param
                                                   (Aclida.CLI.String_Type_Text.Message_Text_Of (Name))],
                                            Default =>
                                              Aclida.CLI.String_Type_Text.Message_Text_Of
                                                (To_String_Type ("the option ")
                                                 & Quoted (Name)
                                                 & To_String_Type (" is required"))));
                                 begin
                                    Diag.Add_Span
                                      (D,
                                       Diag.Insertion_Span
                                         (Command_Word_Token,
                                          Diag.Primary,
                                          I18n_Calls.Tr_Text
                                            (Msgid   => "add '{0}' here",
                                             Ctxt    => "label",
                                             Params  =>
                                               [1 =>
                                                  I18n_Calls.To_Param
                                                    (Aclida.CLI.String_Type_Text.Message_Text_Of (Name))],
                                             Default =>
                                               Aclida.CLI.String_Type_Text.Message_Text_Of
                                                 (To_String_Type ("add ")
                                                  & Quoted (Name)
                                                  & To_String_Type (" here")))));
                                    if Length (Env_Name) > 0 then
                                       Diag.Add_Help
                                         (D,
                                          I18n_Calls.Tr_Text
                                            (Msgid   => "to give the value from the environment, set '{0}'",
                                             Ctxt    => "help",
                                             Params  =>
                                               [1 =>
                                                  I18n_Calls.To_Param
                                                    (Aclida.CLI.String_Type_Text.Message_Text_Of (Env_Name))],
                                             Default =>
                                               Aclida.CLI.String_Type_Text.Message_Text_Of
                                                 (To_String_Type ("to give the value from the environment, set ")
                                                  & Quoted (Env_Name))));
                                    end if;
                                    Append_Reserved (Diags, D, Reserve);
                                 end;
                              end if;

                              --  (d) Built-in constraints and custom validators
                              --  (FUNC-VAL-002): on the value tokens, or a
                              --  note naming the source (KI-029: no
                              --  "Validation failed:" prefix).
                              if not Run_Conversion_Failed (J) then
                                 declare
                                    Reserve  : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                                    V_Result : constant Aclida.CLI.Types.Validation_Result := Args.Validate (Reg_Arg);
                                 begin
                                    if Validator_Raised (Reg_Arg) then
                                       Append_Reserved (Diags, Validator_Error (Reg_Arg), Reserve);
                                    elsif Aclida.CLI.Types.Validation_Results.Is_Failure (V_Result) then
                                       declare
                                          D : Diag.Diagnostic;
                                       begin
                                          --  A48/llr_17_env.23 and llr_20_shell.14 (A84): an
                                          --  EFFECTIVELY sensitive option (declared or
                                          --  run-provider) never publishes the validator's
                                          --  text or the raw value, whatever the source —
                                          --  CLI, default, environment or provider.  The
                                          --  generic rejection names the source instead
                                          --  (option name, variable, provider name).
                                          if Args.Is_Sensitive (Reg_Arg) then
                                             declare
                                                Source_Label : constant String_Type :=
                                                  Sensitive_Source_Label (Reg_Arg, Env_Name, Run_Provider_Name (J));
                                             begin
                                                D :=
                                                  Diag.Error
                                                    ("invalid-value",
                                                     I18n_Calls.Tr_Text
                                                       (Msgid   => "the value of '{0}' does not pass validation",
                                                        Ctxt    => "error",
                                                        Params  =>
                                                          [1 =>
                                                             I18n_Calls.To_Param
                                                               (Aclida.CLI.String_Type_Text.Message_Text_Of
                                                                  (Source_Label))],
                                                        Default =>
                                                          Aclida.CLI.String_Type_Text.Message_Text_Of
                                                            (To_String_Type ("the value of '")
                                                             & Source_Label
                                                             & To_String_Type ("' does not pass validation"))));
                                             end;
                                          else
                                             D :=
                                               Diag.Error
                                                 ("invalid-value",
                                                  Aclida.Errors.Get_Message
                                                    (Aclida.CLI.Types.Validation_Results.Get_Error (V_Result)));
                                          end if;
                                          Point_At_Argument (Root_Cmd, D, J, Env_Name => Env_Name);
                                          Append_Reserved (Diags, D, Reserve);
                                       end;
                                    end if;
                                 end;
                              end if;
                           end;
                        end loop;
                     end;

                     --  Step 7.7: Validate option relationships (FUNC-VAL-003) @relation(FUNC-VAL-003)
                     --  Check mutually exclusive, requires, co-occurring, and conflicts constraints
                     --  Validate the typed constraint rules in scope on the
                     --  resolved command (FUNC-VAL-017, ADR-0034)
                     for Reg of Root_Cmd.Typed_Rules loop
                        if In_Scope (Root_Cmd, Reg.Owner, Reg.Inheritable, Resolved_Cmd_Id) then
                           declare
                              use type Aclida.CLI.Validation.Typed_Rules.Severity_Level;
                              Blocking     : Boolean;
                              Witnesses    : Aclida.CLI.Validation.Condition_Interface.Involvement_List;
                              Reserve      : constant Diag.Sequence_Number := Aclida.CLI.Recording.Take_Sequence;
                              Typed_Result : constant Val.Validation_Result :=
                                Aclida.CLI.Rule_Witnesses.Evaluate_With_Witnesses
                                  (Reg.Rule,
                                   Rel_Is_Argument_Present'Access,
                                   Blocking,
                                   null,
                                   Rel_Conversion_Failed'Access,
                                   Witnesses);
                           begin
                              if Val.Single_Results.Is_Failure (Typed_Result) then
                                 Append_Reserved
                                   (Diags,
                                    Constraint_Diagnostic (Root_Cmd, Reg.Rule, Typed_Result, Witnesses),
                                    Reserve);
                                 --  A declared Fatal rule, or a rule whose
                                 --  evaluated condition was Unknown (a
                                 --  value-dependent leaf actually read a
                                 --  conversion-failed value), is blocking:
                                 --  stop evaluating and report what is
                                 --  collected so far with it (Track 2 A14).
                                 if Reg.Rule.Severity = Aclida.CLI.Validation.Typed_Rules.Fatal
                                   or else (Reg.Rule.Severity /= Aclida.CLI.Validation.Typed_Rules.Warning
                                            and then Blocking)
                                 then
                                    exit;
                                 end if;
                              end if;
                           end;
                        end if;
                     end loop;

                     --  Block handler execution if validation failed
                     if Diag.Has_Errors (Diags) then
                        --  On_Validation_Failure hooks (FUNC-HOOK-003)
                        declare
                           Outcome   : Hks.Hook_Outcome;
                           Error_Msg : Hks.Callback_Text;
                        begin
                           Hks.Execute_Hooks_At_Point
                             (Hooks      => Root_Cmd.Engine.Hooks,
                              Hook_Point => Hks.On_Validation_Failure,
                              Command_Id => Resolved_Cmd_Id,
                              Context    => Context,
                              Outcome    => Outcome,
                              Error_Msg  => Error_Msg);
                           --  An Event Error is reported as a warning; the
                           --  validation failure's exit code is unchanged
                           --  (llr_3_hooks.12, Q11-c).
                           if Outcome = Hks.Outcome_Error then
                              Emit_Hook_Point_Warning (Hks.On_Validation_Failure, Error_Msg);
                           elsif Outcome = Hks.Outcome_Callback_Raised then
                              Report_Raised_Hook (Error_Msg, Hook_Raised);
                           end if;
                        end;

                        Emit_Diagnostics (Diags);
                        return Failure_Exit_Code (Root_Cmd, Resolved_Cmd_Id, Diags);
                     elsif Diag.Length (Diags) > 0 then
                        --  Warnings only: report them, then run the handler
                        --  (llr_9_val.16).
                        Emit_Diagnostics (Diags);
                     end if;

                     --  On_Validation_Success hooks (FUNC-HOOK-002)
                     declare
                        Outcome   : Hks.Hook_Outcome;
                        Error_Msg : Hks.Callback_Text;
                     begin
                        Hks.Execute_Hooks_At_Point
                          (Hooks      => Root_Cmd.Engine.Hooks,
                           Hook_Point => Hks.On_Validation_Success,
                           Command_Id => Resolved_Cmd_Id,
                           Context    => Context,
                           Outcome    => Outcome,
                           Error_Msg  => Error_Msg);

                        if Outcome = Hks.Outcome_Callback_Raised then
                           Report_Raised_Hook (Error_Msg, Hook_Raised);
                           return Exit_Internal;
                        elsif Outcome /= Hks.Outcome_Continue then
                           Decide (Aclida.CLI.Recording.Take_Sequence);
                           Emit_Hook_Rejection (Error_Msg);
                           return Hook_Rejection_Code (Root_Cmd, Resolved_Cmd_Id);
                        end if;
                     end;

                     --  Step 8: Execute command (handler dispatch)
                     Exec.Execute_Command (Engine => Root_Cmd.Engine, Context => Context, Result => Exec_Result);
                     --  A command without a handler that only groups subcommands (or a topic)
                     --  is not a failure: it shows its help and succeeds (REQ-TOPIC-009).
                     --  A handler that ends normally with a non-success exit code it chose itself
                     --  (Set_Exit_Code, no error) is a failed run whose code is its own: it is kept
                     --  over a translator failure that comes after it (human decision 2026-11-20, Q-X1).
                     if (not Exec.Is_Success (Exec_Result)
                         and then not (Exec_Result.Status in Exec.Exec_No_Handler
                                       and then (Cmd.Is_Topic_Mode (Resolved_Cmd)
                                                 or else Cmd.Subcommand_Count (Resolved_Cmd) > 0)))
                       or else (Exec.Is_Success (Exec_Result) and then Ctx.Get_Exit_Code (Context) /= 0)
                     then
                        Handler_Number := Aclida.CLI.Recording.Take_Sequence;
                        Decide (Handler_Number);
                     end if;
                     Handler_Exit := Ctx.Get_Exit_Code (Context);

                     --  A post-handler hook raised after the handler failed: the
                     --  handler's status is kept, but the exception is reported
                     --  before any diagnostic-driven return (ADR-0042, first
                     --  failure wins).
                     if Exec.Callback_Raised_Of (Exec_Result) then
                        Report_Raised_Hook (To_String_Type (Exec.Callback_Message_Of (Exec_Result)), Hook_Raised);
                     end if;

                     --  On_Finalize hooks (FUNC-HOOK-006)
                     --  Fires on all paths after handler completes
                     declare
                        Outcome   : Hks.Hook_Outcome;
                        Error_Msg : Hks.Callback_Text;
                     begin
                        --  Claim finalization before invoking the hooks
                        --  (RRD-F1): a raising hook must not let Run_With_Argv
                        --  run them a second time.
                        Current_Run.Finalized := True;
                        Hks.Execute_Hooks_At_Point
                          (Hooks      => Root_Cmd.Engine.Hooks,
                           Hook_Point => Hks.On_Finalize,
                           Command_Id => Resolved_Cmd_Id,
                           Context    => Context,
                           Outcome    => Outcome,
                           Error_Msg  => Error_Msg);
                        --  On_Finalize never rejects the run, but a hook
                        --  Error is reported as a warning and the handler's
                        --  exit code is kept (llr_3_hooks.12, Q11-c).
                        if Outcome = Hks.Outcome_Error then
                           Emit_Hook_Point_Warning (Hks.On_Finalize, Error_Msg);
                        elsif Outcome = Hks.Outcome_Callback_Raised then
                           Report_Raised_Hook (Error_Msg, Hook_Raised);
                        end if;
                     end;

                     --  Diagnostics that the handler reported (FUNC-DIAG-009):
                     --  their handle points become spans, then they are
                     --  rendered; the first error gives the exit code.
                     declare
                        Reported_Failed : Boolean;
                        Reported_Code   : Exit_Code;
                        Reported_Number : Diag.Sequence_Number;
                     begin
                        Emit_Reported_Diagnostics
                          (Root_Cmd, Resolved_Cmd_Id, Reported_Failed, Reported_Code, Reported_Number);
                        --  A failure reported after the handler's own failure (the inline
                        --  finalization: a translator's record, or an error an On_Finalize
                        --  hook reported) does not decide the code: the handler's failure
                        --  does, and the exit code the handler left is restored
                        --  (first failure wins, llr_1_cmd.22, llr_7_exit_codes.20).
                        if Reported_Failed and then not (Handler_Number > 0 and then Handler_Number < Reported_Number)
                        then
                           return Reported_Code;
                        end if;
                        if Reported_Failed then
                           Ctx.Set_Exit_Code (Context, Handler_Exit);
                        end if;
                     end;

                     --  Return appropriate exit code
                     if Exec.Is_Success (Exec_Result) then
                        return Exit_Code (Ctx.Get_Exit_Code (Context));
                     else
                        --  Handle execution errors
                        case Exec_Result.Status is
                           when Exec.Exec_No_Handler     =>
                              --  A declared topic never reaches dispatch: the
                              --  Step 6.2 bypass returns first (REQ-TOPIC-004).
                              --  If a leak path ever lands here, honour the
                              --  REQ-TOPIC-004 contract anyway.
                              if Cmd.Is_Topic_Mode (Resolved_Cmd) then
                                 Emit_Topic_Description (Root_Cmd, Resolved_Cmd_Id);
                                 return Exit_Success;
                              end if;

                              --  REQ-TOPIC-009 scope (tech-spec §10 R-1): a
                              --  BARE GROUP invocation — declared runnable,
                              --  no handler, but WITH registered subcommands
                              --  — keeps the historical idiom byte-identical:
                              --  show this command's help and Exit_Success.
                              if Cmd.Subcommand_Count (Resolved_Cmd) > 0 then
                                 Term.Emit
                                   (Active_Stdout.all,
                                    Term.Plain
                                      (Aclida.CLI.String_Type_Text.Message_Text_Of
                                         (Generate_Help (Root_Cmd, Resolved_Cmd_Id, Resolution.Path))));
                                 return Exit_Success;
                              end if;

                              --  Forgotten-handler execution leaf (REQ-TOPIC-
                              --  009): declared executable (Mode /= Mode_Topic),
                              --  no subcommands, no handler — a programming
                              --  error surfaced as a diagnostic, distinct
                              --  from "unknown command".
                              declare
                                 Path_Text : constant String_Type := Get_Path_String (Root_Cmd, Resolution.Path);
                                 D         : Diag.Diagnostic :=
                                   Diag.Error
                                     ("no-handler",
                                      I18n_Calls.Tr_Text
                                        (Msgid   => "the command '{0}' has no handler",
                                         Ctxt    => "error",
                                         Params  =>
                                           [1 =>
                                              I18n_Calls.To_Param
                                                (Aclida.CLI.String_Type_Text.Message_Text_Of (Path_Text))],
                                         Default =>
                                           Aclida.CLI.String_Type_Text.Message_Text_Of
                                             (To_String_Type ("the command ")
                                              & Quoted (Path_Text)
                                              & To_String_Type (" has no handler"))));
                              begin
                                 Diag.Add_Help
                                   (D,
                                    I18n_Calls.Tr_Text
                                      (Msgid   =>
                                         "attach a handler with Set_Handler, or declare a help topic with Make_Topic",
                                       Ctxt    => "help",
                                       Params  => [],
                                       Default =>
                                         "attach a handler with Set_Handler, "
                                         & "or declare a help topic with Make_Topic"));
                                 Emit_Diagnostic (D);
                              end;
                              return Usage_Code (Root_Cmd, Resolved_Cmd_Id);

                           when Exec.Exec_Callback_Error =>
                              --  A custom prerequisite predicate raised: an internal
                              --  error naming the exception, with Exit_Internal. The
                              --  handler never ran (ADR-0042).
                              --  A post-handler hook was reported above already.
                              return Exit_Code (Exec.Exit_Code_Of (Exec_Result));

                           when others                   =>
                              --  A handler, hook or prerequisite error set with
                              --  Set_Error: a diagnostic without span, the
                              --  handler's exit code (FUNC-DIAG-009).
                              Emit_Diagnostic
                                (Diag.Error
                                   ("handler-error",
                                    Aclida.CLI.Text_Seam.Message_Text_Of (Exec.Error_Message_Of (Exec_Result))));
                              --  A pre/post-handler hook Error ends the run
                              --  with the declared hook-rejection status
                              --  (llr_3_hooks.14); a legacy hook that only set
                              --  error state keeps its own exit code.
                              if Exec_Result.Status in Exec.Exec_Pre_Hook_Rejected | Exec.Exec_Post_Hook_Rejected then
                                 return Hook_Rejection_Code (Root_Cmd, Resolved_Cmd_Id);
                              end if;
                              return Exit_Code (Exec.Exit_Code_Of (Exec_Result));
                        end case;
                     end if;
                  end;
               end;
            end;
         end;
      end;

   exception
      when E : others =>
         --  A defect: name the exception and its message, then fail loudly.
         --  Run_With_Argv runs the On_Finalize hooks in its handler for this
         --  path before the exception leaves the run. The occurrence is saved
         --  before the diagnostic is written, and it is the one re-raised even
         --  when writing the diagnostic raises (llr_7_exit_codes.17, human
         --  decision 2026-11-24).
         declare
            Original : Ada.Exceptions.Exception_Occurrence;
         begin
            Ada.Exceptions.Save_Occurrence (Original, E);
            begin
               Emit_Diagnostic
                 (Diag.Error
                    ("internal-error",
                     Aclida.CLI.String_Type_Text.Message_Text_Of (Exception_Identity_Text (Original))));
            exception
               when others =>
                  null;
            end;
            Ada.Exceptions.Reraise_Occurrence (Original);
         end;
   end Run_Core;

   --  Run_Core, then the On_Finalize hooks when On_Initialize ran and the
   --  run did not fire them already (every path: success, handler error,
   --  parse and validation errors, unknown command, help and version
   --  exits, and the loud-failure re-raise), except the documented topic
   --  dispatch (FUNC-HOOK-006 amended, KI-025, ADR-0022).
   --  @relation(FUNC-HOOK-006)
   function Run_With_Argv
     (Root_Cmd : Root_Command_Access; Raw_Argv : Str_Vec.Vector; Native_Argv : Native_Vectors.Vector; Limit : Natural)
      return Exit_Code
   is
      Code        : Exit_Code;
      --  The run's hook flag (ADR-0042, P-CB): a local of this run, not
      --  package state. Set by a caught hook exception; read after finalization.
      Hook_Raised : aliased Boolean := False;

      --  The guaranteed teardown (FUNC-HOOK-006): run the On_Finalize hooks
      --  when On_Initialize ran and the run did not fire them already.  It
      --  is called on the normal return and, from the handler below, before
      --  the loud re-raise, so both paths run it exactly once.  Outcome is
      --  the run's outcome for the hook context; on the re-raise path the
      --  run reports Exit_Internal and the process fails with the
      --  propagated exception instead.
      procedure Finalize_Run (Run_Outcome : Exit_Code) is
         --  The resolved command when resolution succeeded, the root scope
         --  before that (RRD-F2 / T4).
         Cmd_Id : constant Cmd.Command_Id :=
           (if Current_Run.Finalize_Cmd_Id = Cmd.No_Command then Root_Cmd.Root_Id else Current_Run.Finalize_Cmd_Id);
      begin
         if Current_Run.Initialized and then not Current_Run.Finalized and then not Current_Run.Skip_Finalize then
            --  Claim the finalization before invoking the hooks (RRD-F1): a
            --  raising hook must not let another path run them again.
            Current_Run.Finalized := True;
            declare
               Fin_Context : Ctx.Execution_Context := Ctx.Create_Context;
               Outcome     : Hks.Hook_Outcome;
               Error_Msg   : Hks.Callback_Text;
            begin
               Ctx.Set_Command_Name (Fin_Context, Cmd.Get_Name (Cmd.Get_Command (Root_Cmd.Registry, Root_Cmd.Root_Id)));
               --  This context is built from the run's exit code and last error, because
               --  the run's own context is not at hand on this path (an exception,
               --  an early exit). On the normal path the hooks get the run's context,
               --  where a raised handler or middleware is already recorded (ADR-0042,
               --  layer 4). Here the hooks see the run's exit code and its last
               --  error, the one reported on stderr.
               if Length (Current_Run.Last_Error) > 0 then
                  Ctx.Record_Failure
                    (Fin_Context,
                     Aclida.CLI.String_Type_Text.Message_Text_Of (Current_Run.Last_Error),
                     Integer (Run_Outcome));
               end if;
               Ctx.Set_Exit_Code (Fin_Context, Integer (Run_Outcome));
               Hks.Execute_Hooks_At_Point
                 (Hooks      => Root_Cmd.Engine.Hooks,
                  Hook_Point => Hks.On_Finalize,
                  Command_Id => Cmd_Id,
                  Context    => Fin_Context,
                  Outcome    => Outcome,
                  Error_Msg  => Error_Msg);
               --  A finalize hook Error does not change the run's exit code;
               --  it is reported as a warning (llr_3_hooks.12, Q11-c).  This
               --  covers both finalize paths: the normal return and the
               --  loud re-raise (the warning is emitted before the re-raise).
               if Outcome = Hks.Outcome_Error then
                  Emit_Hook_Point_Warning (Hks.On_Finalize, Error_Msg);
               elsif Outcome = Hks.Outcome_Callback_Raised then
                  Report_Raised_Hook (Error_Msg, Hook_Raised'Access);
               end if;
            end;
         end if;
      end Finalize_Run;

      --  The emergency finalization of a defect on its way out (study section
      --  B.5, P7e-15b), Off: the On_Finalize hooks once, from Finalize_Run; a
      --  failure of that finalization is reported as a secondary diagnostic,
      --  and a failing secondary report is abandoned; then the translator
      --  records not yet written. The caller re-raises the saved occurrence
      --  whatever happens here.
      procedure Emergency_Finalization is
      begin
         begin
            Finalize_Run (Exit_Internal);
         exception
            when F : others =>
               --  A failing finalizer is reported, never silent, and
               --  never masks the original exception.  If building or
               --  emitting the report itself raises, the report is
               --  dropped and the ORIGINAL still wins (RRD2-F2).
               begin
                  Emit_Diagnostic
                    (Diag.Error
                       ("internal-error",
                        "On_Finalize hook failed: "
                        & Aclida.CLI.String_Type_Text.Message_Text_Of (Exception_Identity_Text (F))));
               exception
                  when others =>
                     null;
               end;
         end;
         --  The translator records of the run are written before the
         --  original exception leaves (best effort, step 1b). A failure of
         --  this write does not replace the original (llr_7_exit_codes.20).
         begin
            Write_Pending_Translator_Records;
         exception
            when others =>
               null;
         end;
      end Emergency_Finalization;
   begin
      --  A nested Run (any overload, any root) is not supported (A15):
      --  detect it before touching any state, fail loudly and return the
      --  defined internal error.  This is the whole detection contract; a
      --  handler, hook or middleware that calls Run gets Exit_Internal and
      --  an internal-error diagnostic, never silent corruption.  Every
      --  public overload gates on the same helper before anything else so
      --  no call path can diverge.
      if Nested_Run_Rejected then
         return Exit_Internal;
      end if;
      Run_In_Progress := True;
      --  The seam is armed by Run_Core after Recording.Start_Run (Enter_Translator_Run);
      --  here it is only put in the state outside a run, so a defect that leaves
      --  Run_Core before it still finds an unarmed seam and no stale record.
      Leave_Translator_Run;
      Decided_By := 0;
      Translator_Records.Clear;
      begin
         --  Every run starts with healthy standard sinks: the recorded
         --  lost-reader / write-failure state is sticky within a run (so a
         --  broken stream is not hammered), but a host that runs several
         --  commands in one process must not inherit the previous run's
         --  verdict. A one-shot CLI is unaffected -- nothing ran before it.
         Term.Reset_Failures (Active_Stdout.all);
         Term.Reset_Failures (Active_Stderr.all);
         Current_Run :=
           (Initialized     => False,
            Finalized       => False,
            Skip_Finalize   => False,
            Finalize_Cmd_Id => Cmd.No_Command,
            Last_Error      => Empty_String,
            Argv            => Diag.String_Lists.Empty_Vector,
            Path            => Diag.String_Lists.Empty_Vector);
         begin
            Code := Run_Core (Root_Cmd, Raw_Argv, Native_Argv, Hook_Raised'Access, Limit);
         exception
            when E : others =>
               --  A defect on its way out (W2-RD): save the original
               --  occurrence, run the emergency finalization without letting
               --  it replace the original exception (RRD-F1), then re-raise
               --  the ORIGINAL.
               declare
                  Original : Ada.Exceptions.Exception_Occurrence;
               begin
                  Ada.Exceptions.Save_Occurrence (Original, E);
                  Emergency_Finalization;
                  Ada.Exceptions.Reraise_Occurrence (Original);
               end;
         end;
         Finalize_Run (Code);

         --  First failure wins (ADR-0042, human decision 2026-11-05): a hook
         --  that raised -- in the body or in On_Finalize, which runs after the
         --  body on every success path -- turns a run that would otherwise
         --  succeed into Exit_Internal. A run that already failed keeps its code.
         if Hook_Raised and then Integer (Code) = Integer (Exit_Success) then
            Code := Exit_Internal;
         end if;

         --  Step 4 of the T3-11 final sequence (ADR-0042, section 3.3): the lowest
         --  reported translator record decides the code when the run succeeded, or
         --  when it comes before the failure that decided a run that did not
         --  succeed.  A numbered failure that did not end the run (a warning rule,
         --  a shortcut error the run went on past) is not a decision.  A code the
         --  run returned without a numbered failure is kept.
         declare
            Lowest : constant Diag.Sequence_Number := Lowest_Translator_Record;
         begin
            if Lowest > 0
              and then (Integer (Code) = Integer (Exit_Success) or else (Decided_By > 0 and then Lowest < Decided_By))
            then
               Code := Exit_Internal;
            end if;
         end;

         --  The sink outcome is decided HERE, after the last possible
         --  framework write: the On_Finalize hooks (and a warning about a
         --  failed one) write to the same sinks, so a closed stderr during
         --  finalization still reaches the exit status (llr_39_nfr.8, .9).
         --  The output stream failed (llr_39_nfr.8, .9). Both streams are
         --  checked: stdout is the one a pipeline usually closes, but
         --  stderr can be redirected to the same kind of target.
         declare
            Lost_Reader   : constant Boolean :=
              Term.Broken_Pipe (Active_Stdout.all) or else Term.Broken_Pipe (Active_Stderr.all);
            Out_Failed    : constant Boolean := Term.Write_Failed (Active_Stdout.all);
            Err_Failed    : constant Boolean := Term.Write_Failed (Active_Stderr.all);
            Write_Failed  : constant Boolean := Out_Failed or else Err_Failed;
            --  Lost application bytes on a stream whose reader then left
            --  are not a finding: the reader never saw that stream (the
            --  quiet 141 case of llr_39_nfr.9).
            Out_Lost      : constant Boolean :=
              Term.Buffered_Output_Lost (Active_Stdout.all) and then not Term.Broken_Pipe (Active_Stdout.all);
            Err_Lost      : constant Boolean :=
              Term.Buffered_Output_Lost (Active_Stderr.all) and then not Term.Broken_Pipe (Active_Stderr.all);
            Buffered_Lost : constant Boolean := Out_Lost or else Err_Lost;
            --  The facts belong to the handle that failed, not to the one
            --  the diagnostic is printed on.
            Failed_Sink   : constant Terminal_Ptr := (if Out_Failed then Active_Stdout else Active_Stderr);
         begin
            if Buffered_Lost then
               --  The flush before a successful write dropped the
               --  application's buffered bytes (llr_39_nfr.9): say so,
               --  naming the stream, so the loss is never silent.
               declare
                  Stream : constant String := (if Out_Lost then "standard output" else "standard error");
               begin
                  Emit_Diagnostic
                    (Diag.Error
                       ("output-buffered-lost",
                        I18n_Calls.Tr_Text
                          (Msgid   => "buffered output on '{0}' is lost",
                           Ctxt    => "error",
                           Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Stream))],
                           Default =>
                             Aclida.CLI.String_Type_Text.Message_Text_Of
                               (To_String_Type ("buffered output on '")
                                & To_String_Type (Stream)
                                & To_String_Type ("' is lost")))));
               end;
               if Integer (Code) = Integer (Exit_Success) then
                  Code := Exit_Failure;
               end if;
            elsif Write_Failed then
               --  A real I/O error (a full disk, EIO, a closed
               --  descriptor): the output was not delivered. Say so on
               --  stderr when that sink still works, and fail with the
               --  framework's failure status whatever the run reported,
               --  because a run that produced no output did not succeed.
               declare
                  Stream : constant String := (if Out_Failed then "standard output" else "standard error");
                  Detail : constant String := Term.Write_Failure_Message (Failed_Sink.all);
                  Number : constant Integer := Term.Write_Failure_Number (Failed_Sink.all);
               begin
                  Emit_Diagnostic
                    (Diag.Error
                       ("output-error",
                        I18n_Calls.Tr_Text
                          (Msgid   => "cannot write to '{0}': {1}",
                           Ctxt    => "error",
                           Params  =>
                             [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Stream)),
                              2 =>
                                I18n_Calls.To_Param
                                  (Aclida.CLI.String_Type_Text.Message_Text_Of
                                     ((if Detail'Length > 0
                                       then To_String_Type (Detail)
                                       else To_String_Type ("OS error ") & Integer'Image (Number))))],
                           Default =>
                             Aclida.CLI.String_Type_Text.Message_Text_Of
                               (To_String_Type ("cannot write to '")
                                & To_String_Type (Stream)
                                & String'("': ")
                                & (if Detail'Length > 0
                                   then To_String_Type (Detail)
                                   else To_String_Type ("OS error ") & Integer'Image (Number))))));
               end;
               --  A run that already failed keeps its own (more precise)
               --  status: the diagnostic tells where the output went.
               if Integer (Code) = Integer (Exit_Success) then
                  Code := Exit_Failure;
               end if;
            elsif Lost_Reader and then Integer (Code) = Integer (Exit_Success) then
               --  Only a reader went away (`prog | head -1`): the sink
               --  stopped without a diagnostic and the run ends quietly
               --  with 128 + SIGPIPE. A run that already reported an
               --  error keeps its own status.
               Code := Exit_Lost_Reader;
            end if;
         end;
         --  Step 6, the final reporting point: the translator records not yet
         --  written are written now, last (ADR-0042, section 3.3).  Step 7, the
         --  post-report sink check (llr_39_nfr.11): a failure of standard error or
         --  standard output caused by that write applies the status rule once; it
         --  writes nothing and calls no translator.
         Write_Pending_Translator_Records;
         if Integer (Code) = Integer (Exit_Success) then
            if Term.Write_Failed (Active_Stdout.all)
              or else Term.Write_Failed (Active_Stderr.all)
              or else Term.Buffered_Output_Lost (Active_Stdout.all)
              or else Term.Buffered_Output_Lost (Active_Stderr.all)
            then
               Code := Exit_Failure;
            elsif Term.Broken_Pipe (Active_Stdout.all) or else Term.Broken_Pipe (Active_Stderr.all) then
               Code := Exit_Lost_Reader;
            end if;
         end if;
         Run_In_Progress := False;
         Leave_Translator_Run;
         return Code;
      exception
         when others =>
            Run_In_Progress := False;
            Leave_Translator_Run;
            raise;
      end;
   end Run_With_Argv;

   --  The ingress shared by every Run overload (A-U2-5, ADR-0045 section 4): the native
   --  octets of the arguments are checked against Limit before any text is derived, and an
   --  argument above it rejects the run before parsing (the usage exit code and the U0
   --  message on the active stderr). Otherwise the text of each argument is its octets with
   --  each ill-formed subpart replaced by U+FFFD, and Run_With_Argv receives the text beside
   --  the octets, which are the raw values. The process path and the explicit paths differ
   --  only in where Native comes from.
   --  The argv rejected for an element above the limit (A-U2-5): the U0 message on the active
   --  stderr, and the usage exit code of the root.
   function Oversized_Argv_Exit (Root_Cmd : Root_Command_Access) return Exit_Code is
      Code : Exit_Code;
   begin
      Aclida.CLI.Ingress_Rejection.Reject_Oversized (Active_Stderr.all, Usage_Code (Root_Cmd, Root_Cmd.Root_Id), Code);
      return Code;
   end Oversized_Argv_Exit;

   --  The explicit-argv path: the length check of each element, then the text each element
   --  decodes to (Algorithm R, Aclida.CLI.Text_Seam) beside its raw octets.
   function Run_Ingress
     (Root_Cmd : Root_Command_Access; Native : Native_Vectors.Vector; Limit : Natural) return Exit_Code
   is
      Arg_Count : constant Natural := Natural (Native_Vectors.Length (Native));
      Raw_Argv  : Str_Vec.Vector := Str_Vec.Empty_Vector (Str_Vec.Capacity_Range (Natural'Max (1, Arg_Count)));
      Lengths   : Aclida.CLI.Ingress.Length_Array (1 .. Arg_Count);
   begin
      --  The check establishes the bound of To_UTF_8_Text below.
      for I in 1 .. Arg_Count loop
         Lengths (I) := Native_Vectors.Element (Native, I)'Length;
      end loop;
      if Aclida.CLI.Ingress.First_Oversized (Lengths, Limit) /= 0 then
         return Oversized_Argv_Exit (Root_Cmd);
      end if;
      for I in 1 .. Arg_Count loop
         Str_Vec.Append
           (Raw_Argv, Aclida.CLI.String_Type_Text.To_UTF_8_Text (To_String_Type (Native_Vectors.Element (Native, I))));
      end loop;
      return Run_With_Argv (Root_Cmd, Raw_Argv, Native, Limit);
   end Run_Ingress;

   --  Process-command-line entry point (FUNC-CMD-011): the octets and the text of each argument come
   --  from the OS ingress seam (Aclida.OS_Ingress). The text is the OS body's: Algorithm R on POSIX,
   --  UTF-16 decoding on Windows. The shared core Run_With_Argv receives the text and the octets.
   function Run (Root_Cmd : Root_Command_Access) return Exit_Code is
   begin
      --  Nested gate FIRST (A17): a nested call must not even read the OS
      --  command line before it is rejected.
      if Nested_Run_Rejected then
         return Exit_Internal;
      end if;
      declare
         Arg_Count : constant Natural := Aclida.OS_Ingress.Argument_Count;
         Lengths   : Aclida.CLI.Ingress.Length_Array (1 .. Arg_Count);
         Native    : Native_Vectors.Vector;
         Text      : Str_Vec.Vector := Str_Vec.Empty_Vector (Str_Vec.Capacity_Range (Natural'Max (1, Arg_Count)));
      begin
         --  The length of each argument, from the seam, before its text is taken (A-U2-5).
         for I in 1 .. Arg_Count loop
            Lengths (I) := Aclida.OS_Ingress.Argument_Length (I);
         end loop;
         if Aclida.CLI.Ingress.First_Oversized (Lengths, Aclida.CLI.Ingress.Argv_Limit) /= 0 then
            return Oversized_Argv_Exit (Root_Cmd);
         end if;
         for I in 1 .. Arg_Count loop
            Native_Vectors.Append (Native, Aclida.OS_Ingress.Argument_Raw (I));
            Str_Vec.Append (Text, Aclida.OS_Ingress.Argument_Text (I));
         end loop;
         return Run_With_Argv (Root_Cmd, Text, Native, Aclida.CLI.Ingress.Argv_Limit);
      end;
   end Run;

   --  Explicit-argv entry point (FUNC-CMD-011 / REQ-TOPIC-004 / REQ-TOPIC-009).
   --
   --  Behaviourally identical to the parameterless Run: the synthetic Argv
   --  (user tokens only, no program-name slot, native octets) is threaded through
   --  the SAME ingress and Run_With_Argv core — shortcut expansion, early exits, lexing,
   --  parsing, resolution, the REQ-TOPIC-004 topic bypass and the
   --  REQ-TOPIC-009 missing-handler diagnostic all operate on Argv instead
   --  of the process command line.  This is the dispatch seam used by the
   --  test battery (and future embedders) to drive the full pipeline
   --  in-process.
   function Run (Root_Cmd : Root_Command_Access; Argv : Aclida.CLI.Native_Vectors.Vector) return Exit_Code is
   begin
      --  Nested gate FIRST (A17), before any state access.
      if Nested_Run_Rejected then
         return Exit_Internal;
      end if;
      return Run_Ingress (Root_Cmd, Argv, Aclida.CLI.Ingress.Argv_Limit);
   end Run;

   --  Injected-sink entry point (FUNC-CMD-022): the active sinks denote the
   --  actuals for this call only. The previous sinks (not the defaults) are
   --  put back when the call returns or propagates, so the caller's sinks
   --  are intact afterwards. The unchecked accesses never outlive the call.
   --
   --  A17: the nested gate runs BEFORE the sinks are saved or changed, so a
   --  nested injected call is rejected on the OUTER run's stderr and never
   --  touches the sinks it was handed.
   function Run_With_Limit
     (Root_Cmd : Root_Command_Access;
      Argv     : Aclida.CLI.Native_Vectors.Vector;
      Limit    : Natural;
      Stdout   : aliased in out Aclida.CLI.Terminal_Seam.Terminal;
      Stderr   : aliased in out Aclida.CLI.Terminal_Seam.Terminal) return Exit_Code is
   begin
      if Nested_Run_Rejected then
         return Exit_Internal;
      end if;
      declare
         Saved_Stdout : constant Terminal_Ptr := Active_Stdout;
         Saved_Stderr : constant Terminal_Ptr := Active_Stderr;
         Code         : Exit_Code;
      begin
         Active_Stdout := Stdout'Unchecked_Access;
         Active_Stderr := Stderr'Unchecked_Access;
         begin
            Code := Run_Ingress (Root_Cmd, Argv, Limit);
         exception
            when others =>
               Active_Stdout := Saved_Stdout;
               Active_Stderr := Saved_Stderr;
               raise;
         end;
         Active_Stdout := Saved_Stdout;
         Active_Stderr := Saved_Stderr;
         return Code;
      end;
   end Run_With_Limit;

   function Run
     (Root_Cmd : Root_Command_Access;
      Argv     : Aclida.CLI.Native_Vectors.Vector;
      Stdout   : aliased in out Aclida.CLI.Terminal_Seam.Terminal;
      Stderr   : aliased in out Aclida.CLI.Terminal_Seam.Terminal) return Exit_Code
   is (Run_With_Limit (Root_Cmd, Argv, Aclida.CLI.Ingress.Argv_Limit, Stdout, Stderr));

   ---------------------------------------------------------------------------
   --  Unknown Parameter Mode (FUNC-PARSE-007) @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   procedure Set_Unknown_Parameter_Mode
     (Root : Root_Command_Access; Mode : Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode) is
   begin
      Root.Unknown_Mode := Mode;
   end Set_Unknown_Parameter_Mode;

   function Get_Unknown_Parameter_Mode
     (Root : Root_Command_Access) return Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode is
   begin
      return Root.Unknown_Mode;
   end Get_Unknown_Parameter_Mode;

   procedure Set_Unknown_Parameter_Mode
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Mode       : Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode)
   is
      Target_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry, Command_Id);
   begin
      Cmd.Set_Unknown_Mode (Target_Cmd, Mode);
      Cmd.Update_Command (Root.Registry, Command_Id, Target_Cmd);
   end Set_Unknown_Parameter_Mode;

   procedure Set_Collected_Argument_Warning (Root : Root_Command_Access; Enabled : Boolean) is
   begin
      Root.Collected_Warning := Enabled;
   end Set_Collected_Argument_Warning;

   procedure Set_Collected_Argument_Warning
     (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id; Enabled : Boolean)
   is
      Target_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry, Command_Id);
   begin
      Cmd.Set_Collected_Warning (Target_Cmd, Enabled);
      Cmd.Update_Command (Root.Registry, Command_Id, Target_Cmd);
   end Set_Collected_Argument_Warning;

   ---------------------------------------------------------------------------
   --  Completion Support
   ---------------------------------------------------------------------------

   procedure Disable_Completion (Root : Root_Command_Access) is
   begin
      Root.Completion_Enabled := False;
   end Disable_Completion;

   function Has_Completion (Root : Root_Command_Access) return Boolean is
   begin
      return Root.Completion_Enabled;
   end Has_Completion;

   --  Claims three built-in slots (shell, --install, __complete), once per
   --  root (contract: forward declaration above Run, llr_8_parse.43).
   procedure Add_Builtin_Completion_Subcommand (Root : Root_Command_Access) is
      Completion_Cmd : Cmd.Command := Cmd.Make_Direct_Command ("completion", "Generate shell completion scripts");
      Complete_Cmd   : Cmd.Command := Cmd.Make_Direct_Command ("__complete", "Internal: handle TAB completion");
      Child_Id       : Cmd.Command_Id;
   begin
      --  Set long description for the completion command
      --  I18N-LOCALIZATION: this long description and the flag/argument
      --  descriptions below are IR-carried app-owned text — they flow
      --  through the help builder's app-text copy path (§4.6.J) and are
      --  already translated at consumption; NOT routed here (would
      --  double-translate).
      Cmd.Set_Long_Description
        (Completion_Cmd,
         ("Generate shell completion scripts for Bash, Zsh, Fish, or PowerShell."
          & " When SHELL is omitted, the current shell is auto-detected from"
          & " the environment."));

      --  Add the visible completion subcommand
      Cmd.Add_Subcommand
        (Registry => Root.Registry, Parent_Id => Root.Root_Id, Cmd => Completion_Cmd, Child_Id => Child_Id);
      Root.Builtins.Completion_Id := Cmd.Command_Id_Extended (Child_Id);
      Exec.Attach_Handler (Root.Engine, Child_Id, Handle_Completion'Access);

      --  Usage examples, spelled with the program's name (FUNC-HELP-019).
      declare
         App : constant String_Type := Get_Name (Root);

         procedure Example (Description : String; Command : String_Type) is
         begin
            Add_Example
              (Root,
               Child_Id,
               Aclida.CLI.Help.Make_Example (Description, Aclida.CLI.String_Type_Text.Message_Text_Of (Command)));
         end Example;
      begin
         Example ("Emit the script for the current shell", App & To_String_Type (" completion"));
         Example ("Output the Bash completion script", App & To_String_Type (" completion bash"));
         Example ("Output the Zsh completion script", App & To_String_Type (" completion zsh"));
         Example ("Install the script for the current shell", App & To_String_Type (" completion --install"));
         Example
           ("Enable completions in the current Bash session",
            To_String_Type ("eval ""$(") & App & To_String_Type (" completion bash)"""));
      end;

      --  FUNC-SHELL-009 / llr_20_shell.46: the shell selector is registry-
      --  aware, so it accepts the built-ins, their aliases and every
      --  application-registered backend, and derives the help listing, the
      --  allowed-values listing and the IR acceptedValues from the registry.
      --  Invalid shells are rejected by the parser (A68) with the same
      --  invalid-value diagnostic and did-you-mean as the catalog channel.
      Root.Builtins.Completion_Shell_Arg :=
        Shell_Registry.Create_Selector
          (Registry    => Root_Command (Root.all).Shell_Backends'Access,
           Name        => "shell",
           Description => "Shell to generate completions for (auto-detected when omitted)",
           Arity_In    => Ari.Optional);

      Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
      Root.Custom_Args.Args (Root.Custom_Args.Count) :=
        (Arg => Root.Builtins.Completion_Shell_Arg, Command_Id => Cmd.Command_Id_Extended (Child_Id));

      --  FUNC-SHELL-016: the --install mode auto-installs the generated script
      --  into the per-shell XDG path instead of printing it to stdout.
      declare
         Install_Flag : constant Args.Flag_Access :=
           Args.New_Flag
             (Long_Name          => "install",
              Description        => "Auto-install the completion script to the per-shell XDG path",
              Default_Value      => False,
              No_Negation        => True,
              Hide_Default_Value => True,
              Inheritable        => False);
      begin
         Root.Builtins.Completion_Install_Flag := Args.To_Argument_Access (Install_Flag);

         Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
         Root.Custom_Args.Args (Root.Custom_Args.Count) :=
           (Arg => Args.Argument_Access (Install_Flag), Command_Id => Cmd.Command_Id_Extended (Child_Id));
         Sync_Option_To_Command (Root.Registry, Child_Id, Args.Argument_Access (Install_Flag));
      end;

      --  Add the hidden __complete subcommand (called by shell scripts)
      Cmd.Set_Hidden (Complete_Cmd);
      Cmd.Add_Subcommand
        (Registry => Root.Registry, Parent_Id => Root.Root_Id, Cmd => Complete_Cmd, Child_Id => Child_Id);
      Root.Builtins.Complete_Id := Cmd.Command_Id_Extended (Child_Id);
      Exec.Attach_Handler (Root.Engine, Child_Id, Handle_Complete'Access);

      Root.Builtins.Complete_Words_Arg :=
        String_Args.Create_Argument
          (Name => "words", Description => "Command-line words to complete", Arity_In => Ari.Any_Count, Hidden => True);

      Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
      Root.Custom_Args.Args (Root.Custom_Args.Count) :=
        (Arg => Root.Builtins.Complete_Words_Arg, Command_Id => Cmd.Command_Id_Extended (Child_Id));
      Root.Builtins.Completion_Installed := True;
   end Add_Builtin_Completion_Subcommand;

   ---------------------------------------------------------------------------
   --  Built-in __dump-registry subcommand (COMMAND-IR-JSON-DUMP)
   --  @relation(REQ-IRJSON-008)
   ---------------------------------------------------------------------------

   --  Register the hidden '__dump-registry' dev subcommand, mirroring the
   --  '__complete' registration above (Make_Direct_Command + Set_Hidden +
   --  Add_Subcommand + Attach_Handler).  The captured child Id is kept in
   --  Root.Builtins.Dump_Id so Handle_Dump_Registry can exclude the dump
   --  command from its own emitted document via Add_Excluded_Command.
   --  @relation(REQ-IRJSON-008)
   procedure Add_Builtin_Dump_Subcommand (Root : Root_Command_Access) is
      Dump_Cmd : Cmd.Command :=
        Cmd.Make_Direct_Command (Ser.Dump_Command_Name, "Internal: dump the command registry as a JSON document");
      Child_Id : Cmd.Command_Id;
   begin
      Cmd.Set_Hidden (Dump_Cmd);
      Cmd.Add_Subcommand (Registry => Root.Registry, Parent_Id => Root.Root_Id, Cmd => Dump_Cmd, Child_Id => Child_Id);
      Exec.Attach_Handler (Root.Engine, Child_Id, Handle_Dump_Registry'Access);
      Root.Builtins.Dump_Id := Child_Id;
   end Add_Builtin_Dump_Subcommand;

   procedure Handle_Completion (Context : in out Aclida.CLI.Context.Execution_Context) is
      use Aclida.CLI.Completion.Shells;
      use Shell_Detect;
      use type Aclida.CLI.Completion.Install.Install_Status;

      Shell_Set         : constant Boolean := Args.Is_Set (Running_Builtins.Completion_Shell_Arg);
      App_Name          : constant String_Type := Get_Name (Current_Root);
      Install_Requested : constant Boolean := Args.Is_Set (Running_Builtins.Completion_Install_Flag);
      --  FUNC-SHELL-016: the shell backend is selected by the single positional
      --  argument; there is no redundant output-format selector.

      --  Registry-derived selector listing for the "cannot find the current
      --  shell" help (llr_20_shell.45): built-ins first, then registered
      --  backends, in registration order.  With only the four built-ins it
      --  is byte-identical to the catalog listing (llr_20_shell.41).
      function Registered_Shell_Selectors return String_Type is
         Result : String_Type := Empty_String;
      begin
         for I in 1 .. Shell_Registry.Length (Current_Root.Shell_Backends) loop
            if I > 1 then
               Result := Result & To_String_Type ("|");
            end if;
            Result := Result & Shell_Registry.Element (Current_Root.Shell_Backends, I).Name;
         end loop;
         return Result;
      end Registered_Shell_Selectors;

      --  Write the generated script to an install target path (FUNC-SHELL-016):
      --  create the parent directories as needed, write the script bytes, and
      --  report the written location plus any follow-up action.
      procedure Write_And_Report (Path : String; Backend : Shell_Backend.Shell_Backend_Access) is
         use Ada.Directories;
         Script : constant String := Backend.Generate_Script (Aclida.CLI.String_Type_Text.Message_Text_Of (App_Name));
      begin
         --  The path is raw octets (Raw_Install_Path): Ada.Directories and Stream_IO take them as they are.
         declare
            Path_Str : constant String := Path;
         begin
            --  Create every parent directory of the target file as needed.
            if not Exists (Path_Str) then
               Create_Path (Containing_Directory (Path_Str));
            end if;
         end;

         --  Raw bytes: the file holds exactly the script that
         --  `completion <shell>` prints (Text_IO would re-encode non-ASCII
         --  bytes under -gnatW8 and add a line terminator on Close).
         declare
            File : Ada.Streams.Stream_IO.File_Type;
         begin
            Ada.Streams.Stream_IO.Create (File, Ada.Streams.Stream_IO.Out_File, Path);
            String'Write (Ada.Streams.Stream_IO.Stream (File), Script);
            Ada.Streams.Stream_IO.Close (File);
         end;
         Term.Emit_Line
           (Active_Stdout.all,
            Term.Plain
              ("Installed "
               & Aclida.CLI.String_Type_Text.Message_Text_Of (App_Name)
               & " completions for "
               & Backend.Name
               & ": "
               & Path));
         Term.Emit_Line (Active_Stdout.all, Term.Plain (Backend.Reload_Hint));
      end Write_And_Report;
   begin

      if Install_Requested and then not Shell_Set then
         --  --install requires a shell selector (FUNC-SHELL-016).
         declare
            Example : constant String_Type := App_Name & To_String_Type (" completion --install bash");
            D       : Diag.Diagnostic :=
              Diag.Error
                ("missing-argument",
                 I18n_Calls.Tr_Text
                   (Msgid   => "the option '{0}' requires a shell",
                    Ctxt    => "error",
                    Params  => [1 => I18n_Calls.To_Param ("--install")],
                    Default => "the option '--install' requires a shell"));
         begin
            Diag.Add_Help
              (D,
               I18n_Calls.Tr_Text
                 (Msgid   => "write the name of the shell: '{0}'",
                  Ctxt    => "help",
                  Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Example))],
                  Default =>
                    Aclida.CLI.String_Type_Text.Message_Text_Of
                      (To_String_Type ("write the name of the shell: ") & Quoted (Example))));
            Builtin_Failure (Context, D);
         end;
         return;
      end if;

      if not Shell_Set then
         --  SHELL-COMP-POLISH (FUNC-SHELL-016 / FUNC-SHELL-001): no explicit
         --  shell argument — detect the invoking shell from the environment
         --  and emit its script exactly as if the shell had been named.
         declare
            Detection     : constant Shell_Detect.Shell_Detection :=
              Shell_Detect.Detect_Shell (Root_Command (Current_Root.all).Shell_Backends'Access);
            --  The detected texts, the octets as received
            Detected_Name : constant String_Type := To_String_Type (Shell_Detect.Shell_Name_Of (Detection));
            Detected_Ver  : constant String_Type := To_String_Type (Shell_Detect.Version_Of (Detection));
         begin
            if Shell_Detect.Status_Of (Detection) = Shell_Detect.Not_Detected then
               declare
                  Form : constant String_Type :=
                    App_Name & To_String_Type (" completion <") & Registered_Shell_Selectors & To_String_Type (">");
                  D    : Diag.Diagnostic :=
                    Diag.Error
                      ("completion-error",
                       I18n_Calls.Tr_Text
                         (Msgid   => "cannot find the current shell",
                          Ctxt    => "error",
                          Params  => [],
                          Default => "cannot find the current shell"));
               begin
                  Diag.Add_Help
                    (D,
                     I18n_Calls.Tr_Text
                       (Msgid   => "write the name of the shell: '{0}'",
                        Ctxt    => "help",
                        Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Form))],
                        Default =>
                          Aclida.CLI.String_Type_Text.Message_Text_Of
                            (To_String_Type ("write the name of the shell: ") & Quoted (Form))));
                  Builtin_Failure (Context, D);
               end;
               return;
            elsif Shell_Detect.Status_Of (Detection) = Shell_Detect.Unrecognized_Shell then
               declare
                  D : Diag.Diagnostic :=
                    Diag.Error
                      ("completion-error",
                       I18n_Calls.Tr_Text
                         (Msgid   => "the current shell '{0}' is not supported",
                          Ctxt    => "error",
                          Params  =>
                            [1 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Detected_Name))],
                          Default =>
                            Aclida.CLI.String_Type_Text.Message_Text_Of
                              (To_String_Type ("the current shell ")
                               & Quoted (Detected_Name)
                               & To_String_Type (" is not supported"))));
               begin
                  Diag.Add_Note
                    (D,
                     I18n_Calls.Tr_Text
                       (Msgid   => "supported shells: {0}",
                        Ctxt    => "note",
                        Params  => [1 => I18n_Calls.To_Param (Supported_Version_Summary)],
                        Default => "supported shells: " & Supported_Version_Summary));
                  Builtin_Failure (Context, D);
               end;
               return;
            elsif Shell_Detect.Status_Of (Detection) = Shell_Detect.Unsupported_Version then
               declare
                  D : Diag.Diagnostic :=
                    Diag.Error
                      ("completion-error",
                       I18n_Calls.Tr_Text
                         (Msgid   => "version {1} of {0} is not supported",
                          Ctxt    => "error",
                          Params  =>
                            [1 => I18n_Calls.To_Param (Shell_Detect.Backend_Of (Detection).Name),
                             2 => I18n_Calls.To_Param (Aclida.CLI.String_Type_Text.Message_Text_Of (Detected_Ver))],
                          Default =>
                            "version "
                            & Aclida.CLI.String_Type_Text.Message_Text_Of (Detected_Ver)
                            & " of "
                            & Shell_Detect.Backend_Of (Detection).Name
                            & " is not supported"));
               begin
                  Diag.Add_Note
                    (D,
                     I18n_Calls.Tr_Text
                       (Msgid   => "the minimum version is {0} {1}",
                        Ctxt    => "note",
                        Params  =>
                          [1 => I18n_Calls.To_Param (Shell_Detect.Backend_Of (Detection).Name),
                           2 => I18n_Calls.To_Param (Shell_Detect.Backend_Of (Detection).Minimum_Version)],
                        Default =>
                          "the minimum version is "
                          & Shell_Detect.Backend_Of (Detection).Name
                          & " "
                          & Shell_Detect.Backend_Of (Detection).Minimum_Version));
                  Builtin_Failure (Context, D);
               end;
               return;
            end if;

            --  Detection succeeded: emit the script for the detected backend.
            Term.Emit
              (Active_Stdout.all,
               Term.Plain
                 (Shell_Detect.Backend_Of (Detection).Generate_Script
                    (Aclida.CLI.String_Type_Text.Message_Text_Of (App_Name))));
            return;
         end;
      else
         --  FUNC-SHELL-009: the shell selector is registry-aware; invalid
         --  shells were already rejected by the parser (A68) with the
         --  registry-derived listing, so the selected value resolves to a
         --  registered backend here.
         declare
            Selected : Shell_Backend.Nullable_Shell_Backend_Access;
         begin
            Shell_Registry.Find
              (Current_Root.Shell_Backends, Args.Get_Value (Running_Builtins.Completion_Shell_Arg), Selected);
            if Selected = null then
               --  Defensive: the parser rejects unknown shells before the
               --  handler runs; keep the diagnostic registry-derived.
               Builtin_Failure
                 (Context,
                  Diag.Error
                    ("completion-error",
                     I18n_Calls.Tr_Text
                       (Msgid   => "the current shell '{0}' is not supported",
                        Ctxt    => "error",
                        Params  =>
                          [1 =>
                             I18n_Calls.To_Param
                               (Aclida.CLI.Text_Seam.Message_Text_Of
                                  (Args.Get_Value (Running_Builtins.Completion_Shell_Arg)))],
                        Default =>
                          Aclida.CLI.String_Type_Text.Message_Text_Of
                            (To_String_Type ("the current shell ")
                             & Quoted (To_String_Type (Args.Get_Value (Running_Builtins.Completion_Shell_Arg)))
                             & To_String_Type (" is not supported")))));
               return;
            end if;

            if not Install_Requested then
               --  Default mode: emit the backend's script to stdout.
               Term.Emit
                 (Active_Stdout.all,
                  Term.Plain (Selected.Generate_Script (Aclida.CLI.String_Type_Text.Message_Text_Of (App_Name))));
               return;
            end if;

            --  FUNC-SHELL-016 / llr_20_shell.48: --install auto-install mode.
            if not Selected.Is_Install_Supported then
               Builtin_Failure
                 (Context,
                  Diag.Error
                    ("completion-error",
                     Selected.Unsupported_Message (Aclida.CLI.String_Type_Text.Message_Text_Of (App_Name))));
               return;
            end if;

            declare
               Resolved : constant Inst.Resolved_Install_Path :=
                 Inst.Resolve_Install_Path_From_Environment
                   (Selected.all, Aclida.CLI.String_Type_Text.Message_Text_Of (App_Name));
            begin
               if Resolved.Status = Shell_Backend.Undeterminable or else Shell_Backend.Raw_Path (Resolved.Path) = ""
               then
                  declare
                     D : Diag.Diagnostic :=
                       Diag.Error
                         ("completion-error",
                          I18n_Calls.Tr_Text
                            (Msgid   => "cannot find the installation path for {0}",
                             Ctxt    => "error",
                             Params  => [1 => I18n_Calls.To_Param (Selected.Name)],
                             Default => "cannot find the installation path for " & Selected.Name));
                  begin
                     Diag.Add_Help
                       (D,
                        I18n_Calls.Tr_Text
                          (Msgid   => "set the environment variable 'HOME'",
                           Ctxt    => "help",
                           Params  => [],
                           Default => "set the environment variable 'HOME'"));
                     Builtin_Failure (Context, D);
                  end;
                  return;
               end if;

               Write_And_Report (Shell_Backend.Raw_Path (Resolved.Path), Selected);
            end;
         end;
      end if;
   end Handle_Completion;

   procedure Handle_Complete (Context : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Context);
      use Aclida.CLI.Completion.Engine;

      Word_Values : constant Aclida.Containers.String_Vectors.Vector :=
        Args.Get_Values (Running_Builtins.Complete_Words_Arg);
      Arg_Count   : constant Natural := Natural (Aclida.Containers.String_Vectors.Length (Word_Values));
   begin
      if Arg_Count = 0 then
         --  No words to complete — nothing to do
         return;
      end if;

      --  Collect positional arguments into a word array.  Words(1) is reserved
      --  for the program (root command) name: Generate_Completions expects the
      --  leading binary name at index 1 (FUNC-SHELL-015) and resolves nested
      --  subcommands from index 2 onward.  The generated shell scripts strip the
      --  binary name from the token stream they forward (each "Drops_Program_Name"
      --  regression), so it is re-anchored here so the engine always receives the
      --  same [program, token1, token2, ...] shape regardless of path (raw CLI or
      --  generated script).
      declare
         Words  : Aclida.Containers.String_Vectors.Vector :=
           Aclida.Containers.String_Vectors.Empty_Vector (Ada.Containers.Count_Type (Arg_Count + 1));
         Cursor : Positive;
         Result : Aclida.CLI.Completion.Completion_Result;
      begin
         Aclida.Containers.String_Vectors.Append
           (Words, Cmd.Get_Name (Cmd.Get_Command (Current_Root.Registry, Current_Root.Root_Id)));
         for I in 1 .. Arg_Count loop
            pragma Loop_Invariant (Aclida.Containers.String_Vectors.Length (Words) = Ada.Containers.Count_Type (I));
            Aclida.Containers.String_Vectors.Append (Words, Aclida.Containers.String_Vectors.Element (Word_Values, I));
         end loop;

         --  Read cursor position from environment, default to the last word.
         --  ACLIDA_COMP_CWORD is the shell's 0-based index into the FULL word
         --  array (binary name included); +1 yields a 1-based index into Words,
         --  whose index 1 is the binary name, matching the full native array.
         declare
            Cword_Name : constant Aclida.UTF_8.UTF_8_String := "ACLIDA_COMP_CWORD";
         begin
            --  Q-U3-3 (A3): an oversized value keeps the default cursor, as an unparsable one does.
            Cursor := Env_Cursor (Env.Read (Cword_Name), Arg_Count);
         end;

         --  Generate completions
         Result :=
           Generate_Completions
             (Registry          => Current_Root.Registry,
              Root_Id           => Current_Root.Root_Id,
              Words             => Words,
              Cursor            => Cursor,
              Argument_Lookup   => Lookup_Argument_By_Long_Name'Access,
              Default_Policy    => Current_Root.Default_Occurrences,
              Positional_Lookup => Lookup_Positional'Access);

         --  Select the backend from ACLIDA_COMPLETE_SHELL through the
         --  registry, so an application-registered backend formats the
         --  result too; fall back to the first registered backend (today:
         --  Bash) when the variable is unset or names no backend.
         declare
            Shell_Name : constant Aclida.UTF_8.UTF_8_String := "ACLIDA_COMPLETE_SHELL";
            Selected   : Shell_Backend.Nullable_Shell_Backend_Access;
         begin
            Shell_Registry.Find
              (Current_Root.Shell_Backends,
               Aclida.CLI.String_Type_Text.Message_Text_Of (Env_Shell_Name (Env.Read (Shell_Name))),
               Selected);

            if Selected = null and then Shell_Registry.Length (Current_Root.Shell_Backends) > 0 then
               Selected := Shell_Registry.Element (Current_Root.Shell_Backends, 1);
            end if;

            if Selected /= null then
               --  Output formatted result for the shell to parse
               Term.Emit (Active_Stdout.all, Term.Plain (Selected.Format_Output (Result)));
            end if;
         end;
      end;
   end Handle_Complete;

   ---------------------------------------------------------------------------
   --  Built-in __dump-registry handler (COMMAND-IR-JSON-DUMP)
   --  @relation(REQ-IRJSON-008)
   ---------------------------------------------------------------------------

   --  Assemble the Dump_Input feed from the executing root and print the
   --  serialized OpenCLI + Aclida superset JSON document to stdout, then
   --  exit 0.  The dump command excludes itself from the emitted document
   --  (D8: captured Id, never a name match).  Feed entries replicate
   --  Root.Custom_Args in registration order; null slots (never read per
   --  ADR-0015's fallback convention) are skipped.
   --  @relation(REQ-IRJSON-001) @relation(REQ-IRJSON-008)
   procedure Handle_Dump_Registry (Context : in out Ctx.Execution_Context) is
      Options      : Ser.Dump_Options;
      Input        : Ser.Dump_Input;
      Doc          : Ser.Dump_Document;
      Dump_Outcome : CO.Outcome;
   begin
      --  The dump request of this root (P7e-3, llr_21.29): its settings and
      --  its captured feed.  Every owner below comes from this root's
      --  registry, so it is in the walked tree by construction.
      Ser.Set_App_Version (Options, Aclida.UTF_8_Storage.Value (Current_Root.Version));
      Ser.Set_Env_Prefix (Options, Aclida.CLI.String_Type_Text.To_UTF_8_Text (Current_Root.Env_Prefix));
      Options.Default_Occurrences := Current_Root.Default_Occurrences;

      --  Captured-handle supplemental feed in registration order (D1).
      for I in 1 .. Current_Root.Custom_Args.Count loop
         Options.Captured_Args.Append
           (Ser.Dump_Arg_Entry'
              (Command_Id => Current_Root.Custom_Args.Args (I).Command_Id,
               Handle     => Current_Root.Custom_Args.Args (I).Arg,
               Env_Bound  => True,
               Builtin    => False));
      end loop;

      --  The built-in version flag (conflict-resolved spelling) is listed by
      --  the root help but has no registry Option_Def (only --help has one):
      --  it is fed as a root handle so the dump carries it after --help, with
      --  its no-negation and non-inheritable facts (REQ-IRJSON-015/-017).
      --  It is outside Custom_Args, so the runtime never reads it from the
      --  environment: no env name (REQ-IRJSON-006).
      --  Length bound: the loop above appended Custom_Args.Count entries to
      --  this fresh Options, and Count = User_Count + Built_In_Slots with
      --  User_Count < MAX_DECLARATIONS (the public Pre of Add_*) and
      --  Built_In_Slots <= BUILTIN_DECLARATIONS (the installers' Pre,
      --  llr_8_parse.43).  So the feed holds at most Max_Custom_Args (70)
      --  entries and this append reaches at most 71 = Ser.Max_Registry_Args:
      --  the version flag always fits (P7e-15a).
      if Current_Root.Version_Flag /= null then
         Options.Captured_Args.Append
           (Ser.Dump_Arg_Entry'
              (Command_Id => Cmd.Command_Id_Extended (Current_Root.Root_Id),
               Handle     => Args.Argument_Access (Current_Root.Version_Flag),
               Env_Bound  => False,
               Builtin    => True));
      end if;

      --  Built-in markers (ADR-0033 §3, §10.12): the built-in help flag's
      --  long name (its registry-only definition is emitted once, on the
      --  root) and the framework-generated commands, the shortcut
      --  sub-commands included.
      if Current_Root.Help_Flag /= null then
         Ser.Set_Help_Long_Name (Options, Args.Get_Long_Name (Args.Argument_Access (Current_Root.Help_Flag)));
      end if;
      --  The version flag object keeps its stable default spelling; the IR
      --  carries the root-level resolved spelling (follow-up D review).
      Options.Version_Short_Name := Builtin_Version_Short_Name (Current_Root);

      --  Documentation facts of "info" (ADR-0035) and application-wide
      --  settings (ADR-0033 §7).
      Options.Info_Docs := Current_Root.Info_Docs;
      Ser.Set_Epilogue (Options, Aclida.UTF_8_Storage.Value (Current_Root.Epilogue));
      Options.Unknown_Mode := Current_Root.Unknown_Mode;
      Options.Collected_Warning := Current_Root.Collected_Warning;
      Options.Conflict := Current_Root.Conflict;
      Options.Shortcuts_Enabled := Current_Root.Shortcuts_Enabled;

      --  Registered hooks of this root's engine, registration order (ADR-0033 §7).
      for I in 1 .. Hks.Hook_Total_Count (Current_Root.Engine.Hooks) loop
         declare
            H : constant Hks.Hook_Summary := Hks.Hook_Summary_At (Current_Root.Engine.Hooks, I);
         begin
            Options.Hooks.Append
              (Ser.Hook_Feed_Entry'(Point => H.Hook_Point, Priority => H.Priority, Command_Id => H.Command_Id));
         end;
      end loop;

      Input :=
        Ser.Make_Dump_Input (Registry => Current_Root.Registry, Root_Id => Current_Root.Root_Id, Options => Options);

      --  Self-exclusion (REQ-IRJSON-008): the emitted document never
      --  contains __dump-registry itself.
      if Current_Root.Builtins.Dump_Id /= Cmd.No_Command then
         Ser.Add_Excluded_Command (Input, Current_Root.Builtins.Dump_Id, Ser.Dump_Command_Name);
      end if;
      declare
         procedure Mark (Id : Cmd.Command_Id_Extended; Role : Ser.Builtin_Role := Ser.No_Role) is
         begin
            if Id /= Cmd.No_Command then
               Ser.Add_Builtin_Command (Input, Cmd.Command_Id (Id), Role);
            end if;
         end Mark;
      begin
         --  With their entry-point role (ADR-0035)
         Mark (Current_Root.Builtins.Help_Id, Ser.Role_Help);
         Mark (Current_Root.Builtins.Version_Id, Ser.Role_Version);
         Mark (Current_Root.Builtins.Completion_Id, Ser.Role_Completion);
         Mark (Current_Root.Builtins.Complete_Id, Ser.Role_Complete);
         Mark (Current_Root.Builtins.Shortcut_Id, Ser.Role_Shortcut);
         if Current_Root.Builtins.Shortcut_Id /= Cmd.No_Command then
            declare
               Shortcut_Cmd : constant Cmd.Command :=
                 Cmd.Get_Command (Current_Root.Registry, Cmd.Command_Id (Current_Root.Builtins.Shortcut_Id));
            begin
               for S in 1 .. Cmd.Subcommand_Count (Shortcut_Cmd) loop
                  Mark (Cmd.Command_Id_Extended (Cmd.Get_Subcommand_Id (Shortcut_Cmd, S)));
               end loop;
            end;
         end if;
      end;

      --  Documentation facts (ADR-0035), registration order
      for F of Current_Root.Doc_Facts loop
         Ser.Add_Doc_Fact (Input, F);
      end loop;

      for I in 1 .. Natural (Value_Provider_Vectors.Length (Current_Root.Value_Providers)) loop
         declare
            P : constant Aclida.CLI.Value_Providers.Nullable_Value_Provider_Access :=
              VPH.Target (Value_Provider_Vectors.Element (Current_Root.Value_Providers, I).Ptr);
         begin
            Ser.Add_Dump_Value_Provider (Input, P);
         end;
      end loop;
      for I in 1 .. Natural (Shortcut_Provider_Vectors.Length (Current_Root.Shortcut_Providers)) loop
         declare
            P : constant Aclida.CLI.Shortcuts.Nullable_Shortcut_Provider_Access :=
              SPH.Target (Shortcut_Provider_Vectors.Element (Current_Root.Shortcut_Providers, I).Ptr);
         begin
            Ser.Add_Dump_Shortcut_Provider (Input, P);
         end;
      end loop;

      --  Root metadata (Set_Metadata), key order (ADR-0033 §3)
      for I in 1 .. Natural (Metadata_Vectors.Length (Current_Root.Metadata_Map)) loop
         declare
            Item : constant Metadata_Entry :=
              Metadata_Vectors.Element (Current_Root.Metadata_Map, Metadata_Vectors.Extended_Index (I));
         begin
            Ser.Add_Dump_Metadata
              (Input, Aclida.UTF_8_Storage.Value (Item.Key), Aclida.UTF_8_Storage.Value (Item.Value));
         end;
      end loop;

      --  Constraints with their declaring command and scope flag,
      --  registration order (ADR-0033 §9, ADR-0034)
      for I in 1 .. Constraint_Count (Current_Root) loop
         Ser.Add_Dump_Constraint
           (Input,
            Get_Constraint (Current_Root, I),
            Cmd.Command_Id_Extended (Get_Constraint_Owner (Current_Root, I)),
            Is_Constraint_Inheritable (Current_Root, I));
      end loop;

      --  Root-only authors facet feed (REQ-IRJSON-011): the handler's
      --  one-liner from the executing root's own author list.
      Ser.Set_Authors (Input, Get_Authors (Current_Root));

      --  Standalone environment entities (2026-09-24, REQ-IRJSON-013):
      --  every declared entity with its declaring command and scope flag
      --  (FUNC-ENV-014), registration order, the captured handle carrying
      --  the value facets (ADR-0033 §6: defaults, type, sensitive, ...;
      --  read by the emitter through the public Arguments API).  The feed
      --  is unbounded: no entity is dropped.
      for I in 1 .. Get_Env_Entity_Count (Current_Root) loop
         declare
            E      : constant Args.Argument_Access := Get_Env_Entity (Current_Root, I);
            Entity : Ser.Environment_Entry :=
              (Command_Id  => Cmd.Command_Id_Extended (Get_Env_Entity_Owner (Current_Root, I)),
               Inheritable => Is_Env_Entity_Inheritable (Current_Root, I),
               Handle      => Args.Nullable_Argument_Access (E),
               Texts       => <>);
         begin
            Ser.Set_Name (Entity, Args.Get_Long_Name (E));
            Ser.Set_Description (Entity, Args.Get_Description (E));
            Ser.Add_Environment_Entity (Input, Entity);
         end;
      end loop;

      --  Usage examples of every command (REQ-IRJSON-016)
      for I in 1 .. Natural (Command_Example_Vectors.Length (Current_Root.Examples)) loop
         declare
            E : constant Command_Example := Command_Example_Vectors.Element (Current_Root.Examples, I);
         begin
            Ser.Add_Dump_Example
              (Input, E.Command_Id, Aclida.CLI.Help.Command_Of (E.Example), Aclida.CLI.Help.Description_Of (E.Example));
         end;
      end loop;

      Ser.Serialize_To_JSON (Input, Doc, Dump_Outcome);
      if not CO.Is_Ok (Dump_Outcome) then
         --  A provider raised while the registry was serialized (llr_20_shell.60):
         --  the run's error. The early-exit path reports it as callback-error with
         --  exit 3; a handler-run dump keeps the handler error with exit 3.
         Ctx.Record_Failure
           (Context,
            Aclida.CLI.String_Type_Text.Message_Text_Of
              (Dump_Provider_Raised_Message
                 (To_String_Type (CO.Exception_Name_Of (Dump_Outcome)),
                  To_String_Type (CO.Exception_Message_Of (Dump_Outcome)))),
            Integer (Exit_Internal));
         return;
      end if;
      Term.Emit (Active_Stdout.all, Term.Plain (Ser.Value (Doc)));
      Ctx.Set_Exit_Code (Context, 0);
   end Handle_Dump_Registry;

   ---------------------------------------------------------------------------
   --  Environment Variable Prefix — Stub bodies (FUNC-SHELL-002-B)
   ---------------------------------------------------------------------------

   procedure Set_Env_Prefix (Root : Root_Command_Access; Prefix : String_Type) is
   begin
      Root.Env_Prefix := Prefix;
   end Set_Env_Prefix;

   function Get_Env_Prefix (Root : Root_Command_Access) return String_Type is
   begin
      return Root.Env_Prefix;
   end Get_Env_Prefix;

   procedure Set_Env_Section_In_Help (Root : Root_Command_Access; Enabled : Boolean := True) is
   begin
      Root.Env_Section_In_Help := Enabled;
   end Set_Env_Section_In_Help;

   function Get_Env_Section_In_Help (Root : Root_Command_Access) return Boolean is
   begin
      return Root.Env_Section_In_Help;
   end Get_Env_Section_In_Help;

   procedure Set_Show_Option_Env_In_Env_Section (Root : Root_Command_Access; Enabled : Boolean := True) is
   begin
      Root.Show_Option_Env_In_Env_Section := Enabled;
   end Set_Show_Option_Env_In_Env_Section;

   function Get_Show_Option_Env_In_Env_Section (Root : Root_Command_Access) return Boolean is
   begin
      return Root.Show_Option_Env_In_Env_Section;
   end Get_Show_Option_Env_In_Env_Section;

   --  @relation(FUNC-HELP-009) @relation(FUNC-ENV-010)
   procedure Set_Option_Env_Category_Display_Priority (Root : Root_Command_Access; Priority : Integer) is
   begin
      Root.Option_Env_Category_Priority := Priority;
   end Set_Option_Env_Category_Display_Priority;

   function Get_Option_Env_Category_Display_Priority (Root : Root_Command_Access) return Integer is
   begin
      return Root.Option_Env_Category_Priority;
   end Get_Option_Env_Category_Display_Priority;

   --  @relation(FUNC-HELP-009) @relation(FUNC-ENV-010)
   procedure Set_Option_Env_Category_Pinned_First (Root : Root_Command_Access; Pinned : Boolean := True) is
   begin
      Root.Option_Env_Category_Pinned := Pinned;
   end Set_Option_Env_Category_Pinned_First;

   function Is_Option_Env_Category_Pinned_First (Root : Root_Command_Access) return Boolean is
   begin
      return Root.Option_Env_Category_Pinned;
   end Is_Option_Env_Category_Pinned_First;

   --  @relation(FUNC-HELP-009) @relation(FUNC-ENV-010)
   procedure Set_Option_Env_Category_Hidden (Root : Root_Command_Access; Hidden : Boolean := True) is
   begin
      Root.Option_Env_Category_Hidden := Hidden;
   end Set_Option_Env_Category_Hidden;

   function Is_Option_Env_Category_Hidden (Root : Root_Command_Access) return Boolean is
   begin
      return Root.Option_Env_Category_Hidden;
   end Is_Option_Env_Category_Hidden;

   --  Shortcut Provider Registration  @relation(FUNC-SHELL-011)

   procedure Enable_Shortcuts (Self : in out Root_Command) is
   begin
      Self.Shortcuts_Enabled := True;
   end Enable_Shortcuts;

   procedure Enable_Shortcuts (Root : Root_Command_Access) is
   begin
      Enable_Shortcuts (Root.all);
   end Enable_Shortcuts;

   function Are_Shortcuts_Enabled (Root : Root_Command_Access) return Boolean is
   begin
      return Root.Shortcuts_Enabled;
   end Are_Shortcuts_Enabled;

   procedure Register_Shortcut_Provider
     (Self     : in out Root_Command;
      Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access;
      Result   : out Aclida.CLI.Shortcuts.Result_Type;
      Outcome  : out CO.Outcome)
   is
      package Shr renames Aclida.CLI.Shortcuts;

      Incoming : Shr.Entries := Shr.Empty_Entries;

      --  A provider raised while its tokens or its name were read (ADR-0042
      --  layer 7, llr_20_shell.59): the registration is refused, nothing is
      --  registered, and the raise is the outcome.
      Call_Raised  : Boolean := False;
      Call_Name    : SPC.Callback_Text;
      Call_Message : SPC.Callback_Text;

      procedure Refuse (Exception_Name : SPC.Callback_Text; Exception_Message : SPC.Callback_Text) is
         Name    : constant String_Type := To_String_Type (SPC.Value (Exception_Name));
         Message : constant String_Type := To_String_Type (SPC.Value (Exception_Message));
      begin
         Result :=
           Shr.Make_Failure (Aclida.CLI.String_Type_Text.Make_Error (Shortcut_Provider_Raised_Message (Name, Message)));
         Outcome := CO.Raised_Outcome (SPC.Value (Exception_Name), SPC.Value (Exception_Message));
      end Refuse;

      Root_Cmd_Val : constant Cmd.Command := Cmd.Get_Command (Self.Registry, Self.Root_Id);
      Sub_Count    : constant Natural := Cmd.Subcommand_Count (Root_Cmd_Val);

      Prov_Count : constant Natural := Natural (Shortcut_Provider_Vectors.Length (Self.Shortcut_Providers));
   begin
      Outcome := CO.Success;

      SPC.Try_List (SPH.To_Handle (Provider), Incoming, Call_Raised, Call_Name, Call_Message);
      if Call_Raised then
         Refuse (Call_Name, Call_Message);
         return;
      end if;

      --  Collision walk against subcommand names / aliases / already-registered
      --  provider tokens.  On first collision the whole registration is
      --  rejected; the provider vector is left unchanged.
      --  @relation(FUNC-SHELL-011-C)
      for I in 1 .. Shr.Length (Incoming) loop
         declare
            Tok : constant String_Type := To_String_Type (Shr.Token (Incoming, I));
         begin
            --  (a) direct subcommand names + (b) subcommand aliases
            for S in 1 .. Sub_Count loop
               declare
                  Sub_Id      : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (Root_Cmd_Val, S);
                  Sub_Cmd_Val : constant Cmd.Command := Cmd.Get_Command (Self.Registry, Sub_Id);
                  Sub_Name    : constant String_Type := To_String_Type (Cmd.Get_Name (Sub_Cmd_Val));
                  Alias_Cnt   : constant Natural := Cmd.Alias_Count (Sub_Cmd_Val);
               begin
                  if Sub_Name = Tok then
                     Result :=
                       Shr.Make_Failure
                         (Aclida.CLI.String_Type_Text.Make_Error
                            (To_String_Type ("Register_Shortcut_Provider: shortcut token '")
                             & Tok
                             & To_String_Type ("' collides with subcommand '")
                             & Sub_Name
                             & To_String_Type ("' on root")));
                     return;
                  end if;
                  for A in 1 .. Alias_Cnt loop
                     declare
                        Alias : constant String_Type := To_String_Type (Cmd.Get_Alias (Sub_Cmd_Val, A));
                     begin
                        if Alias = Tok then
                           Result :=
                             Shr.Make_Failure
                               (Aclida.CLI.String_Type_Text.Make_Error
                                  (To_String_Type ("Register_Shortcut_Provider: shortcut token '")
                                   & Tok
                                   & To_String_Type ("' collides with alias '")
                                   & Alias
                                   & To_String_Type ("' of subcommand '")
                                   & Sub_Name
                                   & To_String_Type ("'")));
                           return;
                        end if;
                     end;
                  end loop;
               end;
            end loop;

            --  (c) tokens already registered by earlier providers
            for P in 1 .. Prov_Count loop
               declare
                  Existing_Handle    : constant Shortcut_Provider_Handle :=
                    Shortcut_Provider_Vectors.Element (Self.Shortcut_Providers, P);
                  Existing_Name      : String_Type := Empty_String;
                  Existing_Name_Text : SPC.Callback_Text;
                  Existing_Entries   : Shr.Entries := Shr.Empty_Entries;
               begin
                  SPC.Try_Name (Existing_Handle.Ptr, Existing_Name_Text, Call_Raised, Call_Name, Call_Message);
                  Existing_Name := To_String_Type (SPC.Value (Existing_Name_Text));
                  if Call_Raised then
                     Refuse (Call_Name, Call_Message);
                     return;
                  end if;
                  SPC.Try_List (Existing_Handle.Ptr, Existing_Entries, Call_Raised, Call_Name, Call_Message);
                  if Call_Raised then
                     Refuse (Call_Name, Call_Message);
                     return;
                  end if;
                  for J in 1 .. Shr.Length (Existing_Entries) loop
                     if To_String_Type (Shr.Token (Existing_Entries, J)) = Tok then
                        Result :=
                          Shr.Make_Failure
                            (Aclida.CLI.String_Type_Text.Make_Error
                               (To_String_Type ("Register_Shortcut_Provider: shortcut token '")
                                & Tok
                                & To_String_Type ("' already registered by provider '")
                                & Existing_Name
                                & To_String_Type ("'")));
                        return;
                     end if;
                  end loop;
               end;
            end loop;
         end;
      end loop;

      Shortcut_Provider_Vectors.Append (Self.Shortcut_Providers, (Ptr => SPH.To_Handle (Provider)));
      Result := Shr.Make_Success;
   end Register_Shortcut_Provider;

   procedure Register_Shortcut_Provider
     (Root     : Root_Command_Access;
      Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access;
      Result   : out Aclida.CLI.Shortcuts.Result_Type;
      Outcome  : out CO.Outcome) is
   begin
      Register_Shortcut_Provider (Root.all, Provider, Result, Outcome);
   end Register_Shortcut_Provider;

   --  Installs the built-in 'shortcut' tree, once per root (llr_20_shell.22).
   --  Two built-in slots, claimed once (llr_8_parse.43, KI-048 P7e-15a).
   procedure Install_Shortcut_Subcommands (Self : in out Root_Command)
   with
     Pre  =>
       Self.Builtins.Shortcut_Id = Cmd.No_Command
       and then Self.Custom_Args.Count - Self.Custom_Args.User_Count + 2 <= BUILTIN_DECLARATIONS,
     Post =>
       Self.Builtins.Shortcut_Id /= Cmd.No_Command
       and then Self.Custom_Args.Count = Self.Custom_Args.Count'Old + 2
       and then Self.Custom_Args.User_Count = Self.Custom_Args.User_Count'Old
   is
      Shortcut_Cmd : Cmd.Command := Cmd.Make_Command ("shortcut", "Manage argv token expansion shortcuts");
      Shortcut_Id  : Cmd.Command_Id;

      Add_Cmd : Cmd.Command := Cmd.Make_Direct_Command ("add", "Register or replace a shortcut mapping");
      Add_Id  : Cmd.Command_Id;

      Remove_Cmd : Cmd.Command := Cmd.Make_Direct_Command ("remove", "Delete a shortcut mapping");
      Remove_Id  : Cmd.Command_Id;

      List_Cmd : Cmd.Command := Cmd.Make_Direct_Command ("list", "List all registered shortcut mappings");
      List_Id  : Cmd.Command_Id;
   begin
      --  Parent 'shortcut' subcommand.
      Cmd.Add_Subcommand
        (Registry => Self.Registry, Parent_Id => Self.Root_Id, Cmd => Shortcut_Cmd, Child_Id => Shortcut_Id);
      Self.Builtins.Shortcut_Id := Cmd.Command_Id_Extended (Shortcut_Id);

      --  shortcut add <token> <expansion...>
      Cmd.Add_Subcommand (Registry => Self.Registry, Parent_Id => Shortcut_Id, Cmd => Add_Cmd, Child_Id => Add_Id);
      Exec.Attach_Handler (Self.Engine, Add_Id, Handle_Shortcut_Add'Access);
      Self.Builtins.Shortcut_Add_Args_Arg :=
        String_Args.Create_Argument
          (Name => "arguments", Description => "Token followed by expansion tokens", Arity_In => Ari.Any_Count);
      Self.Custom_Args.Count := Self.Custom_Args.Count + 1;
      Self.Custom_Args.Args (Self.Custom_Args.Count) :=
        (Arg => Self.Builtins.Shortcut_Add_Args_Arg, Command_Id => Cmd.Command_Id_Extended (Add_Id));

      --  shortcut remove <token>
      Cmd.Add_Subcommand
        (Registry => Self.Registry, Parent_Id => Shortcut_Id, Cmd => Remove_Cmd, Child_Id => Remove_Id);
      Exec.Attach_Handler (Self.Engine, Remove_Id, Handle_Shortcut_Remove'Access);
      Self.Builtins.Shortcut_Remove_Token_Arg :=
        String_Args.Create_Argument (Name => "token", Description => "Token to unregister", Arity_In => Ari.Any_Count);
      Self.Custom_Args.Count := Self.Custom_Args.Count + 1;
      Self.Custom_Args.Args (Self.Custom_Args.Count) :=
        (Arg => Self.Builtins.Shortcut_Remove_Token_Arg, Command_Id => Cmd.Command_Id_Extended (Remove_Id));

      --  shortcut list
      Cmd.Add_Subcommand (Registry => Self.Registry, Parent_Id => Shortcut_Id, Cmd => List_Cmd, Child_Id => List_Id);
      Exec.Attach_Handler (Self.Engine, List_Id, Handle_Shortcut_List'Access);
   end Install_Shortcut_Subcommands;

   procedure Register_Builtin_Shortcut_Command
     (Self : in out Root_Command; Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access) is
   begin
      --  The provider that "shortcut add" and "shortcut remove" target is
      --  replaced on every call (last-wins, llr_20_shell.22).
      --  @relation(FUNC-SHELL-011-F)
      Self.Builtins.Shortcut_Provider := Provider;

      --  The tree is installed once per root (as the completion installer of
      --  cobra): a later call keeps the 'shortcut' subcommand, its Command_Ids
      --  and its captured arguments.
      if Self.Builtins.Shortcut_Id = Cmd.No_Command then
         Install_Shortcut_Subcommands (Self);
      end if;
   end Register_Builtin_Shortcut_Command;

   procedure Register_Builtin_Shortcut_Command
     (Root : Root_Command_Access; Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access) is
   begin
      Register_Builtin_Shortcut_Command (Root.all, Provider);
   end Register_Builtin_Shortcut_Command;

end Aclida.CLI.Commands.Root_Command;
