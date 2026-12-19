-------------------------------------------------------------------------------
--  Aclida.CLI.Context - Execution Context for Command Handlers
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Context
--
--  Purpose: Execution context passed to command handlers during dispatch.
--
--  Responsibilities:
--    * Carry command identity (ID, name, hierarchical path) into handlers.
--    * Thread execution state (phase, error, exit code) through the handler
--      pipeline.
--    * Collect unknown parameters gathered in Collector-mode parsing.
--    * Expose per-level option resolution for FUNC-PARSE-005 consumers
--      (Get_Option with Strategy, Get_Local_Option, Get_Parent_Option,
--       Get_Root_Option, Get_Option_Chain).
--    * Provide metadata key-value storage for middleware and hooks.
--
--  Design Notes:
--    Argument and option *values* are NOT stored on the context.  They live
--    on the registered Argument_Access / Flag_Access objects
--    that handlers capture at registration time.  The handler body reads
--    runtime state directly through the captured handle:
--
--       --  Registration site
--       package String_Args is new Aclida.CLI.Types.Constrained.Strings;
--       Name_Arg     : constant Arguments.Argument_Access :=
--         String_Args.Create_Argument (To_String_Type ("name"), ...);
--       Verbose_Flag : constant Arguments.Flag_Access :=
--         Arguments.New_Flag (Long_Name => To_String_Type ("verbose"), ...);
--
--       --  Handler body -- no Ctx lookups needed
--       procedure My_Handler (Context : in out Execution_Context) is
--       begin
--          if String_Args.Has_Value (Name_Arg) then
--             Put_Line (To_Latin_1 (String_Args.Get_Value (Name_Arg)));
--          end if;
--          if Arguments.Get_Flag (Verbose_Flag) then
--             ...
--          end if;
--       end My_Handler;
--
--    The context retains an Options vector solely to support the level-aware
--    FUNC-PARSE-005 accessors (Get_Option with Strategy / Get_Local_Option /
--    Get_Parent_Option / Get_Root_Option / Get_Option_Chain).  These accessors
--    require per-level option history that the captured-handle pattern does not
--    yet expose.  A future LEVEL-AWARE-CAPTURED-OPTIONS feature will migrate
--    them and remove the Options vector.
--
--    Per FUNC-ECN-010, no new public accessor may identify a registered
--    argument, option, or flag by name (String_Type) or by integer index.
--    All future additions to the public interface MUST operate through
--    captured handles or through non-identity-resolution mechanisms such as
--    command metadata or help-text introspection.
--
--    See also:
--      docs/adr/0015-ban-name-and-index-lookups-in-handlers.md
--      docs/tech-specs/handler-captured-arg-access.md
--      docs/tech-specs/execution-context-narrow.md
--
--  External Effects: None (pure state carrier)
--  Thread Safety:    Not thread-safe; one context per handler invocation.
--  SPARK Status:     Compatible (SPARK_Mode On); unknown-parameter and
--                    metadata containers opt out locally via container choice.
--
--  Requirements Coverage:
--    @relation(FUNC-ECN-001)  -- Get_Argument(Index) deleted
--    @relation(FUNC-ECN-002)  -- Get_Argument(Name)  deleted
--    @relation(FUNC-ECN-003)  -- Get_Argument_Ref(Name) deleted
--    @relation(FUNC-ECN-004)  -- Get_Option(Name) unstrategised deleted
--    @relation(FUNC-ECN-005)  -- Get_Flag(Name) deleted
--    @relation(FUNC-ECN-006)  -- Arguments collection view and field deleted
--    @relation(FUNC-ECN-010)  -- No new by-name / by-index accessor permitted
--    @relation(FUNC-HCAA-001) -- Capturable registration handles
--    @relation(FUNC-HCAA-002) -- Typed value access via captured handles
--    @relation(FUNC-HCAA-003) -- Flag state via captured Flag_Access
--    @relation(FUNC-HCAA-004) -- Registration-to-execution handle identity
--    @relation(FUNC-HCAA-005) -- No new name/index lookups in handlers
--    @relation(FUNC-CMD-004)  -- Pre/post-run hooks (context for handlers)
--    @relation(FUNC-CMD-005)  -- Middleware (context threading)
--    @relation(FUNC-CMD-009)  -- Command callbacks (handler context)
--    @relation(FUNC-VAL-009)  -- Validation before handler invocation
--    @relation(FUNC-HOOK-001) -- Parse-time hooks (Phase_Pre_Parse)
--    @relation(FUNC-HOOK-002) -- Validation-time hooks (Phase_Validation_Success)
--    @relation(FUNC-HOOK-006) -- Global lifecycle hooks (Phase_Initialize, Phase_Finalize)

with Ada.Containers;
with Aclida.UTF_8;
with Aclida.UTF_8.Case_Mapping;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Arguments;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Prerequisites;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Value_Source;
with Aclida.CLI.Value_State;
with Aclida.CLI.Native_Vectors;
with String_Types; use String_Types;
with Aclida_Cli_Config;
private with Aclida.UTF_8_Storage;
private with Aclida.CLI.Bounded_Stored_Text;

