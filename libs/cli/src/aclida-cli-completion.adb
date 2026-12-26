-------------------------------------------------------------------------------
--  Aclida.CLI.Completion - Shell Completion Types (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-SHELL-006)
--    @relation(FUNC-SHELL-007)
--    @relation(FUNC-SHELL-008)

package body Aclida.CLI.Completion is

   package body Item_Texts is

      function Make_Item
        (Value : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Completion_Item
      is
      begin
         return
           (Value       => Aclida.UTF_8_Storage.To_Stored (Value),
            Description => Aclida.UTF_8_Storage.To_Stored (Description));
      end Make_Item;

      function Value_Of (Item : Completion_Item) return Aclida.UTF_8.UTF_8_String is
      begin
         return Aclida.UTF_8_Storage.Value (Item.Value);
      end Value_Of;

      function Description_Of (Item : Completion_Item) return Aclida.UTF_8.UTF_8_String is
      begin
         return Aclida.UTF_8_Storage.Value (Item.Description);
      end Description_Of;

      function Same_Completion_Item (Left, Right : Completion_Item) return Boolean
      is (Aclida.UTF_8_Storage.Value (Left.Value) = Aclida.UTF_8_Storage.Value (Right.Value)
          and then Aclida.UTF_8_Storage.Value (Left.Description) = Aclida.UTF_8_Storage.Value (Right.Description));

   end Item_Texts;

   --  Create an empty completion result with default directive
   function Empty_Result return Completion_Result is
   begin
      return (Items => Completion_Item_Vectors.Empty_Vector, Directive => Directive_Default);
   end Empty_Result;

   --  Create a completion result with a single item
   function Single_Result
     (Value       : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String := "";
      Directive   : Completion_Directive := Directive_Default) return Completion_Result
   is
      Result : Completion_Result := (Items => Completion_Item_Vectors.Empty_Vector, Directive => Directive);
   begin
      Completion_Item_Vectors.Append (Result.Items, Make_Item (Value, Description));
      return Result;
   end Single_Result;

   --  Append an item to a completion result
   procedure Append
     (Result      : in out Completion_Result;
      Value       : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String := "")
   is
   begin
      Completion_Item_Vectors.Append (Result.Items, Make_Item (Value, Description));
   end Append;

   --  Generate a completion result based on a value hint.
   function Apply_Value_Hint (Hint : Value_Hint_Kind) return Completion_Result is
   begin
      case Hint is
         when No_Hint                                          =>
            return Empty_Result;

         when File_Path                                        =>
            --  Return empty items with native file completion enabled.
            return (Items => Completion_Item_Vectors.Empty_Vector, Directive => Directive_File_Completion);

         when Dir_Path                                         =>
            --  Return empty items with native directory completion enabled.
            return (Items => Completion_Item_Vectors.Empty_Vector, Directive => Directive_Dir_Completion);

         when Username | Hostname | Command_Name | Environment =>
            --  These have shell-native support but no special directive.
            --  The shell backend will translate the hint into native commands
            --  (e.g., Bash compgen -u for Username).
            return (Items => Completion_Item_Vectors.Empty_Vector, Directive => Directive_No_File_Completion);

         when Url                                              =>
            --  No shell-native URL completion; suppress file fallback.
            return (Items => Completion_Item_Vectors.Empty_Vector, Directive => Directive_No_File_Completion);
      end case;
   end Apply_Value_Hint;

end Aclida.CLI.Completion;
