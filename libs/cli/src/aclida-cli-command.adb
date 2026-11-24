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

package body Aclida.CLI.Command
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Case-insensitive string comparison
   function Equal_Case_Insensitive (Left, Right : String_Type) return Boolean is
   begin
      return Simple_To_Lower (Left) = Simple_To_Lower (Right);
   end Equal_Case_Insensitive;

   ---------------------------------------------------------------------------
   --  Command Creation
   ---------------------------------------------------------------------------

   function Make_Command (Name : String_Type; Description : String_Type := Empty_String) return Command is
   begin
      return
        (Name                       => Name,
         Description                => Description,
         Long_Description           => Empty_String,
         Aliases                    => Alias_Vectors.Empty_Vector (Max_Aliases),
         Category                   => null,
         Parent_Id                  => No_Command,
         Subcommands                => Subcommand_Vectors.Empty_Vector (Max_Subcommands),
         Options                    => Par.Option_Vectors.Empty_Vector (Par.Max_Options),
         Exit_Codes                 =>
           (Entries         => Exit_Code_Vectors.Empty_Vector (Max_Exit_Codes),
            Style_Installed => Style_None),
         Prerequisites              =>
           Aclida.CLI.Prerequisites.Prerequisite_Vectors.Empty_Vector
             (Aclida.CLI.Prerequisites.Max_Prerequisites_Per_Command),
         Is_Root                    => False,
         Mode                       => Mode_Normal,
         Deprecated                 => False,
         Deprecated_Msg             => Empty_String,
         Hidden                     => False,
         Unknown_Mode               => Par.Mode_Strict,
         Unknown_Mode_Override      => False,
         Collected_Warning          => True,
         Collected_Warning_Override => False);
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

   --  Create a help-only topic (REQ-TOPIC-002) @relation(REQ-TOPIC-002) @relation(REQ-TOPIC-003)
   function Make_Topic
     (Name : String_Type; Description : String_Type := Empty_String; Long_Description : String_Type := Empty_String)
      return Command
   is
      Cmd : Command := Make_Command (Name, Description);
   begin
      Cmd.Long_Description := Long_Description;
      Cmd.Mode := Mode_Topic;
      return Cmd;
   end Make_Topic;

   ---------------------------------------------------------------------------
   --  Command Property Accessors
   ---------------------------------------------------------------------------

   function Get_Subcommand_Id (Cmd : Command; Index : Positive) return Command_Id is
   begin
      return Subcommand_Vectors.Element (Cmd.Subcommands, Index);
   end Get_Subcommand_Id;

   function Get_Alias (Cmd : Command; Index : Positive) return String_Type is
   begin
      return Alias_Vectors.Element (Cmd.Aliases, Index);
   end Get_Alias;

   function Get_Prerequisite (Cmd : Command; Index : Positive) return Aclida.CLI.Prerequisites.Prerequisite_Definition
   is
   begin
      return Aclida.CLI.Prerequisites.Prerequisite_Vectors.Element (Cmd.Prerequisites, Index);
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

   function Get_Option_Definition (Cmd : Command; Index : Positive) return Par.Option_Def is
   begin
      return Par.Option_Vectors.Element (Cmd.Options, Index);
   end Get_Option_Definition;

   procedure Replace_Option_Definition (Cmd : in out Command; Index : Positive; Opt : Par.Option_Def) is
   begin
      Par.Option_Vectors.Replace_Element (Cmd.Options, Index, Opt);
   end Replace_Option_Definition;

   procedure Add_Prerequisite (Cmd : in out Command; Item : Aclida.CLI.Prerequisites.Prerequisite_Definition) is
   begin
      Aclida.CLI.Prerequisites.Prerequisite_Vectors.Append (Cmd.Prerequisites, Item);
   end Add_Prerequisite;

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

   procedure Set_Category (Cmd : in out Command; Category : Aclida.CLI.Arguments.Category_Access) is
   begin
      Cmd.Category := Category;
   end Set_Category;

         procedure Set_Unknown_Mode (Cmd : in out Command; Mode : Par.Unknown_Parameter_Mode) is
   begin
      Cmd.Unknown_Mode := Mode;
      Cmd.Unknown_Mode_Override := True;
   end Set_Unknown_Mode;

         procedure Set_Collected_Warning (Cmd : in out Command; Enabled : Boolean) is
   begin
      Cmd.Collected_Warning := Enabled;
      Cmd.Collected_Warning_Override := True;
   end Set_Collected_Warning;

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

   ---------------------------------------------------------------------------
   --  Exit Code Declarations @relation(REQ-EXIT-002) @relation(REQ-EXIT-004)
   ---------------------------------------------------------------------------

   procedure Add_Exit_Code (Cmd : in out Command; Code : Exit_Code; Description : String_Type) is
      Idx  : Natural := Natural (Exit_Code_Vectors.First_Index (Cmd.Exit_Codes.Entries));
      Last : constant Natural := Natural (Exit_Code_Vectors.Last_Index (Cmd.Exit_Codes.Entries));
   begin
      while Idx <= Last loop
         if Exit_Code_Vectors.Element (Cmd.Exit_Codes.Entries, Idx).Code = Code then
            --  Redeclaration: replace the description (last-write-wins) and
            --  clear the bundle flag (explicit declaration takes over).
            declare
               Existing : Exit_Code_Entry := Exit_Code_Vectors.Element (Cmd.Exit_Codes.Entries, Idx);
            begin
               Existing.Description := Description;
               Existing.From_Style := False;
               Exit_Code_Vectors.Replace_Element (Cmd.Exit_Codes.Entries, Idx, Existing);
            end;
            return;
         end if;
         Idx := Idx + 1;
      end loop;
      Exit_Code_Vectors.Append (Cmd.Exit_Codes.Entries, (Code, Description, False));
   end Add_Exit_Code;

   procedure Add_Exit_Code
     (Cmd : in out Command; Code : Exit_Code; Description : String_Type; Status : out Exit_Code_Declaration_Status) is
   begin
      --  Reservation first, then capacity: a reserved code is rejected even
      --  on a full table; a new code on a full table is rejected before the
      --  caller-proved procedure (whose Pre the overload must not violate)
      --  can be called.  A redeclaration is not a new code and succeeds.
      if Aclida.Defaults.Is_Reserved_Exit_Code (Code) then
         Status := Rejected_Reserved;
         return;
      end if;
      if not Has_Exit_Code (Cmd, Code) and then Get_Exit_Code_Count (Cmd) >= Max_Exit_Codes then
         Status := Rejected_Capacity;
         return;
      end if;
      Add_Exit_Code (Cmd, Code, Description);
      Status := Declared;
   end Add_Exit_Code;

   function Has_Exit_Code (Cmd : Command; Code : Exit_Code) return Boolean is
      Idx  : Natural := Natural (Exit_Code_Vectors.First_Index (Cmd.Exit_Codes.Entries));
      Last : constant Natural := Natural (Exit_Code_Vectors.Last_Index (Cmd.Exit_Codes.Entries));
   begin
      while Idx <= Last loop
         if Exit_Code_Vectors.Element (Cmd.Exit_Codes.Entries, Idx).Code = Code then
            return True;
         end if;
         Idx := Idx + 1;
      end loop;
      return False;
   end Has_Exit_Code;

   function Get_Exit_Code_Entry (Cmd : Command; Index : Positive) return Exit_Code_Entry is
   begin
      return Exit_Code_Vectors.Element (Cmd.Exit_Codes.Entries, Index);
   end Get_Exit_Code_Entry;

   --  Remove every entry installed by a previous Set_Exit_Code_Style call
   --  (the From_Style flag identifies them).  Invoked before installing a
   --  new bundle.  Internal helper for Set_Exit_Code_Style.
   procedure Remove_Style_Bundle (Cmd : in out Command) is
      Kept : Exit_Code_Vector (Max_Exit_Codes) := Exit_Code_Vectors.Empty_Vector (Max_Exit_Codes);
      Last : constant Natural := Natural (Exit_Code_Vectors.Last_Index (Cmd.Exit_Codes.Entries));
   begin
      for Idx in 1 .. Last loop
         declare
            E : constant Exit_Code_Entry := Exit_Code_Vectors.Element (Cmd.Exit_Codes.Entries, Idx);
         begin
            if not E.From_Style then
               Exit_Code_Vectors.Append (Kept, E);
            end if;
         end;
      end loop;
      Cmd.Exit_Codes.Entries := Kept;
   end Remove_Style_Bundle;

   --  Install one bundle entry with the From_Style flag set, without ever
   --  clobbering an explicit Add_Exit_Code declaration (From_Style = False).
   --  Internal helper for Set_Exit_Code_Style.
   procedure Install_Style_Entry (Cmd : in out Command; Code : Exit_Code; Description : String_Type) is
      Idx  : Natural := Natural (Exit_Code_Vectors.First_Index (Cmd.Exit_Codes.Entries));
      Last : constant Natural := Natural (Exit_Code_Vectors.Last_Index (Cmd.Exit_Codes.Entries));
   begin
      while Idx <= Last loop
         if Exit_Code_Vectors.Element (Cmd.Exit_Codes.Entries, Idx).Code = Code then
            if not Exit_Code_Vectors.Element (Cmd.Exit_Codes.Entries, Idx).From_Style then
               --  Explicit declaration wins: the bundle must not clobber it.
               return;
            end if;
            declare
               Styled : Exit_Code_Entry := Exit_Code_Vectors.Element (Cmd.Exit_Codes.Entries, Idx);
            begin
               Styled.Description := Description;
               Styled.From_Style := True;
               Exit_Code_Vectors.Replace_Element (Cmd.Exit_Codes.Entries, Idx, Styled);
            end;
            exit;
         end if;
         Idx := Idx + 1;
      end loop;
      if Idx > Last then
         Exit_Code_Vectors.Append (Cmd.Exit_Codes.Entries, (Code, Description, True));
      end if;
   end Install_Style_Entry;

   procedure Set_Exit_Code_Style (Cmd : in out Command; Style : Exit_Code_Style) is
   begin
      Remove_Style_Bundle (Cmd);
      Cmd.Exit_Codes.Style_Installed := Style;
      case Style is
         when Style_None     =>
            null;

         when Style_Plain    =>
            Install_Style_Entry (Cmd, Aclida.Defaults.Exit_Success, To_String_Type ("Success"));
            Install_Style_Entry (Cmd, Aclida.Defaults.Exit_Failure, To_String_Type ("General failure"));
            Install_Style_Entry (Cmd, Aclida.Defaults.Exit_Usage_Error, To_String_Type ("Usage error"));
            Install_Style_Entry (Cmd, Aclida.Defaults.Exit_Internal, To_String_Type ("Internal error"));
            Install_Style_Entry (Cmd, Aclida.Defaults.Exit_Hook_Rejected, To_String_Type ("Rejected by a hook"));

         when Style_Sysexits =>
            Install_Style_Entry (Cmd, 64, To_String_Type ("Usage error (EX_USAGE)"));
            Install_Style_Entry (Cmd, 65, To_String_Type ("Data format error (EX_DATAERR)"));
            Install_Style_Entry (Cmd, 66, To_String_Type ("Input not found (EX_NOINPUT)"));
            Install_Style_Entry (Cmd, 67, To_String_Type ("User not found (EX_NOUSER)"));
            Install_Style_Entry (Cmd, 68, To_String_Type ("Host not found (EX_NOHOST)"));
            Install_Style_Entry (Cmd, 69, To_String_Type ("Service unavailable (EX_UNAVAILABLE)"));
            Install_Style_Entry (Cmd, 70, To_String_Type ("Internal software error (EX_SOFTWARE)"));
            Install_Style_Entry (Cmd, 71, To_String_Type ("Operating system error (EX_OSERR)"));
            Install_Style_Entry (Cmd, 72, To_String_Type ("Missing system file (EX_OSFILE)"));
            Install_Style_Entry (Cmd, 73, To_String_Type ("Cannot create output (EX_CANTCREAT)"));
            Install_Style_Entry (Cmd, 74, To_String_Type ("I/O error (EX_IOERR)"));
            Install_Style_Entry (Cmd, 75, To_String_Type ("Temporary failure (EX_TEMPFAIL)"));
            Install_Style_Entry (Cmd, 76, To_String_Type ("Protocol error (EX_PROTOCOL)"));
            Install_Style_Entry (Cmd, 77, To_String_Type ("Permission denied (EX_NOPERM)"));
            Install_Style_Entry (Cmd, 78, To_String_Type ("Configuration error (EX_CONFIG)"));
      end case;
   end Set_Exit_Code_Style;

   ---------------------------------------------------------------------------
   --  Command Registry
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Registry Modification
   ---------------------------------------------------------------------------

   --  Appends Cmd as the last registry entry.  The one place that grows the
   --  registry; every caller fixes the topology of Cmd first.
   procedure Append_Command (Registry : in out Command_Registry; Cmd : Command; Id : out Command_Id)
   with
     Pre  => Command_Count (Registry) < Max_Commands,
     Post =>
       Command_Count (Registry) = Command_Count (Registry)'Old + 1
       and then Natural (Id) = Command_Count (Registry)
       and then Commands_Equal (Get_Command (Registry, Id), Cmd)
       and then
         (for all I in 1 .. Command_Count (Registry)'Old =>
            Commands_Equal (Get_Command (Registry, Command_Id (I)), Get_Command (Registry'Old, Command_Id (I))))
   is
      New_Index : constant Positive := Natural (Command_Vectors.Length (Registry.Commands)) + 1;
   begin
      Command_Vectors.Append (Registry.Commands, Cmd);
      Id := New_Index;
   end Append_Command;

   --  Clears the registry in place: a fresh aggregate would be a temporary of
   --  the whole registry size (KI-037).
   procedure Initialize_Root (Registry : in out Command_Registry; Cmd : Command; Root_Id : out Command_Id) is
      Root : Command := Cmd;
   begin
      Root.Is_Root := True;
      Root.Parent_Id := No_Command;
      Subcommand_Vectors.Clear (Root.Subcommands);
      Command_Vectors.Clear (Registry.Commands);
      Registry.Root_Id := No_Command;
      Append_Command (Registry, Root, Root_Id);
      Registry.Root_Id := Command_Id_Extended (Root_Id);
   end Initialize_Root;

   procedure Add_Subcommand
     (Registry : in out Command_Registry; Parent_Id : Command_Id; Cmd : in out Command; Child_Id : out Command_Id)
   is
      Parent : Command := Get_Command (Registry, Parent_Id);
   begin
      Cmd.Is_Root := False;
      Cmd.Parent_Id := Command_Id_Extended (Parent_Id);
      Subcommand_Vectors.Clear (Cmd.Subcommands);
      Append_Command (Registry, Cmd, Child_Id);
      --  Helpers for the tree invariant: the root (ID 1) is untouched by the
      --  append, and a root parent keeps its No_Command parent after linking.
      pragma Assert (Get_Parent (Get_Command (Registry, 1)) = No_Command);
      Link_Subcommand (Parent, Child_Id);
      pragma Assert (if Parent_Id = 1 then Get_Parent (Parent) = No_Command);
      Command_Vectors.Replace_Element (Registry.Commands, Parent_Id, Parent);
   end Add_Subcommand;

   procedure Update_Command (Registry : in out Command_Registry; Id : Command_Id; Cmd : Command) is
      Stored : constant Command := Get_Command (Registry, Id);
      Kept   : Command := Cmd;
   begin
      Kept.Is_Root := Stored.Is_Root;
      Kept.Parent_Id := Stored.Parent_Id;
      Kept.Subcommands := Stored.Subcommands;
      Command_Vectors.Replace_Element (Registry.Commands, Id, Kept);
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
   begin
      --  Walk up the parent chain to check if New_Child_Id is an ancestor.  The
      --  tree invariant (Is_Tree) gives every parent a smaller ID, so the walk
      --  ends at the root (parent No_Command) with no depth cap that could miss
      --  a deep ancestor (llr_1_cmd.63).
      while Current /= No_Command loop
         pragma Loop_Invariant (Current = No_Command or else Natural (Current) in 1 .. Command_Count (Registry));
         pragma Loop_Variant (Decreases => Natural (Current));

         if Current = Command_Id_Extended (New_Child_Id) then
            return True;  --  Circular dependency detected
         end if;

         Current := Get_Parent_Command (Registry, Command_Id (Current));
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
      --  Only tokens before "--" may be command words @relation(FUNC-PARSE-006)
      Limit       : constant Natural := AST.Command_Word_Limit (Tree);
   begin
      --  Check for root command
      if Registry.Root_Id = No_Command then
         return Resolution_Error_Result (Resolution_No_Root);
      end if;

      --  Add root to path
      Path_Vectors.Append (Path, Command_Id (Registry.Root_Id));

      --  No candidate command words means just the root command; binding
      --  starts at token 1 (possibly the first operand after "--")
      if Limit = 0 then
         return Resolution_Success_Result (Path, 1);
      end if;

      --  If not implicit root, first argument must match root name
      if not Implicit_Root then
         declare
            First_Arg : constant String_Type := AST.Get_Argument (Tree, 1);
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
      while Arg_Index <= Limit and then Path_Vectors.Length (Path) < Max_Path_Depth loop
         declare
            Arg_Name : constant String_Type := AST.Get_Argument (Tree, Arg_Index);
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
