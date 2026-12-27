-------------------------------------------------------------------------------
--  Aclida.CLI.Hooks - Named Hook Points for Command Lifecycle
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Hooks
--
--  Purpose: Named hook points covering the full command lifecycle, from
--  application initialization through parsing, validation, handler execution,
--  and finalization. This package defines the types and operations for the
--  unified hook-point system that replaces the binary Pre_Run/Post_Run model.
--
--  Responsibilities:
--    * Define named hook point enumeration (Hook_Point_Name) for lifecycle
--      and error-condition events (FUNC-HOOK-003).
--    * Provide Hook_Result enumeration for structured inter-hook communication
--      (FUNC-HOOK-004).
--    * Provide scope-limited Hook_Context for data flow between hooks at the
--      same named point (FUNC-HOOK-004).
--    * Define unified Hook_Procedure access type and Hook_Entry record for
--      priority-ordered, per-command or global hook registration
--      (FUNC-HOOK-007).
--    * Define Hook_Point_Category and Hook_Point_Descriptor for deterministic
--      short-circuit vs. always-run semantics (FUNC-HOOK-007).
--    * Operate on Hook_Vector for registration, execution, and introspection
--      (FUNC-HOOK-001 through FUNC-HOOK-007).
--
--  Design Notes:
--    This package depends on Aclida.CLI.Context and Aclida.CLI.Command only;
--    it does NOT depend on Aclida.CLI.Execution, which breaks the circular
--    dependency. The Execution_Engine convenience wrappers (Register_Hook,
--    Register_Global_Hook, Execute_Hooks_At_Point) are defined in
--    Aclida.CLI.Execution and delegate to the Hook_Vector operations here.
--
--    The hook system generalises the existing Pre_Run_Hook / Post_Run_Hook /
--    Middleware_Procedure binary model into a named-point model. Legacy types
--    are preserved as subtypes in Aclida.CLI.Execution, mapping internally to
--    On_Pre_Handler and On_Post_Handler respectively.
--
--    Hook execution follows the pipeline:
--      On_Initialize -> On_Pre_Parse -> [parsing] -> On_Post_Parse ->
--      [validation] -> On_Validation_Success / On_Validation_Failure ->
--      On_Pre_Handler -> [middleware + handler] -> On_Post_Handler ->
--      On_Finalize
--
--    Error-condition points (On_Parse_Error, On_Command_Not_Found,
--    On_Validation_Failure) and the finalizer point (On_Finalize) fire all
--    registered hooks regardless of individual results. Lifecycle points stop
--    on Error or Short_Circuit. The guaranteed On_Initialize point stops only
--    on Error.
--
--  External Effects: None (pure type and operation definitions)
--  Thread Safety:    Not thread-safe; hooks are registered before execution.
--  SPARK Status:     Compatible (SPARK_Mode On); access-to-subprogram
--                    invocation is isolated in SPARK_Mode => Off helper.
--
--  Requirements Coverage:
--    @relation(FUNC-HOOK-001) -- Parse-time hooks (On_Pre_Parse)
--    @relation(FUNC-HOOK-002) -- Validation-time hooks (On_Validation_Success)
--    @relation(FUNC-HOOK-003) -- Named hook points
--    @relation(FUNC-HOOK-004) -- Hook result propagation
--    @relation(FUNC-HOOK-005) -- SPARK-compatible hook state
--    @relation(FUNC-HOOK-006) -- Global lifecycle hooks (On_Initialize/On_Finalize)
--    @relation(FUNC-HOOK-007) -- Hook composition and deterministic ordering

