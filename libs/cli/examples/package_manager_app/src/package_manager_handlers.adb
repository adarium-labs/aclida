-------------------------------------------------------------------------------
--  Package Manager Handlers - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Demonstrates the CAPTURED-HANDLE pattern for argument, option, and flag
--  access (FUNC-HCAA-001..005):
--
--    - Package_Arg.Is_Set / Args.Get_Value (Package_Arg)       — positional
--    - Version_Option.Is_Set / Args.Get_Value (Version_Option) — option
--    - Verbose_Flag.Is_Set                                — boolean flag
--
--  No by-name (Ctx.Get_Flag / Ctx.Get_Option_Or) or index-based
--  (Ctx.Get_Argument (N) / Ctx.Argument_Count) lookups are used anywhere.
--
-------------------------------------------------------------------------------

with Ada.Text_IO;

package body Package_Manager_Handlers is

   package IO renames Ada.Text_IO;

   --  Simulated package data
   type Package_Info is record
      Name        : access String;
      Version     : access String;
      Description : access String;
   end record;

   Packages : constant array (1 .. 6) of Package_Info :=
     [1 => (new String'("aunit"), new String'("26.0.0"), new String'("Ada unit testing framework")),
      2 => (new String'("gnatcoll"), new String'("24.0.0"), new String'("GNAT component collection")),
      3 => (new String'("json-ada"), new String'("0.1.0"), new String'("JSON parser for Ada")),
      4 => (new String'("spark_unbound"), new String'("0.2.1"), new String'("SPARK-compatible unbounded containers")),
      5 => (new String'("vaton"), new String'("0.1.0"), new String'("Variant type library")),
      6 => (new String'("xmlada"), new String'("24.0.0"), new String'("XML/Ada parsing library"))];

   procedure Handle_Root (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("pkg - A package manager for Ada libraries");
      IO.New_Line;
      IO.Put_Line ("Usage: pkg <command> [options] [args]");
      IO.New_Line;
      IO.Put_Line ("Commands:");
      IO.Put_Line ("  install   Install a package");
      IO.Put_Line ("  remove    Remove an installed package");
      IO.Put_Line ("  search    Search for packages");
      IO.Put_Line ("  list      List packages");
      IO.Put_Line ("  info      Show package information");
      IO.Put_Line ("  update    Update package index");
      IO.New_Line;
      IO.Put_Line ("Run 'pkg <command> --help' for command help.");
   end Handle_Root;

   procedure Handle_Install (Context : in out Ctx.Execution_Context) is
      --  Read all values through captured handles — no Ctx.Get_* calls.
      --  @relation(FUNC-HCAA-002) @relation(FUNC-HCAA-003)
      Verbose : constant Boolean := Verbose_Flag.Is_Set;
      Quiet   : constant Boolean := Quiet_Flag.Is_Set;
   begin
      if not Install_Package_Arg.Is_Set then
         IO.Put_Line ("error: missing package name");
         IO.Put_Line ("usage: pkg install <package> [--version X.Y.Z]");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      declare
         Pkg_Name : constant String := To_Latin_1 (Args.Get_Value (Install_Package_Arg));
      begin
         if not Quiet then
            IO.Put_Line ("Resolving dependencies...");
            if Verbose then
               IO.Put_Line ("  Checking " & Pkg_Name & "...");
            end if;
         end if;

         IO.Put ("Installing " & Pkg_Name);
         if Install_Version_Option.Is_Set then
            IO.Put ("@" & To_Latin_1 (Args.Get_Value (Install_Version_Option)));
         end if;
         IO.Put_Line ("...");

         IO.Put_Line ("Successfully installed " & Pkg_Name);
      end;
   end Handle_Install;

   procedure Handle_Remove (Context : in out Ctx.Execution_Context) is
      --  @relation(FUNC-HCAA-002)
   begin
      if not Remove_Package_Arg.Is_Set then
         IO.Put_Line ("error: missing package name");
         IO.Put_Line ("usage: pkg remove <package>");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      declare
         Pkg_Name : constant String := To_Latin_1 (Args.Get_Value (Remove_Package_Arg));
      begin
         IO.Put_Line ("Removing " & Pkg_Name & "...");
         IO.Put_Line ("Successfully removed " & Pkg_Name);
      end;
   end Handle_Remove;

   procedure Handle_Search (Context : in out Ctx.Execution_Context) is
      --  Read flags and options through captured handles.
      --  @relation(FUNC-HCAA-002) @relation(FUNC-HCAA-003)
      Quiet : constant Boolean := Quiet_Flag.Is_Set;
      Json  : constant Boolean := Json_Flag.Is_Set;
   begin
      if not Search_Query_Arg.Is_Set then
         IO.Put_Line ("error: missing search query");
         IO.Put_Line ("usage: pkg search <query> [--limit N]");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      declare
         Query   : constant String := To_Latin_1 (Args.Get_Value (Search_Query_Arg));
         Limit_S : constant String :=
           (if Search_Limit_Option.Is_Set then To_Latin_1 (Args.Get_Value (Search_Limit_Option)) else "10");
         Limit   : constant Natural := Natural'Value (Limit_S);
         Count   : Natural := 0;
      begin
         if not Quiet then
            IO.Put_Line ("Searching for '" & Query & "'...");
            IO.New_Line;
         end if;

         if Json then
            IO.Put_Line ("{""results"": [");
         end if;

         for Pkg of Packages loop
            declare
               Name  : constant String := Pkg.Name.all;
               Match : Boolean := False;
            begin
               for J in Name'First .. Name'Last - Query'Length + 1 loop
                  if Name (J .. J + Query'Length - 1) = Query then
                     Match := True;
                     exit;
                  end if;
               end loop;

               if Match and then Count < Limit then
                  Count := Count + 1;
                  if Json then
                     IO.Put_Line
                       ("  {""name"": """
                        & Pkg.Name.all
                        & """, ""version"": """
                        & Pkg.Version.all
                        & """, ""description"": """
                        & Pkg.Description.all
                        & """}"
                        & (if Count < Limit then "," else ""));
                  else
                     IO.Put_Line (Pkg.Name.all & " (" & Pkg.Version.all & ")");
                     IO.Put_Line ("  " & Pkg.Description.all);
                     IO.New_Line;
                  end if;
               end if;
            end;
         end loop;

         if Json then
            IO.Put_Line ("]}");
         else
            IO.Put_Line ("Found " & Natural'Image (Count) & " package(s).");
         end if;
      end;
   end Handle_Search;

   procedure Handle_List (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      --  Read flags through captured handles — no Ctx.Get_Flag call.
      --  @relation(FUNC-HCAA-003)
      Installed : constant Boolean := List_Installed_Flag.Is_Set;
      Json      : constant Boolean := Json_Flag.Is_Set;
   begin
      if Json then
         IO.Put_Line ("{""packages"": [");
      else
         if Installed then
            IO.Put_Line ("Installed packages:");
         else
            IO.Put_Line ("Available packages:");
         end if;
         IO.New_Line;
      end if;

      for I in Packages'Range loop
         declare
            Pkg : Package_Info renames Packages (I);
         begin
            if Json then
               IO.Put_Line
                 ("  {""name"": """
                  & Pkg.Name.all
                  & """, ""version"": """
                  & Pkg.Version.all
                  & """}"
                  & (if I < Packages'Last then "," else ""));
            else
               IO.Put_Line ("  " & Pkg.Name.all & " " & Pkg.Version.all);
            end if;
         end;
      end loop;

      if Json then
         IO.Put_Line ("]}");
      end if;
   end Handle_List;

   procedure Handle_Info (Context : in out Ctx.Execution_Context) is
      --  @relation(FUNC-HCAA-002) @relation(FUNC-HCAA-003)
      Json : constant Boolean := Json_Flag.Is_Set;
   begin
      if not Info_Package_Arg.Is_Set then
         IO.Put_Line ("error: missing package name");
         IO.Put_Line ("usage: pkg info <package>");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      declare
         Pkg_Name : constant String := To_Latin_1 (Args.Get_Value (Info_Package_Arg));
      begin
         for Pkg of Packages loop
            if Pkg.Name.all = Pkg_Name then
               if Json then
                  IO.Put_Line ("{");
                  IO.Put_Line ("  ""name"": """ & Pkg.Name.all & """,");
                  IO.Put_Line ("  ""version"": """ & Pkg.Version.all & """,");
                  IO.Put_Line ("  ""description"": """ & Pkg.Description.all & """,");
                  IO.Put_Line ("  ""license"": ""Apache-2.0"",");
                  IO.Put_Line ("  ""maintainers"": [""ada@example.com""]");
                  IO.Put_Line ("}");
               else
                  IO.Put_Line ("Name:        " & Pkg.Name.all);
                  IO.Put_Line ("Version:     " & Pkg.Version.all);
                  IO.Put_Line ("Description: " & Pkg.Description.all);
                  IO.Put_Line ("License:     Apache-2.0");
                  IO.Put_Line ("Maintainers: ada@example.com");
               end if;
               return;
            end if;
         end loop;

         IO.Put_Line ("error: package '" & Pkg_Name & "' not found");
         Ctx.Set_Exit_Code (Context, 1);
      end;
   end Handle_Info;

   procedure Handle_Update (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      --  Read flags through captured handles — no Ctx.Get_Flag call.
      --  @relation(FUNC-HCAA-003)
      Verbose : constant Boolean := Verbose_Flag.Is_Set;
      Quiet   : constant Boolean := Quiet_Flag.Is_Set;
   begin
      if not Quiet then
         IO.Put_Line ("Updating package index...");
         if Verbose then
            IO.Put_Line ("  Fetching from https://alire.ada.dev/index/...");
         end if;
      end if;
      IO.Put_Line ("Package index updated successfully.");
      IO.Put_Line ("6 packages available.");
   end Handle_Update;

end Package_Manager_Handlers;
