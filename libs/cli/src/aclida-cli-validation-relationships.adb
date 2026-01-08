-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Relationships - Inter-Argument Validation (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Characters.Handling;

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

   --  Case-insensitive string comparison
   function Equals_Case_Insensitive (Left, Right : String) return Boolean is
   begin
      if Left'Length /= Right'Length then
         return False;
      end if;
      for I in Left'Range loop
         if Ada.Characters.Handling.To_Lower (Left (I)) /=
            Ada.Characters.Handling.To_Lower (Right (Right'First + (I - Left'First)))
         then
            return False;
         end if;
      end loop;
      return True;
   end Equals_Case_Insensitive;

   ---------------------------------------------------------------------------
   --  Registry Creation
   ---------------------------------------------------------------------------

   function Create_Registry return Relationship_Registry is
      Registry : Relationship_Registry;
   begin
      Registry.Group_Count := 0;
      Registry.Rule_Count := 0;
      Registry.Extended_Rule_Count := 0;
      Registry.Validator_Count := 0;
      return Registry;
   end Create_Registry;

   ---------------------------------------------------------------------------
   --  Group API Implementation
   ---------------------------------------------------------------------------

   procedure Add_Group
     (Registry : in out Relationship_Registry;
      Kind     : Group_Kind;
      Names    : Argument_Name_Array;
      Count    : Natural)
   is
   begin
      if Registry.Group_Count < Max_Groups then
         Registry.Group_Count := Registry.Group_Count + 1;
         Registry.Groups (Registry.Group_Count) :=
           (Id            => Registry.Group_Count,
            Kind          => Kind,
            Args          => Names,
            Arg_Count     => Count,
            Error_Message => Ops.To_Unbounded_String (""));
      end if;
   end Add_Group;

   procedure Add_Mutually_Exclusive
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String)
   is
      Names : constant Argument_Name_Array :=
        [1 => To_Name (Name1),
         2 => To_Name (Name2),
         others => Ops.To_Unbounded_String ("")];
   begin
      Add_Group (Registry, Mutually_Exclusive, Names, 2);
   end Add_Mutually_Exclusive;

   procedure Add_Mutually_Exclusive
     (Registry : in Out Relationship_Registry;
      Name1    : String;
      Name2    : String;
      Name3    : String)
   is
      Names : constant Argument_Name_Array :=
        [1 => To_Name (Name1),
         2 => To_Name (Name2),
         3 => To_Name (Name3),
         others => Ops.To_Unbounded_String ("")];
   begin
      Add_Group (Registry, Mutually_Exclusive, Names, 3);
   end Add_Mutually_Exclusive;

   procedure Add_One_Required
     (Registry : in Out Relationship_Registry;
      Name1    : String;
      Name2    : String)
   is
      Names : constant Argument_Name_Array :=
        [1 => To_Name (Name1),
         2 => To_Name (Name2),
         others => Ops.To_Unbounded_String ("")];
   begin
      Add_Group (Registry, One_Required, Names, 2);
   end Add_One_Required;

   procedure Add_One_Required
     (Registry : in Out Relationship_Registry;
      Name1    : String;
      Name2    : String;
      Name3    : String)
   is
      Names : constant Argument_Name_Array :=
        [1 => To_Name (Name1),
         2 => To_Name (Name2),
         3 => To_Name (Name3),
         others => Ops.To_Unbounded_String ("")];
   begin
      Add_Group (Registry, One_Required, Names, 3);
   end Add_One_Required;

   procedure Add_Co_Occurring
     (Registry : in Out Relationship_Registry;
      Name1    : String;
      Name2    : String)
   is
      Names : constant Argument_Name_Array :=
        [1 => To_Name (Name1),
         2 => To_Name (Name2),
         others => Ops.To_Unbounded_String ("")];
   begin
      Add_Group (Registry, Co_Occurring, Names, 2);
   end Add_Co_Occurring;

   procedure Add_Co_Occurring
     (Registry : in Out Relationship_Registry;
      Name1    : String;
      Name2    : String;
      Name3    : String)
   is
      Names : constant Argument_Name_Array :=
        [1 => To_Name (Name1),
         2 => To_Name (Name2),
         3 => To_Name (Name3),
         others => Ops.To_Unbounded_String ("")];
   begin
      Add_Group (Registry, Co_Occurring, Names, 3);
   end Add_Co_Occurring;

   ---------------------------------------------------------------------------
   --  Rule API Implementation
   ---------------------------------------------------------------------------

   procedure Add_Requires
     (Registry : in Out Relationship_Registry;
      Source   : String;
      Target   : String)
   is
   begin
      if Registry.Rule_Count < Max_Rules then
         Registry.Rule_Count := Registry.Rule_Count + 1;
         Registry.Rules (Registry.Rule_Count) :=
           (Kind          => Requires,
            Source        => To_Name (Source),
            Source_Value  => Ops.To_Unbounded_String (""),
            Target        => To_Name (Target),
            Error_Message => Ops.To_Unbounded_String (""));
      end if;
   end Add_Requires;

   procedure Add_Requires
     (Registry : in Out Relationship_Registry;
      Source   : String;
      Target1  : String;
      Target2  : String)
   is
   begin
      --  Add two separate rules for multiple targets
      Add_Requires (Registry, Source, Target1);
      Add_Requires (Registry, Source, Target2);
   end Add_Requires;

   procedure Add_Requires_If
     (Registry     : in Out Relationship_Registry;
      Source       : String;
      Source_Value : String;
      Target       : String)
   is
   begin
      if Registry.Rule_Count < Max_Rules then
         Registry.Rule_Count := Registry.Rule_Count + 1;
         Registry.Rules (Registry.Rule_Count) :=
           (Kind          => Requires_If,
            Source        => To_Name (Source),
            Source_Value  => To_Name (Source_Value),
            Target        => To_Name (Target),
            Error_Message => Ops.To_Unbounded_String (""));
      end if;
   end Add_Requires_If;

   procedure Add_Conflicts
     (Registry : in out Relationship_Registry;
      Source   : String;
      Target   : String)
   is
   begin
      if Registry.Rule_Count < Max_Rules then
         Registry.Rule_Count := Registry.Rule_Count + 1;
         Registry.Rules (Registry.Rule_Count) :=
           (Kind          => Conflicts,
            Source        => To_Name (Source),
            Source_Value  => Ops.To_Unbounded_String (""),
            Target        => To_Name (Target),
            Error_Message => Ops.To_Unbounded_String (""));
      end if;
   end Add_Conflicts;

   ---------------------------------------------------------------------------
   --  Extended Rule API Implementation
   ---------------------------------------------------------------------------

   --  Helper functions to create Target_Array from strings

   function To_Targets (S1 : String) return Target_Array is
   begin
      return [1 => To_Name (S1)];
   end To_Targets;

   function To_Targets (S1, S2 : String) return Target_Array is
   begin
      return [To_Name (S1), To_Name (S2)];
   end To_Targets;

   function To_Targets (S1, S2, S3 : String) return Target_Array is
   begin
      return [To_Name (S1), To_Name (S2), To_Name (S3)];
   end To_Targets;

   function To_Targets (S1, S2, S3, S4 : String) return Target_Array is
   begin
      return [To_Name (S1), To_Name (S2), To_Name (S3), To_Name (S4)];
   end To_Targets;

   procedure Add_Requires_If_All
     (Registry     : in out Relationship_Registry;
      Source       : String;
      Source_Value : String;
      Targets      : Target_Array)
   is
      Internal_Targets : Argument_Name_Array :=
        [others => Ops.To_Unbounded_String ("")];
      Count : constant Natural :=
        Natural'Min (Targets'Length, Max_Args_Per_Group);
   begin
      --  Copy targets to fixed-size internal array
      for I in 1 .. Count loop
         Internal_Targets (I) := Targets (Targets'First + I - 1);
      end loop;

      if Registry.Extended_Rule_Count < Max_Extended_Rules then
         Registry.Extended_Rule_Count := Registry.Extended_Rule_Count + 1;
         Registry.Extended_Rules (Registry.Extended_Rule_Count) :=
           (Kind          => Requires_If_All,
            Source        => To_Name (Source),
            Source_Value  => To_Name (Source_Value),
            Targets       => Internal_Targets,
            Target_Count  => Count,
            Error_Message => Ops.To_Unbounded_String (""));
      end if;
   end Add_Requires_If_All;

   procedure Add_Conflicts_If
     (Registry     : in Out Relationship_Registry;
      Source       : String;
      Source_Value : String;
      Target       : String)
   is
      Targets : constant Argument_Name_Array :=
        [1 => To_Name (Target),
         others => Ops.To_Unbounded_String ("")];
   begin
      if Registry.Extended_Rule_Count < Max_Extended_Rules then
         Registry.Extended_Rule_Count := Registry.Extended_Rule_Count + 1;
         Registry.Extended_Rules (Registry.Extended_Rule_Count) :=
           (Kind          => Conflicts_If,
            Source        => To_Name (Source),
            Source_Value  => To_Name (Source_Value),
            Targets       => Targets,
            Target_Count  => 1,
            Error_Message => Ops.To_Unbounded_String (""));
      end if;
   end Add_Conflicts_If;

   ---------------------------------------------------------------------------
   --  Custom Validator API Implementation
   ---------------------------------------------------------------------------

   procedure Add_Custom_Validator
     (Registry  : in Out Relationship_Registry;
      Validator : Custom_Validator_Function)
   is
   begin
      if Registry.Validator_Count < Max_Custom_Validators then
         Registry.Validator_Count := Registry.Validator_Count + 1;
         Registry.Custom_Validators (Registry.Validator_Count) := Validator;
      end if;
   end Add_Custom_Validator;

   ---------------------------------------------------------------------------
   --  Error Message Customization
   ---------------------------------------------------------------------------

   procedure Set_Group_Error_Message
     (Registry : in Out Relationship_Registry;
      Message  : String)
   is
   begin
      if Registry.Group_Count > 0 then
         Registry.Groups (Registry.Group_Count).Error_Message := To_Name (Message);
      end if;
   end Set_Group_Error_Message;

   procedure Set_Rule_Error_Message
     (Registry : in Out Relationship_Registry;
      Message  : String)
   is
   begin
      if Registry.Rule_Count > 0 then
         Registry.Rules (Registry.Rule_Count).Error_Message := To_Name (Message);
      end if;
   end Set_Rule_Error_Message;

   procedure Set_Extended_Rule_Error_Message
     (Registry : in Out Relationship_Registry;
      Message  : String)
   is
   begin
      if Registry.Extended_Rule_Count > 0 then
         Registry.Extended_Rules (Registry.Extended_Rule_Count).Error_Message :=
           To_Name (Message);
      end if;
   end Set_Extended_Rule_Error_Message;

   ---------------------------------------------------------------------------
   --  Group Validation
   ---------------------------------------------------------------------------

   procedure Validate_Group
     (Group      : Argument_Group;
      Is_Present : not null Argument_Present_Function;
      Result     : in out Aggregate_Result)
   is
      Has_Custom_Message : constant Boolean := not Is_Empty (Group.Error_Message);
      Present_Count      : Natural := 0;
      Present_Names      : Argument_Name_Array;
      Present_Index      : Natural := 0;
   begin
      --  Count how many arguments are present
      for I in 1 .. Group.Arg_Count loop
         if Is_Present (From_Name (Group.Args (I))) then
            Present_Count := Present_Count + 1;
            Present_Index := Present_Index + 1;
            Present_Names (Present_Index) := Group.Args (I);
         end if;
      end loop;

      case Group.Kind is
         when Mutually_Exclusive =>
            --  Error if more than one is present
            if Present_Count > 1 then
               if Has_Custom_Message then
                  Add_Error (Result, From_Name (Group.Error_Message));
               else
                  --  Report which options conflict
                  Add_Error (Result,
                    "Options '--" & From_Name (Present_Names (1)) &
                    "' and '--" & From_Name (Present_Names (2)) &
                    "' cannot be used together.");
               end if;
            end if;

         when One_Required =>
            --  Error if none are present
            if Present_Count = 0 then
               if Has_Custom_Message then
                  Add_Error (Result, From_Name (Group.Error_Message));
               else
                  --  Build list of options using simple concatenation
                  declare
                     Msg : String (1 .. 1024);
                     Len : Natural := 0;
                     Prefix : constant String := "At least one of these options is required: ";
                  begin
                     --  Copy prefix
                     Msg (1 .. Prefix'Length) := Prefix;
                     Len := Prefix'Length;

                     for I in 1 .. Group.Arg_Count loop
                        declare
                           Arg_Name : constant String := From_Name (Group.Args (I));
                        begin
                           if I > 1 then
                              Msg (Len + 1 .. Len + 2) := ", ";
                              Len := Len + 2;
                           end if;
                           Msg (Len + 1 .. Len + 2) := "--";
                           Len := Len + 2;
                           Msg (Len + 1 .. Len + Arg_Name'Length) := Arg_Name;
                           Len := Len + Arg_Name'Length;
                        end;
                     end loop;

                     Add_Error (Result, Msg (1 .. Len));
                  end;
               end if;
            end if;

         when Co_Occurring =>
            --  Error if some but not all are present
            if Present_Count > 0 and then Present_Count < Group.Arg_Count then
               if Has_Custom_Message then
                  Add_Error (Result, From_Name (Group.Error_Message));
               else
                  --  Build list of missing options
                  declare
                     Msg : String (1 .. 1024);
                     Len : Natural := 0;
                     Prefix : constant String := "Options must be used together. Missing: ";
                     First : Boolean := True;
                  begin
                     --  Copy prefix
                     Msg (1 .. Prefix'Length) := Prefix;
                     Len := Prefix'Length;

                     for I in 1 .. Group.Arg_Count loop
                        if not Is_Present (From_Name (Group.Args (I))) then
                           declare
                              Arg_Name : constant String := From_Name (Group.Args (I));
                           begin
                              if not First then
                                 Msg (Len + 1 .. Len + 2) := ", ";
                                 Len := Len + 2;
                              end if;
                              First := False;
                              Msg (Len + 1 .. Len + 2) := "--";
                              Len := Len + 2;
                              Msg (Len + 1 .. Len + Arg_Name'Length) := Arg_Name;
                              Len := Len + Arg_Name'Length;
                           end;
                        end if;
                     end loop;

                     Add_Error (Result, Msg (1 .. Len));
                  end;
               end if;
            end if;
      end case;
   end Validate_Group;

   ---------------------------------------------------------------------------
   --  Rule Validation
   ---------------------------------------------------------------------------

   procedure Validate_Rule
     (Rule       : Relationship_Rule;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function;
      Result     : in Out Aggregate_Result)
   is
      Source_Name        : constant String := From_Name (Rule.Source);
      Target_Name        : constant String := From_Name (Rule.Target);
      Has_Custom_Message : constant Boolean := not Is_Empty (Rule.Error_Message);
   begin
      case Rule.Kind is
         when Requires =>
            --  If source is present, target must be present
            if Is_Present (Source_Name) then
               if not Is_Present (Target_Name) then
                  if Has_Custom_Message then
                     Add_Error (Result, From_Name (Rule.Error_Message));
                  else
                     Add_Error (Result,
                       "Option '--" & Source_Name & "' requires '--" &
                       Target_Name & "' to be specified.");
                  end if;
               end if;
            end if;

         when Conflicts =>
            --  Bidirectional: if either is present, the other must NOT be
            if Is_Present (Source_Name) and then Is_Present (Target_Name) then
               if Has_Custom_Message then
                  Add_Error (Result, From_Name (Rule.Error_Message));
               else
                  Add_Error (Result,
                    "Options '--" & Source_Name & "' and '--" &
                    Target_Name & "' cannot be used together.");
               end if;
            end if;

         when Requires_If =>
            --  If source=value, target must be present
            if Is_Present (Source_Name) and then Get_Value /= null then
               declare
                  Actual_Value   : constant String := Get_Value (Source_Name);
                  Required_Value : constant String := From_Name (Rule.Source_Value);
               begin
                  --  Case-insensitive comparison for enum values
                  if Equals_Case_Insensitive (Actual_Value, Required_Value) then
                     if not Is_Present (Target_Name) then
                        if Has_Custom_Message then
                           Add_Error (Result, From_Name (Rule.Error_Message));
                        else
                           Add_Error (Result,
                             "Option '--" & Source_Name & "=" & Required_Value &
                             "' requires '--" & Target_Name & "' to be specified.");
                        end if;
                     end if;
                  end if;
               end;
            end if;
      end case;
   end Validate_Rule;

   ---------------------------------------------------------------------------
   --  Extended Rule Validation
   ---------------------------------------------------------------------------

   procedure Validate_Extended_Rule
     (Rule       : Extended_Rule;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function;
      Result     : in Out Aggregate_Result)
   is
      Source_Name        : constant String := From_Name (Rule.Source);
      Required_Value     : constant String := From_Name (Rule.Source_Value);
      Has_Custom_Message : constant Boolean := not Is_Empty (Rule.Error_Message);
   begin
      --  Only check if source is present and has the required value
      if not Is_Present (Source_Name) then
         return;
      end if;

      if Get_Value = null then
         return;
      end if;

      declare
         Actual_Value : constant String := Get_Value (Source_Name);
      begin
         --  Case-insensitive comparison for enum values
         if not Equals_Case_Insensitive (Actual_Value, Required_Value) then
            return;
         end if;
      end;

      --  Condition is met - check targets based on rule kind
      case Rule.Kind is
         when Requires_If_All =>
            --  All targets must be present
            declare
               Missing_Count : Natural := 0;
               Msg           : String (1 .. 1024);
               Len           : Natural := 0;
               Prefix        : constant String :=
                 "Option '--" & Source_Name & "=" & Required_Value &
                 "' requires: ";
               First         : Boolean := True;
            begin
               --  Count missing targets
               for I in 1 .. Rule.Target_Count loop
                  if not Is_Present (From_Name (Rule.Targets (I))) then
                     Missing_Count := Missing_Count + 1;
                  end if;
               end loop;

               if Missing_Count > 0 then
                  if Has_Custom_Message then
                     Add_Error (Result, From_Name (Rule.Error_Message));
                  else
                     --  Build error message with missing options
                     Msg (1 .. Prefix'Length) := Prefix;
                     Len := Prefix'Length;

                     for I in 1 .. Rule.Target_Count loop
                        if not Is_Present (From_Name (Rule.Targets (I))) then
                           declare
                              Target_Name : constant String :=
                                From_Name (Rule.Targets (I));
                           begin
                              if not First then
                                 Msg (Len + 1 .. Len + 2) := ", ";
                                 Len := Len + 2;
                              end if;
                              First := False;
                              Msg (Len + 1 .. Len + 2) := "--";
                              Len := Len + 2;
                              Msg (Len + 1 .. Len + Target_Name'Length) :=
                                Target_Name;
                              Len := Len + Target_Name'Length;
                           end;
                        end if;
                     end loop;

                     Add_Error (Result, Msg (1 .. Len));
                  end if;
               end if;
            end;

         when Conflicts_If =>
            --  Target must NOT be present
            declare
               Target_Name : constant String := From_Name (Rule.Targets (1));
            begin
               if Is_Present (Target_Name) then
                  if Has_Custom_Message then
                     Add_Error (Result, From_Name (Rule.Error_Message));
                  else
                     Add_Error (Result,
                       "Option '--" & Source_Name & "=" & Required_Value &
                       "' cannot be used with '--" & Target_Name & "'.");
                  end if;
               end if;
            end;
      end case;
   end Validate_Extended_Rule;

   ---------------------------------------------------------------------------
   --  Main Validation Function
   ---------------------------------------------------------------------------

   function Validate_Relationships
     (Registry   : Relationship_Registry;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function := null)
     return Aggregate_Result
   is
      Result : Aggregate_Result := Create_Aggregate;
   begin
      --  Validate all groups
      for I in 1 .. Registry.Group_Count loop
         Validate_Group (Registry.Groups (I), Is_Present, Result);
      end loop;

      --  Validate all basic rules
      for I in 1 .. Registry.Rule_Count loop
         Validate_Rule (Registry.Rules (I), Is_Present, Get_Value, Result);
      end loop;

      --  Validate all extended rules (Requires_If_All, Conflicts_If)
      for I in 1 .. Registry.Extended_Rule_Count loop
         Validate_Extended_Rule
           (Registry.Extended_Rules (I), Is_Present, Get_Value, Result);
      end loop;

      --  Run custom validators
      for I in 1 .. Registry.Validator_Count loop
         if Registry.Custom_Validators (I) /= null then
            Registry.Custom_Validators (I) (Is_Present, Get_Value, Result);
         end if;
      end loop;

      return Result;
   end Validate_Relationships;

   ---------------------------------------------------------------------------
   --  Query Functions
   ---------------------------------------------------------------------------

   function Group_Count (Registry : Relationship_Registry) return Natural is
   begin
      return Registry.Group_Count;
   end Group_Count;

   function Rule_Count (Registry : Relationship_Registry) return Natural is
   begin
      return Registry.Rule_Count;
   end Rule_Count;

   function Extended_Rule_Count
     (Registry : Relationship_Registry) return Natural
   is
   begin
      return Registry.Extended_Rule_Count;
   end Extended_Rule_Count;

   function Validator_Count (Registry : Relationship_Registry) return Natural is
   begin
      return Registry.Validator_Count;
   end Validator_Count;

end Aclida.CLI.Validation.Relationships;
