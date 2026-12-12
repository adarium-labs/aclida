-------------------------------------------------------------------------------
--  Options Demo Types - Representation Configuration for Enum Demo
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Options_Demo_Types is

begin
   Format_Options.Configure_Representation (Prefix => "format_", Suffix => "_enum");
   Format_Options.Set_Value_Representation (Format_Xml_Enum, "xml-doc");

   Profile_Options.Configure_Representation
     (Prefix => "profile_", Suffix => "_enum", Separator => "_");

end Options_Demo_Types;
