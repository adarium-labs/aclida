-------------------------------------------------------------------------------
--  Custom Shell Handler - Toy Nushell-like completion backend (body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Characters.Latin_1;
with Ada.Text_IO;

package body Custom_Shell_Handler is

   package IO renames Ada.Text_IO;

   Tab      : constant String_Type := To_String_Type ([1 => Ada.Characters.Latin_1.HT]);
   New_Line : constant String_Type := To_String_Type ([1 => Ada.Characters.Latin_1.LF]);

   ---------------------------------------------------------------------------
   --  Identity
   ---------------------------------------------------------------------------

   overriding
   function Name (Self : Nu_Backend) return String_Type is
      pragma Unreferenced (Self);
   begin
      return To_String_Type ("nu");
   end Name;

   overriding
   function Display_Name (Self : Nu_Backend) return String_Type is
      pragma Unreferenced (Self);
   begin
      return To_String_Type ("Nushell");
   end Display_Name;

   overriding
   function Description (Self : Nu_Backend) return String_Type is
      pragma Unreferenced (Self);
   begin
      return To_String_Type ("Nushell completion script");
   end Description;

   overriding
   function Usage_Example (Self : Nu_Backend; App_Name : String_Type) return String_Type is
      pragma Unreferenced (Self);
   begin
      return To_String_Type ("source <(") & App_Name & To_String_Type (" completion nu)");
   end Usage_Example;

   overriding
   function Aliases (Self : Nu_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return [1 => To_String_Type ("nushell")];
   end Aliases;

   ---------------------------------------------------------------------------
   --  Version gate
   ---------------------------------------------------------------------------

   overriding
   function Minimum_Version (Self : Nu_Backend) return String_Type is
      pragma Unreferenced (Self);
   begin
      return To_String_Type ("0.90");
   end Minimum_Version;

   ---------------------------------------------------------------------------
   --  Generation and formatting
   ---------------------------------------------------------------------------

   overriding
   function Generate_Script (Self : Nu_Backend; App_Name : String_Type) return String_Type is
      pragma Unreferenced (Self);
   begin
      return To_String_Type ("# Nushell completion for ") & App_Name;
   end Generate_Script;

   overriding
   function Format_Output (Self : Nu_Backend; Result : Completion.Completion_Result) return String_Type is
      pragma Unreferenced (Self);
      Output : String_Type := Empty_String;
   begin
      for Index in 1 .. Completion.Item_Count (Result) loop
         declare
            Item : constant Completion.Completion_Item :=
              Completion.Completion_Item_Vectors.Element (Result.Items, Index);
         begin
            Output := Output & Item.Value;
            if not Is_Empty (Item.Description) then
               Output := Output & Tab & Item.Description;
            end if;
            Output := Output & New_Line;
         end;
      end loop;
      return Output;
   end Format_Output;

   ---------------------------------------------------------------------------
   --  Detection descriptors
   ---------------------------------------------------------------------------

   overriding
   function Version_Env_Vars (Self : Nu_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return [1 => To_String_Type ("NU_VERSION")];
   end Version_Env_Vars;

   overriding
   function Edition_Env_Vars (Self : Nu_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return [1 .. 0 => Empty_String];
   end Edition_Env_Vars;

   overriding
   function Hint_Env_Vars (Self : Nu_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return [1 .. 0 => Empty_String];
   end Hint_Env_Vars;

   overriding
   function Shell_Name_Suffixes (Self : Nu_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return [1 => To_String_Type ("nu")];
   end Shell_Name_Suffixes;

   overriding
   function Detection_Priority (Self : Nu_Backend) return Natural is
      pragma Unreferenced (Self);
   begin
      return 100;
   end Detection_Priority;

   ---------------------------------------------------------------------------
   --  Installation
   ---------------------------------------------------------------------------

   overriding
   function Is_Install_Supported (Self : Nu_Backend) return Boolean is
      pragma Unreferenced (Self);
   begin
      return True;
   end Is_Install_Supported;

   overriding
   function Resolve_Install_Path
     (Self            : Nu_Backend;
      App_Name        : String_Type;
      Home            : String_Type;
      XDG_Data_Home   : String_Type;
      XDG_Config_Home : String_Type) return Backend.Resolved_Install_Path
   is
      pragma Unreferenced (Self, XDG_Data_Home);
      Base : constant String_Type :=
        (if not Is_Empty (XDG_Config_Home)
         then XDG_Config_Home
         elsif not Is_Empty (Home)
         then Home & To_String_Type ("/.config")
         else Empty_String);
   begin
      if Is_Empty (Base) then
         return (Status => Backend.Undeterminable, Path => Empty_String);
      end if;
      return
        (Status => Backend.Supported,
         Path   => Base & To_String_Type ("/nushell/completions/") & App_Name & To_String_Type (".nu"));
   end Resolve_Install_Path;

   overriding
   function Reload_Hint (Self : Nu_Backend) return String_Type is
      pragma Unreferenced (Self);
   begin
      return To_String_Type ("Restart nu");
   end Reload_Hint;

   ---------------------------------------------------------------------------
   --  Root handler
   ---------------------------------------------------------------------------

   procedure Handle_Root (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("custom_shell: the 'nu' backend (alias 'nushell') is registered");
      IO.Put_Line ("Try:");
      IO.Put_Line ("  custom_shell completion            # list the registered backends");
      IO.Put_Line ("  custom_shell completion nu         # the custom backend's script");
      IO.Put_Line ("  custom_shell completion nushell    # the alias");
      IO.Put_Line ("  custom_shell completion nu --install");
   end Handle_Root;

end Custom_Shell_Handler;
