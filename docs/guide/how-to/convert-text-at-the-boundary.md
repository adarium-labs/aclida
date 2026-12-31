# How To: Convert Text at the Boundary

This guide shows how an application converts between Aclida's text type,
`Aclida.UTF_8.UTF_8_String`, and the Ada string types it already uses:
`String` holding Latin-1, `Ada.Strings.Unbounded.Unbounded_String`, and
`Wide_Wide_String`.

## Problem

Aclida takes its text as `Aclida.UTF_8.UTF_8_String`: a `String` whose octets
are well-formed UTF-8. Your text lives in another form, and you need to move it
across the boundary in both directions and to reject octets that are not UTF-8.

Aclida ships no conversion adapters. The conversions below use the standard
library (`Ada.Strings.UTF_Encoding`), your own type, or a library your application
already uses (VSS and UXStrings, steps 5 and 6). Those libraries are dependencies
of your application, not of Aclida. The one rule Aclida
asks of you: a `UTF_8_String` is built only from octets that
`Aclida.UTF_8.Is_Well_Formed` accepts (step 4).

```mermaid
flowchart LR
    Octets["Octets from outside"] --> Check{"Is_Well_Formed?"}
    Check -- yes --> Text["UTF_8_String"]
    Check -- no --> Report["Validate: error and offset"]
```

## Steps

Every program below is one file of the example crate
`libs/common/examples/utf8_interop`, and its output is checked by the
end-to-end tests (see Verify).

### 1. Keep an Unbounded_String that holds UTF-8

The application keeps its text in `Unbounded_String`. Aclida never sees that
type: convert with `To_String`, check the octets, and convert back with
`To_Unbounded_String` when you store the result.

```ada unbounded_round_trip.adb
--  unbounded_round_trip - an Ada.Strings.Unbounded text holding UTF-8 octets,
--  converted to Aclida.UTF_8.UTF_8_String and back.
--
--  Demonstrates:
--    - the application keeps its text in Unbounded_String, which Aclida never sees;
--    - the octets are checked with Aclida.UTF_8.Is_Well_Formed before the conversion;
--    - the conversion back is To_Unbounded_String, an application-side call.
--
--  Usage:
--    alr build
--    ./bin/unbounded_round_trip

with Ada.Strings.Unbounded;
with Ada.Text_IO;

with Aclida.UTF_8;

procedure Unbounded_Round_Trip is

   use Ada.Strings.Unbounded;

   --  "caf" + e-acute (UTF-8 C3 A9) + space + euro sign (UTF-8 E2 82 AC).
   Octets : constant String :=
     "caf"
     & Character'Val (16#C3#)
     & Character'Val (16#A9#)
     & " "
     & Character'Val (16#E2#)
     & Character'Val (16#82#)
     & Character'Val (16#AC#);

   Stored : constant Unbounded_String := To_Unbounded_String (Octets);

   --  The destination starts empty: only the conversion below fills it, so the
   --  comparison checks what the round trip produced, not the input itself.
   Back : Unbounded_String;
begin
   if Aclida.UTF_8.Is_Well_Formed (To_String (Stored)) then
      declare
         Text : constant Aclida.UTF_8.UTF_8_String := To_String (Stored);
      begin
         Ada.Text_IO.Put_Line ("text: " & Text);
         Ada.Text_IO.Put_Line ("octets:" & Text'Length'Image);
         Back := To_Unbounded_String (Text);
      end;
   else
      Ada.Text_IO.Put_Line ("error: the stored octets are not UTF-8");
   end if;

   Ada.Text_IO.Put_Line ("equal: " & Boolean'Image (To_String (Back) = Octets));
end Unbounded_Round_Trip;
```

Output:

```text unbounded_round_trip output
text: café €
octets: 9
equal: TRUE
```

### 2. Convert a Latin-1 String

`Ada.Strings.UTF_Encoding.Strings.Encode` reads each character of a Latin-1
`String` as one code point and returns its UTF-8 octets. `Decode` goes the
other way. `Decode` raises `Ada.Strings.UTF_Encoding.Encoding_Error` for a code
point above U+00FF, because Latin-1 has no octet for it.

The standard library names its result `Ada.Strings.UTF_Encoding.UTF_8_String`,
which is a plain `String`. Only `Aclida.UTF_8.UTF_8_String` carries the
well-formedness predicate, so assign the result to that subtype.

