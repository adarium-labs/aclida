-------------------------------------------------------------------------------
--  Aclida_Predicate_Handle_Tests - Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Exceptions;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with String_Types;
with Aclida.CLI.Context;
with Aclida.CLI.Predicate_Handle;
with Aclida.CLI.Predicate_Handle.Callbacks;

package body Aclida_Predicate_Handle_Tests is

   package Ctx renames Aclida.CLI.Context;
   package Hdl renames Aclida.CLI.Predicate_Handle;
   package Cbk renames Aclida.CLI.Predicate_Handle.Callbacks;

   use type Hdl.Handle;
   use type Hdl.Predicate_Status;
   use type String_Types.String_Type;

   function Always_Satisfied (Context : Ctx.Execution_Context) return Boolean;
   function Never_Satisfied (Context : Ctx.Execution_Context) return Boolean;
   function Raising (Context : Ctx.Execution_Context) return Boolean;

   function Raising (Context : Ctx.Execution_Context) return Boolean is
      pragma Unreferenced (Context);
   begin
      return (raise Program_Error with "guard exploded");
   end Raising;

   function Always_Satisfied (Context : Ctx.Execution_Context) return Boolean is
      pragma Unreferenced (Context);
   begin
      return True;
   end Always_Satisfied;

   function Never_Satisfied (Context : Ctx.Execution_Context) return Boolean is
      pragma Unreferenced (Context);
   begin
      return False;
   end Never_Satisfied;

   type Handle_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Handle_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Handle_Test_Case);

   overriding
   function Name (T : Handle_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Prerequisite predicate handles (ADR-0042)");
   end Name;

   procedure Test_Handle_Calls_Its_Predicate (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_2_cmd_prerequisites.9
      pragma Unreferenced (T);
      Context     : Ctx.Execution_Context;
      Satisfied   : constant Hdl.Handle := Cbk.To_Handle (Always_Satisfied'Access);
      Unsatisfied : constant Hdl.Handle := Cbk.To_Handle (Never_Satisfied'Access);
      Status      : Hdl.Predicate_Status;
      Name        : String_Types.String_Type;
      Message     : String_Types.String_Type;
   begin
      Assert (not Hdl.Is_Null (Satisfied), "A handle made from a predicate should not be null");

      Cbk.Evaluate (Satisfied, Context, Status, Name, Message);
      Assert (Status = Hdl.Holds, "The handle should call the predicate that returns True");

      Cbk.Evaluate (Unsatisfied, Context, Status, Name, Message);
      Assert (Status = Hdl.Not_Holds, "The handle should call the predicate that returns False");
   end Test_Handle_Calls_Its_Predicate;

   procedure Test_No_Handle_Is_Null (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_2_cmd_prerequisites.9
      pragma Unreferenced (T);
   begin
      Assert (Hdl.Is_Null (Hdl.No_Handle), "No_Handle should be null");
   end Test_No_Handle_Is_Null;

   procedure Test_Same_Access_Gives_Equal_Handles (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_2_cmd_prerequisites.9
      pragma Unreferenced (T);
      First  : constant Hdl.Handle := Cbk.To_Handle (Always_Satisfied'Access);
      Second : constant Hdl.Handle := Cbk.To_Handle (Always_Satisfied'Access);
      Other  : constant Hdl.Handle := Cbk.To_Handle (Never_Satisfied'Access);
   begin
      Assert (First = Second, "Handles from the same predicate should be equal");
      Assert (First /= Other, "Handles from distinct predicates should not be equal");
   end Test_Same_Access_Gives_Equal_Handles;

   procedure Test_Raising_Handle_Reports_Raised (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_2_cmd_prerequisites.10
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context;
      Item    : constant Hdl.Handle := Cbk.To_Handle (Raising'Access);
      Status  : Hdl.Predicate_Status;
      Name    : String_Types.String_Type;
      Message : String_Types.String_Type;
   begin
      Cbk.Evaluate (Item, Context, Status, Name, Message);

      Assert (Status = Hdl.Raised, "A predicate that raises should be reported as Raised");
      Assert
        (Name = String_Types.To_String_Type (Ada.Exceptions.Exception_Name (Program_Error'Identity)),
         "Raised should carry the propagated exception name");
   end Test_Raising_Handle_Reports_Raised;

   overriding
   procedure Register_Tests (T : in out Handle_Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Raising_Handle_Reports_Raised'Access, "a raising predicate is reported as Raised");
      Register_Routine (T, Test_Handle_Calls_Its_Predicate'Access, "a handle calls the predicate it was made from");
      Register_Routine (T, Test_No_Handle_Is_Null'Access, "No_Handle is null");
      Register_Routine (T, Test_Same_Access_Gives_Equal_Handles'Access, "handles compare by their predicate");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Handle_Test_Case));
      return Result;
   end Suite;

end Aclida_Predicate_Handle_Tests;
