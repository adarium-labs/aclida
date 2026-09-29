-------------------------------------------------------------------------------
--  Ls_Handler - ls-like directory listing handler
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Demonstrates the CAPTURED-HANDLE pattern for flag access (FUNC-HCAA-003):
--
--    Flag values are read through the Flag_Access handles captured at
--    registration time (Ls_Flags.All_Flag, Ls_Flags.List_Flag).
--    No by-name lookup (Ctx.Get_Flag) is required or available.
--
--    Positional directory arguments are read through the captured variadic
--    positional handle (Ls_Flags.Directories_Arg).
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context; use Aclida.CLI.Context;
with String_Types;       use String_Types;
with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Directories;    use Ada.Directories;
with Ada.Text_IO;        use Ada.Text_IO;
with Ls_Flags;

procedure Ls_Handler (Context : in out Execution_Context) is

   --  Read flag values through captured handles — no by-name Ctx lookup.
   --  @relation(FUNC-HCAA-003)
   All_Entries  : constant Boolean := Aclida.CLI.Arguments.Get_Flag (Ls_Flags.All_Flag);
   One_Per_Line : constant Boolean := Aclida.CLI.Arguments.Get_Flag (Ls_Flags.List_Flag);

   --  Directory operands, read through the captured positional handle.
   --  @relation(FUNC-HCAA-003)
   Arg_Count : constant Natural := Ls_Flags.Strings.Value_Count (Ls_Flags.Directories_Arg);

   package Entries_P is new Ada.Containers.Indefinite_Ordered_Sets (String);
   use Entries_P;

   --  True once a listing has been printed (a blank line separates the
   --  next "dir:" section from it).
   Listed_Any : Boolean := False;

   --  Like ls: an operand that cannot be listed is reported on standard
   --  error (no "dir:" header), the other operands are still listed, and
   --  the exit status is 2.
   procedure List_Directory (Dir_Path : String; With_Header : Boolean := False) is
      Entries : Set := Empty_Set;

      procedure Process_File_Entry (Directory_Entry : Directory_Entry_Type) is
      begin
         Entries.Insert (Simple_Name (Directory_Entry));
      end Process_File_Entry;

   begin
      begin
         Search (Directory => Dir_Path, Pattern => "", Process => Process_File_Entry'Access);
      exception
         when Ada.Directories.Name_Error | Ada.Directories.Use_Error =>
            Put_Line (Standard_Error, "ls_like: cannot access '" & Dir_Path & "': not a readable directory");
            Set_Exit_Code (Context, 2);
            return;
      end;

      if With_Header then
         if Listed_Any then
            Ada.Text_IO.New_Line;
         end if;
         Put_Line (Dir_Path & ":");
      end if;
      Listed_Any := True;

      declare
         First : Boolean := True;
      begin
         for Dir_Entry of Entries loop
            if Dir_Entry'Length > 0 and then Dir_Entry (1) = '.' and then not All_Entries then
               goto Continue;
            end if;
            if One_Per_Line then
               Put_Line (Dir_Entry);
            else
               Put ((if First then "" else " ") & Dir_Entry);
            end if;
            First := False;
            <<Continue>>
         end loop;
      end;

      if not One_Per_Line then
         Ada.Text_IO.New_Line;
      end if;
   end List_Directory;

begin
   if Arg_Count = 0 then
      --  No arguments: list current directory
      List_Directory (Current_Directory);
      return;
   end if;

   --  List each directory operand.
   for I in 1 .. Arg_Count loop
      declare
         Value    : constant String_Type := Ls_Flags.Strings.Get_Value_At (Ls_Flags.Directories_Arg, I);
         Dir_Path : constant String := (if Length (Value) > 0 then To_Latin_1 (Value) else Current_Directory);
      begin
         List_Directory (Dir_Path, With_Header => Arg_Count > 1);
      end;
   end loop;
end Ls_Handler;
