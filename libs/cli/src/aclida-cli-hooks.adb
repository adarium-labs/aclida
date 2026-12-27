-------------------------------------------------------------------------------
--  Aclida.CLI.Hooks - Named Hook Points for Command Lifecycle
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package body for Aclida.CLI.Hooks.
--  Full implementation of hook registration, execution, and introspection.
--
--  Requirements Implementation:
--    @relation(FUNC-HOOK-001) -- Parse-time hooks
--    @relation(FUNC-HOOK-002) -- Validation-time hooks
--    @relation(FUNC-HOOK-003) -- Named hook points
--    @relation(FUNC-HOOK-004) -- Hook result propagation
--    @relation(FUNC-HOOK-005) -- SPARK-compatible hook state
--    @relation(FUNC-HOOK-006) -- Global lifecycle hooks
--    @relation(FUNC-HOOK-007) -- Hook composition and deterministic ordering

with Aclida.CLI.Diagnostics;
with String_Types;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Recording;
with Aclida.CLI.Translator_Failure;

package body Aclida.CLI.Hooks is

   pragma SPARK_Mode (On);

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   use type Hook_Handle.Invocation_Status;
   use type Ctx.Write_Count;

   Empty_Text : constant Callback_Text := (Stored => Aclida.UTF_8_Storage.To_Stored (""));

   function Text_Of (Text : Aclida.UTF_8.UTF_8_String) return Callback_Text
   is (Stored => Aclida.UTF_8_Storage.To_Stored (Text));

   function Value (Item : Callback_Text) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Stored));

   ---------------------------------------------------------------------------
   --  Hook_Vector Operations
   ---------------------------------------------------------------------------

   function Hook_Total_Count (Hooks : Hook_Vector) return Natural is
   begin
      return Natural (Hook_Vectors.Length (Hooks.Items));
   end Hook_Total_Count;

   function Empty_Hook_Vector return Hook_Vector is
   begin
      return (Items => Hook_Vectors.Empty_Vector (Max_Total_Hooks));
   end Empty_Hook_Vector;

   function Hook_Summary_At (Hooks : Hook_Vector; Index : Positive) return Hook_Summary is
      E : constant Hook_Entry := Hook_Vectors.Element (Hooks.Items, Index);
   begin
      return (Hook_Point => E.Hook_Point, Priority => E.Priority, Command_Id => E.Command_Id);
   end Hook_Summary_At;

   --  Insert Entry_Obj keeping the vector sorted by:
   --  1. Priority (ascending, lower = runs first)
   --  2. Global before per-command at same priority
   --  3. Registration order (stable insertion for ties)
   --  The vector has no capacity precondition here; every caller checks
   --  Max_Hooks_Per_Point / Max_Total_Hooks before calling.
   procedure Insert_Hook_Entry (Hooks : in out Hook_Vector; Entry_Obj : Hook_Entry) is
      Insert_Pos : Positive := Hook_Total_Count (Hooks) + 1;
   begin
      --  Scan for the first element that should come AFTER our new entry
      for I in 1 .. Hook_Total_Count (Hooks) loop
         declare
            Existing : constant Hook_Entry := Hook_Vectors.Element (Hooks.Items, I);
         begin
            if Entry_Obj.Priority < Existing.Priority then
               --  New hook has lower priority number (runs earlier)
               Insert_Pos := I;
               exit;
            elsif Entry_Obj.Priority = Existing.Priority then
               --  Same priority: global (No_Command) before per-command
               if Entry_Obj.Command_Id = Cmd.No_Command and then Existing.Command_Id /= Cmd.No_Command then
                  Insert_Pos := I;
                  exit;
               end if;
            --  Otherwise keep registration order (insert after same-tier)
            end if;
         end;
      end loop;

      if Insert_Pos > Hook_Total_Count (Hooks) then
         Hook_Vectors.Append (Hooks.Items, Entry_Obj);
      else
         Hook_Vectors.Insert (Hooks.Items, Insert_Pos, Entry_Obj);
      end if;
   end Insert_Hook_Entry;

   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-007)
   procedure Register_Hook_In_Vector
     (Hooks      : in out Hook_Vector;
      Hook_Point : Hook_Point_Name;
      Hook       : Hook_Procedure;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural := 100)
   is
      Entry_Obj : constant Hook_Entry :=
        (Kind       => Named_Hook,
         Hook       => Hook_Handle.Callbacks.To_Handle (Hook),
         Command_Id => Command_Id,
         Priority   => Priority,
         Hook_Point => Hook_Point);
   begin
      Insert_Hook_Entry (Hooks, Entry_Obj);
   end Register_Hook_In_Vector;

   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-006) @relation(FUNC-HOOK-007)
   procedure Register_Global_Hook_In_Vector
     (Hooks : in out Hook_Vector; Hook_Point : Hook_Point_Name; Hook : Hook_Procedure; Priority : Natural := 100) is
   begin
      Register_Hook_In_Vector (Hooks, Hook_Point, Hook, Cmd.No_Command, Priority);
   end Register_Global_Hook_In_Vector;

   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-007)
   procedure Register_Legacy_Pre_Hook_In_Vector
     (Hooks      : in out Hook_Vector;
      Hook       : Legacy_Pre_Run_Hook;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural := 100)
   is
      Entry_Obj : constant Hook_Entry :=
        (Kind       => Legacy_Pre_Hook,
         Legacy_Pre => Legacy_Pre_Hook_Handle.Callbacks.To_Handle (Hook),
         Command_Id => Command_Id,
         Priority   => Priority,
         Hook_Point => On_Pre_Handler);
   begin
      Insert_Hook_Entry (Hooks, Entry_Obj);
   end Register_Legacy_Pre_Hook_In_Vector;

   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-007)
   procedure Register_Legacy_Post_Hook_In_Vector
     (Hooks      : in out Hook_Vector;
      Hook       : Legacy_Post_Run_Hook;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural := 100)
   is
      Entry_Obj : constant Hook_Entry :=
        (Kind        => Legacy_Post_Hook,
         Legacy_Post => Legacy_Post_Hook_Handle.Callbacks.To_Handle (Hook),
         Command_Id  => Command_Id,
         Priority    => Priority,
         Hook_Point  => On_Post_Handler);
   begin
      Insert_Hook_Entry (Hooks, Entry_Obj);
   end Register_Legacy_Post_Hook_In_Vector;

   ---------------------------------------------------------------------------
   --  Hook Execution
   ---------------------------------------------------------------------------

   --  Invoke one registry entry (SPARK_Mode Off: it calls user code through
   --  the handle dispatch, boundary B-CB-1).  A named entry calls its hook.
   --  A legacy entry keeps the legacy procedure profile and stop rule: a pre
   --  hook that sets an error or requests an exit stops the point (the
   --  execution engine classifies the already-set state), and a post hook
   --  always continues (legacy post hooks run every entry).
   --
   --  Raised is True when the hook propagated an exception, caught at the
   --  dispatch boundary; then Result is Hook_Error and the name and message
   --  are returned for the callback-error diagnostic (ADR-0042, § 3).
   procedure Invoke_Hook_Entry
     (E                 : Hook_Entry;
      Context           : in out Ctx.Execution_Context;
      Hook_Ctx          : in out Hook_Context;
      Result            : out Hook_Result;
      Raised            : out Boolean;
      Exception_Name    : out Aclida.UTF_8_Storage.Stored_String;
      Exception_Message : out Aclida.UTF_8_Storage.Stored_String)
   with SPARK_Mode => Off
   is
      Status           : Hook_Handle.Invocation_Status;
      Legacy_Raised    : Boolean;
      --  The hook flag of the caller, restored after the hook (see In_Hook).
      In_Hook_Before   : constant Boolean := Context.State.In_Hook;
      --  The run's outcome (phase, error, exit code) before the hook ran: a
      --  hook that raises has its effects on it discarded (llr_3_hooks.18).
      Outcome_Before   : constant Ctx.Execution_State := Context.State;
      Reported_Before  : constant Aclida.CLI.Diagnostics.Diagnostic_List := Aclida.CLI.Diagnostics.Reported;
      --  The translator guard is rolled back with the reported list (T3-11, ADR-0042 3.4).
      Guard_Before     : constant Boolean := Aclida.CLI.Translator_Failure.Translator_Disabled;
      --  Raw texts of each callback package: one private Callback_Text type per package (A-U5d-1).
      Raw_Pre_Name     : Legacy_Pre_Hook_Handle.Callbacks.Callback_Text;
      Raw_Pre_Message  : Legacy_Pre_Hook_Handle.Callbacks.Callback_Text;
      Raw_Post_Name    : Legacy_Post_Hook_Handle.Callbacks.Callback_Text;
      Raw_Post_Message : Legacy_Post_Hook_Handle.Callbacks.Callback_Text;
      Raw_Hook_Name    : Hook_Handle.Callbacks.Callback_Text;
      Raw_Hook_Message : Hook_Handle.Callbacks.Callback_Text;
   begin
      Raised := False;
      --  A hook cannot change the exit code once a failure is recorded (human decision 2026-11-07).
      Context.State.In_Hook := True;
      Result := Hook_Continue;

      case E.Kind is
         when Legacy_Pre_Hook  =>
            Legacy_Pre_Hook_Handle.Callbacks.Run (E.Legacy_Pre, Context, Legacy_Raised, Raw_Pre_Name, Raw_Pre_Message);
            Exception_Name := Aclida.UTF_8_Storage.To_Stored (Legacy_Pre_Hook_Handle.Callbacks.Value (Raw_Pre_Name));
            Exception_Message :=
              Aclida.UTF_8_Storage.To_Stored (Legacy_Pre_Hook_Handle.Callbacks.Value (Raw_Pre_Message));
            if Legacy_Raised then
               Raised := True;
               Result := Hook_Error;
            elsif Ctx.Has_Error (Context) or else Ctx.Should_Exit (Context) then
               Result := Hook_Short_Circuit;
            end if;

         when Legacy_Post_Hook =>
            Legacy_Post_Hook_Handle.Callbacks.Run
              (E.Legacy_Post, Context, Legacy_Raised, Raw_Post_Name, Raw_Post_Message);
            Exception_Name := Aclida.UTF_8_Storage.To_Stored (Legacy_Post_Hook_Handle.Callbacks.Value (Raw_Post_Name));
            Exception_Message :=
              Aclida.UTF_8_Storage.To_Stored (Legacy_Post_Hook_Handle.Callbacks.Value (Raw_Post_Message));
            if Legacy_Raised then
               Raised := True;
               Result := Hook_Error;
            end if;

         when Named_Hook       =>
            Hook_Handle.Callbacks.Invoke (E.Hook, Context, Hook_Ctx, Result, Status, Raw_Hook_Name, Raw_Hook_Message);
            Exception_Name := Aclida.UTF_8_Storage.To_Stored (Hook_Handle.Callbacks.Value (Raw_Hook_Name));
            Exception_Message := Aclida.UTF_8_Storage.To_Stored (Hook_Handle.Callbacks.Value (Raw_Hook_Message));
            Raised := Status = Hook_Handle.Raised;
      end case;

      if Raised then
         Context.State := Outcome_Before;
         Aclida.CLI.Recording.Restore (Reported_Before);
         Aclida.CLI.Translator_Failure.Set_Translator_Disabled (Guard_Before);
      end if;
      Context.State.In_Hook := In_Hook_Before;
   end Invoke_Hook_Entry;

   --  Mixed-case name of a point, for the generic rejection diagnostic.
   --  @relation(FUNC-HOOK-003)
   function Hook_Point_Name_Text (Point : Hook_Point_Name) return String is
   begin
      case Point is
         when On_Initialize         =>
            return "On_Initialize";

         when On_Pre_Parse          =>
            return "On_Pre_Parse";

         when On_Post_Parse         =>
            return "On_Post_Parse";

         when On_Validation_Success =>
            return "On_Validation_Success";

         when On_Validation_Failure =>
            return "On_Validation_Failure";

         when On_Command_Not_Found  =>
            return "On_Command_Not_Found";

         when On_Parse_Error        =>
            return "On_Parse_Error";

         when On_Pre_Handler        =>
            return "On_Pre_Handler";

         when On_Post_Handler       =>
            return "On_Post_Handler";

         when On_Finalize           =>
            return "On_Finalize";
      end case;
   end Hook_Point_Name_Text;

   --  Diagnostic for a rejection whose hook set no message: a generic one
   --  naming the point.  SPARK_Mode Off: it consults the translation seam.
   function Default_Hook_Error_Message (Point : Hook_Point_Name) return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => Off;

   function Default_Hook_Error_Message (Point : Hook_Point_Name) return Aclida.UTF_8.UTF_8_String with SPARK_Mode => Off
   is
      Point_Name : constant String := Hook_Point_Name_Text (Point);
   begin
      return
        I18n_Calls.Tr_Template
          (Msgid   => "a hook stopped the run at {0}",
           Ctxt    => "error",
           Params  => [1 => I18n_Calls.To_Param (Point_Name)],
           Default => "a hook stopped the run at " & Point_Name);
   end Default_Hook_Error_Message;

   --  Message of a hook that propagated an exception (ADR-0042, § 3): the
   --  point, the exception name and its message.  The caller reports it as
   --  the callback-error internal error with exit code 3.  SPARK_Mode Off: it
   --  goes through the translation seam.
   function Raised_Hook_Message
     (Point : Hook_Point_Name; Exception_Name, Exception_Message : Aclida.UTF_8.UTF_8_String)
      return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => Off;

   function Raised_Hook_Message
     (Point : Hook_Point_Name; Exception_Name, Exception_Message : Aclida.UTF_8.UTF_8_String)
      return Aclida.UTF_8.UTF_8_String
   with SPARK_Mode => Off
   is
      Point_Name : constant String := Hook_Point_Name_Text (Point);
   begin
      return
        I18n_Calls.Tr_Template
          (Msgid   => "the hook at {0} raised the exception '{1}': {2}",
           Ctxt    => "error",
           Params  =>
             [1 => I18n_Calls.To_Param (Point_Name),
              2 => I18n_Calls.To_Param (Exception_Name),
              3 => I18n_Calls.To_Param (Aclida.CLI.I18n.Call_Sites.Opaque (Exception_Message))],
           Default =>
             "the hook at " & Point_Name & " raised the exception '" & Exception_Name & "': " & Exception_Message);
   end Raised_Hook_Message;

   --  The text of a rejection or a short-circuit at a point (review of c51982c, point 2): the message the hook
   --  supplied during its own invocation (it wrote an error, which moved the write count), else the default text of
   --  the point. A message of an earlier hook or of the run is never reported as this hook's.
   function Rejection_Text
     (Context : Ctx.Execution_Context; Writes_Before : Ctx.Write_Count; Hook_Point : Hook_Point_Name)
      return Aclida.UTF_8.UTF_8_String is
   begin
      if Ctx.Error_Write_Count (Context) /= Writes_Before and then Ctx.Get_Last_Error_Message (Context)'Length > 0 then
         return Ctx.Get_Last_Error_Message (Context);
      end if;
      return Default_Hook_Error_Message (Hook_Point);
   end Rejection_Text;

   procedure Execute_Hooks_At_Point
     (Hooks      : Hook_Vector;
      Hook_Point : Hook_Point_Name;
      Command_Id : Cmd.Command_Id;
      Context    : in out Ctx.Execution_Context;
      Outcome    : out Hook_Outcome;
      Error_Msg  : out Callback_Text;
      Scope      : Hook_Scope := All_Scopes)
   is
      Category : constant Hook_Point_Category := Hook_Point_Descriptors (Hook_Point).Category;
   begin
      Outcome := Outcome_Continue;
      Error_Msg := Empty_Text;

      --  One Hook_Context for the whole point, shared by every hook, and
      --  discarded when the point completes (llr_3_hooks.5).
      declare
         Hook_Ctx      : Hook_Context := Hook_Context_Vectors.Empty_Vector (Max_Hook_Context_Entries);
         Result        : Hook_Result;
         Raised        : Boolean;
         Exc_Name      : Aclida.UTF_8_Storage.Stored_String;
         Exc_Msg       : Aclida.UTF_8_Storage.Stored_String;
         --  Whether a failure was recorded before this hook ran (first failure wins).
         Failed_Before : Boolean;
         --  The error write count before this hook ran (see Rejection_Text).
         Writes_Before : Ctx.Write_Count;
      begin
         for I in 1 .. Hook_Total_Count (Hooks) loop
            declare
               E : constant Hook_Entry := Hook_Vectors.Element (Hooks.Items, I);
            begin
               --  Filter by point and command scope
               if E.Hook_Point /= Hook_Point then
                  goto Continue;
               end if;

               if Scope = All_Scopes then
                  if E.Command_Id /= Cmd.No_Command and then E.Command_Id /= Cmd.Command_Id_Extended (Command_Id) then
                     goto Continue;
                  end if;
               else
                  if E.Command_Id /= Cmd.Command_Id_Extended (Command_Id) then
                     goto Continue;
                  end if;
               end if;

               Failed_Before := Ctx.Has_Failure (Context);
               Writes_Before := Ctx.Error_Write_Count (Context);
               Invoke_Hook_Entry (E, Context, Hook_Ctx, Result, Raised, Exc_Name, Exc_Msg);

               --  A raised exception ends the point at once, whatever the
               --  category: it is an internal error, never a rejection and
               --  never a normal Hook_Error path (ADR-0042, § 3).
               if Raised then
                  Outcome := Outcome_Callback_Raised;
                  Error_Msg :=
                    Text_Of
                      (Raised_Hook_Message
                         (Hook_Point, Aclida.UTF_8_Storage.Value (Exc_Name), Aclida.UTF_8_Storage.Value (Exc_Msg)));
                  return;
               end if;

               --  Apply category-specific short-circuit logic
               case Category is
                  when Lifecycle         =>
                     --  Stop on Hook_Error or Hook_Short_Circuit. A rejection after a
                     --  failure already recorded does not replace it (first failure wins).
                     if Result = Hook_Error then
                        if Failed_Before then
                           Outcome := Outcome_Rejected_After_Failure;
                           --  The rejection's text is reported once, after the recorded failure.
                           Ctx.Append_Failure_Text
                             (Context,
                              String_Types.To_String_Type (Rejection_Text (Context, Writes_Before, Hook_Point)));
                        else
                           Outcome := Outcome_Error;
                        end if;
                        Error_Msg := Text_Of (Rejection_Text (Context, Writes_Before, Hook_Point));
                        return;
                     elsif Result = Hook_Short_Circuit then
                        --  A terminating Short_Circuit always carries a
                        --  diagnostic: the hook's context error message when
                        --  it set one, else the generic point message
                        --  (Q11-a, llr_3_hooks.4/.14).
                        Outcome := Outcome_Short_Circuit;
                        Error_Msg := Text_Of (Rejection_Text (Context, Writes_Before, Hook_Point));
                        return;
                     end if;

                  when Event | Finalizer =>
                     --  Run all hooks regardless of result.  Record the
                     --  first Error but continue executing (an Event or
                     --  finalizer Error never rejects the run; the caller
                     --  reports it as a warning, llr_3_hooks.12).
                     if Result = Hook_Error and then Outcome = Outcome_Continue then
                        Outcome := Outcome_Error;
                        Error_Msg := Text_Of (Rejection_Text (Context, Writes_Before, Hook_Point));
                     end if;

                  when Guaranteed        =>
                     --  Stop only on Hook_Error; Short_Circuit = Continue
                     if Result = Hook_Error then
                        Outcome := Outcome_Error;
                        Error_Msg := Text_Of (Rejection_Text (Context, Writes_Before, Hook_Point));
                        return;
                     end if;
               end case;

               <<Continue>>
            end;
         end loop;
      end;
   end Execute_Hooks_At_Point;

   ---------------------------------------------------------------------------
   --  Introspection
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HOOK-007)
   function Hook_Count_In_Vector (Hooks : Hook_Vector; Hook_Point : Hook_Point_Name) return Natural is
      Count : Natural := 0;
   begin
      for I in 1 .. Hook_Total_Count (Hooks) loop
         if Hook_Vectors.Element (Hooks.Items, I).Hook_Point = Hook_Point then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Hook_Count_In_Vector;

   --  @relation(FUNC-HOOK-007)
   function Is_Global_Hook_Registered_In_Vector
     (Hooks : Hook_Vector; Hook_Point : Hook_Point_Name; Hook : Hook_Procedure) return Boolean
   is
      Handle : constant Hook_Handle.Handle := Hook_Handle.Callbacks.To_Handle (Hook);
   begin
      for I in 1 .. Hook_Total_Count (Hooks) loop
         declare
            E : Hook_Entry renames Hook_Vectors.Element (Hooks.Items, I);
         begin
            if E.Kind = Named_Hook
              and then E.Hook_Point = Hook_Point
              and then E.Command_Id = Cmd.No_Command
              and then E.Hook = Handle
            then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Is_Global_Hook_Registered_In_Vector;

end Aclida.CLI.Hooks;
