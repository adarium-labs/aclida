-------------------------------------------------------------------------------
--  Showcase App Types — Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with String_Types; use String_Types;

package body Showcase_App_Types is

   ---------------------------------------------------------------------------
   --  Validate_Non_Privileged_Port
   ---------------------------------------------------------------------------

   function Validate_Non_Privileged_Port (Value : Port_Number) return Aclida.CLI.Types.Validation_Result is
   begin
      if Value < 1024 then
         return
           Aclida.CLI.Types.Validation_Failure
             (To_String_Type ("port < 1024 requires root privileges; consider --insecure or a non-privileged port"));
      end if;
      return Aclida.CLI.Types.Validation_Success;
   end Validate_Non_Privileged_Port;

   ---------------------------------------------------------------------------
   --  Validate_No_Whitespace
   ---------------------------------------------------------------------------

   function Validate_No_Whitespace (Value : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Types.Validation_Result is
      Raw : constant String := Value;
   begin
      if Raw'Length = 0 then
         return Aclida.CLI.Types.Validation_Success;
      end if;
      if Raw (Raw'First) = ' ' or else Raw (Raw'Last) = ' ' then
         return
           Aclida.CLI.Types.Validation_Failure
             (To_String_Type ("string value must not have leading or trailing whitespace"));
      end if;
      return Aclida.CLI.Types.Validation_Success;
   end Validate_No_Whitespace;

end Showcase_App_Types;
