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

with String_Types; use String_Types;

package body Aclida.CLI.Hooks is

   ---------------------------------------------------------------------------
   --  Hook_Vector Operations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-007)
   --  Register a hook in the vector, maintaining sorted order by:
   --  1. Priority (ascending, lower = runs first)
   --  2. Global before per-command at same priority
   --  3. Registration order (stable insertion for ties)
   procedure Register_Hook_In_Vector
     (Hooks      : in out Hook_Vector;
      Hook_Point : Hook_Point_Name;
      Hook       : Hook_Procedure;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural := 100)
   is
      Entry_Obj  : constant Hook_Entry :=
        (Hook => Hook, Command_Id => Command_Id, Priority => Priority, Hook_Point => Hook_Point);
      --  Find insertion index to keep vector sorted by:
      --  (Priority ASC, Is_Global, Registration_Order ASC)
      Insert_Pos : Positive := Natural (Hook_Vectors.Length (Hooks)) + 1;
   begin
      --  Scan for the first element that should come AFTER our new entry
      for I in 1 .. Natural (Hook_Vectors.Length (Hooks)) loop
         declare
            Existing : constant Hook_Entry := Hook_Vectors.Element (Hooks, I);
         begin
            if Priority < Existing.Priority then
               --  New hook has lower priority number (runs earlier)
               Insert_Pos := I;
               exit;
            elsif Priority = Existing.Priority then
               --  Same priority: global (No_Command) before per-command
               if Command_Id = Cmd.No_Command and then Existing.Command_Id /= Cmd.No_Command then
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
   end Register_Hook_In_Vector;

   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-006) @relation(FUNC-HOOK-007)
   procedure Register_Global_Hook_In_Vector
     (Hooks : in out Hook_Vector; Hook_Point : Hook_Point_Name; Hook : Hook_Procedure; Priority : Natural := 100) is
   begin
      Register_Hook_In_Vector (Hooks, Hook_Point, Hook, Cmd.No_Command, Priority);
   end Register_Global_Hook_In_Vector;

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
   procedure Execute_Hooks_At_Point
     (Hooks      : Hook_Vector;
      Hook_Point : Hook_Point_Name;
      Command_Id : Cmd.Command_Id;
      Context    : in out Ctx.Execution_Context;
      Aborted    : out Boolean;
      Error_Msg  : out String_Type)
   is
      Category : constant Hook_Point_Category := Hook_Point_Descriptors (Hook_Point).Category;
   begin
      Aborted := False;
      Error_Msg := Empty_String;

      for I in 1 .. Natural (Hook_Vectors.Length (Hooks)) loop
         declare
            E : constant Hook_Entry := Hook_Vectors.Element (Hooks, I);
         begin
            --  Filter: only hooks at this Hook_Point that are global or
            --  match the resolved command
            if E.Hook_Point /= Hook_Point then
               goto Continue;
            end if;

            if E.Command_Id /= Cmd.No_Command and then E.Command_Id /= Cmd.Command_Id_Extended (Command_Id) then
               goto Continue;
            end if;

            --  Invoke the hook
            declare
               Hook_Ctx : Hook_Context := Hook_Context_Vectors.Empty_Vector (Max_Hook_Context_Entries);
               Result   : Hook_Result;
            begin
               Invoke_Hook_Internal (E.Hook, Context, Hook_Ctx, Result);

               --  Apply category-specific short-circuit logic
               case Category is
                  when Lifecycle  =>
                     --  Stop on Hook_Error or Hook_Short_Circuit
                     if Result = Hook_Error then
                        Aborted := True;
                        Error_Msg := To_String_Type (Ctx.Get_Error_Message (Context));
                        return;
                     elsif Result = Hook_Short_Circuit then
                        Aborted := True;
                        return;
                     end if;

                  when Event      =>
                     --  Run all hooks regardless of result.
                     --  Record first error but continue executing.
                     if Result = Hook_Error and then not Aborted then
                        Aborted := True;
                        Error_Msg := To_String_Type (Ctx.Get_Error_Message (Context));
                     end if;

                  when Guaranteed =>
                     --  Stop only on Hook_Error; Short_Circuit = Continue
                     if Result = Hook_Error then
                        Aborted := True;
                        Error_Msg := To_String_Type (Ctx.Get_Error_Message (Context));
                        return;
                     end if;
                  --  Hook_Short_Circuit is treated as Hook_Continue
               end case;
            end;

            <<Continue>>
         end;
      end loop;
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
            if E.Hook_Point = Hook_Point and then E.Command_Id = Cmd.No_Command and then E.Hook = Hook then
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
