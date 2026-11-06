-------------------------------------------------------------------------------
--  Aclida.CLI.Value_Providers.Handle.Callbacks - Value provider dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Value_Providers.Handle.Callbacks
  with SPARK_Mode => Off
is

   procedure Dispatch_Lookup
     (Item      : Handle;
      Long_Name : String_Types.String_Type;
      Path      : Aclida.CLI.Value_Providers.Command_Path;
      Result    : out Aclida.CLI.Value_Providers.Lookup_Result) is
   begin
      --  Boundary B-CB-1: the provider is user code. Its exceptions propagate.
      Result := Target (Item).all.Lookup (Long_Name, Path);
   end Dispatch_Lookup;

   procedure Dispatch_Name (Item : Handle; Result : out String_Types.String_Type) is
   begin
      --  Boundary B-CB-1: the provider is user code. Its exceptions propagate.
      Result := Target (Item).all.Name;
   end Dispatch_Name;

end Aclida.CLI.Value_Providers.Handle.Callbacks;