```ada latin1_round_trip.adb
--  latin1_round_trip - a Latin-1 String encoded to UTF-8 and decoded back with
--  Ada.Strings.UTF_Encoding.Strings. The standard library does the transcoding;
--  Aclida only receives the UTF-8 result.
--
--  Demonstrates:
--    - Encode: each Latin-1 character becomes one code point, UTF-8 encoded;
--    - Decode: UTF-8 back to Latin-1, which fails for code points above U+00FF.
--
--  Usage:
--    alr build
--    ./bin/latin1_round_trip

with Ada.Strings.UTF_Encoding;
with Ada.Strings.UTF_Encoding.Strings;
with Ada.Text_IO;

with Aclida.UTF_8;

procedure Latin1_Round_Trip is

   --  "caf" + e-acute as the single Latin-1 octet E9.
   Latin1 : constant String := "caf" & Character'Val (16#E9#);

   --  The same text as UTF-8 octets: e-acute becomes C3 A9.
   Encoded : constant Aclida.UTF_8.UTF_8_String := Ada.Strings.UTF_Encoding.Strings.Encode (Latin1);

   Decoded : constant String := Ada.Strings.UTF_Encoding.Strings.Decode (Encoded);

   --  Euro sign U+20AC as UTF-8 octets E2 82 AC: above U+00FF, so Latin-1 has no octet for it.
   Euro : constant Aclida.UTF_8.UTF_8_String :=
     Character'Val (16#E2#) & Character'Val (16#82#) & Character'Val (16#AC#);
begin
   Ada.Text_IO.Put_Line ("text: " & Encoded);
   Ada.Text_IO.Put_Line ("octets:" & Encoded'Length'Image);
   Ada.Text_IO.Put_Line ("equal: " & Boolean'Image (Decoded = Latin1));

   begin
      declare
         Unused : constant String := Ada.Strings.UTF_Encoding.Strings.Decode (Euro);
      begin
         Ada.Text_IO.Put_Line ("unexpected: the euro sign decoded to Latin-1");
      end;
   exception
      when Ada.Strings.UTF_Encoding.Encoding_Error =>
         Ada.Text_IO.Put_Line ("cannot decode: U+20AC has no Latin-1 octet");
   end;
end Latin1_Round_Trip;
```

Output:

```text latin1_round_trip output
text: café
octets: 5
equal: TRUE
cannot decode: U+20AC has no Latin-1 octet
```

### 3. Convert a Wide_Wide_String

A `Wide_String` holds 16-bit units, so a code point above U+FFFF does not fit
in one of its characters. Use `Wide_Wide_String` for such text, and
`Ada.Strings.UTF_Encoding.Wide_Wide_Strings` to encode and decode it. One
`Wide_Wide_Character` is one code point, whatever its UTF-8 length.

```ada wide_wide_round_trip.adb
--  wide_wide_round_trip - a Wide_Wide_String with a code point outside the Basic
--  Multilingual Plane, encoded to UTF-8 and decoded back with
--  Ada.Strings.UTF_Encoding.Wide_Wide_Strings.
--
--  Demonstrates:
--    - one Wide_Wide_Character is one code point, whatever its UTF-8 length;
--    - U+1F600 (GRINNING FACE) takes four UTF-8 octets, U+00E9 takes two.
--
--  Usage:
--    alr build
--    ./bin/wide_wide_round_trip

with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Ada.Text_IO;

with Aclida.UTF_8;

procedure Wide_Wide_Round_Trip is

   --  "a", U+1F600 GRINNING FACE, U+00E9 (e-acute): three code points.
   Sample : constant Wide_Wide_String := "a" & Wide_Wide_Character'Val (16#1F600#) & Wide_Wide_Character'Val (16#E9#);

   Encoded : constant Aclida.UTF_8.UTF_8_String := Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode (Sample);

   Decoded : constant Wide_Wide_String := Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Decode (Encoded);
begin
   Ada.Text_IO.Put_Line ("text: " & Encoded);
   Ada.Text_IO.Put_Line ("code points:" & Sample'Length'Image);
   Ada.Text_IO.Put_Line ("octets:" & Encoded'Length'Image);
   Ada.Text_IO.Put_Line ("equal: " & Boolean'Image (Decoded = Sample));
end Wide_Wide_Round_Trip;
```

Output:

```text wide_wide_round_trip output
text: a😀é
code points: 3
octets: 7
equal: TRUE
```

### 4. Accept or reject octets from outside

Octets from outside the program arrive as a `String`. Convert them to
`Aclida.UTF_8.UTF_8_String` only under an `Is_Well_Formed` test, as the
program does. When the test fails, `Aclida.UTF_8.Validation.Validate` returns
the first error and its `Offset`, an index in the string's `'Range`, for the
diagnostic.

`Validate` is a diagnostic tool. A successful `Validate` result does not
establish `Is_Well_Formed` for the compiler: keep the `Is_Well_Formed` test in
front of the conversion.

```ada validate_octets.adb
--  validate_octets - octets from outside the program become a UTF_8_String only
--  when Aclida.UTF_8.Is_Well_Formed accepts them; Aclida.UTF_8.Validation.Validate
--  gives the first error and its offset for a diagnostic.
--
--  Demonstrates:
--    - the conversion guarded by Is_Well_Formed, which is the only path to a UTF_8_String;
--    - Validate for the message of a rejected input (its Ok result is not a conversion).
--
--  Usage:
--    alr build
--    ./bin/validate_octets

