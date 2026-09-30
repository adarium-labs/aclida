-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Condition_Interface - Involved arguments (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-DIAG-007)

package body Aclida.CLI.Validation.Condition_Interface is

   use type Aclida.CLI.Arguments.Nullable_Argument_Access;

   procedure Add (List : in out Involvement_List; Arg : Argument_Access; Role : Involvement_Role) is
      Handle : constant Aclida.CLI.Arguments.Nullable_Argument_Access :=
        Aclida.CLI.Arguments.Nullable_Argument_Access (Arg);
   begin
      for K in 1 .. List.Count loop
         if List.Items (K).Arg = Handle and then List.Items (K).Role = Role then
            return;
         end if;
      end loop;
      if List.Count < MAX_INVOLVED then
         List.Count := List.Count + 1;
         List.Items (List.Count) := (Arg => Handle, Role => Role);
      end if;
   end Add;

end Aclida.CLI.Validation.Condition_Interface;
