-------------------------------------------------------------------------------
--  Validation App Example - Option Validation with Error Messages
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates:
--    - Required option validation
--    - Value type validation (integer ranges, email format)
--    - Custom error message formatting using Aclida.CLI.Errors
--    - Validation error suggestions
--
--  Usage:
--    validation_app --email user@example.com --age 25
--    validation_app --email user@example.com --age 25 --role admin
--    validation_app --email invalid           -> Shows email format error
--    validation_app --age -5                  -> Shows age range error
--    validation_app                           -> Shows missing required options
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Ada.Command_Line;

with Aclida.CLI.Command;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Help;
with Aclida.CLI.Errors;

procedure Validation_App is

   package IO renames Ada.Text_IO;
   package Cmd renames Aclida.CLI.Command;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Hlp renames Aclida.CLI.Help;
   package Err renames Aclida.CLI.Errors;

   Registry : Cmd.Command_Registry := Cmd.Create_Registry;
   Root_Id  : Cmd.Command_Id;

   Root_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("validation_app", "User registration with input validation");

   --  Option values
   Email_Value : access String := null;
   Age_Value   : access String := null;
   Role_Value  : access String := null;
   Show_Help   : Boolean := False;

   --  Validation state
   Has_Errors : Boolean := False;

   --  Helper functions
   function Starts_With (S : String; Prefix : String) return Boolean is
   begin
      return S'Length >= Prefix'Length
        and then S (S'First .. S'First + Prefix'Length - 1) = Prefix;
   end Starts_With;

   function Extract_Value (S : String; Prefix : String) return String is
   begin
      return S (S'First + Prefix'Length .. S'Last);
   end Extract_Value;

   --  Validation helpers
   function Is_Valid_Email (Email : String) return Boolean is
      At_Pos  : Natural := 0;
      Dot_Pos : Natural := 0;
   begin
      --  Simple email validation: must contain @ and . after @
      for I in Email'Range loop
         if Email (I) = '@' then
            At_Pos := I;
         elsif Email (I) = '.' and then At_Pos > 0 then
            Dot_Pos := I;
         end if;
      end loop;

      return At_Pos > Email'First
        and then Dot_Pos > At_Pos + 1
        and then Dot_Pos < Email'Last;
   end Is_Valid_Email;

   function Is_Valid_Integer (S : String) return Boolean is
      Start : Natural := S'First;
   begin
      if S'Length = 0 then
         return False;
      end if;

      --  Allow leading minus
      if S (Start) = '-' then
         Start := Start + 1;
         if Start > S'Last then
            return False;
         end if;
      end if;

      for I in Start .. S'Last loop
         if S (I) not in '0' .. '9' then
            return False;
         end if;
      end loop;

      return True;
   end Is_Valid_Integer;

   function To_Integer (S : String) return Integer is
      Result : Integer := 0;
      Start  : Natural := S'First;
      Neg    : Boolean := False;
   begin
      if S (Start) = '-' then
         Neg := True;
         Start := Start + 1;
      end if;

      for I in Start .. S'Last loop
         Result := Result * 10 + (Character'Pos (S (I)) - Character'Pos ('0'));
      end loop;

      return (if Neg then -Result else Result);
   end To_Integer;

   function Is_Valid_Role (Role : String) return Boolean is
   begin
      return Role = "user" or else Role = "admin" or else Role = "guest";
   end Is_Valid_Role;

   --  Error display helper using Aclida.CLI.Errors
   procedure Show_Error (Error : Err.CLI_Error) is
   begin
      IO.Put_Line (Err.Format_Error (Error));
      Has_Errors := True;
   end Show_Error;

begin
   ---------------------------------------------------------------------------
   --  Define Options
   ---------------------------------------------------------------------------
   Cmd.Add_Option (Root_Cmd, Par.Def_Option ('e', "email", True,
                   "User email address (required)"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Option ('a', "age", True,
                   "User age, must be 0-150 (required)"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Option ('r', "role", True,
                   "User role: user, admin, or guest (default: user)"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('h', "help",
                   "Show this help message"));

   Cmd.Add_Command (Registry, Root_Cmd, Root_Id);

   ---------------------------------------------------------------------------
   --  Parse Command Line
   ---------------------------------------------------------------------------
   declare
      I : Natural := 1;
   begin
      while I <= Ada.Command_Line.Argument_Count loop
         declare
            Arg : constant String := Ada.Command_Line.Argument (I);
         begin
            if Arg = "-h" or else Arg = "--help" then
               Show_Help := True;
            elsif Arg = "-e" or else Arg = "--email" then
               if I < Ada.Command_Line.Argument_Count then
                  I := I + 1;
                  Email_Value := new String'(Ada.Command_Line.Argument (I));
               end if;
            elsif Starts_With (Arg, "--email=") then
               Email_Value := new String'(Extract_Value (Arg, "--email="));
            elsif Arg = "-a" or else Arg = "--age" then
               if I < Ada.Command_Line.Argument_Count then
                  I := I + 1;
                  Age_Value := new String'(Ada.Command_Line.Argument (I));
               end if;
            elsif Starts_With (Arg, "--age=") then
               Age_Value := new String'(Extract_Value (Arg, "--age="));
            elsif Arg = "-r" or else Arg = "--role" then
               if I < Ada.Command_Line.Argument_Count then
                  I := I + 1;
                  Role_Value := new String'(Ada.Command_Line.Argument (I));
               end if;
            elsif Starts_With (Arg, "--role=") then
               Role_Value := new String'(Extract_Value (Arg, "--role="));
            end if;
         end;
         I := I + 1;
      end loop;
   end;

   --  Handle --help
   if Show_Help then
      declare
         Help_Data : Hlp.Command_Help_Data := Hlp.Empty_Help_Data;
      begin
         Hlp.Add_Example (Help_Data, "Basic registration",
                          "validation_app --email user@example.com --age 25");
         Hlp.Add_Example (Help_Data, "With admin role",
                          "validation_app -e admin@co.com -a 30 --role admin");

         IO.Put_Line (Hlp.To_String (Hlp.Generate_Help
           (Registry, Root_Id, Hlp.Format_Terminal, Help_Data)));
      end;
      return;
   end if;

   ---------------------------------------------------------------------------
   --  Validate Required Options
   ---------------------------------------------------------------------------
   IO.Put_Line ("=== Validating Input ===");
   IO.New_Line;

   --  Check required: email
   if Email_Value = null then
      Show_Error (Err.Missing_Required_Error ("--email", Is_Option => True));
   end if;

   --  Check required: age
   if Age_Value = null then
      Show_Error (Err.Missing_Required_Error ("--age", Is_Option => True));
   end if;

   --  Stop if required options missing
   if Has_Errors then
      IO.New_Line;
      IO.Put_Line ("Run 'validation_app --help' for usage information.");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;

   ---------------------------------------------------------------------------
   --  Validate Option Values
   ---------------------------------------------------------------------------

   --  Validate email format
   if not Is_Valid_Email (Email_Value.all) then
      Show_Error (Err.Invalid_Value_Error ("--email", Email_Value.all,
                  "valid email address (e.g., user@example.com)"));
   end if;

   --  Validate age is integer
   if not Is_Valid_Integer (Age_Value.all) then
      Show_Error (Err.Invalid_Value_Error ("--age", Age_Value.all,
                  "valid integer"));
   else
      --  Validate age range
      declare
         Age : constant Integer := To_Integer (Age_Value.all);
      begin
         if Age < 0 or else Age > 150 then
            Show_Error (Err.Invalid_Value_Error ("--age", Age_Value.all,
                        "integer between 0 and 150"));
         end if;
      end;
   end if;

   --  Validate role if provided
   if Role_Value /= null and then not Is_Valid_Role (Role_Value.all) then
      Show_Error (Err.Invalid_Value_Error ("--role", Role_Value.all,
                  "one of: user, admin, guest"));
   end if;

   --  Stop if validation errors
   if Has_Errors then
      IO.New_Line;
      IO.Put_Line ("Please correct the errors above and try again.");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;

   ---------------------------------------------------------------------------
   --  Display Valid Input
   ---------------------------------------------------------------------------
   IO.Put_Line ("All validations passed!");
   IO.New_Line;
   IO.Put_Line ("=== User Registration ===");
   IO.New_Line;
   IO.Put_Line ("Email: " & Email_Value.all);
   IO.Put_Line ("Age:   " & Age_Value.all);
   IO.Put_Line ("Role:  " & (if Role_Value /= null
                             then Role_Value.all
                             else "user (default)"));
   IO.New_Line;
   IO.Put_Line ("Registration complete.");

end Validation_App;
