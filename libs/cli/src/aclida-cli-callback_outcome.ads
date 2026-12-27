-------------------------------------------------------------------------------
--  Aclida.CLI.Callback_Outcome - Outcome of a call that may run user code
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Callback_Outcome
--
--  Purpose: Report, as a value, the outcome of a public call that runs
--  provider user code outside Run: Ok when the call returned normally, or
--  Callback_Raised with the exception name and message when a provider raised
--  (ADR-0042 layer 7; human decision 2026-11-06: errors as values everywhere,
--  ADR-0041 spirit).
--
--  Design Notes:
--    * The outcome is a private type. Its two texts are Stored_String
--      (ADR-0045); the readers return them as UTF_8_String.
--    * The texts are meaningful only for Callback_Raised. For Ok both are
--      empty.
--    * A frontier that builds an outcome from an exception repairs the octets
--      first (Aclida.UTF_8 substitution), so a malformed message does not raise
--      while the report is built.
--
--  External Effects: None.
--  Thread Safety:    Pure value type.
--  SPARK Status:     Analysed.

with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Callback_Outcome
  with SPARK_Mode
is

   --  Ok: the call returned normally. Callback_Raised: a provider propagated an
   --  exception; the call stopped there and returned no document or value that
   --  depends on the rest of its work.
   type Status_Type is (Ok, Callback_Raised);

   --  The outcome of a call. Status_Of, Exception_Name_Of and
   --  Exception_Message_Of read it.
   type Outcome is private;

   --  The outcome of a call that did not raise.
   Success : constant Outcome;

   --  True when the call returned normally.
   function Is_Ok (Item : Outcome) return Boolean
   with Global => null;

   --  The status of the call: Ok or Callback_Raised.
   function Status_Of (Item : Outcome) return Status_Type
   with Global => null, Post => Status_Of'Result = (if Is_Ok (Item) then Ok else Callback_Raised);

   --  The exception name of a raised call. Empty when the call returned.
   function Exception_Name_Of (Item : Outcome) return Aclida.UTF_8.UTF_8_String
   with Global => null;

   --  The exception message of a raised call. Empty when the call returned.
   function Exception_Message_Of (Item : Outcome) return Aclida.UTF_8.UTF_8_String
   with Global => null;

   --  The outcome of a call whose provider raised Exception_Name with
   --  Exception_Message. The texts are UTF-8, as the caller repaired them.
   function Raised_Outcome
     (Exception_Name : Aclida.UTF_8.UTF_8_String; Exception_Message : Aclida.UTF_8.UTF_8_String) return Outcome
   with
     Global => null,
     Post   =>
       Status_Of (Raised_Outcome'Result) = Callback_Raised
       and then Exception_Name_Of (Raised_Outcome'Result) = Exception_Name
       and then Exception_Message_Of (Raised_Outcome'Result) = Exception_Message;

private

   type Outcome is record
      Status            : Status_Type := Ok;
      Exception_Name    : Aclida.UTF_8_Storage.Stored_String;
      Exception_Message : Aclida.UTF_8_Storage.Stored_String;
   end record;

   Success : constant Outcome := (others => <>);

end Aclida.CLI.Callback_Outcome;
