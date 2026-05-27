--------------------------------------------------------------------------------
--  Aclida.Defaults.Parsing - Parser Capacity Default Constants
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida.Defaults.Parsing
--
--  Purpose:
--    Centralise parser-related capacity bounds so that application developers
--    can discover and understand the framework's operational limits for
--    tokenisation, option definition, and option tracking.
--
--  Responsibilities:
--    * Declare maximum tokens per command line (FUNC-CONF-040)
--    * Declare maximum option definitions per lexer (FUNC-CONF-040)
--    * Declare maximum options tracked during parsing (FUNC-CONF-040)
--    * Provide a Parsing_Defaults record for runtime override (FUNC-CONF-003)
--
--  Design Notes:
--    These values are SPARK container capacity bounds.  Exposing them through
--    the Defaults surface makes the framework's operational limits transparent
--    and allows future work on dynamic or user-configurable bounds to build
--    on a single source of truth.
--
--  External Effects: None (pure constant definitions only)
--  Thread Safety: Not applicable (constant definitions only)
--  SPARK Status: SPARK_Mode => On
--
--  Requirements Coverage:
--    @relation(FUNC-CONF-001) @relation(FUNC-CONF-002)
--    @relation(FUNC-CONF-003) @relation(FUNC-CONF-040)

package Aclida.Defaults.Parsing
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Parsing Capacity Bounds  @relation(FUNC-CONF-040)
   ---------------------------------------------------------------------------

   --  Maximum tokens in a single command line
   Default_Max_Tokens : constant Positive := 1000;

   --  Maximum option definitions registered with the lexer
   Default_Max_Option_Defs : constant Positive := 100;

   --  Maximum options tracked during parsing
   Default_Max_Options : constant Positive := 100;

   ---------------------------------------------------------------------------
   --  Runtime Override Record  @relation(FUNC-CONF-003)
   ---------------------------------------------------------------------------

   --  Aggregated parsing defaults for runtime override or generic
   --  instantiation.
   type Parsing_Defaults is record
      Max_Tokens      : Positive;
      Max_Option_Defs : Positive;
      Max_Options     : Positive;
   end record;

   --  Default configuration initialised to framework standard values
   Default_Parsing_Config : constant Parsing_Defaults :=
     (Max_Tokens      => Default_Max_Tokens,
      Max_Option_Defs => Default_Max_Option_Defs,
      Max_Options     => Default_Max_Options);

end Aclida.Defaults.Parsing;