with Ada.Containers;
with SPARK.Containers.Formal.Vectors;
with Aclida.UTF_8;
with Aclida_Cli_Config;
with Aclida.CLI.Context;
with Aclida.CLI.Command;
with Aclida.CLI.Hook_Types;
with Aclida.CLI.Hook_Handle;
with Aclida.CLI.Hook_Handle.Callbacks;
with Aclida.CLI.Legacy_Pre_Hook_Handle;
with Aclida.CLI.Legacy_Pre_Hook_Handle.Callbacks;
with Aclida.CLI.Legacy_Post_Hook_Handle;
with Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Hooks
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;

   package Ctx renames Aclida.CLI.Context;
   package Cmd renames Aclida.CLI.Command;
   package Hook_Types renames Aclida.CLI.Hook_Types;

   --  The result type and its literals (Hook_Continue, Hook_Short_Circuit,
   --  Hook_Error) are declared in Aclida.CLI.Hook_Types; these make them
   --  visible here.
   subtype Hook_Result is Hook_Types.Hook_Result;
   use all type Hook_Types.Hook_Result;

   --  The handle types are private: their equality is the predefined one
   --  (ADR-0042, layer 2), so the operator must be directly visible.
   use type Hook_Handle.Handle;
   use type Legacy_Pre_Hook_Handle.Handle;
   use type Legacy_Post_Hook_Handle.Handle;

   ---------------------------------------------------------------------------
   --  Capacity Constants (canonical declarations in Aclida_Cli_Config)
   --  @relation(FUNC-CONF-001)
   ---------------------------------------------------------------------------

   --  Callback_Text - The diagnostic text of a hook point (ADR-0045 A9). Its
   --  full view is one Stored_String. There is no public constructor:
   --  Execute_Hooks_At_Point fills it, and Value reads it.
   type Callback_Text is private;

   --  The UTF-8 text of Item, a copy of its octets.
   function Value (Item : Callback_Text) return Aclida.UTF_8.UTF_8_String
   with Global => null;

   --  Maximum number of hooks registered at a single named point.
   --  (canonical: Aclida_Cli_Config.Max_Hooks_Per_Point)
   --  @relation(FUNC-HOOK-007)
   Max_Hooks_Per_Point : constant := Aclida_Cli_Config.Max_Hooks_Per_Point;

   --  Maximum total hooks across all points.
   --  (canonical: Aclida_Cli_Config.Max_Total_Hooks)
   --  @relation(FUNC-HOOK-007)
   Max_Total_Hooks : constant := Aclida_Cli_Config.Max_Total_Hooks;

   --  Maximum entries in Hook_Context (scope-limited key-value store).
   --  (canonical: Aclida_Cli_Config.Max_Hook_Context_Entries)
   --  @relation(FUNC-HOOK-004)
   Max_Hook_Context_Entries : constant := Aclida_Cli_Config.Max_Hook_Context_Entries;

   ---------------------------------------------------------------------------
   --  Hook Point Name Enumeration (FUNC-HOOK-003)
   ---------------------------------------------------------------------------

   --  Named hook points corresponding to specific lifecycle events and error
   --  conditions. Each named point accepts multiple hook registrations with
   --  deterministic priority ordering.
   --
   --  The ordering of enumeration literals reflects the execution pipeline:
   --    On_Initialize -> On_Pre_Parse -> [parse] -> On_Post_Parse ->
   --    [validate] -> On_Validation_Success / On_Validation_Failure ->
   --    On_Pre_Handler -> [handler] -> On_Post_Handler -> On_Finalize
   --
   --  Error-condition points (On_Parse_Error, On_Validation_Failure,
   --  On_Command_Not_Found) are triggered by failure conditions rather than
   --  normal execution flow.
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-001) @relation(FUNC-HOOK-002)
   --  @relation(FUNC-HOOK-006)
   type Hook_Point_Name is
     (On_Initialize,         --  Application-level setup, before parsing (FUNC-HOOK-006)
      On_Pre_Parse,          --  Before argument tokenisation (FUNC-HOOK-001)
      On_Post_Parse,         --  After AST construction, before validation
      On_Validation_Success, --  After validation succeeds (FUNC-HOOK-002)
      On_Validation_Failure, --  When validation fails
      On_Command_Not_Found,  --  When no command matches input
      On_Parse_Error,        --  When lexer/parser fails
      On_Pre_Handler,        --  Before command handler (replaces Pre_Run_Hook)
      On_Post_Handler,       --  After command handler (replaces Post_Run_Hook)
      On_Finalize);          --  Guaranteed application-level teardown (FUNC-HOOK-006)

   ---------------------------------------------------------------------------
   --  Hook Result (FUNC-HOOK-004)
   ---------------------------------------------------------------------------

   --  Hook_Result (Hook_Continue, Hook_Short_Circuit, Hook_Error) is the value
   --  each hook returns; it is declared in Aclida.CLI.Hook_Types (ADR-0042,
   --  layer 2). Its meaning, per point, is unchanged:
   --
   --  Hook_Continue:      Proceed to the next hook at this point.
   --  Hook_Short_Circuit: Skip the remaining hooks at this point.  The
   --                      per-point consequence of llr_3_hooks.12 applies:
   --                      at On_Pre_Handler / On_Post_Handler the run proceeds
   --                      to the next phase; at On_Pre_Parse, On_Post_Parse and
   --                      On_Validation_Success the run ends with a non-zero
   --                      exit status and always prints a diagnostic --
   --                      the hook's context error message when it set one,
   --                      else a generic message naming the point
   --                      (llr_3_hooks.4, llr_3_hooks.14).  For
   --                      On_Initialize / On_Finalize it is treated as
   --                      Continue.
   --  Hook_Error:         Abort execution with a diagnostic message.
   --  @relation(FUNC-HOOK-004)

   ---------------------------------------------------------------------------
   --  Hook Outcome (FUNC-HOOK-004)
   ---------------------------------------------------------------------------

   --  The effective outcome of executing every hook registered at one named
   --  point.  Unlike Hook_Result, which is a single hook's return value, this
   --  is what the point as a whole decided once its category-specific
   --  short-circuit logic has been applied.  Callers branch on it directly;
   --  they never infer an outcome from message text.
   --
   --  Outcome_Continue:      every executed hook continued (or the point is an
   --                         Event / Guaranteed point where Short_Circuit is
   --                         neutral).
   --  Outcome_Short_Circuit: a hook short-circuited a Lifecycle point.
   --  Outcome_Error:         a hook returned Hook_Error.
   --
   --  Error_Msg is non-empty exactly when Outcome_Error is returned: a hook
   --  that returns Hook_Error without setting a context error gets a generic
   --  diagnostic naming the point, so a rejection is never silent.
   --  @relation(FUNC-HOOK-004)
   --  Outcome_Callback_Raised: a hook propagated an exception. The hook is
   --  caught at the dispatch boundary and the run reports the callback-error
   --  internal error with exit code 3 (ADR-0042, § 3, human decision
   --  2026-11-05). It is never a hook rejection and never a Hook_Error.
   --  Error_Msg then carries the callback-error message, which names the
   --  exception and its message.
   --  Outcome_Rejected_After_Failure: a Hook_Error at a Lifecycle point when a
   --  failure was already recorded, by the run or by an earlier hook of the
   --  point. Error_Msg is the rejection's text; the recorded failure keeps its
   --  status, message and exit code (first failure wins).
   type Hook_Outcome is
     (Outcome_Continue, Outcome_Short_Circuit, Outcome_Error, Outcome_Callback_Raised, Outcome_Rejected_After_Failure);

   ---------------------------------------------------------------------------
   --  Legacy Hook Procedure Types
   ---------------------------------------------------------------------------

   --  The pre-release Pre_Run_Hook / Post_Run_Hook profiles, kept for backward
   --  compatibility (llr_3_hooks.3).  Aclida.CLI.Execution aliases them as
   --  subtypes and adapts each registration into the named-point registry at
   --  On_Pre_Handler / On_Post_Handler, so one ordering rule applies.
   --  @relation(FUNC-HOOK-003)
   --  Each is the not null access type of its handle package (ADR-0042, layer 2).
   subtype Legacy_Pre_Run_Hook is Legacy_Pre_Hook_Handle.Callbacks.Legacy_Pre_Run_Hook;
   subtype Legacy_Post_Run_Hook is Legacy_Post_Hook_Handle.Callbacks.Legacy_Post_Run_Hook;

   ---------------------------------------------------------------------------
   --  Hook Context (FUNC-HOOK-004)
   ---------------------------------------------------------------------------

   --  Scope-limited key-value store for intra-hook-point communication.
   --  Automatically cleared between hook points; data that must survive into
   --  subsequent phases should be stored in Execution_Context metadata.
   --  @relation(FUNC-HOOK-004)
   --  The entry, its key-only equality and the vector instance are declared in
   --  Aclida.CLI.Hook_Types; these names re-export them.
   subtype Hook_Context_Entry is Hook_Types.Hook_Context_Entry;
   package Hook_Context_Vectors renames Hook_Types.Hook_Context_Vectors;
   subtype Hook_Context is Hook_Types.Hook_Context;

   ---------------------------------------------------------------------------
   --  Unified Hook Procedure Type (FUNC-HOOK-003, FUNC-HOOK-004)
   ---------------------------------------------------------------------------

   --  Access-to-subprogram type for all named hook points.
   --  Hooks receive the execution context and a scope-limited Hook_Context
   --  for intra-point data flow, and return a Hook_Result to control
   --  execution flow.
   --
   --  Legacy Pre_Run_Hook and Post_Run_Hook types are preserved as subtypes
   --  in Aclida.CLI.Execution, with adapter wrappers that ignore Hook_Ctx
   --  and map context-mutation semantics to Hook_Result.
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-004)
   --  Not null: the registry stores its handle (Aclida.CLI.Hook_Handle), so a
   --  registered hook is never null (ADR-0042, layer 2).
   subtype Hook_Procedure is Hook_Handle.Callbacks.Hook_Procedure;

   ---------------------------------------------------------------------------
   --  Hook Entry and Vector (FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  A single hook registration entry combining the hook procedure with
   --  its associated named point, command scope, and priority.
   --
   --  Command_Id = No_Command means the hook is global (applies to all
   --  commands). For per-command hooks, Command_Id identifies the target.
   --
   --  Priority determines execution order: lower numbers run first. Within
   --  the same priority level, registration order determines tie-breaking.
   --  Global hooks with the same priority execute before per-command hooks.
   --  @relation(FUNC-HOOK-007)
   --  The registry is closed (ADR-0042, layer 2; human decision Q8 (a)): the
   --  hook vector is a private type, its entries are built only by the
   --  Register_* subprograms, and the registry is read through
   --  Hook_Total_Count and Hook_Summary_At.
   type Hook_Summary is record
      Hook_Point : Hook_Point_Name;
      Priority   : Natural;
      Command_Id : Cmd.Command_Id_Extended;  --  No_Command = global
   end record;

   type Hook_Vector is private;

   --  Number of registrations held by a hook vector (all points, all scopes).
   --  @relation(FUNC-HOOK-007)
   function Hook_Total_Count (Hooks : Hook_Vector) return Natural;

   --  The empty registry, of capacity Max_Total_Hooks: the only way, with the
   --  Register_* subprograms, to obtain a hook vector.
   --  @relation(FUNC-HOOK-007)
   function Empty_Hook_Vector return Hook_Vector
   with Post => Hook_Total_Count (Empty_Hook_Vector'Result) = 0;

   --  The registration at position Index of the registry, in execution order
   --  (registry dump).
   --  @relation(FUNC-HOOK-007)
   function Hook_Summary_At (Hooks : Hook_Vector; Index : Positive) return Hook_Summary
   with Pre => Index <= Hook_Total_Count (Hooks);

   ---------------------------------------------------------------------------
   --  Hook Point Category and Descriptor (FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  Category determining short-circuit semantics for a hook point.
   --
   --  Lifecycle: Stop executing remaining hooks when any hook returns
   --    Hook_Error or Hook_Short_Circuit.
   --  Event: Invoke all registered hooks regardless of individual results;
   --    Short_Circuit is treated as Hook_Continue.
   --  Guaranteed: Stop only on Hook_Error; Short_Circuit is treated as
   --    Hook_Continue (On_Initialize: an Error aborts the run).
   --  Finalizer: Invoke all registered hooks regardless of individual
   --    results; exclusive to the guaranteed teardown point, where a
   --    Hook_Error never skips the remaining teardown hooks and never
   --    rejects the run. It is reported as a warning (Q11-c).
   --  @relation(FUNC-HOOK-007)
   type Hook_Point_Category is
     (Lifecycle,   --  Stop on Error or Short_Circuit
      Event,       --  Always invoke all hooks regardless of result
      Guaranteed,  --  Stop only on Error; Short_Circuit treated as Continue
      Finalizer);  --  Always invoke all hooks; an Error is reported, never rejecting

   --  Descriptor for each named hook point, providing a single source of
   --  truth for the execution engine regarding short-circuit semantics,
   --  error-path behaviour, and raw-argument availability.
   --  @relation(FUNC-HOOK-007)
   type Hook_Point_Descriptor is record
      Category          : Hook_Point_Category;
      Runs_On_Error     : Boolean;  --  Whether this point fires on error paths
      Receives_Raw_Args : Boolean;  --  Whether hook receives raw argument vector
   end record;

   --  Descriptor table indexed by Hook_Point_Name, providing a single source
   --  of truth for the execution engine.
   --  @relation(FUNC-HOOK-007)
   type Hook_Point_Descriptor_Array is array (Hook_Point_Name) of Hook_Point_Descriptor;

   --  Canonical descriptor table for all named hook points.
   --  @relation(FUNC-HOOK-007)
   Hook_Point_Descriptors : constant Hook_Point_Descriptor_Array :=
     [On_Initialize         => (Category => Guaranteed, Runs_On_Error => False, Receives_Raw_Args => False),
      On_Pre_Parse          => (Category => Lifecycle, Runs_On_Error => False, Receives_Raw_Args => True),
      On_Post_Parse         => (Category => Lifecycle, Runs_On_Error => False, Receives_Raw_Args => False),
      On_Validation_Success => (Category => Lifecycle, Runs_On_Error => False, Receives_Raw_Args => False),
      On_Validation_Failure => (Category => Event, Runs_On_Error => True, Receives_Raw_Args => False),
      On_Command_Not_Found  => (Category => Event, Runs_On_Error => True, Receives_Raw_Args => False),
      On_Parse_Error        => (Category => Event, Runs_On_Error => True, Receives_Raw_Args => False),
      On_Pre_Handler        => (Category => Lifecycle, Runs_On_Error => False, Receives_Raw_Args => False),
      On_Post_Handler       => (Category => Lifecycle, Runs_On_Error => False, Receives_Raw_Args => False),
      On_Finalize           => (Category => Finalizer, Runs_On_Error => True, Receives_Raw_Args => False)];

   ---------------------------------------------------------------------------
   --  Hook_Vector Operations (FUNC-HOOK-003, FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  Register a hook at a named point in a hook vector.
   --  Priority determines execution order (lower = first). Hooks with equal
   --  priority execute in registration order. Global hooks at the same
   --  priority execute before per-command hooks.
   --
   --  @param Hooks      The hook vector to register with
   --  @param Hook_Point The named lifecycle point for hook registration
   --  @param Hook       The hook procedure to register
   --  @param Command_Id The target command (No_Command for global)
   --  @param Priority   Execution priority (lower = first, default 100)
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-007)
   procedure Register_Hook_In_Vector
     (Hooks      : in out Hook_Vector;
      Hook_Point : Hook_Point_Name;
      Hook       : Hook_Procedure;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural := 100)
   with
     Pre  =>
       Hook_Count_In_Vector (Hooks, Hook_Point) < Max_Hooks_Per_Point
       and then Hook_Total_Count (Hooks) < Max_Total_Hooks,
     Post => Hook_Count_In_Vector (Hooks, Hook_Point) = Hook_Count_In_Vector (Hooks, Hook_Point)'Old + 1;

   --  Register a global hook at a named point in a hook vector.
   --  Equivalent to Register_Hook_In_Vector with Command_Id = No_Command.
   --
   --  @param Hooks      The hook vector to register with
   --  @param Hook_Point The named lifecycle point for hook registration
   --  @param Hook       The hook procedure to register
   --  @param Priority   Execution priority (lower = first, default 100)
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-006) @relation(FUNC-HOOK-007)
   procedure Register_Global_Hook_In_Vector
     (Hooks : in out Hook_Vector; Hook_Point : Hook_Point_Name; Hook : Hook_Procedure; Priority : Natural := 100)
   with
     Pre =>
       Hook_Count_In_Vector (Hooks, Hook_Point) < Max_Hooks_Per_Point
       and then Hook_Total_Count (Hooks) < Max_Total_Hooks;

   --  Register a legacy Pre_Run_Hook as an On_Pre_Handler entry.  The
   --  adapter keeps the legacy procedure profile and its stop rule: after the
   --  legacy hook runs, the point stops if the hook set an error or requested
   --  an exit (the legacy Run_Pre_Hooks rule).  Ordering is the shared
   --  (priority, global-first, registration-order) rule.
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-007)
   procedure Register_Legacy_Pre_Hook_In_Vector
     (Hooks      : in out Hook_Vector;
      Hook       : Legacy_Pre_Run_Hook;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural := 100)
   with
     Pre  =>
       Hook_Count_In_Vector (Hooks, On_Pre_Handler) < Max_Hooks_Per_Point
       and then Hook_Total_Count (Hooks) < Max_Total_Hooks,
     Post => Hook_Count_In_Vector (Hooks, On_Pre_Handler) = Hook_Count_In_Vector (Hooks, On_Pre_Handler)'Old + 1;

   --  Register a legacy Post_Run_Hook as an On_Post_Handler entry.  Legacy
   --  post hooks run all entries, so the adapter always returns Continue.
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-007)
   procedure Register_Legacy_Post_Hook_In_Vector
     (Hooks      : in out Hook_Vector;
      Hook       : Legacy_Post_Run_Hook;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural := 100)
   with
     Pre  =>
       Hook_Count_In_Vector (Hooks, On_Post_Handler) < Max_Hooks_Per_Point
       and then Hook_Total_Count (Hooks) < Max_Total_Hooks,
     Post => Hook_Count_In_Vector (Hooks, On_Post_Handler) = Hook_Count_In_Vector (Hooks, On_Post_Handler)'Old + 1;

   ---------------------------------------------------------------------------
   --  Hook Execution (FUNC-HOOK-001 through FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  Which registrations a point execution considers.
   --
   --  All_Scopes:          global hooks plus the hooks of Command_Id.
   --  Exact_Command_Scope: only the hooks whose Command_Id equals Command_Id
   --                       (global and other commands excluded).  Used by the
   --                       post-resolution On_Initialize dispatch so a
   --                       subcommand-scoped hook fires once, when resolved.
   --  @relation(FUNC-HOOK-006) @relation(FUNC-HOOK-007)
   type Hook_Scope is (All_Scopes, Exact_Command_Scope);

   --  Execute all hooks registered at the given named point from a hook vector
   --  for the specified command. Applies category-specific short-circuit logic:
   --    - Lifecycle points: stop on Hook_Error or Hook_Short_Circuit.
   --    - Event points: invoke all hooks regardless of individual results.
   --    - Guaranteed points: stop only on Hook_Error; Short_Circuit = Continue.
   --    - Finalizer points: invoke all hooks regardless of individual results
   --      (never rejecting the run; the caller warns on an Error).
   --
   --  On exit, Outcome reports what the point decided (Continue,
   --  Short_Circuit or Error) and Error_Msg is the diagnostic of an Error
   --  outcome or of a terminating Short_Circuit.  A hook that returns
   --  Hook_Error -- or short-circuits a Lifecycle point -- without setting a
   --  context error gets a generic message naming the point, so Error_Msg is
   --  non-empty exactly when Outcome is Outcome_Error, Outcome_Short_Circuit
   --  or Outcome_Callback_Raised.  A hook that propagates an exception ends the
   --  point at once with Outcome_Callback_Raised (llr_3_hooks.8, ADR-0042 § 3).
   --  One Hook_Context is created per call and
   --  shared by every hook of the point.
   --
   --  @param Hooks      The hook vector containing registered hooks
   --  @param Hook_Point The named point to execute hooks for
   --  @param Command_Id The resolved command (for per-command filtering)
   --  @param Context    The execution context (modified by hooks)
   --  @param Outcome    The effective outcome of the point
   --  @param Error_Msg  Diagnostic of an Error outcome (else empty)
   --  @param Scope      Which registrations to consider (default All_Scopes)
   --  @relation(FUNC-HOOK-001) @relation(FUNC-HOOK-002) @relation(FUNC-HOOK-004)
   --  @relation(FUNC-HOOK-007)
   procedure Execute_Hooks_At_Point
     (Hooks      : Hook_Vector;
      Hook_Point : Hook_Point_Name;
      Command_Id : Cmd.Command_Id;
      Context    : in out Ctx.Execution_Context;
      Outcome    : out Hook_Outcome;
      Error_Msg  : out Callback_Text;
      Scope      : Hook_Scope := All_Scopes);

   ---------------------------------------------------------------------------
   --  Introspection (FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  Return the total number of defined named hook points.
   --  @return The number of Hook_Point_Name enumeration values
   --  @relation(FUNC-HOOK-007)
   function Get_Hook_Point_Count return Natural
   is (Hook_Point_Name'Pos (Hook_Point_Name'Last) - Hook_Point_Name'Pos (Hook_Point_Name'First) + 1);

   --  Mixed-case name of a named hook point ("On_Pre_Parse"), used by the
   --  rejection and event-warning diagnostics that name the point.
   --  @param Point The named hook point
   --  @return The point's mixed-case name
   --  @relation(FUNC-HOOK-003)
   function Hook_Point_Name_Text (Point : Hook_Point_Name) return String;

   --  Return the number of hooks registered at the given named point in a
   --  hook vector (both global and per-command).
   --
   --  @param Hooks      The hook vector to query
   --  @param Hook_Point The named point to count hooks for
   --  @return Number of hooks registered at this point
   --  @relation(FUNC-HOOK-007)
   function Hook_Count_In_Vector (Hooks : Hook_Vector; Hook_Point : Hook_Point_Name) return Natural;

   --  Check whether a specific hook procedure is registered as a global hook
   --  at the given named point in a hook vector.
   --
   --  @param Hooks      The hook vector to query
   --  @param Hook_Point The named point to check
   --  @param Hook       The hook procedure to look for
   --  @return True if the hook is registered globally at this point
   --  @relation(FUNC-HOOK-007)
   function Is_Global_Hook_Registered_In_Vector
     (Hooks : Hook_Vector; Hook_Point : Hook_Point_Name; Hook : Hook_Procedure) return Boolean;

