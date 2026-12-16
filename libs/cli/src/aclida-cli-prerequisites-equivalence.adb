-------------------------------------------------------------------------------
--  Aclida.CLI.Prerequisites.Equivalence - Ghost lemmas of prerequisite equality
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Prerequisites.Equivalence
  with SPARK_Mode
is

   procedure Reflexive (X : Prerequisite_Definition) is
   begin
      pragma Assert (Failure_Message_Of (X) = Failure_Message_Of (X));
      case X.Kind is
         when Metadata_Key_Present           =>
            pragma Assert (Metadata_Presence_Key_Of (X) = Metadata_Presence_Key_Of (X));

         when Metadata_Key_Equals            =>
            pragma Assert (Metadata_Equals_Key_Of (X) = Metadata_Equals_Key_Of (X));
            pragma Assert (Metadata_Equals_Value_Of (X) = Metadata_Equals_Value_Of (X));

         when File_Exists | Directory_Exists =>
            pragma Assert (Path_Of (X) = Path_Of (X));

         when Environment_Variable_Present   =>
            pragma Assert (Environment_Presence_Name_Of (X) = Environment_Presence_Name_Of (X));

         when Environment_Variable_Equals    =>
            pragma Assert (Environment_Equals_Name_Of (X) = Environment_Equals_Name_Of (X));
            pragma Assert (Environment_Equals_Value_Of (X) = Environment_Equals_Value_Of (X));

         when Custom_Predicate               =>
            pragma Assert (Predicate_Of (X) = Predicate_Of (X));
            pragma Assert (Predicate_Name_Of (X) = Predicate_Name_Of (X));
      end case;
   end Reflexive;

   procedure Symmetric (X, Y : Prerequisite_Definition) is
   begin
      pragma Assert (Failure_Message_Of (Y) = Failure_Message_Of (X));
      case X.Kind is
         when Metadata_Key_Present           =>
            pragma Assert (Metadata_Presence_Key_Of (Y) = Metadata_Presence_Key_Of (X));

         when Metadata_Key_Equals            =>
            pragma Assert (Metadata_Equals_Key_Of (Y) = Metadata_Equals_Key_Of (X));
            pragma Assert (Metadata_Equals_Value_Of (Y) = Metadata_Equals_Value_Of (X));

         when File_Exists | Directory_Exists =>
            pragma Assert (Path_Of (Y) = Path_Of (X));

         when Environment_Variable_Present   =>
            pragma Assert (Environment_Presence_Name_Of (Y) = Environment_Presence_Name_Of (X));

         when Environment_Variable_Equals    =>
            pragma Assert (Environment_Equals_Name_Of (Y) = Environment_Equals_Name_Of (X));
            pragma Assert (Environment_Equals_Value_Of (Y) = Environment_Equals_Value_Of (X));

         when Custom_Predicate               =>
            pragma Assert (Predicate_Of (Y) = Predicate_Of (X));
            pragma Assert (Predicate_Name_Of (Y) = Predicate_Name_Of (X));
            pragma Assert (Spark_Compatible_Of (Y) = Spark_Compatible_Of (X));
      end case;
   end Symmetric;

   procedure Transitive (X, Y, Z : Prerequisite_Definition) is
   begin
      pragma Assert (Failure_Message_Of (X) = Failure_Message_Of (Z));
      case X.Kind is
         when Metadata_Key_Present           =>
            pragma Assert (Metadata_Presence_Key_Of (X) = Metadata_Presence_Key_Of (Z));

         when Metadata_Key_Equals            =>
            pragma Assert (Metadata_Equals_Key_Of (X) = Metadata_Equals_Key_Of (Z));
            pragma Assert (Metadata_Equals_Value_Of (X) = Metadata_Equals_Value_Of (Z));

         when File_Exists | Directory_Exists =>
            pragma Assert (Path_Of (X) = Path_Of (Z));

         when Environment_Variable_Present   =>
            pragma Assert (Environment_Presence_Name_Of (X) = Environment_Presence_Name_Of (Z));

         when Environment_Variable_Equals    =>
            pragma Assert (Environment_Equals_Name_Of (X) = Environment_Equals_Name_Of (Z));
            pragma Assert (Environment_Equals_Value_Of (X) = Environment_Equals_Value_Of (Z));

         when Custom_Predicate               =>
            pragma Assert (Predicate_Of (X) = Predicate_Of (Z));
            pragma Assert (Predicate_Name_Of (X) = Predicate_Name_Of (Z));
            pragma Assert (Spark_Compatible_Of (X) = Spark_Compatible_Of (Z));
      end case;
   end Transitive;

end Aclida.CLI.Prerequisites.Equivalence;
