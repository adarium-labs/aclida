-------------------------------------------------------------------------------
--  Options Demo Types - Representation Configuration for Enum Demo
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Options_Demo_Types is

begin
   Format_Options.Configure_Representation
     (Prefix => To_String_Type ("format_"), Suffix => To_String_Type ("_enum"));
   Format_Options.Set_Value_Representation (Format_Xml_Enum, To_String_Type ("xml-doc"));

   Profile_Options.Configure_Representation
     (Prefix => To_String_Type ("profile_"),
      Suffix => To_String_Type ("_enum"),
      Separator => '_');

end Options_Demo_Types;
