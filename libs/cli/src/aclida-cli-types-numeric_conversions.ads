-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Numeric_Conversions - String_Type adapter for T'Value / T'Image
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Internal generic adapter wrapping Ada native `T'Wide_Wide_Value` and
--  `T'Wide_Wide_Image` attribute functions so they accept and produce
--  `String_Type` directly.
--
--  @description
--  Ada's `T'Wide_Wide_Value` and `T'Wide_Wide_Image` operate on
--  `Wide_Wide_String`, where each element is one Unicode code-point.
--  The constrained-type bodies under `Aclida.CLI.Types.Constrained.*`
--  exchange `String_Type` with their callers (the type provided by the
--  `anystrings` backend); this adapter centralises the
--  `String_Type` <-> `Wide_Wide_String` bridging so each constrained-type
--  body needs only a single instantiation.
--
--  Code-point-faithful: every Unicode code-point of the `String_Type`
--  input becomes one `Wide_Wide_Character` in the `Value_Of` argument,
--  and every code-point produced by `Image_Of` becomes one code-point in
--  the resulting `String_Type`. This preserves supplementary-plane
--  characters (> U+FFFF), notably useful for enumeration types whose
--  representation strings may contain such characters and which the
--  Latin-1-bounded `T'Image` would lose.
--
--  `Image` trims the leading space that Ada's `T'Wide_Wide_Image` emits
--  for non-negative values, matching the existing `Natural_Image` helper
--  in `aclida-cli-arity.adb`.
--
--  This package is an internal implementation helper for the
--  constrained-type bodies. It is not listed in any meta-package and not
--  documented in the public API. (Ada does not allow generic private child
--  packages, so the package is visible at the language level — callers
--  outside `Aclida.CLI.Types.Constrained.*` should not depend on it.)

with String_Types; use String_Types;

generic
   type T is private;
   with function Value_Of (S : Wide_Wide_String) return T;
   with function Image_Of (V : T) return Wide_Wide_String;
package Aclida.CLI.Types.Numeric_Conversions is

   function Value (S : String_Type) return T;
   --  Parse `S` as a value of type `T` via `Value_Of`. Propagates
   --  `Constraint_Error` on parse failure (matching `T'Value` semantics).

   function Image (V : T) return String_Type;
   --  Render `V` as `String_Type` via `Image_Of`, trimming the leading
   --  space that Ada's `T'Image` emits for non-negative values.

   function Try_Value (S : String_Type; Result : out T) return Boolean;
   --  Return `True` and assign the parsed value to `Result` when `S`
   --  parses successfully; return `False` otherwise. `Result` is undefined
   --  on failure.

end Aclida.CLI.Types.Numeric_Conversions;
