-------------------------------------------------------------------------------
--  Aclida.CLI.Middleware_Chain - Middleware chain as an explicit value (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  SPARK_Mode Off: the full view of Handle is an access type, and the
--  private part of the specification is Off (ADR-0042, layers 1 and 2). The
--  value operations are one-line assignments, checked by the tests.

package body Aclida.CLI.Middleware_Chain
  with SPARK_Mode => Off
is

   procedure Init (Item : out Chain; Handler : Handler_Handle.Handle) is
   begin
      Item.Mws := [others => No_Handle];
      Item.Count := 0;
      Item.Index := 0;
      Item.Activation := 0;
      Item.Consumed := [others => False];
      Item.Finished := False;
      Item.Raised := False;
      Item.Handler_Raised := False;
      Item.Handler := Handler;
      Item.Raised_Message := Empty_String;
      Item.Checkpoint_Diag := Empty_Snapshot;
   end Init;

   procedure Add (Item : in out Chain; Middleware : Handle) is
   begin
      Item.Count := Item.Count + 1;
      Item.Mws (Item.Count) := Middleware;
   end Add;

end Aclida.CLI.Middleware_Chain;
