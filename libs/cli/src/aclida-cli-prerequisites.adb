-------------------------------------------------------------------------------
--  Aclida.CLI.Prerequisites - Declarative Command Prerequisites (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Prerequisites
  with SPARK_Mode => Off
is

   package Storage renames Aclida.UTF_8_Storage;

   use type Storage.Stored_String;

   function Prerequisites_Equal (Left, Right : Prerequisite_Definition) return Boolean is
   begin
      return
        Left.Kind = Right.Kind
        and then Left.Failure_Message = Right.Failure_Message
        and then
          (case Left.Kind is
             when Metadata_Key_Present           => Left.Metadata_Presence_Key = Right.Metadata_Presence_Key,

             when Metadata_Key_Equals            =>
               Left.Metadata_Equals_Key = Right.Metadata_Equals_Key
               and then Left.Metadata_Equals_Value = Right.Metadata_Equals_Value,

             when File_Exists | Directory_Exists => Left.Path = Right.Path,

             when Environment_Variable_Present   =>
               Left.Environment_Presence_Name = Right.Environment_Presence_Name,

             when Environment_Variable_Equals    =>
               Left.Environment_Equals_Name = Right.Environment_Equals_Name
               and then Left.Environment_Equals_Value = Right.Environment_Equals_Value,

             when Custom_Predicate               =>
               Left.Predicate = Right.Predicate
               and then Left.Predicate_Name = Right.Predicate_Name
               and then Left.Spark_Compatible = Right.Spark_Compatible);
   end Prerequisites_Equal;

   --  Field accessors (ADR-0045 A9): the text is read back as a UTF-8 string with its lower bound 1.
   function Failure_Message_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.Failure_Message));

   function Metadata_Presence_Key_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.Metadata_Presence_Key));

   function Metadata_Equals_Key_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.Metadata_Equals_Key));

   function Metadata_Equals_Value_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.Metadata_Equals_Value));

   function Path_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.Path));

   function Environment_Presence_Name_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.Environment_Presence_Name));

   function Environment_Equals_Name_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.Environment_Equals_Name));

   function Environment_Equals_Value_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.Environment_Equals_Value));

   function Predicate_Of (Item : Prerequisite_Definition) return Aclida.CLI.Predicate_Handle.Handle
   is (Item.Predicate);

   function Predicate_Name_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.Predicate_Name));

   function Spark_Compatible_Of (Item : Prerequisite_Definition) return Boolean
   is (Item.Spark_Compatible);

   --  Outcome accessors and constructors (Track 2 A7 N1 / opus:F19).
   function Is_Callback_Raised (Result : Evaluation_Result) return Boolean
   is (not Result.Satisfied and then Result.Callback_Raised);

   function Satisfied_Evaluation return Evaluation_Result
   is (Satisfied => True);

   function Failed_Evaluation
     (Failed_Index : Natural; Error_Message : Aclida.UTF_8.UTF_8_String) return Evaluation_Result
   is
   begin
      return
        (Satisfied       => False,
         Failed_Index    => Failed_Index,
         Error_Message   => Storage.To_Stored (Error_Message),
         Callback_Raised => False,
         Exception_Name  => Storage.To_Stored (""));
   end Failed_Evaluation;

   function Raised_Evaluation
     (Failed_Index    : Natural;
      Error_Message   : Aclida.UTF_8.UTF_8_String;
      Exception_Name  : Aclida.UTF_8.UTF_8_String)
      return Evaluation_Result
   is
   begin
      return
        (Satisfied       => False,
         Failed_Index    => Failed_Index,
         Error_Message   => Storage.To_Stored (Error_Message),
         Callback_Raised => True,
         Exception_Name  => Storage.To_Stored (Exception_Name));
   end Raised_Evaluation;

   function Failed_Index_Of (Result : Evaluation_Result) return Natural
   is (Result.Failed_Index);

   function Error_Message_Of (Result : Evaluation_Result) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Result.Error_Message));

   function Exception_Name_Of (Result : Evaluation_Result) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Result.Exception_Name));

   --  Builders (one per Kind).
   function Require_Metadata
     (Key : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String := "")
      return Prerequisite_Definition
   is
   begin
      return
        (Kind                  => Metadata_Key_Present,
         Failure_Message       => Storage.To_Stored (Message),
         Metadata_Presence_Key => Storage.To_Stored (Key));
   end Require_Metadata;

   function Require_Metadata_Value
     (Key            : Aclida.UTF_8.UTF_8_String;
      Expected_Value : Aclida.UTF_8.UTF_8_String;
      Message        : Aclida.UTF_8.UTF_8_String := "")
      return Prerequisite_Definition
   is
   begin
      return
        (Kind                  => Metadata_Key_Equals,
         Failure_Message       => Storage.To_Stored (Message),
         Metadata_Equals_Key   => Storage.To_Stored (Key),
         Metadata_Equals_Value => Storage.To_Stored (Expected_Value));
   end Require_Metadata_Value;

   function Require_File
     (Path : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String := "") return Prerequisite_Definition
   is
   begin
      return (Kind => File_Exists, Failure_Message => Storage.To_Stored (Message), Path => Storage.To_Stored (Path));
   end Require_File;

   function Require_Directory
     (Path : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String := "") return Prerequisite_Definition
   is
   begin
      return
        (Kind            => Directory_Exists,
         Failure_Message => Storage.To_Stored (Message),
         Path            => Storage.To_Stored (Path));
   end Require_Directory;

   function Require_Environment
     (Variable_Name : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String := "")
      return Prerequisite_Definition
   is
   begin
      return
        (Kind                     => Environment_Variable_Present,
         Failure_Message          => Storage.To_Stored (Message),
         Environment_Presence_Name => Storage.To_Stored (Variable_Name));
   end Require_Environment;

   function Require_Environment_Value
     (Variable_Name  : Aclida.UTF_8.UTF_8_String;
      Expected_Value : Aclida.UTF_8.UTF_8_String;
      Message        : Aclida.UTF_8.UTF_8_String := "")
      return Prerequisite_Definition
   is
   begin
      return
        (Kind                     => Environment_Variable_Equals,
         Failure_Message          => Storage.To_Stored (Message),
         Environment_Equals_Name  => Storage.To_Stored (Variable_Name),
         Environment_Equals_Value => Storage.To_Stored (Expected_Value));
   end Require_Environment_Value;

end Aclida.CLI.Prerequisites;