package Aclida.CLI.Context
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;
   use type Aclida.CLI.Prerequisites.Evaluation_Mode;
   use type Aclida.CLI.Value_Source.Value_Source;

   package Cmd renames Aclida.CLI.Command;
   package Opt renames Aclida.CLI.Command.Options;
   package Args renames Aclida.CLI.Arguments;
   package Par renames Aclida.CLI.Parsing.Parser;
   package AST renames Aclida.CLI.Parsing.AST;
   package Vs renames Aclida.CLI.Value_State;
   use type Vs.Value_State;

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   --  Maximum metadata entries
   Max_Metadata : constant := Aclida_Cli_Config.Max_Metadata;

   --  Maximum number of parsed options: the capacity of the Options vector
   --  (Max_Extended_Options crate configuration), which Record_Occurrence
   --  checks before the vector append (Added).  The
   --  root command refuses a command line past it with a usage error
   --  (llr_8_parse.53).  To be lifted with T3-3 (KI-045).
   Max_Options : constant := Opt.Max_Extended_Options;

   ---------------------------------------------------------------------------
   --  Metadata Store Type
   ---------------------------------------------------------------------------

   --  Key-value metadata of a run: UTF-8 text in private storage (ADR-0045).
   --  Its entries are not visible: the text goes through Set_Metadata,
   --  Get_Metadata and Has_Metadata.
   type Metadata_Store is private;

   ---------------------------------------------------------------------------
   --  Execution State
   ---------------------------------------------------------------------------

   --  Execution phase tracking. The phases reflect the full command lifecycle
   --  including the expanded hook points (FUNC-HOOK-001 through FUNC-HOOK-007).
   --  Phase transitions follow the pipeline:
   --    Phase_Initialize -> Phase_Pre_Parse -> [parsing] -> Phase_Post_Parse ->
   --    [validation] -> Phase_Validation_Success / Phase_Validation_Failure ->
   --    Phase_Prerequisites -> Phase_Pre_Handler -> [middleware] ->
   --    Phase_Handler -> Phase_Post_Handler -> Phase_Finalize
   --  Error paths branch to Phase_Parse_Error or Phase_Command_Not_Found.
   --  A recorded failure takes precedence over the active lifecycle phase, also
   --  during callbacks: while a failure is recorded, the phase is Phase_Error
   --  whatever the lifecycle phase is (see Set_Phase and Get_Phase).
   type Execution_Phase is
     (Phase_Not_Started,        --  Context created, execution not begun
      Phase_Initialize,          --  Running On_Initialize hooks (FUNC-HOOK-006)
      Phase_Pre_Parse,           --  Running On_Pre_Parse hooks (FUNC-HOOK-001)
      Phase_Post_Parse,          --  Running On_Post_Parse hooks
      Phase_Validation_Success,  --  Running On_Validation_Success hooks (FUNC-HOOK-002)
      Phase_Validation_Failure, --  Running On_Validation_Failure hooks
      Phase_Command_Not_Found,   --  Running On_Command_Not_Found hooks
      Phase_Parse_Error,         --  Running On_Parse_Error hooks
      Phase_Prerequisites,       --  Evaluating command prerequisites
      Phase_Pre_Hooks,           --  Running pre-execution hooks (On_Pre_Handler)
      Phase_Middleware,          --  Running middleware chain (Phase_Error while a failure is recorded)
      Phase_Handler,             --  Running command handler (Phase_Error while a failure is recorded)
      Phase_Post_Hooks,          --  Running post-execution hooks (On_Post_Handler); Phase_Error on a failure
      Phase_Finalize,            --  Running On_Finalize hooks (FUNC-HOOK-006)
      Phase_Completed,           --  Execution completed successfully
      Phase_Error);              --  A failure is recorded; execution may continue (post hooks, finalizers)

   --  Count of error writes of a run: modular, so incrementing it needs no overflow proof.
   type Write_Count is mod 2**32;

   ---------------------------------------------------------------------------
   --  Failure Text Bound
   ---------------------------------------------------------------------------

   --  Maximum length, in octets of UTF-8, of one failure text: the first failure message, the
   --  message of the latest Set_Error, and the later texts joined to it. Every stored failure text
   --  is kept within it, so the concatenations that build the reported message have a provable
   --  length and the run never raises on a long text (AoRTE, human decision 2026-11-09).
   --  A longer text is truncated: its prefix is kept and TRUNCATION_MARKER ends it, inside the
   --  bound. Get_Error_Message joins two such texts: at most 2 * MAX + 2 octets.
   MAX_FAILURE_TEXT_LENGTH : constant := 65_536;

   --  Maximum length, in octets, of the dedupe key Reported_Texts: four full failure texts
   --  (each keyed text is wrapped in two NUL marks). A text that does not fit is reported
   --  without a new key: dedupe is then limited to the texts already keyed.
   MAX_REPORTED_TEXTS_LENGTH : constant := 262_144;

   --  Appended to a failure text cut at its bound. ASCII, so well formed; its length is inside the bound.
   TRUNCATION_MARKER : constant Aclida.UTF_8.UTF_8_String := " [truncated]";

   --  A failure text: well-formed UTF-8 of at most MAX_FAILURE_TEXT_LENGTH octets (ADR-0045).
   subtype Failure_Text is Aclida.UTF_8.UTF_8_String
   with Dynamic_Predicate => Failure_Text'Length <= MAX_FAILURE_TEXT_LENGTH;

   --  The dedupe key of the later texts: well-formed UTF-8 of at most MAX_REPORTED_TEXTS_LENGTH octets.
   subtype Reported_Key is Aclida.UTF_8.UTF_8_String
   with Dynamic_Predicate => Reported_Key'Length <= MAX_REPORTED_TEXTS_LENGTH;

   --  The failure text held in private storage (ADR-0045): at most MAX_FAILURE_TEXT_LENGTH octets.
   --  Its component is not visible: the text goes through Failure_Text_Of.
   type Stored_Failure_Text is private;

   --  The dedupe key held in private storage: at most MAX_REPORTED_TEXTS_LENGTH octets.
   type Stored_Reported_Key is private;

   --  The empty failure text and the empty dedupe key: the default slots.
   Empty_Failure_Text : constant Stored_Failure_Text;
   Empty_Reported_Key : constant Stored_Reported_Key;

   --  The failure text held in a slot, with lower bound 1.
   function Failure_Text_Of (Slot : Stored_Failure_Text) return Failure_Text
   with Global => null, Post => Failure_Text_Of'Result'First = 1;

   --  The dedupe key held in a slot, with lower bound 1.
   function Reported_Key_Of (Key : Stored_Reported_Key) return Reported_Key
   with Global => null, Post => Reported_Key_Of'Result'First = 1;

   --  The cut that A-U5b-2 prescribes for Text, as a ghost predicate of Text and of its result. Its Post is the
   --  full statement: Result is Text when Text fits; otherwise Result is Text (1 .. P) & TRUNCATION_MARKER, where
   --  P is the length of Result less the marker, P ends a character (the octet at P + 1 is not a continuation
   --  octet, or P = Text'Length), and every octet from P + 1 to the room left for the marker is a continuation
   --  octet, so no character boundary of Text lies in that room. A client calls this function to use the
   --  statement; the callers of Bounded_Failure_Text do not see the quantified part.
   function Is_Prescribed_Cut (Text : Aclida.UTF_8.UTF_8_String; Result : Aclida.UTF_8.UTF_8_String) return Boolean
   with
     Ghost,
     Global => null,
     Post   =>
       Is_Prescribed_Cut'Result
       = (Text'First = 1
          and then Result'First = 1
          and then (if Text'Length <= MAX_FAILURE_TEXT_LENGTH
                    then Result = Text
                    else
                      Result'Length >= TRUNCATION_MARKER'Length
                      and then Result'Length <= MAX_FAILURE_TEXT_LENGTH
                      and then Result'Length - TRUNCATION_MARKER'Length < Text'Length
                      and then Aclida.UTF_8.Octet_At (Text, Result'Length - TRUNCATION_MARKER'Length)
                               not in 16#80# .. 16#BF#
                      and then Result (Result'Length - TRUNCATION_MARKER'Length + 1 .. Result'Length)
                               = TRUNCATION_MARKER
                      and then Result (1 .. Result'Length - TRUNCATION_MARKER'Length)
                               = Text (1 .. Result'Length - TRUNCATION_MARKER'Length)
                      and then (for all Q in
                                  Result'Length
                                  - TRUNCATION_MARKER'Length
                                  + 1
                                  .. MAX_FAILURE_TEXT_LENGTH - TRUNCATION_MARKER'Length =>
                                  Q < Text'Length and then Aclida.UTF_8.Octet_At (Text, Q) in 16#80# .. 16#BF#)));

   --  Total truncation (never raises): the text itself when it fits; otherwise its longest prefix
   --  that ends a character and leaves room for TRUNCATION_MARKER, followed by TRUNCATION_MARKER
   --  (A-U5b-2, the cut of Aclida.CLI.Failure_Cut, see Is_Prescribed_Cut).
   function Bounded_Failure_Text (Text : Aclida.UTF_8.UTF_8_String) return Failure_Text
   with
     Global => null,
     Pre    => Text'First = 1,
     Post   =>
       Bounded_Failure_Text'Result'First = 1
       and then Bounded_Failure_Text'Result'Length <= MAX_FAILURE_TEXT_LENGTH
       and then Is_Prescribed_Cut (Text, Bounded_Failure_Text'Result);

   --  Execution state record
   type Execution_State is record
      Phase           : Execution_Phase;
      Error_Msg       : Stored_Failure_Text;  --  Error message if Phase = Phase_Error
      Exit_Code       : Integer;      --  Requested exit code (0 = success)
      Should_Exit     : Boolean;      --  True if execution should terminate
      --  The message of the latest Set_Error. Error_Msg keeps the first failure
      --  of the run (llr_1_cmd.22); this one is the text a later rejection reports.
      Last_Error_Msg  : Stored_Failure_Text;
      --  The later failure texts of the run, separated by "; ": a later plain error
      --  or rejection is reported after the first one (first failure wins). The
      --  stored text is the untruncated joined text while it fits MAX_FAILURE_TEXT_LENGTH;
      --  otherwise it is its prefix ending with TRUNCATION_MARKER (see Later_Truncated).
      Later_Error_Msg : Stored_Failure_Text;
      --  True once Later_Error_Msg has been cut and ends with TRUNCATION_MARKER: the
      --  message is then full, and a later text is ignored. Explicit, not inferred from
      --  the text: a message of MAX_FAILURE_TEXT_LENGTH characters that is not cut is not full.
      Later_Truncated : Boolean := False;
      --  True while a hook runs. A hook (and a middleware after its Next, see
      --  the chain) cannot change the exit code once a failure is recorded.
      In_Hook         : Boolean := False;
      --  The later failure texts reported so far, each as an entry between two NUL
      --  characters, so a text is matched whole. A text already in it is not appended
      --  again, wherever it stands (human decision 2026-11-08, plan step 8). A key
      --  that would overflow MAX_REPORTED_TEXTS_LENGTH is not added: the text is then
      --  reported without a key, and may be reported again later.
      Reported_Texts  : Stored_Reported_Key;
      --  Number of Set_Error and Record_Failure calls of the run. A hook compares it
      --  before and after its invocation: a change means the hook supplied its own text.
      Error_Writes    : Write_Count := 0;
      --  True in a middleware frame after its Next returned: the failure recorded below
      --  it is frozen against Clear_Error from that frame (review of c51982c, point 1).
      Frozen_Below    : Boolean := False;
   end record;

   --  The failure message of the prerequisite state: UTF-8 text in private storage (ADR-0045).
   --  Its component is not visible: the text goes through the accessors below.
   type Prerequisite_Failure_Text is private;

   --  Typed prerequisite-control state threaded through execution.
   --  @relation(FUNC-CMD-018) @relation(FUNC-CMD-020)
   type Prerequisite_State is record
      Mode            : Aclida.CLI.Prerequisites.Evaluation_Mode := Aclida.CLI.Prerequisites.Evaluate_Normally;
      Last_Index      : Natural := 0;
      Failed          : Boolean := False;
      Failure_Message : Prerequisite_Failure_Text;
   end record;

   --  Get the failure message of the prerequisite state (UTF-8).
   function Get_Prerequisite_Failure_Message (State : Prerequisite_State) return Aclida.UTF_8.UTF_8_String;

   --  Set the failure message of the prerequisite state. The text is stored as given:
   --  no bound and no truncation.
   procedure Set_Prerequisite_Failure_Message (State : in out Prerequisite_State; Message : Aclida.UTF_8.UTF_8_String);

   ---------------------------------------------------------------------------
   --  Execution Context Type
   ---------------------------------------------------------------------------

   --  The resolved command name: UTF-8 text in private storage (ADR-0045). Its
   --  components are not visible: the text goes through the accessors.
   type Command_Name_Text is private;

   --  Full execution context passed to handlers.
   --
   --  After EXECUTION-CONTEXT-NARROW the record holds only:
   --    - command identity and hierarchical path
   --    - the Options vector (for level-aware FUNC-PARSE-005 APIs)
   --    - unknown-parameter content stream (Collector mode)
   --    - execution state (phase, error, exit code)
   --    - metadata key-value store
   --    - conflict resolution strategy
   --
   --  Argument and flag values are NOT stored here; they live on the
   --  registered Argument_Access / Flag_Access objects.
   --  @relation(FUNC-ECN-006)
   type Execution_Context is record
      --  Command reference
      Command_Id         : Cmd.Command_Id_Extended;                 --  Resolved command ID
      Command_Name       : Command_Name_Text;                       --  Resolved command name (UTF-8, private)
      Command_Path       : Cmd.Command_Path (Cmd.Max_Path_Depth);  --  Full command path
      Command_Definition : Cmd.Command;                            --  Resolved command definition

      --  Option values retained for level-aware FUNC-PARSE-005 accessors.  Every
      --  element is a recorded occurrence (ADR-0043 D2): the element type carries the
      --  entry facts, so no vector-wide contract is needed.
      --  @relation(FUNC-PARSE-005)
      Options : Opt.Recorded_Option_Vector (Opt.Max_Extended_Options);

      --  Unknown parameters collected in Collector mode @relation(FUNC-PARSE-007)
      Unknown_Params : AST.Unknown_Parameter_Vector (AST.MAX_UNKNOWN_PARAMETERS);

      --  Execution state
      State : Execution_State;

      --  Metadata (private storage, see Metadata_Store)
      Metadata : Metadata_Store;

      --  Prerequisite evaluation state
      Prerequisites : Prerequisite_State;

      --  Conflict resolution strategy (copied from Root_Command at Run time)
      --  @relation(FUNC-PARSE-005)
      Conflict_Strategy : Opt.Conflict_Strategy := Opt.Local_Priority;
   end record;

   ---------------------------------------------------------------------------
   --  Context Creation
   ---------------------------------------------------------------------------

   --  Create an empty execution context.
   --  @relation(FUNC-CMD-009)
   function Create_Context return Execution_Context
   with
     Post =>
       Get_Command_Id (Create_Context'Result) = Cmd.No_Command
       and then Get_Phase (Create_Context'Result) = Phase_Not_Started
       and then Metadata_Count (Create_Context'Result) = 0;

   --  Create context with command reference.
   --  @relation(FUNC-CMD-009)
   function Create_Context (Command_Id : Cmd.Command_Id; Path : Cmd.Command_Path) return Execution_Context
   with
     --  The path keeps the capacity of Execution_Context.Command_Path
     --  (Cmd.Max_Path_Depth), so the component assignment cannot fail.
     Pre  => Cmd.Path_Length (Path) > 0 and then Path.Capacity = Cmd.Max_Path_Depth,
     Post =>
       Get_Command_Id (Create_Context'Result) = Cmd.Command_Id_Extended (Command_Id)
       and then Get_Phase (Create_Context'Result) = Phase_Not_Started
       and then Metadata_Count (Create_Context'Result) = 0;

   ---------------------------------------------------------------------------
   --  Context State Accessors
   ---------------------------------------------------------------------------

   --  Get the resolved command ID.
   function Get_Command_Id (Ctx : Execution_Context) return Cmd.Command_Id_Extended
   is (Ctx.Command_Id);

   --  Get the resolved command name (UTF-8).
   function Get_Command_Name (Ctx : Execution_Context) return Aclida.UTF_8.UTF_8_String;

   --  Check if context has a command.
   function Has_Command (Ctx : Execution_Context) return Boolean
   is (Ctx.Command_Id /= Cmd.No_Command);

   --  Get the full command path (e.g., [root, remote, add]).
   function Get_Command_Path (Ctx : Execution_Context) return Cmd.Command_Path
   is (Ctx.Command_Path);

   --  Get command path depth (1 = root only, 2 = root + subcommand, etc.).
   function Get_Path_Depth (Ctx : Execution_Context) return Natural
   is (Cmd.Path_Length (Ctx.Command_Path));

   --  Get command ID at specific path index (1-based).
   --  Index 1 = root, Index 2 = first subcommand, etc.
   function Get_Path_Command_Id (Ctx : Execution_Context; Index : Positive) return Cmd.Command_Id
   with Pre => Index <= Get_Path_Depth (Ctx);

   --  Get current execution phase. A recorded failure takes precedence: while one is recorded the phase is
   --  Phase_Error, also during a callback (see Execution_Phase).
   function Get_Phase (Ctx : Execution_Context) return Execution_Phase
   is (Ctx.State.Phase);

   --  Check if execution should exit.
   function Should_Exit (Ctx : Execution_Context) return Boolean
   is (Ctx.State.Should_Exit);

   --  Get exit code.
   function Get_Exit_Code (Ctx : Execution_Context) return Integer
   is (Ctx.State.Exit_Code);

   --  Get error message (UTF-8, lower bound 1).
   --  The failure's message: the first failure, then the later texts after "; ".
   --  At most 2 * MAX_FAILURE_TEXT_LENGTH + 2 octets: two bounded texts and "; ".
   function Get_Error_Message (Ctx : Execution_Context) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Post   =>
       Get_Error_Message'Result'First = 1 and then Get_Error_Message'Result'Length <= 2 * MAX_FAILURE_TEXT_LENGTH + 2;

   --  Check if execution had error.
   function Has_Error (Ctx : Execution_Context) return Boolean
   is (Ctx.State.Phase = Phase_Error);

   --  A failure is recorded: the error phase, or the message of the first
   --  failure that a later phase kept (first failure wins, llr_1_cmd.22).
   function Has_Failure (Ctx : Execution_Context) return Boolean
   is (Ctx.State.Phase = Phase_Error or else Failure_Text_Of (Ctx.State.Error_Msg)'Length > 0);

   --  The message of the latest Set_Error, which Get_Error_Message does not
   --  replace once a failure is recorded: the text a later rejection reports (UTF-8).
   function Get_Last_Error_Message (Ctx : Execution_Context) return Aclida.UTF_8.UTF_8_String
   is (Failure_Text_Of (Ctx.State.Last_Error_Msg));

   --  Number of error writes of the run (Set_Error and Record_Failure), monotonic.
   function Error_Write_Count (Ctx : Execution_Context) return Write_Count
   is (Ctx.State.Error_Writes);

   --  The freeze of a recorded failure (human decisions 2026-11-07, reviews of d175042 and c51982c): while a hook
   --  runs, or in a middleware frame after its Next, the recorded failure's exit code and failure state are not
   --  changed by Set_Exit_Code, Request_Exit or Clear_Error.
   function Failure_Frozen (Ctx : Execution_Context) return Boolean
   is (Has_Failure (Ctx) and then (Ctx.State.In_Hook or else Ctx.State.Frozen_Below));

   ---------------------------------------------------------------------------
   --  Option Result Type (used by level-aware FUNC-PARSE-005 APIs)
   ---------------------------------------------------------------------------

   --  Option lookup result returned by the level-aware accessors below.  Private: the
   --  invariant (ADR-0043 D13) relates the state, the source and the bound value, and the
   --  accessors below are the only way to read it.
   --  @relation(FUNC-PARSE-005)
   type Option_Result is private;

   No_Option : constant Option_Result;

   --  Occurrence state of the option on the command line (ADR-0043 D1).
   --  @relation(FUNC-PARSE-005)
   function State (Result : Option_Result) return Vs.Value_State;

   --  Check if the command line supplied the option (the state is not Absent).
   --  @relation(FUNC-PARSE-005)
   function On_Command_Line (Result : Option_Result) return Boolean
   is (State (Result) /= Vs.Absent);

   --  Check if a value is bound.  A flag always has one; a bare occurrence with no
   --  implicit value has none.
   --  @relation(FUNC-PARSE-005)
   function Has_Bound_Value (Result : Option_Result) return Boolean;

   --  Source of the bound value.  The context records command-line occurrences only,
   --  so the source is CLI (ADR-0043 D13).
   --  @relation(FUNC-PARSE-005)
   function Source (Result : Option_Result) return Aclida.CLI.Value_Source.Value_Source;

   --  Get option value.
   --  @relation(FUNC-PARSE-005)
   function Get_Value (Result : Option_Result) return Aclida.UTF_8.UTF_8_String
   with Pre => Has_Bound_Value (Result);

   --  Get the raw value of the bound value: the octets it was received as (ADR-0045 section 4). A flag
   --  has the octets of "true" or "false"; a value with no received octets has the UTF-8 of its text.
   --  @relation(FUNC-PARSE-005)
   function Get_Raw_Value (Result : Option_Result) return String
   with Pre => Has_Bound_Value (Result), Post => Get_Raw_Value'Result'First = 1;

   --  Get number of options in the context's Options vector.
   --  Used internally and by the level-aware accessors.
   --  @relation(FUNC-PARSE-005)
   function Option_Count (Ctx : Execution_Context) return Natural
   is (Natural (Opt.Recorded_Option_Vectors.Length (Ctx.Options)));

   ---------------------------------------------------------------------------
   --  Level-Aware Option Access (FUNC-PARSE-005)
   ---------------------------------------------------------------------------
   --
   --  These accessors search the Options vector using per-level hierarchy
   --  information.  They are retained because the captured-handle pattern
   --  does not yet expose per-level option history; that migration is deferred
   --  to a future LEVEL-AWARE-CAPTURED-OPTIONS feature (see design note in the
   --  package header and tech-spec §2.2 Q2).
   --
   --  IMPORTANT: FUNC-ECN-010 applies — do NOT add new overloads that identify
   --  an option by plain Name : String_Type without a Strategy discriminant.

   --  Get option using the configured conflict resolution strategy.
   --  Searches the command hierarchy according to the active strategy.
   --
   --  @param Ctx      The execution context
   --  @param Name     Option name (short or long)
   --  @param Strategy The conflict resolution strategy to apply
   --  @return Option_Result with the resolved value
   --  @relation(FUNC-PARSE-005)
   function Get_Option
     (Ctx : Execution_Context; Name : Aclida.UTF_8.UTF_8_String; Strategy : Opt.Conflict_Strategy) return Option_Result;

   --  Get option from the local (leaf) command only.
   --  Ignores options from parent commands.
   --
   --  @param Ctx  The execution context
   --  @param Name Option name (short or long)
   --  @return Option_Result with value if found at local level
   --  @relation(FUNC-PARSE-005)
   function Get_Local_Option (Ctx : Execution_Context; Name : Aclida.UTF_8.UTF_8_String) return Option_Result;

   --  Get option from the immediate parent command only.
   --
   --  @param Ctx  The execution context
   --  @param Name Option name (short or long)
   --  @return Option_Result with value if found at parent level
   --  @relation(FUNC-PARSE-005)
   function Get_Parent_Option (Ctx : Execution_Context; Name : Aclida.UTF_8.UTF_8_String) return Option_Result;

   --  Get option from the root command only.
   --
   --  @param Ctx  The execution context
   --  @param Name Option name (short or long)
   --  @return Option_Result with value if found at root level
   --  @relation(FUNC-PARSE-005)
   function Get_Root_Option (Ctx : Execution_Context; Name : Aclida.UTF_8.UTF_8_String) return Option_Result;

   --  Get all values for an option from every level in the command path,
   --  ordered from root to leaf.  Useful for merge scenarios or debugging.
   --
   --  @param Ctx  The execution context
   --  @param Name Option name (short or long)
   --  @return Value vector containing all values from root to leaf
   --  @relation(FUNC-PARSE-005)
   function Get_Option_Chain (Ctx : Execution_Context; Name : Aclida.UTF_8.UTF_8_String) return Opt.Value_Vector;

   ---------------------------------------------------------------------------
   --  Unknown Parameter Access (FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   --  Get the number of unknown parameters collected during parsing.
   --  Returns 0 unless the command uses Collector mode.
   --
   --  @param Ctx The execution context
   --  @return Number of unknown parameters
   --  @relation(FUNC-PARSE-007)
   function Unknown_Parameter_Count (Ctx : Execution_Context) return Natural
   is (Natural (AST.Unknown_Parameter_Vectors.Length (Ctx.Unknown_Params)));

   --  Get unknown parameter by index (1-based).
   --
   --  @param Ctx   The execution context
   --  @param Index The 1-based index
   --  @return The unknown parameter record
   --  @relation(FUNC-PARSE-007)
   function Get_Unknown_Parameter (Ctx : Execution_Context; Index : Positive) return AST.Unknown_Parameter
   with Pre => Index <= Unknown_Parameter_Count (Ctx);

   --  Check if any unknown parameters were collected.
   --
   --  @param Ctx The execution context
   --  @return True if at least one unknown parameter was collected
   --  @relation(FUNC-PARSE-007)
   function Has_Unknown_Parameters (Ctx : Execution_Context) return Boolean
   is (Unknown_Parameter_Count (Ctx) > 0);

   --  Add an unknown parameter to the context (called by Run during parsing).
   --
   --  @param Ctx   The execution context (modified in place)
   --  @param Param The unknown parameter to add
   --  @relation(FUNC-PARSE-007)
   procedure Add_Unknown_Parameter (Ctx : in out Execution_Context; Param : AST.Unknown_Parameter)
   with Pre => Unknown_Parameter_Count (Ctx) < AST.MAX_UNKNOWN_PARAMETERS;

   ---------------------------------------------------------------------------
   --  Metadata Access
   ---------------------------------------------------------------------------

   --  Number of metadata entries of the run: at most Max_Metadata. A run that has
   --  Max_Metadata entries takes no new key: Set_Metadata then requires an existing key.
   function Metadata_Count (Ctx : Execution_Context) return Natural
   with Post => Metadata_Count'Result <= Max_Metadata;

   --  Get metadata by key (the empty text when the key is absent). A key matches an entry whose key
   --  is equal case-insensitively: the simple (Unicode) lower case of both, as before the UTF-8 migration.
   function Get_Metadata (Ctx : Execution_Context; Key : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   --  Check if metadata key exists (a key matches as Get_Metadata).
   function Has_Metadata (Ctx : Execution_Context; Key : Aclida.UTF_8.UTF_8_String) return Boolean;

   ---------------------------------------------------------------------------
   --  Context Modification
   ---------------------------------------------------------------------------

   --  Record one counted occurrence of a declared option, or one of its
   --  continuations (values 2..n, later delimiter fields, later implicit values),
   --  for the level-aware FUNC-PARSE-005 accessors.  Called by the run-time-checked
   --  shim of the command parser (ADR-0043 D14, docs/proof/boundaries.md).
   --
   --  @param Ctx             The execution context (modified in place)
   --  @param Short           Short name of the declaration (No_Short when none)
   --  @param Long            Long name of the declaration
   --  @param Origin_Id       Command that declares the option
   --  @param Is_Flag_Node    True for a flag, False for an option
   --  @param Occurrence_State State of the occurrence the entry belongs to
   --  @param Has_Value       True when the entry carries a value token
   --  @param Value           The value token (ignored for a flag)
   --  @param Raw             The octets the value token was received as (ADR-0045 section 4); the
   --                         UTF-8 of Value when nothing was received (ignored for a flag)
   --  @param Is_Continuation True when the entry is not the first of its occurrence
   --  @param Is_Negated      True for a flag occurrence spelled --no-X: its value reads False (ignored for an option)
   --  @param Added           False when the vector is full; the entry is then not recorded
   --  @relation(FUNC-PARSE-005)
   procedure Record_Occurrence
     (Ctx              : in out Execution_Context;
      Short            : Character_Type;
      Long             : Aclida.UTF_8.UTF_8_String;
      Origin_Id        : Cmd.Command_Id_Extended;
      Is_Flag_Node     : Boolean;
      Occurrence_State : Vs.Value_State;
      Has_Value        : Boolean;
      Value            : Aclida.UTF_8.UTF_8_String;
      Raw              : String;
      Is_Continuation  : Boolean;
      Is_Negated       : Boolean;
      Added            : out Boolean)
   with
     Pre  =>
       (Long'Length > 0 or else Short /= Opt.No_Short)
       and then Opt.Consistent_Occurrence (Is_Flag_Node, Occurrence_State, Has_Value, Value, Is_Continuation),
     Post =>
       Added = (Option_Count (Ctx'Old) < Max_Options)
       and then Option_Count (Ctx) = Option_Count (Ctx'Old) + (if Added then 1 else 0);

   --  Remove every recorded entry of one declaration at one command level: the
   --  superseded occurrences of a Last_Wins option (ADR-0043 D2 i), so that the
   --  level-aware accessors and Get_Option_Chain see only the last occurrence.
   --
   --  @relation(FUNC-PARSE-005)
   procedure Remove_Option_Entries
     (Ctx       : in out Execution_Context;
      Short     : Character_Type;
      Long      : Aclida.UTF_8.UTF_8_String;
      Origin_Id : Cmd.Command_Id_Extended)
   with Post => Option_Count (Ctx) <= Option_Count (Ctx'Old);

   --  Set metadata value. An existing key (case-insensitive, as Get_Metadata) keeps its key text and takes
   --  the value; a new key is appended. The caller establishes the precondition: the key exists, or the
   --  store has room. Nothing is dropped: the postcondition gives the count after the call (+1 for a new key,
   --  unchanged for an existing one).
   --  @param Ctx   The execution context (modified in place)
   --  @param Key   The metadata key
   --  @param Value The metadata value
   --  The postcondition: the key is then present, and Get_Metadata gives the value stored under it.
   --
   --  Keys are compared case-insensitively (simple Unicode lower case of both texts), so "Mode" and "mode" name
   --  one entry. The precondition and the postcondition are stated for the key EXACTLY as passed: after the call,
   --  Has_Metadata (Ctx, Key) holds and Get_Metadata (Ctx, Key) = Value. The public contract does not relate two
   --  different spellings of one key, so it says nothing about Has_Metadata (Ctx, Other_Spelling) before the call.
   --  A caller that rewrites a key under another case on a store at full capacity (Metadata_Count = Max_Metadata)
   --  therefore tests that spelling first; the precondition then follows from the test:
   --    if Has_Metadata (Ctx, "MODE") then
   --       Set_Metadata (Ctx, "MODE", Value);  --  Pre holds: the key exists, whatever the count
   --    end if;
   --  Without the test, the call is accepted only while Metadata_Count (Ctx) < Max_Metadata.
   procedure Set_Metadata
     (Ctx : in out Execution_Context; Key : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String)
   with
     Pre  => Has_Metadata (Ctx, Key) or else Metadata_Count (Ctx) < Max_Metadata,
     Post =>
       Metadata_Count (Ctx)
       = (if Has_Metadata (Ctx'Old, Key) then Metadata_Count (Ctx'Old) else Metadata_Count (Ctx'Old) + 1)
       and then Has_Metadata (Ctx, Key)
       and then Get_Metadata (Ctx, Key) = Value;

   --  Set execution phase. A recorded failure takes precedence over the lifecycle phase: while one is recorded
   --  the phase stays Phase_Error, whatever phase is set; Clear_Error ends the failure.
   procedure Set_Phase (Ctx : in out Execution_Context; Phase : Execution_Phase);

   --  Set error state.
   procedure Set_Error (Ctx : in out Execution_Context; Message : String_Type);

   --  Record a failure with its exact exit code. A first failure sets the
   --  message and the code; a later one only adds its text (first failure wins).
   procedure Record_Failure (Ctx : in out Execution_Context; Message : String_Type; Exit_Code : Integer);

   --  Add a later failure text (a plain error or a rejection) to the reported
   --  message, after "; ". Empty text, the first message, and a text already
   --  reported are not added again. Text is the raw text, not a bounded one: a text longer
   --  than the bound makes the message full, so a later text is cut to the longest prefix that
   --  fits with TRUNCATION_MARKER, inside MAX_FAILURE_TEXT_LENGTH; once the message is full,
   --  later texts are ignored (Later_Truncated).
   --  Total: never raises.
   procedure Append_Failure_Text (Ctx : in out Execution_Context; Text : String_Type);

   --  Request exit with code (sets Should_Exit = True).
   procedure Request_Exit (Ctx : in out Execution_Context; Exit_Code : Integer := 0);

   --  Set exit code without requesting exit.
   --  Use this when handler completes but wants non-zero exit code.
   procedure Set_Exit_Code (Ctx : in out Execution_Context; Exit_Code : Integer);

   --  Set the command name (for context population).
   procedure Set_Command_Name (Ctx : in out Execution_Context; Name : Aclida.UTF_8.UTF_8_String);

   --  Clear error state.
   procedure Clear_Error (Ctx : in out Execution_Context);

   ---------------------------------------------------------------------------
   --  Application Diagnostics (ADR-0030)  @relation(FUNC-DIAG-009)
   ---------------------------------------------------------------------------

   --  Report a diagnostic built with Aclida.CLI.Diagnostics: Run renders it
   --  on standard error once the handler returns, its handle points mapped
   --  to their tokens (ADR-0015: captured handles only).  An error also
   --  sets the error state (as Set_Error) and the exit code: the one set on
   --  the diagnostic, else the usage-error code of the root.  A warning
   --  changes nothing else.
   --  @relation(FUNC-DIAG-009)
   --  The two Off subprograms sit in a nested non-primitive package and are
   --  re-exported by renaming (GNAT 16.1.0 expansion defect, A-T2-4).
   package Diagnostic_Reports
     with SPARK_Mode => Off
   is

      procedure Report (Ctx : in out Execution_Context; D : Aclida.CLI.Diagnostics.Diagnostic);

      procedure Report_Error
        (Ctx : in out Execution_Context; Handle : Aclida.CLI.Arguments.Argument_Access; Message : String_Type);

   end Diagnostic_Reports;

   procedure Report (Ctx : in out Execution_Context; D : Aclida.CLI.Diagnostics.Diagnostic)
   renames Diagnostic_Reports.Report;

   --  Report an error with Message and one primary span on Handle.
   --  @relation(FUNC-DIAG-009)
   procedure Report_Error
     (Ctx : in out Execution_Context; Handle : Aclida.CLI.Arguments.Argument_Access; Message : String_Type)
   renames Diagnostic_Reports.Report_Error;

private

   --  One metadata entry: its key and its value, UTF-8 text in private storage (ADR-0045).
   type Metadata_Entry is record
      Key   : Aclida.UTF_8_Storage.Stored_String;
      Value : Aclida.UTF_8_Storage.Stored_String;
   end record;

   --  The entry array of a run: the first Count elements are the stored entries, in order. A plain
   --  array (no generic container) keeps the proof of the store on its own, not on a container model.
   subtype Metadata_Slots is Natural range 0 .. Max_Metadata;
   type Metadata_Entries is array (Positive range 1 .. Max_Metadata) of Metadata_Entry;

   --  The full view of Metadata_Store: declared before the functions below, whose bodies read Execution_Context.
   type Metadata_Store is record
      Count   : Metadata_Slots;
      Entries : Metadata_Entries;
   end record;

   --  No entry is stored past Count: every slot holds the empty texts (default initialisation of the storage).
   function Empty_Metadata return Metadata_Store
   is ((Count => 0, Entries => [others => (Key => <>, Value => <>)]));

   --  Key equality of the metadata: the simple (Unicode) lower case of both (as before the UTF-8 migration).
   --  The first disjunct gives the match of a key with itself directly, whatever the bounds of the texts;
   --  it does not change the relation (equal texts have equal lower cases).
   function Equal_Case_Insensitive (Left, Right : Aclida.UTF_8.UTF_8_String) return Boolean
   is (Left = Right
       or else Aclida.UTF_8.Case_Mapping.Simple_Lower (Left) = Aclida.UTF_8.Case_Mapping.Simple_Lower (Right));

   --  Position of the first entry matching Key, 0 when no entry matches. A positive result is a matching
   --  entry and no entry before it matches. Has_Metadata, Get_Metadata and Set_Metadata are built on it.
   function Find_Metadata (Store : Metadata_Store; Key : Aclida.UTF_8.UTF_8_String) return Natural
   with
     Post =>
       Find_Metadata'Result <= Store.Count
       and then (if Find_Metadata'Result = 0
                 then
                   (for all I in 1 .. Store.Count =>
                      not Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Store.Entries (I).Key), Key))
                 else
                   Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Store.Entries (Find_Metadata'Result).Key), Key)
                   and then (for all J in 1 .. Find_Metadata'Result - 1 =>
                               not Equal_Case_Insensitive (Aclida.UTF_8_Storage.Value (Store.Entries (J).Key), Key)));

   --  The failure text and the dedupe key in private storage (ADR-0045). Their bounds are the invariants
   --  of the stores of Aclida.CLI.Bounded_Stored_Text, proved there; this record adds no invariant, so the
   --  bound does not spread into the records of the context (O-U5b-23).
   type Stored_Failure_Text is record
      Text : Aclida.CLI.Bounded_Stored_Text.Failure_Store;
   end record;

   type Stored_Reported_Key is record
      Text : Aclida.CLI.Bounded_Stored_Text.Key_Store;
   end record;

   Empty_Failure_Text : constant Stored_Failure_Text := (Text => Aclida.CLI.Bounded_Stored_Text.To_Failure_Store (""));
   Empty_Reported_Key : constant Stored_Reported_Key := (Text => Aclida.CLI.Bounded_Stored_Text.To_Key_Store (""));

   --  The failure message of the prerequisite state: UTF-8 text in private storage (ADR-0045).
   type Prerequisite_Failure_Text is record
      Text : Aclida.UTF_8_Storage.Stored_String;
   end record;

   function Get_Prerequisite_Failure_Message (State : Prerequisite_State) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (State.Failure_Message.Text));

   --  The resolved command name: one UTF-8 text in private storage (ADR-0045).
   type Command_Name_Text is record
      Text : Aclida.UTF_8_Storage.Stored_String;
   end record;

   function Get_Command_Name (Ctx : Execution_Context) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Ctx.Command_Name.Text));

   --  The option lookup result (ADR-0043 D13).  The invariant is the proof obligation of
   --  every lookup return; it reads only the fields below.  Bare: no clause on Bound (the
   --  entry cannot see the implicit values, ADR-0043 D1).
   type Option_Result is record
      Occ_State  : Vs.Value_State := Vs.Absent;
      Origin     : Aclida.CLI.Value_Source.Value_Source := Aclida.CLI.Value_Source.Unset;
      Value_Text : Aclida.UTF_8_Storage.Stored_String;
      Bound      : Boolean := False;
      --  The octets of the bound value as received: one octet string when a value is bound, none otherwise
      Raw_Value  : Aclida.CLI.Native_Vectors.Vector;
   end record
   with
     Type_Invariant =>
       --  Absent: the entry does not exist; nothing bound, nothing said
       (if Occ_State = Vs.Absent
        then
          not Bound
          and then Aclida.UTF_8_Storage.Length (Value_Text) = 0
          and then Origin = Aclida.CLI.Value_Source.Unset)
       --  every counted occurrence is sourced from the command line
       and then (if Occ_State /= Vs.Absent then Origin = Aclida.CLI.Value_Source.CLI)
       --  Empty and Given always have a mirrored value
       and then (if Occ_State in Vs.Empty | Vs.Given then Bound)
       --  an Empty occurrence mirrors the empty token
       and then (if Occ_State = Vs.Empty then Aclida.UTF_8_Storage.Length (Value_Text) = 0)
       --  no bound value, no text
       and then (if not Bound then Aclida.UTF_8_Storage.Length (Value_Text) = 0)
       --  the octets of the bound value: exactly one octet string when a value is bound, none otherwise
       and then (if Bound
                 then Aclida.CLI.Native_Vectors.Length (Raw_Value) = 1
                 else Aclida.CLI.Native_Vectors.Length (Raw_Value) = 0);

   function State (Result : Option_Result) return Vs.Value_State
   is (Result.Occ_State);

   function Has_Bound_Value (Result : Option_Result) return Boolean
   is (Result.Bound);

   function Source (Result : Option_Result) return Aclida.CLI.Value_Source.Value_Source
   is (Result.Origin);

   function Get_Value (Result : Option_Result) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Result.Value_Text));

   function Get_Raw_Value (Result : Option_Result) return String
   is (Aclida.CLI.Native_Vectors.Element (Result.Raw_Value, 1));

   No_Option : constant Option_Result := (others => <>);

end Aclida.CLI.Context;
