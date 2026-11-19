-------------------------------------------------------------------------------
--  Aclida.CLI.Conversion_Probe - Conversion Counter (Body, Test Scenario Only)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.Unbounded;

package body Aclida.CLI.Conversion_Probe
  with SPARK_Mode => Off
is

   use Ada.Strings.Unbounded;

   type Site_Entry is record
      Name   : Unbounded_String;
      Calls  : Long_Long_Integer := 0;
      Points : Long_Long_Integer := 0;
   end record;

   type Site_Table is array (1 .. Site_Capacity) of Site_Entry;

   protected Counter is
      procedure Record_One (Code_Points : Natural; Site : String);
      procedure Clear;
      function Calls return Long_Long_Integer;
      function Units return Long_Long_Integer;
      function Sites return Natural;
      function Entry_Of (Index : Positive) return Site_Entry;
   private
      Call_Count : Long_Long_Integer := 0;
      Unit_Total : Long_Long_Integer := 0;
      Used       : Natural := 0;
      Table      : Site_Table;
   end Counter;

   protected body Counter is

      procedure Record_One (Code_Points : Natural; Site : String) is
         Found : Natural := 0;
      begin
         Call_Count := Call_Count + 1;
         Unit_Total := Unit_Total + Long_Long_Integer (Code_Points);
         for I in 1 .. Used loop
            if To_String (Table (I).Name) = Site then
               Found := I;
               exit;
            end if;
         end loop;
         if Found = 0 and then Used < Site_Capacity then
            Used := Used + 1;
            Table (Used).Name := To_Unbounded_String (Site);
            Found := Used;
         end if;
         if Found /= 0 then
            Table (Found).Calls := Table (Found).Calls + 1;
            Table (Found).Points := Table (Found).Points + Long_Long_Integer (Code_Points);
         end if;
      end Record_One;

      procedure Clear is
      begin
         Call_Count := 0;
         Unit_Total := 0;
         Used := 0;
         for I in Table'Range loop
            Table (I) := (Name => Null_Unbounded_String, Calls => 0, Points => 0);
         end loop;
      end Clear;

      function Calls return Long_Long_Integer is (Call_Count);

      function Units return Long_Long_Integer is (Unit_Total);

      function Sites return Natural is (Used);

      function Entry_Of (Index : Positive) return Site_Entry is (Table (Index));

   end Counter;

   procedure Record_Conversion (Code_Points : Natural; Site : String) is
   begin
      Counter.Record_One (Code_Points, Site);
   end Record_Conversion;

   function Conversions return Long_Long_Integer is (Counter.Calls);

   function Total_Code_Points return Long_Long_Integer is (Counter.Units);

   procedure Reset is
   begin
      Counter.Clear;
   end Reset;

   function Site_Count return Natural is (Counter.Sites);

   function Site_Name (Index : Positive) return String is (To_String (Counter.Entry_Of (Index).Name));

   function Site_Conversions (Index : Positive) return Long_Long_Integer is (Counter.Entry_Of (Index).Calls);

   function Site_Code_Points (Index : Positive) return Long_Long_Integer is (Counter.Entry_Of (Index).Points);

end Aclida.CLI.Conversion_Probe;
