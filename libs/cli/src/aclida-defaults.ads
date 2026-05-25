--------------------------------------------------------------------------------
--  Aclida.Defaults - Centralized Configuration Surface (Parent)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida.Defaults
--
--  Purpose:
--    Parent package for the centralized configuration surface that exposes
--    every framework-level default value, layout dimension, formatting constant,
--    and capacity bound.  Replaces scattered magic numbers and inline string
--    literals with named, overridable references.
--
--  Responsibilities:
--    * Declare the Aclida.Defaults namespace for all child packages
--    * Provide a single with point for package hierarchy documentation
--
--  Design Notes:
--    This parent package lives in libs/common so that both the Aclida and
--    Aclida.CLI root packages remain untouched.  The CLI-specific children
--    (Defaults.Help, Defaults.Errors, Defaults.Completion, Defaults.Parsing,
--    Defaults.Commands) live in libs/cli/src.
--
--    Due to the crate dependency direction (common does not depend on cli),
--    the parent cannot re-export child constants.  Use individual child
--    packages for domain-specific defaults:
--      with Aclida.Defaults.Help;       -- help layout
--      with Aclida.Defaults.Errors;     -- error templates and thresholds
--      with Aclida.Defaults.Completion; -- completion limits
--      with Aclida.Defaults.Parsing;    -- parser capacity bounds
--      with Aclida.Defaults.Commands;   -- command hierarchy and exit codes
--      with Aclida.Defaults.Hooks;      -- hook system capacity bounds
--
--  External Effects: None (pure constant definitions only)
--  Thread Safety: Not applicable (constant definitions only)
--  SPARK Status: SPARK_Mode => On
--
--  Requirements Coverage:
--    @relation(FUNC-CONF-001) @relation(FUNC-CONF-002)

package Aclida.Defaults
  with SPARK_Mode
is

   pragma Pure;

end Aclida.Defaults;
