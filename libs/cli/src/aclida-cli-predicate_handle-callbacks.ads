-------------------------------------------------------------------------------
--  Aclida.CLI.Predicate_Handle.Callbacks - Predicate registration and dispatch
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Predicate_Handle.Callbacks
--
--  Purpose: Turn a user predicate (Foo'Access) into a Handle, and call the
--  predicate behind a Handle. A predicate that raises is reported as the
--  Raised status, never as a plain "not satisfied" (ADR-0042).
--
--  Design Notes:
--    SPARK_Mode is Off: the profile of Predicate_Function and the dispatch in
--    Evaluate are outside the proof. This is boundary B-CB-1
--    (docs/proof/boundaries.md, ADR-0042).
--
--    Evaluate is a procedure, not a function: a SPARK function cannot have
--    an In_Out global, and the call invokes user code. Its contract
--    declares Global => (In_Out => Aclida.CLI.User_Code.World), a
--    conservative contract that holds for every user predicate.
--
--    Usage note (not a proof premise): a predicate should modify only its
--    parameters and return normally. The library does not check this; it is
--    stated so that predicate authors know what the contract assumes.
--
--  External Effects: Whatever the registered predicate does.
--  Thread Safety:    Pure dispatch; no shared state of its own.
--  SPARK Status:     Not analysed (SPARK_Mode Off).

with Aclida.CLI.User_Code;
with String_Types;
limited with Aclida.CLI.Context;

package Aclida.CLI.Predicate_Handle.Callbacks
  with SPARK_Mode => Off
is

   --  The predicate type users pass as Foo'Access. not null: a null predicate
   --  is not a predicate, so To_Handle never yields No_Handle.
   type Predicate_Function is not null access function (Context : Aclida.CLI.Context.Execution_Context) return Boolean;

   --  Outcome of one call. Raised means the predicate propagated an exception;
   --  the exception name and message are then reported by Evaluate.
   type Predicate_Status is (Holds, Not_Holds, Raised);

   --  Turn a predicate into the handle a prerequisite record stores.
   function To_Handle (Predicate : Predicate_Function) return Predicate_Handle.Handle;

   --  Call the predicate behind Item with Context. Item must not be
   --  No_Handle (the caller checks it). An exception raised by the predicate
   --  is caught: Status is Raised, Exception_Name and Exception_Message carry
   --  its name and message, and nothing else is reported. For Holds and
   --  Not_Holds both strings are empty.
   procedure Evaluate
     (Item              : Predicate_Handle.Handle;
      Context           : Aclida.CLI.Context.Execution_Context;
      Status            : out Predicate_Status;
      Exception_Name    : out String_Types.String_Type;
      Exception_Message : out String_Types.String_Type)
   with Pre => not Predicate_Handle.Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

end Aclida.CLI.Predicate_Handle.Callbacks;
