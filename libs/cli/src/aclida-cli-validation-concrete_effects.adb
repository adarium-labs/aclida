-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Concrete_Effects - Built-in Effect Types
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-013)

with Aclida.CLI.Text_Seam;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Validation.Descriptions;

package body Aclida.CLI.Validation.Concrete_Effects is

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   package Dsc renames Aclida.CLI.Validation.Descriptions;

   ---------------------------------------------------------------------------
   --  Helper: Create Argument List String
   ---------------------------------------------------------------------------

   --  The display form of an argument ("--long" / "<name>") in single quotes.
   function Quoted_Name (Argument : Argument_Access) return Aclida.UTF_8.UTF_8_String
   is ("'" & Args.Get_Display_Name (Argument) & "'");

   --  Comma-separated list of the quoted names of the first Count arguments: "'--a', '--b'".
   function Format_Argument_List (Arguments : Argument_Access_Array; Count : Natural) return Aclida.UTF_8.UTF_8_String
   is (if Count = 0
       then ""
       elsif Count = 1
       then Quoted_Name (Arguments (1))
       else Format_Argument_List (Arguments, Count - 1) & ", " & Quoted_Name (Arguments (Count)))
   with Pre => Arguments'First = 1 and then Count <= Arguments'Last, Subprogram_Variant => (Decreases => Count);

   --  The same list restricted to the arguments whose presence equals Wanted_Present.
   function Format_Selected_List
     (Arguments      : Argument_Access_Array;
      Count          : Natural;
      Is_Present     : not null Eff_If.Argument_Present_Function;
      Wanted_Present : Boolean) return Aclida.UTF_8.UTF_8_String
   is (if Count = 0
       then ""
       else
         (declare
            Prefix : constant Aclida.UTF_8.UTF_8_String :=
              Format_Selected_List (Arguments, Count - 1, Is_Present, Wanted_Present);
          begin
            (if Is_Present (Arguments (Count)) /= Wanted_Present
             then Prefix
             elsif Prefix'Length = 0
             then Quoted_Name (Arguments (Count))
             else Prefix & ", " & Quoted_Name (Arguments (Count)))))
   with Pre => Arguments'First = 1 and then Count <= Arguments'Last, Subprogram_Variant => (Decreases => Count);

   ---------------------------------------------------------------------------
   --  Must_Have_Effect Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Must_Have_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Validation_Result
   is
      pragma Unreferenced (Get_Value);
      Missing_Count : Natural := 0;
   begin
      --  Count the required arguments that are missing
      for I in 1 .. Self.Count loop
         if not Is_Present (Self.Arguments (I)) then
            Missing_Count := Missing_Count + 1;
         end if;
      end loop;

      --  If any are missing, return failure
      if Missing_Count > 0 then
         --  FUNC-I18N-006 (§4.6.R, ctxt "error"): full ngettext tuple; the
         --  joined option list travels as one parameter.  Default is the
         --  historical count-driven composition (byte-identical, D4).
         declare
            Plural  : constant String := (if Missing_Count > 1 then "s" else "");
            Verb    : constant String := (if Missing_Count > 1 then "are" else "is");
            Missing : constant Aclida.UTF_8.UTF_8_String :=
              Format_Selected_List (Self.Arguments, Self.Count, Is_Present, Wanted_Present => False);
            Default : constant Aclida.UTF_8.UTF_8_String :=
              "the option" & Plural & " " & Missing & " " & Verb & " required";
         begin
            return
              Aclida.CLI.Validation.Validation_Failure
                (I18n_Calls.Tr_Plural
                   (Msgid        => "the option {0} is required",
                    Msgid_Plural => "the options {0} are required",
                    Ctxt         => "error",
                    N            => Missing_Count,
                    Params       => [1 => I18n_Calls.To_Param (Missing)],
                    Default      => Default));
         end;
      end if;

      return Aclida.CLI.Validation.Validation_Success;
   end Evaluate;

   function Render_Text (Self : Must_Have_Effect) return Aclida.UTF_8.UTF_8_String is
   begin
      if Self.Count = 0 then
         --  I18N-LOCALIZATION (§4.6.R, ctxt "error").
         return I18n_Calls.Tr ("no requirements", "error");
      elsif Self.Count = 1 then
         --  §4.6.R (D4 identity): the display name ("--long" / "<name>")
         --  travels as the parameter, the quotes stay inside the msgid.
         return
           I18n_Calls.Tr_Template
             (Msgid   => "'{0}' must be present",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Args.Get_Display_Name (Self.Arguments (1)))],
              Default => Quoted_Name (Self.Arguments (1)) & " must be present");
      else
         --  §4.6.R (D4): the joined list is framework-composed (each name
         --  passes through as-is) and travels as one parameter — same
         --  limitation as the suggestion list (§4.6.G).
         return
           I18n_Calls.Tr_Template
             (Msgid   => "options {0} must be present",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Format_Argument_List (Self.Arguments, Self.Count))],
              Default => "options " & Format_Argument_List (Self.Arguments, Self.Count) & " must be present");
      end if;
   end Render_Text;

   overriding
   function To_String (Self : Must_Have_Effect) return Aclida.UTF_8.UTF_8_String is
   begin
      return Render_Text (Self);
   end To_String;

   overriding
   function Get_Referenced_Arguments (Self : Must_Have_Effect) return String_Type_Array is
      Result : String_Type_Array;
   begin
      for I in 1 .. Self.Count loop
         Eff_If.Text_Vectors.Append (Result, Args.Get_Long_Name (Self.Arguments (I)));
      end loop;
      return Result;
   end Get_Referenced_Arguments;

   ---------------------------------------------------------------------------
   --  Must_Have_One_Effect Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Must_Have_One_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Validation_Result
   is
      pragma Unreferenced (Get_Value);
   begin
      --  Check if at least one argument is present
      for I in 1 .. Self.Count loop
         if Is_Present (Self.Arguments (I)) then
            return Aclida.CLI.Validation.Validation_Success;
         end if;
      end loop;

      --  None present - failure
      --  I18N-LOCALIZATION (§4.6.R, D4): the capitalized evaluation variant
      --  is its own msgid (the lowercase To_String description below is a
      --  distinct one — both pinned by the i18n sweep goldens).
      return
        Aclida.CLI.Validation.Validation_Failure
          (I18n_Calls.Tr_Template
             (Msgid   => "at least one of the options {0} is required",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Format_Argument_List (Self.Arguments, Self.Count))],
              Default =>
                "at least one of the options " & Format_Argument_List (Self.Arguments, Self.Count) & " is required"));
   end Evaluate;

   function Render_Text (Self : Must_Have_One_Effect) return Aclida.UTF_8.UTF_8_String is
   begin
      --  I18N-LOCALIZATION (§4.6.R, D4): lowercase condition-description
      --  msgid, distinct from the capitalized evaluation message.
      return
        I18n_Calls.Tr_Template
          (Msgid   => "at least one of {0} must be present",
           Ctxt    => "error",
           Params  => [1 => I18n_Calls.To_Param (Format_Argument_List (Self.Arguments, Self.Count))],
           Default => "at least one of " & Format_Argument_List (Self.Arguments, Self.Count) & " must be present");
   end Render_Text;

   overriding
   function To_String (Self : Must_Have_One_Effect) return Aclida.UTF_8.UTF_8_String is
   begin
      return Render_Text (Self);
   end To_String;

   overriding
   function Get_Referenced_Arguments (Self : Must_Have_One_Effect) return String_Type_Array is
      Result : String_Type_Array;
   begin
      for I in 1 .. Self.Count loop
         Eff_If.Text_Vectors.Append (Result, Args.Get_Long_Name (Self.Arguments (I)));
      end loop;
      return Result;
   end Get_Referenced_Arguments;

   ---------------------------------------------------------------------------
   --  Must_Not_Have_Effect Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Must_Not_Have_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Validation_Result
   is
      pragma Unreferenced (Get_Value);
      Present_Count : Natural := 0;
   begin
      --  Count the forbidden arguments that are present
      for I in 1 .. Self.Count loop
         if Is_Present (Self.Arguments (I)) then
            Present_Count := Present_Count + 1;
         end if;
      end loop;

      --  If any are present, return failure
      if Present_Count > 0 then
         --  FUNC-I18N-006 (§4.6.R, ctxt "error"): full ngettext tuple;
         --  joined list as one parameter.  Default is the historical
         --  count-driven composition (byte-identical, D4).
         declare
            Plural       : constant String := (if Present_Count > 1 then "s" else "");
            Verb         : constant String := (if Present_Count > 1 then "are" else "is");
            Present_Args : constant Aclida.UTF_8.UTF_8_String :=
              Format_Selected_List (Self.Arguments, Self.Count, Is_Present, Wanted_Present => True);
            Default      : constant Aclida.UTF_8.UTF_8_String :=
              "the option" & Plural & " " & Present_Args & " " & Verb & " not allowed";
         begin
            return
              Aclida.CLI.Validation.Validation_Failure
                (I18n_Calls.Tr_Plural
                   (Msgid        => "the option {0} is not allowed",
                    Msgid_Plural => "the options {0} are not allowed",
                    Ctxt         => "error",
                    N            => Present_Count,
                    Params       => [1 => I18n_Calls.To_Param (Present_Args)],
                    Default      => Default));
         end;
      end if;

      return Aclida.CLI.Validation.Validation_Success;
   end Evaluate;

   function Render_Text (Self : Must_Not_Have_Effect) return Aclida.UTF_8.UTF_8_String is
   begin
      if Self.Count = 1 then
         --  §4.6.R (D4 identity): display name as parameter, quotes in msgid.
         return
           I18n_Calls.Tr_Template
             (Msgid   => "'{0}' must not be present",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Args.Get_Display_Name (Self.Arguments (1)))],
              Default => Quoted_Name (Self.Arguments (1)) & " must not be present");
      else
         --  §4.6.R (D4): joined list as one parameter (§4.6.G limitation).
         return
           I18n_Calls.Tr_Template
             (Msgid   => "options {0} must not be present",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Format_Argument_List (Self.Arguments, Self.Count))],
              Default => "options " & Format_Argument_List (Self.Arguments, Self.Count) & " must not be present");
      end if;
   end Render_Text;

   overriding
   function To_String (Self : Must_Not_Have_Effect) return Aclida.UTF_8.UTF_8_String is
   begin
      return Render_Text (Self);
   end To_String;

   overriding
   function Get_Referenced_Arguments (Self : Must_Not_Have_Effect) return String_Type_Array is
      Result : String_Type_Array;
   begin
      for I in 1 .. Self.Count loop
         Eff_If.Text_Vectors.Append (Result, Args.Get_Long_Name (Self.Arguments (I)));
      end loop;
      return Result;
   end Get_Referenced_Arguments;

   ---------------------------------------------------------------------------
   --  Fail_Effect Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Fail_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Validation_Result
   is
      pragma Unreferenced (Is_Present, Get_Value);
   begin
      if Aclida.UTF_8_Storage.Length (Self.Custom_Message) > 0 then
         return Aclida.CLI.Validation.Validation_Failure (Aclida.UTF_8_Storage.Value (Self.Custom_Message));
      else
         --  I18N-LOCALIZATION (§4.6.R, ctxt "error").  (The To_String
         --  "unconditional failure" below is NOT routed: internal sentinel.)
         return
           Aclida.CLI.Validation.Validation_Failure
             (I18n_Calls.Tr ("the command line does not satisfy a constraint", "error"));
      end if;
   end Evaluate;

   function Render_Text (Self : Fail_Effect) return Aclida.UTF_8.UTF_8_String is
   begin
      if Aclida.UTF_8_Storage.Length (Self.Custom_Message) > 0 then
         return Aclida.UTF_8_Storage.Value (Self.Custom_Message);
      else
         --  EXCLUSION (I18N-LOCALIZATION): "unconditional failure" is an
         --  INTERNAL sentinel compared byte-exactly by
         --  Typed_Rules.Generate_Auto_Message to detect the Fail effect;
         --  translating it would silently break that comparison.  It must
         --  stay untranslated (documented exclusion, tech-spec §4.6).
         return "unconditional failure";
      end if;
   end Render_Text;

   overriding
   function To_String (Self : Fail_Effect) return Aclida.UTF_8.UTF_8_String is
   begin
      return Render_Text (Self);
   end To_String;

   overriding
   function Get_Referenced_Arguments (Self : Fail_Effect) return String_Type_Array is
      pragma Unreferenced (Self);
      Empty : String_Type_Array;
   begin
      return Empty;
   end Get_Referenced_Arguments;

   ---------------------------------------------------------------------------
   --  And_Effect Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : And_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Validation_Result
   is
      use Aclida.CLI.Validation.Single_Results;

      Left_Result  : constant Validation_Result := Self.Left.Evaluate (Is_Present, Get_Value);
      Right_Result : constant Validation_Result := Self.Right.Evaluate (Is_Present, Get_Value);
   begin
      --  If both succeed, return success
      if Is_Success (Left_Result) and then Is_Success (Right_Result) then
         return Aclida.CLI.Validation.Validation_Success;
      end if;

      --  Otherwise combine error messages
      if Is_Failure (Left_Result) and then Is_Failure (Right_Result) then
         declare
            Left_Err  : constant Aclida.Errors.String_Error := Get_Error (Left_Result);
            Right_Err : constant Aclida.Errors.String_Error := Get_Error (Right_Result);
         begin
            return
              Aclida.CLI.Validation.Validation_Failure
                (Aclida.CLI.Text_Seam.Message_Text_Of (Aclida.CLI.Text_Seam.Error_Text (Left_Err))
                 & "; "
                 & Aclida.CLI.Text_Seam.Message_Text_Of (Aclida.CLI.Text_Seam.Error_Text (Right_Err)));
         end;
      elsif Is_Failure (Left_Result) then
         return Left_Result;
      else
         return Right_Result;
      end if;
   end Evaluate;

   function Render_Text (Self : And_Effect) return Aclida.UTF_8.UTF_8_String is
   begin
      return "(" & Self.Left.To_String & ") and (" & Self.Right.To_String & ")";
   end Render_Text;

   overriding
   function To_String (Self : And_Effect) return Aclida.UTF_8.UTF_8_String is
   begin
      return Render_Text (Self);
   end To_String;

   overriding
   function Get_Referenced_Arguments (Self : And_Effect) return String_Type_Array is
      use type Eff_If.String_Type_Array;
      Left_Args  : constant String_Type_Array := Self.Left.Get_Referenced_Arguments;
      Right_Args : constant String_Type_Array := Self.Right.Get_Referenced_Arguments;
   begin
      --  Combine both arrays
      return Left_Args & Right_Args;
   end Get_Referenced_Arguments;

   ---------------------------------------------------------------------------
   --  Factory Functions
   ---------------------------------------------------------------------------

   --  The effects are sized by their argument count and built in one
   --  aggregate: no object with a not-null component is default-initialised
   --  (AoRTE, KI-030).  The aggregate slides the argument array to 1 .. Count.

   function Must_Have (Required_Arguments : Argument_Access_Array) return Effect_Interface_Ref
   is (new Must_Have_Effect'(Count => Required_Arguments'Length, Arguments => Required_Arguments));

   function Must_Have_One (Required_Arguments : Argument_Access_Array) return Effect_Interface_Ref
   is (new Must_Have_One_Effect'(Count => Required_Arguments'Length, Arguments => Required_Arguments));

   function Must_Not_Have (Forbidden_Arguments : Argument_Access_Array) return Effect_Interface_Ref
   is (new Must_Not_Have_Effect'(Count => Forbidden_Arguments'Length, Arguments => Forbidden_Arguments));

   function Fail return Effect_Interface_Ref is
   begin
      return new Fail_Effect;
   end Fail;

   function Fail_With_Message (Message : Aclida.UTF_8.UTF_8_String) return Effect_Interface_Ref is
   begin
      return new Fail_Effect'(Custom_Message => Aclida.UTF_8_Storage.To_Stored (Message));
   end Fail_With_Message;

   function Make_And_Effect (Left : Effect_Interface_Ref; Right : Effect_Interface_Ref) return Effect_Interface_Ref is
   begin
      return new And_Effect'(Left => Left, Right => Right);
   end Make_And_Effect;

   ---------------------------------------------------------------------------
   --  Or_Effect Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Or_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Validation_Result
   is
      use Aclida.CLI.Validation.Single_Results;

      Left_Result  : constant Validation_Result := Self.Left.Evaluate (Is_Present, Get_Value);
      Right_Result : constant Validation_Result := Self.Right.Evaluate (Is_Present, Get_Value);
   begin
      --  If either succeeds, return success
      if Is_Success (Left_Result) or else Is_Success (Right_Result) then
         return Aclida.CLI.Validation.Validation_Success;
      end if;

      --  Both failed - combine error messages
      declare
         Left_Err  : constant Aclida.Errors.String_Error := Get_Error (Left_Result);
         Right_Err : constant Aclida.Errors.String_Error := Get_Error (Right_Result);
      begin
         --  I18N-LOCALIZATION (§4.6.R, D4): one whole template carrying the
         --  two already-translated branch messages (identity composition
         --  below is byte-identical).
         return
           Aclida.CLI.Validation.Validation_Failure
             (I18n_Calls.Tr_Template
                (Msgid   => "at least one of these conditions must be true: ({0}) or ({1})",
                 Ctxt    => "error",
                 Params  =>
                   [I18n_Calls.To_Param
                      (Aclida.CLI.I18n.Call_Sites.Opaque
                         (Aclida.CLI.Text_Seam.Message_Text_Of (Aclida.CLI.Text_Seam.Error_Text (Left_Err)))),
                    I18n_Calls.To_Param
                      (Aclida.CLI.I18n.Call_Sites.Opaque
                         (Aclida.CLI.Text_Seam.Message_Text_Of (Aclida.CLI.Text_Seam.Error_Text (Right_Err))))],
                 Default =>
                   "at least one of these conditions must be true: ("
                   & Aclida.CLI.Text_Seam.Message_Text_Of (Aclida.CLI.Text_Seam.Error_Text (Left_Err))
                   & ") or ("
                   & Aclida.CLI.Text_Seam.Message_Text_Of (Aclida.CLI.Text_Seam.Error_Text (Right_Err))
                   & ")"));
      end;
   end Evaluate;

   function Render_Text (Self : Or_Effect) return Aclida.UTF_8.UTF_8_String is
   begin
      return "(" & Self.Left.To_String & ") or (" & Self.Right.To_String & ")";
   end Render_Text;

   overriding
   function To_String (Self : Or_Effect) return Aclida.UTF_8.UTF_8_String is
   begin
      return Render_Text (Self);
   end To_String;

   overriding
   function Get_Referenced_Arguments (Self : Or_Effect) return String_Type_Array is
      use type Eff_If.String_Type_Array;
      Left_Args  : constant String_Type_Array := Self.Left.Get_Referenced_Arguments;
      Right_Args : constant String_Type_Array := Self.Right.Get_Referenced_Arguments;
   begin
      --  Combine both arrays
      return Left_Args & Right_Args;
   end Get_Referenced_Arguments;

   function Make_Or_Effect (Left : Effect_Interface_Ref; Right : Effect_Interface_Ref) return Effect_Interface_Ref is
   begin
      return new Or_Effect'(Left => Left, Right => Right);
   end Make_Or_Effect;

   ---------------------------------------------------------------------------
   --  Involved Arguments (ADR-0030)  @relation(FUNC-DIAG-007)
   ---------------------------------------------------------------------------

   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;

   --  The required arguments that are absent.
   overriding
   procedure Collect_Involved
     (Self       : Must_Have_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Into       : in out Cond_If.Involvement_List) is
   begin
      for Arg of Self.Arguments loop
         if not Is_Present (Arg) then
            Cond_If.Add (Into, Arg, Cond_If.Role_Missing);
         end if;
      end loop;
   end Collect_Involved;

   --  Every candidate (none of them is present).
   overriding
   procedure Collect_Involved
     (Self       : Must_Have_One_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Into       : in out Cond_If.Involvement_List) is
   begin
      for Arg of Self.Arguments loop
         if not Is_Present (Arg) then
            Cond_If.Add (Into, Arg, Cond_If.Role_Missing_Any);
         end if;
      end loop;
   end Collect_Involved;

   --  The forbidden arguments that are present.
   overriding
   procedure Collect_Involved
     (Self       : Must_Not_Have_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Into       : in out Cond_If.Involvement_List) is
   begin
      for Arg of Self.Arguments loop
         if Is_Present (Arg) then
            Cond_If.Add (Into, Arg, Cond_If.Role_Forbidden);
         end if;
      end loop;
   end Collect_Involved;

   --  None present: every candidate; more than one: the present ones.
   overriding
   procedure Collect_Involved
     (Self       : Must_Have_Exactly_One_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Into       : in out Cond_If.Involvement_List)
   is
      Present_Count : Natural := 0;
   begin
      for Arg of Self.Arguments loop
         if Is_Present (Arg) then
            Present_Count := Present_Count + 1;
         end if;
      end loop;
      if Present_Count = 0 then
         for Arg of Self.Arguments loop
            Cond_If.Add (Into, Arg, Cond_If.Role_Missing_Any);
         end loop;
      elsif Present_Count > 1 then
         for Arg of Self.Arguments loop
            if Is_Present (Arg) then
               Cond_If.Add (Into, Arg, Cond_If.Role_Present);
            end if;
         end loop;
      end if;
   end Collect_Involved;

   overriding
   procedure Collect_Involved
     (Self : And_Effect; Is_Present : not null Eff_If.Argument_Present_Function; Into : in out Cond_If.Involvement_List)
   is
   begin
      Eff_If.Collect_Involved (Self.Left.all, Is_Present, Into);
      Eff_If.Collect_Involved (Self.Right.all, Is_Present, Into);
   end Collect_Involved;

   overriding
   procedure Collect_Involved
     (Self : Or_Effect; Is_Present : not null Eff_If.Argument_Present_Function; Into : in out Cond_If.Involvement_List)
   is
   begin
      Eff_If.Collect_Involved (Self.Left.all, Is_Present, Into);
      Eff_If.Collect_Involved (Self.Right.all, Is_Present, Into);
   end Collect_Involved;

   ---------------------------------------------------------------------------
   --  Must_Have_Exactly_One_Effect Implementation  @relation(FUNC-VAL-003)
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Must_Have_Exactly_One_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Validation_Result
   is
      pragma Unreferenced (Get_Value);
      Present_Count : Natural := 0;
   begin
      for Arg of Self.Arguments loop
         if Is_Present (Arg) then
            Present_Count := Present_Count + 1;
         end if;
      end loop;

      if Present_Count = 0 then
         --  The Must_Have_One message (same msgid, same text).
         return
           Aclida.CLI.Validation.Validation_Failure
             (I18n_Calls.Tr_Template
                (Msgid   => "at least one of the options {0} is required",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Format_Argument_List (Self.Arguments, Self.Count))],
                 Default =>
                   "at least one of the options "
                   & Format_Argument_List (Self.Arguments, Self.Count)
                   & " is required"));
      elsif Present_Count > 1 then
         --  I18N-LOCALIZATION (ctxt "error"): the joined candidate list
         --  travels as one parameter (§4.6.G limitation).
         return
           Aclida.CLI.Validation.Validation_Failure
             (I18n_Calls.Tr_Template
                (Msgid   => "options {0} cannot be used together",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Format_Argument_List (Self.Arguments, Self.Count))],
                 Default =>
                   "options " & Format_Argument_List (Self.Arguments, Self.Count) & " cannot be used together"));
      end if;

      return Aclida.CLI.Validation.Validation_Success;
   end Evaluate;

   function Render_Text (Self : Must_Have_Exactly_One_Effect) return Aclida.UTF_8.UTF_8_String is
   begin
      --  I18N-LOCALIZATION (ctxt "error"): lowercase description, like
      --  the Must_Have_One one.
      return
        I18n_Calls.Tr_Template
          (Msgid   => "exactly one of {0} must be present",
           Ctxt    => "error",
           Params  => [1 => I18n_Calls.To_Param (Format_Argument_List (Self.Arguments, Self.Count))],
           Default => "exactly one of " & Format_Argument_List (Self.Arguments, Self.Count) & " must be present");
   end Render_Text;

   overriding
   function To_String (Self : Must_Have_Exactly_One_Effect) return Aclida.UTF_8.UTF_8_String is
   begin
      return Render_Text (Self);
   end To_String;

   overriding
   function Get_Referenced_Arguments (Self : Must_Have_Exactly_One_Effect) return String_Type_Array is
      Result : String_Type_Array;
   begin
      for I in 1 .. Self.Count loop
         Eff_If.Text_Vectors.Append (Result, Args.Get_Long_Name (Self.Arguments (I)));
      end loop;
      return Result;
   end Get_Referenced_Arguments;

   function Must_Have_Exactly_One (Candidate_Arguments : Argument_Access_Array) return Effect_Interface_Ref
   is (new Must_Have_Exactly_One_Effect'(Count => Candidate_Arguments'Length, Arguments => Candidate_Arguments));

   ---------------------------------------------------------------------------
   --  Structural Description (ADR-0033 §9)  @relation(FUNC-VAL-014)
   ---------------------------------------------------------------------------

   --  The handles of a list, in order.
   function Handles (List : Argument_Access_Array) return Dsc.Handle_Vectors.Vector is
      Result : Dsc.Handle_Vectors.Vector;
   begin
      for Arg of List loop
         Dsc.Handle_Vectors.Append (Result, Arg);
      end loop;
      return Result;
   end Handles;

   overriding
   procedure Describe (Self : Must_Have_Effect; Into : in out Eff_If.Description) is
   begin
      Into := Dsc.Must_Have (Handles (Self.Arguments));
   end Describe;

   overriding
   procedure Describe (Self : Must_Have_One_Effect; Into : in out Eff_If.Description) is
   begin
      Into := Dsc.Must_Have_One (Handles (Self.Arguments));
   end Describe;

   overriding
   procedure Describe (Self : Must_Have_Exactly_One_Effect; Into : in out Eff_If.Description) is
   begin
      Into := Dsc.Exactly_One (Handles (Self.Arguments));
   end Describe;

   overriding
   procedure Describe (Self : Must_Not_Have_Effect; Into : in out Eff_If.Description) is
   begin
      Into := Dsc.Must_Not_Have (Handles (Self.Arguments));
   end Describe;

   overriding
   procedure Describe (Self : Fail_Effect; Into : in out Eff_If.Description) is
   begin
      Into := Dsc.Fail (Aclida.UTF_8_Storage.Value (Self.Custom_Message));
   end Describe;

   overriding
   procedure Describe (Self : And_Effect; Into : in out Eff_If.Description) is
   begin
      Into := Dsc.Conjoin (Eff_If.Describe_Ref (Self.Left), Eff_If.Describe_Ref (Self.Right));
   end Describe;

   overriding
   procedure Describe (Self : Or_Effect; Into : in out Eff_If.Description) is
   begin
      Into := Dsc.Disjoin (Eff_If.Describe_Ref (Self.Left), Eff_If.Describe_Ref (Self.Right));
   end Describe;
end Aclida.CLI.Validation.Concrete_Effects;
