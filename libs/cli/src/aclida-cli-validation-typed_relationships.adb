-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Typed_Relationships - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Aclida.CLI.Validation.Concrete_Conditions;

package body Aclida.CLI.Validation.Typed_Relationships is

   package Conditions renames Aclida.CLI.Validation.Concrete_Conditions;
   use Aclida.CLI.Validation.Typed_Rules;

   ---------------------------------------------------------------------------
   --  Group Patterns
   ---------------------------------------------------------------------------

   function Mutually_Exclusive
     (Args : Argument_Access_Array) return Typed_Rule
   is
      --  Mutually exclusive: If any argument is present, all others must be absent
      --  For simplicity, we check: if ANY is present → fail if more than one present
      --  Implementation: For each arg: Present(Arg_i) → Must_Not_Have(all others)
      --  
      --  We build a composite condition: (A and B) or (A and C) or (B and C) ... → Fail
      --  For 2 args: A and B → Fail
      --  For 3+ args: We check pairs (this is a simplified implementation)
      Cond : Conditions.Condition_Interface_Ref;
   begin
      --  Build condition for first pair
      Cond := Conditions.Make_And_Condition (
        Conditions.Present (Args (Args'First)),
        Conditions.Present (Args (Args'First + 1)));

      --  Add more pairs if there are more arguments
      if Args'Length > 2 then
         for I in Args'First .. Args'Last - 1 loop
            for J in I + 1 .. Args'Last loop
               if not (I = Args'First and J = Args'First + 1) then
                  Cond := Conditions.Make_Or_Condition (
                    Cond,
                    Conditions.Make_And_Condition (
                      Conditions.Present (Args (I)),
                      Conditions.Present (Args (J))));
               end if;
            end loop;
         end loop;
      end if;

      return Rule (Cond => Cond, Eff => Effects.Fail);
   end Mutually_Exclusive;

   function At_Least_One
     (Args : Argument_Access_Array) return Typed_Rule
   is
      --  At least one required: Always → Must_Have_One(Args)
   begin
      return Rule (
        Cond => Conditions.Always,
        Eff  => Effects.Must_Have_One (Args));
   end At_Least_One;

   function Exactly_One
     (Args : Argument_Access_Array) return Typed_Rule
   is
      --  Exactly one: Mutually exclusive AND at least one required
      --  We combine the conditions into a single rule
      --  Implementation: Create two separate rules (caller must add both)
      --  For now, we just return Mutually_Exclusive
      --  TODO: This needs a better implementation that returns both rules
   begin
      return Mutually_Exclusive (Args);
      --  NOTE: User must also add At_Least_One(Args) separately
   end Exactly_One;

   function Co_Occurring
     (Args : Argument_Access_Array) return Typed_Rule
   is
      --  If any one is present, all must be present
      --  Implementation: Present(A1) or Present(A2) or ... → Must_Have(All)
      Any_Present : Conditions.Condition_Interface_Ref :=
        Conditions.Present (Args (Args'First));
   begin
      for I in Args'First + 1 .. Args'Last loop
         Any_Present := Conditions.Make_Or_Condition (
           Any_Present,
           Conditions.Present (Args (I)));
      end loop;

      return Rule (
        Cond => Any_Present,
        Eff  => Effects.Must_Have (Args));
   end Co_Occurring;

   ---------------------------------------------------------------------------
   --  Binary Dependencies
   ---------------------------------------------------------------------------

   function Requires
     (Source : Argument_Access;
      Target : Argument_Access) return Typed_Rule
   is
      --  If source is present, target must be present
      Target_Array : constant Argument_Access_Array := [Target];
   begin
      return Rule (
        Cond => Conditions.Present (Source),
        Eff  => Effects.Must_Have (Target_Array));
   end Requires;

   function Requires
     (Source  : Argument_Access;
      Targets : Argument_Access_Array) return Typed_Rule
   is
      --  If source is present, all targets must be present
   begin
      return Rule (
        Cond => Conditions.Present (Source),
        Eff  => Effects.Must_Have (Targets));
   end Requires;

   function Conflicts
     (Arg1 : Argument_Access;
      Arg2 : Argument_Access) return Typed_Rule
   is
      --  If both are present, it's a violation
      Cond : constant Conditions.Condition_Interface_Ref :=
        Conditions.Make_And_Condition (
          Conditions.Present (Arg1),
          Conditions.Present (Arg2));
   begin
      return Rule (Cond => Cond, Eff => Effects.Fail);
   end Conflicts;

end Aclida.CLI.Validation.Typed_Relationships;
