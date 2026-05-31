-------------------------------------------------------------------------------
--  Env_Vars_Handler - captured handles and report handler
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with String_Types; use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Types.Constrained.Booleans;

package Env_Vars_Handler is

   --  Demo types for this example.
   type Port_Range is range 1 .. 65_535;
   type Log_Level is (Trace, Debug, Info, Warn, Err);

   --  Per-family generic instantiations (captured-handle pattern + ADR-0009).
   package Port_Ints is new Aclida.CLI.Types.Constrained.Integers (T => Port_Range);
   package Level_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Log_Level);
   package Strs is new Aclida.CLI.Types.Constrained.Strings;
   package Bools renames Aclida.CLI.Types.Constrained.Booleans;

   --  Help-category constants.  Aclida groups env vars by these section
   --  references — the Category_Access pointer prevents accidental section
   --  spawn from typos.  Each record carries the section header (Name) and
   --  an optional Description rendered with the header.
   Network_Cat_Storage : aliased constant Aclida.CLI.Arguments.Category_Description :=
     (Name        => To_String_Type ("Network"),
      Description => To_String_Type ("Endpoint and connectivity settings."));
   Observability_Cat_Storage : aliased constant Aclida.CLI.Arguments.Category_Description :=
     (Name        => To_String_Type ("Observability"),
      Description => To_String_Type ("Logging, metrics, and tracing knobs."));
   Security_Cat_Storage : aliased constant Aclida.CLI.Arguments.Category_Description :=
     (Name        => To_String_Type ("Security"),
      Description => To_String_Type ("Credentials and authentication material."));
   UI_Cat_Storage : aliased constant Aclida.CLI.Arguments.Category_Description :=
     (Name        => To_String_Type ("UI"),
      Description => To_String_Type ("Terminal output appearance toggles."));
   Performance_Cat_Storage : aliased constant Aclida.CLI.Arguments.Category_Description :=
     (Name        => To_String_Type ("Performance"),
      Description => To_String_Type ("Cache and concurrency tuning."));

   --  Captured handles. Bodies of these factories are Phase-3 stubs in the
   --  current codebase; Phase 6 will wire setters. The API SHAPE shown here
   --  is what every Aclida CLI app uses for standalone env vars.
   PORT_Var : constant Aclida.CLI.Arguments.Argument_Access :=
     Port_Ints.Create_Environment_Variable
       (Name        => To_String_Type ("PORT"),
        Description => To_String_Type ("HTTP server port"),
        Category    => Network_Cat_Storage'Access);

   LOG_LEVEL_Var : constant Aclida.CLI.Arguments.Argument_Access :=
     Level_Enums.Create_Environment_Variable
       (Name        => To_String_Type ("LOG_LEVEL"),
        Description => To_String_Type ("Logging verbosity"),
        Category    => Observability_Cat_Storage'Access);

   API_TOKEN_Var : constant Aclida.CLI.Arguments.Argument_Access :=
     Strs.Create_Environment_Variable
       (Name        => To_String_Type ("API_TOKEN"),
        Description => To_String_Type ("API authentication token"),
        Category    => Security_Cat_Storage'Access,
        Sensitive   => True);

   FORCE_COLOR_Var : constant Aclida.CLI.Arguments.Argument_Access :=
     Bools.Create_Presence_Environment_Variable
       (Name           => To_String_Type ("FORCE_COLOR"),
        Presence_Means => True,
        Description    => To_String_Type ("Force colored output regardless of TTY"),
        Category       => UI_Cat_Storage'Access);

   --  Value-mode boolean: parses the env var string as a Boolean.
   --  Demonstrates FUNC-ENV-007 alias groups (numeric, yes/no, on/off) — all
   --  enabled by default. Help shows: "true/yes/1/on, false/no/0/off".
   ENABLE_CACHE_Var : constant Aclida.CLI.Arguments.Argument_Access :=
     Bools.Create_Environment_Variable
       (Name        => To_String_Type ("ENABLE_CACHE"),
        Description => To_String_Type ("Enable response caching"),
        Category    => Performance_Cat_Storage'Access);

   --  Handler: prints one line per env var summarising Value_Source and the
   --  Is_Sensitive redaction policy. Real typed-value retrieval (Get_Value)
   --  is left for Phase 6 once Has_Value becomes True against real bodies.
   procedure Handle_Report (Context : in out Aclida.CLI.Context.Execution_Context);

end Env_Vars_Handler;
