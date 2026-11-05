-------------------------------------------------------------------------------
--  Aclida.CLI.Prerequisites - Declarative Command Prerequisites (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Prerequisites
  with SPARK_Mode => Off
is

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
