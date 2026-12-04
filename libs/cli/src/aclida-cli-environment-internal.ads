-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Internal seam of Aclida.CLI.Environment: the same read with an injected
--  length limit (the tests drive Oversized at Limit and Limit + 1), and the
--  decision a value binding takes for each class.
--
--  @description
--  FRAMEWORK-INTERNAL — NOT PART OF THE PUBLIC API. Applications must not
--  `with` this unit; Aclida.CLI.Environment.Read is the supported surface and
--  passes Aclida.CLI.Ingress.Argv_Limit.
--
--  External Effects: Reads the process environment
--  SPARK Status: Not applicable (SPARK_Mode => Off)

with Aclida.CLI.Diagnostics;

package Aclida.CLI.Environment.Internal
  with SPARK_Mode => Off
is

   --  The same as Read, with Limit as the longest accepted raw value, in octets.
   --  A value of more octets than Limit is Oversized: its text is never computed.
   function Read_With_Limit (Name : String_Type; Limit : Natural) return Env_Reading;

   --  What a value binding does with the reading of its variable.
   --
   --  Skip           — no value: the variable is absent, or empty without Allow_Empty_Env.
   --  Bind           — the value (or, for a presence-only binding, the presence) is stored.
   --  Reject_Oversized — the raw value is longer than the limit and the binding needs its
   --                   value: the usage rejection "argument value exceeds the length limit",
   --                   once, and no default is substituted for the binding.
   type Binding_Action is (Skip, Bind, Reject_Oversized);

   --  The action of a binding for a variable of class Source. Presence_Only is True for
   --  flags and Boolean presence bindings, whose value is only a presence: an Oversized
   --  variable is then present, so Bind. Allow_Empty is Has_Allow_Empty_Env of the entity.
   function Binding (Source : Env_Source; Presence_Only, Allow_Empty : Boolean) return Binding_Action;

   --  The completion cursor (ACLIDA_COMP_CWORD, 0-based over the full word array) read from the
   --  reading of the variable: the 1-based cursor when the value parses to an index no greater
   --  than Arg_Count; otherwise the default cursor Arg_Count + 1. An Unset, Empty, unparsable,
   --  negative or Oversized value keeps the default (ADR-0041, A-U2-5).
   function Cursor_From_Env (Reading : Env_Reading; Arg_Count : Natural) return Natural;

   --  The name ACLIDA_COMPLETE_SHELL selects from the registry: the value of a Present or
   --  Empty variable, Empty_String for Unset or Oversized (no name matches, so the caller
   --  takes the first registered backend, Q-U3-3 A3).
   function Shell_Name_From_Env (Reading : Env_Reading) return String_Type;

   --  The diagnostic of a value binding whose raw environment value is longer than the limit
   --  (Q-U3-3, answer A3): an error with code "invalid-env-value" and the ingress line
   --  Aclida.CLI.Ingress.Oversized_Message, once per binding; no value is stored.
   function Oversized_Diagnostic return Aclida.CLI.Diagnostics.Diagnostic;

end Aclida.CLI.Environment.Internal;
