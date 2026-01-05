-------------------------------------------------------------------------------
--  Aclida.CLI.Commands.Root_Command - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Exceptions;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Aclida.Containers.String_Vectors;
with Aclida.Standard_String_Operations;
with Aclida.CLI.Parsing.Lexer;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Context;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Validation;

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
   package Opt renames Aclida.CLI.Command.Options;

   use type AST.AST_Node_Kind;
   package Str_Vec renames Aclida.Containers.String_Vectors;
   package Val renames Aclida.CLI.Validation;

   ---------------------------------------------------------------------------
   --  Internal Helper Functions
   ---------------------------------------------------------------------------

   function Create_Help_Flag return Args.Flag_Access is
   begin
      return Args.New_Flag
        (Long_Name          => To_String_Type ("help"),
         Short_Name         => 'h',
         Description        => To_String_Type ("Display this help message and exit"),
         Default_Value      => False,
         No_Negation        => True,
         Hide_Default_Value => True);
   end Create_Help_Flag;

   function Create_Version_Flag return Args.Flag_Access is
   begin
      return Args.New_Flag
        (Long_Name          => To_String_Type ("version"),
         Short_Name         => 'V',
         Description        => To_String_Type ("Display version information and exit"),
         Default_Value      => False,
         No_Negation        => True,
         Hide_Default_Value => True);
   end Create_Version_Flag;

   ---------------------------------------------------------------------------
   --  Root Command Creation
   ---------------------------------------------------------------------------

   function New_Root_Command
     (Name        : String_Type;
      Description : String_Type := Empty_String;
      Handler     : Exec.Command_Handler := null) return Root_Command_Access
   is
      Result : constant Root_Command_Access := new Root_Command;
      Root_Cmd : Cmd.Command;
      Root_Id : Cmd.Command_Id;
   begin
      --  Create the command registry
      Result.Registry := Cmd.Create_Registry;

      --  Create the root command entry
      Root_Cmd := Cmd.Make_Root_Command
        (Name        => To_Latin_1 (Name),
         Description => To_Latin_1 (Description));

      --  Add root command to registry
      Cmd.Add_Command (Result.Registry, Root_Cmd, Root_Id);
      Result.Root_Id := Root_Id;

      --  Create execution engine
      Result.Engine := Exec.Create_Engine;

      --  Register handler if provided
      if Handler /= null then
         Exec.Attach_Handler (Result.Engine, Root_Id, Handler);
      end if;

      --  Create and store built-in flags
      Result.Help_Flag := Create_Help_Flag;
      Result.Version_Flag := Create_Version_Flag;

      --  Initialize metadata containers
      Result.Version := Empty_String;
      --  Authors vector is already initialized empty
      --  Metadata_Map is already initialized empty

      return Result;
   end New_Root_Command;

   ---------------------------------------------------------------------------
   --  Command Property Accessors
   ---------------------------------------------------------------------------

   function Get_Name (Root : Root_Command_Access) return String_Type is
      Root_Cmd : constant Cmd.Command :=
        Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return To_String_Type (Cmd.Get_Name (Root_Cmd));
   end Get_Name;

   function Get_Description (Root : Root_Command_Access) return String_Type is
      Root_Cmd : constant Cmd.Command :=
        Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return To_String_Type (Cmd.Get_Description (Root_Cmd));
   end Get_Description;

   function Get_Long_Description
     (Root : Root_Command_Access) return String_Type
   is
      Root_Cmd : constant Cmd.Command :=
        Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return To_String_Type (Cmd.Get_Long_Description (Root_Cmd));
   end Get_Long_Description;

   procedure Set_Long_Description
     (Root             : Root_Command_Access;
      Long_Description : String_Type)
   is
      Root_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      Cmd.Set_Long_Description (Root_Cmd, To_Latin_1 (Long_Description));
      Cmd.Update_Command (Root.Registry, Root.Root_Id, Root_Cmd);
   end Set_Long_Description;

   function Get_Command_Id
     (Root : Root_Command_Access) return Cmd.Command_Id is
   begin
      return Root.Root_Id;
   end Get_Command_Id;

   function Get_Registry
     (Root : Root_Command_Access) return Cmd.Command_Registry is
   begin
      return Root.Registry;
   end Get_Registry;

   function Get_Engine
     (Root : Root_Command_Access) return Exec.Execution_Engine is
   begin
      return Root.Engine;
   end Get_Engine;

   ---------------------------------------------------------------------------
   --  Built-in Flag Accessors
   ---------------------------------------------------------------------------

   function Get_Help_Flag
     (Root : Root_Command_Access) return Args.Flag_Access is
   begin
      return Root.Help_Flag;
   end Get_Help_Flag;

   function Get_Version_Flag
     (Root : Root_Command_Access) return Args.Flag_Access is
   begin
      return Root.Version_Flag;
   end Get_Version_Flag;

   ---------------------------------------------------------------------------
   --  Flag and Option Management
   ---------------------------------------------------------------------------

   procedure Add_Flag
     (Root : Root_Command_Access;
      Flag : Args.Flag_Access) is
   begin
      if Root.Custom_Args.Count < Max_Custom_Args then
         Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
         Root.Custom_Args.Args (Root.Custom_Args.Count) :=
           Args.Argument_Access (Flag);
      end if;
   end Add_Flag;

   procedure Add_Option
     (Root : Root_Command_Access;
      Opt  : Args.Argument_Access) is
   begin
      if Root.Custom_Args.Count < Max_Custom_Args then
         Root.Custom_Args.Count := Root.Custom_Args.Count + 1;
         Root.Custom_Args.Args (Root.Custom_Args.Count) := Opt;
      end if;
   end Add_Option;

   ---------------------------------------------------------------------------
   --  Subcommand Management
   ---------------------------------------------------------------------------

   procedure Add_Subcommand
     (Root : Root_Command_Access;
      Cmd  : in out Aclida.CLI.Command.Command)
   is
      Child_Id : Aclida.CLI.Command.Command_Id;
   begin
      Aclida.CLI.Command.Add_Subcommand
        (Registry  => Root.Registry,
         Parent_Id => Root.Root_Id,
         Cmd       => Cmd,
         Child_Id  => Child_Id);
   end Add_Subcommand;

   procedure Add_Subcommand
     (Root    : Root_Command_Access;
      Cmd     : in out Aclida.CLI.Command.Command;
      Handler : Exec.Command_Handler)
   is
      Child_Id : Aclida.CLI.Command.Command_Id;
   begin
      Aclida.CLI.Command.Add_Subcommand
        (Registry  => Root.Registry,
         Parent_Id => Root.Root_Id,
         Cmd       => Cmd,
         Child_Id  => Child_Id);

      --  Register handler for this subcommand
      if Handler /= null then
         Exec.Attach_Handler (Root.Engine, Child_Id, Handler);
      end if;
   end Add_Subcommand;

   procedure Add_Subcommand
     (Root     : Root_Command_Access;
      Cmd      : in out Aclida.CLI.Command.Command;
      Child_Id : out Aclida.CLI.Command.Command_Id;
      Handler  : Exec.Command_Handler := null)
   is
   begin
      Aclida.CLI.Command.Add_Subcommand
        (Registry  => Root.Registry,
         Parent_Id => Root.Root_Id,
         Cmd       => Cmd,
         Child_Id  => Child_Id);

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
        (Registry  => Root.Registry,
         Parent_Id => Parent_Id,
         Cmd       => Cmd,
         Child_Id  => Child_Id);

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
      Handler   : Exec.Command_Handler := null)
   is
   begin
      Aclida.CLI.Command.Add_Subcommand
        (Registry  => Root.Registry,
         Parent_Id => Parent_Id,
         Cmd       => Cmd,
         Child_Id  => Child_Id);

      --  Register handler if provided
      if Handler /= null then
         Exec.Attach_Handler (Root.Engine, Child_Id, Handler);
      end if;
   end Add_Subcommand;

   function Find_Subcommand
     (Root : Root_Command_Access;
      Name : String_Type) return Cmd.Command_Id_Extended is
   begin
      return Cmd.Find_Subcommand
        (Registry  => Root.Registry,
         Parent_Id => Root.Root_Id,
         Name      => To_Latin_1 (Name));
   end Find_Subcommand;

   function Find_Subcommand
     (Root      : Root_Command_Access;
      Parent_Id : Cmd.Command_Id;
      Name      : String_Type) return Cmd.Command_Id_Extended is
   begin
      return Cmd.Find_Subcommand
        (Registry  => Root.Registry,
         Parent_Id => Parent_Id,
         Name      => To_Latin_1 (Name));
   end Find_Subcommand;

   function Subcommand_Count (Root : Root_Command_Access) return Natural is
      Root_Cmd : constant Cmd.Command :=
        Cmd.Get_Command (Root.Registry, Root.Root_Id);
   begin
      return Cmd.Subcommand_Count (Root_Cmd);
   end Subcommand_Count;

   function Subcommand_Count
     (Root       : Root_Command_Access;
      Command_Id : Cmd.Command_Id) return Natural
   is
      The_Cmd : constant Cmd.Command :=
        Cmd.Get_Command (Root.Registry, Command_Id);
   begin
      return Cmd.Subcommand_Count (The_Cmd);
   end Subcommand_Count;

   ---------------------------------------------------------------------------
   --  Handler Registration
   ---------------------------------------------------------------------------

   procedure Set_Handler
     (Root    : Root_Command_Access;
      Handler : Exec.Handler_Procedure) is
   begin
      Exec.Attach_Handler
        (Engine     => Root.Engine,
         Command_Id => Root.Root_Id,
         Handler    => Handler);
   end Set_Handler;

   procedure Set_Handler
     (Root       : Root_Command_Access;
      Command_Id : Cmd.Command_Id;
      Handler    : Exec.Handler_Procedure) is
   begin
      Exec.Attach_Handler
        (Engine     => Root.Engine,
         Command_Id => Command_Id,
         Handler    => Handler);
   end Set_Handler;

   ---------------------------------------------------------------------------
   --  Version Metadata
   ---------------------------------------------------------------------------

   procedure Set_Version
     (Root    : Root_Command_Access;
      Version : String_Type) is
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

   procedure Set_Authors
     (Root    : Root_Command_Access;
      Authors : Args.String_Type_Array) is
   begin
      --  Clear existing authors and add new ones
      String_Type_Vectors.Clear (Root.Authors);
      for I in Authors'Range loop
         String_Type_Vectors.Append (Root.Authors, Authors (I));
      end loop;
   end Set_Authors;

   procedure Add_Author
     (Root   : Root_Command_Access;
      Author : String_Type) is
   begin
      String_Type_Vectors.Append (Root.Authors, Author);
   end Add_Author;

   function Get_Authors
     (Root : Root_Command_Access) return Args.String_Type_Array
   is
      Count : constant Natural :=
        Natural (String_Type_Vectors.Length (Root.Authors));
   begin
      if Count = 0 then
         return Args.String_Type_Array'(1 .. 0 => Empty_String);
      end if;

      declare
         Result : Args.String_Type_Array (1 .. Count);
      begin
         for I in 1 .. Count loop
            Result (I) := String_Type_Vectors.Element
              (Root.Authors, String_Type_Vectors.Extended_Index (I));
         end loop;
         return Result;
      end;
   end Get_Authors;

   ---------------------------------------------------------------------------
   --  Extensible Metadata (Key-Value Store)
   ---------------------------------------------------------------------------

   procedure Set_Metadata
     (Root  : Root_Command_Access;
      Key   : String_Type;
      Value : String_Type) is
   begin
      if Metadata_Maps.Contains (Root.Metadata_Map, Key) then
         Metadata_Maps.Replace (Root.Metadata_Map, Key, Value);
      else
         Metadata_Maps.Insert (Root.Metadata_Map, Key, Value);
      end if;
   end Set_Metadata;

   function Get_Metadata
     (Root : Root_Command_Access;
      Key  : String_Type) return String_Type is
   begin
      if Metadata_Maps.Contains (Root.Metadata_Map, Key) then
         return Metadata_Maps.Element (Root.Metadata_Map, Key);
      else
         return Empty_String;
      end if;
   end Get_Metadata;

   function Has_Metadata
     (Root : Root_Command_Access;
      Key  : String_Type) return Boolean is
   begin
      return Metadata_Maps.Contains (Root.Metadata_Map, Key);
   end Has_Metadata;

   ---------------------------------------------------------------------------
   --  Recursive Help Flag Addition
   ---------------------------------------------------------------------------

   procedure Add_Builtin_Help_Arg_Recursive
     (Root       : Root_Command_Access;
      Command_Id : Cmd.Command_Id)
   is
      The_Command : constant Cmd.Command :=
        Cmd.Get_Command (Root.Registry, Command_Id);
   begin
      --  Traverse all subcommands recursively
      --  Note: The actual help flag is handled at parse time via the stored
      --  Help_Flag in Root_Command. This traversal ensures the command tree
      --  is ready for help flag processing at any level.
      for I in 1 .. Cmd.Subcommand_Count (The_Command) loop
         declare
            Sub_Id : constant Cmd.Command_Id :=
              Cmd.Get_Subcommand_Id (The_Command, I);
         begin
            --  Recursively process subcommand tree
            Add_Builtin_Help_Arg_Recursive (Root, Sub_Id);
         end;
      end loop;
   end Add_Builtin_Help_Arg_Recursive;

   ---------------------------------------------------------------------------
   --  Command Path Utilities
   ---------------------------------------------------------------------------

   function Get_Path_String
     (Root_Cmd : Root_Command_Access;
      Path     : Cmd.Command_Path) return String
   is
      Result : Unbounded_String := Null_Unbounded_String;
      Path_Len : constant Natural := Cmd.Path_Length (Path);
   begin
      for I in 1 .. Path_Len loop
         declare
            Cmd_Id : constant Cmd.Command_Id := Cmd.Path_Element (Path, I);
            The_Cmd : constant Cmd.Command :=
              Cmd.Get_Command (Root_Cmd.Registry, Cmd_Id);
         begin
            if I > 1 then
               Append (Result, " ");
            end if;
            Append (Result, Cmd.Get_Name (The_Cmd));
         end;
      end loop;

      return To_String (Result);
   end Get_Path_String;

   function Get_Path_String
     (Root_Cmd : Root_Command_Access;
      Context  : Ctx.Execution_Context) return String
   is
   begin
      return Get_Path_String (Root_Cmd, Ctx.Get_Command_Path (Context));
   end Get_Path_String;

   ---------------------------------------------------------------------------
   --  Help Generation
   ---------------------------------------------------------------------------

   LF : constant Character := ASCII.LF;

   --  Internal implementation with optional path
   function Generate_Help_Internal
     (Root_Cmd   : Root_Command_Access;
      Command_Id : Cmd.Command_Id;
      Path       : Cmd.Command_Path;
      Use_Path   : Boolean) return String
   is
      Result : Unbounded_String := Null_Unbounded_String;
      The_Command : constant Cmd.Command :=
        Cmd.Get_Command (Root_Cmd.Registry, Command_Id);
      Name : constant String := Cmd.Get_Name (The_Command);
      Desc : constant String := Cmd.Get_Description (The_Command);
      Long_Desc : constant String := Cmd.Get_Long_Description (The_Command);
      Is_Root : constant Boolean := (Command_Id = Root_Cmd.Root_Id);
   begin
      --  Include version and authors at top for root command
      if Is_Root then
         declare
            Ver : constant String_Type := Get_Version (Root_Cmd);
            Authors : constant Args.String_Type_Array := Get_Authors (Root_Cmd);
         begin
            --  Version header
            if Aclida.String_Types.Length (Ver) > 0 then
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
            if Aclida.String_Types.Length (Ver) > 0 or else Authors'Length > 0 then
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

      --  Options section
      Append (Result, "Options:");
      Append (Result, LF);
      Append (Result, "  -h, --help              Display this help message and exit");
      Append (Result, LF);
      if Is_Root then
         Append (Result, "  -V, --version           Display version information and exit");
         Append (Result, LF);

         --  Custom flags and options
         for I in 1 .. Root_Cmd.Custom_Args.Count loop
            declare
               Arg : constant Args.Argument_Access :=
                 Root_Cmd.Custom_Args.Args (I);
               Long_Name : constant String :=
                 To_Latin_1 (Args.Get_Name (Arg));
               Short_Name : constant Character :=
                 Args.Get_Short_Name (Arg);
               Desc_Text : constant String :=
                 To_Latin_1 (Args.Get_Description (Arg));
               Name_Part : Unbounded_String := Null_Unbounded_String;
            begin
               --  Build the name display (e.g., "-v, --verbose" or "--verbose")
               if Short_Name /= Character'Val (0) then
                  Append (Name_Part, "-");
                  Append (Name_Part, Short_Name);
                  Append (Name_Part, ", ");
               else
                  Append (Name_Part, "    ");
               end if;

               --  Check for negatable flag
               if Args.Is_Flag (Arg) and then
                  not Args.Has_Negation_Suppressed (Arg)
               then
                  Append (Name_Part, "--[no-]");
                  Append (Name_Part, Long_Name);
               else
                  Append (Name_Part, "--");
                  Append (Name_Part, Long_Name);
               end if;

               --  Add value placeholder for options (non-flags)
               if not Args.Is_Flag (Arg) then
                  Append (Name_Part, " <VALUE>");
               end if;

               --  Format output with padding (24 chars to match Help system)
               declare
                  Name_Str : constant String := To_String (Name_Part);
                  Padding : constant Natural :=
                    (if Name_Str'Length < 24 then 24 - Name_Str'Length else 2);
               begin
                  Append (Result, "  ");
                  Append (Result, Name_Str);
                  Append (Result, String'(1 .. Padding => ' '));
                  Append (Result, Desc_Text);
                  Append (Result, LF);
               end;
            end;
         end loop;
      end if;

      --  Subcommands section
      if Cmd.Subcommand_Count (The_Command) > 0 then
         Append (Result, LF);
         Append (Result, "Commands:");
         Append (Result, LF);
         for I in 1 .. Cmd.Subcommand_Count (The_Command) loop
            declare
               Sub_Id : constant Cmd.Command_Id :=
                 Cmd.Get_Subcommand_Id (The_Command, I);
               Sub_Cmd : constant Cmd.Command :=
                 Cmd.Get_Command (Root_Cmd.Registry, Sub_Id);
               Sub_Name : constant String := Cmd.Get_Name (Sub_Cmd);
               Sub_Desc : constant String := Cmd.Get_Description (Sub_Cmd);
               Padding : constant Natural :=
                 (if Sub_Name'Length < 18 then 18 - Sub_Name'Length else 2);
            begin
               Append (Result, "  ");
               Append (Result, Sub_Name);
               Append (Result, String'(1 .. Padding => ' '));
               Append (Result, Sub_Desc);
               Append (Result, LF);
            end;
         end loop;
      end if;

      return To_String (Result);
   end Generate_Help_Internal;

   --  Public wrappers

   function Generate_Help (Root_Cmd : Root_Command_Access) return String is
   begin
      return Generate_Help_Internal
        (Root_Cmd, Root_Cmd.Root_Id,
         Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth), False);
   end Generate_Help;

   function Generate_Help
     (Root_Cmd   : Root_Command_Access;
      Command_Id : Cmd.Command_Id) return String
   is
   begin
      return Generate_Help_Internal
        (Root_Cmd, Command_Id,
         Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth), False);
   end Generate_Help;

   function Generate_Help
     (Root_Cmd   : Root_Command_Access;
      Command_Id : Cmd.Command_Id;
      Path       : Cmd.Command_Path) return String
   is
   begin
      return Generate_Help_Internal (Root_Cmd, Command_Id, Path, True);
   end Generate_Help;

   ---------------------------------------------------------------------------
   --  Main Entry Point
   ---------------------------------------------------------------------------

   function Run (Root_Cmd : Root_Command_Access) return Exit_Code is
      use type Cmd.Command_Id_Extended;

      --  Build argument vector from command line
      Arg_Count : constant Natural := Ada.Command_Line.Argument_Count;
      Args_Vector : Str_Vec.Vector (Str_Vec.Capacity_Range (Arg_Count + 1));
   begin
      --  Step 1: Check for --version early exit before full parsing
      for I in 1 .. Arg_Count loop
         declare
            Arg : constant String := Ada.Command_Line.Argument (I);
         begin
            if Arg = "--version" or else Arg = "-V" then
               --  Output version and exit
               declare
                  Ver : constant String_Type := Get_Version (Root_Cmd);
                  App_Name : constant String_Type := Get_Name (Root_Cmd);
               begin
                  if Aclida.String_Types.Length (Ver) > 0 then
                     Ada.Text_IO.Put_Line
                       (To_Latin_1 (App_Name) & " " & To_Latin_1 (Ver));
                  else
                     Ada.Text_IO.Put_Line (To_Latin_1 (App_Name) & " (no version set)");
                  end if;
               end;
               return Exit_Success;
            end if;
         end;
      end loop;

      --  Step 2: Check for --help at root level (before subcommand)
      for I in 1 .. Arg_Count loop
         declare
            Arg : constant String := Ada.Command_Line.Argument (I);
         begin
            if Arg = "--help" or else Arg = "-h" then
               --  Output help and exit
               Ada.Text_IO.Put (Generate_Help (Root_Cmd));
               return Exit_Success;
            end if;

            --  If we hit a non-option argument, stop checking for root help
            --  (it might be a subcommand)
            if Arg'Length > 0 and then Arg (Arg'First) /= '-' then
               exit;
            end if;
         end;
      end loop;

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
         Lexer_Defs : Lex.Lexer_Option_Def_Array (1 .. Root_Cmd.Custom_Args.Count);
         Lexer_Def_Count : Natural := 0;

         --  Parser option definitions for semantic analysis
         Parser_Defs : Par.Option_Vector (Par.Max_Options);
      begin
         --  Build both lexer and parser option definitions
         for I in 1 .. Root_Cmd.Custom_Args.Count loop
            declare
               Reg_Arg : constant Args.Argument_Access :=
                 Root_Cmd.Custom_Args.Args (I);
               Long_Name : constant String :=
                 To_Latin_1 (Args.Get_Name (Reg_Arg));
               Short_Name : constant Character :=
                 Args.Get_Short_Name (Reg_Arg);
               Requires_Val : constant Boolean := not Args.Is_Flag (Reg_Arg);
            begin
               --  Add lexer definition (only for options with short names)
               if Short_Name /= ASCII.NUL then
                  Lexer_Def_Count := Lexer_Def_Count + 1;
                  Lexer_Defs (Lexer_Def_Count) :=
                    (Short_Name     => Short_Name,
                     Requires_Value => Requires_Val);
               end if;

               --  Add parser definition
               if Args.Is_Flag (Reg_Arg) then
                  Par.Option_Vectors.Append
                    (Parser_Defs,
                     Par.Def_Flag (Short_Name, Long_Name, ""));
               else
                  Par.Option_Vectors.Append
                    (Parser_Defs,
                     Par.Def_Option (Short_Name, Long_Name, True, ""));
               end if;
            end;
         end loop;

         --  Step 5: Tokenize with option-aware lexer (POSIX Guideline 5)
         declare
            Lex_Result : constant Lex.Tokenize_Result :=
              Lex.Tokenize_Args_With_Options
                (Args_Vector, Lexer_Defs (1 .. Lexer_Def_Count));
         begin
            if not Lex.Is_Success (Lex_Result) then
               Ada.Text_IO.Put_Line
                 (Ada.Text_IO.Standard_Error,
                  "Error: " & Aclida.Standard_String_Operations.To_String
                    (Lex_Result.Error_Message));
               return Exit_Usage_Error;
            end if;

            --  Step 6: Parse tokens with option definitions
            declare
               Parse_Result : constant Par.Parse_Result :=
                 Par.Parse_With_Options (Lex_Result.Tokens, Parser_Defs);
            begin
               if not Par.Is_Success (Parse_Result) then
                  Ada.Text_IO.Put_Line
                    (Ada.Text_IO.Standard_Error,
                     "Error: " & Aclida.Standard_String_Operations.To_String
                       (Parse_Result.Error_Message));
                  return Exit_Usage_Error;
               end if;

               --  Step 6: Resolve command path
               declare
               Resolution : constant Cmd.Resolution_Result :=
                 Cmd.Resolve_Command
                   (Registry      => Root_Cmd.Registry,
                    Tree          => Parse_Result.Tree,
                    Implicit_Root => True);
            begin
               if not Cmd.Is_Resolved (Resolution) then
                  --  Handle resolution errors
                  case Resolution.Status is
                     when Cmd.Resolution_Unknown_Cmd =>
                        Ada.Text_IO.Put_Line
                          (Ada.Text_IO.Standard_Error,
                           "Error: Unknown command '" &
                           Aclida.Standard_String_Operations.To_String
                             (Resolution.Error_Name) & "'");
                     when Cmd.Resolution_No_Root =>
                        Ada.Text_IO.Put_Line
                          (Ada.Text_IO.Standard_Error,
                           "Error: No root command configured");
                     when Cmd.Resolution_Empty_Input =>
                        --  No subcommand specified, show help
                        Ada.Text_IO.Put (Generate_Help (Root_Cmd));
                        return Exit_Success;
                     when Cmd.Resolution_Success =>
                        null;  --  Won't reach here
                  end case;
                  return Exit_Usage_Error;
               end if;

               --  Step 7: Create execution context
               declare
                  Resolved_Cmd_Id : constant Cmd.Command_Id :=
                    Cmd.Path_Leaf (Resolution.Path);
                  Resolved_Cmd : constant Cmd.Command :=
                    Cmd.Get_Command (Root_Cmd.Registry, Resolved_Cmd_Id);
                  Resolved_Name : constant String := Cmd.Get_Name (Resolved_Cmd);
                  Context : Ctx.Execution_Context :=
                    Ctx.Create_Context (Resolved_Cmd_Id, Resolution.Path);
                  Exec_Result : Exec.Execution_Result;
                  Help_Requested : Boolean := False;
                  Handler_Arg_Index : Positive := 1;
                  --  Aggregate for collecting parse/validation errors
                  Validation_Errors : Val.Aggregate_Result :=
                    Val.Create_Aggregate;
               begin
                  --  Set command name in context
                  Ctx.Set_Command_Name (Context, Resolved_Name);

                  --  Step 7.3: Populate positional arguments from parse tree
                  --  Remaining_Args is the index of the first non-command arg
                  --  in the parse tree. We add these to the context for handlers.
                  if Resolution.Remaining_Args > 0 and then
                     Resolution.Remaining_Args <= Parse_Result.Tree.Argument_Count
                  then
                     for I in Resolution.Remaining_Args ..
                              Parse_Result.Tree.Argument_Count
                     loop
                        Ctx.Add_Argument
                          (Ctx   => Context,
                           Name  => "",  --  Positional args have no name
                           Value => AST.Get_Argument (Parse_Result.Tree, I),
                           Index => Handler_Arg_Index);
                        Handler_Arg_Index := Handler_Arg_Index + 1;
                     end loop;
                  end if;

                  --  Step 7.4: Populate flags and options from parse tree
                  --  Iterate through AST nodes and add any flags/options to context
                  for I in AST.First_Index (Parse_Result.Tree.Nodes) ..
                           AST.Last_Index (Parse_Result.Tree.Nodes)
                  loop
                     declare
                        Node : constant AST.AST_Node :=
                          AST.Element (Parse_Result.Tree.Nodes, I);
                     begin
                        if Node.Kind = AST.Node_Flag and then
                           Node.Flag_Data.Present
                        then
                           declare
                              AST_Flag_Name : constant String :=
                                AST.Get_Name (Node.Flag_Data);
                              Is_Long_Flag : constant Boolean :=
                                Node.Flag_Data.Is_Long;
                              Resolved_Long  : Unbounded_String :=
                                To_Unbounded_String (AST_Flag_Name);
                              Resolved_Short : Character := ASCII.NUL;
                           begin
                              --  For short flags, look up the registered
                              --  custom flag to find the corresponding
                              --  long name
                              if not Is_Long_Flag and then
                                 AST_Flag_Name'Length = 1
                              then
                                 declare
                                    Short_Char : constant Character :=
                                      AST_Flag_Name (AST_Flag_Name'First);
                                 begin
                                    --  Search custom flags for matching
                                    --  short name
                                    for J in 1 .. Root_Cmd.Custom_Args.Count
                                    loop
                                       declare
                                          Reg_Arg : constant
                                            Args.Argument_Access :=
                                              Root_Cmd.Custom_Args.Args (J);
                                       begin
                                          if Args.Is_Flag (Reg_Arg) and then
                                             Args.Get_Short_Name (Reg_Arg) =
                                               Short_Char
                                          then
                                             --  Found matching registered flag
                                             Resolved_Long :=
                                               To_Unbounded_String
                                                 (To_Latin_1
                                                    (Args.Get_Name (Reg_Arg)));
                                             Resolved_Short := Short_Char;
                                             exit;
                                          end if;
                                       end;
                                    end loop;
                                 end;
                              else
                                 --  For long flags, try to find short name
                                 --  from registration
                                 for J in 1 .. Root_Cmd.Custom_Args.Count loop
                                    declare
                                       Reg_Arg : constant Args.Argument_Access
                                         := Root_Cmd.Custom_Args.Args (J);
                                    begin
                                       if Args.Is_Flag (Reg_Arg) and then
                                          To_Latin_1 (Args.Get_Name (Reg_Arg))
                                            = AST_Flag_Name
                                       then
                                          Resolved_Short :=
                                            Args.Get_Short_Name (Reg_Arg);
                                          exit;
                                       end if;
                                    end;
                                 end loop;
                              end if;

                              --  Create Extended_Option with resolved names
                              declare
                                 Ext_Opt : Opt.Extended_Option :=
                                   Opt.Make_Flag
                                     (Short       => Resolved_Short,
                                      Long        => To_String (Resolved_Long),
                                      Description => "");
                              begin
                                 Opt.Set_Present (Ext_Opt);
                                 Ctx.Add_Option (Context, Ext_Opt);
                              end;
                           end;
                        elsif Node.Kind = AST.Node_Option then
                           --  Handle options with values
                           declare
                              Opt_Name : constant String :=
                                AST.Get_Name (Node.Option_Data);
                              Opt_Value : constant String :=
                                AST.Get_Value (Node.Option_Data);
                              Is_Long_Opt : constant Boolean :=
                                Node.Option_Data.Is_Long;
                              Resolved_Long  : Unbounded_String :=
                                To_Unbounded_String (Opt_Name);
                              Resolved_Short : Character := ASCII.NUL;
                              Matched_Arg : Args.Argument_Access := null;
                           begin
                              --  Resolve short option names to long names
                              if not Is_Long_Opt and then Opt_Name'Length = 1
                              then
                                 declare
                                    Short_Char : constant Character :=
                                      Opt_Name (Opt_Name'First);
                                 begin
                                    --  Search custom args for matching short
                                    for J in 1 .. Root_Cmd.Custom_Args.Count
                                    loop
                                       declare
                                          Reg_Arg : constant
                                            Args.Argument_Access :=
                                              Root_Cmd.Custom_Args.Args (J);
                                       begin
                                          if not Args.Is_Flag (Reg_Arg)
                                             and then
                                             Args.Get_Short_Name (Reg_Arg) =
                                               Short_Char
                                          then
                                             Resolved_Long :=
                                               To_Unbounded_String
                                                 (To_Latin_1
                                                    (Args.Get_Name (Reg_Arg)));
                                             Resolved_Short := Short_Char;
                                             Matched_Arg := Reg_Arg;
                                             exit;
                                          end if;
                                       end;
                                    end loop;
                                 end;
                              else
                                 --  For long options, find short name
                                 for J in 1 .. Root_Cmd.Custom_Args.Count loop
                                    declare
                                       Reg_Arg : constant Args.Argument_Access
                                         := Root_Cmd.Custom_Args.Args (J);
                                    begin
                                       if not Args.Is_Flag (Reg_Arg) and then
                                          To_Latin_1 (Args.Get_Name (Reg_Arg))
                                            = Opt_Name
                                       then
                                          Resolved_Short :=
                                            Args.Get_Short_Name (Reg_Arg);
                                          Matched_Arg := Reg_Arg;
                                          exit;
                                       end if;
                                    end;
                                 end loop;
                              end if;

                              --  Invoke type conversion on the registered
                              --  typed argument (if found) and store reference
                              if Matched_Arg /= null then
                                 begin
                                    Args.Add_Value_From_String
                                      (Matched_Arg.all,
                                       To_String_Type (Opt_Value));
                                    --  Store typed argument reference in context
                                    Ctx.Add_Typed_Arg_Ref
                                      (Context, To_String (Resolved_Long),
                                       Matched_Arg);
                                 exception
                                    when E : Constraint_Error =>
                                       --  Collect type conversion error
                                       Val.Add_Error
                                         (Validation_Errors,
                                          "--" & To_String (Resolved_Long) &
                                          ": " &
                                          Ada.Exceptions.Exception_Message (E));
                                 end;
                              end if;

                              declare
                                 Ext_Opt : Opt.Extended_Option :=
                                   Opt.Make_Option
                                     (Short       => Resolved_Short,
                                      Long        => To_String (Resolved_Long),
                                      Description => "");
                              begin
                                 Opt.Set_Present (Ext_Opt);
                                 Opt.Add_Value (Ext_Opt, Opt_Value);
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
                        Reg_Arg : constant Args.Argument_Access :=
                          Root_Cmd.Custom_Args.Args (J);
                        Arg_Name : constant String :=
                          To_Latin_1 (Args.Get_Name (Reg_Arg));
                     begin
                        --  Only add if not already present (wasn't parsed)
                        if not Ctx.Has_Typed_Arg (Context, Arg_Name) then
                           Ctx.Add_Typed_Arg_Ref (Context, Arg_Name, Reg_Arg);
                        end if;
                     end;
                  end loop;

                  --  Step 7.5: Check if --help flag is set for this command
                  --  (Skip this check if we're at root - already handled above)
                  if Resolved_Cmd_Id /= Root_Cmd.Root_Id then
                     for I in 1 .. Arg_Count loop
                        declare
                           Arg : constant String := Ada.Command_Line.Argument (I);
                        begin
                           if Arg = "--help" or else Arg = "-h" then
                              Help_Requested := True;
                              exit;
                           end if;
                        end;
                     end loop;

                     if Help_Requested then
                        --  Print help for the resolved subcommand with full path
                        Ada.Text_IO.Put
                          (Generate_Help (Root_Cmd, Resolved_Cmd_Id,
                                          Resolution.Path));
                        return Exit_Success;
                     end if;
                  end if;

                  --  Step 7.6: Validate all registered typed arguments
                  --  Also runs custom validators registered via Add_Validator
                  for J in 1 .. Root_Cmd.Custom_Args.Count loop
                     declare
                        Reg_Arg : constant Args.Argument_Access :=
                          Root_Cmd.Custom_Args.Args (J);
                        Arg_Name : constant String :=
                          To_Latin_1 (Args.Get_Name (Reg_Arg));
                     begin
                        --  Call Validate and catch any validation errors
                        begin
                           Args.Validate (Reg_Arg);
                        exception
                           when E : Constraint_Error =>
                              --  Collect validation error with argument name
                              Val.Add_Error
                                (Validation_Errors,
                                 "--" & Arg_Name & ": " &
                                 Ada.Exceptions.Exception_Message (E));
                        end;
                     end;
                  end loop;

                  --  Block handler execution if validation failed
                  if Val.Has_Errors (Validation_Errors) then
                     Ada.Text_IO.Put_Line
                       (Ada.Text_IO.Standard_Error,
                        "Validation failed:");
                     Ada.Text_IO.Put_Line
                       (Ada.Text_IO.Standard_Error,
                        Val.Get_All_Errors (Validation_Errors));
                     return Exit_Usage_Error;
                  end if;

                  --  Step 8: Execute command (handler dispatch)
                  Exec.Execute_Command
                    (Engine  => Root_Cmd.Engine,
                     Context => Context,
                     Result  => Exec_Result);

                  --  Return appropriate exit code
                  if Exec.Is_Success (Exec_Result) then
                     return Exit_Code (Ctx.Get_Exit_Code (Context));
                  else
                     --  Handle execution errors
                     case Exec_Result.Status is
                        when Exec.Exec_No_Handler =>
                           --  No handler means show help for this command
                           Ada.Text_IO.Put
                             (Generate_Help (Root_Cmd, Resolved_Cmd_Id,
                                             Resolution.Path));
                           return Exit_Success;
                        when others =>
                           Ada.Text_IO.Put_Line
                             (Ada.Text_IO.Standard_Error,
                              "Error: " &
                              Aclida.Standard_String_Operations.To_String
                                (Exec_Result.Error_Msg));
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
         Ada.Text_IO.Put_Line
           (Ada.Text_IO.Standard_Error,
            "Internal error: An unexpected error occurred");
         return Exit_Internal;
   end Run;

end Aclida.CLI.Commands.Root_Command;
