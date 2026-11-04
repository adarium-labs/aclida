-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Numeric_Conversions - String_Type adapter for T'Image
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Internal generic adapter wrapping Ada native `T'Wide_Wide_Image` so it
--  produces `String_Type` directly.
--
--  @description
--  `T'Wide_Wide_Image` operates on `Wide_Wide_String`, where each element is
--  one Unicode code-point. This adapter centralises the
--  `Wide_Wide_String` -> `String_Type` bridging so each constrained-type body
--  needs only a single instantiation. Parsing is not done here: a rejected
--  value is a result (ADR-0041), and `T'Wide_Wide_Value` raises.
--
--  Code-point-faithful: every code-point produced by `Image_Of` becomes one
--  code-point in the resulting `String_Type`.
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
   with function Image_Of (V : T) return Wide_Wide_String;
package Aclida.CLI.Types.Numeric_Conversions is

   function Image (V : T) return String_Type;
   --  Render `V` as `String_Type` via `Image_Of`, trimming the leading
   --  space that Ada's `T'Image` emits for non-negative values.

end Aclida.CLI.Types.Numeric_Conversions;
