-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Relationships - Inter-Argument Validation (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Characters.Handling;

package body Aclida.CLI.Validation.Relationships is

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   function To_String (S : Ops.Unbounded_String) return String is
   begin
      return Ops.To_String (S);
   end To_String;

   function To_Unbounded (S : String) return Ops.Unbounded_String is
   begin
      return Ops.To_Unbounded_String (S);
   end To_Unbounded;

   --  Case-insensitive string comparison
   function Equals_Case_Insensitive (Left, Right : String) return Boolean is
   begin
      if Left'Length /= Right'Length then
         return False;
      end if;
      for I in Left'Range loop
         if Ada.Characters.Handling.To_Lower (Left (I)) /=
            Ada.Characters.Handling.To_Lower (Right (Right'First + (I - Left'First)))
         then
            return False;
         end if;
      end loop;
      return True;
   end Equals_Case_Insensitive;

   --  String comparison for numeric values
   function Compare_Numeric (Left, Right : String; Op : Count_Op) return Boolean is
      Left_Val  : Integer;
      Right_Val : Integer;
   begin
      begin
         Left_Val := Integer'Value (Left);
         Right_Val := Integer'Value (Right);
      exception
         when Constraint_Error =>
            return False;  --  Non-numeric values
      end;

      case Op is
         when Eq  => return Left_Val = Right_Val;
         when Neq => return Left_Val /= Right_Val;
         when Lt  => return Left_Val < Right_Val;
         when Le  => return Left_Val <= Right_Val;
         when Gt  => return Left_Val > Right_Val;
         when Ge  => return Left_Val >= Right_Val;
      end case;
   end Compare_Numeric;

   ---------------------------------------------------------------------------
   --  Condition Constructors (Atomic)
   ---------------------------------------------------------------------------

   function Present (Name : String) return Condition is
      Node : constant Condition_Ref := new Condition_Node'
        (Kind     => Cond_Present,
         Arg_Name => To_Unbounded (Name));
   begin
      return (Root => Node);
   end Present;

   function Absent (Name : String) return Condition is
      Node : constant Condition_Ref := new Condition_Node'
        (Kind     => Cond_Absent,
         Arg_Name => To_Unbounded (Name));
   begin
      return (Root => Node);
   end Absent;

   function Equals (Name : String; Value : String) return Condition is
      Node : constant Condition_Ref := new Condition_Node'
        (Kind      => Cond_Equals,
         Cmp_Arg   => To_Unbounded (Name),
         Cmp_Value => To_Unbounded (Value));
   begin
      return (Root => Node);
   end Equals;

   function Not_Equals (Name : String; Value : String) return Condition is
      Node : constant Condition_Ref := new Condition_Node'
        (Kind      => Cond_Not_Equals,
         Cmp_Arg   => To_Unbounded (Name),
         Cmp_Value => To_Unbounded (Value));
   begin
      return (Root => Node);
   end Not_Equals;

   function In_Set (Name : String; Values : String_Array) return Condition is
      Node : Condition_Ref;
      Count : constant Natural := Natural'Min (Values'Length, Max_Args_Per_Constraint);
      Internal_Values : String_Array (1 .. Max_Args_Per_Constraint) :=
        [others => To_Unbounded ("")];
   begin
      for I in 1 .. Count loop
         Internal_Values (I) := Values (Values'First + I - 1);
      end loop;

      Node := new Condition_Node'
        (Kind        => Cond_In_Set,
         Set_Arg     => To_Unbounded (Name),
         Values      => Internal_Values,
         Value_Count => Count);

      return (Root => Node);
   end In_Set;

   function Less_Than (Name : String; Value : String) return Condition is
      Node : constant Condition_Ref := new Condition_Node'
        (Kind      => Cond_Less_Than,
         Cmp_Arg   => To_Unbounded (Name),
         Cmp_Value => To_Unbounded (Value));
   begin
      return (Root => Node);
   end Less_Than;

   function Less_Or_Equal (Name : String; Value : String) return Condition is
      Node : constant Condition_Ref := new Condition_Node'
        (Kind      => Cond_Less_Or_Equal,
         Cmp_Arg   => To_Unbounded (Name),
         Cmp_Value => To_Unbounded (Value));
   begin
      return (Root => Node);
   end Less_Or_Equal;

   function Greater_Than (Name : String; Value : String) return Condition is
      Node : constant Condition_Ref := new Condition_Node'
        (Kind      => Cond_Greater_Than,
         Cmp_Arg   => To_Unbounded (Name),
         Cmp_Value => To_Unbounded (Value));
   begin
      return (Root => Node);
   end Greater_Than;

   function Greater_Or_Equal (Name : String; Value : String) return Condition is
      Node : constant Condition_Ref := new Condition_Node'
        (Kind      => Cond_Greater_Or_Equal,
         Cmp_Arg   => To_Unbounded (Name),
         Cmp_Value => To_Unbounded (Value));
   begin
      return (Root => Node);
   end Greater_Or_Equal;

   ---------------------------------------------------------------------------
   --  Condition Combinators
   ---------------------------------------------------------------------------

   function "and" (Left, Right : Condition) return Condition is
      Node : constant Condition_Ref := new Condition_Node'
        (Kind  => Cond_And,
         Left  => Left.Root,
         Right => Right.Root);
   begin
      return (Root => Node);
   end "and";

   function "or" (Left, Right : Condition) return Condition is
      Node : constant Condition_Ref := new Condition_Node'
        (Kind  => Cond_Or,
         Left  => Left.Root,
         Right => Right.Root);
   begin
      return (Root => Node);
   end "or";

   function "not" (C : Condition) return Condition is
      Node : constant Condition_Ref := new Condition_Node'
        (Kind  => Cond_Not,
         Inner => C.Root);
   begin
      return (Root => Node);
   end "not";

   ---------------------------------------------------------------------------
   --  Special Conditions
   ---------------------------------------------------------------------------

   function Always return Condition is
      Node : constant Condition_Ref := new Condition_Node'(Kind => Cond_Always);
   begin
      return (Root => Node);
   end Always;

   function Never return Condition is
      Node : constant Condition_Ref := new Condition_Node'(Kind => Cond_Never);
   begin
      return (Root => Node);
   end Never;

   ---------------------------------------------------------------------------
   --  Helper Conditions
   ---------------------------------------------------------------------------

   function Count_Present_Helper
     (Args : String_Array; Op : Count_Op; N : Natural) return Condition
   is
      Node : Condition_Ref;
      Count : constant Natural := Natural'Min (Args'Length, Max_Args_Per_Constraint);
      Internal_Args : String_Array (1 .. Max_Args_Per_Constraint) :=
        [others => To_Unbounded ("")];
   begin
      for I in 1 .. Count loop
         Internal_Args (I) := Args (Args'First + I - 1);
      end loop;

      Node := new Condition_Node'
        (Kind            => Cond_Count_Present,
         Count_Args      => Internal_Args,
         Count_Arg_Count => Count,
         Op              => Op,
         Target_Count    => N);

      return (Root => Node);
   end Count_Present_Helper;

   function Any_Present (Args : String_Array) return Condition is
   begin
      return Count_Present_Helper (Args, Ge, 1);
   end Any_Present;

   function All_Present (Args : String_Array) return Condition is
   begin
      return Count_Present_Helper (Args, Eq, Args'Length);
   end All_Present;

   function None_Present (Args : String_Array) return Condition is
   begin
      return Count_Present_Helper (Args, Eq, 0);
   end None_Present;

   function Exactly_N_Present (Args : String_Array; N : Natural) return Condition is
   begin
      return Count_Present_Helper (Args, Eq, N);
   end Exactly_N_Present;

   function At_Least_N_Present (Args : String_Array; N : Natural) return Condition is
   begin
      return Count_Present_Helper (Args, Ge, N);
   end At_Least_N_Present;

   function At_Most_N_Present (Args : String_Array; N : Natural) return Condition is
   begin
      return Count_Present_Helper (Args, Le, N);
   end At_Most_N_Present;

   ---------------------------------------------------------------------------
   --  Effect Constructors
   ---------------------------------------------------------------------------

   function Must_Have (Args : String_Array) return Effect is
      Node : Effect_Ref;
      Count : constant Natural := Natural'Min (Args'Length, Max_Args_Per_Constraint);
      Internal_Targets : String_Array (1 .. Max_Args_Per_Constraint) :=
        [others => To_Unbounded ("")];
   begin
      for I in 1 .. Count loop
         Internal_Targets (I) := Args (Args'First + I - 1);
      end loop;

      Node := new Effect_Node'
        (Kind         => Eff_Must_Have,
         Targets      => Internal_Targets,
         Target_Count => Count);

      return (Root => Node);
   end Must_Have;

   function Must_Have_One (Args : String_Array) return Effect is
      Node : Effect_Ref;
      Count : constant Natural := Natural'Min (Args'Length, Max_Args_Per_Constraint);
      Internal_Targets : String_Array (1 .. Max_Args_Per_Constraint) :=
        [others => To_Unbounded ("")];
   begin
      for I in 1 .. Count loop
         Internal_Targets (I) := Args (Args'First + I - 1);
      end loop;

      Node := new Effect_Node'
        (Kind         => Eff_Must_Have_One,
         Targets      => Internal_Targets,
         Target_Count => Count);

      return (Root => Node);
   end Must_Have_One;

   function Must_Not_Have (Args : String_Array) return Effect is
      Node : Effect_Ref;
      Count : constant Natural := Natural'Min (Args'Length, Max_Args_Per_Constraint);
      Internal_Targets : String_Array (1 .. Max_Args_Per_Constraint) :=
        [others => To_Unbounded ("")];
   begin
      for I in 1 .. Count loop
         Internal_Targets (I) := Args (Args'First + I - 1);
      end loop;

      Node := new Effect_Node'
        (Kind         => Eff_Must_Not_Have,
         Targets      => Internal_Targets,
         Target_Count => Count);

      return (Root => Node);
   end Must_Not_Have;

   function Fail return Effect is
      Node : constant Effect_Ref := new Effect_Node'(Kind => Eff_Fail);
   begin
      return (Root => Node);
   end Fail;

   ---------------------------------------------------------------------------
   --  Effect Combinators
   ---------------------------------------------------------------------------

   function "and" (Left, Right : Effect) return Effect is
      Node : constant Effect_Ref := new Effect_Node'
        (Kind      => Eff_And,
         Left_Eff  => Left.Root,
         Right_Eff => Right.Root);
   begin
      return (Root => Node);
   end "and";

   ---------------------------------------------------------------------------
   --  Rule Constructors
   ---------------------------------------------------------------------------

   function Rule
     (Cond    : Relationships.Condition;
      Eff     : Relationships.Effect;
      Message : String := "") return Constraint_Rule
   is
   begin
      return
        (Id        => To_Unbounded (""),
         Condition => Cond,
         Effect    => Eff,
         Message   => To_Unbounded (Message),
         Severity  => Error);
   end Rule;

   function Rule
     (Eff     : Relationships.Effect;
      Message : String := "") return Constraint_Rule
   is
   begin
      return Rule (Always, Eff, Message);
   end Rule;

   ---------------------------------------------------------------------------
   --  Rule Customization
   ---------------------------------------------------------------------------

   function With_Id (R : Constraint_Rule; Id : String) return Constraint_Rule is
      Result : Constraint_Rule := R;
   begin
      Result.Id := To_Unbounded (Id);
      return Result;
   end With_Id;

   function With_Message (R : Constraint_Rule; Msg : String) return Constraint_Rule is
      Result : Constraint_Rule := R;
   begin
      Result.Message := To_Unbounded (Msg);
      return Result;
   end With_Message;

   function As_Warning (R : Constraint_Rule) return Constraint_Rule is
      Result : Constraint_Rule := R;
   begin
      Result.Severity := Warning;
      return Result;
   end As_Warning;

   ---------------------------------------------------------------------------
   --  Pattern Helpers
   ---------------------------------------------------------------------------

   function Mutually_Exclusive (Args : String_Array) return Constraint_Rule is
      Cond : constant Condition := At_Most_N_Present (Args, 1);
      Eff  : constant Effect := Fail;
      Msg  : String (1 .. 1024);
      Len  : Natural := 0;
      Prefix : constant String := "At most one of these options can be used: ";
   begin
      --  Build message
      Msg (1 .. Prefix'Length) := Prefix;
      Len := Prefix'Length;

      for I in Args'Range loop
         if I > Args'First then
            Msg (Len + 1 .. Len + 2) := ", ";
            Len := Len + 2;
         end if;
         Msg (Len + 1 .. Len + 2) := "--";
         Len := Len + 2;
         declare
            Arg_Str : constant String := To_String (Args (I));
         begin
            Msg (Len + 1 .. Len + Arg_Str'Length) := Arg_Str;
            Len := Len + Arg_Str'Length;
         end;
      end loop;

      --  Use NOT condition - if more than 1 present, fail
      return Rule ("not" (Cond), Eff, Msg (1 .. Len));
   end Mutually_Exclusive;

   function At_Least_One (Args : String_Array) return Constraint_Rule is
      Eff : constant Effect := Must_Have_One (Args);
      Msg : String (1 .. 1024);
      Len : Natural := 0;
      Prefix : constant String := "At least one of these options is required: ";
   begin
      --  Build message
      Msg (1 .. Prefix'Length) := Prefix;
      Len := Prefix'Length;

      for I in Args'Range loop
         if I > Args'First then
            Msg (Len + 1 .. Len + 2) := ", ";
            Len := Len + 2;
         end if;
         Msg (Len + 1 .. Len + 2) := "--";
         Len := Len + 2;
         declare
            Arg_Str : constant String := To_String (Args (I));
         begin
            Msg (Len + 1 .. Len + Arg_Str'Length) := Arg_Str;
            Len := Len + Arg_Str'Length;
         end;
      end loop;

      return Rule (Eff, Msg (1 .. Len));
   end At_Least_One;

   function Exactly_One (Args : String_Array) return Constraint_Rule is
      Cond : constant Condition := Exactly_N_Present (Args, 1);
      Eff  : constant Effect := Fail;
      Msg  : String (1 .. 1024);
      Len  : Natural := 0;
      Prefix : constant String := "Exactly one of these options must be used: ";
   begin
      --  Build message
      Msg (1 .. Prefix'Length) := Prefix;
      Len := Prefix'Length;

      for I in Args'Range loop
         if I > Args'First then
            Msg (Len + 1 .. Len + 2) := ", ";
            Len := Len + 2;
         end if;
         Msg (Len + 1 .. Len + 2) := "--";
         Len := Len + 2;
         declare
            Arg_Str : constant String := To_String (Args (I));
         begin
            Msg (Len + 1 .. Len + Arg_Str'Length) := Arg_Str;
            Len := Len + Arg_Str'Length;
         end;
      end loop;

      return Rule ("not" (Cond), Eff, Msg (1 .. Len));
   end Exactly_One;

   function Co_Occurring (Args : String_Array) return Constraint_Rule is
      Cond : constant Condition := Any_Present (Args);
      Eff  : constant Effect := Must_Have (Args);
      Msg  : String (1 .. 1024);
      Len  : Natural := 0;
      Prefix : constant String := "These options must be used together: ";
   begin
      --  Build message
      Msg (1 .. Prefix'Length) := Prefix;
      Len := Prefix'Length;

      for I in Args'Range loop
         if I > Args'First then
            Msg (Len + 1 .. Len + 2) := ", ";
            Len := Len + 2;
         end if;
         Msg (Len + 1 .. Len + 2) := "--";
         Len := Len + 2;
         declare
            Arg_Str : constant String := To_String (Args (I));
         begin
            Msg (Len + 1 .. Len + Arg_Str'Length) := Arg_Str;
            Len := Len + Arg_Str'Length;
         end;
      end loop;

      return Rule (Cond, Eff, Msg (1 .. Len));
   end Co_Occurring;

   function Requires (Source : String; Target : String) return Constraint_Rule is
      Cond : constant Condition := Present (Source);
      Eff  : constant Effect := Must_Have ([1 => To_Unbounded (Target)]);
   begin
      return Rule (Cond, Eff,
        "Option '--" & Source & "' requires '--" & Target & "' to be specified.");
   end Requires;

   function Requires (Source : String; Targets : String_Array) return Constraint_Rule is
      Cond : constant Condition := Present (Source);
      Eff  : constant Effect := Must_Have (Targets);
      Msg  : String (1 .. 1024);
      Len  : Natural := 0;
      Prefix : constant String := "Option '--" & Source & "' requires: ";
   begin
      --  Build message
      Msg (1 .. Prefix'Length) := Prefix;
      Len := Prefix'Length;

      for I in Targets'Range loop
         if I > Targets'First then
            Msg (Len + 1 .. Len + 2) := ", ";
            Len := Len + 2;
         end if;
         Msg (Len + 1 .. Len + 2) := "--";
         Len := Len + 2;
         declare
            Target_Str : constant String := To_String (Targets (I));
         begin
            Msg (Len + 1 .. Len + Target_Str'Length) := Target_Str;
            Len := Len + Target_Str'Length;
         end;
      end loop;

      return Rule (Cond, Eff, Msg (1 .. Len));
   end Requires;

   function Conflicts (Arg1 : String; Arg2 : String) return Constraint_Rule is
      Cond : constant Condition := Present (Arg1) and Present (Arg2);
      Eff  : constant Effect := Fail;
   begin
      return Rule (Cond, Eff,
        "Options '--" & Arg1 & "' and '--" & Arg2 & "' cannot be used together.");
   end Conflicts;

   function When_Value_Requires
     (Arg     : String;
      Value   : String;
      Targets : String_Array) return Constraint_Rule
   is
      Cond : constant Condition := Equals (Arg, Value);
      Eff  : constant Effect := Must_Have (Targets);
      Msg  : String (1 .. 1024);
      Len  : Natural := 0;
      Prefix : constant String := "Option '--" & Arg & "=" & Value & "' requires: ";
   begin
      --  Build message
      Msg (1 .. Prefix'Length) := Prefix;
      Len := Prefix'Length;

      for I in Targets'Range loop
         if I > Targets'First then
            Msg (Len + 1 .. Len + 2) := ", ";
            Len := Len + 2;
         end if;
         Msg (Len + 1 .. Len + 2) := "--";
         Len := Len + 2;
         declare
            Target_Str : constant String := To_String (Targets (I));
         begin
            Msg (Len + 1 .. Len + Target_Str'Length) := Target_Str;
            Len := Len + Target_Str'Length;
         end;
      end loop;

      return Rule (Cond, Eff, Msg (1 .. Len));
   end When_Value_Requires;

   function When_Value_Forbids
     (Arg     : String;
      Value   : String;
      Targets : String_Array) return Constraint_Rule
   is
      Cond : constant Condition := Equals (Arg, Value);
      Eff  : constant Effect := Must_Not_Have (Targets);
      Msg  : String (1 .. 1024);
      Len  : Natural := 0;
      Prefix : constant String := "Option '--" & Arg & "=" & Value & "' forbids: ";
   begin
      --  Build message
      Msg (1 .. Prefix'Length) := Prefix;
      Len := Prefix'Length;

      for I in Targets'Range loop
         if I > Targets'First then
            Msg (Len + 1 .. Len + 2) := ", ";
            Len := Len + 2;
         end if;
         Msg (Len + 1 .. Len + 2) := "--";
         Len := Len + 2;
         declare
            Target_Str : constant String := To_String (Targets (I));
         begin
            Msg (Len + 1 .. Len + Target_Str'Length) := Target_Str;
            Len := Len + Target_Str'Length;
         end;
      end loop;

      return Rule (Cond, Eff, Msg (1 .. Len));
   end When_Value_Forbids;

   ---------------------------------------------------------------------------
   --  Constraint System
   ---------------------------------------------------------------------------

   function Create return Constraint_System is
   begin
      return (Rules            => [others => (Id        => To_Unbounded (""),
                                               Condition => Always,
                                               Effect    => Fail,
                                               Message   => To_Unbounded (""),
                                               Severity  => Error)],
              Rule_Count       => 0,
              Custom_Validator => null);
   end Create;

   procedure Add (Sys : in out Constraint_System; R : Constraint_Rule) is
   begin
      if Sys.Rule_Count < Max_Rules then
         Sys.Rule_Count := Sys.Rule_Count + 1;
         Sys.Rules (Sys.Rule_Count) := R;
      end if;
   end Add;

   function Rule_Count (Sys : Constraint_System) return Natural is
   begin
      return Sys.Rule_Count;
   end Rule_Count;

   function Is_Empty (Sys : Constraint_System) return Boolean is
   begin
      return Sys.Rule_Count = 0;
   end Is_Empty;

   ---------------------------------------------------------------------------
   --  Evaluation Engine
   ---------------------------------------------------------------------------

   --  Evaluates a condition against the current argument state
   function Evaluate
     (Cond       : Condition_Ref;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function) return Boolean
   is
   begin
      if Cond = null then
         return True;  --  ⊤
      end if;

      case Cond.Kind is
         when Cond_Always =>
            return True;

         when Cond_Never =>
            return False;

         when Cond_Present =>
            return Is_Present (To_String (Cond.Arg_Name));

         when Cond_Absent =>
            return not Is_Present (To_String (Cond.Arg_Name));

         when Cond_Equals =>
            if Get_Value = null then
               return False;
            end if;
            declare
               Arg : constant String := To_String (Cond.Cmp_Arg);
            begin
               if not Is_Present (Arg) then
                  return False;
               end if;
               return Equals_Case_Insensitive
                 (Get_Value (Arg), To_String (Cond.Cmp_Value));
            end;

         when Cond_Not_Equals =>
            if Get_Value = null then
               return False;
            end if;
            declare
               Arg : constant String := To_String (Cond.Cmp_Arg);
            begin
               if not Is_Present (Arg) then
                  return True;  --  Absent means not equal
               end if;
               return not Equals_Case_Insensitive
                 (Get_Value (Arg), To_String (Cond.Cmp_Value));
            end;

         when Cond_In_Set =>
            if Get_Value = null then
               return False;
            end if;
            declare
               Arg : constant String := To_String (Cond.Set_Arg);
            begin
               if not Is_Present (Arg) then
                  return False;
               end if;
               declare
                  Val : constant String := Get_Value (Arg);
               begin
                  for I in 1 .. Cond.Value_Count loop
                     if Equals_Case_Insensitive (Val, To_String (Cond.Values (I))) then
                        return True;
                     end if;
                  end loop;
                  return False;
               end;
            end;

         when Cond_Less_Than =>
            if Get_Value = null then
               return False;
            end if;
            declare
               Arg : constant String := To_String (Cond.Cmp_Arg);
            begin
               if not Is_Present (Arg) then
                  return False;
               end if;
               return Compare_Numeric
                 (Get_Value (Arg), To_String (Cond.Cmp_Value), Lt);
            end;

         when Cond_Less_Or_Equal =>
            if Get_Value = null then
               return False;
            end if;
            declare
               Arg : constant String := To_String (Cond.Cmp_Arg);
            begin
               if not Is_Present (Arg) then
                  return False;
               end if;
               return Compare_Numeric
                 (Get_Value (Arg), To_String (Cond.Cmp_Value), Le);
            end;

         when Cond_Greater_Than =>
            if Get_Value = null then
               return False;
            end if;
            declare
               Arg : constant String := To_String (Cond.Cmp_Arg);
            begin
               if not Is_Present (Arg) then
                  return False;
               end if;
               return Compare_Numeric
                 (Get_Value (Arg), To_String (Cond.Cmp_Value), Gt);
            end;

         when Cond_Greater_Or_Equal =>
            if Get_Value = null then
               return False;
            end if;
            declare
               Arg : constant String := To_String (Cond.Cmp_Arg);
            begin
               if not Is_Present (Arg) then
                  return False;
               end if;
               return Compare_Numeric
                 (Get_Value (Arg), To_String (Cond.Cmp_Value), Ge);
            end;

         when Cond_And =>
            return Evaluate (Cond.Left, Is_Present, Get_Value)
              and then Evaluate (Cond.Right, Is_Present, Get_Value);

         when Cond_Or =>
            return Evaluate (Cond.Left, Is_Present, Get_Value)
              or else Evaluate (Cond.Right, Is_Present, Get_Value);

         when Cond_Not =>
            return not Evaluate (Cond.Inner, Is_Present, Get_Value);

         when Cond_Count_Present =>
            declare
               Count : Natural := 0;
            begin
               for I in 1 .. Cond.Count_Arg_Count loop
                  if Is_Present (To_String (Cond.Count_Args (I))) then
                     Count := Count + 1;
                  end if;
               end loop;

               case Cond.Op is
                  when Eq  => return Count = Cond.Target_Count;
                  when Neq => return Count /= Cond.Target_Count;
                  when Lt  => return Count < Cond.Target_Count;
                  when Le  => return Count <= Cond.Target_Count;
                  when Gt  => return Count > Cond.Target_Count;
                  when Ge  => return Count >= Cond.Target_Count;
               end case;
            end;
      end case;
   end Evaluate;

   --  Checks if an effect is satisfied
   function Check
     (Eff        : Effect_Ref;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function) return Boolean
   is
   begin
      if Eff = null then
         return True;
      end if;

      case Eff.Kind is
         when Eff_Fail =>
            return False;

         when Eff_Must_Have =>
            --  All targets must be present
            for I in 1 .. Eff.Target_Count loop
               if not Is_Present (To_String (Eff.Targets (I))) then
                  return False;
               end if;
            end loop;
            return True;

         when Eff_Must_Have_One =>
            --  At least one target must be present
            for I in 1 .. Eff.Target_Count loop
               if Is_Present (To_String (Eff.Targets (I))) then
                  return True;
               end if;
            end loop;
            return False;

         when Eff_Must_Not_Have =>
            --  All targets must NOT be present
            for I in 1 .. Eff.Target_Count loop
               if Is_Present (To_String (Eff.Targets (I))) then
                  return False;
               end if;
            end loop;
            return True;

         when Eff_And =>
            return Check (Eff.Left_Eff, Is_Present, Get_Value)
              and then Check (Eff.Right_Eff, Is_Present, Get_Value);
      end case;
   end Check;

   --  Main validation function
   function Validate
     (Sys        : Constraint_System;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function := null)
      return Aggregate_Result
   is
      Result : Aggregate_Result := Create_Aggregate;
   begin
      --  Evaluate each rule
      for I in 1 .. Sys.Rule_Count loop
         declare
            R : Constraint_Rule renames Sys.Rules (I);
            Condition_Holds : constant Boolean :=
              Evaluate (R.Condition.Root, Is_Present, Get_Value);
            Effect_Satisfied : constant Boolean :=
              Check (R.Effect.Root, Is_Present, Get_Value);
         begin
            --  Rule semantics: condition → effect
            --  Violation if: condition is true AND effect is not satisfied
            if Condition_Holds and then not Effect_Satisfied then
               declare
                  Msg : constant String := To_String (R.Message);
               begin
                  --  TODO: Implement warning support once it's available in validation
                  --  For now, treat warnings as errors
                  Add_Error (Result, Msg);
               end;
            end if;
         end;
      end loop;

      --  Run custom validator if registered
      if Sys.Custom_Validator /= null then
         Sys.Custom_Validator (Is_Present, Get_Value, Result);
      end if;

      return Result;
   end Validate;

   ---------------------------------------------------------------------------
   --  Backwards Compatibility Implementation
   ---------------------------------------------------------------------------

   function Create_Registry return Relationship_Registry is
   begin
      return Create;
   end Create_Registry;

   function Validate_Relationships
     (Registry   : Relationship_Registry;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function := null)
      return Aggregate_Result
   is
   begin
      return Validate (Registry, Is_Present, Get_Value);
   end Validate_Relationships;

   function To_Targets (S1 : String) return Target_Array is
   begin
      return [1 => To_Unbounded (S1)];
   end To_Targets;

   function To_Targets (S1, S2 : String) return Target_Array is
   begin
      return [To_Unbounded (S1), To_Unbounded (S2)];
   end To_Targets;

   function To_Targets (S1, S2, S3 : String) return Target_Array is
   begin
      return [To_Unbounded (S1), To_Unbounded (S2), To_Unbounded (S3)];
   end To_Targets;

   function To_Targets (S1, S2, S3, S4 : String) return Target_Array is
   begin
      return [To_Unbounded (S1), To_Unbounded (S2), To_Unbounded (S3), To_Unbounded (S4)];
   end To_Targets;

   procedure Add_Mutually_Exclusive
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String)
   is
   begin
      Add (Registry, Mutually_Exclusive ([To_Unbounded (Name1), To_Unbounded (Name2)]));
   end Add_Mutually_Exclusive;

   procedure Add_Mutually_Exclusive
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String;
      Name3    : String)
   is
   begin
      Add (Registry, Mutually_Exclusive ([To_Unbounded (Name1), To_Unbounded (Name2), To_Unbounded (Name3)]));
   end Add_Mutually_Exclusive;

   procedure Add_One_Required
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String)
   is
   begin
      Add (Registry, At_Least_One ([To_Unbounded (Name1), To_Unbounded (Name2)]));
   end Add_One_Required;

   procedure Add_One_Required
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String;
      Name3    : String)
   is
   begin
      Add (Registry, At_Least_One ([To_Unbounded (Name1), To_Unbounded (Name2), To_Unbounded (Name3)]));
   end Add_One_Required;

   procedure Add_Co_Occurring
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String)
   is
   begin
      Add (Registry, Co_Occurring ([To_Unbounded (Name1), To_Unbounded (Name2)]));
   end Add_Co_Occurring;

   procedure Add_Co_Occurring
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String;
      Name3    : String)
   is
   begin
      Add (Registry, Co_Occurring ([To_Unbounded (Name1), To_Unbounded (Name2), To_Unbounded (Name3)]));
   end Add_Co_Occurring;

   procedure Add_Requires
     (Registry : in out Relationship_Registry;
      Source   : String;
      Target   : String)
   is
   begin
      Add (Registry, Requires (Source, Target));
   end Add_Requires;

   procedure Add_Requires
     (Registry : in out Relationship_Registry;
      Source   : String;
      Target1  : String;
      Target2  : String)
   is
      Targets : constant String_Array := [To_Unbounded (Target1), To_Unbounded (Target2)];
   begin
      Add (Registry, Requires (Source, Targets));
   end Add_Requires;

   procedure Add_Requires_If
     (Registry     : in out Relationship_Registry;
      Source       : String;
      Source_Value : String;
      Target       : String)
   is
   begin
      Add (Registry, When_Value_Requires (Source, Source_Value, [To_Unbounded (Target)]));
   end Add_Requires_If;

   procedure Add_Conflicts
     (Registry : in out Relationship_Registry;
      Source   : String;
      Target   : String)
   is
   begin
      Add (Registry, Conflicts (Source, Target));
   end Add_Conflicts;

   procedure Add_Requires_If_All
     (Registry     : in out Relationship_Registry;
      Source       : String;
      Source_Value : String;
      Targets      : Target_Array)
   is
   begin
      Add (Registry, When_Value_Requires (Source, Source_Value, Targets));
   end Add_Requires_If_All;

   procedure Add_Conflicts_If
     (Registry     : in out Relationship_Registry;
      Source       : String;
      Source_Value : String;
      Target       : String)
   is
   begin
      Add (Registry, When_Value_Forbids (Source, Source_Value, [To_Unbounded (Target)]));
   end Add_Conflicts_If;

   procedure Add_Custom_Validator
     (Registry  : in out Relationship_Registry;
      Validator : Custom_Validator_Function)
   is
   begin
      --  Store custom validator in the registry
      --  Note: This implementation only supports one custom validator at a time
      Registry.Custom_Validator := Validator;
   end Add_Custom_Validator;

   procedure Set_Group_Error_Message
     (Registry : in out Relationship_Registry;
      Message  : String)
   is
   begin
      --  Update the message of the last added rule
      if Registry.Rule_Count > 0 then
         Registry.Rules (Registry.Rule_Count) :=
           With_Message (Registry.Rules (Registry.Rule_Count), Message);
      end if;
   end Set_Group_Error_Message;

   procedure Set_Rule_Error_Message
     (Registry : in out Relationship_Registry;
      Message  : String)
   is
   begin
      --  Update the message of the last added rule
      if Registry.Rule_Count > 0 then
         Registry.Rules (Registry.Rule_Count) :=
           With_Message (Registry.Rules (Registry.Rule_Count), Message);
      end if;
   end Set_Rule_Error_Message;

   procedure Set_Extended_Rule_Error_Message
     (Registry : in out Relationship_Registry;
      Message  : String)
   is
   begin
      --  Update the message of the last added rule
      if Registry.Rule_Count > 0 then
         Registry.Rules (Registry.Rule_Count) :=
           With_Message (Registry.Rules (Registry.Rule_Count), Message);
      end if;
   end Set_Extended_Rule_Error_Message;

   function Group_Count (Registry : Relationship_Registry) return Natural is
   begin
      --  In the new system, groups are just rules
      return Registry.Rule_Count;
   end Group_Count;

   function Rule_Count_Legacy (Registry : Relationship_Registry) return Natural is
   begin
      return Registry.Rule_Count;
   end Rule_Count_Legacy;

   function Extended_Rule_Count (Registry : Relationship_Registry) return Natural is
   begin
      --  In the new system, extended rules are just rules
      return 0;
   end Extended_Rule_Count;

   function Validator_Count (Registry : Relationship_Registry) return Natural is
   begin
      --  Return 1 if custom validator is set, 0 otherwise
      if Registry.Custom_Validator /= null then
         return 1;
      else
         return 0;
      end if;
   end Validator_Count;

end Aclida.CLI.Validation.Relationships;