private

   type Callback_Text is record
      Stored : Aclida.UTF_8_Storage.Stored_String;
   end record;

   --  Kind of a registry entry: a named hook, or one of the two legacy
   --  adapters.  The discriminant is defaulted so the type is definite for
   --  the formal vector (RM 3.7).
   type Hook_Kind is (Named_Hook, Legacy_Pre_Hook, Legacy_Post_Hook);

   --  One registration.  Built only by the Register_* bodies, each with a
   --  non-null handle of the kind it sets; there is no empty entry.
   type Hook_Entry (Kind : Hook_Kind := Named_Hook) is record
      Command_Id : Cmd.Command_Id_Extended;  --  No_Command = global
      Priority   : Natural;                   --  Lower = runs first
      Hook_Point : Hook_Point_Name;
      case Kind is
         when Named_Hook =>
            Hook : Hook_Handle.Handle;

         when Legacy_Pre_Hook =>
            Legacy_Pre : Legacy_Pre_Hook_Handle.Handle;

         when Legacy_Post_Hook =>
            Legacy_Post : Legacy_Post_Hook_Handle.Handle;
      end case;
   end record;

   package Hook_Vectors is new SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Hook_Entry);

   --  Full view of the registry: capacity fixed at Max_Total_Hooks.
   type Hook_Vector is record
      Items : Hook_Vectors.Vector (Max_Total_Hooks);
   end record;

end Aclida.CLI.Hooks;
