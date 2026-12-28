-------------------------------------------------------------------------------
--  Aclida_Shell_Backend_Tests - Extensible shell backend registry (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-SHELL-009)
--
--  The toy backend below is a minimal Nushell-like implementation of the
--  Shell_Backend contract with fixed, known values; it is registered on root
--  commands to exercise the open extension point without perturbing the four
--  byte-identical built-ins.

with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;
with Aclida.UTF_8.Substitution;
with Ada.Containers;
with Ada.Strings.Fixed;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arity;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Completion;
with Aclida.CLI.Completion.Install;
with Aclida.CLI.Completion.Shells;
with Aclida.CLI.Completion.Shells.Backend;
with Aclida.CLI.Completion.Shells.Builtins;
with Aclida.CLI.Completion.Shells.Detect;
with Aclida.CLI.Completion.Shells.Registry;
with Aclida.Errors;

with Aclida_Integration_Support; use Aclida_Integration_Support;

with Aclida_Value_Support;

package body Aclida_Shell_Backend_Tests is

   --  The Latin-1 rendering of a UTF-8 message (its own octets).
   function Latin_1_Text (Text : Aclida.UTF_8.UTF_8_String) return String
   is (To_Latin_1 (To_String_Type (Text)));

   package Args renames Aclida.CLI.Arguments;
   package Ari renames Aclida.CLI.Arity;
   package Backend renames Aclida.CLI.Completion.Shells.Backend;
   package Builtins renames Aclida.CLI.Completion.Shells.Builtins;
   package Completion renames Aclida.CLI.Completion;
   package Detect renames Aclida.CLI.Completion.Shells.Detect;
   package Install renames Aclida.CLI.Completion.Install;
   package Registry renames Aclida.CLI.Completion.Shells.Registry;
   package Reg_Results renames Registry.Registry_Results;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Shells renames Aclida.CLI.Completion.Shells;

   use type Ada.Containers.Count_Type;
   use type Registry.Shell_Backend_Registry;
   use type Backend.Nullable_Shell_Backend_Access;
   use type Backend.Install_Status;
   use type Args.Value_Type_Kind;
   use type Detect.Detection_Status;
   use type Root.Exit_Code;
   use type Shells.Shell_Kind;

   function Has (Source : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (Source, Pattern) > 0);

   --  Shell-name lists are String_Vectors (a backend contract type): no names, or one name.
   function No_Names return Shells.Shell_Name_Array
   is (Aclida.Containers.String_Vectors.Empty_Vector (0));

   function One_Name (Name : Aclida.UTF_8.UTF_8_String) return Shells.Shell_Name_Array is
      Result : Shells.Shell_Name_Array := Aclida.Containers.String_Vectors.Empty_Vector (1);
   begin
      Aclida.Containers.String_Vectors.Append (Result, Name);
      return Result;
   end One_Name;

   ---------------------------------------------------------------------------
   --  Toy backends
   --
   --  Every instance is a library-level object: Shell_Backend_Access is a
   --  general access type declared at library level, so a local object could
   --  not be designated (ADR-0015 non-owning handles).  No primitive is
   --  called at elaboration time.
   ---------------------------------------------------------------------------

   type Toy_Backend is new Backend.Shell_Backend with null record;

   overriding
   function Name (Self : Toy_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Display_Name (Self : Toy_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Description (Self : Toy_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Usage_Example (Self : Toy_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Aliases (Self : Toy_Backend) return Shells.Shell_Name_Array;
   overriding
   function Minimum_Version (Self : Toy_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Generate_Script (Self : Toy_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Format_Output (Self : Toy_Backend; Result : Completion.Completion_Result) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Version_Env_Vars (Self : Toy_Backend) return Shells.Shell_Name_Array;
   overriding
   function Edition_Env_Vars (Self : Toy_Backend) return Shells.Shell_Name_Array;
   overriding
   function Hint_Env_Vars (Self : Toy_Backend) return Shells.Shell_Name_Array;
   overriding
   function Shell_Name_Suffixes (Self : Toy_Backend) return Shells.Shell_Name_Array;
   overriding
   function Detection_Priority (Self : Toy_Backend) return Natural;
   overriding
   function Is_Install_Supported (Self : Toy_Backend) return Boolean;
   overriding
   function Resolve_Install_Path
     (Self            : Toy_Backend;
      App_Name        : Aclida.UTF_8.UTF_8_String;
      Home            : String;
      XDG_Data_Home   : String;
      XDG_Config_Home : String) return Backend.Resolved_Install_Path;

   ---------------------------------------------------------------------------
   --  Toy_Backend primitives (the shared, known implementation)
   ---------------------------------------------------------------------------

   overriding
   function Name (Self : Toy_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "toy";
   end Name;

   overriding
   function Display_Name (Self : Toy_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "Toy";
   end Display_Name;

   overriding
   function Description (Self : Toy_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "Toy completion script";
   end Description;

   overriding
   function Usage_Example (Self : Toy_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "toy " & App_Name;
   end Usage_Example;

   overriding
   function Aliases (Self : Toy_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return One_Name ("t");
   end Aliases;

   overriding
   function Minimum_Version (Self : Toy_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "0.1";
   end Minimum_Version;

   overriding
   function Generate_Script (Self : Toy_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Self);
   begin
      return "# toy " & App_Name;
   end Generate_Script;

   overriding
   function Format_Output (Self : Toy_Backend; Result : Completion.Completion_Result) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Self, Result);
   begin
      return "T";
   end Format_Output;

   overriding
   function Version_Env_Vars (Self : Toy_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return One_Name ("TOY_VERSION");
   end Version_Env_Vars;

   overriding
   function Edition_Env_Vars (Self : Toy_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return No_Names;
   end Edition_Env_Vars;

   overriding
   function Hint_Env_Vars (Self : Toy_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return One_Name ("TOY_HINT");
   end Hint_Env_Vars;

   overriding
   function Shell_Name_Suffixes (Self : Toy_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return One_Name ("toy");
   end Shell_Name_Suffixes;

   overriding
   function Detection_Priority (Self : Toy_Backend) return Natural is
      pragma Unreferenced (Self);
   begin
      return 100;
   end Detection_Priority;

   overriding
   function Is_Install_Supported (Self : Toy_Backend) return Boolean is
      pragma Unreferenced (Self);
   begin
      return True;
   end Is_Install_Supported;

   overriding
   function Resolve_Install_Path
     (Self            : Toy_Backend;
      App_Name        : Aclida.UTF_8.UTF_8_String;
      Home            : String;
      XDG_Data_Home   : String;
      XDG_Config_Home : String) return Backend.Resolved_Install_Path
   is
      pragma Unreferenced (Self, Home, XDG_Data_Home, XDG_Config_Home);
   begin
      return (Status => Backend.Supported, Path => Backend.Make_Raw_Install_Path ("/toy/" & App_Name));
   end Resolve_Install_Path;

   ---------------------------------------------------------------------------
   --  Variant primitives
   ---------------------------------------------------------------------------

   type Second_Toy_Backend is new Toy_Backend with null record;

   overriding
   function Name (Self : Second_Toy_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Aliases (Self : Second_Toy_Backend) return Shells.Shell_Name_Array;

   type Aliasless_Backend is new Toy_Backend with null record;

   overriding
   function Name (Self : Aliasless_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Aliases (Self : Aliasless_Backend) return Shells.Shell_Name_Array;

   type Bash_Clone_Backend is new Toy_Backend with null record;

   overriding
   function Name (Self : Bash_Clone_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Aliases (Self : Bash_Clone_Backend) return Shells.Shell_Name_Array;

   type Alias_Clash_Backend is new Toy_Backend with null record;

   overriding
   function Name (Self : Alias_Clash_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Aliases (Self : Alias_Clash_Backend) return Shells.Shell_Name_Array;

   type Unsupported_Toy_Backend is new Toy_Backend with null record;

   overriding
   function Name (Self : Unsupported_Toy_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Aliases (Self : Unsupported_Toy_Backend) return Shells.Shell_Name_Array;
   overriding
   function Is_Install_Supported (Self : Unsupported_Toy_Backend) return Boolean;
   overriding
   function Unsupported_Message
     (Self : Unsupported_Toy_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   --  Redefines the install instructions with the constructor (U5d P3, B').
   type Constructed_Install_Backend is new Toy_Backend with null record;
   overriding
   procedure Generate_Install_Instructions
     (Self         : Constructed_Install_Backend;
      App_Name     : Aclida.UTF_8.UTF_8_String;
      Instructions : out Backend.Install_Instructions_Text);

   overriding
   function Name (Self : Second_Toy_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "toy2";
   end Name;

   overriding
   function Aliases (Self : Second_Toy_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return No_Names;
   end Aliases;

   overriding
   function Name (Self : Aliasless_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "notoy";
   end Name;

   overriding
   function Aliases (Self : Aliasless_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return No_Names;
   end Aliases;

   overriding
   function Name (Self : Bash_Clone_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "bash";
   end Name;

   overriding
   function Aliases (Self : Bash_Clone_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return No_Names;
   end Aliases;

   overriding
   function Name (Self : Alias_Clash_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "aliasclash";
   end Name;

   overriding
   function Aliases (Self : Alias_Clash_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return One_Name ("PWSH");
   end Aliases;

   overriding
   function Name (Self : Unsupported_Toy_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "utoy";
   end Name;

   overriding
   function Aliases (Self : Unsupported_Toy_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return No_Names;
   end Aliases;

   overriding
   function Is_Install_Supported (Self : Unsupported_Toy_Backend) return Boolean is
      pragma Unreferenced (Self);
   begin
      return False;
   end Is_Install_Supported;

   overriding
   function Unsupported_Message
     (Self : Unsupported_Toy_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Self, App_Name);
   begin
      return "toy cannot be installed automatically";
   end Unsupported_Message;

   --  A toy variant whose every value lacks a registered description, so the
   --  selector's "no value has a description" fallback is exercised
   --  (llr_20_shell.47).
   type Silent_Backend is new Toy_Backend with null record;

   overriding
   function Description (Self : Silent_Backend) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Description (Self : Silent_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "";
   end Description;

   --  A minimal concrete backend that overrides only the abstract contract and
   --  leaves the non-abstract convenience totals at their defaults, so the
   --  default Aliases body (the empty array) is exercised (llr_20_shell.32).
   type Naked_Backend is new Backend.Shell_Backend with null record;

   overriding
   function Name (Self : Naked_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Display_Name (Self : Naked_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Description (Self : Naked_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Usage_Example (Self : Naked_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Minimum_Version (Self : Naked_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Generate_Script
     (Self : Naked_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Format_Output
     (Self : Naked_Backend; Result : Completion.Completion_Result) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Version_Env_Vars (Self : Naked_Backend) return Shells.Shell_Name_Array;
   overriding
   function Edition_Env_Vars (Self : Naked_Backend) return Shells.Shell_Name_Array;
   overriding
   function Hint_Env_Vars (Self : Naked_Backend) return Shells.Shell_Name_Array;
   overriding
   function Shell_Name_Suffixes (Self : Naked_Backend) return Shells.Shell_Name_Array;
   overriding
   function Detection_Priority (Self : Naked_Backend) return Natural;
   overriding
   function Is_Install_Supported (Self : Naked_Backend) return Boolean;
   overriding
   function Resolve_Install_Path
     (Self            : Naked_Backend;
      App_Name        : Aclida.UTF_8.UTF_8_String;
      Home            : String;
      XDG_Data_Home   : String;
      XDG_Config_Home : String) return Backend.Resolved_Install_Path;

   overriding
   function Name (Self : Naked_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "naked";
   end Name;

   overriding
   function Display_Name (Self : Naked_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "Naked";
   end Display_Name;

   overriding
   function Description (Self : Naked_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "Naked backend";
   end Description;

   overriding
   function Usage_Example (Self : Naked_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Self);
   begin
      return App_Name;
   end Usage_Example;

   overriding
   function Minimum_Version (Self : Naked_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "0.0";
   end Minimum_Version;

   overriding
   function Generate_Script
     (Self : Naked_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Self, App_Name);
   begin
      return "";
   end Generate_Script;

   overriding
   function Format_Output (Self : Naked_Backend; Result : Completion.Completion_Result) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Self, Result);
   begin
      return "";
   end Format_Output;

   overriding
   function Version_Env_Vars (Self : Naked_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return No_Names;
   end Version_Env_Vars;

   overriding
   function Edition_Env_Vars (Self : Naked_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return No_Names;
   end Edition_Env_Vars;

   overriding
   function Hint_Env_Vars (Self : Naked_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return No_Names;
   end Hint_Env_Vars;

   overriding
   function Shell_Name_Suffixes (Self : Naked_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return No_Names;
   end Shell_Name_Suffixes;

   overriding
   function Detection_Priority (Self : Naked_Backend) return Natural is
      pragma Unreferenced (Self);
   begin
      return 999;
   end Detection_Priority;

   overriding
   function Is_Install_Supported (Self : Naked_Backend) return Boolean is
      pragma Unreferenced (Self);
   begin
      return False;
   end Is_Install_Supported;

   overriding
   function Resolve_Install_Path
     (Self            : Naked_Backend;
      App_Name        : Aclida.UTF_8.UTF_8_String;
      Home            : String;
      XDG_Data_Home   : String;
      XDG_Config_Home : String) return Backend.Resolved_Install_Path
   is
      pragma Unreferenced (Self, App_Name, Home, XDG_Data_Home, XDG_Config_Home);
   begin
      return (Status => Backend.Unsupported, Path => Backend.Make_Raw_Install_Path (""));
   end Resolve_Install_Path;

   ---------------------------------------------------------------------------
   --  Registry-capacity and default-primitive fixtures
   ---------------------------------------------------------------------------

   --  A backend whose canonical name carries its number, so that a registry
   --  can be filled to its capacity with distinct names (llr_20_shell.52).
   type Numbered_Backend is new Toy_Backend with record
      Number : Natural := 0;
   end record;

   overriding
   function Name (Self : Numbered_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Aliases (Self : Numbered_Backend) return Shells.Shell_Name_Array;

   overriding
   function Name (Self : Numbered_Backend) return Aclida.UTF_8.UTF_8_String is
   begin
      return ("numbered" & Natural'Image (Self.Number));
   end Name;

   overriding
   function Aliases (Self : Numbered_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return No_Names;
   end Aliases;

   --  A named backend declaring one empty alias (llr_20_shell.53).
   type Empty_Alias_Backend is new Toy_Backend with null record;

   overriding
   function Name (Self : Empty_Alias_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Aliases (Self : Empty_Alias_Backend) return Shells.Shell_Name_Array;

   overriding
   function Name (Self : Empty_Alias_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "emptyalias";
   end Name;

   overriding
   function Aliases (Self : Empty_Alias_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return One_Name ("");
   end Aliases;

   --  A backend that overrides only the abstract contract, so every
   --  defaulted identity and descriptor primitive is the Backend default
   --  (llr_20_shell.32, .51).
   type Defaults_Backend is new Backend.Shell_Backend with null record;

   overriding
   function Description (Self : Defaults_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Minimum_Version (Self : Defaults_Backend) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Generate_Script
     (Self : Defaults_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Format_Output
     (Self : Defaults_Backend; Result : Completion.Completion_Result) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Detection_Priority (Self : Defaults_Backend) return Natural;
   overriding
   function Is_Install_Supported (Self : Defaults_Backend) return Boolean;
   overriding
   function Resolve_Install_Path
     (Self            : Defaults_Backend;
      App_Name        : Aclida.UTF_8.UTF_8_String;
      Home            : String;
      XDG_Data_Home   : String;
      XDG_Config_Home : String) return Backend.Resolved_Install_Path;

   overriding
   function Description (Self : Defaults_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "";
   end Description;

   overriding
   function Minimum_Version (Self : Defaults_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "";
   end Minimum_Version;

   overriding
   function Generate_Script
     (Self : Defaults_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Self, App_Name);
   begin
      return "";
   end Generate_Script;

   overriding
   function Format_Output
     (Self : Defaults_Backend; Result : Completion.Completion_Result) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Self, Result);
   begin
      return "";
   end Format_Output;

   overriding
   function Detection_Priority (Self : Defaults_Backend) return Natural is
      pragma Unreferenced (Self);
   begin
      return 99;
   end Detection_Priority;

   overriding
   function Is_Install_Supported (Self : Defaults_Backend) return Boolean is
      pragma Unreferenced (Self);
   begin
      return False;
   end Is_Install_Supported;

   overriding
   function Resolve_Install_Path
     (Self            : Defaults_Backend;
      App_Name        : Aclida.UTF_8.UTF_8_String;
      Home            : String;
      XDG_Data_Home   : String;
      XDG_Config_Home : String) return Backend.Resolved_Install_Path
   is
      pragma Unreferenced (Self, App_Name, Home, XDG_Data_Home, XDG_Config_Home);
   begin
      return (Status => Backend.Unsupported, Path => Backend.Make_Raw_Install_Path (""));
   end Resolve_Install_Path;

   ---------------------------------------------------------------------------
   --  Library-level instances and handles
   ---------------------------------------------------------------------------

   Toy_Object         : aliased Toy_Backend;
   Second_Object      : aliased Second_Toy_Backend;
   Aliasless_Object   : aliased Aliasless_Backend;
   Constructed_Object : aliased Constructed_Install_Backend;
   Bash_Clone_Object  : aliased Bash_Clone_Backend;
   Alias_Clash_Object : aliased Alias_Clash_Backend;
   Unsupported_Object : aliased Unsupported_Toy_Backend;
   Silent_Object      : aliased Silent_Backend;
   Naked_Object       : aliased Naked_Backend;
   Defaults_Object    : aliased Defaults_Backend;
   Empty_Alias_Object : aliased Empty_Alias_Backend;

   --  One more than the registry capacity, so the capacity test can fill the
   --  registry and then attempt one registration too many.
   Capacity_Objects : array (1 .. Registry.Max_Registered_Backends + 1) of aliased Numbered_Backend :=
     [for Index in 1 .. Registry.Max_Registered_Backends + 1 => (Toy_Backend with Number => Index)];

   Toy_Ptr : constant Backend.Shell_Backend_Access := Toy_Object'Access;

   ---------------------------------------------------------------------------
   --  Fixtures and helpers
   ---------------------------------------------------------------------------

   --  Build the default registry (the four built-ins, registration order
   --  Bash, Zsh, Fish, PowerShell) in a caller-owned object.
   procedure Register_Builtins (Reg : Registry.Shell_Backend_Registry_Access) is
      Ignored : Registry.Result_Type;
   begin
      for K in Shells.Shell_Kind loop
         Registry.Register (Reg.all, Builtins.Backend (K), Ignored);
      end loop;
   end Register_Builtins;

   function E (Var_Name : String; Env_Value : Aclida.UTF_8.UTF_8_String) return Detect.Env_Binding
   is (Detect.Make_Env_Binding (Var_Name, Env_Value));

   function Detect_With
     (Reg : Registry.Shell_Backend_Registry_Access; Bindings : Detect.Env_Binding_Array) return Detect.Shell_Detection
   is (Detect.Detect_Shell_From_Env (Reg, Bindings));

   --  A default registry (the four built-ins) on the heap, so the selector
   --  and the detector can hold the library-level non-owning registry handle
   --  (a local object cannot be designated -- ADR-0015).
   function Builtin_Registry return Registry.Shell_Backend_Registry_Access is
      Reg : constant Registry.Shell_Backend_Registry_Access := new Registry.Shell_Backend_Registry;
   begin
      Register_Builtins (Reg);
      return Reg;
   end Builtin_Registry;

   function Dump_Of (App : Root.Root_Command_Access) return String is
      Ran : constant Captured_Run := Run_Captured (App, "__dump-registry");
   begin
      Assert (Ran.Code = Root.Exit_Success, "__dump-registry must succeed: " & Ran.Stderr);
      return Ran.Stdout;
   end Dump_Of;

   --  Clear every environment probe consulted by the built-ins and by the
   --  Toy backend, so `completion` with no positional cannot auto-detect a
   --  shell and must fall back to the registered listing.
   procedure Clear_Shell_Probes is
   begin
      Clear_Env ("SHELL");
      Clear_Env ("ZSH_VERSION");
      Clear_Env ("BASH_VERSION");
      Clear_Env ("FISH_VERSION");
      Clear_Env ("version");
      Clear_Env ("PSEDITION");
      Clear_Env ("COMSPEC");
      Clear_Env ("TOY_VERSION");
      Clear_Env ("TOY_HINT");
   end Clear_Shell_Probes;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Shell_Backend_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Shell_Backend_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Shell_Backend_Test_Case);

   overriding
   procedure Tear_Down (T : in out Shell_Backend_Test_Case);

   overriding
   function Name (T : Shell_Backend_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Shell Backends (FUNC-SHELL-009)");
   end Name;

   overriding
   procedure Tear_Down (T : in out Shell_Backend_Test_Case) is
      pragma Unreferenced (T);
   begin
      Restore_Env;
   end Tear_Down;

   --  llr_20_shell.32
   procedure Test_Backend_Dispatching_Primitives (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.32
   procedure Test_Backend_Convenience_Totals (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.32
   procedure Test_Matches_Name_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Constructed_Install_Text_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.39
   procedure Test_New_Root_Registers_Builtins_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.42
   procedure Test_Register_Appends_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Registry_Equality_Compares_Slots (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.42
   procedure Test_Register_Returns_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.42
   procedure Test_Registry_Holds_Non_Owning_Handle (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.42
   procedure Test_Root_Register_Shell_Backend_Result (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.43
   procedure Test_Register_Name_Collision_Fails (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.43
   procedure Test_Register_Alias_Collision_Fails (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.43
   procedure Test_Register_Collision_Leaves_Registry_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.44
   procedure Test_Register_Before_Run_Succeeds (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.44
   procedure Test_Register_After_Run_Fails (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.45
   procedure Test_Completion_Lists_Builtins_Then_Registered (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Absent_Or_Empty_Probes_Find_No_Shell (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.46
   procedure Test_Selector_Accepts_Canonical_And_Alias (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.46
   procedure Test_Selector_Rejects_Unknown_At_Parse_Time (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.46
   procedure Test_Selector_Rejection_Message_Non_Raising (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Selector_Sensitive_Rejection_Masked (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.46
   procedure Test_Selector_Accepts_Registered_Backend (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.47
   procedure Test_IR_AcceptedValues_Default_Golden (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.47
   procedure Test_IR_AcceptedValues_Includes_Registered (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.47
   procedure Test_IR_Allowed_Description_Registry_Derived (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.48
   procedure Test_Install_Uses_Backend_Path (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Non_ASCII_Text_Through_Every_Backend (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Install_Env_Raw_Octets_Kept (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Detect_Version_Text_Kept (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Detect_Live_Version_Repaired (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Detect_Live_Version_Gate_Repaired (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Env_Binding_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.48
   procedure Test_Install_Unsupported_Falls_Back (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.49
   procedure Test_Detect_Builtins_First_Then_Registration (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.49
   procedure Test_Detect_Custom_Backend_Probes (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.49
   procedure Test_Detect_Unsupported_Version (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.41
   procedure Test_Builtin_Scripts_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.41
   procedure Test_Builtin_Format_Output_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.41
   procedure Test_Builtin_Install_Paths_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.41
   procedure Test_Builtin_Listing_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.41
   procedure Test_Builtin_Detection_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.32
   procedure Test_Version_Gate_Edges (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.32
   procedure Test_Default_Aliases_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.51
   procedure Test_Backend_Developer_Data_Within_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.32
   procedure Test_Backend_Primitive_Defaults (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.52
   procedure Test_Register_Over_Capacity_Fails (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.53
   procedure Test_Register_Empty_Name_Fails (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.41
   procedure Test_Builtin_Delegation_Primitives (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.47
   procedure Test_Selector_Detailed_Values_Empty_Descriptions (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Octet_Helpers_Through_Public_Api (T : in out AUnit.Test_Cases.Test_Case'Class);
   --  llr_20_shell.48
   procedure Test_Install_Env_Resolution_And_Reload (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   procedure Register_Tests (T : in out Shell_Backend_Test_Case) is
      use AUnit.Test_Cases;

      procedure Add (Routine : Test_Routine; Label : String) is
      begin
         Add_Routine (T, (Routine, AUnit.Format (Label)));
      end Add;
   begin
      Add (Test_Backend_Dispatching_Primitives'Access, "Backend: dispatching primitives (.32)");
      Add (Test_Backend_Convenience_Totals'Access, "Backend: convenience totals (.32)");
      Add (Test_Matches_Name_Case_Insensitive'Access, "Backend: Matches_Name case-insensitive (.32)");
      Add
        (Test_Constructed_Install_Text_Round_Trip'Access, "Backend: redefined install text round-trips UTF-8 (U5d P3)");
      Add (Test_New_Root_Registers_Builtins_In_Order'Access, "Root pre-registers the four built-ins (.39)");
      Add (Test_Register_Appends_In_Order'Access, "Register appends in order (.42)");
      Add (Test_Registry_Equality_Compares_Slots'Access, "Registry equality compares the handle slots");
      Add (Test_Register_Returns_Success'Access, "Register reports success (.42)");
      Add (Test_Registry_Holds_Non_Owning_Handle'Access, "Registry holds a non-owning handle (.42)");
      Add (Test_Root_Register_Shell_Backend_Result'Access, "Root register access overload (.42)");
      Add (Test_Register_Name_Collision_Fails'Access, "Name collision fails, naming the value (.43)");
      Add (Test_Register_Alias_Collision_Fails'Access, "Alias collision fails, case-insensitively (.43)");
      Add (Test_Register_Collision_Leaves_Registry_Unchanged'Access, "Collision leaves registry unchanged (.43)");
      Add (Test_Register_Before_Run_Succeeds'Access, "Register before Run succeeds (.44)");
      Add (Test_Register_After_Run_Fails'Access, "Register after Run fails (.44)");
      Add (Test_Completion_Lists_Builtins_Then_Registered'Access, "completion lists built-ins then registered (.45)");
      Add
        (Test_Absent_Or_Empty_Probes_Find_No_Shell'Access,
         "llr_17_env.44: absent or empty probes read live find no shell, completion fails");
      Add (Test_Selector_Accepts_Canonical_And_Alias'Access, "Selector accepts canonical names and aliases (.46)");
      Add (Test_Selector_Rejects_Unknown_At_Parse_Time'Access, "Selector rejects unknown at parse time (.46)");
      Add (Test_Selector_Rejection_Message_Non_Raising'Access, "Selector Rejection_Message is non-raising (.46)");
      Add
        (Test_Selector_Sensitive_Rejection_Masked'Access,
         "Selector Rejection_Message is masked for a sensitive argument");
      Add (Test_Selector_Accepts_Registered_Backend'Access, "Selector accepts a registered backend (.46)");
      Add (Test_IR_AcceptedValues_Default_Golden'Access, "IR acceptedValues default golden (.47)");
      Add (Test_IR_AcceptedValues_Includes_Registered'Access, "IR acceptedValues gains the registered name (.47)");
      Add (Test_IR_Allowed_Description_Registry_Derived'Access, "IR allowed description is registry-derived (.47)");
      Add (Test_Install_Uses_Backend_Path'Access, "Install resolves through the backend (.48)");
      Add (Test_Install_Unsupported_Falls_Back'Access, "Install unsupported falls back (.48)");
      Add (Test_Non_ASCII_Text_Through_Every_Backend'Access, "Non-ASCII text through every backend (.30)");
      Add (Test_Install_Env_Raw_Octets_Kept'Access, "Install keeps raw environment octets (.48)");
      Add (Test_Detect_Version_Text_Kept'Access, "Detection keeps the version text (.49)");
      Add (Test_Detect_Live_Version_Repaired'Access, "Live detection repairs the version text (.49)");
      Add (Test_Detect_Live_Version_Gate_Repaired'Access, "Live version gate reads the repaired text (.30)");
      Add (Test_Env_Binding_Round_Trip'Access, "An environment binding returns what it was given (.49)");
      Add (Test_Detect_Builtins_First_Then_Registration'Access, "Detection: built-ins first, then registration (.49)");
      Add (Test_Detect_Custom_Backend_Probes'Access, "Detection: custom backend probes (.49)");
      Add (Test_Detect_Unsupported_Version'Access, "Detection: unsupported version (.49)");
      Add (Test_Builtin_Scripts_Byte_Identical'Access, "Built-in scripts byte-identical (.41)");
      Add (Test_Builtin_Format_Output_Byte_Identical'Access, "Built-in format output byte-identical (.41)");
      Add (Test_Builtin_Install_Paths_Byte_Identical'Access, "Built-in install paths byte-identical (.41)");
      Add (Test_Builtin_Listing_Byte_Identical'Access, "Built-in listing byte-identical (.41)");
      Add (Test_Builtin_Detection_Byte_Identical'Access, "Built-in detection byte-identical (.41)");
      Add (Test_Version_Gate_Edges'Access, "Backend: version-gate edges (.32)");
      Add (Test_Default_Aliases_Empty'Access, "Backend: default Aliases is empty (.32)");
      Add (Test_Backend_Developer_Data_Within_Bounds'Access, "Backend: developer data within documented bounds (.51)");
      Add (Test_Backend_Primitive_Defaults'Access, "Backend: defaulted primitives are empty (.32)");
      Add (Test_Register_Empty_Name_Fails'Access, "Register rejects an empty name or alias (.53)");
      Add (Test_Register_Over_Capacity_Fails'Access, "Register past the capacity fails, registry unchanged (.52)");
      Add (Test_Builtin_Delegation_Primitives'Access, "Built-in delegation primitives (.41)");
      Add
        (Test_Selector_Detailed_Values_Empty_Descriptions'Access,
         "Selector detailed values fall back when no description (.47)");
      Add (Test_Install_Env_Resolution_And_Reload'Access, "Install environment resolution and PowerShell reload (.48)");
      Add
        (Test_Octet_Helpers_Through_Public_Api'Access,
         "Backend: ASCII white space, empty install path and selector image through the public API");
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Backend interface
   ---------------------------------------------------------------------------

   procedure Test_Backend_Dispatching_Primitives (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.32
      pragma Unreferenced (T);
      Class_Wide : constant Backend.Shell_Backend_Access := Toy_Ptr;
      Resolved   : constant Backend.Resolved_Install_Path := Class_Wide.Resolve_Install_Path ("myapp", "", "", "");
   begin
      Assert ((Class_Wide.Name) = "toy", "Name must dispatch to the toy backend");
      Assert ((Class_Wide.Display_Name) = "Toy", "Display_Name must dispatch");
      Assert ((Class_Wide.Description) = "Toy completion script", "Description must dispatch");
      Assert ((Class_Wide.Usage_Example ("myapp")) = "toy myapp", "Usage_Example must dispatch");
      Assert
        ((Class_Wide.Generate_Script ("myapp")) = "# toy myapp", "Generate_Script must dispatch to the toy script");
      Assert ((Class_Wide.Format_Output (Completion.Empty_Result)) = "T", "Format_Output must dispatch");
      Assert ((Class_Wide.Minimum_Version) = "0.1", "Minimum_Version must dispatch");
      Assert
        (Natural (Aclida.Containers.String_Vectors.Length (Class_Wide.Version_Env_Vars)) = 1,
         "Version_Env_Vars must dispatch");
      Assert
        ((Aclida.Containers.String_Vectors.Element (Class_Wide.Version_Env_Vars, 1)) = "TOY_VERSION",
         "Version_Env_Vars content");
      Assert
        (Natural (Aclida.Containers.String_Vectors.Length (Class_Wide.Edition_Env_Vars)) = 0,
         "Edition_Env_Vars must be empty for the toy");
      Assert
        ((Aclida.Containers.String_Vectors.Element (Class_Wide.Hint_Env_Vars, 1)) = "TOY_HINT",
         "Hint_Env_Vars must dispatch");
      Assert
        ((Aclida.Containers.String_Vectors.Element (Class_Wide.Shell_Name_Suffixes, 1)) = "toy",
         "Shell_Name_Suffixes must dispatch");
      Assert (Class_Wide.Detection_Priority = 100, "Detection_Priority must dispatch");
      Assert (Class_Wide.Is_Install_Supported, "Is_Install_Supported must dispatch");
      Assert (Resolved.Status = Backend.Supported, "Resolved install path must be Supported");
      Assert (Backend.Raw_Path (Resolved.Path) = "/toy/myapp", "Resolved install path must be the toy path");
   end Test_Backend_Dispatching_Primitives;

   --  Function-style views of the procedure forms of the derived operations,
   --  so the assertions below stay expressions.
   function Matches (B : Backend.Shell_Backend_Access; Value : Aclida.UTF_8.UTF_8_String) return Boolean is
      Matched : Boolean;
   begin
      B.Matches_Name (Value, Matched);
      return Matched;
   end Matches;

   function Version_Ok (B : Backend.Shell_Backend_Access; Version : Aclida.UTF_8.UTF_8_String) return Boolean is
      Supported : Boolean;
   begin
      B.Is_Version_Supported (Version, Supported);
      return Supported;
   end Version_Ok;

   function Install_Text
     (B : Backend.Shell_Backend_Access; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      Text : Backend.Install_Instructions_Text;
   begin
      B.Generate_Install_Instructions (App_Name, Text);
      return Backend.Value (Text);
   end Install_Text;

   overriding
   procedure Generate_Install_Instructions
     (Self         : Constructed_Install_Backend;
      App_Name     : Aclida.UTF_8.UTF_8_String;
      Instructions : out Backend.Install_Instructions_Text)
   is
      Accented : constant Aclida.UTF_8.UTF_8_String := Character'Val (16#C3#) & Character'Val (16#A9#);
   begin
      Instructions := Backend.To_Install_Instructions_Text (App_Name & Accented & Character'Val (10) & "done");
   end Generate_Install_Instructions;

   function Find_Handle
     (Reg : Registry.Shell_Backend_Registry; Value : Aclida.UTF_8.UTF_8_String)
      return Backend.Nullable_Shell_Backend_Access
   is
      Backend_Found : Backend.Nullable_Shell_Backend_Access;
   begin
      Registry.Find (Reg, Value, Backend_Found);
      return Backend_Found;
   end Find_Handle;

   procedure Test_Backend_Convenience_Totals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.32
      pragma Unreferenced (T);
      Aliasless : constant Backend.Shell_Backend_Access := Aliasless_Object'Access;
   begin
      Assert
        (Natural (Aclida.Containers.String_Vectors.Length (Aliasless.Aliases)) = 0,
         "Aliases must default to an empty array");
      Assert
        (Natural (Aclida.Containers.String_Vectors.Length (Toy_Ptr.Aliases)) = 1,
         "Aliases must expose the declared alias");
      Assert (Version_Ok (Toy_Ptr, "0.1"), "Is_Version_Supported must accept the minimum version");
      Assert (not Version_Ok (Toy_Ptr, "0.0"), "Is_Version_Supported must reject a lower version");
      Assert (Version_Ok (Toy_Ptr, ""), "Is_Version_Supported must accept an empty version");
      Assert (Is_Empty (To_String_Type (Toy_Ptr.Reload_Hint)), "Reload_Hint must default to Empty_String");
      Assert
        (Is_Empty (To_String_Type (Toy_Ptr.Unsupported_Message ("myapp"))),
         "Unsupported_Message must default to Empty_String");
      Assert
        (not Is_Empty (To_String_Type (Install_Text (Toy_Ptr, "myapp"))),
         "Generate_Install_Instructions must have a non-empty default");
   end Test_Backend_Convenience_Totals;

   procedure Test_Matches_Name_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.32
      pragma Unreferenced (T);
      Backend_Class : constant Backend.Shell_Backend_Access := Toy_Ptr;
   begin
      Assert (Matches (Backend_Class, "toy"), "Matches_Name must accept the canonical name");
      Assert (Matches (Backend_Class, "TOY"), "Matches_Name must be case-insensitive");
      Assert (Matches (Backend_Class, "t"), "Matches_Name must accept an alias");
      Assert (Matches (Backend_Class, "T"), "Matches_Name must match aliases case-insensitively");
      Assert (not Matches (Backend_Class, "bash"), "Matches_Name must reject an unrelated name");
      Assert (not Matches (Backend_Class, "toy2"), "Matches_Name must reject a prefix-extended name");
      Assert (not Matches (Backend_Class, "notoy"), "Matches_Name must reject an unrelated name with a shared prefix");
   end Test_Matches_Name_Case_Insensitive;

   procedure Test_Constructed_Install_Text_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.32
      pragma Unreferenced (T);
      Constructed : Constructed_Install_Backend renames Constructed_Object;
      Class_Ref   : constant Backend.Shell_Backend_Access := Constructed_Object'Access;
      Text        : Backend.Install_Instructions_Text;
      Via_Class   : Backend.Install_Instructions_Text;
      Expected    : constant Aclida.UTF_8.UTF_8_String :=
        "myapp" & Character'Val (16#C3#) & Character'Val (16#A9#) & Character'Val (10) & "done";
   begin
      Constructed.Generate_Install_Instructions ("myapp", Text);
      Assert (Backend.Value (Text) = Expected, "a redefined backend must return its text verbatim");
      Class_Ref.Generate_Install_Instructions ("myapp", Via_Class);
      Assert (Backend.Value (Via_Class) = Expected, "dispatch must reach the redefinition");
      Assert (Install_Text (Class_Ref, "myapp") = Expected, "Install_Text must read the constructed text");
   end Test_Constructed_Install_Text_Round_Trip;

   ---------------------------------------------------------------------------
   --  Registry: pre-registration, append, result, non-ownership
   ---------------------------------------------------------------------------

   procedure Test_New_Root_Registers_Builtins_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.39
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
   begin
      Assert (Root.Shell_Backend_Count (App) = 4, "A fresh root must hold exactly the four built-ins");
      Assert ((Root.Shell_Backend_At (App, 1).Name) = "bash", "Built-in 1 must be Bash");
      Assert ((Root.Shell_Backend_At (App, 2).Name) = "zsh", "Built-in 2 must be Zsh");
      Assert ((Root.Shell_Backend_At (App, 3).Name) = "fish", "Built-in 3 must be Fish");
      Assert ((Root.Shell_Backend_At (App, 4).Name) = "powershell", "Built-in 4 must be PowerShell");
   end Test_New_Root_Registers_Builtins_In_Order;

   --  Two registries built the same way are equal; one with a further backend
   --  is not: the element equality of the handle vector compares the slots.
   procedure Test_Registry_Equality_Compares_Slots (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: element equality of the private handle vector, no requirement of its own
      pragma Unreferenced (T);
      Left    : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      Right   : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      Ignored : Registry.Result_Type;
   begin
      Assert (Left.all = Right.all, "equal registrations give equal registries");
      Registry.Register (Right.all, Toy_Ptr, Ignored);
      Assert (not (Left.all = Right.all), "a further backend makes the registries differ");
   end Test_Registry_Equality_Compares_Slots;

   procedure Test_Register_Appends_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.42
      pragma Unreferenced (T);
      Reg     : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      Ignored : Registry.Result_Type;
   begin
      Registry.Register (Reg.all, Toy_Ptr, Ignored);
      Registry.Register (Reg.all, Second_Object'Access, Ignored);

      Assert (Registry.Length (Reg.all) = 6, "The registry must preserve registration order and length");
      Assert (Registry.Element (Reg.all, 5) = Toy_Ptr, "The fifth entry must be the first registered backend");
      Assert
        (Registry.Element (Reg.all, 6) = Second_Object'Access, "The sixth entry must be the second registered one");
      Assert ((Registry.Element (Reg.all, 5).Name) = "toy", "Registration order must be observable");
   end Test_Register_Appends_In_Order;

   procedure Test_Register_Returns_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.42
      pragma Unreferenced (T);
      Reg : constant Registry.Shell_Backend_Registry_Access := new Registry.Shell_Backend_Registry;
      R   : Registry.Result_Type;
   begin
      Registry.Register (Reg.all, Toy_Ptr, R);
      Assert (Reg_Results.Is_Success (R), "A non-colliding registration must be a success");
      Assert (Registry.Length (Reg.all) = 1, "A successful registration must append exactly one backend");
   end Test_Register_Returns_Success;

   procedure Test_Registry_Holds_Non_Owning_Handle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.42
      pragma Unreferenced (T);
      Reg     : constant Registry.Shell_Backend_Registry_Access := new Registry.Shell_Backend_Registry;
      Ignored : Registry.Result_Type;
   begin
      Registry.Register (Reg.all, Toy_Ptr, Ignored);
      Assert
        (Registry.Element (Reg.all, 1) = Toy_Ptr,
         "The registry must store the caller's access value, not a copy of the backend");
      Assert (Find_Handle (Reg.all, "toy") = Toy_Ptr, "Find must return the exact registered handle");
   end Test_Registry_Holds_Non_Owning_Handle;

   procedure Test_Root_Register_Shell_Backend_Result (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.42
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      R   : Registry.Result_Type;
   begin
      R := Root.Register_Shell_Backend (App, Toy_Ptr);
      Assert (Reg_Results.Is_Success (R), "The access overload must report success");
      Assert (Root.Shell_Backend_Count (App) = 5, "The access overload must append one backend");
      Assert (Root.Shell_Backend_At (App, 5) = Toy_Ptr, "The appended backend must be retrievable by index");
   end Test_Root_Register_Shell_Backend_Result;

   ---------------------------------------------------------------------------
   --  Registry: collision policy
   ---------------------------------------------------------------------------

   procedure Test_Register_Name_Collision_Fails (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.43
      pragma Unreferenced (T);
      Reg : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      R   : Registry.Result_Type;
   begin
      Registry.Register (Reg.all, Bash_Clone_Object'Access, R);
      Assert (Reg_Results.Is_Failure (R), "A canonical-name collision with a built-in must fail");
      Assert
        (Has (Latin_1_Text (Aclida.Errors.Get_Message (Reg_Results.Get_Error (R))), "bash"),
         "The failure must name the colliding value");
   end Test_Register_Name_Collision_Fails;

   procedure Test_Register_Alias_Collision_Fails (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.43
      pragma Unreferenced (T);
      Reg : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      R   : Registry.Result_Type;
   begin
      Registry.Register (Reg.all, Alias_Clash_Object'Access, R);
      Assert (Reg_Results.Is_Failure (R), "An alias collision (PWSH vs pwsh) must fail case-insensitively");
      Assert
        (Has (Latin_1_Text (Aclida.Errors.Get_Message (Reg_Results.Get_Error (R))), "pwsh"),
         "The failure must name the lower-cased colliding alias");
   end Test_Register_Alias_Collision_Fails;

   procedure Test_Register_Collision_Leaves_Registry_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.43
      pragma Unreferenced (T);
      Reg   : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      R     : Registry.Result_Type;
      Len   : Natural;
      First : Backend.Nullable_Shell_Backend_Access;
   begin
      Len := Registry.Length (Reg.all);
      First := Registry.Element (Reg.all, 1);

      Registry.Register (Reg.all, Bash_Clone_Object'Access, R);

      Assert (Reg_Results.Is_Failure (R), "The collision must fail");
      Assert (Registry.Length (Reg.all) = Len, "A failed registration must not change the registry length");
      Assert (Registry.Element (Reg.all, 1) = First, "A failed registration must not change the entries");
   end Test_Register_Collision_Leaves_Registry_Unchanged;

   ---------------------------------------------------------------------------
   --  Registry: the pre-Run window
   ---------------------------------------------------------------------------

   procedure Test_Register_Before_Run_Succeeds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.44
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      R   : Registry.Result_Type;
   begin
      R := Root.Register_Shell_Backend (App, Toy_Ptr);
      Assert (Reg_Results.Is_Success (R), "Registration before the first Run must succeed");
      Assert (Root.Shell_Backend_Count (App) = 5, "The pre-Run registration must be visible");
   end Test_Register_Before_Run_Succeeds;

   procedure Test_Register_After_Run_Fails (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.44
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      R   : Registry.Result_Type;
   begin
      declare
         Ran : constant Captured_Run := Run_Captured (App, "--help");
      begin
         Assert (Ran.Code = Root.Exit_Success, "The no-op dispatch must succeed before the seal is probed");
      end;

      R := Root.Register_Shell_Backend (App, Toy_Ptr);
      Assert (Reg_Results.Is_Failure (R), "Registration after the first Run must fail");
      Assert (Root.Shell_Backend_Count (App) = 4, "The sealed registry must be unchanged");
   end Test_Register_After_Run_Fails;

   ---------------------------------------------------------------------------
   --  Dynamic listing
   ---------------------------------------------------------------------------

   procedure Test_Completion_Lists_Builtins_Then_Registered (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.45
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      R   : Registry.Result_Type;
   begin
      R := Root.Register_Shell_Backend (App, Toy_Ptr);
      Assert (Reg_Results.Is_Success (R), "The toy backend must register before the listing is captured");
      Clear_Shell_Probes;

      declare
         Listing : constant Captured_Run := Run_Captured (App, "completion");
         Text    : constant String := Listing.Stdout & Listing.Stderr;
      begin
         Assert (Text'Length > 0, "The completion listing must not be empty");
         Assert
           (Has (Text, "cannot find the current shell"),
            "Detection must fail before the registered listing is rendered");
         Assert (Has (Text, "bash"), "The listing must contain the Bash built-in");
         Assert (Has (Text, "zsh"), "The listing must contain the Zsh built-in");
         Assert (Has (Text, "fish"), "The listing must contain the Fish built-in");
         Assert (Has (Text, "powershell"), "The listing must contain the PowerShell built-in");
         Assert (Has (Text, "toy"), "The listing must contain the registered toy backend");
         Assert
           (Has (Text, "<bash|zsh|fish|powershell|toy>"),
            "The listing must render bash, zsh, fish, powershell then toy, in that order");
      end;
   end Test_Completion_Lists_Builtins_Then_Registered;

   --  Layer 2 of llr_17_env.44: a value above the ingress limit: no text is used; fallback
   --  proceeds as for absent/empty (the unit tests of Env_Text.Value_Item and of the pure
   --  detection core, with an injected limit). Here the live reading (Detect_Shell) and the
   --  `completion` command give the outcome the requirement states for absent and for
   --  present-empty probes: the next variable is taken, and with none left no shell is found
   --  and the command fails with "cannot find the current shell".
   procedure Test_Absent_Or_Empty_Probes_Find_No_Shell (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.44
      pragma Unreferenced (T);

      procedure Set_Empty_Probes is
      begin
         Set_Env ("SHELL", "");
         Set_Env ("ZSH_VERSION", "");
         Set_Env ("BASH_VERSION", "");
         Set_Env ("FISH_VERSION", "");
         Set_Env ("version", "");
         Set_Env ("PSEDITION", "");
         Set_Env ("COMSPEC", "");
      end Set_Empty_Probes;

      procedure Assert_No_Shell (State : String) is
         Reg : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
         App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      begin
         Assert
           (Detect.Status_Of (Detect.Detect_Shell (Reg)) = Detect.Not_Detected,
            State & " probes: the live detection finds no shell");
         declare
            Ran : constant Captured_Run := Run_Captured (App, "completion");
         begin
            Assert
              (Has (Ran.Stdout & Ran.Stderr, "cannot find the current shell"),
               State & " probes: the completion command reports no shell");
            Assert (Ran.Code /= Root.Exit_Success, State & " probes: the completion command fails");
         end;
      end Assert_No_Shell;
   begin
      Clear_Shell_Probes;
      Assert_No_Shell ("absent");

      Set_Empty_Probes;
      Assert_No_Shell ("empty");

      --  An empty candidate is skipped for the next one.
      Set_Env ("BASH_VERSION", "5.2.15(1)-release");
      declare
         Found : constant Detect.Shell_Detection := Detect.Detect_Shell (Builtin_Registry);
      begin
         Assert
           (Detect.Status_Of (Found) = Detect.Detected
            and then Detect.Backend_Of (Found) = Builtins.Backend (Shells.Bash),
            "an empty ZSH_VERSION is skipped for BASH_VERSION");
      end;
      Restore_Env;
   end Test_Absent_Or_Empty_Probes_Find_No_Shell;

   ---------------------------------------------------------------------------
   --  Registry-aware selector
   ---------------------------------------------------------------------------

   procedure Test_Selector_Accepts_Canonical_And_Alias (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.46
      pragma Unreferenced (T);
      Reg : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      Arg : constant Args.Argument_Access :=
        Registry.Create_Selector (Reg, "shell", "Shell to generate completions for", Ari.Optional);
   begin
      Assert (Args.Rejection_Message (Arg.all, "bash") = "", "The canonical name bash must be accepted");
      Assert (Args.Rejection_Message (Arg.all, "BASH") = "", "Canonical matching must be case-insensitive");
      Assert (Args.Rejection_Message (Arg.all, "pwsh") = "", "The pwsh alias must be accepted");
      Assert (Args.Rejection_Message (Arg.all, "PWSH") = "", "Alias matching must be case-insensitive");
      Assert (not Args.Is_Set (Arg), "A fresh selector must be unset");

      Aclida_Value_Support.Add_Accepted (Arg.all, "BASH");
      Assert (Args.Is_Set (Arg), "An accepted value must set the selector");
   end Test_Selector_Accepts_Canonical_And_Alias;

   procedure Test_Selector_Rejects_Unknown_At_Parse_Time (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.46
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      Reg  : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      Arg  : constant Args.Argument_Access :=
        Registry.Create_Selector (Reg, "shell", "Shell to generate completions for", Ari.Optional);
      Info : Args.Type_Info;
   begin
      declare
         Ran : constant Captured_Run := Run_Captured (App, "completion csh");
      begin
         Assert (Ran.Code = Root.Exit_Usage_Error, "An unknown shell must be a usage error, not an exception");
         Assert
           (Has
              (Ran.Stderr, "value 'csh' is not one of the allowed values: 'bash', 'zsh', 'fish', 'powershell'/'pwsh'"),
            "The rejected value must carry the registry-derived allowed listing");
         Assert (Has (Ran.Stderr, "a similar value exists: 'zsh'"), "The did-you-mean must be preserved");
      end;

      Assert
        (Args.Rejection_Message (Arg.all, "csh") /= "", "Rejection_Message must be non-empty for an unknown value");

      Info := Args.Get_Type_Info (Arg.all);
      Assert
        (Natural (Args.Enumeration_Value_Info_Vectors.Length (Info.Values)) = 4,
         "Get_Type_Info must list the four registered built-in names");
   end Test_Selector_Rejects_Unknown_At_Parse_Time;

   procedure Test_Selector_Rejection_Message_Non_Raising (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.46
      pragma Unreferenced (T);
      Reg : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      Arg : constant Args.Argument_Access :=
        Registry.Create_Selector (Reg, "shell", "Shell to generate completions for", Ari.Optional);
      Msg : String_Type;
   begin
      Msg := To_String_Type (Args.Rejection_Message (Arg.all, "csh"));
      Assert (not Is_Empty (Msg), "The unknown value must produce a rejection message");
      Assert
        (Has (To_Latin_1 (Msg), "'powershell'/'pwsh'"),
         "The rejection message must quote the registry listing with aliases");
      Assert (Args.Rejection_Message (Arg.all, "bash") = "", "An accepted value must not be rejected");

      --  A68: the selector's conversion is total; calling it with a rejected
      --  value must not raise, and must not store anything.
      Assert
        (Aclida_Value_Support.Rejection_Message (Arg.all'Access, "csh")
         = "value 'csh' is not one of the allowed values: 'bash', 'zsh', 'fish', 'powershell'/'pwsh'",
         "a rejected value is reported as a failure outcome");
      Assert (not Args.Is_Set (Arg), "A rejected value must not be stored");
   end Test_Selector_Rejection_Message_Non_Raising;

   --  Integration sync / A84/A86: a SENSITIVE selector argument going through
   --  the A68 Rejection_Message path uses the value-free generic, keeps the
   --  span/suggestion, and redacts the value in the excerpt.
   procedure Test_Selector_Sensitive_Rejection_Masked (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.14
      pragma Unreferenced (T);
      Reg : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "app");
      Arg : constant Args.Argument_Access :=
        Registry.Create_Selector (Reg, "shell", "Shell to generate completions for", Ari.Optional);
   begin
      Args.Set_Sensitive (Arg.all, True);
      Root.Add_Argument (App, Arg);
      declare
         Run : constant Captured_Run := Run_Captured (App, "s3cr3t-shell");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "the sensitive selector rejection is a usage error: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "s3cr3t-shell") = 0,
            "the raw value must not leak via Rejection_Message: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stderr, "the value of '<shell>' is not valid") > 0,
            "the generic masked line names the positional: " & Run.Stderr);
      end;
   end Test_Selector_Sensitive_Rejection_Masked;

   procedure Test_Selector_Accepts_Registered_Backend (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.46
      pragma Unreferenced (T);
      Reg     : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      Ignored : Registry.Result_Type;
      Info    : Args.Type_Info;
      Found   : Boolean := False;
   begin
      Registry.Register (Reg.all, Toy_Ptr, Ignored);
      declare
         Arg : constant Args.Argument_Access :=
           Registry.Create_Selector (Reg, "shell", "Shell to generate completions for", Ari.Optional);
      begin

         Assert (Args.Rejection_Message (Arg.all, "toy") = "", "The registered canonical name must be accepted");
         Assert (Args.Rejection_Message (Arg.all, "T") = "", "The registered alias must be accepted");
         Assert (Args.Rejection_Message (Arg.all, "nu") /= "", "A name matching no backend must still be rejected");

         Info := Args.Get_Type_Info (Arg.all);
         Assert
           (Args.Enumeration_Value_Info_Vectors.Length (Info.Values) = 5,
            "The selector listing must gain the registered backend");
         for I in 1 .. Natural (Args.Enumeration_Value_Info_Vectors.Length (Info.Values)) loop
            if To_Latin_1
                 (To_String_Type
                    (Aclida.CLI.Arguments.Value_Of (Args.Enumeration_Value_Info_Vectors.Element (Info.Values, I))))
              = "toy"
            then
               Found := True;
            end if;
         end loop;
         Assert (Found, "The registered backend must appear in the selector's values");
      end;
   end Test_Selector_Accepts_Registered_Backend;

   ---------------------------------------------------------------------------
   --  IR acceptedValues
   ---------------------------------------------------------------------------

   procedure Test_IR_AcceptedValues_Default_Golden (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.47
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
   begin
      declare
         Ran : constant Captured_Run := Run_Captured (App, "--help");
      begin
         Assert (Ran.Code = Root.Exit_Success, "The no-op dispatch must succeed before the IR is dumped");
      end;

      declare
         Doc : constant String := Dump_Of (App);
      begin
         Assert
           (Has
              (Doc,
               """acceptedValues"": ["
               & LF
               & "              ""bash"","
               & LF
               & "              ""zsh"","
               & LF
               & "              ""fish"","
               & LF
               & "              ""powershell"""
               & LF
               & "            ],"),
            "The completion positional must carry the exact default acceptedValues array");
         Assert
           (Has (Doc, """x-aclida-allowed"": ""bash, zsh, fish, powershell/pwsh"""),
            "The default allowed description must stay byte-identical to the catalog golden");
      end;
   end Test_IR_AcceptedValues_Default_Golden;

   procedure Test_IR_AcceptedValues_Includes_Registered (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.47
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      R   : Registry.Result_Type;
      Doc : String_Type;
   begin
      R := Root.Register_Shell_Backend (App, Toy_Ptr);
      Assert (Reg_Results.Is_Success (R), "The toy backend must register before the IR is dumped");
      declare
         Ran : constant Captured_Run := Run_Captured (App, "--help");
      begin
         Assert (Ran.Code = Root.Exit_Success, "The no-op dispatch must succeed before the IR is dumped");
      end;

      Doc := To_String_Type (Dump_Of (App));
      Assert
        (Has
           (To_Latin_1 (Doc),
            """acceptedValues"": ["
            & LF
            & "              ""bash"","
            & LF
            & "              ""zsh"","
            & LF
            & "              ""fish"","
            & LF
            & "              ""powershell"","
            & LF
            & "              ""toy"""
            & LF
            & "            ],"),
         "The acceptedValues array must gain the registered name in registration order");
      Assert
        (Has
           (To_Latin_1 (Doc),
            "                {"
            & LF
            & "                  ""value"": ""toy"","
            & LF
            & "                  ""image"": ""TOY"","
            & LF
            & "                  ""aliases"": ["
            & LF
            & "                    ""t"""
            & LF
            & "                  ],"
            & LF
            & "                  ""description"": ""Toy completion script"""
            & LF
            & "                }"),
         "The registered value must carry its alias and per-value description");
      Assert
        (Has (To_Latin_1 (Doc), """x-aclida-allowed"": ""bash, zsh, fish, powershell/pwsh, toy/t"""),
         "The allowed description must append the registered name in registration order");
   end Test_IR_AcceptedValues_Includes_Registered;

   procedure Test_IR_Allowed_Description_Registry_Derived (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.47
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      R   : Registry.Result_Type;
   begin
      R := Root.Register_Shell_Backend (App, Toy_Ptr);
      Assert (Reg_Results.Is_Success (R), "The toy backend must register before the IR is dumped");
      declare
         Ran : constant Captured_Run := Run_Captured (App, "--help");
      begin
         Assert (Ran.Code = Root.Exit_Success, "The no-op dispatch must succeed before the IR is dumped");
      end;

      declare
         Doc : constant String := Dump_Of (App);
      begin
         Assert
           (Has (Doc, """x-aclida-allowed"": ""bash, zsh, fish, powershell/pwsh, toy/t"""),
            "The allowed description must be registry-derived, not catalog-only");
         Assert
           (Has (Doc, """description"": ""Toy completion script"""),
            "The per-value description must come from the registered backend");
      end;
   end Test_IR_Allowed_Description_Registry_Derived;

   ---------------------------------------------------------------------------
   --  Install through the backend
   ---------------------------------------------------------------------------

   procedure Test_Install_Uses_Backend_Path (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.48
      pragma Unreferenced (T);
      Resolved : constant Backend.Resolved_Install_Path := Toy_Ptr.Resolve_Install_Path ("myapp", "", "", "");
      From_Env : Backend.Resolved_Install_Path;
   begin
      Assert (Resolved.Status = Backend.Supported, "The toy backend must report its install as supported");
      Assert (Backend.Raw_Path (Resolved.Path) = "/toy/myapp", "The install path must come from the backend");
      From_Env := Install.Resolve_Install_Path_From_Environment (Toy_Object, "myapp");
      Assert (From_Env.Status = Backend.Supported, "The backend-agnostic resolver must delegate to the backend");
      Assert (Backend.Raw_Path (From_Env.Path) = "/toy/myapp", "The resolved path must be the backend's path");
   end Test_Install_Uses_Backend_Path;

   procedure Test_Install_Unsupported_Falls_Back (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.48
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      R   : Registry.Result_Type;
   begin
      R := Root.Register_Shell_Backend (App, Unsupported_Object'Access);
      Assert (Reg_Results.Is_Success (R), "The unsupported toy backend must register before Run");
      Assert (not Unsupported_Object.Is_Install_Supported, "It must be unsupported");

      declare
         Ran : constant Captured_Run := Run_Captured (App, "completion utoy --install");
      begin
         Assert (Ran.Code /= Root.Exit_Success, "An unsupported --install must not report success");
         Assert
           (Has (Ran.Stderr, "toy cannot be installed automatically")
            or else Has (Ran.Stdout, "toy cannot be installed automatically"),
            "The backend's unsupported message must be reported");
      end;
   end Test_Install_Unsupported_Falls_Back;

   ---------------------------------------------------------------------------
   --  Detection order and descriptors
   ---------------------------------------------------------------------------

   procedure Test_Detect_Builtins_First_Then_Registration (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.49
      pragma Unreferenced (T);
      Reg      : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      Ignored  : Registry.Result_Type;
      Both     : Detect.Shell_Detection;
      Toy_Wins : Detect.Shell_Detection;
   begin
      Registry.Register (Reg.all, Toy_Ptr, Ignored);

      Both :=
        Detect_With (Reg, Detect.Env_Binding_Array'(1 => E ("ZSH_VERSION", "5.9"), 2 => E ("TOY_VERSION", "0.5")));
      Assert (Detect.Status_Of (Both) = Detect.Detected, "A version signal must be detected");
      Assert
        (Detect.Backend_Of (Both) = Builtins.Backend (Shells.Zsh),
         "A built-in (Zsh) must win over a registered backend");

      Toy_Wins := Detect_With (Reg, Detect.Env_Binding_Array'(1 => E ("TOY_VERSION", "0.5")));
      Assert
        (Detect.Status_Of (Toy_Wins) = Detect.Detected,
         "A registered backend must be detected by its version variable");
      Assert (Detect.Backend_Of (Toy_Wins) = Toy_Ptr, "The registered backend must be returned");
   end Test_Detect_Builtins_First_Then_Registration;

   procedure Test_Detect_Custom_Backend_Probes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.49
      pragma Unreferenced (T);
      Reg        : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      Ignored    : Registry.Result_Type;
      By_Version : Detect.Shell_Detection;
      By_Hint    : Detect.Shell_Detection;
      By_Suffix  : Detect.Shell_Detection;
   begin
      Registry.Register (Reg.all, Toy_Ptr, Ignored);

      By_Version := Detect_With (Reg, Detect.Env_Binding_Array'(1 => E ("TOY_VERSION", "0.5")));
      By_Hint := Detect_With (Reg, Detect.Env_Binding_Array'(1 => E ("TOY_HINT", "1")));
      By_Suffix := Detect_With (Reg, Detect.Env_Binding_Array'(1 => E ("SHELL", "/usr/bin/toy")));

      Assert
        (Detect.Status_Of (By_Version) = Detect.Detected and then Detect.Backend_Of (By_Version) = Toy_Ptr,
         "Version probe");
      Assert
        (Detect.Status_Of (By_Hint) = Detect.Detected and then Detect.Backend_Of (By_Hint) = Toy_Ptr, "Hint probe");
      Assert
        (Detect.Status_Of (By_Suffix) = Detect.Detected and then Detect.Backend_Of (By_Suffix) = Toy_Ptr,
         "SHELL suffix probe");
   end Test_Detect_Custom_Backend_Probes;

   procedure Test_Detect_Unsupported_Version (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.49
      pragma Unreferenced (T);
      Reg     : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      Ignored : Registry.Result_Type;
      Result  : Detect.Shell_Detection;
   begin
      Registry.Register (Reg.all, Toy_Ptr, Ignored);

      Result := Detect_With (Reg, Detect.Env_Binding_Array'(1 => E ("TOY_VERSION", "0.0")));
      Assert
        (Detect.Status_Of (Result) = Detect.Unsupported_Version, "A version below the minimum must be unsupported");
      Assert (Detect.Backend_Of (Result) = Toy_Ptr, "The identified backend must still be reported");
   end Test_Detect_Unsupported_Version;

   ---------------------------------------------------------------------------
   --  Built-in byte-identity
   ---------------------------------------------------------------------------

   procedure Test_Builtin_Scripts_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.41
      pragma Unreferenced (T);
   begin
      for K in Shells.Shell_Kind loop
         Assert
           (Shells.Generate_Script (K, "myapp") = Builtins.Backend (K).Generate_Script ("myapp"),
            "The backend instance's script must stay byte-identical to the catalog generator");
      end loop;
   end Test_Builtin_Scripts_Byte_Identical;

   procedure Test_Builtin_Format_Output_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.41
      pragma Unreferenced (T);
      Result : constant Completion.Completion_Result := Completion.Single_Result ("alpha", "Alpha item");
   begin
      for K in Shells.Shell_Kind loop
         Assert
           (Shells.Format_Output (K, Result) = Builtins.Backend (K).Format_Output (Result),
            "The backend instance's formatted output must stay byte-identical");
      end loop;
   end Test_Builtin_Format_Output_Byte_Identical;

   procedure Test_Builtin_Install_Paths_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.41
      pragma Unreferenced (T);
      Catalog  : Backend.Resolved_Install_Path;
      Instance : Backend.Resolved_Install_Path;
   begin
      for K in Shells.Shell_Kind loop
         Catalog := Install.Resolve_Install_Path (K, "myapp", "/home/u", "/xdg/data", "/xdg/config");
         Instance := Builtins.Backend (K).Resolve_Install_Path ("myapp", "/home/u", "/xdg/data", "/xdg/config");
         Assert (Catalog.Status = Instance.Status, "The install status must stay byte-identical");
         Assert
           (Backend.Raw_Path (Catalog.Path) = Backend.Raw_Path (Instance.Path),
            "The install path must stay byte-identical");
      end loop;
   end Test_Builtin_Install_Paths_Byte_Identical;

   procedure Test_Builtin_Listing_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.41
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := Root.New_Root_Command ("app", "Demo");
      Kinds : constant array (1 .. 4) of Shells.Shell_Kind := [Shells.Bash, Shells.Zsh, Shells.Fish, Shells.Powershell];
      Acc   : String_Type := Empty_String;
   begin
      Assert (Root.Shell_Backend_Count (App) = 4, "The default registry must list exactly the four built-ins");
      for I in Kinds'Range loop
         Assert
           (Root.Shell_Backend_At (App, I).Name = Shells.Kind_Name (Kinds (I)),
            "The default registry order must match the built-in catalog order");
         if I /= Kinds'First then
            Acc := Acc & To_String_Type (", ");
         end if;
         Acc := Acc & Root.Shell_Backend_At (App, I).Name;
      end loop;
      Assert
        (Acc = To_String_Type (Shells.Supported_Shell_Names),
         "The registry listing must stay byte-identical to the catalog listing");
   end Test_Builtin_Listing_Byte_Identical;

   procedure Test_Builtin_Detection_Byte_Identical (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.41
      pragma Unreferenced (T);
      Reg       : constant Registry.Shell_Backend_Registry_Access := Builtin_Registry;
      Ignored   : Registry.Result_Type;
      Bindings  : Detect.Env_Binding_Array (1 .. 1);
      Detection : Detect.Shell_Detection;
   begin

      for K in Shells.Shell_Kind loop
         if Natural (Aclida.Containers.String_Vectors.Length (Shells.Version_Env_Vars (K))) > 0 then
            Bindings (1) := E (Aclida.Containers.String_Vectors.Element (Shells.Version_Env_Vars (K), 1), "5.9");
         elsif Natural (Aclida.Containers.String_Vectors.Length (Shells.Edition_Env_Vars (K))) > 0 then
            Bindings (1) := E (Aclida.Containers.String_Vectors.Element (Shells.Edition_Env_Vars (K), 1), "Core");
         else
            Bindings (1) := E ("ACLIDA_NONE", "");
         end if;

         Detection := Detect_With (Reg, Bindings);
         Assert
           (Detect.Status_Of (Detection) = Detect.Detected,
            "The catalog probe must still identify " & (Shells.Kind_Name (K)));
         Assert
           (Detect.Backend_Of (Detection) = Builtins.Backend (K),
            "The detected backend must be the byte-identical catalog instance");
      end loop;
   end Test_Builtin_Detection_Byte_Identical;

   ---------------------------------------------------------------------------
   --  Version gate edges and convenience totals
   ---------------------------------------------------------------------------

   procedure Test_Version_Gate_Edges (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.32
      pragma Unreferenced (T);

      function Meets (Minimum : Aclida.UTF_8.UTF_8_String; Version : Aclida.UTF_8.UTF_8_String) return Boolean
      is (Backend.Version_Meets_Minimum (Minimum, Version));
   begin
      --  Empty minimum / empty version / unparseable inputs cannot reject.
      Assert (Meets ("", "1.0"), "An empty minimum must accept any version");
      Assert (Meets ("1.0", ""), "An empty version must be accepted");
      Assert (Meets ("abc", "1.0"), "A minimum without a leading digit must not reject");
      Assert (Meets ("1.0", "abc"), "A version without a leading digit must not reject");

      --  Ordering on major and minor.
      Assert (Meets ("1.0", "2.0"), "A greater major must meet the minimum");
      Assert (not Meets ("2.0", "1.0"), "A lower major must not meet the minimum");
      Assert (Meets ("1.0", "1.5"), "An equal major with a greater minor must meet the minimum");
      Assert (not Meets ("1.5", "1.0"), "An equal major with a lower minor must not meet the minimum");

      --  Decorated, multi-component and saturation-cap inputs stay total.
      Assert (Meets ("0.1", "v0.2"), "A decorated version must parse from its first digit");
      Assert (Meets ("0.1", "3.7.1"), "A three-component version must compare on major.minor");
      Assert (Meets ("0.1", "5"), "A major-only version must parse");
      Assert (Meets ("0.1", "5x"), "A major followed by decoration must parse");
      Assert (Meets ("0.1", "10001"), "The major saturation cap must keep the comparison total");
      Assert (Meets ("0.1", "1.10001"), "The minor saturation cap must keep the comparison total");
   end Test_Version_Gate_Edges;

   procedure Test_Default_Aliases_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.32
      pragma Unreferenced (T);
      Naked : constant Backend.Shell_Backend_Access := Naked_Object'Access;
   begin
      Assert
        (Natural (Aclida.Containers.String_Vectors.Length (Naked.Aliases)) = 0,
         "A backend declaring no alias must inherit an empty alias array");
      Assert (Matches (Naked, "naked"), "The default Matches_Name must accept the canonical name");
      Assert (not Matches (Naked, "other"), "The default Matches_Name must reject a different name");
   end Test_Default_Aliases_Empty;

   procedure Test_Backend_Developer_Data_Within_Bounds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.51
      pragma Unreferenced (T);

      procedure Check (B : Backend.Shell_Backend_Access) is
      begin
         Assert
           (Length (To_String_Type (B.Name)) <= Backend.Max_Name_Length, "A name must stay within Max_Name_Length");
         Assert
           (Length (To_String_Type (B.Display_Name)) <= Backend.Max_Name_Length,
            "A display name must stay within Max_Name_Length");
         Assert
           (Length (To_String_Type (B.Usage_Example ("myapp"))) <= Backend.Max_Text_Length,
            "A usage example must stay within Max_Text_Length");
         for Position in 1 .. Natural (Aclida.Containers.String_Vectors.Length (B.Aliases)) loop
            Assert
              (Length (To_String_Type (Aclida.Containers.String_Vectors.Element (B.Aliases, Position)))
               <= Backend.Max_Name_Length,
               "An alias must stay within Max_Name_Length");
         end loop;
      end Check;
   begin
      for K in Shells.Shell_Kind loop
         Check (Builtins.Backend (K));
      end loop;
      Check (Toy_Ptr);
   end Test_Backend_Developer_Data_Within_Bounds;

   procedure Test_Backend_Primitive_Defaults (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.32
      pragma Unreferenced (T);
      Plain : constant Backend.Shell_Backend_Access := Defaults_Object'Access;
   begin
      Assert (Is_Empty (To_String_Type (Plain.Name)), "The default Name is empty");
      Assert (Is_Empty (To_String_Type (Plain.Display_Name)), "The default Display_Name is empty");
      Assert (Is_Empty (To_String_Type (Plain.Usage_Example ("myapp"))), "The default Usage_Example is empty");
      Assert (Natural (Aclida.Containers.String_Vectors.Length (Plain.Aliases)) = 0, "The default Aliases is empty");
      Assert
        (Natural (Aclida.Containers.String_Vectors.Length (Plain.Version_Env_Vars)) = 0,
         "The default Version_Env_Vars is empty");
      Assert
        (Natural (Aclida.Containers.String_Vectors.Length (Plain.Edition_Env_Vars)) = 0,
         "The default Edition_Env_Vars is empty");
      Assert
        (Natural (Aclida.Containers.String_Vectors.Length (Plain.Hint_Env_Vars)) = 0,
         "The default Hint_Env_Vars is empty");
      Assert
        (Natural (Aclida.Containers.String_Vectors.Length (Plain.Shell_Name_Suffixes)) = 0,
         "The default Shell_Name_Suffixes is empty");
      Assert
        ((Install_Text (Plain, "myapp")) = "To enable  completions for myapp:" & ASCII.LF & "  ",
         "The default install instructions are the header around the empty display name and example");
   end Test_Backend_Primitive_Defaults;

   procedure Test_Register_Empty_Name_Fails (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.53
      pragma Unreferenced (T);
      Reg : constant Registry.Shell_Backend_Registry_Access := new Registry.Shell_Backend_Registry;
      R   : Registry.Result_Type;
   begin
      Registry.Register (Reg.all, Defaults_Object'Access, R);
      Assert (Reg_Results.Is_Failure (R), "A backend with the empty default name must be rejected");
      Registry.Register (Reg.all, Empty_Alias_Object'Access, R);
      Assert (Reg_Results.Is_Failure (R), "A backend with an empty alias must be rejected");
      Assert (Registry.Length (Reg.all) = 0, "A rejected registration must leave the registry unchanged");
   end Test_Register_Empty_Name_Fails;

   procedure Test_Register_Over_Capacity_Fails (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.52
      pragma Unreferenced (T);
      Reg : constant Registry.Shell_Backend_Registry_Access := new Registry.Shell_Backend_Registry;
      R   : Registry.Result_Type;
   begin
      for Index in 1 .. Registry.Max_Registered_Backends loop
         Registry.Register (Reg.all, Capacity_Objects (Index)'Access, R);
         Assert (Reg_Results.Is_Success (R), "A registration within the capacity must succeed");
      end loop;
      Assert (Registry.Length (Reg.all) = Registry.Max_Registered_Backends, "The registry must be full");

      Registry.Register (Reg.all, Capacity_Objects (Registry.Max_Registered_Backends + 1)'Access, R);
      Assert (Reg_Results.Is_Failure (R), "A registration past the capacity must fail");
      Assert
        (Registry.Length (Reg.all) = Registry.Max_Registered_Backends,
         "A rejected registration must leave the registry unchanged");
   end Test_Register_Over_Capacity_Fails;

   ---------------------------------------------------------------------------
   --  Built-in delegation
   ---------------------------------------------------------------------------

   procedure Test_Builtin_Delegation_Primitives (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.41
      pragma Unreferenced (T);
   begin
      for K in Shells.Shell_Kind loop
         Assert
           (Builtins.Backend (K).Display_Name = Shells.Kind_Display_Name (K),
            "The built-in display name must delegate to the catalog");
         Assert
           (Builtins.Backend (K).Usage_Example ("myapp") = Shells.Kind_Usage_Example (K, "myapp"),
            "The built-in usage example must delegate to the catalog");
         Assert
           (Builtins.Backend (K).Minimum_Version = Shells.Minimum_Version (K),
            "The built-in minimum version must delegate to the catalog");
         Assert
           (Install_Text (Builtins.Backend (K), "myapp") = Shells.Generate_Install_Instructions (K, "myapp"),
            "The built-in install instructions must delegate to the catalog");
         Assert
           (Builtins.Backend (K).Unsupported_Message ("myapp") = Install.Unsupported_Message (K, "myapp"),
            "The built-in unsupported message must delegate to the catalog");
      end loop;
      Assert (Builtins.Backend (Shells.Bash).Detection_Priority = 2, "Bash priority is 2");
      Assert (Builtins.Backend (Shells.Zsh).Detection_Priority = 1, "Zsh priority is 1");
      Assert (Builtins.Backend (Shells.Fish).Detection_Priority = 3, "Fish priority is 3");
      Assert (Builtins.Backend (Shells.Powershell).Detection_Priority = 4, "PowerShell priority is 4");
      Assert
        (not Is_Empty (To_String_Type (Builtins.Backend (Shells.Powershell).Unsupported_Message ("myapp"))),
         "PowerShell must explain why automatic installation is unsupported");
   end Test_Builtin_Delegation_Primitives;

   ---------------------------------------------------------------------------
   --  Selector per-value details fallback
   ---------------------------------------------------------------------------

   procedure Test_Selector_Detailed_Values_Empty_Descriptions (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.47
      pragma Unreferenced (T);
      Reg     : constant Registry.Shell_Backend_Registry_Access := new Registry.Shell_Backend_Registry;
      Ignored : Registry.Result_Type;
      Arg     : constant Args.Argument_Access := Registry.Create_Selector (Reg, "shell", "", Ari.Optional);
      Details : Args.Allowed_Value_Details;
   begin
      Registry.Register (Reg.all, Silent_Object'Access, Ignored);
      Details := Args.Get_Allowed_Values_Detailed (Arg.all);
      Assert
        (Args.Allowed_Value_Detail_Vectors.Length (Details) = 0,
         "No registered backend declares a description, so the detailed list must stay empty");
   end Test_Selector_Detailed_Values_Empty_Descriptions;

   procedure Test_Octet_Helpers_Through_Public_Api (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: exercises the ASCII octet helpers (white-space trimming, upper-casing) and the empty raw install
      --  path through their public callers; no clause states these helpers
      pragma Unreferenced (T);
      Reg           : constant Registry.Shell_Backend_Registry_Access := new Registry.Shell_Backend_Registry;
      Ignored       : Registry.Result_Type;
      Arg           : constant Args.Argument_Access := Registry.Create_Selector (Reg, "shell", "", Ari.Optional);
      No_Path       : Backend.Raw_Install_Path;
      White         : constant String :=
        [1 => ' ', 2 => Character'Val (9), 3 => Character'Val (10), 4 => Character'Val (13)];
      Info          : Args.Type_Info;
      Numbered_Seen : Boolean := False;
      Toy_Seen      : Boolean := False;
   begin
      --  Leading and trailing white space is ignored by the version gate; a version of white space only is empty.
      Assert (Version_Ok (Toy_Ptr, (White & "0.1")), "leading white space must be ignored");
      Assert (Version_Ok (Toy_Ptr, ("0.1" & White)), "trailing white space must be ignored");
      Assert (not Version_Ok (Toy_Ptr, (White & "0.0" & White)), "a padded lower version must still be rejected");
      Assert (Version_Ok (Toy_Ptr, White), "a version of white space only must count as no version");
      Assert (Version_Ok (Toy_Ptr, " "), "a single space must count as no version");
      Assert (Version_Ok (Toy_Ptr, "x"), "a single non-white octet must be kept");

      --  A path that holds no octets reads back as the empty string.
      Assert (Backend.Raw_Path (No_Path) = "", "the empty raw install path must read back empty");

      --  Upper-casing maps the letters of each registered name and keeps the digit and the blank of "numbered 1".
      Registry.Register (Reg.all, Capacity_Objects (1)'Access, Ignored);
      Assert (Reg_Results.Is_Success (Ignored), "registering numbered 1 must succeed");
      Registry.Register (Reg.all, Toy_Ptr, Ignored);
      Assert (Reg_Results.Is_Success (Ignored), "registering toy must succeed");

      Info := Args.Get_Type_Info (Arg.all);
      Assert (Info.Kind = Args.Kind_Enumeration, "the selector must describe an enumeration");
      for Position in 1 .. Natural (Args.Enumeration_Value_Info_Vectors.Length (Info.Values)) loop
         declare
            Entry_Info : constant Args.Enumeration_Value_Info :=
              Args.Enumeration_Value_Info_Vectors.Element (Info.Values, Position);
         begin
            if Args.Value_Of (Entry_Info) = "numbered 1" then
               Numbered_Seen := True;
               Assert
                 (Args.Image_Of (Entry_Info) = "NUMBERED 1",
                  "the image of numbered 1 must be NUMBERED 1, not " & Args.Image_Of (Entry_Info));
            elsif Args.Value_Of (Entry_Info) = "toy" then
               Toy_Seen := True;
               Assert
                 (Args.Image_Of (Entry_Info) = "TOY",
                  "the image of toy must be TOY, not " & Args.Image_Of (Entry_Info));
            end if;
         end;
      end loop;
      Assert (Numbered_Seen, "numbered 1 must appear among the selector values");
      Assert (Toy_Seen, "toy must appear among the selector values");
   end Test_Octet_Helpers_Through_Public_Api;

   ---------------------------------------------------------------------------
   --  Environment-driven install resolution
   ---------------------------------------------------------------------------

   procedure Test_Install_Env_Resolution_And_Reload (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.48
      pragma Unreferenced (T);
      Resolved : Backend.Resolved_Install_Path;
      From_Env : Backend.Resolved_Install_Path;
   begin
      --  Kind-based resolver with every XDG variable set.
      Set_Env ("HOME", "/home/kind");
      Set_Env ("XDG_DATA_HOME", "/xdg/data");
      Set_Env ("XDG_CONFIG_HOME", "/xdg/config");
      Resolved := Install.Resolve_Install_Path_From_Environment (Shells.Bash, "myapp");
      Assert (Resolved.Status = Backend.Supported, "Bash must resolve a supported path");
      Assert
        (Backend.Raw_Path (Resolved.Path) = "/xdg/data/bash-completion/completions/myapp",
         "The kind resolver must use XDG_DATA_HOME when set");

      --  Kind-based resolver with every variable absent.
      Clear_Env ("HOME");
      Clear_Env ("XDG_DATA_HOME");
      Clear_Env ("XDG_CONFIG_HOME");
      Resolved := Install.Resolve_Install_Path_From_Environment (Shells.Bash, "myapp");
      Assert (Resolved.Status = Backend.Undeterminable, "Bash without any base directory is undeterminable");

      --  Backend-agnostic resolver: HOME absent, XDG_DATA_HOME present.
      Set_Env ("XDG_DATA_HOME", "/xdg/data2");
      From_Env := Install.Resolve_Install_Path_From_Environment (Toy_Object, "myapp");
      Assert (Backend.Raw_Path (From_Env.Path) = "/toy/myapp", "The backend resolver must delegate to the backend");

      --  PowerShell has no follow-up action after an install.
      Assert (Is_Empty (To_String_Type (Install.Reload_Hint (Shells.Powershell))), "PowerShell has no reload hint");
   end Test_Install_Env_Resolution_And_Reload;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Shell_Backend_Test_Case));
      return Result;
   end Suite;

   procedure Test_Non_ASCII_Text_Through_Every_Backend (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
      --  U+00E9 in UTF-8: the name, the value and the description carry it.
      Acute  : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      App    : constant Aclida.UTF_8.UTF_8_String := "app" & Acute;
      Result : Completion.Completion_Result := Completion.Empty_Result;
   begin
      Completion.Append (Result, "v" & Acute & ":x", "d" & Acute);
      for K in Shells.Shell_Kind loop
         declare
            Script  : constant String := Shells.Generate_Script (K, App);
            Install : constant String := Shells.Generate_Install_Instructions (K, App);
            Output  : constant String := Shells.Format_Output (K, Result);
         begin
            Assert (Has (Script, App), "Generate_Script must carry the non-ASCII name verbatim");
            Assert (Has (Install, App), "Generate_Install_Instructions must carry the non-ASCII name verbatim");
            Assert (Has (Output, "v" & Acute), "Format_Output must carry the non-ASCII value verbatim");
            --  Bash emits the values only: no description line.
            if K /= Shells.Bash then
               Assert (Has (Output, "d" & Acute), "Format_Output must carry the non-ASCII description verbatim");
            end if;
         end;
      end loop;
      Assert
        (Shells.Format_Output (Shells.Bash, Result) = "0" & ASCII.LF & "v" & Acute & ":x" & ASCII.LF,
         "Bash output must be the directive then the value, byte for byte");
   end Test_Non_ASCII_Text_Through_Every_Backend;

   procedure Test_Install_Env_Raw_Octets_Kept (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.48
      pragma Unreferenced (T);
      --  Not UTF-8: a HOME value is raw octets (ADR-0045, A5) and must reach the path unchanged.
      Raw      : constant String := Character'Val (16#FF#) & "/home";
      Resolved : Install.Resolved_Install_Path;
   begin
      Resolved := Install.Resolve_Install_Path (Shells.Bash, "myapp", Raw, "", "");
      Assert (Resolved.Status = Backend.Supported, "Bash install must resolve from HOME");
      Assert
        (Backend.Raw_Path (Resolved.Path) = Raw & "/.local/share/bash-completion/completions/myapp",
         "the HOME octets must reach the Bash path unchanged");
      Resolved := Install.Resolve_Install_Path (Shells.Zsh, "myapp", Raw, "", "");
      Assert
        (Backend.Raw_Path (Resolved.Path) = Raw & "/.zfunc/_myapp",
         "the HOME octets must reach the Zsh path unchanged");
   end Test_Install_Env_Raw_Octets_Kept;

   procedure Test_Detect_Version_Text_Kept (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.49
      pragma Unreferenced (T);
      --  A U+FFFD in front of a parsable version: the version text is kept as it is.
      Raw      : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#) & "5.2";
      Detected : constant Detect.Shell_Detection := Detect_With (Builtin_Registry, [E ("BASH_VERSION", Raw)]);
   begin
      Assert (Detect.Status_Of (Detected) = Detect.Detected, "a BASH_VERSION signal must detect Bash");
      Assert (Detect.Version_Of (Detected) = Raw, "the version text must reach the detection unchanged");
   end Test_Detect_Version_Text_Kept;

   --  The live path (the process environment, not an injected binding) hands the repaired text to the detection
   --  (U+FFFD for each ill-formed octet; A-U5e-15).
   procedure Test_Detect_Live_Version_Repaired (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.49
      pragma Unreferenced (T);
      Raw      : constant String := "5.2" & Character'Val (16#FF#);
      Repaired : constant String := "5.2" & Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#);
   begin
      Clear_Shell_Probes;
      Set_Env ("BASH_VERSION", Raw);
      declare
         Found : constant Detect.Shell_Detection := Detect.Detect_Shell (Builtin_Registry);
      begin
         Assert (Detect.Status_Of (Found) = Detect.Detected, "a BASH_VERSION in the environment must detect Bash");
         Assert (Detect.Version_Of (Found) = Repaired, "the live version must reach the detection repaired");
      end;
      Restore_Env;
   end Test_Detect_Live_Version_Repaired;

   --  The version gate reads the repaired text: "5.9" + FF is Bash 5.9 (supported), "4.0" + FF is below the minimum.
   procedure Test_Detect_Live_Version_Gate_Repaired (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.30
      pragma Unreferenced (T);
   begin
      Clear_Shell_Probes;
      Set_Env ("BASH_VERSION", "5.9" & Character'Val (16#FF#));
      declare
         Found : constant Detect.Shell_Detection := Detect.Detect_Shell (Builtin_Registry);
      begin
         Assert (Detect.Status_Of (Found) = Detect.Detected, "5.9 + FF must pass the gate once repaired");
         Assert
           (Detect.Version_Of (Found)
            = "5.9" & Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#),
            "the gate version is the repaired text");
      end;
      Set_Env ("BASH_VERSION", "4.0" & Character'Val (16#FF#));
      declare
         Found : constant Detect.Shell_Detection := Detect.Detect_Shell (Builtin_Registry);
      begin
         Assert
           (Detect.Status_Of (Found) = Detect.Unsupported_Version,
            "4.0 + FF must stay below the minimum once repaired");
      end;
      Restore_Env;
   end Test_Detect_Live_Version_Gate_Repaired;

   procedure Test_Env_Binding_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.49
      pragma Unreferenced (T);
      Accented   : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Ill_Formed : constant String := Character'Val (16#FF#) & "x" & Character'Val (16#C3#);
      Repaired   : constant Aclida.UTF_8.UTF_8_String := Aclida.UTF_8.Substitution.To_Well_Formed (Ill_Formed);
      Whole      : constant Detect.Env_Binding := Detect.Make_Env_Binding (Accented, Repaired);
      Empty      : constant Detect.Env_Binding := Detect.Make_Env_Binding ("NAME", "");
   begin
      Assert (Detect.Name_Of (Whole) = Accented, "the non-ASCII name must come back unchanged");
      Assert (Detect.Value_Of (Whole) = Repaired, "the repaired value must come back unchanged");
      Assert
        (Detect.Value_Of (Whole)
         = Character'Val (16#EF#)
           & Character'Val (16#BF#)
           & Character'Val (16#BD#)
           & 'x'
           & Character'Val (16#EF#)
           & Character'Val (16#BF#)
           & Character'Val (16#BD#),
         "both ill-formed octets read back as U+FFFD around the x");
      Assert
        (Detect.Name_Of (Empty) = "NAME" and then Detect.Value_Of (Empty) = "", "an empty value is the empty text");
   end Test_Env_Binding_Round_Trip;

end Aclida_Shell_Backend_Tests;
