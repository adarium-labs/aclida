-------------------------------------------------------------------------------
--  Relationships Demo VCAR - Captured-Handle Callback API Examples
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Relationships_Demo_Vcar
--
--  Purpose: Demonstrates the VCAR captured-handle validation callback contract
--
--  Responsibilities:
--    * Show Present/Absent condition construction with captured Argument_Access
--    * Show Must_Have / Must_Not_Have effect construction with
--      Argument_Access_Array (not String_Type_Array)
--    * Show manual Rule composition using the low-level condition/effect API
--    * Show that callbacks take Argument_Access, not String_Type names
--
--  Design Notes:
--    FUNC-VCAR-001 redesigns the callback contract so that
--    Argument_Present_Function and Argument_Value_Function receive a captured
--    Argument_Access handle rather than a String_Type argument name.
--    FUNC-VCAR-003 ensures that Present/Absent conditions and Must_Have*
--    effects store Argument_Access handles captured at construction time.
--
--    This package exposes helper functions used by the main procedure to
--    register a set of manually constructed rules that make the new API
--    surface explicit. Compare with the ergonomic Typed_Relationships helpers
--    in relationships_demo.adb — both ultimately pass captured handles
--    through to the same underlying mechanism.
--
--  Requirements Coverage:
--    - FUNC-VCAR-001: Argument-reference callback contract @relation(FUNC-VCAR-001)
--    - FUNC-VCAR-002: Flag-specific presence callback @relation(FUNC-VCAR-002)
--    - FUNC-VCAR-003: Validation rule stores captured handles @relation(FUNC-VCAR-003)
--
--  External Effects: None
--  Thread Safety: Thread-safe (all operations are pure construction)
--  SPARK Status: N/A

with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.CLI.Validation.Typed_Rules;

package Relationships_Demo_Vcar is

   package Args renames Aclida.CLI.Arguments;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package CC renames Aclida.CLI.Validation.Concrete_Conditions;
   package CE renames Aclida.CLI.Validation.Concrete_Effects;
   package TR renames Aclida.CLI.Validation.Typed_Rules;

   subtype Argument_Access is Args.Argument_Access;
   subtype Argument_Access_Array is CE.Argument_Access_Array;

   ---------------------------------------------------------------------------
   --  Register_Manual_Rules
   --
   --  Adds a set of manually constructed typed rules to App that explicitly
   --  demonstrate the VCAR captured-handle callback contract.
   --
   --  Each rule is built using:
   --    * CC.Present (Handle) / CC.Absent (Handle)  — stored handle, not name
   --    * CE.Must_Have / CE.Must_Not_Have (Handle_Array) — stored handles
   --    * TR.Rule (Cond, Eff)  — low-level composition
   --
   --  The effect callbacks (Argument_Present_Function and
   --  Argument_Value_Function) receive the captured Argument_Access value
   --  established here at construction time; they never perform a by-name
   --  lookup (FUNC-VCAR-001, FUNC-VCAR-004).
   --
   --  @param App           The root command to register the rules on
   --  @param Ssl_Flag      Handle for --ssl flag (source of a dependency)
   --  @param Cert_Flag     Handle for --cert flag (required when --ssl present)
   --  @param Key_Flag      Handle for --key flag (required when --ssl present)
   --  @param Debug_Flag    Handle for --debug flag
   --  @param Quiet_Flag    Handle for --quiet flag (forbidden with --debug)
   --  @relation(FUNC-VCAR-001)
   --  @relation(FUNC-VCAR-003)
   procedure Register_Manual_Rules
     (App        : in Root.Root_Command_Access;
      Ssl_Flag   : in not null Argument_Access;
      Cert_Flag  : in not null Argument_Access;
      Key_Flag   : in not null Argument_Access;
      Debug_Flag : in not null Argument_Access;
      Quiet_Flag : in not null Argument_Access);

end Relationships_Demo_Vcar;
