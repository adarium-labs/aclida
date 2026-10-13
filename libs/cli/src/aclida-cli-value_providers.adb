-------------------------------------------------------------------------------
--  Aclida.CLI.Value_Providers - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-SHELL-003)
--    @relation(FUNC-SHELL-003-A)
--    @relation(FUNC-SHELL-003-C)
--    @relation(FUNC-SHELL-003-D)
--    @relation(FUNC-SHELL-003-E)
--    @relation(FUNC-SHELL-003-F)

package body Aclida.CLI.Value_Providers
  with SPARK_Mode => On
is

   ---------------------------------------------------------------------------
   --  Command_Path
   ---------------------------------------------------------------------------

   function Empty_Path return Command_Path is
   begin
      return (Segments => Segment_Vectors.Empty_Vector);
   end Empty_Path;

   function Length (Path : Command_Path) return Natural is
   begin
      return Natural (Segment_Vectors.Length (Path.Segments));
   end Length;

   function Segment (Path : Command_Path; Index : Positive) return String_Type is
   begin
      return Segment_Vectors.Element (Path.Segments, Segment_Vectors.Extended_Index (Index));
   end Segment;

   function Append_Segment (Path : Command_Path; Segment : String_Type) return Command_Path is
      Result : Command_Path := Path;
   begin
      Segment_Vectors.Append (Result.Segments, Segment);
      return Result;
   end Append_Segment;

   ---------------------------------------------------------------------------
   --  Value_Vector
   ---------------------------------------------------------------------------

   function Empty_Values return Value_Vector is
   begin
      return (Items => Segment_Vectors.Empty_Vector);
   end Empty_Values;

   function Length (Values : Value_Vector) return Natural is
   begin
      return Natural (Segment_Vectors.Length (Values.Items));
   end Length;

   function Element (Values : Value_Vector; Index : Positive) return String_Type is
   begin
      return Segment_Vectors.Element (Values.Items, Segment_Vectors.Extended_Index (Index));
   end Element;

   procedure Append (Values : in out Value_Vector; Value : String_Type) is
   begin
      Segment_Vectors.Append (Values.Items, Value);
   end Append;

   ---------------------------------------------------------------------------
   --  Lookup_Result Constructors
   ---------------------------------------------------------------------------

   function Make_Found (Values : Value_Vector; Sensitive : Boolean := False) return Lookup_Result is
   begin
      return (Status => Found, Found_Values => Values, Sensitive => Sensitive);
   end Make_Found;

   function Make_Found (Value : String_Type; Sensitive : Boolean := False) return Lookup_Result is
      Single : Value_Vector := Empty_Values;
   begin
      Append (Single, Value);
      return (Status => Found, Found_Values => Single, Sensitive => Sensitive);
   end Make_Found;

   function Make_Absent return Lookup_Result is
   begin
      --  Absent and Skipped carry no payload and are never sensitive.
      return (Status => Absent, Sensitive => False);
   end Make_Absent;

   function Make_Skipped return Lookup_Result is
   begin
      return (Status => Skipped, Sensitive => False);
   end Make_Skipped;

   function Make_Failed (Error : Aclida.Errors.String_Error; Sensitive : Boolean := False) return Lookup_Result is
   begin
      --  A80: a provider whose failure description embeds the raw value marks
      --  the Failed result sensitive so the framework suppresses its text.
      return (Status => Failed, Failure => Error, Sensitive => Sensitive);
   end Make_Failed;

   ---------------------------------------------------------------------------
   --  Lookup_Result Inspectors
   ---------------------------------------------------------------------------

   function Status (Result : Lookup_Result) return Lookup_Status is
   begin
      return Result.Status;
   end Status;

   function Values (Result : Lookup_Result) return Value_Vector is
   begin
      return Result.Found_Values;
   end Values;

   function Is_Sensitive (Result : Lookup_Result) return Boolean is
   begin
      return Result.Sensitive;
   end Is_Sensitive;

   function Error (Result : Lookup_Result) return Aclida.Errors.String_Error is
   begin
      return Result.Failure;
   end Error;

end Aclida.CLI.Value_Providers;
