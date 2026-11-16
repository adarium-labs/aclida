-------------------------------------------------------------------------------
--  Aclida_Registry_Test_Support - Heap-owned command registry for test scopes
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Unchecked_Deallocation;

package body Aclida_Registry_Test_Support is

   procedure Free is new Ada.Unchecked_Deallocation (Aclida.CLI.Command.Command_Registry, Registry_Access);

   --  The registry is default-initialised on the heap: no temporary is built
   --  on the stack.
   overriding
   procedure Initialize (Holder : in out Scoped_Registry) is
   begin
      Holder.Ref := new Aclida.CLI.Command.Command_Registry;
   end Initialize;

   overriding
   procedure Finalize (Holder : in out Scoped_Registry) is
   begin
      Free (Holder.Ref);
   end Finalize;

end Aclida_Registry_Test_Support;
