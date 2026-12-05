-------------------------------------------------------------------------------
--  Raw Argv Demo - Handler
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Shows the two values of a constrained-string argument (U0 T5, ADR-0045 s4):
--
--    Get_Raw_Value  the raw value (rule: ADR-0045 section 4);
--    Get_Value      the UTF-8 text, in which each ill-formed subpart is
--                   replaced by U+FFFD (answer A-T2-5: never rejected).
--
--  Both values are printed as hex octets so that the scenario in
--  tests/raw_argv_demo.md can check them byte for byte.
--
--  No Get_Raw_Value on a plain Argument (answer A-T4-1): the handle is a
--  constrained-string argument.
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Raw_Argv_Demo_Handler is

   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   --  Positional argument: a file name, of any octets. The environment variable
   --  RAW_ARGV_DEMO_PATH supplies it when argv does not (its raw value is the variable's octets).
   Path_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name            => To_String_Type ("path"),
        Description     => To_String_Type ("File name, any octets"),
        Env_Name        => To_String_Type ("RAW_ARGV_DEMO_PATH"),
        Env_Is_Explicit => True);

   --  Prints "raw : " and "text: " followed by the hex octets of the value
   --  (Get_Raw_Value, then Get_Value), or "path: (not provided)".
   procedure Handle_Show (Context : in out Ctx.Execution_Context);

end Raw_Argv_Demo_Handler;
