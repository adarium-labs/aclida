-------------------------------------------------------------------------------
--  Aclida.Standard_Strings - Default String Instantiation for Aclida
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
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

with Aclida.Strings;
with Aclida.Standard_String_Operations;

package Aclida.Standard_Strings is new Aclida.Strings
  (String_Type              => Aclida.Standard_String_Operations.Unbounded_String,
   Character_Type           => Character,
   Null_String              => Aclida.Standard_String_Operations.Null_Unbounded_String,
   Length                   => Aclida.Standard_String_Operations.Length,
   Is_Empty                 => Aclida.Standard_String_Operations.Is_Empty,
   Element                  => Aclida.Standard_String_Operations.Element,
   Concat_Strings           => Aclida.Standard_String_Operations.Concat_Strings,
   Concat_String_Character  =>
     Aclida.Standard_String_Operations.Concat_String_Character,
   Concat_Character_String  =>
     Aclida.Standard_String_Operations.Concat_Character_String,
   "="                      => Aclida.Standard_String_Operations."=",
   "<"                      => Aclida.Standard_String_Operations."<",
   "<="                     => Aclida.Standard_String_Operations."<=",
   ">"                      => Aclida.Standard_String_Operations.">",
   ">="                     => Aclida.Standard_String_Operations.">=");
