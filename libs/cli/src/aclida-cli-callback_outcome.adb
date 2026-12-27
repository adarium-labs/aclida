-------------------------------------------------------------------------------
--  Aclida.CLI.Callback_Outcome - Outcome of a call that may run user code (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Callback_Outcome
  with SPARK_Mode
is

   function Is_Ok (Item : Outcome) return Boolean
   is (Item.Status = Ok);

   function Status_Of (Item : Outcome) return Status_Type
   is (Item.Status);

   function Exception_Name_Of (Item : Outcome) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Exception_Name));

   function Exception_Message_Of (Item : Outcome) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Exception_Message));

   function Raised_Outcome
     (Exception_Name : Aclida.UTF_8.UTF_8_String; Exception_Message : Aclida.UTF_8.UTF_8_String) return Outcome is
   begin
      return
        (Status            => Callback_Raised,
         Exception_Name    => Aclida.UTF_8_Storage.To_Stored (Exception_Name),
         Exception_Message => Aclida.UTF_8_Storage.To_Stored (Exception_Message));
   end Raised_Outcome;

end Aclida.CLI.Callback_Outcome;
