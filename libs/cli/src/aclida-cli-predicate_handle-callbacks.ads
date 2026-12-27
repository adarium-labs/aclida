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
--    The spec is SPARK_Mode On, so SPARK callers can name Evaluate. Only the
--    body of Evaluate is SPARK_Mode Off: the dispatch is outside the proof. This is boundary B-CB-1
--    (docs/proof/boundaries.md, ADR-0042).
--
--    Evaluate is a procedure, not a function: a SPARK function cannot have
--    an In_Out global, and the call invokes user code. Its contract
--    declares Global => (In_Out => Aclida.CLI.User_Code.World).
--
--    Trusted, not proved (boundary B-CB-1, docs/proof/boundaries.md,
--    ADR-0042): callbacks affect only their parameters and World. World
--    excludes library state; the callback's effects are not checked.
--
--  External Effects: Whatever the registered predicate does.
--  Thread Safety:    Pure dispatch; no shared state of its own.
--  SPARK Status:     Spec analysed; the body of Evaluate is SPARK_Mode Off.

with Aclida.CLI.Context;
with Aclida.CLI.User_Code;
with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Predicate_Handle.Callbacks
  with SPARK_Mode
is

   --  The predicate type users pass as Foo'Access. not null: a null predicate
   --  is not a predicate, so To_Handle never yields No_Handle.
   type Predicate_Function is not null access function (Context : Aclida.CLI.Context.Execution_Context) return Boolean;

   --  Turn a predicate into the handle a prerequisite record stores.
   function To_Handle (Predicate : Predicate_Function) return Predicate_Handle.Handle;

   --  Callback_Text - Text returned by a predicate call (ADR-0045 A9). Its full
   --  view is one Stored_String. There is no public constructor: Evaluate fills
   --  it, and Value reads it.
   type Callback_Text is private;

   --  The UTF-8 text of Item, a copy of its octets.
   function Value (Item : Callback_Text) return Aclida.UTF_8.UTF_8_String
   with Global => null;

   --  Call the predicate behind Item with Context. Item must not be
   --  No_Handle (the caller checks it). An exception raised by the predicate
   --  is caught: Status is Raised, Exception_Name and Exception_Message carry
   --  its name and message, and nothing else is reported. For Holds and
   --  Not_Holds both strings are empty.
   procedure Evaluate
     (Item              : Predicate_Handle.Handle;
      Context           : Aclida.CLI.Context.Execution_Context;
      Status            : out Predicate_Status;
      Exception_Name    : out Callback_Text;
      Exception_Message : out Callback_Text)
   with Pre => not Predicate_Handle.Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

private

   type Callback_Text is record
      Stored : Aclida.UTF_8_Storage.Stored_String;
   end record;

end Aclida.CLI.Predicate_Handle.Callbacks;
