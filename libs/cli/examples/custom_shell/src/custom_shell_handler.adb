-------------------------------------------------------------------------------
--  Custom Shell Handler - Toy Nushell-like completion backend (body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Characters.Latin_1;
with Aclida.Containers.String_Vectors;
with Ada.Text_IO;

package body Custom_Shell_Handler is

   --  Shell-name lists are String_Vectors (the backend contract type): none, or one name.
   function No_Names return Aclida.CLI.Completion.Shells.Shell_Name_Array
   is (Aclida.Containers.String_Vectors.Empty_Vector (0));

   function One_Name (Name : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Completion.Shells.Shell_Name_Array is
      Result : Aclida.CLI.Completion.Shells.Shell_Name_Array := Aclida.Containers.String_Vectors.Empty_Vector (1);
   begin
      Aclida.Containers.String_Vectors.Append (Result, Name);
      return Result;
   end One_Name;

   package IO renames Ada.Text_IO;

   Tab      : constant String := [1 => Ada.Characters.Latin_1.HT];
   New_Line : constant String := [1 => Ada.Characters.Latin_1.LF];

   ---------------------------------------------------------------------------
   --  Identity
   ---------------------------------------------------------------------------

   overriding
   function Name (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return ("nu");
   end Name;

   overriding
   function Display_Name (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return ("Nushell");
   end Display_Name;

   overriding
   function Description (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return ("Nushell completion script");
   end Description;

   overriding
   function Usage_Example (Self : Nu_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "source <(" & App_Name & " completion nu)";
   end Usage_Example;

   overriding
   function Aliases (Self : Nu_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return One_Name ("nushell");
   end Aliases;

   ---------------------------------------------------------------------------
   --  Version gate
   ---------------------------------------------------------------------------

   overriding
   function Minimum_Version (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return ("0.90");
   end Minimum_Version;

   ---------------------------------------------------------------------------
   --  Generation and formatting
   ---------------------------------------------------------------------------

   overriding
   function Generate_Script (Self : Nu_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      pragma Unreferenced (Self);
   begin
      return ("# Nushell completion for ") & App_Name;
   end Generate_Script;

   overriding
   function Format_Output (Self : Nu_Backend; Result : Completion.Completion_Result) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
      Count : constant Natural := Completion.Item_Count (Result);

      --  One line per item: the value, then a tab and the description when there is one.
      function Line_Of (Index : Positive) return String is
         Item : constant Completion.Completion_Item := Completion.Completion_Item_Vectors.Element (Result.Items, Index);
      begin
         return
           Completion.Value_Of (Item)
           & (if Completion.Description_Of (Item)'Length > 0 then Tab & Completion.Description_Of (Item) else "")
           & New_Line;
      end Line_Of;

      --  The size is computed first: a String result cannot be reassigned, so the output is filled in
      --  place, line after line, without a recursion per item.
      Total : Natural := 0;
   begin
      for Index in 1 .. Count loop
         Total := Total + Line_Of (Index)'Length;
      end loop;

      declare
         Text : String (1 .. Total);
         Pos  : Natural := 0;
      begin
         for Index in 1 .. Count loop
            declare
               Line : constant String := Line_Of (Index);
            begin
               Text (Pos + 1 .. Pos + Line'Length) := Line;
               Pos := Pos + Line'Length;
            end;
         end loop;
         return Text;
      end;
   end Format_Output;

   ---------------------------------------------------------------------------
   --  Detection descriptors
   ---------------------------------------------------------------------------

   overriding
   function Version_Env_Vars (Self : Nu_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return One_Name ("NU_VERSION");
   end Version_Env_Vars;

   overriding
   function Edition_Env_Vars (Self : Nu_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return No_Names;
   end Edition_Env_Vars;

   overriding
   function Hint_Env_Vars (Self : Nu_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return No_Names;
   end Hint_Env_Vars;

   overriding
   function Shell_Name_Suffixes (Self : Nu_Backend) return Shells.Shell_Name_Array is
      pragma Unreferenced (Self);
   begin
      return One_Name ("nu");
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
      App_Name        : Aclida.UTF_8.UTF_8_String;
      Home            : String;
      XDG_Data_Home   : String;
      XDG_Config_Home : String) return Backend.Resolved_Install_Path
   is
      pragma Unreferenced (Self, XDG_Data_Home);
      Base : constant String :=
        (if XDG_Config_Home'Length > 0 then XDG_Config_Home elsif Home'Length > 0 then Home & "/.config" else "");
   begin
      if Base'Length = 0 then
         return (Status => Backend.Undeterminable, Path => Backend.Make_Raw_Install_Path (""));
      end if;
      return
        (Status => Backend.Supported,
         Path   => Backend.Make_Raw_Install_Path (Base & "/nushell/completions/" & App_Name & ".nu"));
   end Resolve_Install_Path;

   overriding
   function Reload_Hint (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return ("Restart nu");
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
