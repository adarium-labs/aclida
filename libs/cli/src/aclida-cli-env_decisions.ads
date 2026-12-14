-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The decisions of the environment readers for each class of a variable
--  (Q-U3-3, answer A3), as pure SPARK functions over the class and the text.
--
--  @description
--  Binding, Cursor_From_Env and Shell_Name_From_Env are the decisions of the readers,
--  taken over the class (Aclida.CLI.Env_Text.Env_Class) and the well-formed text that the
--  readers already hold. They read nothing: the environment is read only through
--  Aclida.CLI.Env_Text, which reads Aclida.OS_Ingress.
--
--  Private: the readers in the body of Aclida.CLI.Environment and in the commands
--  body use them; the public classification is Aclida.CLI.Environment.Env_Source.

with Aclida.CLI.Env_Text;
with Aclida.Conversion;
with Aclida.UTF_8;

private package Aclida.CLI.Env_Decisions
  with SPARK_Mode
is

   use type Aclida.CLI.Env_Text.Env_Class;

   --  What a value binding does with a variable of class Class.
   --
   --  Skip             -- no value: the variable is absent, or empty without Allow_Empty_Env.
   --  Bind             -- the value (or, for a presence-only binding, the presence) is stored.
   --  Reject_Oversized -- the raw value is longer than the limit and the binding needs its
   --                      value: the usage rejection "argument value exceeds the length
   --                      limit", once, and no default is substituted for the binding.
   --  Reject_Failed    -- the OS could not read the variable (A-U3w-11): its existence is unknown, so
   --                      the binding is rejected, presence-only bindings included, with the
   --                      diagnostic "env-read-failed", once, and no default is substituted.
   type Binding_Action is (Skip, Bind, Reject_Oversized, Reject_Failed);

   --  Presence_Only is True for flags and Boolean presence bindings: their value is only a
   --  presence, so an Oversized variable is present and binds. Allow_Empty is the
   --  Has_Allow_Empty_Env of the entity.
   function Binding (Class : Aclida.CLI.Env_Text.Env_Class; Presence_Only, Allow_Empty : Boolean) return Binding_Action
   with Global => null;

   --  The action of a binding for one lookup: Reject_Failed when the OS read failed (whatever the
   --  binding), otherwise Binding of the class the lookup gave.
   function Binding_Of_Read
     (Failed : Boolean; Class : Aclida.CLI.Env_Text.Env_Class; Presence_Only, Allow_Empty : Boolean)
      return Binding_Action
   with
     Global => null,
     Post   =>
       (Binding_Of_Read'Result = Reject_Failed) = Failed
       and then (if not Failed then Binding_Of_Read'Result = Binding (Class, Presence_Only, Allow_Empty));

   --  The completion cursor (ACLIDA_COMP_CWORD, 0-based over the full word array) from the
   --  class and the text of the variable: the 1-based cursor when the text parses to an
   --  index no greater than Arg_Count; otherwise the default cursor Arg_Count + 1. An
   --  Unset, Empty, unparsable, negative or Oversized value keeps the default (ADR-0041,
   --  A-U2-5).
   function Cursor_From_Env
     (Class : Aclida.CLI.Env_Text.Env_Class; Text : Aclida.UTF_8.UTF_8_String; Arg_Count : Natural) return Natural
   with
     Pre  => Text'Length <= Aclida.Conversion.MAX_INPUT_LENGTH and then Arg_Count < Natural'Last,
     Post => Cursor_From_Env'Result >= 1 and then Cursor_From_Env'Result <= Arg_Count + 1;

   --  The name ACLIDA_COMPLETE_SHELL selects from the registry: the text of a Present or
   --  Empty variable, the empty text for Unset or Oversized (no backend has that name, so
   --  the caller takes the first registered backend, Q-U3-3 A3).
   function Shell_Name_From_Env
     (Class : Aclida.CLI.Env_Text.Env_Class; Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Post   =>
       (if Class = Aclida.CLI.Env_Text.Present or else Class = Aclida.CLI.Env_Text.Empty
        then Shell_Name_From_Env'Result = Text
        else Shell_Name_From_Env'Result'Length = 0);

end Aclida.CLI.Env_Decisions;
