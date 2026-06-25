-------------------------------------------------------------------------------
--  Aclida_Terminal_Test_Support - Shared capability construction helpers
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Purpose:
--    Provides Make_Caps to build a Terminal_Capabilities snapshot for
--    Aclida.Terminal tests, mirroring the style-tests helper. Conservative
--    defaults for fields tests do not care about.

with Termicap.Capabilities;
with Termicap.Color;
with Termicap.Hyperlinks;

package Aclida_Terminal_Test_Support is

   function Make_Caps
     (Color_Level   : Termicap.Color.Color_Level := Termicap.Color.True_Color;
      Hyperlink_Sup : Termicap.Hyperlinks.Hyperlinks_Support :=
        Termicap.Hyperlinks.Supported)
      return Termicap.Capabilities.Terminal_Capabilities;

end Aclida_Terminal_Test_Support;
