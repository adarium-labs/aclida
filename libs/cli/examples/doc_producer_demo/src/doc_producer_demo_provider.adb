-------------------------------------------------------------------------------
--  Doc Producer Demo Provider — Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Doc_Producer_Demo_Provider is

   overriding
   function Name (Self : Site_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "docprod.site-config";
   end Name;

   overriding
   function Lookup
     (Self : Site_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result
   is
      pragma Unreferenced (Self, Long_Name, Path);
   begin
      return VP.Make_Absent;
   end Lookup;

end Doc_Producer_Demo_Provider;
