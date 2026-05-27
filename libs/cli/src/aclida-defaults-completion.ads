--------------------------------------------------------------------------------
--  Aclida.Defaults.Completion - Shell Completion Default Constants
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida.Defaults.Completion
--
--  Purpose:
--    Centralise completion-related capacity bounds so that application
--    developers can discover and, if needed, override the maximum number of
--    completion candidates per shell invocation.
--
--  Responsibilities:
--    * Declare the maximum completion items constant (FUNC-CONF-030)
--    * Provide a Completion_Defaults record for runtime override (FUNC-CONF-003)
--
--  Design Notes:
--    This is a small, focused package.  Additional completion defaults
--    (shell template strings, completion timeout, etc.) may be added here
--    in future phases without affecting other Defaults children.
--
--  External Effects: None (pure constant definitions only)
--  Thread Safety: Not applicable (constant definitions only)
--  SPARK Status: SPARK_Mode => On
--
--  Requirements Coverage:
--    @relation(FUNC-CONF-001) @relation(FUNC-CONF-002)
--    @relation(FUNC-CONF-003) @relation(FUNC-CONF-030)

package Aclida.Defaults.Completion
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Completion Capacity  @relation(FUNC-CONF-030)
   ---------------------------------------------------------------------------

   --  Maximum number of completion candidates returned per shell invocation.
   Default_Max_Completion_Items : constant Natural := 256;

   ---------------------------------------------------------------------------
   --  Runtime Override Record  @relation(FUNC-CONF-003)
   ---------------------------------------------------------------------------

   --  Aggregated completion defaults for runtime override or generic
   --  instantiation.
   type Completion_Defaults is record
      Max_Completion_Items : Natural;
   end record;

   --  Default configuration initialised to framework standard values
   Default_Completion_Config : constant Completion_Defaults :=
     (Max_Completion_Items => Default_Max_Completion_Items);

end Aclida.Defaults.Completion;
