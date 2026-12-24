-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Concrete_Conditions - Built-in Condition Types
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-012)

with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Text_Seam;
with Aclida.CLI.Validation.Descriptions;
with String_Types; use String_Types;

package body Aclida.CLI.Validation.Concrete_Conditions is

   use type Cond_If.Condition_Outcome;

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;
   package Dsc renames Aclida.CLI.Validation.Descriptions;

   ---------------------------------------------------------------------------
   --  Present_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Present_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      pragma Unreferenced (Get_Value);
   begin
      return Is_Present (Self.Target);
   end Evaluate;

   overriding
   function To_String (Self : Present_Condition) return Aclida.UTF_8.UTF_8_String is
      Name : constant Aclida.UTF_8.UTF_8_String := Aclida.CLI.Arguments.Get_Display_Name (Self.Target);
   begin
      --  I18N-LOCALIZATION (§4.6.S, ctxt "error", D4 identity): surfaces in
      --  typed-rule " when …" contexts.
      return
        Aclida.CLI.Text_Seam.Message_Text_Of
          (String_Types.To_String_Type
             (I18n_Calls.Tr_Template
                (Msgid   => "'{0}' is present",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Name)))],
                 Default => Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type ("'" & Name & "' is present")))));
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : Present_Condition) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.CLI.Arguments.Get_Long_Name (Self.Target);
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Absent_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Absent_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      pragma Unreferenced (Get_Value);
   begin
      return not Is_Present (Self.Target);
   end Evaluate;

   overriding
   function To_String (Self : Absent_Condition) return Aclida.UTF_8.UTF_8_String is
      Name : constant Aclida.UTF_8.UTF_8_String := Aclida.CLI.Arguments.Get_Display_Name (Self.Target);
   begin
      --  I18N-LOCALIZATION (§4.6.S, ctxt "error", D4 identity).
      return
        Aclida.CLI.Text_Seam.Message_Text_Of
          (String_Types.To_String_Type
             (I18n_Calls.Tr_Template
                (Msgid   => "'{0}' is absent",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Name)))],
                 Default => Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type ("'" & Name & "' is absent")))));
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : Absent_Condition) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.CLI.Arguments.Get_Long_Name (Self.Target);
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  And_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : And_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean is
   begin
      return Self.Left.Evaluate (Is_Present, Get_Value) and then Self.Right.Evaluate (Is_Present, Get_Value);
   end Evaluate;

   --  Kleene short-circuit: a False left side is False without evaluating the
   --  right; a True left side yields the right outcome; Unknown yields Unknown
   --  unless the right is definitely False (Track 2 A14).
   overriding
   function Evaluate_Outcome
     (Self              : And_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null) return Cond_If.Condition_Outcome
   is
      Left_Outcome : constant Cond_If.Condition_Outcome :=
        Self.Left.Evaluate_Outcome (Is_Present, Get_Value, Conversion_Failed);
   begin
      if Left_Outcome = Cond_If.Condition_False then
         return Cond_If.Condition_False;
      end if;
      declare
         Right_Outcome : constant Cond_If.Condition_Outcome :=
           Self.Right.Evaluate_Outcome (Is_Present, Get_Value, Conversion_Failed);
      begin
         if Left_Outcome = Cond_If.Condition_True then
            return Right_Outcome;
         end if;
         --  Left is Unknown: only a definitely False right resolves it.
         return
           (if Right_Outcome = Cond_If.Condition_False then Cond_If.Condition_False else Cond_If.Condition_Unknown);
      end;
   end Evaluate_Outcome;

   overriding
   function To_String (Self : And_Condition) return Aclida.UTF_8.UTF_8_String is
   begin
      return "(" & Self.Left.To_String & ") and (" & Self.Right.To_String & ")";
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : And_Condition) return Aclida.UTF_8.UTF_8_String is
   begin
      --  Return the primary option from the left condition
      return Self.Left.Get_Primary_Option_Name;
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Or_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Or_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean is
   begin
      return Self.Left.Evaluate (Is_Present, Get_Value) or else Self.Right.Evaluate (Is_Present, Get_Value);
   end Evaluate;

   --  Kleene short-circuit: a True left side is True without evaluating the
   --  right; a False left side yields the right outcome; Unknown yields Unknown
   --  unless the right is definitely True (Track 2 A14).
   overriding
   function Evaluate_Outcome
     (Self              : Or_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null) return Cond_If.Condition_Outcome
   is
      Left_Outcome : constant Cond_If.Condition_Outcome :=
        Self.Left.Evaluate_Outcome (Is_Present, Get_Value, Conversion_Failed);
   begin
      if Left_Outcome = Cond_If.Condition_True then
         return Cond_If.Condition_True;
      end if;
      declare
         Right_Outcome : constant Cond_If.Condition_Outcome :=
           Self.Right.Evaluate_Outcome (Is_Present, Get_Value, Conversion_Failed);
      begin
         if Left_Outcome = Cond_If.Condition_False then
            return Right_Outcome;
         end if;
         --  Left is Unknown: only a definitely True right resolves it.
         return (if Right_Outcome = Cond_If.Condition_True then Cond_If.Condition_True else Cond_If.Condition_Unknown);
      end;
   end Evaluate_Outcome;

   overriding
   function To_String (Self : Or_Condition) return Aclida.UTF_8.UTF_8_String is
   begin
      return "(" & Self.Left.To_String & ") or (" & Self.Right.To_String & ")";
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : Or_Condition) return Aclida.UTF_8.UTF_8_String is
   begin
      return Self.Left.Get_Primary_Option_Name;
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Not_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Not_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean is
   begin
      return not Self.Inner.Evaluate (Is_Present, Get_Value);
   end Evaluate;

   --  Unknown negates to Unknown (Track 2 A14).
   overriding
   function Evaluate_Outcome
     (Self              : Not_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null) return Cond_If.Condition_Outcome
   is
      Inner_Outcome : constant Cond_If.Condition_Outcome :=
        Self.Inner.Evaluate_Outcome (Is_Present, Get_Value, Conversion_Failed);
   begin
      case Inner_Outcome is
         when Cond_If.Condition_True    =>
            return Cond_If.Condition_False;

         when Cond_If.Condition_False   =>
            return Cond_If.Condition_True;

         when Cond_If.Condition_Unknown =>
            return Cond_If.Condition_Unknown;
      end case;
   end Evaluate_Outcome;

   overriding
   function To_String (Self : Not_Condition) return Aclida.UTF_8.UTF_8_String is
      Inner : constant Aclida.UTF_8.UTF_8_String := Self.Inner.To_String;
   begin
      --  I18N-LOCALIZATION (§4.6.S, ctxt "error", D4 identity): the parens
      --  are part of the template (structural condition syntax).
      return
        Aclida.CLI.Text_Seam.Message_Text_Of
          (String_Types.To_String_Type
             (I18n_Calls.Tr_Template
                (Msgid   => "not ({0})",
                 Ctxt    => "error",
                 Params  => [1 => I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (Inner)))],
                 Default => Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type ("not (" & Inner & ")")))));
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : Not_Condition) return Aclida.UTF_8.UTF_8_String is
   begin
      return Self.Inner.Get_Primary_Option_Name;
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Always_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Always_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      pragma Unreferenced (Self, Is_Present, Get_Value);
   begin
      return True;
   end Evaluate;

   overriding
   function To_String (Self : Always_Condition) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      --  I18N-LOCALIZATION (§4.6.S, ctxt "error"): surfaces in
      --  " when always" contexts.
      return Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (I18n_Calls.Tr ("always", "error")));
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : Always_Condition) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "";
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Never_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Never_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      pragma Unreferenced (Self, Is_Present, Get_Value);
   begin
      return False;
   end Evaluate;

   overriding
   function To_String (Self : Never_Condition) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      --  I18N-LOCALIZATION (§4.6.S, ctxt "error").
      return Aclida.CLI.Text_Seam.Message_Text_Of (To_String_Type (I18n_Calls.Tr ("never", "error")));
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : Never_Condition) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "";
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Factory Functions
   ---------------------------------------------------------------------------

   function Present (Option_Instance : Argument_Access) return Condition_Interface_Ref is
   begin
      return new Present_Condition'(Target => Option_Instance);
   end Present;

   function Absent (Option_Instance : Argument_Access) return Condition_Interface_Ref is
   begin
      return new Absent_Condition'(Target => Option_Instance);
   end Absent;

   function Make_And_Condition
     (Left : Condition_Interface_Ref; Right : Condition_Interface_Ref) return Condition_Interface_Ref is
   begin
      return new And_Condition'(Left => Left, Right => Right);
   end Make_And_Condition;

   function Make_Or_Condition
     (Left : Condition_Interface_Ref; Right : Condition_Interface_Ref) return Condition_Interface_Ref is
   begin
      return new Or_Condition'(Left => Left, Right => Right);
   end Make_Or_Condition;

   function Make_Not_Condition (Inner : Condition_Interface_Ref) return Condition_Interface_Ref is
   begin
      return new Not_Condition'(Inner => Inner);
   end Make_Not_Condition;

   function Always return Condition_Interface_Ref is
   begin
      return new Always_Condition;
   end Always;

   function Never return Condition_Interface_Ref is
   begin
      return new Never_Condition;
   end Never;

   ---------------------------------------------------------------------------
   --  Involved Arguments (ADR-0030)  @relation(FUNC-DIAG-007)
   ---------------------------------------------------------------------------

   --  Appends every involvement of From to Into, in order (Add keeps a
   --  duplicate out).
   procedure Append_All (Into : in out Cond_If.Involvement_List; From : Cond_If.Involvement_List) is
   begin
      for I in 1 .. Cond_If.Length (From) loop
         Cond_If.Add (Into, Argument_Access (Cond_If.Element (From, I).Arg), Cond_If.Element (From, I).Role);
      end loop;
   end Append_All;

   --  Each node names the witnesses of its own outcome (D-i, lot 1b); a
   --  parent merges only the contributions that its outcome relies on.

   overriding
   function Explain
     (Self              : Present_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome
   is
      pragma Unreferenced (Get_Value, Conversion_Failed);
   begin
      if Is_Present (Self.Target) then
         Cond_If.Add (Into, Self.Target, Cond_If.Role_Present);
         return Cond_If.Condition_True;
      end if;
      Cond_If.Add (Into, Self.Target, Cond_If.Role_Absent);
      return Cond_If.Condition_False;
   end Explain;

   overriding
   function Explain
     (Self              : Absent_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome
   is
      pragma Unreferenced (Get_Value, Conversion_Failed);
   begin
      if Is_Present (Self.Target) then
         Cond_If.Add (Into, Self.Target, Cond_If.Role_Present);
         return Cond_If.Condition_False;
      end if;
      Cond_If.Add (Into, Self.Target, Cond_If.Role_Absent);
      return Cond_If.Condition_True;
   end Explain;

   --  Kleene short-circuit as Evaluate_Outcome.  True merges both sides; False
   --  merges the False right side (a False left side ends the explanation
   --  first, so the right side is then never evaluated).
   overriding
   function Explain
     (Self              : And_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome
   is
      Left_Into    : Cond_If.Involvement_List;
      Right_Into   : Cond_If.Involvement_List;
      Left_Outcome : constant Cond_If.Condition_Outcome :=
        Self.Left.Explain (Is_Present, Get_Value, Conversion_Failed, Left_Into);
   begin
      if Left_Outcome = Cond_If.Condition_False then
         Append_All (Into, Left_Into);
         return Cond_If.Condition_False;
      end if;
      declare
         Right_Outcome : constant Cond_If.Condition_Outcome :=
           Self.Right.Explain (Is_Present, Get_Value, Conversion_Failed, Right_Into);
         Outcome       : constant Cond_If.Condition_Outcome :=
           (if Left_Outcome = Cond_If.Condition_True
            then Right_Outcome
            elsif Right_Outcome = Cond_If.Condition_False
            then Cond_If.Condition_False
            else Cond_If.Condition_Unknown);
      begin
         if Outcome = Cond_If.Condition_True then
            Append_All (Into, Left_Into);
            Append_All (Into, Right_Into);
         elsif Outcome = Cond_If.Condition_False then
            Append_All (Into, Right_Into);
         end if;
         return Outcome;
      end;
   end Explain;

   --  Kleene short-circuit as Evaluate_Outcome.  True merges the true right
   --  side (a True left side ends the explanation first); False merges both
   --  sides.  The right side of a True left side is never evaluated.
   overriding
   function Explain
     (Self              : Or_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome
   is
      Left_Into    : Cond_If.Involvement_List;
      Right_Into   : Cond_If.Involvement_List;
      Left_Outcome : constant Cond_If.Condition_Outcome :=
        Self.Left.Explain (Is_Present, Get_Value, Conversion_Failed, Left_Into);
   begin
      if Left_Outcome = Cond_If.Condition_True then
         Append_All (Into, Left_Into);
         return Cond_If.Condition_True;
      end if;
      declare
         Right_Outcome : constant Cond_If.Condition_Outcome :=
           Self.Right.Explain (Is_Present, Get_Value, Conversion_Failed, Right_Into);
         Outcome       : constant Cond_If.Condition_Outcome :=
           (if Left_Outcome = Cond_If.Condition_False
            then Right_Outcome
            elsif Right_Outcome = Cond_If.Condition_True
            then Cond_If.Condition_True
            else Cond_If.Condition_Unknown);
      begin
         if Outcome = Cond_If.Condition_True then
            Append_All (Into, Right_Into);
         elsif Outcome = Cond_If.Condition_False then
            Append_All (Into, Left_Into);
            Append_All (Into, Right_Into);
         end if;
         return Outcome;
      end;
   end Explain;

   --  The negation keeps the witnesses of its operand's outcome, which are
   --  exactly those the negated outcome relies on.
   overriding
   function Explain
     (Self              : Not_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome
   is
      Inner_Outcome : constant Cond_If.Condition_Outcome :=
        Self.Inner.Explain (Is_Present, Get_Value, Conversion_Failed, Into);
   begin
      case Inner_Outcome is
         when Cond_If.Condition_True    =>
            return Cond_If.Condition_False;

         when Cond_If.Condition_False   =>
            return Cond_If.Condition_True;

         when Cond_If.Condition_Unknown =>
            return Cond_If.Condition_Unknown;
      end case;
   end Explain;

   ---------------------------------------------------------------------------
   --  Rule text for the diagnostics (ADR-0030)  @relation(FUNC-DIAG-007)
   ---------------------------------------------------------------------------

   function Rule_Text (Condition : Cond_If.Condition_Interface'Class) return Aclida.UTF_8.UTF_8_String is

      function Is_Group (C : Cond_If.Condition_Interface'Class) return Boolean
      is (C in And_Condition'Class or else C in Or_Condition'Class);

      --  A nested group between parentheses
      function Part (C : Cond_If.Condition_Interface'Class) return Aclida.UTF_8.UTF_8_String
      is (if Is_Group (C) then "(" & Rule_Text (C) & ")" else Rule_Text (C));

      --  Presence is implied: P tests the presence of the option that V tests
      --  by value.
      function Implied (P, V : Cond_If.Condition_Interface'Class) return Boolean
      is (P in Present_Condition'Class
          and then not (V in Present_Condition'Class)
          and then not (V in Absent_Condition'Class)
          and then not (V in Not_Condition'Class)
          and then not Is_Group (V)
          and then P.Get_Primary_Option_Name'Length > 0
          and then P.Get_Primary_Option_Name = V.Get_Primary_Option_Name);
   begin
      --  A negated presence is the absence; a double negation reads as its
      --  operand (Track 2 D-i, C.1 cas 3 and 8).
      if Condition in Not_Condition'Class then
         declare
            Inner : Cond_If.Condition_Interface'Class renames Not_Condition (Condition).Inner.all;
         begin
            if Inner in Present_Condition'Class then
               declare
                  Absence : constant Absent_Condition := (Target => Present_Condition (Inner).Target);
               begin
                  return Absence.To_String;
               end;
            elsif Inner in Not_Condition'Class then
               return Rule_Text (Not_Condition (Inner).Inner.all);
            end if;
         end;
      end if;
      if Condition in And_Condition'Class then
         declare
            L : Cond_If.Condition_Interface'Class renames And_Condition (Condition).Left.all;
            R : Cond_If.Condition_Interface'Class renames And_Condition (Condition).Right.all;
         begin
            if Implied (L, R) then
               return Rule_Text (R);
            elsif Implied (R, L) then
               return Rule_Text (L);
            end if;
            return Part (L) & " and " & Part (R);
         end;
      elsif Condition in Or_Condition'Class then
         declare
            L : Cond_If.Condition_Interface'Class renames Or_Condition (Condition).Left.all;
            R : Cond_If.Condition_Interface'Class renames Or_Condition (Condition).Right.all;
         begin
            return Part (L) & " or " & Part (R);
         end;
      end if;
      return Condition.To_String;
   end Rule_Text;

   ---------------------------------------------------------------------------
   --  Structural Description (ADR-0033 §9)  @relation(FUNC-VAL-014)
   ---------------------------------------------------------------------------

   overriding
   procedure Describe (Self : Present_Condition; Into : in out Cond_If.Description) is
   begin
      Into := Dsc.Present (Self.Target);
   end Describe;

   overriding
   procedure Describe (Self : Absent_Condition; Into : in out Cond_If.Description) is
   begin
      Into := Dsc.Absent (Self.Target);
   end Describe;

   overriding
   procedure Describe (Self : And_Condition; Into : in out Cond_If.Description) is
   begin
      Into := Dsc.Conjoin (Cond_If.Describe_Ref (Self.Left), Cond_If.Describe_Ref (Self.Right));
   end Describe;

   overriding
   procedure Describe (Self : Or_Condition; Into : in out Cond_If.Description) is
   begin
      Into := Dsc.Disjoin (Cond_If.Describe_Ref (Self.Left), Cond_If.Describe_Ref (Self.Right));
   end Describe;

   overriding
   procedure Describe (Self : Not_Condition; Into : in out Cond_If.Description) is
   begin
      Into := Dsc.Negate (Cond_If.Describe_Ref (Self.Inner));
   end Describe;

   overriding
   procedure Describe (Self : Always_Condition; Into : in out Cond_If.Description) is
      pragma Unreferenced (Self);
   begin
      Into := Dsc.Always;
   end Describe;

   overriding
   procedure Describe (Self : Never_Condition; Into : in out Cond_If.Description) is
      pragma Unreferenced (Self);
   begin
      Into := Dsc.Never;
   end Describe;

end Aclida.CLI.Validation.Concrete_Conditions;