with Ada.Text_IO;

with Aclida.UTF_8;
with Aclida.UTF_8.Validation;

procedure Validate_Octets is

   procedure Accept_Or_Report (Octets : String) is
   begin
      if Aclida.UTF_8.Is_Well_Formed (Octets) then
         declare
            Text : constant Aclida.UTF_8.UTF_8_String := Octets;
         begin
            Ada.Text_IO.Put_Line ("accepted: " & Text);
         end;
      else
         declare
            Result : constant Aclida.UTF_8.Validation.Validation_Result := Aclida.UTF_8.Validation.Validate (Octets);
         begin
            if Result.Is_Ok then
               Ada.Text_IO.Put_Line ("rejected: no error reported");
            else
               Ada.Text_IO.Put_Line
                 ("rejected: "
                  & Aclida.UTF_8.Validation.UTF_8_Decode_Error'Image (Result.Error)
                  & " at offset"
                  & Result.Offset'Image);
            end if;
         end;
      end if;
   end Accept_Or_Report;

   --  "caf" + e-acute as UTF-8 (C3 A9): well-formed.
   Utf8_Input : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);

   --  "caf" + e-acute as the Latin-1 octet E9: a lead byte with no continuation.
   Latin1_Input : constant String := "caf" & Character'Val (16#E9#);
begin
   Accept_Or_Report (Utf8_Input);
   Accept_Or_Report (Latin1_Input);
end Validate_Octets;
```

Output:

```text validate_octets output
accepted: café
rejected: TRUNCATED_SEQUENCE at offset 4
```

### 5. Convert a VSS Virtual_String

VSS (`vss_text`) keeps its text in `VSS.Strings.Virtual_String`.
`VSS.Strings.Conversions.To_UTF_8_String` returns the UTF-8 octets of a
`Virtual_String`, and `VSS.Strings.Conversions.To_Virtual_String` builds one
from UTF-8 octets. Check the octets with `Is_Well_Formed` before the conversion
to `UTF_8_String`, as in step 4.

VSS belongs to the application, not to Aclida. This example crate declares
`vss_text` in its own `alire.toml`; the Aclida crates do not depend on it.

```ada vss_round_trip.adb
--  vss_round_trip - a VSS Virtual_String holding a non-ASCII text, converted to
--  Aclida.UTF_8.UTF_8_String and back into a fresh Virtual_String with the
--  VSS.Strings.Conversions functions. VSS is a dependency of this example crate
--  only: the application that uses VSS declares it, Aclida does not.
--
--  Demonstrates:
--    - To_UTF_8_String gives the UTF-8 octets of a Virtual_String;
--    - the octets are checked with Aclida.UTF_8.Is_Well_Formed before the conversion;
--    - the conversion back is To_Virtual_String, into a destination that starts empty;
--    - U+1F600 (GRINNING FACE) takes four UTF-8 octets, like any non-BMP code point.
--
--  Usage:
--    alr build
--    ./bin/vss_round_trip

with Ada.Text_IO;

with VSS.Strings;
with VSS.Strings.Conversions;

with Aclida.UTF_8;

procedure Vss_Round_Trip is

   --  "caf" + e-acute (C3 A9) + space + grinning face (F0 9F 98 80) + space + euro sign (E2 82 AC).
   Octets : constant String :=
     "caf"
     & Character'Val (16#C3#)
     & Character'Val (16#A9#)
     & " "
     & Character'Val (16#F0#)
     & Character'Val (16#9F#)
     & Character'Val (16#98#)
     & Character'Val (16#80#)
     & " "
     & Character'Val (16#E2#)
     & Character'Val (16#82#)
     & Character'Val (16#AC#);

   Source : constant VSS.Strings.Virtual_String := VSS.Strings.Conversions.To_Virtual_String (Octets);

   --  The destination starts empty: only the conversion below fills it, so the
   --  comparison checks what the round trip produced, not the input itself.
   Back : VSS.Strings.Virtual_String;
