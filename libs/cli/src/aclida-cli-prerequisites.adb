-------------------------------------------------------------------------------
--  Aclida.CLI.Prerequisites - Declarative Command Prerequisites (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Prerequisites
  with SPARK_Mode => Off
is

   use type Aclida.CLI.Predicate_Handle.Handle;

   --  Full-payload equality (Track 2 A7 N6 / opus:F24).  The kind and the
   --  shared failure message are compared first; then every field of the
   --  active variant.  Two prerequisites of the same kind and message but a
   --  different payload are distinct.
   function Prerequisites_Equal (Left, Right : Prerequisite_Definition) return Boolean is
   begin
      if Left.Kind /= Right.Kind or else Left.Failure_Message /= Right.Failure_Message then
         return False;
      end if;

      case Left.Kind is
         when Metadata_Key_Present           =>
            return Left.Metadata_Presence_Key = Right.Metadata_Presence_Key;

         when Metadata_Key_Equals            =>
            return
              Left.Metadata_Equals_Key = Right.Metadata_Equals_Key
              and then Left.Metadata_Equals_Value = Right.Metadata_Equals_Value;

         when File_Exists | Directory_Exists =>
            return Left.Path = Right.Path;

         when Environment_Variable_Present   =>
            return Left.Environment_Presence_Name = Right.Environment_Presence_Name;

         when Environment_Variable_Equals    =>
            return
              Left.Environment_Equals_Name = Right.Environment_Equals_Name
              and then Left.Environment_Equals_Value = Right.Environment_Equals_Value;

         when Custom_Predicate               =>
            return
              Left.Predicate = Right.Predicate
              and then Left.Predicate_Name = Right.Predicate_Name
              and then Left.Spark_Compatible = Right.Spark_Compatible;
      end case;
   end Prerequisites_Equal;

   --  Failure-only accessors (Track 2 A7 N1 / opus:F19).  Their preconditions
   --  forbid reading a field the active variant does not carry.
   function Failed_Index_Of (Result : Evaluation_Result) return Natural
   is (Result.Failed_Index);

   function Error_Message_Of (Result : Evaluation_Result) return String_Type
   is (Result.Error_Message);

   function Exception_Name_Of (Result : Evaluation_Result) return String_Type
   is (Result.Exception_Name);

   function Require_Metadata (Key : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition
   is
   begin
      return (Kind => Metadata_Key_Present, Failure_Message => Message, Metadata_Presence_Key => Key);
   end Require_Metadata;

   function Require_Metadata_Value
     (Key : String_Type; Expected_Value : String_Type; Message : String_Type := Empty_String)
      return Prerequisite_Definition is
   begin
      return
        (Kind                  => Metadata_Key_Equals,
         Failure_Message       => Message,
         Metadata_Equals_Key   => Key,
         Metadata_Equals_Value => Expected_Value);
   end Require_Metadata_Value;

   function Require_File (Path : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition is
   begin
      return (Kind => File_Exists, Failure_Message => Message, Path => Path);
   end Require_File;

   function Require_Directory (Path : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition
   is
   begin
      return (Kind => Directory_Exists, Failure_Message => Message, Path => Path);
   end Require_Directory;

   function Require_Environment
     (Variable_Name : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition is
   begin
      return
        (Kind => Environment_Variable_Present, Failure_Message => Message, Environment_Presence_Name => Variable_Name);
   end Require_Environment;

   function Require_Environment_Value
     (Variable_Name : String_Type; Expected_Value : String_Type; Message : String_Type := Empty_String)
      return Prerequisite_Definition is
   begin
      return
        (Kind                     => Environment_Variable_Equals,
         Failure_Message          => Message,
         Environment_Equals_Name  => Variable_Name,
         Environment_Equals_Value => Expected_Value);
   end Require_Environment_Value;
end Aclida.CLI.Prerequisites;
