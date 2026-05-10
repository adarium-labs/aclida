-------------------------------------------------------------------------------
--  Aclida.Standard_Strings - Default String Instantiation for Aclida
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Instantiation of Aclida.Strings for Ada.Strings.Unbounded.Unbounded_String.
--
--  @description
--  This package provides the default string abstraction using Unbounded_String.
--  String content is assumed to be UTF-8 encoded, which is the common modern
--  usage. Note that Length and Element operate on bytes (Character values),
--  not Unicode code points.
--
--  For full Unicode support, use the VSS or UXStrings instantiation.
--
--  We use Unbounded_String instead of Standard.String because String is an
--  unconstrained array type which cannot be used as a generic formal private
--  type.
--
--  **Usage:**
--  This is the default instantiation. To use a different string type:
--  1. Create your own operations package (like Aclida.Standard_String_Operations)
--  2. Create your own instantiation of Aclida.Strings
--  3. Use GPR source directory configuration to swap Aclida.String_Types

with Aclida.Strings;
with Aclida.Standard_String_Operations;

package Aclida.Standard_Strings is new
  Aclida.Strings
    (String_Type             => Aclida.Standard_String_Operations.Unbounded_String,
     Character_Type          => Character,
     Null_String             => Aclida.Standard_String_Operations.Null_Unbounded_String,
     --  Core operations
     Length                  => Aclida.Standard_String_Operations.Length,
     Is_Empty                => Aclida.Standard_String_Operations.Is_Empty,
     Element                 => Aclida.Standard_String_Operations.Element,
     Concat_Strings          => Aclida.Standard_String_Operations.Concat_Strings,
     Concat_String_Character => Aclida.Standard_String_Operations.Concat_String_Character,
     Concat_Character_String => Aclida.Standard_String_Operations.Concat_Character_String,
     --  Comparison operations
     "="                     => Aclida.Standard_String_Operations."=",
     "<"                     => Aclida.Standard_String_Operations."<",
     "<="                    => Aclida.Standard_String_Operations."<=",
     ">"                     => Aclida.Standard_String_Operations.">",
     ">="                    => Aclida.Standard_String_Operations.">=",
     --  Conversion operations
     To_String_Type          => Aclida.Standard_String_Operations.To_Unbounded_String,
     To_Latin_1              => Aclida.Standard_String_Operations.To_String,
     --  Extended operations
     Hash                    => Aclida.Standard_String_Operations.Hash,
     Slice                   => Aclida.Standard_String_Operations.Slice,
     Index                   => Aclida.Standard_String_Operations.Index,
     Index_Latin_1           => Aclida.Standard_String_Operations.Index_Latin_1,
     To_Lower                => Aclida.Standard_String_Operations.To_Lower,
     To_Upper                => Aclida.Standard_String_Operations.To_Upper,
     Starts_With             => Aclida.Standard_String_Operations.Starts_With,
     Starts_With_Latin_1     => Aclida.Standard_String_Operations.Starts_With_Latin_1,
     Ends_With               => Aclida.Standard_String_Operations.Ends_With,
     Trim                    => Aclida.Standard_String_Operations.Trim,
     From_Character          => Aclida.Standard_String_Operations.From_Character,
     --  Latin-1 concatenation
     Concat_String_Latin_1   => Aclida.Standard_String_Operations.Concat_String_Latin_1,
     Concat_Latin_1_String   => Aclida.Standard_String_Operations.Concat_Latin_1_String);
