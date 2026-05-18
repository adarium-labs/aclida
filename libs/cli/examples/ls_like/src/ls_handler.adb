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
--    Positional directory arguments are collected via the Unknown_Parameter
--    collector mechanism (FUNC-PARSE-007) — in Collector mode any positional
--    token that is not registered as a named argument lands in the unknown-
--    parameter list and can be iterated with Get_Unknown_Parameter.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Context; use Aclida.CLI.Context;
with Aclida.CLI.Parsing.AST;
with String_Types;       use String_Types;
with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Directories;    use Ada.Directories;
with Ada.Text_IO;        use Ada.Text_IO;
with Ls_Flags;

procedure Ls_Handler (Context : in out Execution_Context) is

   --  Read flag state through captured handles — no by-name Ctx lookup.
   --  @relation(FUNC-HCAA-003)
   All_Entries  : constant Boolean := Ls_Flags.All_Flag.Is_Set;
   One_Per_Line : constant Boolean := Ls_Flags.List_Flag.Is_Set;

   --  Unknown parameters collected in Collector mode are the directory args.
   --  @relation(FUNC-PARSE-007)
   Arg_Count : constant Natural := Unknown_Parameter_Count (Context);

   package AST renames Aclida.CLI.Parsing.AST;
   package Entries_P is new Ada.Containers.Indefinite_Ordered_Sets (String);
   use Entries_P;

   procedure List_Directory (Dir_Path : String) is
      Entries : Set := Empty_Set;

      procedure Process_File_Entry (Directory_Entry : Directory_Entry_Type) is
      begin
         Entries.Insert (Simple_Name (Directory_Entry));
      end Process_File_Entry;

   begin
      Search (Directory => Dir_Path, Pattern => "", Process => Process_File_Entry'Access);

      for Dir_Entry of Entries loop
         if Dir_Entry'Length > 0 and then Dir_Entry (1) = '.' and then not All_Entries then
            goto Continue;
         end if;
         Put (Dir_Entry);
         if One_Per_Line then
            Ada.Text_IO.New_Line;
         else
            Put (" ");
         end if;
         <<Continue>>
      end loop;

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

   --  List each directory argument collected in the unknown-parameter stream.
   for I in 1 .. Arg_Count loop
      declare
         Param    : constant AST.Unknown_Parameter := Get_Unknown_Parameter (Context, I);
         Dir_Path : constant String :=
           (if Length (Param.Value) > 0 then To_Latin_1 (Param.Value) else Current_Directory);
      begin
         if Arg_Count > 1 then
            Put_Line (Dir_Path & ":");
         end if;
         List_Directory (Dir_Path);
         if I < Arg_Count then
            Ada.Text_IO.New_Line;
         end if;
      end;
   end loop;
end Ls_Handler;
