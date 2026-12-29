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

with Aclida.CLI.Command_Lookup;

package body Aclida.CLI.Command
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   package Alias_Vectors renames Aclida.Containers.String_Vectors;

   --  Helper Functions
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Command Creation
   ---------------------------------------------------------------------------

   function Make_Command
     (Name : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Command is
   begin
      return
        (Name                       => Aclida.UTF_8_Storage.To_Stored (Name),
         Description                => Aclida.UTF_8_Storage.To_Stored (Description),
         Long_Description           => Aclida.UTF_8_Storage.To_Stored (""),
         Aliases                    => Alias_Store_Vectors.Empty_Vector,
         Category                   => null,
         Subcommands                => Subcommand_Store_Vectors.Empty_Vector,
         Options                    => Option_Store_Vectors.Empty_Vector,
         Exit_Codes                 => (Entries => Exit_Code_Store_Vectors.Empty_Vector, Style_Installed => Style_None),
         Prerequisites              => Prerequisite_Store_Vectors.Empty_Vector,
         Is_Root                    => False,
         Mode                       => Mode_Normal,
         Deprecated                 => False,
         Deprecated_Msg             => Aclida.UTF_8_Storage.To_Stored (""),
         Hidden                     => False,
         Unknown_Mode               => Par.Mode_Strict,
         Unknown_Mode_Override      => False,
         Collected_Warning          => True,
         Collected_Warning_Override => False);
   end Make_Command;

   function Make_Root_Command
     (Name : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Command
   is
      Cmd : Command := Make_Command (Name, Description);
   begin
      Cmd.Is_Root := True;
      return Cmd;
   end Make_Root_Command;

   function Make_Direct_Command
     (Name : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Command
   is
      Cmd : Command := Make_Command (Name, Description);
   begin
      Cmd.Mode := Mode_Direct;
      return Cmd;
   end Make_Direct_Command;

   function Make_Hybrid_Command
     (Name : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Command
   is
      Cmd : Command := Make_Command (Name, Description);
   begin
      Cmd.Mode := Mode_Hybrid;
      return Cmd;
   end Make_Hybrid_Command;

   --  Create a help-only topic (REQ-TOPIC-002) @relation(REQ-TOPIC-002) @relation(REQ-TOPIC-003)
   function Make_Topic
     (Name             : Aclida.UTF_8.UTF_8_String;
      Description      : Aclida.UTF_8.UTF_8_String := "";
      Long_Description : Aclida.UTF_8.UTF_8_String := "") return Command
   is
      Cmd : Command := Make_Command (Name, Description);
   begin
      Cmd.Long_Description := Aclida.UTF_8_Storage.To_Stored (Long_Description);
      Cmd.Mode := Mode_Topic;
      return Cmd;
   end Make_Topic;

   ---------------------------------------------------------------------------
   --  Command Property Accessors
   ---------------------------------------------------------------------------

   function Get_Subcommand_Id (Cmd : Command; Index : Positive) return Command_Id is
   begin
      return Subcommand_Store_Vectors.Element (Cmd.Subcommands, Index);
   end Get_Subcommand_Id;

   function Get_Alias (Cmd : Command; Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Alias_Store_Vectors.Element (Cmd.Aliases, Index));
   end Get_Alias;

   function Get_Prerequisite (Cmd : Command; Index : Positive) return Aclida.CLI.Prerequisites.Prerequisite_Definition
   is
   begin
      return Prerequisite_Store_Vectors.Element (Cmd.Prerequisites, Index);
   end Get_Prerequisite;

   ---------------------------------------------------------------------------
   --  Command Modification
   ---------------------------------------------------------------------------

   procedure Add_Alias (Cmd : in out Command; Alias : Aclida.UTF_8.UTF_8_String) is
   begin
      Alias_Store_Vectors.Append (Cmd.Aliases, Aclida.UTF_8_Storage.To_Stored (Alias));
   end Add_Alias;

   procedure Add_Option (Cmd : in out Command; Opt : Par.Option_Def) is
   begin
      Option_Store_Vectors.Append (Cmd.Options, Opt);
   end Add_Option;

   function Get_Option_Definition (Cmd : Command; Index : Positive) return Par.Option_Def is
   begin
      return Option_Store_Vectors.Element (Cmd.Options, Index);
   end Get_Option_Definition;

   procedure Replace_Option_Definition (Cmd : in out Command; Index : Positive; Opt : Par.Option_Def) is
   begin
      Option_Store_Vectors.Replace_Element (Cmd.Options, Index, Opt);
   end Replace_Option_Definition;

   procedure Add_Prerequisite (Cmd : in out Command; Item : Aclida.CLI.Prerequisites.Prerequisite_Definition) is
   begin
      Prerequisite_Store_Vectors.Append (Cmd.Prerequisites, Item);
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

   procedure Set_Long_Description (Cmd : in out Command; Long_Description : Aclida.UTF_8.UTF_8_String) is
   begin
      Cmd.Long_Description := Aclida.UTF_8_Storage.To_Stored (Long_Description);
   end Set_Long_Description;

   procedure Set_Deprecated (Cmd : in out Command; Message : Aclida.UTF_8.UTF_8_String := "") is
   begin
      Cmd.Deprecated := True;
      Cmd.Deprecated_Msg := Aclida.UTF_8_Storage.To_Stored (Message);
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

   --  Case-insensitive match against an input name (the argv/AST text) under the simple lower case folding.
   function Matches_Text (Cmd : Command; Name : Aclida.UTF_8.UTF_8_String) return Boolean is
   begin
      --  Check primary name (case-insensitive)
      if Aclida.CLI.Command_Lookup.Same_Name (Aclida.UTF_8_Storage.Value (Cmd.Name), Name) then
         return True;
      end if;

      --  Check aliases
      for I in 1 .. Natural (Alias_Store_Vectors.Length (Cmd.Aliases)) loop
         if Aclida.CLI.Command_Lookup.Same_Name
              (Aclida.UTF_8_Storage.Value (Alias_Store_Vectors.Element (Cmd.Aliases, I)), Name)
         then
            return True;
         end if;
      end loop;

      return False;
   end Matches_Text;

   function Matches_Name (Cmd : Command; Name : Aclida.UTF_8.UTF_8_String) return Boolean is
   begin
      return Matches_Text (Cmd, Name);
   end Matches_Name;

   ---------------------------------------------------------------------------
   --  Command Equality
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Exit Code Declarations @relation(REQ-EXIT-002) @relation(REQ-EXIT-004)
   ---------------------------------------------------------------------------

   procedure Add_Exit_Code (Cmd : in out Command; Code : Exit_Code; Description : Aclida.UTF_8.UTF_8_String) is
      Last : constant Natural := Natural (Exit_Code_Store_Vectors.Last_Index (Cmd.Exit_Codes.Entries));
      --  The slot of the entry already declared for Code, 0 when there is none.  The scan alone does not change
      --  Cmd, so the loop invariant states only what it found.
      Slot : Natural := 0;
   begin
      for Idx in 1 .. Last loop
         pragma
           Loop_Invariant
             (Slot = 0
                and then (for all J in 1 .. Idx - 1 =>
                            Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries, J).Code /= Code));
         if Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries, Idx).Code = Code then
            Slot := Idx;
            exit;
         end if;
      end loop;

      if Slot /= 0 then
         --  Redeclaration: replace the description (last-write-wins) and
         --  clear the bundle flag (explicit declaration takes over).
         pragma Assert (Has_Exit_Code (Cmd, Code));
         Exit_Code_Store_Vectors.Replace_Element
           (Cmd.Exit_Codes.Entries, Slot, Make_Exit_Code_Entry (Code, Description, False));
         pragma Assert (Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries, Slot).Code = Code);
      else
         pragma Assert (not Has_Exit_Code (Cmd, Code));
         Exit_Code_Store_Vectors.Append (Cmd.Exit_Codes.Entries, Make_Exit_Code_Entry (Code, Description, False));
         pragma
           Assert
             (Exit_Code_Store_Vectors.Element
                (Cmd.Exit_Codes.Entries, Natural (Exit_Code_Store_Vectors.Last_Index (Cmd.Exit_Codes.Entries)))
                .Code
                = Code);
      end if;
   end Add_Exit_Code;

   procedure Add_Exit_Code
     (Cmd         : in out Command;
      Code        : Exit_Code;
      Description : Aclida.UTF_8.UTF_8_String;
      Status      : out Exit_Code_Declaration_Status) is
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

   function Get_Exit_Code_Entry (Cmd : Command; Index : Positive) return Exit_Code_Entry is
   begin
      return Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries, Index);
   end Get_Exit_Code_Entry;

   --  Remove every entry installed by a previous Set_Exit_Code_Style call
   --  (the From_Style flag identifies them).  Invoked before installing a
   --  new bundle.  What remains is exactly the explicit entries.  Internal
   --  helper for Set_Exit_Code_Style.
   procedure Remove_Style_Bundle (Cmd : in out Command)
   with
     Post =>
       Natural (Exit_Code_Store_Vectors.Length (Cmd.Exit_Codes.Entries))
       = Explicit_Count
           (Cmd.Exit_Codes.Entries'Old, Natural (Exit_Code_Store_Vectors.Last_Index (Cmd.Exit_Codes.Entries'Old)))
       --  What remains is explicit entries of the table as it was ...
       and then (for all I in 1 .. Natural (Exit_Code_Store_Vectors.Last_Index (Cmd.Exit_Codes.Entries)) =>
                   not Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries, I).From_Style
                   and then Has_Explicit_Code
                              (Cmd.Exit_Codes.Entries'Old,
                               Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries, I).Code))
       --  ... and every explicit entry of it remains.
       and then (for all I in 1 .. Natural (Exit_Code_Store_Vectors.Last_Index (Cmd.Exit_Codes.Entries'Old)) =>
                   (if not Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries'Old, I).From_Style
                    then
                      Has_Code
                        (Cmd.Exit_Codes.Entries, Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries'Old, I).Code)))
   is
      Kept : Exit_Code_Store_Vectors.Vector := Exit_Code_Store_Vectors.Empty_Vector;
      Last : constant Natural := Natural (Exit_Code_Store_Vectors.Last_Index (Cmd.Exit_Codes.Entries));
   begin
      for Idx in 1 .. Last loop
         pragma
           Loop_Invariant
             (Natural (Exit_Code_Store_Vectors.Length (Kept)) = Explicit_Count (Cmd.Exit_Codes.Entries, Idx - 1));
         pragma
           Loop_Invariant
             (for all I in 1 .. Natural (Exit_Code_Store_Vectors.Last_Index (Kept)) =>
                not Exit_Code_Store_Vectors.Element (Kept, I).From_Style
                and then Has_Explicit_Code (Cmd.Exit_Codes.Entries, Exit_Code_Store_Vectors.Element (Kept, I).Code));
         pragma
           Loop_Invariant
             (for all I in 1 .. Idx - 1 =>
                (if not Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries, I).From_Style
                 then Has_Code (Kept, Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries, I).Code)));
         declare
            E : constant Exit_Code_Entry := Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries, Idx);
         begin
            if not E.From_Style then
               Exit_Code_Store_Vectors.Append (Kept, E);
            end if;
         end;
      end loop;
      Cmd.Exit_Codes.Entries := Kept;
   end Remove_Style_Bundle;

   --  Install one bundle entry with the From_Style flag set.  An entry that
   --  already carries Code stays as it is: the caller removed the bundle
   --  entries first and the codes of a bundle are distinct, so that entry is
   --  an explicit declaration, which the bundle must not clobber.  The table
   --  gains one entry exactly when Code is new, and the caller proves the
   --  room for it.  Internal helper for Set_Exit_Code_Style.
   procedure Install_Style_Entry (Cmd : in out Command; Code : Exit_Code; Description : Aclida.UTF_8.UTF_8_String)
   with
     Pre  =>
       Has_Code (Cmd.Exit_Codes.Entries, Code)
       or else Natural (Exit_Code_Store_Vectors.Length (Cmd.Exit_Codes.Entries)) < Max_Exit_Codes,
     Post =>
       Natural (Exit_Code_Store_Vectors.Length (Cmd.Exit_Codes.Entries))
       = Natural (Exit_Code_Store_Vectors.Length (Cmd.Exit_Codes.Entries'Old))
         + (if Has_Code (Cmd.Exit_Codes.Entries'Old, Code) then 0 else 1)
       --  The codes present afterwards are the earlier ones and Code ...
       and then Has_Code (Cmd.Exit_Codes.Entries, Code)
       and then (for all I in 1 .. Natural (Exit_Code_Store_Vectors.Last_Index (Cmd.Exit_Codes.Entries)) =>
                   Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries, I).Code = Code
                   or else Has_Code
                             (Cmd.Exit_Codes.Entries'Old,
                              Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries, I).Code))
       --  ... and none of the earlier ones is lost.
       and then (for all I in 1 .. Natural (Exit_Code_Store_Vectors.Last_Index (Cmd.Exit_Codes.Entries'Old)) =>
                   Has_Code
                     (Cmd.Exit_Codes.Entries, Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries'Old, I).Code))
   is
      Last : constant Natural := Natural (Exit_Code_Store_Vectors.Last_Index (Cmd.Exit_Codes.Entries));
   begin
      for Idx in 1 .. Last loop
         pragma
           Loop_Invariant
             (for all K in 1 .. Idx - 1 => Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries, K).Code /= Code);
         if Exit_Code_Store_Vectors.Element (Cmd.Exit_Codes.Entries, Idx).Code = Code then
            return;
         end if;
      end loop;
      Exit_Code_Store_Vectors.Append (Cmd.Exit_Codes.Entries, Make_Exit_Code_Entry (Code, Description, True));
   end Install_Style_Entry;

   --  Description of the bundle code at a 1-based position of its bundle.
   function Bundle_Description (Style : Exit_Code_Style; Position : Positive) return Aclida.UTF_8.UTF_8_String
   with Pre => Position <= Bundle_Size (Style)
   is
   begin
      case Style is
         when Style_Plain =>
            case Position is
               when 1      =>
                  return "Success";

               when 2      =>
                  return "General failure";

               when 3      =>
                  return "Usage error";

               when 4      =>
                  return "Internal error";

               when others =>
                  return "Rejected by a hook";
            end case;

         when others      =>
            case Position is
               when 1      =>
                  return "Usage error (EX_USAGE)";

               when 2      =>
                  return "Data format error (EX_DATAERR)";

               when 3      =>
                  return "Input not found (EX_NOINPUT)";

               when 4      =>
                  return "User not found (EX_NOUSER)";

               when 5      =>
                  return "Host not found (EX_NOHOST)";

               when 6      =>
                  return "Service unavailable (EX_UNAVAILABLE)";

               when 7      =>
                  return "Internal software error (EX_SOFTWARE)";

               when 8      =>
                  return "Operating system error (EX_OSERR)";

               when 9      =>
                  return "Missing system file (EX_OSFILE)";

               when 10     =>
                  return "Cannot create output (EX_CANTCREAT)";

               when 11     =>
                  return "I/O error (EX_IOERR)";

               when 12     =>
                  return "Temporary failure (EX_TEMPFAIL)";

               when 13     =>
                  return "Protocol error (EX_PROTOCOL)";

               when 14     =>
                  return "Permission denied (EX_NOPERM)";

               when others =>
                  return "Configuration error (EX_CONFIG)";
            end case;
      end case;
   end Bundle_Description;

   --  The codes of one bundle are pairwise distinct: installing one of them
   --  never reaches the entry another one installed.
   procedure Bundle_Codes_Are_Distinct (Style : Exit_Code_Style)
   with
     Ghost,
     Post =>
       (for all A in 1 .. Bundle_Size (Style) =>
          (for all B in 1 .. Bundle_Size (Style) => (if A /= B then Bundle_Code (Style, A) /= Bundle_Code (Style, B))))
   is
   begin
      null;
   end Bundle_Codes_Are_Distinct;

   procedure Set_Exit_Code_Style (Cmd : in out Command; Style : Exit_Code_Style) is
      --  The table as the caller left it: the capacity rule is stated on it.
      Before : constant Exit_Code_Store_Vectors.Vector := Cmd.Exit_Codes.Entries
      with Ghost;
   begin
      Bundle_Codes_Are_Distinct (Style);
      Remove_Style_Bundle (Cmd);
      Cmd.Exit_Codes.Style_Installed := Style;
      for Position in 1 .. Bundle_Size (Style) loop
         --  The entries now present plus the codes still to add fit the table.
         pragma
           Loop_Invariant
             (Natural (Exit_Code_Store_Vectors.Length (Cmd.Exit_Codes.Entries)) + Fresh_Count (Before, Style, Position)
                <= Max_Exit_Codes);
         --  A code still to install is present exactly when an explicit entry declares it.
         pragma
           Loop_Invariant
             (for all Next in Position .. Bundle_Size (Style) =>
                Has_Code (Cmd.Exit_Codes.Entries, Bundle_Code (Style, Next))
                = Has_Explicit_Code (Before, Bundle_Code (Style, Next)));
         Install_Style_Entry (Cmd, Bundle_Code (Style, Position), Bundle_Description (Style, Position));
      end loop;
   end Set_Exit_Code_Style;

   ---------------------------------------------------------------------------
   --  Command Registry
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Registry Modification
   ---------------------------------------------------------------------------

   function Commands_Equal (Left, Right : Command) return Boolean is
   begin
      return Get_Name (Left) = Get_Name (Right);
   end Commands_Equal;

   procedure Commands_Equal_Reflexive (X : Command) is
   begin
      null;
   end Commands_Equal_Reflexive;

   procedure Commands_Equal_Symmetric (X, Y : Command) is
   begin
      null;
   end Commands_Equal_Symmetric;

   procedure Commands_Equal_Transitive (X, Y, Z : Command) is
   begin
      null;
   end Commands_Equal_Transitive;

   --  Appends Cmd as the last registry entry.  The one place that grows the
   --  registry; every caller fixes the topology of Cmd first.
   procedure Append_Command (Registry : in out Command_Registry; Cmd : Command; Id : out Command_Id)
   with
     Pre  => Command_Count (Registry) < Max_Commands,
     Post =>
       Command_Count (Registry) = Command_Count (Registry)'Old + 1
       and then Natural (Id) = Command_Count (Registry)
       and then Registry.Parents = Registry.Parents'Old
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
      Subcommand_Store_Vectors.Clear (Root.Subcommands);
      Command_Vectors.Clear (Registry.Commands);
      Registry.Root_Id := No_Command;
      Append_Command (Registry, Root, Root_Id);
      Registry.Parents (Root_Id) := No_Command;
      Registry.Root_Id := Command_Id_Extended (Root_Id);
   end Initialize_Root;

   procedure Add_Subcommand
     (Registry : in out Command_Registry; Parent_Id : Command_Id; Cmd : in out Command; Child_Id : out Command_Id)
   is
      Parent : Command := Get_Command (Registry, Parent_Id);
   begin
      Cmd.Is_Root := False;
      Subcommand_Store_Vectors.Clear (Cmd.Subcommands);
      Append_Command (Registry, Cmd, Child_Id);
      Registry.Parents (Child_Id) := Parent_Id;
      Link_Subcommand (Parent, Child_Id);
      Command_Vectors.Replace_Element (Registry.Commands, Parent_Id, Parent);
   end Add_Subcommand;

   procedure Update_Command (Registry : in out Command_Registry; Id : Command_Id; Cmd : Command) is
      Stored : constant Command := Get_Command (Registry, Id);
      Kept   : Command := Cmd;
   begin
      Kept.Is_Root := Stored.Is_Root;
      Kept.Subcommands := Stored.Subcommands;
      Command_Vectors.Replace_Element (Registry.Commands, Id, Kept);
   end Update_Command;

   procedure Link_Subcommand (Parent : in out Command; Child_Id : Command_Id) is
   begin
      Subcommand_Store_Vectors.Append (Parent.Subcommands, Child_Id);
   end Link_Subcommand;

   ---------------------------------------------------------------------------
   --  Command Navigation
   ---------------------------------------------------------------------------

   --  The shared sub-command walk, in Command_Lookup (same order and comparison as the engine).
   function Find_Text
     (Registry : Command_Registry; Parent_Id : Command_Id; Name : Aclida.UTF_8.UTF_8_String) return Command_Id_Extended
   is (Aclida.CLI.Command_Lookup.Find_Subcommand_Text (Registry, Parent_Id, Name));

   function Find_Subcommand
     (Registry : Command_Registry; Parent_Id : Command_Id; Name : Aclida.UTF_8.UTF_8_String) return Command_Id_Extended
   is (Find_Text (Registry, Parent_Id, Name));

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
         Error_Name     => (Text => Aclida.UTF_8_Storage.To_Stored ("")),
         Error_Position => 0);
   end Resolution_Success_Result;

   function Resolution_Error_Result
     (Status : Resolution_Status; Name : Aclida.UTF_8.UTF_8_String := ""; Position : Natural := 0)
      return Resolution_Result
   is (Status         => Status,
       Path           => Path_Vectors.Empty_Vector (Max_Path_Depth),
       Remaining_Args => 0,
       Error_Name     => (Text => Aclida.UTF_8_Storage.To_Stored (Name)),
       Error_Position => Position);

   function Get_Error_Name (Result : Resolution_Result) return Aclida.UTF_8.UTF_8_String
   is (if Result.Status = Resolution_Unknown_Cmd then Aclida.UTF_8_Storage.Value (Result.Error_Name.Text) else "");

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
            First_Arg : constant Aclida.UTF_8.UTF_8_String := AST.Get_Argument (Tree, 1);
            Root_Cmd  : constant Command := Get_Command (Registry, Command_Id (Registry.Root_Id));
         begin
            if not Matches_Text (Root_Cmd, First_Arg) then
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
            Arg_Name : constant Aclida.UTF_8.UTF_8_String := AST.Get_Argument (Tree, Arg_Index);
         begin
            --  Try to find matching subcommand
            Found_Id := Find_Text (Registry, Command_Id (Current_Id), Arg_Name);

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
               First_Arg : constant Aclida.UTF_8.UTF_8_String := Alias_Vectors.Element (Arguments, 1);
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
               Arg : constant Aclida.UTF_8.UTF_8_String := Alias_Vectors.Element (Arguments, I);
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
