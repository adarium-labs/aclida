-------------------------------------------------------------------------------
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Termicap.Capabilities;

package body Aclida.Defaults is

   function Resolved_Terminal_Width return Positive is
   begin
      case Terminal_Width.Mode is
         when Forced =>
            return Terminal_Width.Value;

         when Auto   =>
            declare
               Caps : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
            begin
               if Caps.TTY_Stdout then
                  return Caps.Size.Columns;
               else
                  return Terminal_Width.Fallback;
               end if;
            end;
      end case;
   end Resolved_Terminal_Width;

end Aclida.Defaults;
