-------------------------------------------------------------------------------
--  aclida_docgen - Command_Handlers: library-level dispatch sink
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Command_Handlers
--
--  Purpose:
--    The root handler of the dogfooding command surface (ADR-0028), held at
--    LIBRARY LEVEL exactly as the framework's captured-handle pattern
--    requires (ADR-0015): an access-to-subprogram stored inside the root
--    command must denote a library-level procedure, not a nested one.
--    Aclida_Docgen.Command installs Handle_Parse and reads Handler_Ran
--    after the run to distinguish a real dispatch from a framework early
--    exit (--help / --version).
--
--  External Effects: None — sets an in-memory flag.
--  Thread Safety: Not thread-safe (single-threaded tool).
--  SPARK Status: None (SPARK_Mode Off for uniformity).

with Aclida.CLI.Context;

package Aclida_Docgen.Command_Handlers
  with SPARK_Mode => Off
is

   --  Set True by Handle_Parse when the framework actually executes the
   --  root handler (a successful, non-early-exit dispatch).
   Ran : Boolean := False;

   --  Minimal dispatch sink.  Value mapping happens in Options.Parse after
   --  the run (it needs Result-based error details the handler's procedure
   --  signature cannot express); this handler only marks the run as
   --  dispatched-and-executed.
   procedure Handle_Parse (Context : in out Aclida.CLI.Context.Execution_Context);

   --  Reset the dispatch flag for a fresh parse run.
   procedure Reset;

end Aclida_Docgen.Command_Handlers;
