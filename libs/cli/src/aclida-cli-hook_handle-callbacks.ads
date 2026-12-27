-------------------------------------------------------------------------------
--  Aclida.CLI.Hook_Handle.Callbacks - Named hook registration and dispatch
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Hook_Handle.Callbacks
--
--  Purpose: Turn a user hook procedure (Foo'Access) into a Handle, and call
--  the hook behind a Handle. A hook that raises is reported as the Raised
--  status, never as a Hook_Error result (ADR-0042, § 3).
--
--  Design Notes:
--    The spec is SPARK_Mode On, so SPARK callers can name Invoke. Only the
--    body of Invoke is SPARK_Mode Off: the dispatch is outside the proof. This
--    is boundary B-CB-1 (docs/proof/boundaries.md, ADR-0042).
--
--    Invoke is a procedure, not a function: a SPARK function cannot have an
--    In_Out global, and the call invokes user code. Its contract declares
--    Global => (In_Out => Aclida.CLI.User_Code.World).
--
--    Trusted, not proved (boundary B-CB-1, docs/proof/boundaries.md,
--    ADR-0042): hooks affect only their parameters and World. World excludes
--    library state; the hook's effects are not checked.
--
--  External Effects: Whatever the registered hook does.
--  Thread Safety:    Pure dispatch; no shared state of its own.
--  SPARK Status:     Spec analysed; the body of Invoke is SPARK_Mode Off.

with Aclida.CLI.Context;
with Aclida.CLI.Hook_Types;
with Aclida.CLI.User_Code;
with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Hook_Handle.Callbacks
  with SPARK_Mode
is

   --  The hook type users pass as Foo'Access. not null: a null hook is not a
   --  hook, so To_Handle never yields No_Handle.
   type Hook_Procedure is
     not null access procedure
       (Context  : in out Aclida.CLI.Context.Execution_Context;
        Hook_Ctx : in out Aclida.CLI.Hook_Types.Hook_Context;
        Result   : out Aclida.CLI.Hook_Types.Hook_Result);

   --  Callback_Text - Text returned by a hook call (ADR-0045 A9). Its full
   --  view is one Stored_String. There is no public constructor: Invoke fills
   --  it, and Value reads it.
   type Callback_Text is private;

   --  The UTF-8 text of Item, a copy of its octets.
   function Value (Item : Callback_Text) return Aclida.UTF_8.UTF_8_String
   with Global => null;

   --  Turn a hook into the handle a registry entry stores.
   --  Trusted contract of boundary B-CB-1 (docs/proof/boundaries.md): the body
   --  is SPARK_Mode Off; checked at run time under -gnata.
   function To_Handle (Hook : Hook_Procedure) return Hook_Handle.Handle
   with Post => not Hook_Handle.Is_Null (To_Handle'Result);

   --  Call the hook behind Item. Item must not be No_Handle (the caller checks
   --  it). Status is Returned and Result holds the hook's value, or Status is
   --  Raised: the hook propagated an exception, Result is Hook_Error, and
   --  Exception_Name and Exception_Message carry its name and message. For
   --  Returned both strings are empty.
   procedure Invoke
     (Item              : Hook_Handle.Handle;
      Context           : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx          : in out Aclida.CLI.Hook_Types.Hook_Context;
      Result            : out Aclida.CLI.Hook_Types.Hook_Result;
      Status            : out Invocation_Status;
      Exception_Name    : out Callback_Text;
      Exception_Message : out Callback_Text)
   with Pre => not Hook_Handle.Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

private

   type Callback_Text is record
      Stored : Aclida.UTF_8_Storage.Stored_String;
   end record;

end Aclida.CLI.Hook_Handle.Callbacks;
