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

   --  Field accessors (ADR-0045 A9): the text is read back as a UTF-8 string with its lower bound 1.
   function Failure_Message_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.Failure_Message));

   function Metadata_Presence_Key_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.First_Text));

   function Metadata_Equals_Key_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.First_Text));

   function Metadata_Equals_Value_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.Second_Text));

   function Path_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.First_Text));

   function Environment_Presence_Name_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.First_Text));

   function Environment_Equals_Name_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.First_Text));

   function Environment_Equals_Value_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.Second_Text));

   function Predicate_Of (Item : Prerequisite_Definition) return Aclida.CLI.Predicate_Handle.Handle
   is (Item.Predicate);

   function Predicate_Name_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Item.First_Text));

   function Spark_Compatible_Of (Item : Prerequisite_Definition) return Boolean
   is (Item.Spark_Compatible);

   --  Outcome accessors and constructors (Track 2 A7 N1 / opus:F19).
   function Is_Callback_Raised (Result : Evaluation_Result) return Boolean
   is (not Result.Satisfied and then Result.Callback_Raised);

   function Satisfied_Evaluation return Evaluation_Result
   is (Satisfied => True);

   function Failed_Evaluation
     (Failed_Index : Natural; Error_Message : Aclida.UTF_8.UTF_8_String) return Evaluation_Result is
   begin
      return
        (Satisfied       => False,
         Failed_Index    => Failed_Index,
         Error_Message   => Storage.To_Stored (Error_Message),
         Callback_Raised => False,
         Exception_Name  => Storage.To_Stored (""));
   end Failed_Evaluation;

   function Raised_Evaluation
     (Failed_Index : Natural; Error_Message : Aclida.UTF_8.UTF_8_String; Exception_Name : Aclida.UTF_8.UTF_8_String)
      return Evaluation_Result is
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

   --  Builders (one per Kind). The texts a kind does not use stay empty.
   function Build
     (Kind : Prerequisite_Kind; Message : Aclida.UTF_8.UTF_8_String; First, Second : Aclida.UTF_8.UTF_8_String := "")
      return Prerequisite_Definition
   is (Kind             => Kind,
       Failure_Message  => Storage.To_Stored (Message),
       First_Text       => Storage.To_Stored (First),
       Second_Text      => Storage.To_Stored (Second),
       Predicate        => Aclida.CLI.Predicate_Handle.No_Handle,
       Spark_Compatible => False);

   function Require_Metadata
     (Key : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String := "") return Prerequisite_Definition
   is (Build (Metadata_Key_Present, Message, Key));

   function Require_Metadata_Value
     (Key            : Aclida.UTF_8.UTF_8_String;
      Expected_Value : Aclida.UTF_8.UTF_8_String;
      Message        : Aclida.UTF_8.UTF_8_String := "") return Prerequisite_Definition
   is (Build (Metadata_Key_Equals, Message, Key, Expected_Value));

   function Require_File
     (Path : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String := "") return Prerequisite_Definition
   is (Build (File_Exists, Message, Path));

   function Require_Directory
     (Path : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String := "") return Prerequisite_Definition
   is (Build (Directory_Exists, Message, Path));

   function Require_Environment
     (Variable_Name : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String := "")
      return Prerequisite_Definition
   is (Build (Environment_Variable_Present, Message, Variable_Name));

   function Require_Environment_Value
     (Variable_Name  : Aclida.UTF_8.UTF_8_String;
      Expected_Value : Aclida.UTF_8.UTF_8_String;
      Message        : Aclida.UTF_8.UTF_8_String := "") return Prerequisite_Definition
   is (Build (Environment_Variable_Equals, Message, Variable_Name, Expected_Value));

end Aclida.CLI.Prerequisites;
