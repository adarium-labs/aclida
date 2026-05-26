-------------------------------------------------------------------------------
--  Aclida.CLI.Command - Hierarchical Command Structure (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-CMD-001)
--    @relation(FUNC-CMD-002)
--    @relation(FUNC-CMD-003)
--    @relation(FUNC-CMD-008)
--    @relation(FUNC-CMD-006)
--    @relation(FUNC-CMD-007)
--    @relation(FUNC-PARSE-006)

with Ada.Characters.Handling;

package body Aclida.CLI.Command
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Case-insensitive string comparison
   function Equal_Case_Insensitive (Left, Right : String_Type) return Boolean is
      L_Len : constant Natural := Length (Left);
   begin
      if L_Len /= Length (Right) then
         return False;
      end if;

      for I in 1 .. L_Len loop
         if Ada.Characters.Handling.To_Lower (Element (Left, I))
           /= Ada.Characters.Handling.To_Lower (Element (Right, I))
         then
            return False;
         end if;
      end loop;

      return True;
   end Equal_Case_Insensitive;

   ---------------------------------------------------------------------------
   --  Command Creation
   ---------------------------------------------------------------------------

   function Make_Command (Name : String_Type; Description : String_Type := Empty_String) return Command is
   begin
      return
        (Name                  => Name,
         Description           => Description,
         Long_Description      => Empty_String,
         Aliases               => Alias_Vectors.Empty_Vector (Max_Aliases),
         Category              => Empty_String,
         Parent_Id             => No_Command,
         Subcommands           => Subcommand_Vectors.Empty_Vector (Max_Subcommands),
         Options               => Par.Option_Vectors.Empty_Vector (Par.Max_Options),
         Prerequisites         =>
           Aclida.CLI.Prerequisites.Prerequisite_Vectors.Empty_Vector
             (Aclida.CLI.Prerequisites.Max_Prerequisites_Per_Command),
         Is_Root               => False,
         Mode                  => Mode_Normal,
         Deprecated            => False,
         Deprecated_Msg        => Empty_String,
         Hidden                => False,
         Unknown_Mode          => Par.Mode_Strict,
         Unknown_Mode_Override => False);
   end Make_Command;

   function Make_Root_Command (Name : String_Type; Description : String_Type := Empty_String) return Command is
      Cmd : Command := Make_Command (Name, Description);
   begin
      Cmd.Is_Root := True;
      return Cmd;
   end Make_Root_Command;

   function Make_Direct_Command (Name : String_Type; Description : String_Type := Empty_String) return Command is
      Cmd : Command := Make_Command (Name, Description);
   begin
      Cmd.Mode := Mode_Direct;
      return Cmd;
   end Make_Direct_Command;

   function Make_Hybrid_Command (Name : String_Type; Description : String_Type := Empty_String) return Command is
      Cmd : Command := Make_Command (Name, Description);
   begin
      Cmd.Mode := Mode_Hybrid;
      return Cmd;
   end Make_Hybrid_Command;

   ---------------------------------------------------------------------------
   --  Command Property Accessors
   ---------------------------------------------------------------------------

   function Get_Subcommand_Id (Cmd : Command; Index : Positive) return Command_Id is
   begin
      return Subcommand_Vectors.Element (Cmd.Subcommands, Index);
   end Get_Subcommand_Id;

   function Get_Alias (Cmd : Command; Index : Positive) return String is
   begin
      return To_Latin_1 (Alias_Vectors.Element (Cmd.Aliases, Index));
   end Get_Alias;

   function Get_Prerequisite
     (Cmd   : Command;
      Index : Positive)
      return Aclida.CLI.Prerequisites.Prerequisite_Definition
   is
   begin
      return Aclida.CLI.Prerequisites.Prerequisite_Vectors.Element
        (Cmd.Prerequisites, Index);
   end Get_Prerequisite;

   ---------------------------------------------------------------------------
   --  Command Modification
   ---------------------------------------------------------------------------

   procedure Add_Alias (Cmd : in out Command; Alias : String_Type) is
   begin
      Alias_Vectors.Append (Cmd.Aliases, Alias);
   end Add_Alias;

   procedure Add_Option (Cmd : in out Command; Opt : Par.Option_Def) is
   begin
      Par.Option_Vectors.Append (Cmd.Options, Opt);
   end Add_Option;

   procedure Add_Prerequisite
     (Cmd  : in out Command;
      Item : Aclida.CLI.Prerequisites.Prerequisite_Definition)
   is
   begin
      Aclida.CLI.Prerequisites.Prerequisite_Vectors.Append (Cmd.Prerequisites, Item);
   end Add_Prerequisite;

   procedure Set_Parent (Cmd : in out Command; Parent_Id : Command_Id_Extended) is
   begin
      Cmd.Parent_Id := Parent_Id;
   end Set_Parent;

   procedure Set_Mode (Cmd : in out Command; Mode : Command_Mode) is
   begin
      Cmd.Mode := Mode;
   end Set_Mode;

   procedure Set_Direct_Mode (Cmd : in out Command) is
   begin
      Cmd.Mode := Mode_Direct;
   end Set_Direct_Mode;

   procedure Set_Hybrid_Mode (Cmd : in out Command) is
   begin
      Cmd.Mode := Mode_Hybrid;
   end Set_Hybrid_Mode;

   procedure Set_Long_Description (Cmd : in out Command; Long_Description : String_Type) is
   begin
      Cmd.Long_Description := Long_Description;
   end Set_Long_Description;

   procedure Set_Deprecated (Cmd : in out Command; Message : String_Type := Empty_String) is
   begin
      Cmd.Deprecated := True;
      Cmd.Deprecated_Msg := Message;
   end Set_Deprecated;

   procedure Set_Hidden (Cmd : in out Command; Hidden : Boolean := True) is
   begin
      Cmd.Hidden := Hidden;
   end Set_Hidden;

   procedure Set_Category (Cmd : in out Command; Category : String_Type) is
   begin
      Cmd.Category := Category;
   end Set_Category;

   ---------------------------------------------------------------------------
   --  Command Name Matching
   ---------------------------------------------------------------------------

   function Matches_Name (Cmd : Command; Name : String_Type) return Boolean is
   begin
      --  Check primary name (case-insensitive)
      if Equal_Case_Insensitive (Cmd.Name, Name) then
         return True;
      end if;

      --  Check aliases
      for I in 1 .. Natural (Alias_Vectors.Length (Cmd.Aliases)) loop
         if Equal_Case_Insensitive (Alias_Vectors.Element (Cmd.Aliases, I), Name) then
            return True;
         end if;
      end loop;

      return False;
   end Matches_Name;

   ---------------------------------------------------------------------------
   --  Command Equality
   ---------------------------------------------------------------------------

   function Commands_Equal (Left, Right : Command) return Boolean is
   begin
      return Left.Name = Right.Name;
   end Commands_Equal;

   ---------------------------------------------------------------------------
   --  Command Registry
   ---------------------------------------------------------------------------

   function Create_Registry return Command_Registry is
   begin
      return (Commands => Command_Vectors.Empty_Vector (Max_Commands), Root_Id => No_Command);
   end Create_Registry;

   function Get_Command (Registry : Command_Registry; Id : Command_Id) return Command is
   begin
      return Command_Vectors.Element (Registry.Commands, Id);
   end Get_Command;

   ---------------------------------------------------------------------------
   --  Registry Modification
   ---------------------------------------------------------------------------

    procedure Add_Command (Registry : in out Command_Registry; Cmd : Command; Id : out Command_Id) is
       New_Index : constant Positive := Natural (Command_Vectors.Length (Registry.Commands)) + 1;
    begin
       Command_Vectors.Append (Registry.Commands, Cmd);
       Id := New_Index;

       --  If this is a root command and we don't have one, set it
       if Cmd.Is_Root and then Registry.Root_Id = No_Command then
          Registry.Root_Id := Command_Id_Extended (New_Index);
       end if;
    end Add_Command;

   procedure Add_Subcommand
     (Registry : in out Command_Registry; Parent_Id : Command_Id; Cmd : in out Command; Child_Id : out Command_Id)
   is
      Parent : Command := Get_Command (Registry, Parent_Id);
   begin
      --  Set parent reference in child
      Cmd.Parent_Id := Command_Id_Extended (Parent_Id);

      --  Add child to registry
      Add_Command (Registry, Cmd, Child_Id);

      --  Link child to parent
      Link_Subcommand (Parent, Child_Id);

      --  Update parent in registry
      Update_Command (Registry, Parent_Id, Parent);
   end Add_Subcommand;

   procedure Update_Command (Registry : in out Command_Registry; Id : Command_Id; Cmd : Command) is
   begin
      Command_Vectors.Replace_Element (Registry.Commands, Id, Cmd);
   end Update_Command;

   procedure Link_Subcommand (Parent : in out Command; Child_Id : Command_Id) is
   begin
      Subcommand_Vectors.Append (Parent.Subcommands, Child_Id);
   end Link_Subcommand;

   ---------------------------------------------------------------------------
   --  Command Navigation
   ---------------------------------------------------------------------------

   function Find_Subcommand
     (Registry : Command_Registry; Parent_Id : Command_Id; Name : String_Type) return Command_Id_Extended
   is
      Parent : constant Command := Get_Command (Registry, Parent_Id);
      Sub_Id : Command_Id;
      Sub    : Command;
   begin
      for I in 1 .. Subcommand_Count (Parent) loop
         Sub_Id := Get_Subcommand_Id (Parent, I);
         Sub := Get_Command (Registry, Sub_Id);

         if Matches_Name (Sub, Name) then
            return Command_Id_Extended (Sub_Id);
         end if;
      end loop;

      return No_Command;
   end Find_Subcommand;

   function Get_Parent_Command (Registry : Command_Registry; Id : Command_Id) return Command_Id_Extended is
      Cmd : constant Command := Get_Command (Registry, Id);
   begin
      return Cmd.Parent_Id;
   end Get_Parent_Command;

   function Has_Circular_Dependency
     (Registry : Command_Registry; Parent_Id : Command_Id; New_Child_Id : Command_Id) return Boolean
   is
      Current : Command_Id_Extended := Command_Id_Extended (Parent_Id);
      Depth   : Natural := 0;
   begin
      --  Walk up the parent chain to check if New_Child_Id is an ancestor
      while Current /= No_Command and then Depth < Max_Path_Depth loop
         if Current = Command_Id_Extended (New_Child_Id) then
            return True;  --  Circular dependency detected

         end if;

         Current := Get_Parent_Command (Registry, Command_Id (Current));
         Depth := Depth + 1;
      end loop;

      return False;
   end Has_Circular_Dependency;

   ---------------------------------------------------------------------------
   --  Command Path
   ---------------------------------------------------------------------------

   function Path_Element (Path : Command_Path; Index : Positive) return Command_Id is
   begin
      return Path_Vectors.Element (Path, Index);
   end Path_Element;

   function Path_Leaf (Path : Command_Path) return Command_Id is
   begin
      return Path_Vectors.Element (Path, Natural (Path_Vectors.Length (Path)));
   end Path_Leaf;

   ---------------------------------------------------------------------------
   --  Resolution Result Construction
   ---------------------------------------------------------------------------

   function Resolution_Success_Result (Path : Command_Path; Remaining_Args : Natural) return Resolution_Result is
   begin
      return
        (Status         => Resolution_Success,
         Path           => Path,
         Remaining_Args => Remaining_Args,
         Error_Name     => Empty_String,
         Error_Position => 0);
   end Resolution_Success_Result;

   function Resolution_Error_Result
     (Status : Resolution_Status; Name : String_Type := Empty_String; Position : Natural := 0) return Resolution_Result
   is
   begin
      return
        (Status         => Status,
         Path           => Path_Vectors.Empty_Vector (Max_Path_Depth),
         Remaining_Args => 0,
         Error_Name     => Name,
         Error_Position => Position);
   end Resolution_Error_Result;

   ---------------------------------------------------------------------------
   --  Command Resolution
   ---------------------------------------------------------------------------

   function Resolve_Command
     (Registry : Command_Registry; Tree : AST.Parse_Tree; Implicit_Root : Boolean := True) return Resolution_Result
   is
      Path        : Command_Path (Max_Path_Depth);
      Current_Id  : Command_Id_Extended := Registry.Root_Id;
      Arg_Index   : Positive := 1;
      Found_Id    : Command_Id_Extended;
      Current_Cmd : Command;
   begin
      --  Check for root command
      if Registry.Root_Id = No_Command then
         return Resolution_Error_Result (Resolution_No_Root);
      end if;

      --  Add root to path
      Path_Vectors.Append (Path, Command_Id (Registry.Root_Id));

      --  No arguments means just the root command
      if Tree.Argument_Count = 0 then
         return Resolution_Success_Result (Path, 1);
      end if;

      --  If not implicit root, first argument must match root name
      if not Implicit_Root then
         declare
            First_Arg : constant String_Type := To_String_Type (AST.Get_Argument (Tree, 1));
            Root_Cmd  : constant Command := Get_Command (Registry, Command_Id (Registry.Root_Id));
         begin
            if not Matches_Name (Root_Cmd, First_Arg) then
               return Resolution_Error_Result (Resolution_Unknown_Cmd, First_Arg, 1);
            end if;
            Arg_Index := 2;  --  Start from second argument
         end;
      end if;

      --  Check if current command is in direct mode (FUNC-CMD-006) @relation(FUNC-CMD-006)
      --  Direct mode: skip all subcommand resolution, treat args as positional
      Current_Cmd := Get_Command (Registry, Command_Id (Current_Id));
      if Current_Cmd.Mode = Mode_Direct then
         return Resolution_Success_Result (Path, Arg_Index);
      end if;

      --  Resolve each argument as a subcommand (Normal and Hybrid modes)
      while Arg_Index <= Tree.Argument_Count and then Path_Vectors.Length (Path) < Max_Path_Depth loop
         --  Get argument value and convert to String_Type
         declare
            Arg_Str  : constant String := AST.Get_Argument (Tree, Arg_Index);
            Arg_Name : constant String_Type := To_String_Type (Arg_Str);
         begin
            --  Try to find matching subcommand
            Found_Id := Find_Subcommand (Registry, Command_Id (Current_Id), Arg_Name);

            if Found_Id = No_Command then
               --  No matching subcommand - this argument is not a command
               --  For both Normal and Hybrid modes, treat as positional arg
               return Resolution_Success_Result (Path, Arg_Index);
            end if;

            --  Found subcommand - add to path and continue
            Path_Vectors.Append (Path, Command_Id (Found_Id));
            Current_Id := Found_Id;
            Arg_Index := Arg_Index + 1;

            --  Check if new current command is in direct mode
            Current_Cmd := Get_Command (Registry, Command_Id (Current_Id));
            if Current_Cmd.Mode = Mode_Direct then
               --  Direct mode command reached - stop resolution
               return Resolution_Success_Result (Path, Arg_Index);
            end if;
         end;
      end loop;

      --  All arguments processed or max depth reached
      return Resolution_Success_Result (Path, Arg_Index);
   end Resolve_Command;

   function Resolve_Arguments
     (Registry : Command_Registry; Arguments : Alias_Vector; Implicit_Root : Boolean := True) return Resolution_Result
   is
      Path        : Command_Path (Max_Path_Depth);
      Current_Id  : Command_Id_Extended := Registry.Root_Id;
      Found_Id    : Command_Id_Extended;
      Current_Cmd : Command;
   begin
      --  Check for root command
      if Registry.Root_Id = No_Command then
         return Resolution_Error_Result (Resolution_No_Root);
      end if;

      --  Add root to path
      Path_Vectors.Append (Path, Command_Id (Registry.Root_Id));

      --  No arguments means just the root command
      if Alias_Vectors.Is_Empty (Arguments) then
         return Resolution_Success_Result (Path, 1);
      end if;

      --  Starting index for resolution
      declare
         Start_Index : Positive := 1;
      begin
         --  If not implicit root, first argument must match root name
         if not Implicit_Root then
            declare
               First_Arg : constant String_Type := Alias_Vectors.Element (Arguments, 1);
               Root_Cmd  : constant Command := Get_Command (Registry, Command_Id (Registry.Root_Id));
            begin
               if not Matches_Name (Root_Cmd, First_Arg) then
                  return Resolution_Error_Result (Resolution_Unknown_Cmd, First_Arg, 1);
               end if;
               Start_Index := 2;
            end;
         end if;

         --  Check if current command is in direct mode (FUNC-CMD-006) @relation(FUNC-CMD-006)
         Current_Cmd := Get_Command (Registry, Command_Id (Current_Id));
         if Current_Cmd.Mode = Mode_Direct then
            return Resolution_Success_Result (Path, Start_Index);
         end if;

         --  Resolve each argument as a subcommand (Normal and Hybrid modes)
         for I in Start_Index .. Natural (Alias_Vectors.Length (Arguments)) loop
            exit when Path_Vectors.Length (Path) >= Max_Path_Depth;

            declare
               Arg : constant String_Type := Alias_Vectors.Element (Arguments, I);
            begin
               --  Try to find matching subcommand
               Found_Id := Find_Subcommand (Registry, Command_Id (Current_Id), Arg);

               if Found_Id = No_Command then
                  --  No matching subcommand - treat as positional arg
                  return Resolution_Success_Result (Path, I);
               end if;

               --  Found subcommand - add to path and continue
               Path_Vectors.Append (Path, Command_Id (Found_Id));
               Current_Id := Found_Id;

               --  Check if new current command is in direct mode
               Current_Cmd := Get_Command (Registry, Command_Id (Current_Id));
               if Current_Cmd.Mode = Mode_Direct then
                  return Resolution_Success_Result (Path, I + 1);
               end if;
            end;
         end loop;

         --  All arguments processed
         return Resolution_Success_Result (Path, Natural (Alias_Vectors.Length (Arguments)) + 1);
      end;
   end Resolve_Arguments;

end Aclida.CLI.Command;
