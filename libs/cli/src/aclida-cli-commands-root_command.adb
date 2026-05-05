-------------------------------------------------------------------------------
--  Aclida.CLI.Commands.Root_Command - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-CMD-010)
--    @relation(FUNC-CMD-011)
--    @relation(FUNC-CMD-012)
--    @relation(FUNC-CMD-013)
--    @relation(FUNC-CMD-014)
--    @relation(FUNC-CMD-015)
--    @relation(FUNC-CMD-003)
--    @relation(FUNC-HELP-010)
--    @relation(FUNC-HELP-011)
--    @relation(FUNC-HELP-012)

with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Aclida.Containers.String_Vectors;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Context;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Environment;
with Aclida.CLI.Help;
with Ada.Environment_Variables;
with Aclida.CLI.Completion.Engine;
with Aclida.CLI.Completion.Shells;
with Aclida.CLI.Validation;
with Aclida.CLI.Suggestions;

package body Aclida.CLI.Commands.Root_Command is

   package Cmd renames Aclida.CLI.Command;
   package Exec renames Aclida.CLI.Execution;
   package Args renames Aclida.CLI.Arguments;

   use type Exec.Command_Handler;
   use type Args.Argument_Access;
   package Lex renames Aclida.CLI.Parsing.Lexer;
   package Par renames Aclida.CLI.Parsing.Parser;
   package AST renames Aclida.CLI.Parsing.AST;
   package Ctx renames Aclida.CLI.Context;
   package Env renames Aclida.CLI.Environment;
   package Opt renames Aclida.CLI.Command.Options;

   use type AST.AST_Node_Kind;
   package Str_Vec renames Aclida.Containers.String_Vectors;
   package Val renames Aclida.CLI.Validation;
   --  Note: Rel (Relationships) is renamed in the spec and visible here
   package Sug renames Aclida.CLI.Suggestions;

   ---------------------------------------------------------------------------
   --  Internal Helper Functions
   ---------------------------------------------------------------------------

   --  Collect subcommand names from a command for typo suggestion matching
   function Collect_Subcommand_Names
     (Registry : Cmd.Command_Registry; Command_Id : Cmd.Command_Id) return Sug.String_Array
   is
      The_Command : constant Cmd.Command := Cmd.Get_Command (Registry, Command_Id);
      Count       : constant Natural := Cmd.Subcommand_Count (The_Command);

      --  Count visible (non-hidden) subcommands first
      Visible_Count : Natural := 0;
   begin
      if Count = 0 then
         return Sug.String_Array'(1 .. 0 => Null_Unbounded_String);
      end if;

      for I in 1 .. Count loop
         declare
            Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Command, I);
            Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
         begin
            if not Cmd.Is_Hidden (Sub_Cmd) then
               Visible_Count := Visible_Count + 1;
            end if;
         end;
      end loop;

      if Visible_Count = 0 then
         return Sug.String_Array'(1 .. 0 => Null_Unbounded_String);
      end if;

      declare
         Result : Sug.String_Array (1 .. Visible_Count);
         Index  : Natural := 0;
      begin
         for I in 1 .. Count loop
            declare
               Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Command, I);
               Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Registry, Sub_Id);
            begin
               if not Cmd.Is_Hidden (Sub_Cmd) then
                  Index := Index + 1;
                  Result (Index) := To_Unbounded_String (Cmd.Get_Name (Sub_Cmd));
               end if;
            end;
         end loop;
         return Result;
      end;
   end Collect_Subcommand_Names;

   --  Collect option names from registered custom arguments for suggestion matching
   --  Returns option names with -- prefix for long options
   function Collect_Option_Names (Root : Root_Command_Access) return Sug.String_Array is
      --  Count options (flags and options with long names)
      Count : Natural := 0;
   begin
      --  First pass: count options
      for I in 1 .. Root.Custom_Args.Count loop
         Count := Count + 1;
      end loop;

      --  Add built-in options (help, version)
      Count := Count + 2;

      if Count = 0 then
         return Sug.String_Array'(1 .. 0 => Null_Unbounded_String);
      end if;

      declare
         Result : Sug.String_Array (1 .. Count);
         Idx    : Positive := 1;
      begin
         --  Add custom args
         for I in 1 .. Root.Custom_Args.Count loop
            declare
               Arg_Name : constant String := To_Latin_1 (Args.Get_Name (Root.Custom_Args.Args (I).Arg));
            begin
               Result (Idx) := To_Unbounded_String ("--" & Arg_Name);
               Idx := Idx + 1;
            end;
         end loop;

         --  Add built-in options
         Result (Idx) := To_Unbounded_String ("--help");
         Idx := Idx + 1;
         Result (Idx) := To_Unbounded_String ("--version");

         return Result;
      end;
   end Collect_Option_Names;

   --  Format suggestion message for unknown command/option errors
   --  Returns empty string if no suggestions, otherwise:
   --    " Did you mean 'X'?" for single suggestion
   --    " Did you mean one of: X, Y, Z?" for multiple suggestions
   function Format_Suggestions (Suggestions : Sug.Suggestion_Array) return String is
      Count : constant Natural := Sug.Suggestion_Count (Suggestions);
   begin
      if Count = 0 then
         return "";
      elsif Count = 1 then
         return " Did you mean '" & To_String (Suggestions (Suggestions'First).Name) & "'?";
      else
         --  Multiple suggestions: "Did you mean one of: X, Y, Z?"
         declare
            Result : Unbounded_String := To_Unbounded_String (" Did you mean one of: ");
            First  : Boolean := True;
         begin
            for I in Suggestions'Range loop
               if Suggestions (I).Distance <= Sug.Max_Distance then
                  if not First then
                     Append (Result, ", ");
                  end if;
                  Append (Result, Suggestions (I).Name);
                  First := False;
               end if;
            end loop;
            Append (Result, "?");
            return To_String (Result);
         end;
      end if;
   end Format_Suggestions;

   function Create_Help_Flag return Args.Flag_Access is
   begin
      return
        Args.New_Flag
          (Long_Name          => To_String_Type ("help"),
           Short_Name         => 'h',
           Description        => To_String_Type ("Display this help message and exit"),
           Default_Value      => False,
           No_Negation        => True,
           Hide_Default_Value => True);
   end Create_Help_Flag;

   function Create_Version_Flag return Args.Flag_Access is
   begin
      return
        Args.New_Flag
          (Long_Name          => To_String_Type ("version"),
           Short_Name         => 'V',
           Description        => To_String_Type ("Display version information and exit"),
           Default_Value      => False,
           No_Negation        => True,
           Hide_Default_Value => True,
           Inheritable        => False);
   end Create_Version_Flag;

   function Create_Help_Flag_Fallback return Args.Flag_Access is
   begin
      --  Use -? as fallback when -h is already taken by user
      return
        Args.New_Flag
          (Long_Name          => To_String_Type ("help"),
           Short_Name         => '?',
           Description        => To_String_Type ("Display this help message and exit"),
           Default_Value      => False,
           No_Negation        => True,
           Hide_Default_Value => True);
   end Create_Help_Flag_Fallback;

   function Create_Version_Flag_Long_Only return Args.Flag_Access is
   begin
      --  Version flag without short form when -V is already taken by user
      return
        Args.New_Flag
          (Long_Name          => To_String_Type ("version"),
           Description        => To_String_Type ("Display version information and exit"),
           Default_Value      => False,
           No_Negation        => True,
           Hide_Default_Value => True,
           Inheritable        => False);
   end Create_Version_Flag_Long_Only;

   ---------------------------------------------------------------------------
   --  Module-Level State for Built-in Handlers
   ---------------------------------------------------------------------------

   --  Current root command being executed (set during Run, used by handlers)
   Current_Root : Root_Command_Access := null;

   --  Lookup function for completion engine — resolves an option long name
   --  to its Argument_Access from the current root's Custom_Args.
   --  Package-level to satisfy Ada accessibility rules for access types.
   function Lookup_Argument_By_Long_Name
     (Long_Name : String_Type) return Args.Argument_Access
   is
      Name_Str : constant String := To_Latin_1 (Long_Name);
   begin
      if Current_Root = null then
         return null;
      end if;

      for I in 1 .. Current_Root.Custom_Args.Count loop
         declare
            Arg : constant Args.Argument_Access := Current_Root.Custom_Args.Args (I).Arg;
         begin
            if To_Latin_1 (Args.Get_Long_Name (Arg)) = Name_Str then
               return Arg;
            end if;
         end;
      end loop;

      return null;
   end Lookup_Argument_By_Long_Name;

   ---------------------------------------------------------------------------
   --  Should_Early_Exit — Pure helper for Run early-exit detection
   ---------------------------------------------------------------------------

   function Should_Early_Exit
     (Arguments     : Args.String_Type_Array;
      Help_Short    : Character;
      Version_Short : Character) return Early_Exit_Kind
   is
      function Matches_Short_Char (Arg : String_Type; Short : Character) return Boolean is
      begin
         return
           Short /= ASCII.NUL
           and then String_Types.Length (Arg) = 2
           and then String_Types.Element (Arg, 1) = '-'
           and then String_Types.Element (Arg, 2) = Short;
      end Matches_Short_Char;
   begin
      --  If first argument is __complete, bypass early exit entirely
      if Arguments'Length > 0
        and then To_Latin_1 (Arguments (Arguments'First)) = "__complete"
      then
         return Continue;
      end if;

      --  Check for --version (scans all args, like Run does)
      for I in Arguments'Range loop
         declare
            Arg_Str : constant String := To_Latin_1 (Arguments (I));
         begin
            if Arg_Str = "--version"
              or else Matches_Short_Char (Arguments (I), Version_Short)
            then
               return Show_Version;
            end if;
         end;
      end loop;

      --  Check for --help (stops at first non-option, like Run does)
      for I in Arguments'Range loop
         declare
            Arg_Str : constant String := To_Latin_1 (Arguments (I));
         begin
            if Arg_Str = "--help"
              or else Matches_Short_Char (Arguments (I), Help_Short)
            then
               return Show_Help;
            end if;

            --  Stop at first non-option argument (may be subcommand)
            if Arg_Str'Length > 0 and then Arg_Str (Arg_Str'First) /= '-' then
               exit;
            end if;
         end;
      end loop;

      return Continue;
   end Should_Early_Exit;

   ---------------------------------------------------------------------------
   --  Module-Level State for Relationship Validation (FUNC-VAL-003) @relation(FUNC-VAL-003)
   ---------------------------------------------------------------------------

   --  Current context being validated (set during Run, used by callbacks)
   Current_Validation_Context : access Ctx.Execution_Context := null;

   --  Callback: check if option/flag is present in current context
   function Rel_Is_Option_Present (Name : String_Type) return Boolean is
      Opt_Result : Ctx.Option_Result;
   begin
      if Current_Validation_Context = null then
         return False;
      end if;
      Opt_Result := Ctx.Get_Option (Current_Validation_Context.all, Name);
      --  Check both options and flags
      if Ctx.Has_Value (Opt_Result) then
         return True;
      end if;
      --  Also check if it's a flag that was set
      return Ctx.Get_Flag (Current_Validation_Context.all, Name);
   end Rel_Is_Option_Present;

   --  Callback: get option value from current context
   function Rel_Get_Option_Value (Name : String_Type) return String is
      Opt_Result : Ctx.Option_Result;
   begin
      if Current_Validation_Context = null then
         return "";
      end if;
      Opt_Result := Ctx.Get_Option (Current_Validation_Context.all, Name);
      if Ctx.Has_Value (Opt_Result) then
         return Ctx.Get_Value (Opt_Result);
      end if;
      return "";
   end Rel_Get_Option_Value;

   ---------------------------------------------------------------------------
   --  Conflict Detection Helpers
   ---------------------------------------------------------------------------

   --  Check if a short name is already used by a custom argument
   function Has_Short_Name_Conflict (Root : Root_Command_Access; Short_Name : Character_Type) return Boolean is
   begin
      for I in 1 .. Root.Custom_Args.Count loop
         if Args.Get_Short_Name (Root.Custom_Args.Args (I).Arg) = Short_Name then
            return True;
         end if;
      end loop;
      return False;
   end Has_Short_Name_Conflict;

   --  Setup built-in flags with conflict resolution
   --  Called at Run() time after user has registered their flags
   procedure Setup_Builtin_Flags (Root : Root_Command_Access) is
   begin
      --  Check for -h conflict and create appropriate help flag
      if Has_Short_Name_Conflict (Root, 'h') then
         --  Use -? as fallback for help
         Root.Help_Flag := Create_Help_Flag_Fallback;
      else
         Root.Help_Flag := Create_Help_Flag;
      end if;

      --  Check for -V conflict and create appropriate version flag
      if Has_Short_Name_Conflict (Root, 'V') then
         --  Use long-only version flag (no short form)
         Root.Version_Flag := Create_Version_Flag_Long_Only;
      else
         Root.Version_Flag := Create_Version_Flag;
      end if;
   end Setup_Builtin_Flags;

   ---------------------------------------------------------------------------
   --  Root Command Creation
   ---------------------------------------------------------------------------

   function New_Root_Command
     (Name : String_Type; Description : String_Type := Empty_String; Handler : Exec.Command_Handler := null)
      return Root_Command_Access
   is
      Result   : constant Root_Command_Access := new Root_Command;
      Root_Cmd : Cmd.Command;
      Root_Id  : Cmd.Command_Id;
   begin
      --  Create the command registry
      Result.Registry := Cmd.Create_Registry;

      --  Create the root command entry
      Root_Cmd := Cmd.Make_Root_Command (Name => Name, Description => Description);

      --  Add root command to registry
      Cmd.Add_Command (Result.Registry, Root_Cmd, Root_Id);
      Result.Root_Id := Root_Id;

      --  Create execution engine
      Result.Engine := Exec.Create_Engine;

      --  Register handler if provided
      if Handler /= null then
         Exec.Attach_Handler (Result.Engine, Root_Id, Handler);
      end if;

      --  Built-in flags will be created at Run() time with conflict resolution
      --  (see Setup_Builtin_Flags procedure)
      Result.Help_Flag := null;
      Result.Version_Flag := null;

      --  Initialize metadata containers
      Result.Version := Empty_String;
      --  Authors vector is already initialized empty
      --  Metadata_Map is already initialized empty

      --  Built-in subcommands (help and version) are added at Run() time
      --  to ensure they don't interfere with user's subcommand setup

      return Result;
   end New_Root_Command;

   ---------------------------------------------------------------------------
   --  Command Property Accessors
   ---------------------------------------------------------------------------

   function Get_Name (Root : Root_Command_Access) return String_Type is
      Root_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return To_String_Type (Cmd.Get_Name (Root_Cmd));
   end Get_Name;

   function Get_Description (Root : Root_Command_Access) return String_Type is
      Root_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return To_String_Type (Cmd.Get_Description (Root_Cmd));
   end Get_Description;

   function Get_Long_Description (Root : Root_Command_Access) return String_Type is
      Root_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return To_String_Type (Cmd.Get_Long_Description (Root_Cmd));
   end Get_Long_Description;

   procedure Set_Long_Description (Root : Root_Command_Access; Long_Description : String_Type) is
      Root_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      Cmd.Set_Long_Description (Root_Cmd, Long_Description);
      Cmd.Update_Command (Root.Registry, Root.Root_Id, Root_Cmd);
   end Set_Long_Description;

   procedure Set_Mode (Root : Root_Command_Access; Mode : Aclida.CLI.Command.Command_Mode) is
      Root_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      Cmd.Set_Mode (Root_Cmd, Mode);
      Cmd.Update_Command (Root.Registry, Root.Root_Id, Root_Cmd);
   end Set_Mode;
   procedure Set_Direct_Mode (Root : Root_Command_Access) is
   begin
      Set_Mode (Root, Aclida.CLI.Command.Mode_Direct);
   end Set_Direct_Mode;

   procedure Set_Hybrid_Mode (Root : Root_Command_Access) is
   begin
      Set_Mode (Root, Aclida.CLI.Command.Mode_Hybrid);
   end Set_Hybrid_Mode;

   function Get_Command_Id (Root : Root_Command_Access) return Cmd.Command_Id is
   begin
      return Root.Root_Id;
   end Get_Command_Id;

   function Get_Registry (Root : Root_Command_Access) return Cmd.Command_Registry is
   begin
      return Root.Registry;
   end Get_Registry;

   function Get_Engine (Root : Root_Command_Access) return Exec.Execution_Engine is
   begin
      return Root.Engine;
   end Get_Engine;

   ---------------------------------------------------------------------------
   --  Built-in Flag Accessors
   ---------------------------------------------------------------------------

   function Get_Help_Flag (Root : Root_Command_Access) return Args.Flag_Access is
   begin
      return Root.Help_Flag;
   end Get_Help_Flag;

   function Get_Version_Flag (Root : Root_Command_Access) return Args.Flag_Access is
   begin
      return Root.Version_Flag;
   end Get_Version_Flag;

   ---------------------------------------------------------------------------
   --  Flag and Option Management
   ---------------------------------------------------------------------------

   --  Sync an argument into the command's Option_Vector so that the completion
   --  engine (which reads Cmd.Options) can see user-defined flags and options.
   procedure Sync_Option_To_Command
     (Registry   : in out Cmd.Command_Registry;
      Command_Id : Cmd.Command_Id;
      Arg        : Args.Argument_Access)
   is
      The_Command : Cmd.Command := Cmd.Get_Command (Registry, Command_Id);
      Short       : constant Character := Args.Get_Short_Name (Arg);
      Long        : constant String_Type := Args.Get_Long_Name (Arg);
      Desc        : constant String_Type := Args.Get_Description (Arg);
   begin
      if Args.Is_Flag (Arg) then
         Cmd.Add_Option (The_Command, Par.Def_Flag (Short, Long, Desc));
      elsif Short = ASCII.NUL then
         Cmd.Add_Option (The_Command, Par.Def_Long_Option (Long, Description => Desc));
      else
         Cmd.Add_Option (The_Command, Par.Def_Option (Short, Long, Description => Desc));
      end if;
      Cmd.Update_Command (Registry, Command_Id, The_Command);
   end Sync_Option_To_Command;

   procedure Add_Flag (Root : Root_Command_Access; Flag : Args.Flag_Access) is
   begin
      if Root.Custom_Args.Count < Max_Custom_Args then
         Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
         Root.Custom_Args.Args (Root.Custom_Args.Count) :=
           (Arg => Args.Argument_Access (Flag), Command_Id => Cmd.Command_Id_Extended (Root.Root_Id));
         Sync_Option_To_Command (Root.Registry, Root.Root_Id, Args.Argument_Access (Flag));
      end if;
   end Add_Flag;

   procedure Add_Option (Root : Root_Command_Access; Opt : Args.Argument_Access) is
   begin
      if Root.Custom_Args.Count < Max_Custom_Args then
         Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
         Root.Custom_Args.Args (Root.Custom_Args.Count) :=
           (Arg => Opt, Command_Id => Cmd.Command_Id_Extended (Root.Root_Id));
         Sync_Option_To_Command (Root.Registry, Root.Root_Id, Opt);
      end if;
   end Add_Option;

   --  Per-command flag registration @relation(FUNC-PARSE-005)
   procedure Add_Flag (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Flag : Args.Flag_Access) is
   begin
      if Root.Custom_Args.Count < Max_Custom_Args then
         Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
         Root.Custom_Args.Args (Root.Custom_Args.Count) :=
           (Arg => Args.Argument_Access (Flag), Command_Id => Cmd.Command_Id_Extended (Command_Id));
         Sync_Option_To_Command (Root.Registry, Command_Id, Args.Argument_Access (Flag));
      end if;
   end Add_Flag;

   --  Per-command option registration @relation(FUNC-PARSE-005)
   procedure Add_Option (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Opt : Args.Argument_Access) is
   begin
      if Root.Custom_Args.Count < Max_Custom_Args then
         Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
         Root.Custom_Args.Args (Root.Custom_Args.Count) :=
           (Arg => Opt, Command_Id => Cmd.Command_Id_Extended (Command_Id));
         Sync_Option_To_Command (Root.Registry, Command_Id, Opt);
      end if;
   end Add_Option;

   --  @relation(FUNC-PARSE-005)
   procedure Set_Conflict_Strategy (Root : Root_Command_Access; Strategy : Aclida.CLI.Command.Options.Conflict_Strategy)
   is
   begin
      Root.Conflict := Strategy;
   end Set_Conflict_Strategy;

   --  @relation(FUNC-PARSE-005)
   function Get_Conflict_Strategy (Root : Root_Command_Access) return Aclida.CLI.Command.Options.Conflict_Strategy is
   begin
      return Root.Conflict;
   end Get_Conflict_Strategy;

   ---------------------------------------------------------------------------
   --  Inherited Options Display
   ---------------------------------------------------------------------------

   procedure Set_Show_Inherited_Options (Root : Root_Command_Access; Enabled : Boolean) is
   begin
      Root.Show_Inherited_Options := Enabled;
   end Set_Show_Inherited_Options;

   function Has_Show_Inherited_Options (Root : Root_Command_Access) return Boolean is
   begin
      return Root.Show_Inherited_Options;
   end Has_Show_Inherited_Options;

   ---------------------------------------------------------------------------
   --  Typed Constraint API Implementation
   ---------------------------------------------------------------------------

   procedure Add_Constraint (Root : Root_Command_Access; Rule : Aclida.CLI.Validation.Typed_Rules.Typed_Rule) is
   begin
      --  Simply store the typed rule in the vector
      --  It will be evaluated during the validation phase in Run()
      Typed_Rule_Vectors.Append (Root.Typed_Rules, Rule);
   end Add_Constraint;

   ---------------------------------------------------------------------------
   --  Subcommand Management
   ---------------------------------------------------------------------------
   --  Subcommand Management
   ---------------------------------------------------------------------------

   procedure Add_Subcommand (Root : Root_Command_Access; Cmd : in out Aclida.CLI.Command.Command) is
      Child_Id : Aclida.CLI.Command.Command_Id;
   begin
      Aclida.CLI.Command.Add_Subcommand
        (Registry => Root.Registry, Parent_Id => Root.Root_Id, Cmd => Cmd, Child_Id => Child_Id);
   end Add_Subcommand;

   procedure Add_Subcommand
     (Root : Root_Command_Access; Cmd : in out Aclida.CLI.Command.Command; Handler : Exec.Command_Handler)
   is
      Child_Id : Aclida.CLI.Command.Command_Id;
   begin
      Aclida.CLI.Command.Add_Subcommand
        (Registry => Root.Registry, Parent_Id => Root.Root_Id, Cmd => Cmd, Child_Id => Child_Id);

      --  Register handler for this subcommand
      if Handler /= null then
         Exec.Attach_Handler (Root.Engine, Child_Id, Handler);
      end if;
   end Add_Subcommand;

   procedure Add_Subcommand
     (Root     : Root_Command_Access;
      Cmd      : in out Aclida.CLI.Command.Command;
      Child_Id : out Aclida.CLI.Command.Command_Id;
      Handler  : Exec.Command_Handler := null) is
   begin
      Aclida.CLI.Command.Add_Subcommand
        (Registry => Root.Registry, Parent_Id => Root.Root_Id, Cmd => Cmd, Child_Id => Child_Id);

      --  Register handler if provided
      if Handler /= null then
         Exec.Attach_Handler (Root.Engine, Child_Id, Handler);
      end if;
   end Add_Subcommand;

   ---------------------------------------------------------------------------
   --  Nested Subcommand Management
   ---------------------------------------------------------------------------

   procedure Add_Subcommand
     (Root      : Root_Command_Access;
      Parent_Id : Cmd.Command_Id;
      Cmd       : in out Aclida.CLI.Command.Command;
      Handler   : Exec.Command_Handler := null)
   is
      Child_Id : Aclida.CLI.Command.Command_Id;
   begin
      Aclida.CLI.Command.Add_Subcommand
        (Registry => Root.Registry, Parent_Id => Parent_Id, Cmd => Cmd, Child_Id => Child_Id);

      --  Register handler if provided
      if Handler /= null then
         Exec.Attach_Handler (Root.Engine, Child_Id, Handler);
      end if;
   end Add_Subcommand;

   procedure Add_Subcommand
     (Root      : Root_Command_Access;
      Parent_Id : Cmd.Command_Id;
      Cmd       : in out Aclida.CLI.Command.Command;
      Child_Id  : out Aclida.CLI.Command.Command_Id;
      Handler   : Exec.Command_Handler := null) is
   begin
      Aclida.CLI.Command.Add_Subcommand
        (Registry => Root.Registry, Parent_Id => Parent_Id, Cmd => Cmd, Child_Id => Child_Id);

      --  Register handler if provided
      if Handler /= null then
         Exec.Attach_Handler (Root.Engine, Child_Id, Handler);
      end if;
   end Add_Subcommand;

   function Find_Subcommand (Root : Root_Command_Access; Name : String_Type) return Cmd.Command_Id_Extended is
   begin
      return Cmd.Find_Subcommand (Registry => Root.Registry, Parent_Id => Root.Root_Id, Name => Name);
   end Find_Subcommand;

   function Find_Subcommand
     (Root : Root_Command_Access; Parent_Id : Cmd.Command_Id; Name : String_Type) return Cmd.Command_Id_Extended is
   begin
      return Cmd.Find_Subcommand (Registry => Root.Registry, Parent_Id => Parent_Id, Name => Name);
   end Find_Subcommand;

   function Subcommand_Count (Root : Root_Command_Access) return Natural is
      Root_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return Cmd.Subcommand_Count (Root_Cmd);
   end Subcommand_Count;

   function Subcommand_Count (Root : Root_Command_Access; Command_Id : Cmd.Command_Id) return Natural is
      The_Cmd : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Command_Id);
   begin
      return Cmd.Subcommand_Count (The_Cmd);
   end Subcommand_Count;

   ---------------------------------------------------------------------------
   --  Handler Registration
   ---------------------------------------------------------------------------

   procedure Set_Handler (Root : Root_Command_Access; Handler : Exec.Handler_Procedure) is
   begin
      Exec.Attach_Handler (Engine => Root.Engine, Command_Id => Root.Root_Id, Handler => Handler);
   end Set_Handler;

   procedure Set_Handler (Root : Root_Command_Access; Command_Id : Cmd.Command_Id; Handler : Exec.Handler_Procedure) is
   begin
      Exec.Attach_Handler (Engine => Root.Engine, Command_Id => Command_Id, Handler => Handler);
   end Set_Handler;

   ---------------------------------------------------------------------------
   --  Command Category Management
   ---------------------------------------------------------------------------

   procedure Set_Category
     (Root        : Root_Command_Access;
      Command_Id  : Cmd.Command_Id;
      Category    : String_Type;
      Description : String_Type := Empty_String)
   is
      Command : Cmd.Command := Cmd.Get_Command (Root.Registry, Command_Id);
   begin
      Cmd.Set_Category (Command, Category);
      Cmd.Update_Command (Root.Registry, Command_Id, Command);

      --  Store description if provided (FUNC-HELP-012) @relation(FUNC-HELP-012)
      if String_Types.Length (Description) > 0 then
         Set_Command_Category_Description (Root, Category, Description);
      end if;
   end Set_Category;

   function Get_Category (Root : Root_Command_Access; Command_Id : Cmd.Command_Id) return String_Type is
      Command : constant Cmd.Command := Cmd.Get_Command (Root.Registry, Command_Id);
   begin
      return To_String_Type (Cmd.Get_Category (Command));
   end Get_Category;

   ---------------------------------------------------------------------------
   --  Category Descriptions @relation(FUNC-HELP-012)
   ---------------------------------------------------------------------------

   procedure Set_Command_Category_Description
     (Root : Root_Command_Access; Category : String_Type; Description : String_Type) is
   begin
      if Category_Description_Maps.Contains (Root.Command_Category_Descriptions, Category) then
         Category_Description_Maps.Replace (Root.Command_Category_Descriptions, Category, Description);
      else
         Category_Description_Maps.Insert (Root.Command_Category_Descriptions, Category, Description);
      end if;
   end Set_Command_Category_Description;

   procedure Set_Option_Category_Description
     (Root : Root_Command_Access; Category : String_Type; Description : String_Type) is
   begin
      if Category_Description_Maps.Contains (Root.Option_Category_Descriptions, Category) then
         Category_Description_Maps.Replace (Root.Option_Category_Descriptions, Category, Description);
      else
         Category_Description_Maps.Insert (Root.Option_Category_Descriptions, Category, Description);
      end if;
   end Set_Option_Category_Description;

   function Get_Command_Category_Description (Root : Root_Command_Access; Category : String_Type) return String_Type is
   begin
      if Category_Description_Maps.Contains (Root.Command_Category_Descriptions, Category) then
         return Category_Description_Maps.Element (Root.Command_Category_Descriptions, Category);
      else
         return Empty_String;
      end if;
   end Get_Command_Category_Description;

   function Get_Option_Category_Description (Root : Root_Command_Access; Category : String_Type) return String_Type is
   begin
      if Category_Description_Maps.Contains (Root.Option_Category_Descriptions, Category) then
         return Category_Description_Maps.Element (Root.Option_Category_Descriptions, Category);
      else
         return Empty_String;
      end if;
   end Get_Option_Category_Description;

   ---------------------------------------------------------------------------
   --  Version Metadata
   ---------------------------------------------------------------------------

   procedure Set_Version (Root : Root_Command_Access; Version : String_Type) is
   begin
      Root.Version := Version;
   end Set_Version;

   function Get_Version (Root : Root_Command_Access) return String_Type is
   begin
      return Root.Version;
   end Get_Version;

   ---------------------------------------------------------------------------
   --  Author Metadata
   ---------------------------------------------------------------------------

   procedure Set_Authors (Root : Root_Command_Access; Authors : Args.String_Type_Array) is
   begin
      --  Clear existing authors and add new ones
      String_Type_Vectors.Clear (Root.Authors);
      for I in Authors'Range loop
         String_Type_Vectors.Append (Root.Authors, Authors (I));
      end loop;
   end Set_Authors;

   procedure Add_Author (Root : Root_Command_Access; Author : String_Type) is
   begin
      String_Type_Vectors.Append (Root.Authors, Author);
   end Add_Author;

   function Get_Authors (Root : Root_Command_Access) return Args.String_Type_Array is
      Count : constant Natural := Natural (String_Type_Vectors.Length (Root.Authors));
   begin
      if Count = 0 then
         return Args.String_Type_Array'(1 .. 0 => Empty_String);
      end if;

      declare
         Result : Args.String_Type_Array (1 .. Count);
      begin
         for I in 1 .. Count loop
            Result (I) := String_Type_Vectors.Element (Root.Authors, String_Type_Vectors.Extended_Index (I));
         end loop;
         return Result;
      end;
   end Get_Authors;

   ---------------------------------------------------------------------------
   --  Extensible Metadata (Key-Value Store)
   ---------------------------------------------------------------------------

   procedure Set_Metadata (Root : Root_Command_Access; Key : String_Type; Value : String_Type) is
   begin
      if Metadata_Maps.Contains (Root.Metadata_Map, Key) then
         Metadata_Maps.Replace (Root.Metadata_Map, Key, Value);
      else
         Metadata_Maps.Insert (Root.Metadata_Map, Key, Value);
      end if;
   end Set_Metadata;

   function Get_Metadata (Root : Root_Command_Access; Key : String_Type) return String_Type is
   begin
      if Metadata_Maps.Contains (Root.Metadata_Map, Key) then
         return Metadata_Maps.Element (Root.Metadata_Map, Key);
      else
         return Empty_String;
      end if;
   end Get_Metadata;

   function Has_Metadata (Root : Root_Command_Access; Key : String_Type) return Boolean is
   begin
      return Metadata_Maps.Contains (Root.Metadata_Map, Key);
   end Has_Metadata;

   ---------------------------------------------------------------------------
   --  Epilogue (Bottom-of-Help Text)
   ---------------------------------------------------------------------------

   procedure Set_Epilogue (Root : Root_Command_Access; Epilogue : String_Type) is
   begin
      Root.Epilogue := Epilogue;
   end Set_Epilogue;

   function Get_Epilogue (Root : Root_Command_Access) return String_Type is
   begin
      return Root.Epilogue;
   end Get_Epilogue;

   ---------------------------------------------------------------------------
   --  Recursive Help Flag Addition
   ---------------------------------------------------------------------------

   procedure Add_Builtin_Help_Arg_Recursive (Root : Root_Command_Access; Command_Id : Cmd.Command_Id) is
      use type Args.Flag_Access;

      The_Command : Cmd.Command := Cmd.Get_Command (Root.Registry, Command_Id);

      --  Get the conflict-resolved help short name
      Help_Short : constant Character :=
        (if Root.Help_Flag /= null then Args.Get_Short_Name (Args.Argument_Access (Root.Help_Flag)) else 'h');
   begin
      --  Add help flag option definition to this command's options
      --  This ensures the parser recognizes the help flag for this command
      --  The actual help handling is done centrally in Run() after resolution
      Cmd.Add_Option
        (The_Command,
         Par.Def_Flag (Help_Short, To_String_Type ("help"), To_String_Type ("Display this help message and exit")));

      --  Update the command in registry with the added option
      Cmd.Update_Command (Root.Registry, Command_Id, The_Command);

      --  Recursively process all subcommands
      for I in 1 .. Cmd.Subcommand_Count (The_Command) loop
         declare
            Sub_Id : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Command, I);
         begin
            Add_Builtin_Help_Arg_Recursive (Root, Sub_Id);
         end;
      end loop;
   end Add_Builtin_Help_Arg_Recursive;

   ---------------------------------------------------------------------------
   --  Built-in Handlers
   ---------------------------------------------------------------------------

   procedure Handle_Help (Context : in out Ctx.Execution_Context) is
      use type Cmd.Command_Id_Extended;

      --  Get the number of positional arguments (command path components)
      Arg_Count : constant Natural := Ctx.Argument_Count (Context);
   begin
      if Current_Root = null then
         Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "Error: No root command set");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      if Arg_Count = 0 then
         --  No arguments: show root help
         Ada.Text_IO.Put (Generate_Help (Current_Root));
      else
         --  Resolve command path from positional arguments
         declare
            Current_Id : Cmd.Command_Id := Current_Root.Root_Id;
            Path       : Cmd.Command_Path (Cmd.Max_Path_Depth);
            Found      : Boolean := True;
         begin
            --  Start path with root
            Cmd.Path_Vectors.Append (Path, Current_Id);

            --  Walk through arguments to resolve command path
            for I in 1 .. Arg_Count loop
               declare
                  Arg_Result : constant Ctx.Argument_Result := Ctx.Get_Argument (Context, I);
                  Arg_Value  : constant String :=
                    (if Ctx.Has_Value (Arg_Result) then Ctx.Get_Value (Arg_Result) else "");
                  Sub_Id     : Cmd.Command_Id_Extended;
               begin
                  if Arg_Value'Length > 0 then
                     --  Look for subcommand with this name
                     Sub_Id := Cmd.Find_Subcommand (Current_Root.Registry, Current_Id, To_String_Type (Arg_Value));

                     if Sub_Id = Cmd.No_Command then
                        --  Unknown command - provide suggestions
                        declare
                           Available   : constant Sug.String_Array :=
                             Collect_Subcommand_Names (Current_Root.Registry, Current_Id);
                           Suggestions : constant Sug.Suggestion_Array :=
                             Sug.Suggest_Command (To_String_Type (Arg_Value), Available);
                        begin
                           Ada.Text_IO.Put_Line
                             (Ada.Text_IO.Standard_Error,
                              "Error: Unknown command '" & Arg_Value & "'." & Format_Suggestions (Suggestions));
                        end;
                        Ctx.Set_Exit_Code (Context, 1);
                        Found := False;
                        exit;
                     else
                        Current_Id := Sub_Id;
                        Cmd.Path_Vectors.Append (Path, Current_Id);
                     end if;
                  end if;
               end;
            end loop;

            if Found then
               --  Generate help for the resolved command with full path
               Ada.Text_IO.Put (Generate_Help (Current_Root, Current_Id, Path));
            end if;
         end;
      end if;
   end Handle_Help;

   procedure Handle_Version (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      if Current_Root = null then
         Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "Error: No root command set");
         return;
      end if;

      declare
         Ver      : constant String_Type := Get_Version (Current_Root);
         App_Name : constant String_Type := Get_Name (Current_Root);
      begin
         if String_Types.Length (Ver) > 0 then
            Ada.Text_IO.Put_Line (To_Latin_1 (App_Name) & " " & To_Latin_1 (Ver));
         else
            Ada.Text_IO.Put_Line (To_Latin_1 (App_Name) & " (no version set)");
         end if;
      end;
   end Handle_Version;

   ---------------------------------------------------------------------------
   --  Built-in Subcommand Creation
   ---------------------------------------------------------------------------

   procedure Add_Builtin_Help_Subcommand (Root : Root_Command_Access) is
      Help_Cmd : Cmd.Command :=
        Cmd.Make_Direct_Command (To_String_Type ("help"), To_String_Type ("Display help for a command"));
      Child_Id : Cmd.Command_Id;
   begin
      --  Set long description for the help command
      Cmd.Set_Long_Description
        (Help_Cmd,
         To_String_Type
           ("Display help information for any command."
            & ASCII.LF
            & "Usage: <app> help [COMMAND...]"
            & ASCII.LF
            & ASCII.LF
            & "Examples:"
            & ASCII.LF
            & "  <app> help          Show root help"
            & ASCII.LF
            & "  <app> help remote   Show help for 'remote' command"
            & ASCII.LF
            & "  <app> help remote add   Show help for 'remote add' command"));

      --  Add the help subcommand to root
      Cmd.Add_Subcommand (Registry => Root.Registry, Parent_Id => Root.Root_Id, Cmd => Help_Cmd, Child_Id => Child_Id);

      --  Register handler
      Exec.Attach_Handler (Root.Engine, Child_Id, Handle_Help'Access);

      --  Store the ID for future reference
      Help_Subcommand_Id := Child_Id;
   end Add_Builtin_Help_Subcommand;

   procedure Add_Builtin_Version_Subcommand (Root : Root_Command_Access) is
      Version_Cmd : Cmd.Command :=
        Cmd.Make_Direct_Command (To_String_Type ("version"), To_String_Type ("Display version information"));
      Child_Id    : Cmd.Command_Id;
   begin
      --  Add the version subcommand to root
      Cmd.Add_Subcommand
        (Registry => Root.Registry, Parent_Id => Root.Root_Id, Cmd => Version_Cmd, Child_Id => Child_Id);

      --  Register handler
      Exec.Attach_Handler (Root.Engine, Child_Id, Handle_Version'Access);

      --  Store the ID for future reference
      Version_Subcommand_Id := Child_Id;
   end Add_Builtin_Version_Subcommand;

   ---------------------------------------------------------------------------
   --  Command Path Utilities
   ---------------------------------------------------------------------------

   function Get_Path_String (Root_Cmd : Root_Command_Access; Path : Cmd.Command_Path) return String is
      Result   : Unbounded_String := Null_Unbounded_String;
      Path_Len : constant Natural := Cmd.Path_Length (Path);
   begin
      for I in 1 .. Path_Len loop
         declare
            Cmd_Id  : constant Cmd.Command_Id := Cmd.Path_Element (Path, I);
            The_Cmd : constant Cmd.Command := Cmd.Get_Command (Root_Cmd.Registry, Cmd_Id);
         begin
            if I > 1 then
               Append (Result, " ");
            end if;
            Append (Result, Cmd.Get_Name (The_Cmd));
         end;
      end loop;

      return To_String (Result);
   end Get_Path_String;

   function Get_Path_String (Root_Cmd : Root_Command_Access; Context : Ctx.Execution_Context) return String is
   begin
      return Get_Path_String (Root_Cmd, Ctx.Get_Command_Path (Context));
   end Get_Path_String;

   ---------------------------------------------------------------------------
   --  Help Generation
   ---------------------------------------------------------------------------

   LF : constant Character := ASCII.LF;

   --  Internal implementation with optional path
   function Generate_Help_Internal
     (Root_Cmd : Root_Command_Access; Command_Id : Cmd.Command_Id; Path : Cmd.Command_Path; Use_Path : Boolean)
      return String
   is
      use type Args.Flag_Access;

      Result      : Unbounded_String := Null_Unbounded_String;
      The_Command : constant Cmd.Command := Cmd.Get_Command (Root_Cmd.Registry, Command_Id);
      Name        : constant String := Cmd.Get_Name (The_Command);
      Desc        : constant String := Cmd.Get_Description (The_Command);
      Long_Desc   : constant String := Cmd.Get_Long_Description (The_Command);
      Is_Root     : constant Boolean := (Command_Id = Root_Cmd.Root_Id);
   begin
      --  Include version and authors at top for root command
      if Is_Root then
         declare
            Ver     : constant String_Type := Get_Version (Root_Cmd);
            Authors : constant Args.String_Type_Array := Get_Authors (Root_Cmd);
         begin
            --  Version header
            if String_Types.Length (Ver) > 0 then
               Append (Result, Name);
               Append (Result, " ");
               Append (Result, To_Latin_1 (Ver));
               Append (Result, LF);
            end if;

            --  Authors
            if Authors'Length > 0 then
               Append (Result, "Authors: ");
               for I in Authors'Range loop
                  if I > Authors'First then
                     Append (Result, ", ");
                  end if;
                  Append (Result, To_Latin_1 (Authors (I)));
               end loop;
               Append (Result, LF);
            end if;

            --  Separator after metadata
            if String_Types.Length (Ver) > 0 or else Authors'Length > 0 then
               Append (Result, LF);
            end if;
         end;
      end if;

      --  Usage line - show full path if provided, otherwise just command name
      Append (Result, "Usage: ");
      if Use_Path and then Cmd.Path_Length (Path) > 0 then
         Append (Result, Get_Path_String (Root_Cmd, Path));
      else
         Append (Result, Name);
      end if;
      Append (Result, " [OPTIONS]");
      if Cmd.Subcommand_Count (The_Command) > 0 then
         Append (Result, " [COMMAND]");
      end if;
      Append (Result, LF);
      Append (Result, LF);

      --  Description - use long description if available, fall back to short
      if Long_Desc'Length > 0 then
         Append (Result, Long_Desc);
         Append (Result, LF);
         Append (Result, LF);
      elsif Desc'Length > 0 then
         Append (Result, Desc);
         Append (Result, LF);
         Append (Result, LF);
      end if;

      --  Options section with category grouping
      declare
         function Effective_Env_Name (Arg : Args.Argument_Access) return String is
         begin
            return To_Latin_1
              (Env.Resolve_Effective_Name
                 (Long_Name       => Args.Get_Long_Name (Arg),
                  Prefix          => Root_Cmd.Env_Prefix,
                  Env_Name        => Args.Get_Env_Name (Arg),
                  Env_Is_Explicit => Args.Is_Env_Explicit (Arg)));
         end Effective_Env_Name;

         function Env_Modifier_Text (Arg : Args.Argument_Access) return String is
            Modifier_Text : Unbounded_String := Null_Unbounded_String;
            Has_Modifier  : Boolean := False;

            procedure Append_Modifier (Item : String) is
            begin
               if Has_Modifier then
                  Append (Modifier_Text, ", ");
               end if;
               Append (Modifier_Text, Item);
               Has_Modifier := True;
            end Append_Modifier;
         begin
            if Args.Is_Sensitive (Arg) then
               Append_Modifier ("sensitive");
            end if;

            if Args.Has_Allow_Empty_Env (Arg) then
               Append_Modifier ("empty value accepted");
            end if;

            return To_String (Modifier_Text);
         end Env_Modifier_Text;

         procedure Append_Env_Annotation (Arg : Args.Argument_Access) is
            Env_Name  : constant String := Effective_Env_Name (Arg);
            Modifiers : constant String := Env_Modifier_Text (Arg);
         begin
            if Env_Name'Length > 0 then
               Append (Result, " [env: ");
               Append (Result, Env_Name);
               if Modifiers'Length > 0 then
                  Append (Result, ", ");
                  Append (Result, Modifiers);
               end if;
               Append (Result, "]");
            end if;
         end Append_Env_Annotation;

         --  @relation(FUNC-SHELL-002-E)
         procedure Append_Environment_Variables_Section is
            Max_Env_Width : Natural := 0;
            Max_Arg_Width : Natural := 0;
            Has_Entries   : Boolean := False;

            function Env_Target (Arg : Args.Argument_Access) return String is
               Long_Name  : constant String := To_Latin_1 (Args.Get_Long_Name (Arg));
               Short_Name : constant Character := Args.Get_Short_Name (Arg);
            begin
               if Long_Name'Length > 0 then
                  return "--" & Long_Name;
               elsif Short_Name /= Character'Val (0) then
                  return "-" & String'(1 => Short_Name);
               else
                  return "";
               end if;
            end Env_Target;
         begin
            if not Is_Root or else not Root_Cmd.Env_Section_In_Help then
               return;
            end if;

            for I in 1 .. Root_Cmd.Custom_Args.Count loop
               declare
                  Arg_Entry : constant Custom_Arg_Entry := Root_Cmd.Custom_Args.Args (I);
                  Env_Name : constant String :=
                    (if Arg_Entry.Command_Id = Cmd.Command_Id_Extended (Root_Cmd.Root_Id)
                     then Effective_Env_Name (Arg_Entry.Arg)
                     else "");
                  Target   : constant String :=
                    (if Arg_Entry.Command_Id = Cmd.Command_Id_Extended (Root_Cmd.Root_Id)
                     then Env_Target (Arg_Entry.Arg)
                     else "");
               begin
                  if Env_Name'Length > 0 and then Target'Length > 0 then
                     Has_Entries := True;
                     if Env_Name'Length > Max_Env_Width then
                        Max_Env_Width := Env_Name'Length;
                     end if;
                     if Target'Length > Max_Arg_Width then
                        Max_Arg_Width := Target'Length;
                     end if;
                  end if;
               end;
            end loop;

            if not Has_Entries then
               return;
            end if;

            Append (Result, LF);
            Append (Result, "Environment variables:");
            Append (Result, LF);

            for I in 1 .. Root_Cmd.Custom_Args.Count loop
               declare
                  Arg_Entry  : constant Custom_Arg_Entry := Root_Cmd.Custom_Args.Args (I);
                  Env_Name  : constant String :=
                    (if Arg_Entry.Command_Id = Cmd.Command_Id_Extended (Root_Cmd.Root_Id)
                     then Effective_Env_Name (Arg_Entry.Arg)
                     else "");
                  Target    : constant String :=
                    (if Arg_Entry.Command_Id = Cmd.Command_Id_Extended (Root_Cmd.Root_Id)
                     then Env_Target (Arg_Entry.Arg)
                     else "");
                  Modifiers : constant String :=
                    (if Arg_Entry.Command_Id = Cmd.Command_Id_Extended (Root_Cmd.Root_Id)
                     then Env_Modifier_Text (Arg_Entry.Arg)
                     else "");
               begin
                  if Env_Name'Length > 0 and then Target'Length > 0 then
                     Append (Result, "  ");
                     Append (Result, Env_Name);
                     if Env_Name'Length < Max_Env_Width then
                        Append (Result, String'(1 .. Max_Env_Width - Env_Name'Length => ' '));
                     end if;
                     Append (Result, "  ");
                     Append (Result, Target);
                     if Target'Length < Max_Arg_Width then
                        Append (Result, String'(1 .. Max_Arg_Width - Target'Length => ' '));
                     end if;
                     if Modifiers'Length > 0 then
                        Append (Result, "  (");
                        Append (Result, Modifiers);
                        Append (Result, ")");
                     end if;
                     Append (Result, LF);
                  end if;
               end;
            end loop;
         end Append_Environment_Variables_Section;

         --  Helper procedure to append a single option/flag entry
         procedure Append_Option_Entry (Arg : Args.Argument_Access) is
            Long_Name      : constant String := To_Latin_1 (Args.Get_Name (Arg));
            Short_Name     : constant Character := Args.Get_Short_Name (Arg);
            Desc_Text      : constant String := To_Latin_1 (Args.Get_Description (Arg));
            Is_Flag_Arg    : constant Boolean := Args.Is_Flag (Arg);
            Allowed_Values : constant String :=
              (if Is_Flag_Arg then "" else To_Latin_1 (Args.Get_Allowed_Values_Description (Arg.all)));
            Arity_Desc     : constant String :=
              (if Is_Flag_Arg then "" else Aclida.CLI.Help.Get_Arity_Description (Args.Get_Arity (Arg)));
            Default_Val    : constant String := To_Latin_1 (Args.Get_Default_Value_As_String (Arg));
            Hide_Default   : constant Boolean := Is_Flag_Arg and then Args.Has_Default_Value_Hidden (Arg);
            Name_Part      : Unbounded_String := Null_Unbounded_String;
            Opt_Width      : constant Natural := 24;
         begin
            --  Build the name display (e.g., "-v, --verbose" or "--verbose" or "-v")
            if Short_Name /= Character'Val (0) then
               Append (Name_Part, "-");
               Append (Name_Part, Short_Name);
               if Long_Name'Length > 0 then
                  Append (Name_Part, ", ");
               end if;
            else
               Append (Name_Part, "    ");
            end if;

            if Long_Name'Length > 0 then
               --  Check for negatable flag
               if Is_Flag_Arg and then not Args.Has_Negation_Suppressed (Arg) then
                  Append (Name_Part, "--[no-]");
                  Append (Name_Part, Long_Name);
               else
                  Append (Name_Part, "--");
                  Append (Name_Part, Long_Name);
               end if;
            end if;

            --  Add value placeholder for options (non-flags)
            if not Is_Flag_Arg then
               Append (Name_Part, " <VALUE>");
            end if;

            --  Format output with padding
            declare
               Name_Str          : constant String := To_String (Name_Part);
               Padding           : constant Natural :=
                 (if Name_Str'Length < Opt_Width then Opt_Width - Name_Str'Length else 2);
               Is_Deprecated_Arg : constant Boolean := Args.Is_Deprecated (Arg);
               Depr_Msg          : constant String :=
                 (if Is_Deprecated_Arg then To_Latin_1 (Args.Get_Deprecation_Message (Arg)) else "");
            begin
               Append (Result, "  ");
               Append (Result, Name_Str);
               Append (Result, String'(1 .. Padding => ' '));
               Append (Result, Desc_Text);

               --  Add deprecation marker after description
               if Is_Deprecated_Arg then
                  if Depr_Msg'Length > 0 then
                     Append (Result, " (DEPRECATED: ");
                     Append (Result, Depr_Msg);
                     Append (Result, ")");
                  else
                     Append (Result, " (DEPRECATED)");
                  end if;
               end if;

               --  Add arity description
               if Arity_Desc'Length > 0 then
                  Append (Result, " ");
                  Append (Result, Arity_Desc);
               end if;

               --  Add default value (unless hidden for flags)
               if Default_Val'Length > 0 and then not Hide_Default then
                  Append (Result, " [default: ");
                  Append (Result, Default_Val);
                  Append (Result, "]");
               end if;

               --  Add env annotation for env-backed options/flags.
               --  Sensitive options expose only the env name, never the value.
               --  @relation(FUNC-SHELL-002-E)
               Append_Env_Annotation (Arg);

               Append (Result, LF);

               --  Add allowed values on separate line (for options only)
               if Allowed_Values'Length > 0 then
                  Append (Result, String'(1 .. Opt_Width + 2 => ' '));
                  Append (Result, "Allowed: ");
                  Append (Result, Allowed_Values);
                  Append (Result, LF);
               end if;
            end;
         end Append_Option_Entry;

         --  Helper to append built-in help flag
         procedure Append_Help_Flag is
            Help_Short : constant Character :=
              (if Root_Cmd.Help_Flag /= null then Args.Get_Short_Name (Args.Argument_Access (Root_Cmd.Help_Flag))
               else 'h');
         begin
            if Help_Short /= ASCII.NUL then
               Append (Result, "  -");
               Append (Result, Help_Short);
               Append (Result, ", --help              Display this help message and exit");
            else
               Append (Result, "      --help              Display this help message and exit");
            end if;
            Append (Result, LF);
         end Append_Help_Flag;

         --  Helper to append built-in version flag
         procedure Append_Version_Flag is
            Version_Short : constant Character :=
              (if Root_Cmd.Version_Flag /= null then Args.Get_Short_Name (Args.Argument_Access (Root_Cmd.Version_Flag))
               else 'V');
         begin
            if Version_Short /= ASCII.NUL then
               Append (Result, "  -");
               Append (Result, Version_Short);
               Append (Result, ", --version           Display version information and exit");
            else
               Append (Result, "      --version           Display version information and exit");
            end if;
            Append (Result, LF);
         end Append_Version_Flag;

         --  Category tracking for options
         Max_Opt_Categories : constant := 32;

         type Opt_Category_Entry is record
            Name : Unbounded_String;
            Used : Boolean := False;
         end record;

         --  Helper: check if Target_Id is an ancestor of the current command
         function Is_Ancestor_Of_Current (Target_Id : Cmd.Command_Id_Extended) return Boolean is
            Current : Cmd.Command_Id_Extended := Command_Id;
         begin
            if Target_Id = Cmd.No_Command then
               return False;
            end if;
            loop
               Current := Cmd.Get_Parent_Command (Root_Cmd.Registry, Cmd.Command_Id (Current));
               exit when Current = Cmd.No_Command;
               if Current = Target_Id then
                  return True;
               end if;
            end loop;
            return False;
         end Is_Ancestor_Of_Current;

         --  Helper: check if a Custom_Arg entry belongs to this command
         function Is_Own_Option (Entry_Cmd_Id : Cmd.Command_Id_Extended) return Boolean is
         begin
            return Entry_Cmd_Id = Cmd.Command_Id_Extended (Command_Id);
         end Is_Own_Option;

         --  Helper: check if a Custom_Arg entry is from an ancestor command
         function Is_Inherited_Option (Entry_Cmd_Id : Cmd.Command_Id_Extended) return Boolean is
         begin
            return Entry_Cmd_Id /= Cmd.Command_Id_Extended (Command_Id) and then Is_Ancestor_Of_Current (Entry_Cmd_Id);
         end Is_Inherited_Option;

         --  Helper: render category header with optional description
         procedure Append_Category_Header (Cat_Name_Str : String) is
            Cat_Name_ST  : constant String_Type := To_String_Type (Cat_Name_Str);
            Cat_Desc     : constant String_Type := Get_Option_Category_Description (Root_Cmd, Cat_Name_ST);
            Cat_Desc_Str : constant String := To_Latin_1 (Cat_Desc);
         begin
            Append (Result, Cat_Name_Str);

            if Cat_Desc_Str'Length > 0 then
               if Ada.Strings.Fixed.Index (Cat_Desc_Str, [1 => ASCII.LF]) = 0
                 and then Cat_Name_Str'Length + 1 + Cat_Desc_Str'Length <= 120
               then
                  Append (Result, ' ');
                  Append (Result, Cat_Desc_Str);
                  Append (Result, LF);
               else
                  Append (Result, LF);
                  declare
                     Desc  : constant String := Cat_Desc_Str;
                     Start : Positive := Desc'First;
                     Pos   : Natural;
                  begin
                     loop
                        Pos := Ada.Strings.Fixed.Index (Desc (Start .. Desc'Last), [1 => ASCII.LF]);
                        if Pos = 0 then
                           Append (Result, "  " & Desc (Start .. Desc'Last));
                           Append (Result, LF);
                           exit;
                        else
                           Append (Result, "  " & Desc (Start .. Pos - 1));
                           Append (Result, LF);
                           Start := Pos + 1;
                           exit when Start > Desc'Last;
                        end if;
                     end loop;
                  end;
               end if;
            else
               Append (Result, LF);
            end if;
         end Append_Category_Header;

         --  Helper: collect unique categories from matching options and output them
         --  Filter is a function that decides which Custom_Arg entries to include
         procedure Append_Filtered_Options
           (Filter_Own               : Boolean;
            Filter_Inherited         : Boolean;
            Include_Built_In_Help    : Boolean;
            Include_Built_In_Version : Boolean)
         is
            Local_Categories     : array (1 .. Max_Opt_Categories) of Opt_Category_Entry;
            Local_Category_Count : Natural := 0;
            Has_Options          : Boolean := False;
         begin
            --  First pass: collect unique categories from matching args
            for I in 1 .. Root_Cmd.Custom_Args.Count loop
               declare
                  Entry_Cmd_Id : constant Cmd.Command_Id_Extended := Root_Cmd.Custom_Args.Args (I).Command_Id;
                  Matches      : constant Boolean :=
                    (Filter_Own and then Is_Own_Option (Entry_Cmd_Id))
                    or else (Filter_Inherited
                             and then Is_Inherited_Option (Entry_Cmd_Id)
                             and then Args.Is_Inheritable (Root_Cmd.Custom_Args.Args (I).Arg));
                  Arg          : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (I).Arg;
                  Cat          : constant String := (if Matches then To_Latin_1 (Args.Get_Category (Arg)) else "");
                  Found        : Boolean := False;
               begin
                  if Matches then
                     Has_Options := True;
                     if Cat'Length > 0 then
                        for J in 1 .. Local_Category_Count loop
                           if To_String (Local_Categories (J).Name) = Cat then
                              Found := True;
                              exit;
                           end if;
                        end loop;

                        if not Found and then Local_Category_Count < Max_Opt_Categories then
                           Local_Category_Count := Local_Category_Count + 1;
                           Local_Categories (Local_Category_Count).Name := To_Unbounded_String (Cat);
                           Local_Categories (Local_Category_Count).Used := True;
                        end if;
                     end if;
                  end if;
               end;
            end loop;

            --  Nothing to show if no matching options and no built-in flags requested
            if not Has_Options and then not Include_Built_In_Help and then not Include_Built_In_Version then
               return;
            end if;

            --  Sort categories alphabetically (simple insertion sort)
            for I in 2 .. Local_Category_Count loop
               declare
                  Key : constant Opt_Category_Entry := Local_Categories (I);
                  J   : Natural := I - 1;
               begin
                  while J >= 1 and then To_String (Local_Categories (J).Name) > To_String (Key.Name) loop
                     Local_Categories (J + 1) := Local_Categories (J);
                     J := J - 1;
                  end loop;
                  Local_Categories (J + 1) := Key;
               end;
            end loop;

            --  Output categorized options first
            for Cat_Idx in 1 .. Local_Category_Count loop
               Append (Result, LF);
               Append_Category_Header (To_String (Local_Categories (Cat_Idx).Name));

               for I in 1 .. Root_Cmd.Custom_Args.Count loop
                  declare
                     Entry_Cmd_Id : constant Cmd.Command_Id_Extended := Root_Cmd.Custom_Args.Args (I).Command_Id;
                     Matches      : constant Boolean :=
                       (Filter_Own and then Is_Own_Option (Entry_Cmd_Id))
                       or else (Filter_Inherited and then Is_Inherited_Option (Entry_Cmd_Id));
                     Arg          : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (I).Arg;
                     Cat          : constant String := To_Latin_1 (Args.Get_Category (Arg));
                  begin
                     if Matches and then Cat = To_String (Local_Categories (Cat_Idx).Name) then
                        Append_Option_Entry (Arg);
                     end if;
                  end;
               end loop;
            end loop;

            --  Output uncategorized options
            Append (Result, LF);
            if Filter_Inherited and then not Filter_Own then
               Append (Result, "Inherited Options:");
            else
               Append (Result, "Options:");
            end if;
            Append (Result, LF);

            --  Uncategorized matching args
            for I in 1 .. Root_Cmd.Custom_Args.Count loop
               declare
                  Entry_Cmd_Id : constant Cmd.Command_Id_Extended := Root_Cmd.Custom_Args.Args (I).Command_Id;
                  Matches      : constant Boolean :=
                    (Filter_Own and then Is_Own_Option (Entry_Cmd_Id))
                    or else (Filter_Inherited
                             and then Is_Inherited_Option (Entry_Cmd_Id)
                             and then Args.Is_Inheritable (Root_Cmd.Custom_Args.Args (I).Arg));
                  Arg          : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (I).Arg;
                  Cat          : constant String := To_Latin_1 (Args.Get_Category (Arg));
               begin
                  if Matches and then Cat'Length = 0 then
                     Append_Option_Entry (Arg);
                  end if;
               end;
            end loop;

            --  Built-in flags (always uncategorized)
            if Include_Built_In_Help then
               Append_Help_Flag;
            end if;
            if Include_Built_In_Version then
               Append_Version_Flag;
            end if;
         end Append_Filtered_Options;

      begin
         if Is_Root then
            --  Root command: show own options + built-in help & version flags
            Append_Filtered_Options
              (Filter_Own               => True,
               Filter_Inherited         => False,
               Include_Built_In_Help    => True,
               Include_Built_In_Version => True);

         else
            --  Non-root command: show own options + help flag
            Append_Filtered_Options
              (Filter_Own               => True,
               Filter_Inherited         => False,
               Include_Built_In_Help    => True,
               Include_Built_In_Version => False);

            --  Show inherited options from ancestor commands if enabled.
            --  Built-in --version is root-specific and not inherited.
            if Root_Cmd.Show_Inherited_Options then
               Append_Filtered_Options
                 (Filter_Own               => False,
                  Filter_Inherited         => True,
                  Include_Built_In_Help    => False,
                  Include_Built_In_Version => False);
            end if;
         end if;
         Append_Environment_Variables_Section;
      end;

      --  Subcommands section with category grouping
      if Cmd.Subcommand_Count (The_Command) > 0 then
         declare
            --  Helper procedure to append a single command entry
            procedure Append_Command_Entry (Sub_Id : Cmd.Command_Id) is
               Sub_Cmd        : constant Cmd.Command := Cmd.Get_Command (Root_Cmd.Registry, Sub_Id);
               Sub_Name       : constant String := Cmd.Get_Name (Sub_Cmd);
               Sub_Desc       : constant String := Cmd.Get_Description (Sub_Cmd);
               Sub_Deprecated : constant Boolean := Cmd.Is_Deprecated (Sub_Cmd);
               Sub_Depr_Msg   : constant String :=
                 (if Sub_Deprecated then Cmd.Get_Deprecation_Message (Sub_Cmd) else "");
               Padding        : constant Natural := (if Sub_Name'Length < 18 then 18 - Sub_Name'Length else 2);
            begin
               --  Skip hidden commands (e.g. __complete) @relation(FUNC-SHELL-005)
               if Cmd.Is_Hidden (Sub_Cmd) then
                  return;
               end if;

               Append (Result, "  ");
               Append (Result, Sub_Name);
               Append (Result, String'(1 .. Padding => ' '));
               Append (Result, Sub_Desc);

               --  Add deprecation marker for commands
               if Sub_Deprecated then
                  if Sub_Depr_Msg'Length > 0 then
                     Append (Result, " (DEPRECATED: ");
                     Append (Result, Sub_Depr_Msg);
                     Append (Result, ")");
                  else
                     Append (Result, " (DEPRECATED)");
                  end if;
               end if;

               Append (Result, LF);
            end Append_Command_Entry;

            --  Maximum categories we can track
            Max_Categories : constant := 32;

            type Category_Entry is record
               Name : Unbounded_String;
               Used : Boolean := False;
            end record;

            Categories        : array (1 .. Max_Categories) of Category_Entry;
            Category_Count    : Natural := 0;
            Has_Uncategorized : Boolean := False;

            --  First pass: collect unique categories
         begin
            for I in 1 .. Cmd.Subcommand_Count (The_Command) loop
               declare
                  Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Command, I);
                  Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Root_Cmd.Registry, Sub_Id);
                  Cat     : constant String := Cmd.Get_Category (Sub_Cmd);
                  Found   : Boolean := False;
               begin
                  --  Skip hidden commands (e.g. __complete) @relation(FUNC-SHELL-005)
                  if Cmd.Is_Hidden (Sub_Cmd) then
                     null;
                  elsif Cat'Length = 0 then
                     Has_Uncategorized := True;
                  else
                     --  Check if category already exists
                     for J in 1 .. Category_Count loop
                        if To_String (Categories (J).Name) = Cat then
                           Found := True;
                           exit;
                        end if;
                     end loop;

                     --  Add new category if not found
                     if not Found and then Category_Count < Max_Categories then
                        Category_Count := Category_Count + 1;
                        Categories (Category_Count).Name := To_Unbounded_String (Cat);
                        Categories (Category_Count).Used := True;
                     end if;
                  end if;
               end;
            end loop;

            --  Sort categories alphabetically (simple insertion sort)
            for I in 2 .. Category_Count loop
               declare
                  Key : constant Category_Entry := Categories (I);
                  J   : Natural := I - 1;
               begin
                  while J >= 1 and then To_String (Categories (J).Name) > To_String (Key.Name) loop
                     Categories (J + 1) := Categories (J);
                     J := J - 1;
                  end loop;
                  Categories (J + 1) := Key;
               end;
            end loop;

            --  Output categorized commands first
            for Cat_Idx in 1 .. Category_Count loop
               Append (Result, LF);

               --  Render category header with optional description (FUNC-HELP-012) @relation(FUNC-HELP-012)
               declare
                  Cat_Name_Str : constant String := To_String (Categories (Cat_Idx).Name);
                  Cat_Name_ST  : constant String_Type := To_String_Type (Cat_Name_Str);
                  Cat_Desc     : constant String_Type := Get_Command_Category_Description (Root_Cmd, Cat_Name_ST);
                  Cat_Desc_Str : constant String := To_Latin_1 (Cat_Desc);
               begin
                  Append (Result, Cat_Name_Str);

                  if Cat_Desc_Str'Length > 0 then
                     if Ada.Strings.Fixed.Index (Cat_Desc_Str, [1 => ASCII.LF]) = 0
                       and then Cat_Name_Str'Length + 1 + Cat_Desc_Str'Length <= 120
                     then
                        --  Short description: same line
                        Append (Result, ' ');
                        Append (Result, Cat_Desc_Str);
                        Append (Result, LF);
                     else
                        --  Long/multi-line description: next line, indented
                        Append (Result, LF);
                        declare
                           Desc  : constant String := Cat_Desc_Str;
                           Start : Positive := Desc'First;
                           Pos   : Natural;
                        begin
                           loop
                              Pos := Ada.Strings.Fixed.Index (Desc (Start .. Desc'Last), [1 => ASCII.LF]);
                              if Pos = 0 then
                                 Append (Result, "  " & Desc (Start .. Desc'Last));
                                 Append (Result, LF);
                                 exit;
                              else
                                 Append (Result, "  " & Desc (Start .. Pos - 1));
                                 Append (Result, LF);
                                 Start := Pos + 1;
                                 exit when Start > Desc'Last;
                              end if;
                           end loop;
                        end;
                     end if;
                  else
                     Append (Result, LF);
                  end if;
               end;

               --  Output all commands in this category
               for I in 1 .. Cmd.Subcommand_Count (The_Command) loop
                  declare
                     Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Command, I);
                     Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Root_Cmd.Registry, Sub_Id);
                     Cat     : constant String := Cmd.Get_Category (Sub_Cmd);
                  begin
                     if Cat = To_String (Categories (Cat_Idx).Name) then
                        Append_Command_Entry (Sub_Id);
                     end if;
                  end;
               end loop;
            end loop;

            --  Output uncategorized commands under "Commands:" header
            if Has_Uncategorized then
               Append (Result, LF);
               Append (Result, "Commands:");
               Append (Result, LF);

               for I in 1 .. Cmd.Subcommand_Count (The_Command) loop
                  declare
                     Sub_Id  : constant Cmd.Command_Id := Cmd.Get_Subcommand_Id (The_Command, I);
                     Sub_Cmd : constant Cmd.Command := Cmd.Get_Command (Root_Cmd.Registry, Sub_Id);
                     Cat     : constant String := Cmd.Get_Category (Sub_Cmd);
                  begin
                     if Cat'Length = 0 then
                        Append_Command_Entry (Sub_Id);
                     end if;
                  end;
               end loop;
            end if;
         end;
      end if;

      --  Epilogue section (displayed at the very bottom)
      --  Only show for root command; preserve formatting as-is
      if Is_Root then
         declare
            Epi : constant String := To_Latin_1 (Root_Cmd.Epilogue);
         begin
            if Epi'Length > 0 then
               Append (Result, LF);
               Append (Result, Epi);
               Append (Result, LF);
            end if;
         end;
      end if;

      return To_String (Result);
   end Generate_Help_Internal;

   --  Public wrappers

   function Generate_Help (Root_Cmd : Root_Command_Access) return String is
   begin
      return
        Generate_Help_Internal (Root_Cmd, Root_Cmd.Root_Id, Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth), False);
   end Generate_Help;

   function Generate_Help (Root_Cmd : Root_Command_Access; Command_Id : Cmd.Command_Id) return String is
   begin
      return Generate_Help_Internal (Root_Cmd, Command_Id, Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth), False);
   end Generate_Help;

   function Generate_Help
     (Root_Cmd : Root_Command_Access; Command_Id : Cmd.Command_Id; Path : Cmd.Command_Path) return String is
   begin
      return Generate_Help_Internal (Root_Cmd, Command_Id, Path, True);
   end Generate_Help;

   ---------------------------------------------------------------------------
   --  Main Entry Point
   ---------------------------------------------------------------------------

   function Run (Root_Cmd : Root_Command_Access) return Exit_Code is
      use type Cmd.Command_Id_Extended;
      use type Args.Flag_Access;

      --  Build argument vector from command line
      Arg_Count   : constant Natural := Ada.Command_Line.Argument_Count;
      Args_Vector : Str_Vec.Vector (Str_Vec.Capacity_Range (Arg_Count + 1));

      --  Helper to check if argument matches a short option
      function Matches_Short (Arg : String_Type; Short : Character_Type) return Boolean is
      begin
         return
           Short /= ASCII.NUL
           and then String_Types.Length (Arg) = 2
           and then String_Types.Element (Arg, 1) = '-'
           and then String_Types.Element (Arg, 2) = Short;
      end Matches_Short;

      --  Short names for help/version (set after Setup_Builtin_Flags)
      Help_Short    : Character_Type;
      Version_Short : Character_Type;
   begin
      --  Set current root for built-in handlers
      Current_Root := Root_Cmd;

      --  Step 0: Setup built-in flags with conflict resolution
      --  This must happen BEFORE early-exit checks so we know which
      --  short names to check for (-h or -? for help, -V or none for version)
      Setup_Builtin_Flags (Root_Cmd);

      --  Step 0.1: Add built-in subcommands (help and version)
      --  These are added at Run() time so they don't interfere with user setup
      Add_Builtin_Help_Subcommand (Root_Cmd);
      Add_Builtin_Version_Subcommand (Root_Cmd);

      --  Step 0.1.1: Add built-in completion subcommands if enabled
      if Root_Cmd.Completion_Enabled then
         Add_Builtin_Completion_Subcommand (Root_Cmd);
      end if;

      --  Step 0.2: Add help flag definitions to all commands in the tree
      --  Uses the conflict-resolved short name from Setup_Builtin_Flags
      Add_Builtin_Help_Arg_Recursive (Root_Cmd, Root_Cmd.Root_Id);

      --  Get the actual short names from the created flags
      Help_Short :=
        (if Root_Cmd.Help_Flag /= null then Args.Get_Short_Name (Args.Argument_Access (Root_Cmd.Help_Flag)) else 'h');
      Version_Short :=
        (if Root_Cmd.Version_Flag /= null then Args.Get_Short_Name (Args.Argument_Access (Root_Cmd.Version_Flag))
         else 'V');

      --  Step 1-2: Check for --version and --help early exit before full parsing
      --  Uses the extracted pure helper for testability
      if Arg_Count > 0 then
         declare
            Cmd_Args : Args.String_Type_Array (1 .. Arg_Count);
         begin
            for I in 1 .. Arg_Count loop
               Cmd_Args (I) := To_String_Type (Ada.Command_Line.Argument (I));
            end loop;

            case Should_Early_Exit (Cmd_Args, Help_Short, Version_Short) is
               when Show_Version =>
                  declare
                     Ver      : constant String_Type := Get_Version (Root_Cmd);
                     App_Name : constant String_Type := Get_Name (Root_Cmd);
                  begin
                     if String_Types.Length (Ver) > 0 then
                        Ada.Text_IO.Put_Line (To_Latin_1 (App_Name) & " " & To_Latin_1 (Ver));
                     else
                        Ada.Text_IO.Put_Line (To_Latin_1 (App_Name) & " (no version set)");
                     end if;
                  end;
                  return Exit_Success;

               when Show_Help =>
                  Ada.Text_IO.Put (Generate_Help (Root_Cmd));
                  return Exit_Success;

               when Continue =>
                  null;  --  Proceed to full parsing
            end case;
         end;
      end if;

      --  Step 3: Build argument vector for lexer
      for I in 1 .. Arg_Count loop
         Str_Vec.Append_String (Args_Vector, Ada.Command_Line.Argument (I));
      end loop;

      --  Step 4: Build option definitions for POSIX-compliant tokenization
      --  Build option definitions from registered custom arguments so the
      --  lexer can correctly tokenize combined short options with values
      --  (e.g., -vp1234 as flag v + option p with value "1234")
      declare
         --  Lexer option definitions for tokenization
         --  +2 for built-in help and version flags
         Lexer_Defs      : Lex.Lexer_Option_Def_Array (1 .. Root_Cmd.Custom_Args.Count + 2);
         Lexer_Def_Count : Natural := 0;

         --  Parser option definitions for semantic analysis
         Parser_Defs : Par.Option_Vector (Par.Max_Options);
      begin
         --  Add built-in help flag to parser/lexer definitions
         --  Uses conflict-resolved short name (Help_Short)
         if Help_Short /= ASCII.NUL then
            Lexer_Def_Count := Lexer_Def_Count + 1;
            Lexer_Defs (Lexer_Def_Count) := (Short_Name => Help_Short, Requires_Value => False);
         end if;
         Par.Option_Vectors.Append (Parser_Defs, Par.Def_Flag (Help_Short, To_String_Type ("help"), Empty_String));

         --  Add built-in version flag to parser/lexer definitions
         --  Uses conflict-resolved short name (Version_Short)
         if Version_Short /= ASCII.NUL then
            Lexer_Def_Count := Lexer_Def_Count + 1;
            Lexer_Defs (Lexer_Def_Count) := (Short_Name => Version_Short, Requires_Value => False);
         end if;
         Par.Option_Vectors.Append
           (Parser_Defs, Par.Def_Flag (Version_Short, To_String_Type ("version"), Empty_String));

         --  Build both lexer and parser option definitions from custom args
         for I in 1 .. Root_Cmd.Custom_Args.Count loop
            declare
               Reg_Arg      : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (I).Arg;
               Long_Name    : constant String_Type := Args.Get_Name (Reg_Arg);
               Short_Name   : constant Character := Args.Get_Short_Name (Reg_Arg);
               Requires_Val : constant Boolean := not Args.Is_Flag (Reg_Arg);
            begin
               --  Add lexer definition (only for options with short names)
               if Short_Name /= ASCII.NUL then
                  Lexer_Def_Count := Lexer_Def_Count + 1;
                  Lexer_Defs (Lexer_Def_Count) := (Short_Name => Short_Name, Requires_Value => Requires_Val);
               end if;

               --  Add parser definition
               if Args.Is_Flag (Reg_Arg) then
                  Par.Option_Vectors.Append (Parser_Defs, Par.Def_Flag (Short_Name, Long_Name, Empty_String));
               else
                  Par.Option_Vectors.Append (Parser_Defs, Par.Def_Option (Short_Name, Long_Name, True, Empty_String));
               end if;
            end;
         end loop;

         --  Step 5: Tokenize with option-aware lexer (POSIX Guideline 5)
         declare
            Lex_Result : constant Lex.Tokenize_Result :=
              Lex.Tokenize_Args_With_Options (Args_Vector, Lexer_Defs (1 .. Lexer_Def_Count));
         begin
            if not Lex.Is_Success (Lex_Result) then
               Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "Error: " & To_Latin_1 (Lex_Result.Error_Message));
               return Exit_Usage_Error;
            end if;

            --  Step 6: Parse tokens with option definitions
            declare
               --  Pass the configured unknown parameter mode @relation(FUNC-PARSE-007)
               Parse_Result : constant Par.Parse_Result :=
                 Par.Parse_With_Options (Lex_Result.Tokens, Parser_Defs, Root_Cmd.Unknown_Mode);
            begin
               if not Par.Is_Success (Parse_Result) then
                  declare
                     Error_Msg          : constant String := To_Latin_1 (Parse_Result.Error_Message);
                     Unknown_Opt_Prefix : constant String := "Unknown option: ";
                  begin
                     --  Check if this is an unknown option error
                     if Error_Msg'Length > Unknown_Opt_Prefix'Length
                       and then Error_Msg (Error_Msg'First .. Error_Msg'First + Unknown_Opt_Prefix'Length - 1)
                                = Unknown_Opt_Prefix
                     then
                        --  Extract the unknown option name
                        declare
                           Unknown_Opt : constant String :=
                             Error_Msg (Error_Msg'First + Unknown_Opt_Prefix'Length .. Error_Msg'Last);
                           Available   : constant Sug.String_Array := Collect_Option_Names (Root_Cmd);
                           Suggestions : constant Sug.Suggestion_Array :=
                             Sug.Suggest_Option (To_String_Type (Unknown_Opt), Available);
                        begin
                           Ada.Text_IO.Put_Line
                             (Ada.Text_IO.Standard_Error,
                              "Error: Unknown option '" & Unknown_Opt & "'." & Format_Suggestions (Suggestions));
                        end;
                     else
                        --  Other parse errors - show as-is
                        Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "Error: " & Error_Msg);
                     end if;
                  end;
                  return Exit_Usage_Error;
               end if;

               --  Step 6: Resolve command path
               declare
                  Resolution : constant Cmd.Resolution_Result :=
                    Cmd.Resolve_Command
                      (Registry => Root_Cmd.Registry, Tree => Parse_Result.Tree, Implicit_Root => True);
               begin
                  if not Cmd.Is_Resolved (Resolution) then
                     --  Handle resolution errors
                     case Resolution.Status is
                        when Cmd.Resolution_Unknown_Cmd =>
                           declare
                              Unknown_Name : constant String := To_Latin_1 (Resolution.Error_Name);
                              --  Get parent command for suggestion lookup
                              --  Use last resolved command or root if none resolved
                              Parent_Id    : constant Cmd.Command_Id :=
                                (if Cmd.Path_Length (Resolution.Path) > 0 then Cmd.Path_Leaf (Resolution.Path)
                                 else Root_Cmd.Root_Id);
                              Available    : constant Sug.String_Array :=
                                Collect_Subcommand_Names (Root_Cmd.Registry, Parent_Id);
                              Suggestions  : constant Sug.Suggestion_Array :=
                                Sug.Suggest_Command (To_String_Type (Unknown_Name), Available);
                           begin
                              Ada.Text_IO.Put_Line
                                (Ada.Text_IO.Standard_Error,
                                 "Error: Unknown command '" & Unknown_Name & "'." & Format_Suggestions (Suggestions));
                           end;

                        when Cmd.Resolution_No_Root =>
                           Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "Error: No root command configured");

                        when Cmd.Resolution_Empty_Input =>
                           --  No subcommand specified, show help
                           Ada.Text_IO.Put (Generate_Help (Root_Cmd));
                           return Exit_Success;

                        when Cmd.Resolution_Success =>
                           null;  --  Won't reach here
                     end case;
                     return Exit_Usage_Error;
                  end if;

                  --  Step 6.5: Check for potential unknown command at root
                  --  If resolution succeeded to root but there are remaining args
                  --  that look like command names (not options), suggest corrections.
                  --  Skip this check in Direct Mode (FUNC-CMD-006) @relation(FUNC-CMD-006) where all args
                  --  are treated as positional arguments, not subcommands.
                  declare
                     Resolved_Id        : constant Cmd.Command_Id := Cmd.Path_Leaf (Resolution.Path);
                     Resolved_Cmd_Check : constant Cmd.Command := Cmd.Get_Command (Root_Cmd.Registry, Resolved_Id);
                     Has_Subcommands    : constant Boolean := Cmd.Subcommand_Count (Resolved_Cmd_Check) > 0;
                     Is_Direct          : constant Boolean := Cmd.Is_Direct_Mode (Resolved_Cmd_Check);
                  begin
                     if Resolved_Id = Root_Cmd.Root_Id
                       and then Has_Subcommands
                       and then not Is_Direct
                       and then Resolution.Remaining_Args > 0
                       and then Resolution.Remaining_Args <= Parse_Result.Tree.Argument_Count
                     then
                        declare
                           First_Arg : constant String :=
                             AST.Get_Argument (Parse_Result.Tree, Resolution.Remaining_Args);
                        begin
                           --  Check if first remaining arg looks like a command
                           --  (doesn't start with '-')
                           if First_Arg'Length > 0 and then First_Arg (First_Arg'First) /= '-' then
                              --  Potential unknown command - provide suggestions
                              declare
                                 Available   : constant Sug.String_Array :=
                                   Collect_Subcommand_Names (Root_Cmd.Registry, Resolved_Id);
                                 Suggestions : constant Sug.Suggestion_Array :=
                                   Sug.Suggest_Command (To_String_Type (First_Arg), Available);
                              begin
                                 --  Always show unknown command error
                                 --  Include suggestions if available
                                 Ada.Text_IO.Put_Line
                                   (Ada.Text_IO.Standard_Error,
                                    "Error: Unknown command '" & First_Arg & "'." & Format_Suggestions (Suggestions));
                                 return Exit_Usage_Error;
                              end;
                           end if;
                        end;
                     end if;
                  end;

                  --  Step 7: Create execution context
                  declare
                     Resolved_Cmd_Id   : constant Cmd.Command_Id := Cmd.Path_Leaf (Resolution.Path);
                     Resolved_Cmd      : constant Cmd.Command := Cmd.Get_Command (Root_Cmd.Registry, Resolved_Cmd_Id);
                     Resolved_Name     : constant String := Cmd.Get_Name (Resolved_Cmd);
                     Context           : aliased Ctx.Execution_Context :=
                       Ctx.Create_Context (Resolved_Cmd_Id, Resolution.Path);
                     Exec_Result       : Exec.Execution_Result;
                     Help_Requested    : Boolean := False;
                     Handler_Arg_Index : Positive := 1;
                     --  Aggregate for collecting parse/validation errors
                     Validation_Errors : Val.Aggregate_Result := Val.Create_Aggregate;
                  begin
                     --  Set command name in context
                     Ctx.Set_Command_Name (Context, To_String_Type (Resolved_Name));

                     --  Copy conflict resolution strategy to context @relation(FUNC-PARSE-005)
                     Context.Conflict_Strategy := Root_Cmd.Conflict;

                     --  Step 7.3: Populate positional arguments from parse tree
                     --  Remaining_Args is the index of the first non-command arg
                     --  in the parse tree. We add these to the context for handlers.
                     if Resolution.Remaining_Args > 0
                       and then Resolution.Remaining_Args <= Parse_Result.Tree.Argument_Count
                     then
                        for I in Resolution.Remaining_Args .. Parse_Result.Tree.Argument_Count loop
                           Ctx.Add_Argument
                             (Ctx   => Context,
                              Name  => Empty_String,  --  Positional args have no name
                              Value => To_String_Type (AST.Get_Argument (Parse_Result.Tree, I)),
                              Index => Handler_Arg_Index);
                           Handler_Arg_Index := Handler_Arg_Index + 1;
                        end loop;
                     end if;

                     --  Step 7.4: Populate flags and options from parse tree
                     --  Iterate through AST nodes and add any flags/options to context
                     for I in AST.First_Index (Parse_Result.Tree.Nodes) .. AST.Last_Index (Parse_Result.Tree.Nodes) loop
                        declare
                           Node : constant AST.AST_Node := AST.Element (Parse_Result.Tree.Nodes, I);
                        begin
                           if Node.Kind = AST.Node_Flag and then Node.Flag_Data.Present then
                              declare
                                 AST_Flag_Name  : constant String := AST.Get_Name (Node.Flag_Data);
                                 Is_Long_Flag   : constant Boolean := Node.Flag_Data.Is_Long;
                                 Resolved_Long  : Unbounded_String := To_Unbounded_String (AST_Flag_Name);
                                 Resolved_Short : Character_Type := ASCII.NUL;
                                 Origin_Id      : Cmd.Command_Id_Extended := Cmd.No_Command;
                              begin
                                 --  For short flags, look up the registered
                                 --  custom flag to find the corresponding
                                 --  long name and origin command
                                 if not Is_Long_Flag and then AST_Flag_Name'Length = 1 then
                                    declare
                                       Short_Char : constant Character_Type := AST_Flag_Name (AST_Flag_Name'First);
                                    begin
                                       for J in 1 .. Root_Cmd.Custom_Args.Count loop
                                          declare
                                             Reg_Arg : constant Args.Argument_Access :=
                                               Root_Cmd.Custom_Args.Args (J).Arg;
                                          begin
                                             if Args.Is_Flag (Reg_Arg)
                                               and then Args.Get_Short_Name (Reg_Arg) = Short_Char
                                             then
                                                Resolved_Long :=
                                                  To_Unbounded_String (To_Latin_1 (Args.Get_Name (Reg_Arg)));
                                                Resolved_Short := Short_Char;
                                                Origin_Id := Root_Cmd.Custom_Args.Args (J).Command_Id;
                                                exit;
                                             end if;
                                          end;
                                       end loop;
                                    end;
                                 else
                                    --  For long flags, find short name and origin
                                    for J in 1 .. Root_Cmd.Custom_Args.Count loop
                                       declare
                                          Reg_Arg : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
                                       begin
                                          if Args.Is_Flag (Reg_Arg)
                                            and then To_Latin_1 (Args.Get_Name (Reg_Arg)) = AST_Flag_Name
                                          then
                                             Resolved_Short := Args.Get_Short_Name (Reg_Arg);
                                             Origin_Id := Root_Cmd.Custom_Args.Args (J).Command_Id;
                                             exit;
                                          end if;
                                       end;
                                    end loop;
                                 end if;

                                 --  Create Extended_Option with resolved names and origin
                                 declare
                                    Ext_Opt : Opt.Extended_Option :=
                                      Opt.Make_Flag
                                        (Short       => Resolved_Short,
                                         Long        => To_String_Type (To_String (Resolved_Long)),
                                         Description => Empty_String);
                                 begin
                                    Opt.Set_Present (Ext_Opt);
                                    Ext_Opt.Origin_Command_Id := Origin_Id;
                                    Ctx.Add_Option (Context, Ext_Opt);
                                 end;
                              end;
                           elsif Node.Kind = AST.Node_Option then
                              --  Handle options with values
                              declare
                                 Opt_Name       : constant String := AST.Get_Name (Node.Option_Data);
                                 Opt_Value      : constant String := AST.Get_Value (Node.Option_Data);
                                 Is_Long_Opt    : constant Boolean := Node.Option_Data.Is_Long;
                                 Resolved_Long  : Unbounded_String := To_Unbounded_String (Opt_Name);
                                 Resolved_Short : Character_Type := ASCII.NUL;
                                 Matched_Arg    : Args.Argument_Access := null;
                                 Origin_Id      : Cmd.Command_Id_Extended := Cmd.No_Command;
                              begin
                                 --  Resolve short option names to long names and origin
                                 if not Is_Long_Opt and then Opt_Name'Length = 1 then
                                    declare
                                       Short_Char : constant Character_Type := Opt_Name (Opt_Name'First);
                                    begin
                                       for J in 1 .. Root_Cmd.Custom_Args.Count loop
                                          declare
                                             Reg_Arg : constant Args.Argument_Access :=
                                               Root_Cmd.Custom_Args.Args (J).Arg;
                                          begin
                                             if not Args.Is_Flag (Reg_Arg)
                                               and then Args.Get_Short_Name (Reg_Arg) = Short_Char
                                             then
                                                Resolved_Long :=
                                                  To_Unbounded_String (To_Latin_1 (Args.Get_Name (Reg_Arg)));
                                                Resolved_Short := Short_Char;
                                                Matched_Arg := Reg_Arg;
                                                Origin_Id := Root_Cmd.Custom_Args.Args (J).Command_Id;
                                                exit;
                                             end if;
                                          end;
                                       end loop;
                                    end;
                                 else
                                    --  For long options, find short name and origin
                                    for J in 1 .. Root_Cmd.Custom_Args.Count loop
                                       declare
                                          Reg_Arg : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
                                       begin
                                          if not Args.Is_Flag (Reg_Arg)
                                            and then To_Latin_1 (Args.Get_Name (Reg_Arg)) = Opt_Name
                                          then
                                             Resolved_Short := Args.Get_Short_Name (Reg_Arg);
                                             Matched_Arg := Reg_Arg;
                                             Origin_Id := Root_Cmd.Custom_Args.Args (J).Command_Id;
                                             exit;
                                          end if;
                                       end;
                                    end loop;
                                 end if;

                                 --  Invoke type conversion on the registered
                                 --  typed argument (if found) and store reference
                                 if Matched_Arg /= null then
                                    begin
                                       Args.Add_Value_From_String (Matched_Arg.all, To_String_Type (Opt_Value));
                                       --  Store typed argument reference in context
                                       Ctx.Add_Typed_Arg_Ref
                                         (Context, To_String_Type (To_String (Resolved_Long)), Matched_Arg);
                                    exception
                                       when E : Constraint_Error =>
                                          --  Collect type conversion error
                                          Val.Add_Error
                                            (Validation_Errors,
                                             To_String_Type
                                               ("--"
                                                & To_String (Resolved_Long)
                                                & ": "
                                                & Ada.Exceptions.Exception_Message (E)));
                                    end;
                                 end if;

                                 declare
                                    Ext_Opt : Opt.Extended_Option :=
                                      Opt.Make_Option
                                        (Short       => Resolved_Short,
                                         Long        => To_String_Type (To_String (Resolved_Long)),
                                         Description => Empty_String);
                                 begin
                                    Opt.Set_Present (Ext_Opt);
                                    Opt.Add_Value (Ext_Opt, To_String_Type (Opt_Value));
                                    Ext_Opt.Origin_Command_Id := Origin_Id;
                                    Ctx.Add_Option (Context, Ext_Opt);
                                 end;
                              end;
                           end if;
                        end;
                     end loop;

                     --  Step 7.4.1: Ensure all registered typed args have references
                     --  in context (for default value access when option not provided)
                     for J in 1 .. Root_Cmd.Custom_Args.Count loop
                        declare
                           Reg_Arg  : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
                           Arg_Name : constant String_Type := Args.Get_Name (Reg_Arg);
                        begin
                           --  Only add if not already present (wasn't parsed)
                           if not Ctx.Has_Typed_Arg (Context, Arg_Name) then
                              Ctx.Add_Typed_Arg_Ref (Context, Arg_Name, Reg_Arg);
                           end if;
                        end;
                     end loop;

                     --  Step 7.4.2: Copy collected unknown parameters to context @relation(FUNC-PARSE-007)
                     if Par."=" (Root_Cmd.Unknown_Mode, Par.Mode_Collector) then
                        for I in 1 .. AST.Unknown_Count (Parse_Result.Tree) loop
                           Ctx.Add_Unknown_Parameter (Context, AST.Get_Unknown (Parse_Result.Tree, I));
                        end loop;
                     end if;

                     --  Step 7.5: Check if --help flag is set for this command
                     --  (Skip this check if we're at root - already handled above)
                     if Resolved_Cmd_Id /= Root_Cmd.Root_Id then
                        for I in 1 .. Arg_Count loop
                           declare
                              Arg : constant String := Ada.Command_Line.Argument (I);
                           begin
                              if Arg = "--help" or else Matches_Short (To_String_Type (Arg), Help_Short) then
                                 Help_Requested := True;
                                 exit;
                              end if;
                           end;
                        end loop;

                        if Help_Requested then
                           --  Print help for the resolved subcommand with full path
                           Ada.Text_IO.Put (Generate_Help (Root_Cmd, Resolved_Cmd_Id, Resolution.Path));
                           return Exit_Success;
                        end if;
                     end if;

                     --  Step 7.6: Validate all registered typed arguments
                     --  Also runs custom validators registered via Add_Validator
                     for J in 1 .. Root_Cmd.Custom_Args.Count loop
                        declare
                           Reg_Arg  : constant Args.Argument_Access := Root_Cmd.Custom_Args.Args (J).Arg;
                           Arg_Name : constant String_Type := Args.Get_Name (Reg_Arg);
                        begin
                           --  Call Validate and catch any validation errors
                           begin
                              Args.Validate (Reg_Arg);
                           exception
                              when E : Constraint_Error =>
                                 --  Collect validation error with argument name
                                 Val.Add_Error
                                   (Validation_Errors,
                                    To_String_Type
                                      ("--" & To_Latin_1 (Arg_Name) & ": " & Ada.Exceptions.Exception_Message (E)));
                           end;
                        end;
                     end loop;

                     --  Step 7.7: Validate option relationships (FUNC-VAL-003) @relation(FUNC-VAL-003)
                     --  Check mutually exclusive, requires, co-occurring, and conflicts constraints
                     --  Validate typed constraint rules
                     if not Typed_Rule_Vectors.Is_Empty (Root_Cmd.Typed_Rules) then
                        --  Set module-level context for callbacks
                        --  Note: Using Unchecked_Access because Context is local to this block
                        --  but Current_Validation_Context is module-level. This is safe because:
                        --  1. Context's lifetime covers all validation operations
                        --  2. We explicitly clear Current_Validation_Context before Context goes
                        --     out of scope (see line 2147)
                        --  3. The pointer is only used synchronously within this procedure
                        --  For full SPARK compatibility, this would need to be refactored to
                        --  pass Context as a parameter to validation functions.
                        Current_Validation_Context := Context'Unchecked_Access;

                        for TR of Root_Cmd.Typed_Rules loop
                           declare
                              Typed_Result : constant Val.Validation_Result :=
                                Aclida.CLI.Validation.Typed_Rules.Evaluate
                                  (TR, Rel_Is_Option_Present'Access, Rel_Get_Option_Value'Access);
                           begin
                              if Val.Single_Results.Is_Failure (Typed_Result) then
                                 Val.Add_Result (Validation_Errors, Typed_Result);
                              end if;
                           end;
                        end loop;

                        --  Clear context reference
                        Current_Validation_Context := null;
                     end if;

                     --  Block handler execution if validation failed
                     if Val.Has_Errors (Validation_Errors) then
                        Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "Validation failed:");
                        Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Val.Get_All_Errors (Validation_Errors));
                        return Exit_Usage_Error;
                     end if;

                     --  Step 8: Execute command (handler dispatch)
                     Exec.Execute_Command (Engine => Root_Cmd.Engine, Context => Context, Result => Exec_Result);

                     --  Return appropriate exit code
                     if Exec.Is_Success (Exec_Result) then
                        return Exit_Code (Ctx.Get_Exit_Code (Context));
                     else
                        --  Handle execution errors
                        case Exec_Result.Status is
                           when Exec.Exec_No_Handler =>
                              --  No handler means show help for this command
                              Ada.Text_IO.Put (Generate_Help (Root_Cmd, Resolved_Cmd_Id, Resolution.Path));
                              return Exit_Success;

                           when others =>
                              Ada.Text_IO.Put_Line
                                (Ada.Text_IO.Standard_Error, "Error: " & To_Latin_1 (Exec_Result.Error_Msg));
                              return Exit_Code (Exec_Result.Exit_Code);
                        end case;
                     end if;
                  end;
               end;
            end;
         end;
      end;

   exception
      when others =>
         Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "Internal error: An unexpected error occurred");
         return Exit_Internal;
   end Run;

   ---------------------------------------------------------------------------
   --  Unknown Parameter Mode (FUNC-PARSE-007) @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   procedure Set_Unknown_Parameter_Mode
     (Root : Root_Command_Access; Mode : Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode) is
   begin
      Root.Unknown_Mode := Mode;
   end Set_Unknown_Parameter_Mode;

   function Get_Unknown_Parameter_Mode
     (Root : Root_Command_Access) return Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode is
   begin
      return Root.Unknown_Mode;
   end Get_Unknown_Parameter_Mode;

   procedure Set_Unknown_Parameter_Mode
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Mode       : Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode)
   is
      Target_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry, Command_Id);
   begin
      Target_Cmd.Unknown_Mode := Mode;
      Target_Cmd.Unknown_Mode_Override := True;
      Cmd.Update_Command (Root.Registry, Command_Id, Target_Cmd);
   end Set_Unknown_Parameter_Mode;

   ---------------------------------------------------------------------------
   --  Completion Support
   ---------------------------------------------------------------------------

   procedure Disable_Completion (Root : Root_Command_Access) is
   begin
      Root.Completion_Enabled := False;
   end Disable_Completion;

   function Has_Completion (Root : Root_Command_Access) return Boolean is
   begin
      return Root.Completion_Enabled;
   end Has_Completion;

   procedure Add_Builtin_Completion_Subcommand (Root : Root_Command_Access) is
      Completion_Cmd : Cmd.Command :=
        Cmd.Make_Direct_Command
          (To_String_Type ("completion"),
           To_String_Type ("Generate shell completion scripts"));
      Complete_Cmd   : Cmd.Command :=
        Cmd.Make_Direct_Command
          (To_String_Type ("__complete"),
           To_String_Type ("Internal: handle TAB completion"));
      Child_Id : Cmd.Command_Id;
   begin
      --  Set long description for the completion command
      Cmd.Set_Long_Description
        (Completion_Cmd,
         To_String_Type
           ("Generate shell completion scripts for Bash, Zsh, Fish, or PowerShell."
            & ASCII.LF
            & "Usage: <app> completion [SHELL]"
            & ASCII.LF
            & ASCII.LF
            & "Examples:"
            & ASCII.LF
            & "  <app> completion              Show usage for all shells"
            & ASCII.LF
            & "  <app> completion bash          Output Bash completion script"
            & ASCII.LF
            & "  <app> completion zsh           Output Zsh completion script"
            & ASCII.LF
            & "  eval ""$(<app> completion bash)""  Enable completions"));

      --  Add the visible completion subcommand
      Cmd.Add_Subcommand
        (Registry  => Root.Registry,
         Parent_Id => Root.Root_Id,
         Cmd       => Completion_Cmd,
         Child_Id  => Child_Id);
      Exec.Attach_Handler (Root.Engine, Child_Id, Handle_Completion'Access);
      Completion_Subcommand_Id := Child_Id;

      --  Add the hidden __complete subcommand (called by shell scripts)
      Cmd.Set_Hidden (Complete_Cmd);
      Cmd.Add_Subcommand
        (Registry  => Root.Registry,
         Parent_Id => Root.Root_Id,
         Cmd       => Complete_Cmd,
         Child_Id  => Child_Id);
      Exec.Attach_Handler (Root.Engine, Child_Id, Handle_Complete'Access);
      Complete_Subcommand_Id := Child_Id;
   end Add_Builtin_Completion_Subcommand;

   procedure Handle_Completion (Context : in out Aclida.CLI.Context.Execution_Context) is
      use Aclida.CLI.Completion.Shells;

      Arg_Count : constant Natural := Ctx.Argument_Count (Context);
      App_Name  : constant String_Type :=
        (if Current_Root /= null then Get_Name (Current_Root) else To_String_Type ("app"));
   begin
      if Current_Root = null then
         Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "Error: No root command set");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      if Arg_Count = 0 then
         --  No shell argument: show usage for all shells
         Ada.Text_IO.Put_Line (To_Latin_1 (Generate_Usage (App_Name)));
      else
         --  Parse the shell name from the first positional argument
         declare
            Arg_Result : constant Ctx.Argument_Result := Ctx.Get_Argument (Context, 1);
            Arg_Value  : constant String :=
              (if Ctx.Has_Value (Arg_Result) then Ctx.Get_Value (Arg_Result) else "");
            Shell      : Shell_Kind;
         begin
            if Arg_Value'Length = 0 then
               Ada.Text_IO.Put_Line (To_Latin_1 (Generate_Usage (App_Name)));
            elsif Parse_Shell_Name (To_String_Type (Arg_Value), Shell) then
               Ada.Text_IO.Put (To_Latin_1 (Generate_Script (Shell, App_Name)));
            else
               Ada.Text_IO.Put_Line
                 (Ada.Text_IO.Standard_Error,
                  "Error: Unknown shell '" & Arg_Value & "'. Supported: bash, zsh, fish, powershell");
               Ctx.Set_Exit_Code (Context, 1);
            end if;
         end;
      end if;
   end Handle_Completion;

   procedure Handle_Complete (Context : in out Aclida.CLI.Context.Execution_Context) is
      use Aclida.CLI.Completion.Engine;
      use Aclida.CLI.Completion.Shells;

      Arg_Count : constant Natural := Ctx.Argument_Count (Context);
   begin
      if Current_Root = null then
         Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "Error: No root command set");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      if Arg_Count = 0 then
         --  No words to complete — nothing to do
         return;
      end if;

      --  Collect positional arguments into a word array
      declare
         Words  : Args.String_Type_Array (1 .. Arg_Count);
         Cursor : Positive;
         Result : Aclida.CLI.Completion.Completion_Result;
         Shell  : Shell_Kind := Bash;
      begin
         for I in 1 .. Arg_Count loop
            declare
               Arg_Result : constant Ctx.Argument_Result := Ctx.Get_Argument (Context, I);
            begin
               Words (I) :=
                 (if Ctx.Has_Value (Arg_Result)
                  then To_String_Type (Ctx.Get_Value (Arg_Result))
                  else To_String_Type (""));
            end;
         end loop;

         --  Read cursor position from environment, default to last word
         Cursor := Arg_Count;
         if Ada.Environment_Variables.Exists ("ACLIDA_COMP_CWORD") then
            declare
               Cword_Str : constant String :=
                 Ada.Environment_Variables.Value ("ACLIDA_COMP_CWORD");
            begin
               declare
                  Cword_Val : constant Natural := Natural'Value (Cword_Str);
               begin
                  --  COMP_CWORD is 0-based (shell convention), convert to
                  --  1-based Ada index.
                  if Cword_Val + 1 in 1 .. Arg_Count then
                     Cursor := Cword_Val + 1;
                  end if;
               end;
            exception
               when Constraint_Error =>
                  null;  --  Invalid value, keep default
            end;
         end if;

         --  Generate completions
         Result := Generate_Completions
           (Registry        => Current_Root.Registry,
            Root_Id         => Current_Root.Root_Id,
            Words           => Words,
            Cursor          => Cursor,
            Argument_Lookup => Lookup_Argument_By_Long_Name'Access);

         --  Detect shell from environment variable, default to Bash
         if Ada.Environment_Variables.Exists ("ACLIDA_COMPLETE_SHELL") then
            declare
               Shell_Env : constant String := Ada.Environment_Variables.Value ("ACLIDA_COMPLETE_SHELL");
               Parsed    : Shell_Kind;
            begin
               if Parse_Shell_Name (To_String_Type (Shell_Env), Parsed) then
                  Shell := Parsed;
               end if;
            end;
         end if;

         --  Output formatted result for the shell to parse
         Ada.Text_IO.Put (To_Latin_1 (Format_Output (Shell, Result)));
      end;
   exception
      when others =>
         --  Never crash during TAB completion — output nothing on failure
         null;
   end Handle_Complete;

   ---------------------------------------------------------------------------
   --  Environment Variable Prefix — Stub bodies (FUNC-SHELL-002-B)
   ---------------------------------------------------------------------------

   procedure Set_Env_Prefix (Root : Root_Command_Access; Prefix : String_Type) is
   begin
      Root.Env_Prefix := Prefix;
   end Set_Env_Prefix;

   function Get_Env_Prefix (Root : Root_Command_Access) return String_Type is
   begin
      return Root.Env_Prefix;
   end Get_Env_Prefix;

   procedure Set_Env_Section_In_Help
     (Root    : Root_Command_Access;
      Enabled : Boolean := True)
   is
   begin
      Root.Env_Section_In_Help := Enabled;
   end Set_Env_Section_In_Help;

   function Get_Env_Section_In_Help (Root : Root_Command_Access) return Boolean is
   begin
      return Root.Env_Section_In_Help;
   end Get_Env_Section_In_Help;

end Aclida.CLI.Commands.Root_Command;
