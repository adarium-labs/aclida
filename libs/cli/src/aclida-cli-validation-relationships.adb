-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Relationships - Inter-Argument Validation (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

package body Aclida.CLI.Validation.Relationships is

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   function To_Name (S : String) return Argument_Name is
   begin
      return Ops.To_Unbounded_String (S);
   end To_Name;

   function From_Name (N : Argument_Name) return String is
   begin
      return Ops.To_String (N);
   end From_Name;

   function Is_Empty (N : Argument_Name) return Boolean is
   begin
      return Ops.Length (N) = 0;
   end Is_Empty;

   ---------------------------------------------------------------------------
   --  Relationship Set Creation
   ---------------------------------------------------------------------------

   function Create_Set return Relationship_Set is
      Set : Relationship_Set;
   begin
      Set.Rule_Count := 0;
      return Set;
   end Create_Set;

   ---------------------------------------------------------------------------
   --  Adding Relationship Rules
   ---------------------------------------------------------------------------

   procedure Add_Mutually_Exclusive
     (Set   : in out Relationship_Set;
      Name1 : String;
      Name2 : String)
   is
   begin
      if Set.Rule_Count < Max_Relationships then
         Set.Rule_Count := Set.Rule_Count + 1;
         Set.Rules (Set.Rule_Count) :=
           (Kind           => Mutually_Exclusive,
            Source         => To_Name (Name1),
            Source_Value   => Ops.To_Unbounded_String (""),
            Target_Group   => (Names => (1 => To_Name (Name2),
                                         others => Ops.To_Unbounded_String ("")),
                               Count => 1),
            Error_Message  => Ops.To_Unbounded_String (""));
      end if;
   end Add_Mutually_Exclusive;

   procedure Add_Mutually_Exclusive
     (Set   : in out Relationship_Set;
      Name1 : String;
      Name2 : String;
      Name3 : String)
   is
   begin
      if Set.Rule_Count < Max_Relationships then
         Set.Rule_Count := Set.Rule_Count + 1;
         Set.Rules (Set.Rule_Count) :=
           (Kind           => Mutually_Exclusive,
            Source         => To_Name (Name1),
            Source_Value   => Ops.To_Unbounded_String (""),
            Target_Group   => (Names => (1 => To_Name (Name2),
                                         2 => To_Name (Name3),
                                         others => Ops.To_Unbounded_String ("")),
                               Count => 2),
            Error_Message  => Ops.To_Unbounded_String (""));
      end if;
   end Add_Mutually_Exclusive;

   procedure Add_One_Required
     (Set   : in out Relationship_Set;
      Name1 : String;
      Name2 : String)
   is
   begin
      if Set.Rule_Count < Max_Relationships then
         Set.Rule_Count := Set.Rule_Count + 1;
         Set.Rules (Set.Rule_Count) :=
           (Kind           => One_Required,
            Source         => To_Name (Name1),
            Source_Value   => Ops.To_Unbounded_String (""),
            Target_Group   => (Names => (1 => To_Name (Name2),
                                         others => Ops.To_Unbounded_String ("")),
                               Count => 1),
            Error_Message  => Ops.To_Unbounded_String (""));
      end if;
   end Add_One_Required;

   procedure Add_One_Required
     (Set   : in out Relationship_Set;
      Name1 : String;
      Name2 : String;
      Name3 : String)
   is
   begin
      if Set.Rule_Count < Max_Relationships then
         Set.Rule_Count := Set.Rule_Count + 1;
         Set.Rules (Set.Rule_Count) :=
           (Kind           => One_Required,
            Source         => To_Name (Name1),
            Source_Value   => Ops.To_Unbounded_String (""),
            Target_Group   => (Names => (1 => To_Name (Name2),
                                         2 => To_Name (Name3),
                                         others => Ops.To_Unbounded_String ("")),
                               Count => 2),
            Error_Message  => Ops.To_Unbounded_String (""));
      end if;
   end Add_One_Required;

   procedure Add_Requires
     (Set    : in out Relationship_Set;
      Source : String;
      Target : String)
   is
   begin
      if Set.Rule_Count < Max_Relationships then
         Set.Rule_Count := Set.Rule_Count + 1;
         Set.Rules (Set.Rule_Count) :=
           (Kind           => Requires,
            Source         => To_Name (Source),
            Source_Value   => Ops.To_Unbounded_String (""),
            Target_Group   => (Names => (1 => To_Name (Target),
                                         others => Ops.To_Unbounded_String ("")),
                               Count => 1),
            Error_Message  => Ops.To_Unbounded_String (""));
      end if;
   end Add_Requires;

   procedure Add_Requires
     (Set     : in out Relationship_Set;
      Source  : String;
      Target1 : String;
      Target2 : String)
   is
   begin
      if Set.Rule_Count < Max_Relationships then
         Set.Rule_Count := Set.Rule_Count + 1;
         Set.Rules (Set.Rule_Count) :=
           (Kind           => Requires,
            Source         => To_Name (Source),
            Source_Value   => Ops.To_Unbounded_String (""),
            Target_Group   => (Names => (1 => To_Name (Target1),
                                         2 => To_Name (Target2),
                                         others => Ops.To_Unbounded_String ("")),
                               Count => 2),
            Error_Message  => Ops.To_Unbounded_String (""));
      end if;
   end Add_Requires;

   procedure Add_Conditional_Requires
     (Set          : in out Relationship_Set;
      Source       : String;
      Source_Value : String;
      Target       : String)
   is
   begin
      if Set.Rule_Count < Max_Relationships then
         Set.Rule_Count := Set.Rule_Count + 1;
         Set.Rules (Set.Rule_Count) :=
           (Kind           => Conditional_Requires,
            Source         => To_Name (Source),
            Source_Value   => To_Name (Source_Value),
            Target_Group   => (Names => (1 => To_Name (Target),
                                         others => Ops.To_Unbounded_String ("")),
                               Count => 1),
            Error_Message  => Ops.To_Unbounded_String (""));
      end if;
   end Add_Conditional_Requires;

   procedure Add_Conflicts
     (Set    : in out Relationship_Set;
      Source : String;
      Target : String)
   is
   begin
      if Set.Rule_Count < Max_Relationships then
         Set.Rule_Count := Set.Rule_Count + 1;
         Set.Rules (Set.Rule_Count) :=
           (Kind           => Conflicts_With,
            Source         => To_Name (Source),
            Source_Value   => Ops.To_Unbounded_String (""),
            Target_Group   => (Names => (1 => To_Name (Target),
                                         others => Ops.To_Unbounded_String ("")),
                               Count => 1),
            Error_Message  => Ops.To_Unbounded_String (""));
      end if;
   end Add_Conflicts;

   procedure Set_Error_Message
     (Set     : in out Relationship_Set;
      Message : String)
   is
   begin
      if Set.Rule_Count > 0 then
         Set.Rules (Set.Rule_Count).Error_Message := To_Name (Message);
      end if;
   end Set_Error_Message;

   ---------------------------------------------------------------------------
   --  Relationship Validation
   ---------------------------------------------------------------------------

   function Validate_Relationships
     (Set          : Relationship_Set;
      Is_Present   : not null Argument_Present_Function;
      Get_Value    : Argument_Value_Function := null)
     return Aggregate_Result
   is
      Result : Aggregate_Result := Create_Aggregate;

      procedure Check_Rule (Rule : Relationship_Rule) is
         Source_Name : constant String := From_Name (Rule.Source);
         Has_Custom_Message : constant Boolean :=
           not Is_Empty (Rule.Error_Message);
      begin
         case Rule.Kind is
            when Mutually_Exclusive =>
               --  If source is present, check no target is present
               if Is_Present (Source_Name) then
                  for I in 1 .. Rule.Target_Group.Count loop
                     declare
                        Target_Name : constant String :=
                          From_Name (Rule.Target_Group.Names (I));
                     begin
                        if Is_Present (Target_Name) then
                           if Has_Custom_Message then
                              Add_Error (Result, From_Name (Rule.Error_Message));
                           else
                              Add_Error (Result,
                                "Options '" & Source_Name & "' and '" &
                                Target_Name & "' are mutually exclusive");
                           end if;
                        end if;
                     end;
                  end loop;
               end if;

            when One_Required =>
               --  At least one of the group must be present
               declare
                  Found : Boolean := Is_Present (Source_Name);
               begin
                  if not Found then
                     for I in 1 .. Rule.Target_Group.Count loop
                        if Is_Present (From_Name (Rule.Target_Group.Names (I))) then
                           Found := True;
                           exit;
                        end if;
                     end loop;
                  end if;

                  if not Found then
                     if Has_Custom_Message then
                        Add_Error (Result, From_Name (Rule.Error_Message));
                     else
                        Add_Error (Result,
                          "At least one of these options is required: " &
                          Source_Name);
                     end if;
                  end if;
               end;

            when Requires =>
               --  If source is present, all targets must be present
               if Is_Present (Source_Name) then
                  for I in 1 .. Rule.Target_Group.Count loop
                     declare
                        Target_Name : constant String :=
                          From_Name (Rule.Target_Group.Names (I));
                     begin
                        if not Is_Present (Target_Name) then
                           if Has_Custom_Message then
                              Add_Error (Result, From_Name (Rule.Error_Message));
                           else
                              Add_Error (Result,
                                "Option '" & Source_Name & "' requires '" &
                                Target_Name & "'");
                           end if;
                        end if;
                     end;
                  end loop;
               end if;

            when Conditional_Requires =>
               --  If source=value, target must be present
               if Is_Present (Source_Name) and then Get_Value /= null then
                  declare
                     Actual_Value   : constant String := Get_Value (Source_Name);
                     Required_Value : constant String :=
                       From_Name (Rule.Source_Value);
                  begin
                     if Actual_Value = Required_Value then
                        for I in 1 .. Rule.Target_Group.Count loop
                           declare
                              Target_Name : constant String :=
                                From_Name (Rule.Target_Group.Names (I));
                           begin
                              if not Is_Present (Target_Name) then
                                 if Has_Custom_Message then
                                    Add_Error (Result,
                                      From_Name (Rule.Error_Message));
                                 else
                                    Add_Error (Result,
                                      "Option '" & Source_Name & "=" &
                                      Required_Value & "' requires '" &
                                      Target_Name & "'");
                                 end if;
                              end if;
                           end;
                        end loop;
                     end if;
                  end;
               end if;

            when Conflicts_With =>
               --  If source is present, target must NOT be present
               if Is_Present (Source_Name) then
                  for I in 1 .. Rule.Target_Group.Count loop
                     declare
                        Target_Name : constant String :=
                          From_Name (Rule.Target_Group.Names (I));
                     begin
                        if Is_Present (Target_Name) then
                           if Has_Custom_Message then
                              Add_Error (Result, From_Name (Rule.Error_Message));
                           else
                              Add_Error (Result,
                                "Option '" & Source_Name & "' conflicts with '" &
                                Target_Name & "'");
                           end if;
                        end if;
                     end;
                  end loop;
               end if;
         end case;
      end Check_Rule;

   begin
      for I in 1 .. Set.Rule_Count loop
         Check_Rule (Set.Rules (I));
      end loop;

      return Result;
   end Validate_Relationships;

   function Rule_Count (Set : Relationship_Set) return Natural is
   begin
      return Set.Rule_Count;
   end Rule_Count;

end Aclida.CLI.Validation.Relationships;
