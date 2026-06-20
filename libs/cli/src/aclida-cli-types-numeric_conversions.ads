-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Numeric_Conversions - String_Type adapter for T'Value / T'Image
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Internal generic adapter wrapping Ada native `T'Value` and `T'Image`
--  attribute functions so they accept and produce `String_Type` directly.
--
--  @description
--  Ada's `T'Value` and `T'Image` operate on the native `String` type. The
--  constrained-type bodies under `Aclida.CLI.Types.Constrained.*` exchange
--  `String_Type` with their callers (the type provided by the `anystrings`
--  backend) and previously bridged the gap with hand-written
--  `To_Latin_1`/`To_String_Type` round-trips at every call site. This
--  adapter centralises that bridging so each constrained-type body needs
--  only a single instantiation.
--
--  Encoding-blind: numeric digits, signs and the period separator are
--  ASCII-stable across UTF-8 and Latin-1, so the body uses `As_UTF_8` for
--  the `String_Type -> String` conversion without information loss for
--  valid numeric input. Non-numeric `String_Type` simply fails `Value_Of`
--  and is reported as a `Constraint_Error` (`Value`) or a `False` result
--  (`Try_Value`).
--
--  `Image` trims the leading space that Ada's `T'Image` emits for
--  non-negative values, matching the existing `Natural_Image` helper in
--  `aclida-cli-arity.adb`.
--
--  This package is an internal implementation helper for the
--  constrained-type bodies. It is not listed in any meta-package and not
--  documented in the public API. (Ada does not allow generic private child
--  packages, so the package is visible at the language level — callers
--  outside `Aclida.CLI.Types.Constrained.*` should not depend on it.)

with String_Types; use String_Types;

generic
   type T is private;
   with function Value_Of (S : String) return T;
   with function Image_Of (V : T) return String;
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
