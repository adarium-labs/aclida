-------------------------------------------------------------------------------
--  Aclida_Integration_Support - In-process integration helpers (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8.Substitution;
with Ada.Containers.Indefinite_Vectors;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with GNAT.OS_Lib;

with String_Types; use String_Types;

with Aclida.Terminal;

package body Aclida_Integration_Support is

   package Term renames Aclida.Terminal;
   package Env renames Ada.Environment_Variables;

   ---------------------------------------------------------------------------
   --  Captured runs
   ---------------------------------------------------------------------------

   function Run_Captured (App : Root.Root_Command_Access; Argv : Str_Vec.Vector) return Captured_Run is
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : constant Root.Exit_Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
      Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
   begin
      return
        (Out_Length => Out_Text'Length,
         Err_Length => Err_Text'Length,
         Code       => Code,
         Stdout     => Out_Text,
         Stderr     => Err_Text);
   end Run_Captured;

   function Run_Captured (App : Root.Root_Command_Access; Line : String) return Captured_Run is
      V     : Str_Vec.Vector := Str_Vec.Empty_Vector (10);
      First : Positive := Line'First;
   begin
      for I in Line'Range loop
         if Line (I) = ' ' then
            if I > First then
               Str_Vec.Append (V, Aclida.UTF_8.Substitution.To_Well_Formed ((Line (First .. I - 1))));
            end if;
            First := I + 1;
         end if;
      end loop;
      if First <= Line'Last then
         Str_Vec.Append (V, Aclida.UTF_8.Substitution.To_Well_Formed ((Line (First .. Line'Last))));
      end if;
      return Run_Captured (App, V);
   end Run_Captured;

   ---------------------------------------------------------------------------
   --  Environment
   ---------------------------------------------------------------------------

   type Saved_Variable (Name_Length, Value_Length : Natural) is record
      Name    : String (1 .. Name_Length);
      Present : Boolean;
      Value   : String (1 .. Value_Length);
   end record;

   package Saved_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, Saved_Variable);

   Saved : Saved_Vectors.Vector;

   procedure Remember (Name : String) is
   begin
      for Item of Saved loop
         if Item.Name = Name then
            return;
         end if;
      end loop;
      if Env.Exists (Name) then
         declare
            Old : constant String := Env.Value (Name);
         begin
            Saved.Append
              (Saved_Variable'
                 (Name_Length => Name'Length, Value_Length => Old'Length, Name => Name, Present => True, Value => Old));
         end;
      else
         Saved.Append
           (Saved_Variable'
              (Name_Length => Name'Length, Value_Length => 0, Name => Name, Present => False, Value => ""));
      end if;
   end Remember;

   procedure Set_Env (Name : String; Value : String) is
   begin
      Remember (Name);
      Env.Set (Name, Value);
   end Set_Env;

   procedure Clear_Env (Name : String) is
   begin
      Remember (Name);
      Env.Clear (Name);
   end Clear_Env;

   procedure Restore_Env is
   begin
      for Item of Saved loop
         if Item.Present then
            Env.Set (Item.Name, Item.Value);
         else
            Env.Clear (Item.Name);
         end if;
      end loop;
      Saved.Clear;
   end Restore_Env;

   procedure Use_No_Color is
   begin
      Set_Env ("NO_COLOR", "1");
      Clear_Env ("FORCE_COLOR");
      Clear_Env ("CLICOLOR_FORCE");
      Clear_Env ("CLICOLOR");
   end Use_No_Color;

   ---------------------------------------------------------------------------
   --  Scratch directories
   ---------------------------------------------------------------------------

   Scratch_Counter : Natural := 0;

   function Make_Scratch_Dir return String is
      function Trimmed (N : Integer) return String
      is (Ada.Strings.Fixed.Trim (Integer'Image (N), Ada.Strings.Left));

      Base_Raw : constant String := (if Env.Exists ("TMPDIR") then Env.Value ("TMPDIR") else "/tmp");
      Base     : constant String :=
        (if Base_Raw'Length > 1 and then Base_Raw (Base_Raw'Last) = '/'
         then Base_Raw (Base_Raw'First .. Base_Raw'Last - 1)
         else Base_Raw);
   begin
      Scratch_Counter := Scratch_Counter + 1;
      declare
         Path : constant String :=
           Base
           & "/aclida-it-"
           & Trimmed (GNAT.OS_Lib.Pid_To_Integer (GNAT.OS_Lib.Current_Process_Id))
           & "-"
           & Trimmed (Scratch_Counter);
      begin
         Remove_Scratch_Dir (Path);
         Ada.Directories.Create_Path (Path);
         return Path;
      end;
   end Make_Scratch_Dir;

   procedure Remove_Scratch_Dir (Path : String) is
   begin
      if Ada.Directories.Exists (Path) then
         Ada.Directories.Delete_Tree (Path);
      end if;
   end Remove_Scratch_Dir;

   procedure Use_Scratch_Home (Dir : String) is
   begin
      Set_Env ("HOME", Dir);
      Clear_Env ("XDG_DATA_HOME");
      Clear_Env ("XDG_CONFIG_HOME");
   end Use_Scratch_Home;

   function Read_File (Path : String) return String is
      use Ada.Streams.Stream_IO;
      File   : File_Type;
      Buffer : String (1 .. Natural (Ada.Directories.Size (Path)));
   begin
      Open (File, In_File, Path);
      String'Read (Stream (File), Buffer);
      Close (File);
      return Buffer;
   end Read_File;

end Aclida_Integration_Support;
