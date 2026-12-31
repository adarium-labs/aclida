-------------------------------------------------------------------------------
--  Aclida_Registry_Test_Support - Heap-owned command registry for test scopes
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Registry_Test_Support
--
--  Purpose: A command registry is large (KI-037: about 2.2 MB after the
--           reduction). Rule: a test never declares a registry as a local
--           object, since a registry-sized stack object is what overflowed the
--           main stack (historical, KI-037). It declares a Scoped_Registry, which
--           allocates the registry on the heap and frees it when the holder
--           leaves scope (also on an exception, for example a failed Assert).
--
--  Usage:
--    Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
--    Reg        : Aclida.CLI.Command.Command_Registry renames Reg_Holder.Ref.all;
--
--  Requirements Coverage: support package (no requirement of its own).
--
--  External Effects: Heap allocation and deallocation of one registry per holder.
--  Thread Safety: Not applicable (each holder is owned by one test).
--  SPARK Status: Not Applicable (test code).

with Ada.Finalization;

with Aclida.CLI.Command;

package Aclida_Registry_Test_Support is

   type Registry_Access is access all Aclida.CLI.Command.Command_Registry;

   --  Owns one empty registry on the heap. Limited, so the holder itself is
   --  never copied; the registry is only reached through Ref.
   type Scoped_Registry is limited new Ada.Finalization.Limited_Controlled with record
      Ref : Registry_Access;
   end record;

   overriding
   procedure Initialize (Holder : in out Scoped_Registry);
   overriding
   procedure Finalize (Holder : in out Scoped_Registry);

end Aclida_Registry_Test_Support;
