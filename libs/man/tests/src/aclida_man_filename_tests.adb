-------------------------------------------------------------------------------
--  Aclida_Man_Filename_Tests - Unit Tests for Aclida_Man.Filename
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.Unbounded;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida_Man.Filename;
with Aclida_Man.Options;

package body Aclida_Man_Filename_Tests is

   use AUnit.Test_Cases.Registration;
   use Ada.Strings.Unbounded;

   ---------------------------------------------------------------------------
   --  Fixture helpers
   ---------------------------------------------------------------------------

   --  Builds a Name_List from plain strings (root first).
   function Names (N1 : String; N2 : String := ""; N3 : String := ""; N4 : String := "")
     return Aclida_Man.Filename.Name_List
   is
      Count : Positive := 1;
   begin
      if N2 /= "" then
         Count := 2;
      end if;
      if N3 /= "" then
         Count := 3;
      end if;
      if N4 /= "" then
         Count := 4;
      end if;
      declare
         Result : Aclida_Man.Filename.Name_List (1 .. Count);
      begin
         Result (1) := To_Unbounded_String (N1);
         if Count >= 2 then
            Result (2) := To_Unbounded_String (N2);
         end if;
         if Count >= 3 then
            Result (3) := To_Unbounded_String (N3);
         end if;
         if Count >= 4 then
            Result (4) := To_Unbounded_String (N4);
         end if;
         return Result;
      end;
   end Names;

   ---------------------------------------------------------------------------
   --  Test case group: Page_Name (FUNC-MAN-011 hierarchical token)
   ---------------------------------------------------------------------------

   type Page_Name_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Page_Name_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Page_Name_Test_Case);

   --  @relation(FUNC-MAN-011)
   procedure Test_Root_Page_Name (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-011)
   procedure Test_Child_Page_Names (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-011)
   --  @relation(FUNC-MAN-021)
   procedure Test_Custom_Separator (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-011)
   procedure Test_Spaces_Become_Separator (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Page_Name_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Page_Name: hierarchical token (FUNC-MAN-011/021)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Page_Name_Test_Case) is
   begin
      Register_Routine (T, Test_Root_Page_Name'Access, "Root command -> plain name");
      Register_Routine (T, Test_Child_Page_Names'Access,
                        "Child/deep names joined with the default separator");
      Register_Routine (T, Test_Custom_Separator'Access,
                        "A custom separator applies to the join everywhere");
      Register_Routine (T, Test_Spaces_Become_Separator'Access,
                        "Command-name spaces are replaced by the separator");
   end Register_Tests;

   procedure Test_Root_Page_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Aclida_Man.Filename.Page_Name (Names ("myapp"), "-") = "myapp",
              "root page name is the bare command name");
      Assert (Aclida_Man.Filename.Page_Name (Names ("myapp"), "-")
                = Aclida_Man.Filename.Page_Name (Names ("myapp"), "_"),
              "a single-element chain contains no separator at all");
   end Test_Root_Page_Name;

   procedure Test_Child_Page_Names (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Aclida_Man.Filename.Page_Name (Names ("myapp", "install"), "-")
                = "myapp-install",
              "child name = {root}{sep}{child} (git/clap_mangen convention)");
      Assert (Aclida_Man.Filename.Page_Name (Names ("myapp", "a", "b", "c"), "-")
                = "myapp-a-b-c",
              "each deeper ancestor is prepended with the same separator");
      Assert (Aclida_Man.Filename.Page_Name (Names ("myapp", "clone"), "-")
                = "myapp-clone",
              "the documented myapp-clone example");
   end Test_Child_Page_Names;

   procedure Test_Custom_Separator (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Aclida_Man.Filename.Page_Name (Names ("myapp", "install"), "_")
                = "myapp_install",
              "--separator _ replaces the hyphen join everywhere");
      Assert (Aclida_Man.Filename.Page_Name (Names ("myapp", "a", "b"), "__")
                = "myapp__a__b",
              "a multi-character separator (up to 4 chars) is legal per the charset rule");
   end Test_Custom_Separator;

   procedure Test_Spaces_Become_Separator (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Aclida_Man.Filename.Page_Name (Names ("my app"), "-") = "my-app",
              "a space in the root name becomes the separator");
      Assert (Aclida_Man.Filename.Page_Name (Names ("myapp", "install now"), "-")
                = "myapp-install-now",
              "a space in a child name becomes the separator before joining");
      Assert (Aclida_Man.Filename.Page_Name (Names ("a  b"), "-") = "a--b",
              "each space is replaced (two spaces -> two separators)");
      Assert (Aclida_Man.Filename.Page_Name (Names ("my app"), "_") = "my_app",
              "space replacement uses the CONFIGURED separator, not hyphen");
   end Test_Spaces_Become_Separator;

   ---------------------------------------------------------------------------
   --  Test case group: Page_Filename (FUNC-MAN-011 + FUNC-MAN-009)
   ---------------------------------------------------------------------------

   type Page_Filename_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Page_Filename_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Page_Filename_Test_Case);

   --  @relation(FUNC-MAN-011)
   --  @relation(FUNC-MAN-009)
   procedure Test_Filename_Section_Suffix (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MAN-011)
   --  @relation(FUNC-MAN-021)
   --  @relation(FUNC-MAN-009)
   procedure Test_Filename_Uses_Configured_Separator_And_Section (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Page_Filename_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Page_Filename: name + same-run section digit");
   end Name;

   overriding
   procedure Register_Tests (T : in out Page_Filename_Test_Case) is
   begin
      Register_Routine (T, Test_Filename_Section_Suffix'Access,
                        "Filenames per FUNC-MAN-011: myapp.1 / myapp-clone.1 / deep chain");
      Register_Routine (T, Test_Filename_Uses_Configured_Separator_And_Section'Access,
                        "Configured separator + non-default section digit");
   end Register_Tests;

   procedure Test_Filename_Section_Suffix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Aclida_Man.Filename.Page_Filename (Names ("myapp"), "-", 1) = "myapp.1",
              "root file is {name}.{section} (documented myapp.1)");
      Assert (Aclida_Man.Filename.Page_Filename (Names ("myapp", "clone"), "-", 1)
                = "myapp-clone.1",
              "child file is {root}{sep}{child}.{section} (documented myapp-clone.1)");
      Assert (Aclida_Man.Filename.Page_Filename (Names ("myapp", "a", "b", "c"), "-", 5)
                = "myapp-a-b-c.5",
              "deep nesting keeps prepending ancestors; section digit from the run");
   end Test_Filename_Section_Suffix;

   procedure Test_Filename_Uses_Configured_Separator_And_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Aclida_Man.Filename.Page_Filename (Names ("myapp", "install"), "_", 8)
                = "myapp_install.8",
              "FUNC-MAN-021: the configured separator applies consistently to filenames");
      Assert (Aclida_Man.Filename.Page_Filename (Names ("myapp", "install now"), "_", 2)
                = "myapp_install_now.2",
              "space replacement + custom separator + custom section compose");
   end Test_Filename_Uses_Configured_Separator_And_Section;

   ---------------------------------------------------------------------------
   --  Test case group: Shared builder (REQ-MAN-008 no-drift rule)
   ---------------------------------------------------------------------------

   type Shared_Token_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Shared_Token_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Shared_Token_Test_Case);

   --  @relation(REQ-MAN-008)
   procedure Test_Refs_And_Files_Share_One_Token (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Shared_Token_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Shared token: references cannot drift from files");
   end Name;

   overriding
   procedure Register_Tests (T : in out Shared_Token_Test_Case) is
   begin
      Register_Routine (T, Test_Refs_And_Files_Share_One_Token'Access,
                        "Page_Filename's name part is exactly Page_Name (one builder)");
   end Register_Tests;

   procedure Test_Refs_And_Files_Share_One_Token (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Token : constant String :=
        Aclida_Man.Filename.Page_Name (Names ("myapp", "install"), "-");
      File  : constant String :=
        Aclida_Man.Filename.Page_Filename (Names ("myapp", "install"), "-", 1);
   begin
      Assert (File = Token & ".1",
              "the rendered page name inside the filename IS the .BR reference token:"
              & " cross-references cannot drift from the files they name (REQ-MAN-008)");
      Assert (Aclida_Man.Filename.Page_Filename (Names ("myapp", "install"), "-", 1)
                = Aclida_Man.Filename.Page_Name (Names ("myapp", "install"), "-") & ".1",
              "same input chain and separator -> same token -> same file");
   end Test_Refs_And_Files_Share_One_Token;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Page_Name_Test_Case);
      Result.Add_Test (new Page_Filename_Test_Case);
      Result.Add_Test (new Shared_Token_Test_Case);
      return Result;
   end Suite;

end Aclida_Man_Filename_Tests;
