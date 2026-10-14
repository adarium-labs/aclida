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

with Aclida.CLI.I18n.Call_Sites;

package body Aclida.CLI.Hooks is

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   ---------------------------------------------------------------------------
   --  Hook_Vector Operations
   ---------------------------------------------------------------------------

   --  Insert Entry_Obj keeping the vector sorted by:
   --  1. Priority (ascending, lower = runs first)
   --  2. Global before per-command at same priority
   --  3. Registration order (stable insertion for ties)
   --  The vector has no capacity precondition here; every caller checks
   --  Max_Hooks_Per_Point / Max_Total_Hooks before calling.
   procedure Insert_Hook_Entry (Hooks : in out Hook_Vector; Entry_Obj : Hook_Entry) is
      Insert_Pos : Positive := Natural (Hook_Vectors.Length (Hooks)) + 1;
   begin
      --  Scan for the first element that should come AFTER our new entry
      for I in 1 .. Natural (Hook_Vectors.Length (Hooks)) loop
         declare
            Existing : constant Hook_Entry := Hook_Vectors.Element (Hooks, I);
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

      if Insert_Pos > Natural (Hook_Vectors.Length (Hooks)) then
         Hook_Vectors.Append (Hooks, Entry_Obj);
      else
         Hook_Vectors.Insert (Hooks, Insert_Pos, Entry_Obj);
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
        (Hook        => Hook,
         Legacy_Pre  => null,
         Legacy_Post => null,
         Command_Id  => Command_Id,
         Priority    => Priority,
         Hook_Point  => Hook_Point);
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
        (Hook        => null,
         Legacy_Pre  => Hook,
         Legacy_Post => null,
         Command_Id  => Command_Id,
         Priority    => Priority,
         Hook_Point  => On_Pre_Handler);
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
        (Hook        => null,
         Legacy_Pre  => null,
         Legacy_Post => Hook,
         Command_Id  => Command_Id,
         Priority    => Priority,
         Hook_Point  => On_Post_Handler);
   begin
      Insert_Hook_Entry (Hooks, Entry_Obj);
   end Register_Legacy_Post_Hook_In_Vector;

   ---------------------------------------------------------------------------
   --  Hook Execution
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HOOK-001) @relation(FUNC-HOOK-002) @relation(FUNC-HOOK-004)
   --  @relation(FUNC-HOOK-007)
   --  Execute hooks registered at the given named point for the specified
   --  command. The vector is already sorted by (priority, global-first,
   --  registration-order), so we iterate and filter by Hook_Point + Command.
   --  Category-specific short-circuit logic is applied:
   --    - Lifecycle: stop on Hook_Error or Hook_Short_Circuit
   --    - Event: run all hooks regardless of individual result
   --    - Guaranteed: stop only on Hook_Error; Short_Circuit = Continue
   --    - Finalizer: run all hooks regardless of individual result
   --  Invoke one registry entry.  A named entry calls its hook.  A legacy
   --  entry keeps the legacy procedure profile and stop rule: a pre hook
   --  that sets an error or requests an exit stops the point (the execution
   --  engine classifies the already-set state), and a post hook always
   --  continues (legacy post hooks run every entry).
   procedure Invoke_Hook_Entry
     (E : Hook_Entry; Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hook_Context; Result : out Hook_Result)
   with SPARK_Mode => Off
   is
   begin
      if E.Legacy_Pre /= null then
         E.Legacy_Pre (Context);
         if Ctx.Has_Error (Context) or else Ctx.Should_Exit (Context) then
            Result := Hook_Short_Circuit;
         else
            Result := Hook_Continue;
         end if;
      elsif E.Legacy_Post /= null then
         E.Legacy_Post (Context);
         Result := Hook_Continue;
      else
         Invoke_Hook_Internal (E.Hook, Context, Hook_Ctx, Result);
      end if;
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
   --  naming the point.  SPARK_Mode Off: it builds an unbounded String_Type
   --  through the anystrings seam and consults the translation seam.
   function Default_Hook_Error_Message (Point : Hook_Point_Name) return String_Type
   with SPARK_Mode => Off;

   function Default_Hook_Error_Message (Point : Hook_Point_Name) return String_Type is
      Point_Name : constant String_Type := To_String_Type (Hook_Point_Name_Text (Point));
   begin
      return
        I18n_Calls.Tr_Template
          (Msgid   => "a hook stopped the run at {0}",
           Ctxt    => "error",
           Params  => [1 => Point_Name],
           Default => To_String_Type ("a hook stopped the run at ") & Point_Name);
   end Default_Hook_Error_Message;

   procedure Execute_Hooks_At_Point
     (Hooks      : Hook_Vector;
      Hook_Point : Hook_Point_Name;
      Command_Id : Cmd.Command_Id;
      Context    : in out Ctx.Execution_Context;
      Outcome    : out Hook_Outcome;
      Error_Msg  : out String_Type;
      Scope      : Hook_Scope := All_Scopes)
   is
      Category : constant Hook_Point_Category := Hook_Point_Descriptors (Hook_Point).Category;
   begin
      Outcome := Outcome_Continue;
      Error_Msg := Empty_String;

      --  One Hook_Context for the whole point, shared by every hook, and
      --  discarded when the point completes (llr_3_hooks.5).
      declare
         Hook_Ctx : Hook_Context := Hook_Context_Vectors.Empty_Vector (Max_Hook_Context_Entries);
         Result   : Hook_Result;
      begin
         for I in 1 .. Natural (Hook_Vectors.Length (Hooks)) loop
            declare
               E : constant Hook_Entry := Hook_Vectors.Element (Hooks, I);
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

               if E.Legacy_Pre = null and then E.Legacy_Post = null and then E.Hook = null then
                  goto Continue;
               end if;

               Invoke_Hook_Entry (E, Context, Hook_Ctx, Result);

               --  Apply category-specific short-circuit logic
               case Category is
                  when Lifecycle         =>
                     --  Stop on Hook_Error or Hook_Short_Circuit
                     if Result = Hook_Error then
                        Outcome := Outcome_Error;
                        Error_Msg := Ctx.Get_Error_Message (Context);
                        if Length (Error_Msg) = 0 then
                           Error_Msg := Default_Hook_Error_Message (Hook_Point);
                        end if;
                        return;
                     elsif Result = Hook_Short_Circuit then
                        --  A terminating Short_Circuit always carries a
                        --  diagnostic: the hook's context error message when
                        --  it set one, else the generic point message
                        --  (Q11-a, llr_3_hooks.4/.14).
                        Outcome := Outcome_Short_Circuit;
                        Error_Msg := Ctx.Get_Error_Message (Context);
                        if Length (Error_Msg) = 0 then
                           Error_Msg := Default_Hook_Error_Message (Hook_Point);
                        end if;
                        return;
                     end if;

                  when Event | Finalizer =>
                     --  Run all hooks regardless of result.  Record the
                     --  first Error but continue executing (an Event or
                     --  finalizer Error never rejects the run; the caller
                     --  reports it as a warning, llr_3_hooks.12).
                     if Result = Hook_Error and then Outcome = Outcome_Continue then
                        Outcome := Outcome_Error;
                        Error_Msg := Ctx.Get_Error_Message (Context);
                        if Length (Error_Msg) = 0 then
                           Error_Msg := Default_Hook_Error_Message (Hook_Point);
                        end if;
                     end if;

                  when Guaranteed        =>
                     --  Stop only on Hook_Error; Short_Circuit = Continue
                     if Result = Hook_Error then
                        Outcome := Outcome_Error;
                        Error_Msg := Ctx.Get_Error_Message (Context);
                        if Length (Error_Msg) = 0 then
                           Error_Msg := Default_Hook_Error_Message (Hook_Point);
                        end if;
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
      for I in 1 .. Natural (Hook_Vectors.Length (Hooks)) loop
         if Hook_Vectors.Element (Hooks, I).Hook_Point = Hook_Point then
            Count := Count + 1;
         end if;
      end loop;
      return Count;
   end Hook_Count_In_Vector;

   --  @relation(FUNC-HOOK-007)
   function Is_Global_Hook_Registered_In_Vector
     (Hooks : Hook_Vector; Hook_Point : Hook_Point_Name; Hook : Hook_Procedure) return Boolean is
   begin
      for I in 1 .. Natural (Hook_Vectors.Length (Hooks)) loop
         declare
            E : Hook_Entry renames Hook_Vectors.Element (Hooks, I);
         begin
            if E.Hook_Point = Hook_Point
              and then E.Command_Id = Cmd.No_Command
              and then E.Hook /= null
              and then E.Hook = Hook
            then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Is_Global_Hook_Registered_In_Vector;

   ---------------------------------------------------------------------------
   --  Private: Hook Invocation (SPARK_Mode => Off)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HOOK-005)
   procedure Invoke_Hook_Internal
     (Hook     : Hook_Procedure;
      Context  : in out Ctx.Execution_Context;
      Hook_Ctx : in out Hook_Context;
      Result   : out Hook_Result) is
   begin
      Hook.all (Context, Hook_Ctx, Result);
   end Invoke_Hook_Internal;

end Aclida.CLI.Hooks;