begin
   declare
      Encoded : constant String := VSS.Strings.Conversions.To_UTF_8_String (Source);
   begin
      if Aclida.UTF_8.Is_Well_Formed (Encoded) then
         declare
            Text : constant Aclida.UTF_8.UTF_8_String := Encoded;
         begin
            Ada.Text_IO.Put_Line ("text: " & Text);
            Ada.Text_IO.Put_Line ("octets:" & Text'Length'Image);
            Back := VSS.Strings.Conversions.To_Virtual_String (Text);
         end;
      else
         Ada.Text_IO.Put_Line ("error: the VSS text is not UTF-8");
      end if;
   end;

   Ada.Text_IO.Put_Line ("equal: " & Boolean'Image (VSS.Strings.Conversions.To_UTF_8_String (Back) = Octets));
end Vss_Round_Trip;
```

Output:

```text vss_round_trip output
text: café 😀 €
octets: 14
equal: TRUE
```

### 6. Convert a UXStrings UXString

UXStrings (`uxstrings`, the UXS5 variant) keeps its text in `UXStrings.UXString`.
`UXStrings.To_UTF_8` returns its UTF-8 octets, without a byte order mark by
default, and `UXStrings.From_UTF_8` builds a `UXString` from UTF-8 octets. Check
the octets with `Is_Well_Formed` before the conversion to `UTF_8_String`, as in
step 4.

UXStrings belongs to the application, not to Aclida. This example crate declares
`uxstrings` in its own `alire.toml`; the Aclida crates do not depend on it.

```ada uxstrings_round_trip.adb
--  uxstrings_round_trip - a UXStrings UXString holding a non-ASCII text, converted to
--  Aclida.UTF_8.UTF_8_String and back into a fresh UXString with To_UTF_8 and From_UTF_8.
--  UXStrings is a dependency of this example crate only: the application that uses
--  UXStrings declares it, Aclida does not.
--
--  Demonstrates:
--    - To_UTF_8 gives the UTF-8 octets of a UXString, with no byte order mark by default;
--    - the octets are checked with Aclida.UTF_8.Is_Well_Formed before the conversion;
--    - the conversion back is From_UTF_8, into a destination that starts empty;
--    - U+1F600 (GRINNING FACE) takes four UTF-8 octets, like any non-BMP code point.
--
--  Usage:
--    alr build
--    ./bin/uxstrings_round_trip

with Ada.Text_IO;

with UXStrings;

with Aclida.UTF_8;

procedure UXStrings_Round_Trip is

   --  "caf" + e-acute (C3 A9) + space + grinning face (F0 9F 98 80) + space + euro sign (E2 82 AC).
   Octets : constant String :=
     "caf"
     & Character'Val (16#C3#)
     & Character'Val (16#A9#)
     & " "
     & Character'Val (16#F0#)
     & Character'Val (16#9F#)
     & Character'Val (16#98#)
     & Character'Val (16#80#)
     & " "
     & Character'Val (16#E2#)
     & Character'Val (16#82#)
     & Character'Val (16#AC#);

   Source : constant UXStrings.UXString := UXStrings.From_UTF_8 (Octets);

   --  The destination starts empty: only the conversion below fills it, so the
   --  comparison checks what the round trip produced, not the input itself.
   Back : UXStrings.UXString;
begin
   declare
      Encoded : constant String := UXStrings.To_UTF_8 (Source);
   begin
      if Aclida.UTF_8.Is_Well_Formed (Encoded) then
         declare
            Text : constant Aclida.UTF_8.UTF_8_String := Encoded;
         begin
            Ada.Text_IO.Put_Line ("text: " & Text);
            Ada.Text_IO.Put_Line ("octets:" & Text'Length'Image);
            Back := UXStrings.From_UTF_8 (Text);
         end;
      else
         Ada.Text_IO.Put_Line ("error: the UXString is not UTF-8");
      end if;
   end;

   Ada.Text_IO.Put_Line ("equal: " & Boolean'Image (UXStrings.To_UTF_8 (Back) = Octets));
end UXStrings_Round_Trip;
```

Output:

```text uxstrings_round_trip output
text: café 😀 €
octets: 14
equal: TRUE
```

### 7. Other string types

An anystrings `String_Type` converts with its own `To_UTF_8` function and the
checked `From_UTF_8` function; see the anystrings documentation, text-model § 5.

## Verify

Build the example crate and run each program:

```text
cd libs/common/examples/utf8_interop
alr build
./bin/unbounded_round_trip
./bin/latin1_round_trip
./bin/wide_wide_round_trip
./bin/validate_octets
./bin/vss_round_trip
./bin/uxstrings_round_trip
```

The end-to-end tests check the output of each program: bbt compares it exactly,
ignoring blank lines (`--ignore_blank_lines`). They also check that each output
block above, labelled with its program, equals that output, and that each
program above equals its source file. From the repository root, run:

```text
tools/run_e2e.sh utf8_interop
```

## See Also

- [ADR-0045: one UTF-8 string type](../../adr/0045-utf8-string-type.md): why the text type is UTF-8 only.
