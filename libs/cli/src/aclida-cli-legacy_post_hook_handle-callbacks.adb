-------------------------------------------------------------------------------
--  Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks - Legacy post-run hook dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Exceptions;

with Aclida.CLI.Text_Seam;
with Aclida.UTF_8.Substitution;

package body Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks
  with SPARK_Mode => Off
is

   --  The empty text, the value of every output on a call that did not raise.
   Empty_Text : constant Callback_Text := (Stored => Aclida.UTF_8_Storage.To_Stored (""));

   --  The text of an exception name or message. Octets that are not UTF-8 are
   --  repaired by Message_Text (within the conversion limit); nothing raises.
   function Text_Of (Octets : String) return Callback_Text
   is (Stored =>
         Aclida.UTF_8_Storage.To_Stored
           (Aclida.CLI.Text_Seam.Message_Text (Octets, Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH)));

   function Value (Item : Callback_Text) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Stored));

   function To_Handle (Hook : Legacy_Post_Run_Hook) return Legacy_Post_Hook_Handle.Handle is
   begin
      return Legacy_Post_Hook_Handle.Handle (Hook);
   end To_Handle;

   procedure Run
     (Item              : Legacy_Post_Hook_Handle.Handle;
      Context           : in out Aclida.CLI.Context.Execution_Context;
      Raised            : out Boolean;
      Exception_Name    : out Callback_Text;
      Exception_Message : out Callback_Text) is
   begin
      Exception_Name := Empty_Text;
      Exception_Message := Empty_Text;

      Item.all (Context);
      Raised := False;
   exception
      --  Boundary B-CB-1: the legacy hook is user code (ADR-0042).
      when Error : others =>
         Raised := True;
         Exception_Name := Text_Of (Ada.Exceptions.Exception_Name (Error));
         Exception_Message := Text_Of (Ada.Exceptions.Exception_Message (Error));
   end Run;

end Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks;
