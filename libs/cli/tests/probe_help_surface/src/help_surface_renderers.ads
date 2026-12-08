-------------------------------------------------------------------------------
--  Help_Surface_Renderers - Application-style Renderer_Func for the probe
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Help_Surface_Renderers
--
--  Purpose:
--    A library-level Renderer_Func the positive probe installs through
--    Root_Command.Set_Section_Renderer.  It pulls its section through the
--    public Aclida.CLI.Help query facade and returns a Terminal_Buffer, the
--    v2 extension contract (ADR-0036).
--
--  External Effects: None
--  Thread Safety: Not applicable
--  SPARK Status: Not applicable (probe code)

with String_Types; use String_Types;
with Aclida.CLI.Help;

with Aclida_Test_Terminal;

package Help_Surface_Renderers is

   function Facade_Renderer
     (Document : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index)
      return Aclida_Test_Terminal.Terminal_Buffer;

end Help_Surface_Renderers;
