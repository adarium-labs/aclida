-------------------------------------------------------------------------------
--  Aclida CLI - Constrained Strings Demo Types Body
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Types;

package body Constrained_Strings_Demo_Types is

   package Types renames Aclida.CLI.Types;

   ---------------------------------------------------------------------------
   --  Custom Validator Implementations
   ---------------------------------------------------------------------------

   --  Simulated email pattern check (FUNC-CS-006 / FUNC-CS-007).
   --
   --  A production application would call its preferred regex engine here.
   --  aclida_cli intentionally provides no built-in regex function so that
   --  the framework does not add a mandatory regex dependency.  This validator
   --  demonstrates the custom-validator escape hatch described in the
   --  constrained-strings requirements.
   function Validate_Email_Pattern (Value : String_Type) return Types.Validation_Result is
      Raw          : constant String := To_Latin_1 (Value);
      At_Count     : Natural := 0;
      At_Position  : Natural := 0;
      Dot_After_At : Boolean := False;
   begin
      --  Count '@' characters and record the position of the first one
      for Index in Raw'Range loop
         if Raw (Index) = '@' then
            At_Count := At_Count + 1;
            At_Position := Index;
         end if;
      end loop;

      --  Must contain exactly one '@'
      if At_Count /= 1 then
         return Types.Validation_Failure (To_String_Type ("e-mail address must contain exactly one '@'"));
      end if;

      --  Local part (before '@') must be non-empty
      if At_Position = Raw'First then
         return Types.Validation_Failure (To_String_Type ("e-mail local part must not be empty"));
      end if;

      --  Domain part (after '@') must be non-empty and contain '.'
      if At_Position = Raw'Last then
         return Types.Validation_Failure (To_String_Type ("e-mail domain must not be empty"));
      end if;

      for Index in At_Position + 1 .. Raw'Last loop
         if Raw (Index) = '.' then
            Dot_After_At := True;
            exit;
         end if;
      end loop;

      if not Dot_After_At then
         return Types.Validation_Failure (To_String_Type ("e-mail domain must contain at least one '.'"));
      end if;

      return Types.Validation_Success;
   end Validate_Email_Pattern;

   --  Type-level validator: disallow leading or trailing spaces.
   function Validate_No_Leading_Or_Trailing_Space (Value : String_Type) return Types.Validation_Result is
      Raw : constant String := To_Latin_1 (Value);
   begin
      if Raw'Length = 0 then
         return Types.Validation_Success;
      end if;

      if Raw (Raw'First) = ' ' then
         return Types.Validation_Failure (To_String_Type ("value must not begin with a space"));
      end if;

      if Raw (Raw'Last) = ' ' then
         return Types.Validation_Failure (To_String_Type ("value must not end with a space"));
      end if;

      return Types.Validation_Success;
   end Validate_No_Leading_Or_Trailing_Space;

   ---------------------------------------------------------------------------
   --  Register_All
   ---------------------------------------------------------------------------

   procedure Register_All is

      --  Build the allowed-value vector for the format option (FUNC-CS-005)
      Allowed_Formats : Strings.Value_Vector := Strings.Value_Vectors.Empty_Vector;

   begin
      --  -----------------------------------------------------------------------
      --  Scenario A — register command constraints
      --  -----------------------------------------------------------------------

      --  Username: length 3..32, alphanumeric + '-' only     (FUNC-CS-005)
      Strings.Length_In_Range (Username_Arg, Min => 3, Max => 32);
      Strings.Allow_Only_Characters
        (Username_Arg,
         Allowed_Characters =>
           To_String_Type ("abcdefghijklmnopqrstuvwxyz" & "ABCDEFGHIJKLMNOPQRSTUVWXYZ" & "0123456789-"));

      --  Email: non-empty, plus custom validator for pattern  (FUNC-CS-005 / FUNC-CS-007)
      Strings.Require_Non_Empty (Email_Option);
      Strings.Add_Validator (Email_Option, Validate_Email_Pattern'Access);

      --  Email: set type-level validator to forbid leading/trailing spaces   (FUNC-CS-007)
      Strings.Set_Type_Validator (Email_Option, Validate_No_Leading_Or_Trailing_Space'Access);

      --  Format: allowed values json | yaml | text              (FUNC-CS-005)
      Strings.Value_Vectors.Append (Allowed_Formats, To_String_Type ("json"));
      Strings.Value_Vectors.Append (Allowed_Formats, To_String_Type ("yaml"));
      Strings.Value_Vectors.Append (Allowed_Formats, To_String_Type ("text"));
      Strings.Allow_Values (Format_Option, Allowed => Allowed_Formats);

      --  -----------------------------------------------------------------------
      --  Scenario B — tag command constraints
      --  -----------------------------------------------------------------------

      --  Tag name: non-empty, must start with "svc-"           (FUNC-CS-005)
      Strings.Require_Non_Empty (Tag_Name_Arg);
      Strings.Require_Prefix (Tag_Name_Arg, Prefix => To_String_Type ("svc-"));

      --  Output path: must end with ".log", must contain "/"   (FUNC-CS-005)
      Strings.Require_Suffix (Output_Option, Suffix => To_String_Type (".log"));
      Strings.Require_Substring (Output_Option, Substring => To_String_Type ("/"));

   end Register_All;

end Constrained_Strings_Demo_Types;
