-------------------------------------------------------------------------------
--  Package Manager Handlers - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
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
     [1 =>
        (new String'("aunit"),
         new String'("26.0.0"),
         new String'("Ada unit testing framework")),
      2 =>
        (new String'("gnatcoll"),
         new String'("24.0.0"),
         new String'("GNAT component collection")),
      3 =>
        (new String'("json-ada"),
         new String'("0.1.0"),
         new String'("JSON parser for Ada")),
      4 =>
        (new String'("spark_unbound"),
         new String'("0.2.1"),
         new String'("SPARK-compatible unbounded containers")),
      5 =>
        (new String'("vaton"),
         new String'("0.1.0"),
         new String'("Variant type library")),
      6 =>
        (new String'("xmlada"),
         new String'("24.0.0"),
         new String'("XML/Ada parsing library"))];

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
      Verbose   : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("verbose"));
      Quiet     : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("quiet"));
      Version   : constant String :=
        Ctx.Get_Option_Or
          (Context, To_String_Type ("version"), To_String_Type (""));
      Arg_Count : constant Natural := Ctx.Argument_Count (Context);
   begin
      if Arg_Count = 0 then
         IO.Put_Line ("error: missing package name");
         IO.Put_Line ("usage: pkg install <package> [--version X.Y.Z]");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      declare
         Pkg_Result : constant Ctx.Argument_Result :=
           Ctx.Get_Argument (Context, 1);
         Pkg_Name   : constant String :=
           (if Ctx.Has_Value (Pkg_Result) then Ctx.Get_Value (Pkg_Result)
            else "");
      begin
         if Pkg_Name = "" then
            IO.Put_Line ("error: missing package name");
            Ctx.Set_Exit_Code (Context, 1);
            return;
         end if;

         if not Quiet then
            IO.Put_Line ("Resolving dependencies...");
            if Verbose then
               IO.Put_Line ("  Checking " & Pkg_Name & "...");
            end if;
         end if;

         IO.Put ("Installing " & Pkg_Name);
         if Version /= "" then
            IO.Put ("@" & Version);
         end if;
         IO.Put_Line ("...");

         IO.Put_Line ("Successfully installed " & Pkg_Name);
      end;
   end Handle_Install;

   procedure Handle_Remove (Context : in out Ctx.Execution_Context) is
      Arg_Count : constant Natural := Ctx.Argument_Count (Context);
   begin
      if Arg_Count = 0 then
         IO.Put_Line ("error: missing package name");
         IO.Put_Line ("usage: pkg remove <package>");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      declare
         Pkg_Result : constant Ctx.Argument_Result :=
           Ctx.Get_Argument (Context, 1);
         Pkg_Name   : constant String :=
           (if Ctx.Has_Value (Pkg_Result) then Ctx.Get_Value (Pkg_Result)
            else "");
      begin
         IO.Put_Line ("Removing " & Pkg_Name & "...");
         IO.Put_Line ("Successfully removed " & Pkg_Name);
      end;
   end Handle_Remove;

   procedure Handle_Search (Context : in out Ctx.Execution_Context) is
      Quiet     : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("quiet"));
      Json      : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("json"));
      Limit_S   : constant String :=
        Ctx.Get_Option_Or
          (Context, To_String_Type ("limit"), To_String_Type ("10"));
      Arg_Count : constant Natural := Ctx.Argument_Count (Context);
   begin
      if Arg_Count = 0 then
         IO.Put_Line ("error: missing search query");
         IO.Put_Line ("usage: pkg search <query> [--limit N]");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      declare
         Query_Result : constant Ctx.Argument_Result :=
           Ctx.Get_Argument (Context, 1);
         Query        : constant String :=
           (if Ctx.Has_Value (Query_Result) then Ctx.Get_Value (Query_Result)
            else "");
         Count        : Natural := 0;
         Limit        : constant Natural := Natural'Value (Limit_S);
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
      Installed : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("installed"));
      Json      : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("json"));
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
      Json      : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("json"));
      Arg_Count : constant Natural := Ctx.Argument_Count (Context);
   begin
      if Arg_Count = 0 then
         IO.Put_Line ("error: missing package name");
         IO.Put_Line ("usage: pkg info <package>");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      declare
         Pkg_Result : constant Ctx.Argument_Result :=
           Ctx.Get_Argument (Context, 1);
         Pkg_Name   : constant String :=
           (if Ctx.Has_Value (Pkg_Result) then Ctx.Get_Value (Pkg_Result)
            else "");
      begin
         for Pkg of Packages loop
            if Pkg.Name.all = Pkg_Name then
               if Json then
                  IO.Put_Line ("{");
                  IO.Put_Line ("  ""name"": """ & Pkg.Name.all & """,");
                  IO.Put_Line ("  ""version"": """ & Pkg.Version.all & """,");
                  IO.Put_Line
                    ("  ""description"": """ & Pkg.Description.all & """,");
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
      Verbose : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("verbose"));
      Quiet   : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("quiet"));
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
