--------------------------------------------------------------------------------
--  Aclida.Style - Styled Output Companion Crate for Aclida
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida.Style
--
--  Purpose:
--     Single public package of the aclida_style crate.  Declares the immutable
--     Style_Type builder, the Attribute enumeration, Result instantiations
--     for hex parsing and hyperlink diagnostics, and all public entry points:
--     New_Style, With_Foreground, With_Background, With_Attribute, With_Bold,
--     With_Italic, With_Underline, Merge, Render, Hyperlink, Try_Hyperlink,
--     Strip_Ansi, Visible_Width, Hex, and the named 16-color helpers.
--
--  Responsibilities:
--     * Style_Type tagged private record (FUNC-STYLE-010) with immutable
--       builder API (FUNC-STYLE-012, 013, 015).
--     * Default_Style constant and New_Style constructor (FUNC-STYLE-011).
--     * Merge for parent/child style composition (FUNC-STYLE-016).
--     * Render: capability-aware SGR emission (FUNC-STYLE-020 .. 028).
--     * Hyperlink and Try_Hyperlink for OSC 8 emission (FUNC-STYLE-030 .. 037).
--     * Strip_Ansi tolerant ANSI parser (FUNC-STYLE-040 .. 046).
--     * Visible_Width Unicode-aware measurement (FUNC-STYLE-050 .. 052).
--     * Hex convenience constructor for #RRGGBB / #RGB (FUNC-STYLE-005).
--     * Named 16-color convenience constructors (FUNC-STYLE-006).
--
--  Design Notes:
--     No local color model (@relation(FUNC-STYLE-007)). All color values use
--     types from Termicap.Downsampling. Capability detection is always caller-supplied
--     (FUNC-STYLE-020). Color downsampling is delegated to
--     Termicap.Downsampling.Downsample (FUNC-STYLE-021, 028).
--     pragma Pure is intentionally omitted: Render depends on
--     Termicap.Capabilities.Terminal_Capabilities and dynamic string growth.
--     This is the sole package in aclida_style; there are no child packages.
--
--  Fluent Usage:
--     The builder API is designed for prefix-notation chaining on the tagged
--     Style_Type. Start from either New_Style or Default_Style, then chain
--     With_* functions:
--
--         declare
--            Header_Style : constant Style_Type := New_Style
--                  .With_Foreground (Red)
--                  .With_Background (Bright_Black)
--                  .With_Bold
--                  .With_Italic;
--            Body_Style   : constant Style_Type :=
--               Default_Style.With_Foreground (Cyan);
--         begin
--            Put_Line (Render (Header_Style, "Hello", Caps));
--            Put_Line (Render (Body_Style,   "World", Caps));
--         end;
--
--     Each With_* function returns a fresh Style_Type; the receiver is never
--     mutated. Chains can be arbitrarily long and reordered freely (order is
--     irrelevant — the final Style_Type only records the cumulative effect).
--
--  External Effects: None (all operations are pure functions of their arguments)
--  Thread Safety: All operations are stateless; thread-safe by construction
--  SPARK Status: Off (Phase 3). Spec declarations are compatible with SPARK;
--                promotion deferred to Phase 8 per tech-spec §5.

with Aclida.Errors;
with Aclida.Results;
with String_Types; use String_Types;
with Termicap.Capabilities;
with Termicap.Color;
with Termicap.Downsampling;
with Umwi;

