-------------------------------------------------------------------------------
--  Package Manager Handlers - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;
with Ada.Text_IO;

package body Package_Manager_Handlers is

   package IO renames Ada.Text_IO;

   type String_Access is access String;

   type Package_Info is record
      Name        : String_Access;
      Version     : String_Access;
      Description : String_Access;
      Installed   : Boolean;
   end record;

   Packages : constant array (1 .. 6) of Package_Info :=
     [1 => (new String'("aunit"), new String'("26.0.0"), new String'("Ada unit testing framework"), True),
      2 => (new String'("gnatcoll"), new String'("24.0.0"), new String'("GNAT component collection"), True),
      3 => (new String'("json-ada"), new String'("0.1.0"), new String'("JSON parser for Ada"), False),
      4 =>
        (new String'("spark_unbound"),
         new String'("0.2.1"),
         new String'("SPARK-compatible unbounded containers"),
         False),
      5 => (new String'("vaton"), new String'("0.1.0"), new String'("Variant type library"), False),
      6 => (new String'("xmlada"), new String'("24.0.0"), new String'("XML/Ada parsing library"), True)];

   --  Natural image without the leading blank of 'Image.
   function Image (Value : Natural) return String
   is (Ada.Strings.Fixed.Trim (Natural'Image (Value), Ada.Strings.Left));

   --  Writes one element of a JSON array: the separator of the previous
   --  element first, so the last element carries no trailing comma.
   procedure Put_Json_Element (Element : String; Index : Positive);

   procedure Put_Json_Element (Element : String; Index : Positive) is
   begin
      if Index > 1 then
         IO.Put_Line (",");
      end if;
      IO.Put ("  " & Element);
   end Put_Json_Element;

   --  Closes a JSON array opened with "[" at the end of a line.
   procedure Close_Json_Array (Count : Natural);

   procedure Close_Json_Array (Count : Natural) is
   begin
      if Count > 0 then
         IO.New_Line;
      end if;
      IO.Put_Line ("]}");
   end Close_Json_Array;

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
      Verbose : constant Boolean := Args.Get_Flag (Verbose_Flag);
      Quiet   : constant Boolean := Args.Get_Flag (Quiet_Flag);
      Dev     : constant Boolean := Args.Get_Flag (Install_Dev_Flag);
   begin
      if not Strings.Has_Value (Install_Package_Arg) then
         IO.Put_Line ("error: missing package name");
         IO.Put_Line ("usage: pkg install <package> [--version X.Y.Z]");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      declare
         Pkg_Name : constant String := To_Latin_1 (Strings.Get_Value (Install_Package_Arg));
      begin
         if not Quiet then
            IO.Put_Line ("Resolving dependencies...");
            if Verbose then
               IO.Put_Line ("  Checking " & Pkg_Name & "...");
            end if;
         end if;

         IO.Put ("Installing " & Pkg_Name);
         if Strings.Has_Value (Install_Version_Option) then
            IO.Put ("@" & To_Latin_1 (Strings.Get_Value (Install_Version_Option)));
         end if;
         IO.Put_Line ("...");

         IO.Put_Line ("Successfully installed " & Pkg_Name & (if Dev then " as a dev dependency" else ""));
      end;
   end Handle_Install;

   procedure Handle_Remove (Context : in out Ctx.Execution_Context) is
   begin
      if not Strings.Has_Value (Remove_Package_Arg) then
         IO.Put_Line ("error: missing package name");
         IO.Put_Line ("usage: pkg remove <package>");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      declare
         Pkg_Name : constant String := To_Latin_1 (Strings.Get_Value (Remove_Package_Arg));
      begin
         IO.Put_Line ("Removing " & Pkg_Name & "...");
         IO.Put_Line ("Successfully removed " & Pkg_Name);
      end;
   end Handle_Remove;

   procedure Handle_Search (Context : in out Ctx.Execution_Context) is
      Quiet : constant Boolean := Args.Get_Flag (Quiet_Flag);
      Json  : constant Boolean := Args.Get_Flag (Json_Flag);
   begin
      if not Strings.Has_Value (Search_Query_Arg) then
         IO.Put_Line ("error: missing search query");
         IO.Put_Line ("usage: pkg search <query> [--limit N]");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      declare
         Query : constant String := To_Latin_1 (Strings.Get_Value (Search_Query_Arg));
         Limit : constant Result_Limit :=
           (if Limit_Options.Has_Value (Search_Limit_Option)
            then Limit_Options.Get_Value (Search_Limit_Option)
            else 10);
         Count : Natural := 0;
      begin
         if not Quiet and then not Json then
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

               if Match and then Count < Natural (Limit) then
                  Count := Count + 1;
                  if Json then
                     Put_Json_Element
                       ("{""name"": """
                        & Pkg.Name.all
                        & """, ""version"": """
                        & Pkg.Version.all
                        & """, ""description"": """
                        & Pkg.Description.all
                        & """}",
                        Count);
                  else
                     IO.Put_Line (Pkg.Name.all & " (" & Pkg.Version.all & ")");
                     IO.Put_Line ("  " & Pkg.Description.all);
                     IO.New_Line;
                  end if;
               end if;
            end;
         end loop;

         if Json then
            Close_Json_Array (Count);
         else
            IO.Put_Line ("Found " & Image (Count) & " package(s).");
         end if;
      end;
   end Handle_Search;

   procedure Handle_List (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      Installed : constant Boolean := Args.Get_Flag (List_Installed_Flag);
      Json      : constant Boolean := Args.Get_Flag (Json_Flag);
      Count     : Natural := 0;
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

      for Pkg of Packages loop
         if Pkg.Installed or else not Installed then
            Count := Count + 1;
            if Json then
               Put_Json_Element
                 ("{""name"": """ & Pkg.Name.all & """, ""version"": """ & Pkg.Version.all & """}", Count);
            else
               IO.Put_Line ("  " & Pkg.Name.all & " " & Pkg.Version.all);
            end if;
         end if;
      end loop;

      if Json then
         Close_Json_Array (Count);
      end if;
   end Handle_List;

   procedure Handle_Info (Context : in out Ctx.Execution_Context) is
      Json : constant Boolean := Args.Get_Flag (Json_Flag);
   begin
      if not Strings.Has_Value (Info_Package_Arg) then
         IO.Put_Line ("error: missing package name");
         IO.Put_Line ("usage: pkg info <package>");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      declare
         Pkg_Name : constant String := To_Latin_1 (Strings.Get_Value (Info_Package_Arg));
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

         Ctx.Report_Error (Context, Info_Package_Arg, To_String_Type ("package '" & Pkg_Name & "' not found"));
      end;
   end Handle_Info;

   procedure Handle_Update (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      Verbose : constant Boolean := Args.Get_Flag (Verbose_Flag);
      Quiet   : constant Boolean := Args.Get_Flag (Quiet_Flag);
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
