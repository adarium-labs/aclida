-------------------------------------------------------------------------------
--  Aclida.CLI.Value_Source - Value Source Precedence Model
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Value_Source
--
--  Purpose: Defines the ordered precedence model for how argument values are
--           resolved.  Each argument records which source ultimately provided
--           its value so that downstream code (errors, logs, help) can
--           identify the origin.
--
--  Responsibilities:
--    * Enumerate all possible value sources in priority order.
--    * Provide a single shared location accessible to both the parser and any
--      future configuration-file resolver (FUNC-SHELL-003 slot reserved).
--
--  Design Notes:
--    Resolution order (highest to lowest priority):
--      1. CLI          — token supplied directly on the command line
--      2. Environment  — resolved from an environment variable
--      3. Configuration_File — reserved for FUNC-SHELL-003 (config file)
--      4. Default      — built-in default value from argument definition
--      5. Unset        — no value has been assigned yet
--
--  Requirements Coverage:
--    - FUNC-SHELL-002-C: Precedence ordering (CLI > env > default) @relation(FUNC-SHELL-002-C)
--
--  External Effects: None (pure enumeration package)
--  Thread Safety: Not applicable (no state)
--  SPARK Status: Compatible

package Aclida.CLI.Value_Source
  with Pure
is

   ---------------------------------------------------------------------------
   --  Value Source Enumeration
   ---------------------------------------------------------------------------

   --  Identifies the origin of a resolved argument value.
   --
   --  The enumeration literals are ordered from highest to lowest priority.
   --  A parser or resolver walking the precedence chain stops at the first
   --  source that yields a value and records it here.
   --
   --  Configuration_File is intentionally reserved for FUNC-SHELL-003 and
   --  MUST NOT be assigned by the current parsing phase (it will always be
   --  skipped during env-variable resolution).  Its presence guarantees that
   --  the enum stays stable when config-file support is added later.
   --
   --  @relation(FUNC-SHELL-002-C)
   type Value_Source is
     (CLI,                  --  Value supplied via command-line token
      Environment,          --  Value read from an environment variable
      Configuration_File,   --  Reserved — FUNC-SHELL-003 (config file)
      Default,              --  Value comes from the argument's default
      Unset);               --  No value has been assigned yet

end Aclida.CLI.Value_Source;
