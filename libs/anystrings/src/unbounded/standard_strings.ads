-------------------------------------------------------------------------------
--  Standard_Strings - Default String Instantiation
--
--  Copyright (c) 2025 Anystrings Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Instantiation of Strings for Ada.Strings.Unbounded.Unbounded_String.
--
--  @description
--  This package provides the default string abstraction using Unbounded_String.
--  String content is assumed to be UTF-8 encoded. Length and Element operate
--  on bytes (Character values), not Unicode code points.

with Strings;
with Standard_String_Operations;

package Standard_Strings is new
  Strings
    (String_Type             => Standard_String_Operations.Unbounded_String,
     Character_Type          => Character,
     Null_String             => Standard_String_Operations.Null_Unbounded_String,
     Length                  => Standard_String_Operations.Length,
     Is_Empty                => Standard_String_Operations.Is_Empty,
     Element                 => Standard_String_Operations.Element,
     Concat_Strings          => Standard_String_Operations.Concat_Strings,
     Concat_String_Character => Standard_String_Operations.Concat_String_Character,
     Concat_Character_String => Standard_String_Operations.Concat_Character_String,
     "="                     => Standard_String_Operations."=",
     "<"                     => Standard_String_Operations."<",
     "<="                    => Standard_String_Operations."<=",
     ">"                     => Standard_String_Operations.">",
     ">="                    => Standard_String_Operations.">=",
     To_String_Type          => Standard_String_Operations.To_Unbounded_String,
     To_Latin_1              => Standard_String_Operations.To_String,
     Hash                    => Standard_String_Operations.Hash,
     Slice                   => Standard_String_Operations.Slice,
     Index                   => Standard_String_Operations.Index,
     Index_Latin_1           => Standard_String_Operations.Index_Latin_1,
     To_Lower                => Standard_String_Operations.To_Lower,
     To_Upper                => Standard_String_Operations.To_Upper,
     Starts_With             => Standard_String_Operations.Starts_With,
     Starts_With_Latin_1     => Standard_String_Operations.Starts_With_Latin_1,
     Ends_With               => Standard_String_Operations.Ends_With,
     Trim                    => Standard_String_Operations.Trim,
     From_Character          => Standard_String_Operations.From_Character,
     Concat_String_Latin_1   => Standard_String_Operations.Concat_String_Latin_1,
     Concat_Latin_1_String   => Standard_String_Operations.Concat_Latin_1_String);