package Aclida.Style is

   ---------------------------------------------------------------------------
   --  Attribute Enumeration (FUNC-STYLE-010)
   ---------------------------------------------------------------------------

   --  Text display attribute values supported by SGR escape sequences.
   --  Reverse_Video is used instead of Reverse (which is an Ada reserved word).
   --  @relation(FUNC-STYLE-010)
   type Attribute is (Bold, Dim, Italic, Underline, Blink, Reverse_Video, Strikethrough);

   --  Packed Boolean array indexed by Attribute.
   --  @relation(FUNC-STYLE-010)
   type Attribute_Array is array (Attribute) of Boolean with Pack;

   ---------------------------------------------------------------------------
   --  Style_Type Tagged Private (FUNC-STYLE-010)
   ---------------------------------------------------------------------------

   --  Immutable style value carrying foreground/background color, text
   --  attributes, and presence flags for Merge inheritance.  All builder
   --  functions return fresh Style_Type values; neither the receiver nor any
   --  stored color value is ever mutated.
   --  @relation(FUNC-STYLE-010)
   type Style_Type is tagged private;

   ---------------------------------------------------------------------------
   --  Default_Style Constant (FUNC-STYLE-011)
   ---------------------------------------------------------------------------

   --  The no-style baseline: no foreground, no background, no attributes.
   --  Has_Foreground = False, Has_Background = False,
   --  Attributes = [others => False],
   --  both color fields initialised to (Level => Termicap.Color.None).
   --  @relation(FUNC-STYLE-011)
   Default_Style : constant Style_Type;

   --  Construct a fresh, empty Style_Type — semantically identical to
   --  Default_Style. Provided as a verb-style constructor for callers who
   --  prefer `New_Style` as the start of a fluent chain.
   --
   --  Fluent usage:
   --     declare
   --        S : constant Style_Type := New_Style
   --              .With_Foreground (Red)
   --              .With_Background (Bright_Black)
   --              .With_Bold
   --              .With_Italic;
   --     begin
   --        ...
   --     end;
   --
   --  @return A fresh Style_Type with no foreground, no background, and no
   --          attributes set.
   --  @relation(FUNC-STYLE-011)
   function New_Style return Style_Type;

   ---------------------------------------------------------------------------
   --  Hex Result Types (FUNC-STYLE-005)
   ---------------------------------------------------------------------------

   --  Result instantiation for the Hex convenience constructor.
   --  Ok_Type    => Termicap.Downsampling.RGB
   --  Error_Type => Aclida.Errors.String_Error
   --  @relation(FUNC-STYLE-005)
   package Hex_Results is new
     Aclida.Results (Success_Type => Termicap.Downsampling.RGB, Error_Type => Aclida.Errors.String_Error);

   subtype Hex_Result is Hex_Results.Result;

   ---------------------------------------------------------------------------
   --  Hyperlink Error and Result Types (FUNC-STYLE-037)
   ---------------------------------------------------------------------------

   --  Discriminates which URL validation rule was violated.
   --  Url_Contains_Control_Char: a code point in U+0000..U+001F or U+007F was
   --    found (FUNC-STYLE-036 clause a).
   --  Url_Contains_ST_Sequence: the two-byte sequence ESC \ (0x1B 0x5C) was
   --    found in the raw byte stream (FUNC-STYLE-036 clause b).
   --  @relation(FUNC-STYLE-037)
   type Hyperlink_Error_Kind is (Url_Contains_Control_Char, Url_Contains_ST_Sequence);

   --  Structured error payload returned by Try_Hyperlink on URL rejection.
   --  Kind              -- identifies the violated validation rule.
   --  Offending_Index   -- 1-based byte index of the first violation in
   --                       Url_Text, or 0 if a meaningful index cannot be
   --                       reported.
   --  @relation(FUNC-STYLE-037)
   type Hyperlink_Error_Record is record
      Kind            : Hyperlink_Error_Kind;
      Offending_Index : Natural;
   end record;

   --  Result instantiation for Try_Hyperlink.
   --  Ok_Type    => String_Type  (the assembled output string)
   --  Error_Type => Hyperlink_Error_Record
   --  @relation(FUNC-STYLE-037)
   package Hyperlink_Results is new Aclida.Results (Success_Type => String_Type, Error_Type => Hyperlink_Error_Record);

   subtype Hyperlink_Result is Hyperlink_Results.Result;

   ---------------------------------------------------------------------------
   --  Hyperlink_Fallback Enumeration (FUNC-STYLE-030)
   ---------------------------------------------------------------------------

   --  Controls what Hyperlink returns when OSC 8 sequences are not emitted.
   --  Plain_Text    -- return Label_Text unchanged (FUNC-STYLE-034).
   --  Text_Then_URL -- return "<Label_Text> (<Url_Text>)" (FUNC-STYLE-035).
   --  @relation(FUNC-STYLE-030)
   type Hyperlink_Fallback is (Plain_Text, Text_Then_URL);

   ---------------------------------------------------------------------------
   --  Builder API — Color Setters (FUNC-STYLE-012, FUNC-STYLE-013)
   ---------------------------------------------------------------------------

   --  Returns a new Style_Type with Has_Foreground set to True and
   --  Foreground_Color updated to the RGB value (stored as True_Color level).
   --  The receiver Style_Value is not mutated.
   --  @param Style_Value  The base style to derive from.
   --  @param Color_Value  A 24-bit sRGB foreground color.
   --  @return A new Style_Type with the foreground set.
   --  @relation(FUNC-STYLE-012)
   function With_Foreground (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.RGB) return Style_Type;

   --  Returns a new Style_Type with Has_Foreground set to True and
   --  Foreground_Color updated to the 256-color index (stored as Extended_256
   --  level, or Basic_16 detection at render time if index is in 0..15).
   --  Callers passing Color_Index_16 values use this overload directly;
   --  the subtype constraint is automatically satisfied.
   --  @param Style_Value  The base style to derive from.
   --  @param Color_Value  A 256-color palette index (0..255).
   --  @return A new Style_Type with the foreground set.
   --  @relation(FUNC-STYLE-012)
   function With_Foreground
     (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.Color_Index_256) return Style_Type;

   --  Returns a new Style_Type with Has_Background set to True and
   --  Background_Color updated to the RGB value.
   --  @param Style_Value  The base style to derive from.
   --  @param Color_Value  A 24-bit sRGB background color.
   --  @return A new Style_Type with the background set.
   --  @relation(FUNC-STYLE-013)
   function With_Background (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.RGB) return Style_Type;

   --  Returns a new Style_Type with Has_Background set to True and
   --  Background_Color updated to the 256-color index.
   --  @param Style_Value  The base style to derive from.
   --  @param Color_Value  A 256-color palette index (0..255).
   --  @return A new Style_Type with the background set.
   --  @relation(FUNC-STYLE-013)
   function With_Background
     (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.Color_Index_256) return Style_Type;

   ---------------------------------------------------------------------------
   --  Builder API — Attribute Setters (FUNC-STYLE-015)
   ---------------------------------------------------------------------------

   --  Returns a new Style_Type with the given Attribute_Value enabled.
   --  Idempotent: applying twice yields the same result as applying once.
   --  @param Style_Value      The base style to derive from.
   --  @param Attribute_Value  The attribute to enable.
   --  @return A new Style_Type with the attribute set.
   --  @relation(FUNC-STYLE-015)
   function With_Attribute (Style_Value : Style_Type; Attribute_Value : Attribute) return Style_Type;

   --  Shortcut for With_Attribute (Style_Value, Bold).
   --  @param Style_Value  The base style to derive from.
   --  @return A new Style_Type with Bold enabled.
   --  @relation(FUNC-STYLE-015)
   function With_Bold (Style_Value : Style_Type) return Style_Type;

   --  Shortcut for With_Attribute (Style_Value, Italic).
   --  @param Style_Value  The base style to derive from.
   --  @return A new Style_Type with Italic enabled.
   --  @relation(FUNC-STYLE-015)
   function With_Italic (Style_Value : Style_Type) return Style_Type;

   --  Shortcut for With_Attribute (Style_Value, Underline).
   --  @param Style_Value  The base style to derive from.
   --  @return A new Style_Type with Underline enabled.
   --  @relation(FUNC-STYLE-015)
   function With_Underline (Style_Value : Style_Type) return Style_Type;

   ---------------------------------------------------------------------------
   --  Style Composition (FUNC-STYLE-016)
   ---------------------------------------------------------------------------

   --  Merges Parent_Style and Child_Style into a new Style_Type applying the
   --  child-override semantics:
   --
   --  (a) Foreground: if Child_Style.Has_Foreground is True, the result
   --      uses Child_Style.Foreground_Color; otherwise the parent value is used.
   --  (b) Background: same rule as (a).
   --  (c) Attributes: element-wise logical OR — any attribute set in either
   --      parent or child is set in the result.
   --
   --  Neither Parent_Style nor Child_Style is mutated.
   --  @param Parent_Style  The base (outer) style.
   --  @param Child_Style   The overriding (inner) style.
   --  @return A new Style_Type reflecting the merged result.
   --  @relation(FUNC-STYLE-016)
   function Merge (Parent_Style : Style_Type; Child_Style : Style_Type) return Style_Type;

   ---------------------------------------------------------------------------
   --  Render (FUNC-STYLE-020 .. 028)
   ---------------------------------------------------------------------------

   --  Wraps Text in a single combined ANSI SGR sequence appropriate for
   --  Capabilities, followed by a full reset (ESC[0m).
   --
   --  Algorithm (per requirements):
   --  1. If Capabilities.Color = None and no attributes are set, return Text
   --     unchanged (FUNC-STYLE-026).
   --  2. For each set color, call Termicap.Downsampling.Downsample to produce
   --     the target-level color, then emit the matching SGR form
   --     (FUNC-STYLE-023, 028).  Color_Index_16 values (0..15 stored as
   --     Extended_256) are kept at Basic_16 when Color /= None
   --     (FUNC-STYLE-022).
   --  3. All SGR parameters combined into one sequence ESC[p1;...;pNm,
   --     ordered: attributes (by ascending Attribute'Pos), then fg, then bg
   --     (FUNC-STYLE-024).
   --  4. Concatenate SGR_Open & Text & ESC[0m (FUNC-STYLE-025).
   --
   --  Postcondition (informal): Strip_Ansi (Render (S, T, C)) = T
   --  (FUNC-STYLE-027).
   --
   --  @param Style_Value   The style to apply.
   --  @param Text          The plain text to wrap.
   --  @param Capabilities  Pre-resolved terminal capabilities from the caller.
   --  @return The ANSI-decorated String_Type, or Text unchanged when no ANSI
   --          is warranted.
   --  @relation(FUNC-STYLE-020)
   --  @relation(FUNC-STYLE-021)
   --  @relation(FUNC-STYLE-022)
   --  @relation(FUNC-STYLE-023)
   --  @relation(FUNC-STYLE-024)
   --  @relation(FUNC-STYLE-025)
   --  @relation(FUNC-STYLE-026)
   --  @relation(FUNC-STYLE-027)
   --  @relation(FUNC-STYLE-028)
   function Render
     (Style_Value  : Style_Type;
      Text         : String_Type;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get) return String_Type;

   ---------------------------------------------------------------------------
   --  Hyperlink — Total Form (FUNC-STYLE-031)
   ---------------------------------------------------------------------------

   --  Returns a String_Type containing an OSC 8 hyperlink sequence, or a
   --  fallback string if the terminal does not support hyperlinks or the URL
   --  fails minimal validation.
   --
   --  Four-state Support policy (FUNC-STYLE-032):
   --    Supported / Likely_Supported -> emit OSC 8 (FUNC-STYLE-033).
   --    Unknown                      -> treated as Unsupported (conservative).
   --    Unsupported                  -> apply Fallback_Policy.
   --
   --  URL validation (FUNC-STYLE-036): rejects if any decoded code point is in
   --  U+0000..U+001F or equals U+007F, or if the raw bytes contain ESC \.
   --  On failure: silently apply Fallback_Policy (FUNC-STYLE-036).
   --
   --  Fallback policies (FUNC-STYLE-034, 035):
   --    Plain_Text    -> return Label_Text unchanged.
   --    Text_Then_URL -> return "<Label_Text> (<Url_Text>)".
   --
   --  This function NEVER raises and NEVER returns a Result.
   --  @param Url_Text        The URL to embed or append.
   --  @param Label_Text      The visible label text.
   --  @param Capabilities    Pre-resolved terminal capabilities.
   --  @param Fallback_Policy Fallback behaviour when OSC 8 is not emitted.
   --  @return A String_Type containing either the OSC 8 sequence or fallback.
   --  @relation(FUNC-STYLE-031)
   --  @relation(FUNC-STYLE-032)
   --  @relation(FUNC-STYLE-033)
   --  @relation(FUNC-STYLE-034)
   --  @relation(FUNC-STYLE-035)
   --  @relation(FUNC-STYLE-036)
   function Hyperlink
     (Url_Text        : String_Type;
      Label_Text      : String_Type;
      Capabilities    : Termicap.Capabilities.Terminal_Capabilities;
      Fallback_Policy : Hyperlink_Fallback := Plain_Text) return String_Type;

   ---------------------------------------------------------------------------
   --  Try_Hyperlink — Diagnostic Result Form (FUNC-STYLE-037)
   ---------------------------------------------------------------------------

   --  Diagnostic variant of Hyperlink that exposes URL-validation failures
   --  to the caller as a Result value.
   --
   --  Happy path (validation succeeds AND Support is Supported/Likely_Supported):
   --    Returns Hyperlink_Results.Ok (Output) where Output is byte-equal to
   --    what Hyperlink would produce.
   --
   --  Fallback path (validation succeeds but Support is Unknown/Unsupported):
   --    Returns Hyperlink_Results.Ok (Fallback_Output) — a missing capability
   --    is NOT a URL fault.
   --
   --  Error path (URL validation fails):
   --    Returns Hyperlink_Results.Err (Hyperlink_Error_Record) carrying the
   --    Kind (Url_Contains_Control_Char or Url_Contains_ST_Sequence) and the
   --    1-based Offending_Index in Url_Text (or 0 if not applicable).
   --
   --  Both Hyperlink and Try_Hyperlink share the same internal validation
   --  routine (FUNC-STYLE-036, FUNC-STYLE-037 clause a).
   --  @param Url_Text        The URL to validate and embed.
   --  @param Label_Text      The visible label text.
   --  @param Capabilities    Pre-resolved terminal capabilities.
   --  @param Fallback_Policy Fallback behaviour when OSC 8 is not emitted.
   --  @return Hyperlink_Result: Ok with the output String_Type, or Err with
   --          structured validation-failure detail.
   --  @relation(FUNC-STYLE-037)
   function Try_Hyperlink
     (Url_Text        : String_Type;
      Label_Text      : String_Type;
      Capabilities    : Termicap.Capabilities.Terminal_Capabilities;
      Fallback_Policy : Hyperlink_Fallback := Plain_Text) return Hyperlink_Result;

   ---------------------------------------------------------------------------
   --  Strip_Ansi (FUNC-STYLE-040 .. 046)
   ---------------------------------------------------------------------------

   --  Returns a copy of Input_Text with all recognised ANSI escape sequences
   --  removed.  Recognised sequence types (FUNC-STYLE-041 .. 044):
   --    - CSI: ESC [ ... final-byte (0x40..0x7E)
   --    - OSC: ESC ] ... BEL or ESC \
   --    - DCS, SOS, PM, APC: ESC P/X/^/_ ... ESC \
   --    - Single-char ESC: ESC followed by 0x40..0x5F (excl. DCS/SOS/PM/APC)
   --  Tolerant of malformed input: lone ESC bytes are dropped and scanning
   --  resumes (FUNC-STYLE-045).
   --
   --  Idempotent: Strip_Ansi (Strip_Ansi (S)) = Strip_Ansi (S) (FUNC-STYLE-046).
   --
   --  @param Input_Text  UTF-8 String_Type to strip.
   --  @return String_Type with all ANSI sequences removed.
   --  @relation(FUNC-STYLE-040)
   --  @relation(FUNC-STYLE-041)
   --  @relation(FUNC-STYLE-042)
   --  @relation(FUNC-STYLE-043)
   --  @relation(FUNC-STYLE-044)
   --  @relation(FUNC-STYLE-045)
   --  @relation(FUNC-STYLE-046)
   function Strip_Ansi (Input_Text : String_Type) return String_Type;

   ---------------------------------------------------------------------------
   --  Visible_Width (FUNC-STYLE-050 .. 052)
   ---------------------------------------------------------------------------

   --  Returns the number of terminal columns that Input_Text occupies when
   --  rendered, ignoring all ANSI escape sequences.
   --
   --  Computation is equivalent to:
   --    Umwi.Count (To_UTF8 (Strip_Ansi (Input_Text)), Conf => Width_Config).Width
   --  All codepoint-width and grapheme-cluster logic is delegated to umwi
   --  (FUNC-STYLE-051).
   --
   --  Invariant: Visible_Width (Render (S, T, C)) = Visible_Width (T)
   --  (FUNC-STYLE-052) — holds because Render only wraps T with zero-visible-
   --  width SGR sequences that Strip_Ansi removes.
   --
   --  @param Input_Text   UTF-8 String_Type to measure.
   --  @param Width_Config Umwi configuration (defaults to Umwi.Default).
   --  @return Terminal column count.
   --  @relation(FUNC-STYLE-050)
   --  @relation(FUNC-STYLE-051)
   --  @relation(FUNC-STYLE-052)
   function Visible_Width (Input_Text : String_Type; Width_Config : Umwi.Configuration := Umwi.Default) return Natural;

   ---------------------------------------------------------------------------
   --  Hex Color Constructor (FUNC-STYLE-005)
   ---------------------------------------------------------------------------

   --  Parses Hex_String as a hex colour in one of two case-insensitive forms:
   --    "#RRGGBB" (length 7) — six hex digits, one pair per RGB component.
   --    "#RGB"    (length 4) — three hex digits; each digit is duplicated:
   --              "#f80" => "#ff8800", "#abc" => "#aabbcc" (OQ-2).
   --
   --  On success, returns Hex_Results.Ok (RGB value).
   --  On failure, returns Hex_Results.Err with a human-readable String_Error:
   --    "missing # prefix"
   --    "length must be 4 or 7 characters"
   --    "invalid hex digit at position N"
   --
   --  No whitespace tolerance, no 0x prefix, no alpha channel.
   --  No exception is raised (FUNC-STYLE-005).
   --
   --  @param Hex_String  A String_Type in "#RRGGBB" or "#RGB" format.
   --  @return Hex_Result: Ok with the RGB record, or Err with a String_Error.
   --  @relation(FUNC-STYLE-005)
   function Hex (Hex_String : String_Type) return Hex_Result;

   ---------------------------------------------------------------------------
   --  Named 16-Color Convenience Constructors (FUNC-STYLE-006)
   ---------------------------------------------------------------------------
   --  Each function returns a Color_Index_16 value (a subtype of
   --  Color_Index_256 in range 0..15).  Callers pass these directly to the
   --  Color_Index_256 overload of With_Foreground / With_Background.
   --
   --  Dark variants (indices 0..7):
   --  @relation(FUNC-STYLE-006)

   Black   : constant Termicap.Downsampling.Color_Index_16 := 0;
   Red     : constant Termicap.Downsampling.Color_Index_16 := 1;
   Green   : constant Termicap.Downsampling.Color_Index_16 := 2;
   Yellow  : constant Termicap.Downsampling.Color_Index_16 := 3;
   Blue    : constant Termicap.Downsampling.Color_Index_16 := 4;
   Magenta : constant Termicap.Downsampling.Color_Index_16 := 5;
   Cyan    : constant Termicap.Downsampling.Color_Index_16 := 6;
   White   : constant Termicap.Downsampling.Color_Index_16 := 7;

   --  Bright variants (indices 8..15):
   --  @relation(FUNC-STYLE-006)

   Bright_Black   : constant Termicap.Downsampling.Color_Index_16 := 8;
   Bright_Red     : constant Termicap.Downsampling.Color_Index_16 := 9;
   Bright_Green   : constant Termicap.Downsampling.Color_Index_16 := 10;
   Bright_Yellow  : constant Termicap.Downsampling.Color_Index_16 := 11;
   Bright_Blue    : constant Termicap.Downsampling.Color_Index_16 := 12;
   Bright_Magenta : constant Termicap.Downsampling.Color_Index_16 := 13;
   Bright_Cyan    : constant Termicap.Downsampling.Color_Index_16 := 14;
   Bright_White   : constant Termicap.Downsampling.Color_Index_16 := 15;

private

   ---------------------------------------------------------------------------
   --  Style_Type Private Record Layout (FUNC-STYLE-010)
   ---------------------------------------------------------------------------

   --  Downsampled_Color default is (Level => None), which is the "unset"
   --  sentinel.  The Has_Foreground / Has_Background booleans independently
   --  record intent for Merge: Has_X = False means "no opinion, inherit from
   --  parent"; Has_X = True & Level = None means "explicitly clear" (forward-
   --  compatible slot for a future With_Foreground_None setter).
   --  Downsampled_Color default discriminant is Color_Level'First = None.
   --  Using the mutable default form (no explicit discriminant constraint)
   --  allows stack allocation without secondary stack.
   type Style_Type is tagged record
      Foreground_Color : Termicap.Downsampling.Downsampled_Color := (Level => Termicap.Color.None);
      Background_Color : Termicap.Downsampling.Downsampled_Color := (Level => Termicap.Color.None);
      Has_Foreground   : Boolean := False;
      Has_Background   : Boolean := False;
      Attributes       : Attribute_Array := [others => False];
   end record;

   Default_Style : constant Style_Type :=
     (Foreground_Color => (Level => Termicap.Color.None),
      Background_Color => (Level => Termicap.Color.None),
      Has_Foreground   => False,
      Has_Background   => False,
      Attributes       => [others => False]);

end Aclida.Style;
