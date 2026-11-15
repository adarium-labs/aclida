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
--      3. Configuration_Provider — value resolved by a registered
--                                  Value_Provider (FUNC-SHELL-003)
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
   --  source that yields a value and records it here.  A command-line
   --  occurrence stops the chain whether it is bare or valued: a bare
   --  occurrence without implicit value binds nothing but still stamps CLI,
   --  so the environment, the provider and the default do not apply
   --  (ADR-0043 D12).
   --
   --  Configuration_Provider is populated by registered Value_Provider
   --  implementations (FUNC-SHELL-003), consulted only for arguments left
   --  unresolved after the CLI and environment phases.  It occupies position 3
   --  of the precedence chain reserved by FUNC-SHELL-002-C.
   --
   --  @relation(FUNC-SHELL-002-C) @relation(FUNC-SHELL-003-C)
   type Value_Source is
     (CLI,                      --  Value supplied via command-line token
      Environment,              --  Value read from an environment variable
      Configuration_Provider,   --  Value resolved by a registered Value_Provider (FUNC-SHELL-003)
      Default,                  --  Value comes from the argument's default
      Unset);                   --  No command-line occurrence and no lower source bound a value

end Aclida.CLI.Value_Source;
