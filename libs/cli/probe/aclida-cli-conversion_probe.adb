-------------------------------------------------------------------------------
--  Aclida.CLI.Conversion_Probe - Conversion Counter (Body, Test Scenario Only)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Conversion_Probe
  with SPARK_Mode => Off
is

   protected Counter is
      procedure Record_One (Code_Points : Natural);
      procedure Clear;
      function Calls return Long_Long_Integer;
      function Units return Long_Long_Integer;
   private
      Call_Count : Long_Long_Integer := 0;
      Unit_Total : Long_Long_Integer := 0;
   end Counter;

   protected body Counter is

      procedure Record_One (Code_Points : Natural) is
      begin
         Call_Count := Call_Count + 1;
         Unit_Total := Unit_Total + Long_Long_Integer (Code_Points);
      end Record_One;

      procedure Clear is
      begin
         Call_Count := 0;
         Unit_Total := 0;
      end Clear;

      function Calls return Long_Long_Integer is (Call_Count);

      function Units return Long_Long_Integer is (Unit_Total);

   end Counter;

   procedure Record_Conversion (Code_Points : Natural) is
   begin
      Counter.Record_One (Code_Points);
   end Record_Conversion;

   function Conversions return Long_Long_Integer is (Counter.Calls);

   function Total_Code_Points return Long_Long_Integer is (Counter.Units);

   procedure Reset is
   begin
      Counter.Clear;
   end Reset;

end Aclida.CLI.Conversion_Probe;
