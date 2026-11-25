-------------------------------------------------------------------------------
--  Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks - Legacy post-run hook dispatch
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks
--
--  Purpose: Turn a legacy Post_Run_Hook (Foo'Access) into a Handle, and call
--  the hook behind a Handle. A hook that raises is reported as Raised, never
--  as a hook rejection (ADR-0042, § 3).
--
--  Design Notes:
--    Same boundary as Aclida.CLI.Hook_Handle.Callbacks: the spec is SPARK_Mode
--    On, the body of Run is SPARK_Mode Off (boundary B-CB-1,
--    docs/proof/boundaries.md).
--
--  External Effects: Whatever the registered hook does.
--  Thread Safety:    Pure dispatch; no shared state of its own.
--  SPARK Status:     Spec analysed; the body of Run is SPARK_Mode Off.

with Aclida.CLI.Context;
with Aclida.CLI.User_Code;
with String_Types;

package Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks
  with SPARK_Mode
is

   --  The legacy post hook type users pass as Foo'Access. not null: a null
   --  hook is not a hook, so To_Handle never yields No_Handle.
   type Legacy_Post_Run_Hook is not null access procedure (Context : in out Aclida.CLI.Context.Execution_Context);

   --  Turn a legacy post hook into the handle a registry entry stores.
   --  Trusted contract of boundary B-CB-1 (docs/proof/boundaries.md): the body
   --  is SPARK_Mode Off; checked at run time under -gnata.
   function To_Handle (Hook : Legacy_Post_Run_Hook) return Legacy_Post_Hook_Handle.Handle
   with Post => not Legacy_Post_Hook_Handle.Is_Null (To_Handle'Result);

   --  Call the hook behind Item with Context. Item must not be No_Handle. An
   --  exception raised by the hook is caught: Raised is True, and
   --  Exception_Name and Exception_Message carry its name and message. For a
   --  hook that returns, Raised is False and both strings are empty.
   procedure Run
     (Item              : Legacy_Post_Hook_Handle.Handle;
      Context           : in out Aclida.CLI.Context.Execution_Context;
      Raised            : out Boolean;
      Exception_Name    : out String_Types.String_Type;
      Exception_Message : out String_Types.String_Type)
   with Pre => not Legacy_Post_Hook_Handle.Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World);

end Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks;
