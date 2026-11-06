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
--    * A plain value type: no access values, no SPARK_Mode Off part. The
--      constructors are expression functions.
--    * The payload is meaningful only for Callback_Raised. For Ok both strings
--      are empty.
--
--  External Effects: None.
--  Thread Safety:    Pure value type.
--  SPARK Status:     Analysed.

with String_Types;

package Aclida.CLI.Callback_Outcome
  with SPARK_Mode
is

   --  Ok: the call returned normally. Callback_Raised: a provider propagated an
   --  exception; the call stopped there and returned no document or value that
   --  depends on the rest of its work.
   type Status_Type is (Ok, Callback_Raised);

   type Outcome is record
      Status            : Status_Type := Ok;
      Exception_Name    : String_Types.String_Type := String_Types.Empty_String;
      Exception_Message : String_Types.String_Type := String_Types.Empty_String;
   end record;

   --  The outcome of a call that did not raise.
   Success : constant Outcome := (others => <>);

   --  True when the call returned normally.
   function Is_Ok (Item : Outcome) return Boolean
   is (Item.Status = Ok);

   --  The outcome of a call whose provider raised Exception_Name with
   --  Exception_Message.
   function Raised_Outcome
     (Exception_Name : String_Types.String_Type; Exception_Message : String_Types.String_Type) return Outcome
   is (Status => Callback_Raised, Exception_Name => Exception_Name, Exception_Message => Exception_Message);

end Aclida.CLI.Callback_Outcome;
