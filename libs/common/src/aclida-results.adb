-------------------------------------------------------------------------------
--  Aclida.Results - Type-Safe Error Handling for Aclida
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.Results
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Extractors
   ---------------------------------------------------------------------------

   function Get_Value (R : Result) return Success_Type is
   begin
      return Impl.Value (R);
   end Get_Value;

   function Get_Error (R : Result) return Error_Type is
   begin
      return Impl.Error (R);
   end Get_Error;

   ---------------------------------------------------------------------------
   --  Transformation Operations
   ---------------------------------------------------------------------------

   function Map (R : Result) return Result is
      function Impl_Map is new Impl.Map (F => Transform);
   begin
      return Impl_Map (R);
   end Map;

   function Map_Error (R : Result) return Result is
      function Impl_Map_Error is new Impl.Map_Error (F => Transform);
   begin
      return Impl_Map_Error (R);
   end Map_Error;

   function And_Then (R : Result) return Result is
      function Impl_And_Then is new Impl.And_Then (F => Transform);
   begin
      return Impl_And_Then (R);
   end And_Then;

   function Recover (R : Result) return Success_Type is
      function Impl_Recover is new Impl.Recover (Handle => Handle);
   begin
      return Impl_Recover (R);
   end Recover;

end Aclida.Results;
