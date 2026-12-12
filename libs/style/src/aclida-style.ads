--------------------------------------------------------------------------------
--  Aclida.Style - Styled Output Companion Crate for Aclida (v2 amendment)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida.Style
--
--  Purpose:
--     Single public package of the aclida_style crate.  Declares the immutable
--     Style_Type builder, the Attribute enumeration, Result instantiations
--     for hex parsing, hyperlink diagnostics, and Color_Profile parsing, and
--     all public entry points: New_Style, With_Foreground, With_Background,
--     With_Attribute, With_Bold, With_Italic, With_Underline,
--     With_True_Color, With_Color_256, Adaptive_Color_For,
--     With_Unknown_Background_Fallback, Merge, Render, Hyperlink,
--     Try_Hyperlink, Strip_Ansi, Visible_Width, Hex, Current_Background_Mode,
--     Refresh_Background_Cache, Set_Background_Detection_Strategy,
--     Current_Background_Detection_Strategy, and the named 16-color helpers.
--
--  Responsibilities (v1 retained):
--     * Style_Type tagged private record (FUNC-STYLE-010) with immutable
--       builder API (FUNC-STYLE-012, 013, 015).
--     * Default_Style constant and New_Style constructor (FUNC-STYLE-011).
--     * Merge for parent/child style composition (FUNC-STYLE-016).
--     * Render: capability-aware SGR emission (FUNC-STYLE-020 .. 028).
--     * Hyperlink and Try_Hyperlink for OSC 8 emission (FUNC-STYLE-030 .. 037);
--       one destination-plus-detection gate emits OSC 8 only when the
--       destination stream is a TTY and hyperlink Support is Supported
--       (CONOPS 5.1, FUNC-STYLE-032).  Hyperlink_Capabilities actively
--       confirms a passively Likely_Supported TTY destination with one
--       bounded XTVERSION query per stream per run.
--     * Strip_Ansi tolerant ANSI parser (FUNC-STYLE-040 .. 046).
--     * Visible_Width Unicode-aware measurement (FUNC-STYLE-050 .. 052).
--     * Hex convenience constructor for #RRGGBB / #RGB (FUNC-STYLE-005).
--     * Named 16-color convenience constructors (FUNC-STYLE-006).
--
--  Responsibilities (v2 added):
--     * Background_Mode native ternary enumeration (FUNC-STYLE-060) and the
--       lazy detection cache surface (FUNC-STYLE-061..064): the public
--       accessors Current_Background_Mode, Refresh_Background_Cache, and the
--       Background_Detection_Strategy enum plus its package-level mutator
--       and accessor.
--     * Color_Profile value type with three independently optional slots
--       (FUNC-STYLE-070..076): private discriminant variant on three
--       Booleans (Has_True_Color, Has_Color_256, Has_Color_16); builders
--       With_True_Color (RGB / R+G+B / Hex_String) and With_Color_256;
--       Color_Profile_Result for hex-input diagnostics.
--     * Style_Type Color_Profile overloads of With_Foreground / With_Background
--       (FUNC-STYLE-077, 078) — the third overloads.
--     * Adaptive_Color value type pairing a Light_Profile and a Dark_Profile
--       (FUNC-STYLE-080..082) with Adaptive_Color_For constructors and the
--       fourth With_Foreground / With_Background overloads (FUNC-STYLE-084, 085).
--     * With_Unknown_Background_Fallback per-Style fallback configuration
--       (FUNC-STYLE-091).
--
--  Responsibilities (B5 added, utf8-b5 capacity contracts):
--     * Max_Render_Overhead (58 octets) and Link_Reserve (14 / 3 / 0 octets):
--       the byte capacity Render, Hyperlink and Try_Hyperlink add to their
--       text.  Preconditions state the length bound exactly; postconditions
--       state the length of the result (llr_26_style_render.10,
--       llr_27_style_hyperlink.9, llr_27_style_hyperlink.10).
--
--  Design Notes:
--     No local color model (@relation(FUNC-STYLE-007)).  All color values use
--     types from Termicap.Downsampling.  Capability detection is always
--     caller-supplied (FUNC-STYLE-020).  Color downsampling is delegated to
--     Termicap.Downsampling.Downsample (FUNC-STYLE-021, 028).  The v2
--     amendment adds one piece of localised package-private state: the
--     background-mode detection cache (FUNC-STYLE-061) that lives in the
--     body as a protected object.  This breaks the v1 invariant that Render
--     is referentially transparent with respect to its inputs — see the v2
--     tech-spec §1 "Departure from v1" for the full discussion.
--
--     The v2 Background_Mode enum is **native** to aclida_style and is NOT a
--     subtype of any termicap type.  Termicap's binary Theme_Kind is consumed
--     only at the cache projection inside the body.  See tech-spec §4.4
--     step 6 and FUNC-STYLE-064 for the projection table.
--
--     pragma Pure is intentionally omitted: Render depends on
--     Termicap.Capabilities.Terminal_Capabilities, dynamic string growth, and
--     the detection cache.  This is the sole package in aclida_style; there
--     are no child packages.
--
--  Fluent Usage (v1, unchanged):
--     The builder API is designed for prefix-notation chaining on the tagged
--     Style_Type.  Start from either New_Style or Default_Style, then chain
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
--  Fluent Usage (v2 — adaptive):
--
--         declare
--            Warning_Profile : constant Color_Profile :=
--               With_True_Color (Empty_Color_Profile, RGB_Value);
--            Warning_Style   : constant Style_Type := New_Style
--                  .With_Foreground (Adaptive_Color_For
--                     (Light => Dark_Red_Profile,
--                      Dark  => Bright_Red_Profile))
--                  .With_Unknown_Background_Fallback (Light)
--                  .With_Bold;
--         begin
--            Put_Line (Render (Warning_Style, "!!!", Caps));
--         end;
--
--  External Effects (v2 amendment): The detection cache lazily calls
--     Termicap.Color.Dark_Light.Detect.Detect_Theme on the first adaptive
--     Render.  Hyperlink_Capabilities may write one bounded XTVERSION query
--     per likely TTY stream on first use (FUNC-STYLE-032).  Those are the
--     only side-effecting surfaces beyond Refresh_*.
--  Thread Safety: All immutable types are thread-safe.  The detection cache
--     is body-private and guarded by a protected object — concurrent Render
--     calls observe a consistent cache state (see tech-spec §4.4).
--  SPARK Status: Off (Phase 3).  Spec declarations are compatible with
--     SPARK; promotion deferred per tech-spec §5.

with Aclida.Errors;
with Aclida.Results;
with Aclida.UTF_8;
private with Aclida.UTF_8_Storage;
with Termicap.Capabilities;
with Termicap.Downsampling;
with Termicap.Hyperlinks;
with Termicap.TTY;
with Termicap.XTVERSION;
with Umwi;

package Aclida.Style is

   ---------------------------------------------------------------------------
   --  Attribute Enumeration (FUNC-STYLE-010)
   ---------------------------------------------------------------------------

   --  Text display attribute values supported by SGR escape sequences.
   --  Reverse_Video is used instead of Reverse (which is an Ada reserved word).
   --  @relation(FUNC-STYLE-010)
   type Attribute is (Bold, Dim, Italic, Underline, Blink, Fast_Blink, Reverse_Video, Hide, Strikethrough);

   --  Packed Boolean array indexed by Attribute.
   --  @relation(FUNC-STYLE-010)
   type Attribute_Array is array (Attribute) of Boolean with Pack;

   ---------------------------------------------------------------------------
   --  v2 — Background_Mode Native Ternary Enumeration (FUNC-STYLE-060)
   ---------------------------------------------------------------------------

   --  The detected (or assumed) luminance class of the terminal background.
   --  Unknown is the canonical "detection failed or not attempted" value;
   --  Dark / Light are the successful classifications projected from
   --  Termicap.Color.Dark_Light.Detect via FUNC-STYLE-064.
   --
   --  Enum order places Unknown first so that a default-initialised
   --  Background_Mode value is Unknown — the safest "we have not probed
   --  yet" value.
   --  @relation(FUNC-STYLE-060)
   type Background_Mode is (Unknown, Dark, Light);

   ---------------------------------------------------------------------------
   --  v2 — Channel_Kind Discriminant Enumeration (FUNC-STYLE-088, 089B)
   ---------------------------------------------------------------------------

   --  Discriminant of the per-channel Color_Channel variant carried by
   --  Style_Type for Foreground and Background.  The four kinds correspond,
   --  in increasing precedence, to: no color (default), v1-literal color,
   --  Color_Profile, and Adaptive_Color.  Channel_Adaptive wins over
   --  Channel_Profile wins over Channel_Literal wins over Channel_None on
   --  the same channel — the precedence chain is structural, not a parallel
   --  Has_*-flag tier.
   --
   --  Channel_Kind is public so that test harnesses and tooling can branch
   --  on the kind of an extracted channel value without exposing the full
   --  Color_Channel record (the record itself stays private).
   --  @relation(FUNC-STYLE-088)
   --  @relation(FUNC-STYLE-089B)
   type Channel_Kind is (Channel_None, Channel_Literal, Channel_Profile, Channel_Adaptive);

   ---------------------------------------------------------------------------
   --  v2 — Background_Detection_Strategy (OQ-V2-2 resolution)
   ---------------------------------------------------------------------------

   --  Selects how the package-level detection cache behaves.  Default is
   --  Cached_With_Auto_Invalidation: a cache hit fires only if the freshly
   --  recomputed Cache_Key (isatty(0), $COLORFGBG, $TERM) matches the
   --  captured key from the previous call; otherwise the cache re-detects
   --  and refreshes.  Always_Check skips the cache entirely; Detect_Theme
   --  runs on every adaptive Render.  Mutable via
   --  Set_Background_Detection_Strategy.
   --  @relation(FUNC-STYLE-061)
   type Background_Detection_Strategy is (Cached_With_Auto_Invalidation, Always_Check);

   ---------------------------------------------------------------------------
   --  Style_Type Tagged Private (FUNC-STYLE-010, extended in v2)
   ---------------------------------------------------------------------------

   --  Immutable style value carrying foreground/background channel storage
   --  (each a Color_Channel variant), text attributes, and the per-style
   --  Unknown-background fallback mode.  All builder functions return fresh
   --  Style_Type values; neither the receiver nor any stored value is ever
   --  mutated.
   --  @relation(FUNC-STYLE-010)
   --  @relation(FUNC-STYLE-088)
   type Style_Type is tagged private;

   ---------------------------------------------------------------------------
   --  Default_Style Constant (FUNC-STYLE-011, v2-extended defaults)
   ---------------------------------------------------------------------------

   --  The no-style baseline: both channels are Channel_None (no color set),
   --  Attributes is [others => False], and Unknown_Background_Fallback is
   --  Light (FUNC-STYLE-062, FUNC-STYLE-091 default).
   --  @relation(FUNC-STYLE-011)
   Default_Style : constant Style_Type;

   --  Construct a fresh, empty Style_Type — semantically identical to
   --  Default_Style.  Provided as a verb-style constructor for callers who
   --  prefer `New_Style` as the start of a fluent chain.
   --  @return A fresh Style_Type with no foreground, no background, no
   --          attributes set, and Unknown_Background_Fallback = Light.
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
   --  @relation(FUNC-STYLE-037)
   type Hyperlink_Error_Kind is (Url_Contains_Control_Char, Url_Contains_ST_Sequence);

   --  Structured error payload returned by Try_Hyperlink on URL rejection.
   --  @relation(FUNC-STYLE-037)
   type Hyperlink_Error_Record is record
      Kind            : Hyperlink_Error_Kind;
      Offending_Index : Natural;
   end record;

   --  Result of Try_Hyperlink: the UTF-8 output on success, or the structured
   --  URL-validation error.  The representation is private (B2, ADR-0045);
   --  read it with Is_Ok, Get_Value (Pre Is_Ok) and Get_Error (Pre not Is_Ok).
   --  @relation(FUNC-STYLE-037)
   type Hyperlink_Result is private;

   --  True if R carries the output of Try_Hyperlink.
   --  @relation(FUNC-STYLE-037)
   function Is_Ok (R : Hyperlink_Result) return Boolean;

   --  The output carried by an Ok result.
   --  @relation(FUNC-STYLE-037)
   function Get_Value (R : Hyperlink_Result) return Aclida.UTF_8.UTF_8_String
   with Pre => Is_Ok (R);

   --  The validation error carried by an Err result.
   --  @relation(FUNC-STYLE-037)
   function Get_Error (R : Hyperlink_Result) return Hyperlink_Error_Record
   with Pre => not Is_Ok (R);

   ---------------------------------------------------------------------------
   --  Hyperlink_Fallback Enumeration (FUNC-STYLE-030)
   ---------------------------------------------------------------------------

   --  Controls what Hyperlink returns when OSC 8 sequences are not emitted.
   --  @relation(FUNC-STYLE-030)
   type Hyperlink_Fallback is (Plain_Text, Text_Then_URL);

   ---------------------------------------------------------------------------
   --  v2 — Color_Profile Value Type (FUNC-STYLE-070..076, 079)
   ---------------------------------------------------------------------------

   --  Capability-agnostic container with up to three independently optional
   --  per-level color slots: True_Color (RGB), Color_256 (256-color palette
   --  index), and Color_16 (a Color_Index_256 value in the 0..15 subrange
   --  per FUNC-STYLE-074(b)).  Slot population is encoded structurally as
   --  three independent Boolean discriminants — see the private completion
   --  for the layout.  Resolution at render time follows two rules: no
   --  upsampling (FUNC-STYLE-075) and downsampling-priority
   --  (FUNC-STYLE-076).
   --  @relation(FUNC-STYLE-070)
   --  @relation(FUNC-STYLE-079)
   type Color_Profile is private;

   --  The all-slots-absent profile.  Equivalent to a profile with every
   --  Boolean discriminant False; the discriminant triple is
   --  (False, False, False).
   --  @relation(FUNC-STYLE-071)
   Empty_Color_Profile : constant Color_Profile;

   --  Result type for the Color_Profile hex builder.  Implemented internally
   --  as a wrapper around an Aclida.Results instantiation (the instantiation
   --  itself lives in the private part because Aclida.Results requires
   --  Color_Profile's full view).  Use the Profile_Ok / Profile_Err
   --  constructors and the Is_Ok / Get_Profile / Get_Error accessors.
   --  @relation(FUNC-STYLE-073)
   type Color_Profile_Result is private;

   --  Construct an Ok result wrapping Profile.
   --  @relation(FUNC-STYLE-073)
   function Profile_Ok (Profile : Color_Profile) return Color_Profile_Result;

   --  Construct an Err result wrapping Err.
   --  @relation(FUNC-STYLE-073)
   function Profile_Err (Err : Aclida.Errors.String_Error) return Color_Profile_Result;

   --  True if Self carries a Color_Profile (Ok); False if it carries an error.
   --  @relation(FUNC-STYLE-073)
   function Is_Ok (Self : Color_Profile_Result) return Boolean;

   --  Returns the Color_Profile carried by an Ok result.  Behaviour for an
   --  Err result mirrors the underlying Aclida.Results accessor.
   --  @relation(FUNC-STYLE-073)
   function Get_Profile (Self : Color_Profile_Result) return Color_Profile;

   --  Returns the String_Error carried by an Err result.
   --  @relation(FUNC-STYLE-073)
   function Get_Error (Self : Color_Profile_Result) return Aclida.Errors.String_Error;

   ---------------------------------------------------------------------------
   --  v2 — Adaptive_Color Value Type (FUNC-STYLE-080..082, 088)
   ---------------------------------------------------------------------------

   --  Pair of Color_Profile values (Light_Profile, Dark_Profile) resolved
   --  at render time against the detected (or fallback) Background_Mode.
   --  Same shape regardless of construction path (FUNC-STYLE-081 stores
   --  Common into both slots; FUNC-STYLE-082 stores Light and Dark
   --  respectively).
   --
   --  Adaptive_Color is NOT tagged: it is a pure data value, never
   --  extended, never dispatched on.  Tagging would also create a
   --  multi-dispatching conflict in
   --  With_Foreground (Style_Type, Adaptive_Color) since Style_Type is
   --  itself tagged.
   --  @relation(FUNC-STYLE-080)
   type Adaptive_Color is private;

   --  The all-slots-empty adaptive color: both profiles are
   --  Empty_Color_Profile.  Renders identically to a Channel_None channel.
   --  @relation(FUNC-STYLE-088)
   Empty_Adaptive_Color : constant Adaptive_Color;

   ---------------------------------------------------------------------------
   --  Builder API — Color Setters, v1 surface (FUNC-STYLE-012, 013)
   ---------------------------------------------------------------------------

   --  Returns a new Style_Type whose Foreground channel becomes
   --  Channel_Literal carrying the RGB value stored at True_Color level.
   --  The receiver Style_Value is not mutated.  Any previous content of
   --  the Foreground channel (Literal, Profile, or Adaptive) is overwritten.
   --  @relation(FUNC-STYLE-012)
   function With_Foreground (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.RGB) return Style_Type;

   --  Returns a new Style_Type whose Foreground channel becomes
   --  Channel_Literal carrying the 256-color index (stored as Extended_256
   --  level, or Basic_16 detection at render time when the index is in
   --  0..15).  Callers passing Color_Index_16 values use this overload
   --  directly; the subtype constraint is automatically satisfied.
   --  @relation(FUNC-STYLE-012)
   function With_Foreground
     (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.Color_Index_256) return Style_Type;

   --  Returns a new Style_Type whose Background channel becomes
   --  Channel_Literal carrying the RGB value.
   --  @relation(FUNC-STYLE-013)
   function With_Background (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.RGB) return Style_Type;

   --  Returns a new Style_Type whose Background channel becomes
   --  Channel_Literal carrying the 256-color index.
   --  @relation(FUNC-STYLE-013)
   function With_Background
     (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.Color_Index_256) return Style_Type;

   ---------------------------------------------------------------------------
   --  v2 Builder API — Color_Profile Slot Setters (FUNC-STYLE-072..074)
   ---------------------------------------------------------------------------

   --  Sets the True_Color slot of Profile to Color_Value and returns the
   --  resulting Color_Profile.  The Has_True_Color discriminant of the
   --  returned profile becomes True; the other two discriminants and slot
   --  values are carried over unchanged from Profile.  If Profile already
   --  had a True_Color slot, it is overwritten.
   --  @relation(FUNC-STYLE-072)
   function With_True_Color (Profile : Color_Profile; Color_Value : Termicap.Downsampling.RGB) return Color_Profile;

   --  Convenience overload of With_True_Color that takes the three
   --  Color_Component values directly.  Equivalent to the RGB overload with
   --  Termicap.Downsampling.RGB'(R, G, B).
   --  @relation(FUNC-STYLE-072)
   function With_True_Color
     (Profile : Color_Profile;
      R       : Termicap.Downsampling.Color_Component;
      G       : Termicap.Downsampling.Color_Component;
      B       : Termicap.Downsampling.Color_Component) return Color_Profile;

   --  Parses Hex_String as a hex color (same format as the package-level
   --  Hex function) and, on success, returns Color_Profile_Results.Ok
   --  carrying a fresh Color_Profile whose True_Color slot is set to the
   --  parsed RGB and the other two discriminants/slots are carried over
   --  from Profile.  On parse failure, returns Color_Profile_Results.Err
   --  with the same String_Error payload that Hex would return.
   --  No exception is raised.
   --  @relation(FUNC-STYLE-073)
   function With_True_Color
     (Profile : Color_Profile; Hex_String : Aclida.UTF_8.UTF_8_String) return Color_Profile_Result;

   --  Sets the 256-color slot of Profile to Color_Value.  If Color_Value is
   --  in 0..15 (a Color_Index_16-shaped value), the slot lands in the
   --  Has_Color_16 carrier instead of Has_Color_256 — at render time
   --  FUNC-STYLE-022 distinguishes the Basic_16 path via the Color_16 slot.
   --  Callers who want the value to live in the 256-color slot pass it
   --  through with a value outside 0..15.
   --  @relation(FUNC-STYLE-074)
   function With_Color_256
     (Profile : Color_Profile; Color_Value : Termicap.Downsampling.Color_Index_256) return Color_Profile;

   ---------------------------------------------------------------------------
   --  v2 Builder API — Style Color_Profile Overloads (FUNC-STYLE-077, 078)
   ---------------------------------------------------------------------------

   --  Returns a new Style_Type whose Foreground channel becomes
   --  Channel_Profile carrying Color_Value.  Any previous content of the
   --  Foreground channel is overwritten.
   --  @relation(FUNC-STYLE-077)
   function With_Foreground (Style_Value : Style_Type; Color_Value : Color_Profile) return Style_Type;

   --  Returns a new Style_Type whose Background channel becomes
   --  Channel_Profile carrying Color_Value.  Any previous content of the
   --  Background channel is overwritten.
   --  @relation(FUNC-STYLE-078)
   function With_Background (Style_Value : Style_Type; Color_Value : Color_Profile) return Style_Type;

   ---------------------------------------------------------------------------
   --  v2 Builder API — Adaptive_Color Constructors (FUNC-STYLE-081, 082)
   ---------------------------------------------------------------------------

   --  Constructs an Adaptive_Color whose Light_Profile and Dark_Profile
   --  slots are both set to Common.  Useful when the same color profile is
   --  appropriate for both modes (rare, but supported for symmetry with
   --  FUNC-STYLE-082).
   --  @relation(FUNC-STYLE-081)
   function Adaptive_Color_For (Common : Color_Profile) return Adaptive_Color;

   --  Constructs an Adaptive_Color whose Light_Profile is the Light input
   --  and whose Dark_Profile is the Dark input.  The Render-time resolver
   --  picks the matching profile based on the detected Background_Mode
   --  (FUNC-STYLE-086) or the Unknown_Background_Fallback when the mode
   --  is Unknown (FUNC-STYLE-087).
   --  @relation(FUNC-STYLE-082)
   function Adaptive_Color_For (Light : Color_Profile; Dark : Color_Profile) return Adaptive_Color;

   ---------------------------------------------------------------------------
   --  v2 Builder API — Style Adaptive_Color Overloads (FUNC-STYLE-084, 085)
   ---------------------------------------------------------------------------

   --  Returns a new Style_Type whose Foreground channel becomes
   --  Channel_Adaptive carrying Color_Value.  Wins over any previous
   --  Channel_Literal / Channel_Profile / Channel_None on the same
   --  channel per the FUNC-STYLE-089B precedence rule.
   --  @relation(FUNC-STYLE-084)
   function With_Foreground (Style_Value : Style_Type; Color_Value : Adaptive_Color) return Style_Type;

   --  Returns a new Style_Type whose Background channel becomes
   --  Channel_Adaptive carrying Color_Value.
   --  @relation(FUNC-STYLE-085)
   function With_Background (Style_Value : Style_Type; Color_Value : Adaptive_Color) return Style_Type;

   ---------------------------------------------------------------------------
   --  v2 Builder API — Unknown-Mode Fallback (FUNC-STYLE-091)
   ---------------------------------------------------------------------------

   --  Returns a new Style_Type whose Unknown_Background_Fallback field is
   --  set to Mode.  At render time, when an Adaptive_Color resolves under
   --  Background_Mode = Unknown, the resolver consults this field to pick
   --  Light_Profile or Dark_Profile (FUNC-STYLE-087).  Passing Unknown is
   --  accepted and treated as Light at render time (no exception).
   --  @relation(FUNC-STYLE-091)
   function With_Unknown_Background_Fallback (Style_Value : Style_Type; Mode : Background_Mode) return Style_Type;

   ---------------------------------------------------------------------------
   --  Builder API — Attribute Setters (FUNC-STYLE-015)
   ---------------------------------------------------------------------------

   --  Returns a new Style_Type with the given Attribute_Value enabled.
   --  Idempotent: applying twice yields the same result as applying once.
   --  @relation(FUNC-STYLE-015)
   function With_Attribute (Style_Value : Style_Type; Attribute_Value : Attribute) return Style_Type;

   --  Shortcut for With_Attribute (Style_Value, Bold).
   --  @relation(FUNC-STYLE-015)
   function With_Bold (Style_Value : Style_Type) return Style_Type;

   --  Shortcut for With_Attribute (Style_Value, Italic).
   --  @relation(FUNC-STYLE-015)
   function With_Italic (Style_Value : Style_Type) return Style_Type;

   --  Shortcut for With_Attribute (Style_Value, Underline).
   --  @relation(FUNC-STYLE-015)
   function With_Underline (Style_Value : Style_Type) return Style_Type;

   ---------------------------------------------------------------------------
   --  Style Composition (FUNC-STYLE-016, v2-adapted)
   ---------------------------------------------------------------------------

   --  Merges Parent_Style and Child_Style into a new Style_Type applying
   --  the child-override semantics adapted to the variant-record layout:
   --
   --  (a) Foreground: if Child_Style.Foreground is non-None
   --      (Child_Style.Foreground.Kind /= Channel_None), the result uses
   --      Child_Style.Foreground in full; otherwise the parent value is used.
   --  (b) Background: same rule as (a).
   --  (c) Attributes: element-wise logical OR — any attribute set in either
   --      parent or child is set in the result.
   --  (d) Unknown_Background_Fallback: child-wins (the field is total; no
   --      "present" flag needed).
   --
   --  Neither Parent_Style nor Child_Style is mutated.
   --  @relation(FUNC-STYLE-016)
   function Merge (Parent_Style : Style_Type; Child_Style : Style_Type) return Style_Type;

   ---------------------------------------------------------------------------
   --  Render (FUNC-STYLE-020 .. 028, v2-extended for FUNC-STYLE-086, 089)
   ---------------------------------------------------------------------------

   --  Upper bound, in octets, of what Render adds to its text: the SGR open
   --  sequence (at most 54 octets: nine attributes, truecolor foreground and
   --  background) plus the 4-octet reset ESC [ 0 m.
   --  @relation(llr_26_style_render.10)
   Max_Render_Overhead : constant Natural := 58;

   --  Wraps Text in a single combined ANSI SGR sequence appropriate for
   --  Capabilities, followed by a full reset (ESC[0m).  Render handles the
   --  v2 Channel_Profile and Channel_Adaptive variants by resolving each
   --  channel to a Downsampled_Color via the single-case dispatch
   --  algorithm of tech-spec §4.3.  When any channel is Channel_Adaptive,
   --  Render consults the package-private background-mode cache (calling
   --  Detect_Theme on a miss); see Refresh_Background_Cache and
   --  Set_Background_Detection_Strategy for cache control.
   --
   --  Postcondition (informal): Strip_Ansi (Render (S, T, C)) = T
   --  (FUNC-STYLE-027).
   --
   --  Render never raises an exception (FUNC-STYLE-089).
   --
   --  @relation(FUNC-STYLE-020)
   --  @relation(FUNC-STYLE-021)
   --  @relation(FUNC-STYLE-022)
   --  @relation(FUNC-STYLE-023)
   --  @relation(FUNC-STYLE-024)
   --  @relation(FUNC-STYLE-025)
   --  @relation(FUNC-STYLE-026)
   --  @relation(FUNC-STYLE-027)
   --  @relation(FUNC-STYLE-028)
   --  @relation(FUNC-STYLE-075)
   --  @relation(FUNC-STYLE-076)
   --  @relation(FUNC-STYLE-086)
   --  @relation(FUNC-STYLE-087)
   --  @relation(FUNC-STYLE-089)
   --  @relation(FUNC-STYLE-089B)
   function Render
     (Style_Value  : Style_Type;
      Text         : Aclida.UTF_8.UTF_8_String;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get)
      return Aclida.UTF_8.UTF_8_String
   with
     Pre'Class  => Text'Length <= Natural'Last - Max_Render_Overhead,
     Post'Class => Render'Result'Length in Text'Length .. Text'Length + Max_Render_Overhead;

   --  Prefix_For / Suffix_For — capability-aware SGR accessors used by
   --  Aclida.Terminal.Emit (ADR-0019). They split the byte production
   --  performed by Render into a prefix (combined SGR open sequence) and a
   --  suffix (full SGR reset), so that consumers can interleave styled
   --  spans with plain content without splicing ANSI escape bytes into a
   --  user-composed UTF_8_String buffer.  Both functions return pure-ASCII
   --  UTF_8_String values and never raise.
   --
   --  Semantics:
   --    * When Capabilities.Color = Termicap.Color.None, BOTH functions
   --      return Empty_String. The emission boundary is a no-op for that
   --      style on that capability snapshot.
   --    * When Style_Value carries no attributes and no foreground or
   --      background color, both functions return Empty_String.
   --    * Otherwise, Prefix_For returns the combined SGR open sequence
   --      (e.g. "ESC [ 1 ; 31 m") and Suffix_For returns the full SGR
   --      reset "ESC [ 0 m".
   --
   --  Invariant: Render (S, T, C) is observationally equivalent to
   --  Prefix_For (S, C) & T & Suffix_For (S, C).
   --
   --  @relation(FUNC-STYLE-020) @relation(FUNC-STYLE-021)
   --  @relation(FUNC-STYLE-022) @relation(FUNC-STYLE-023)
   --  @relation(FUNC-STYLE-024) @relation(FUNC-STYLE-025)
   --  @relation(FUNC-STYLE-026)
   function Prefix_For
     (Style_Value : Style_Type; Capabilities : Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get)
      return Aclida.UTF_8.UTF_8_String;

   function Suffix_For
     (Style_Value : Style_Type; Capabilities : Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get)
      return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Pure render path (explicit Background_Mode)
   ---------------------------------------------------------------------------

   --  The Render / Prefix_For / Suffix_For above resolve an adaptive channel
   --  through the package-private detection cache (and may probe the
   --  terminal with Detect_Theme): they are not functions in the SPARK sense.
   --  The overloads below take the Background_Mode as a parameter and read
   --  nothing else: no detection cache, no Termicap.Capabilities.Get, no I/O.
   --  Resolve the mode once with Resolve_Background_Mode (only when
   --  Needs_Background_Mode says so) and pass it down; with that value they
   --  produce exactly the bytes of the detecting forms.

   --  True iff rendering Style_Value under Capabilities consults the
   --  background mode: Capabilities.Color /= None and the foreground or the
   --  background channel is an Adaptive_Color.
   function Needs_Background_Mode
     (Style_Value : Style_Type; Capabilities : Termicap.Capabilities.Terminal_Capabilities) return Boolean;

   --  Current_Background_Mode when Needs_Background_Mode (Style_Value,
   --  Capabilities), else Unknown (no cache access, no probe).  This is the
   --  only detecting call of the pure path.
   function Resolve_Background_Mode
     (Style_Value : Style_Type; Capabilities : Termicap.Capabilities.Terminal_Capabilities) return Background_Mode
   with Side_Effects;

   --  Render with an already-resolved background mode (see above).
   function Render
     (Style_Value  : Style_Type;
      Text         : Aclida.UTF_8.UTF_8_String;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities;
      Background   : Background_Mode) return Aclida.UTF_8.UTF_8_String
   with
     Pre'Class  => Text'Length <= Natural'Last - Max_Render_Overhead,
     Post'Class => Render'Result'Length in Text'Length .. Text'Length + Max_Render_Overhead;

   --  Prefix_For / Suffix_For with an already-resolved background mode.
   function Prefix_For
     (Style_Value  : Style_Type;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities;
      Background   : Background_Mode) return Aclida.UTF_8.UTF_8_String;

   function Suffix_For
     (Style_Value  : Style_Type;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities;
      Background   : Background_Mode) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Hyperlink — Total Form (FUNC-STYLE-031..036)
   ---------------------------------------------------------------------------

   --  Octets that Hyperlink adds to the label, and that Try_Hyperlink adds to
   --  the label of an Ok result (an Err result carries no string), for these
   --  arguments, following their branch: 14 when the OSC 8 sequence is
   --  emitted (URL valid and destination gate open), 3 when Text_Then_URL is
   --  returned, 0 when the label is returned unchanged.  Pure: no I/O, no
   --  capability detection.
   --  @relation(llr_27_style_hyperlink.9)
   function Link_Reserve
     (Url_Text        : Aclida.UTF_8.UTF_8_String;
      Capabilities    : Termicap.Capabilities.Terminal_Capabilities;
      Stream          : Termicap.TTY.Stream_Kind := Termicap.TTY.Stdout;
      Fallback_Policy : Hyperlink_Fallback := Plain_Text) return Natural
   with Post => Link_Reserve'Result in 0 | 3 | 14;

   --  Returns a UTF_8_String containing an OSC 8 hyperlink sequence, or a
   --  fallback string if the terminal does not support hyperlinks or the
   --  URL fails minimal validation.  See tech-spec §4 for the four-state
   --  policy and validation rules.  Never raises and never returns a Result.
   --  @relation(FUNC-STYLE-031)
   --  @relation(FUNC-STYLE-032)
   --  @relation(FUNC-STYLE-033)
   --  @relation(FUNC-STYLE-034)
   --  @relation(FUNC-STYLE-035)
   --  @relation(FUNC-STYLE-036)
   function Hyperlink
     (Url_Text        : Aclida.UTF_8.UTF_8_String;
      Label_Text      : Aclida.UTF_8.UTF_8_String;
      Capabilities    : Termicap.Capabilities.Terminal_Capabilities;
      Fallback_Policy : Hyperlink_Fallback := Plain_Text;
      Stream          : Termicap.TTY.Stream_Kind := Termicap.TTY.Stdout) return Aclida.UTF_8.UTF_8_String
   with
     Pre  =>
       Url_Text'Length <= Natural'Last - Link_Reserve (Url_Text, Capabilities, Stream, Fallback_Policy)
       and then (Link_Reserve (Url_Text, Capabilities, Stream, Fallback_Policy) = 0
                 or else Label_Text'Length
                         <= Natural'Last
                            - Link_Reserve (Url_Text, Capabilities, Stream, Fallback_Policy)
                            - Url_Text'Length),
     Post =>
       Hyperlink'Result'Length
       = (if Link_Reserve (Url_Text, Capabilities, Stream, Fallback_Policy) = 0
          then Label_Text'Length
          else Label_Text'Length + Url_Text'Length + Link_Reserve (Url_Text, Capabilities, Stream, Fallback_Policy));

   ---------------------------------------------------------------------------
   --  Try_Hyperlink — Diagnostic Result Form (FUNC-STYLE-037)
   ---------------------------------------------------------------------------

   --  Diagnostic variant of Hyperlink that exposes URL-validation failures
   --  as a Hyperlink_Result.  Happy path returns Ok with the output; URL
   --  validation failure returns Err with the structured detail; a missing
   --  hyperlink capability is NOT a URL fault (returns Ok with fallback).
   --  @relation(FUNC-STYLE-037)
   function Try_Hyperlink
     (Url_Text        : Aclida.UTF_8.UTF_8_String;
      Label_Text      : Aclida.UTF_8.UTF_8_String;
      Capabilities    : Termicap.Capabilities.Terminal_Capabilities;
      Fallback_Policy : Hyperlink_Fallback := Plain_Text;
      Stream          : Termicap.TTY.Stream_Kind := Termicap.TTY.Stdout) return Hyperlink_Result
   with
     Pre  =>
       Url_Text'Length <= Natural'Last - Link_Reserve (Url_Text, Capabilities, Stream, Fallback_Policy)
       and then (Link_Reserve (Url_Text, Capabilities, Stream, Fallback_Policy) = 0
                 or else Label_Text'Length
                         <= Natural'Last
                            - Link_Reserve (Url_Text, Capabilities, Stream, Fallback_Policy)
                            - Url_Text'Length),
     Post =>
       (if Is_Ok (Try_Hyperlink'Result)
        then
          Get_Value (Try_Hyperlink'Result)'Length
          = (if Link_Reserve (Url_Text, Capabilities, Stream, Fallback_Policy) = 0
             then Label_Text'Length
             else
               Label_Text'Length + Url_Text'Length + Link_Reserve (Url_Text, Capabilities, Stream, Fallback_Policy)));

   ---------------------------------------------------------------------------
   --  Active Hyperlink Detection (FUNC-STYLE-032, llr_27_style_hyperlink.3)
   ---------------------------------------------------------------------------

   --  True iff the passive classification warrants active confirmation: the
   --  destination is a TTY and the passive Support is Likely_Supported — the
   --  only passive state a bounded XTVERSION query can improve.  Side-effect
   --  free: no I/O and no cache access.
   --  @relation(FUNC-STYLE-032)
   function Needs_Confirmation (Passive : Termicap.Hyperlinks.Hyperlinks_Result; Is_TTY : Boolean) return Boolean;

   --  Apply the destination-plus-detection decision to a passive capability
   --  snapshot: return Passive unchanged unless Needs_Confirmation holds, in
   --  which case the hyperlink support is refined through
   --  Termicap.Hyperlinks.Refine_With_XTVERSION against XTV and the record is
   --  reassembled.  Side-effect free: no I/O and no cache access.  This is
   --  the whole decision, used by Hyperlink_Capabilities and by the tests.
   --  @relation(FUNC-STYLE-032)
   function Refine_For_Destination
     (Passive : Termicap.Capabilities.Terminal_Capabilities;
      Is_TTY  : Boolean;
      XTV     : Termicap.XTVERSION.XTVERSION_Result) return Termicap.Capabilities.Terminal_Capabilities;

   --  Return the hyperlink-refined capabilities for Stream.
   --
   --  Starts from the passive snapshot (Termicap.Capabilities.Get) and — only
   --  when Needs_Confirmation holds for the destination stream — issues exactly
   --  one bounded XTVERSION query (100 ms) and refines the support through
   --  Termicap.Hyperlinks.Refine_With_XTVERSION.  A non-TTY destination, or an
   --  Unsupported/Unknown passive state, returns without querying.  The
   --  refined record is cached per stream for the process: the query runs at
   --  most once per stream per run, even under concurrent first callers.
   --  Get_Full/Detect_Full are never called.
   --
   --  Side_Effects: fills the per-stream hyperlink-refinement cache and may
   --  write one XTVERSION query to the terminal on the first call for a
   --  likely TTY stream.
   --  @relation(FUNC-STYLE-032)
   function Hyperlink_Capabilities
     (Stream : Termicap.TTY.Stream_Kind := Termicap.TTY.Stdout) return Termicap.Capabilities.Terminal_Capabilities
   with Side_Effects;

   ---------------------------------------------------------------------------
   --  Strip_Ansi (FUNC-STYLE-040 .. 046)
   ---------------------------------------------------------------------------

   --  Returns a copy of Input_Text with all recognised ANSI escape
   --  sequences removed.  Tolerant of malformed input; idempotent.
   --  @relation(FUNC-STYLE-040)
   --  @relation(FUNC-STYLE-041)
   --  @relation(FUNC-STYLE-042)
   --  @relation(FUNC-STYLE-043)
   --  @relation(FUNC-STYLE-044)
   --  @relation(FUNC-STYLE-045)
   --  @relation(FUNC-STYLE-046)
   function Strip_Ansi (Input_Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Visible_Width (FUNC-STYLE-050 .. 052)
   ---------------------------------------------------------------------------

   --  Returns the number of terminal columns that Input_Text occupies when
   --  rendered, ignoring all ANSI escape sequences.  Delegates codepoint
   --  width and grapheme cluster logic to umwi.
   --  @relation(FUNC-STYLE-050)
   --  @relation(FUNC-STYLE-051)
   --  @relation(FUNC-STYLE-052)
   function Visible_Width
     (Input_Text : Aclida.UTF_8.UTF_8_String; Width_Config : Umwi.Configuration := Umwi.Default) return Natural;

   ---------------------------------------------------------------------------
   --  Hex Color Constructor (FUNC-STYLE-005)
   ---------------------------------------------------------------------------

   --  Parses Hex_String as a hex color in one of two case-insensitive forms:
   --    "#RRGGBB" (length 7) — six hex digits, one pair per RGB component.
   --    "#RGB"    (length 4) — three hex digits; each digit is duplicated.
   --  Returns Hex_Results.Ok on success, Hex_Results.Err on failure.
   --  No exception is raised.
   --  @relation(FUNC-STYLE-005)
   function Hex (Hex_String : Aclida.UTF_8.UTF_8_String) return Hex_Result;

   ---------------------------------------------------------------------------
   --  v2 — Background-Mode Cache Accessors (FUNC-STYLE-063, OQ-V2-2)
   ---------------------------------------------------------------------------

   --  Returns the currently cached Background_Mode, triggering a call to
   --  Termicap.Color.Dark_Light.Detect.Detect_Theme if the cache is empty
   --  (same lazy-detection logic as Render).  On detection success the
   --  function returns Dark or Light.  On detection failure or when the
   --  terminal is not a TTY, the function returns Unknown.  The function
   --  MUST NOT perform any write-side terminal I/O beyond the OSC 11 probe
   --  already encapsulated in Detect_Theme.
   --  @relation(FUNC-STYLE-061)
   --  @relation(FUNC-STYLE-063)
   --  Side_Effects: fills the detection cache (and may probe the terminal).
   function Current_Background_Mode return Background_Mode
   with Side_Effects;

   --  Clears the package-private detection cache unconditionally
   --  (regardless of the active Background_Detection_Strategy).  The next
   --  adaptive Render (or Current_Background_Mode call) re-runs detection.
   --  @relation(FUNC-STYLE-061)
   procedure Refresh_Background_Cache;

   --  Sets the package-level cache strategy.  Subsequent adaptive Render
   --  calls observe the new strategy.  Switching from
   --  Cached_With_Auto_Invalidation to Always_Check does NOT clear the
   --  entry; switching back relies on the key-equality check internal to
   --  the cache.  Use Refresh_Background_Cache for an unconditional reset.
   --  @relation(FUNC-STYLE-061)
   procedure Set_Background_Detection_Strategy (Strategy : Background_Detection_Strategy);

   --  Returns the currently active Background_Detection_Strategy.
   --  @relation(FUNC-STYLE-061)
   --  Volatile_Function: reads the protected detection cache, which any task
   --  may change between two calls.
   function Current_Background_Detection_Strategy return Background_Detection_Strategy
   with Volatile_Function;

   ---------------------------------------------------------------------------
   --  Named 16-Color Convenience Constants (FUNC-STYLE-006)
   ---------------------------------------------------------------------------
   --  Each constant is a Color_Index_16 value (a subtype of
   --  Color_Index_256 in range 0..15).  Callers pass these directly to the
   --  Color_Index_256 overload of With_Foreground / With_Background.
   --  @relation(FUNC-STYLE-006)

   Black   : constant Termicap.Downsampling.Color_Index_16 := 0;
   Red     : constant Termicap.Downsampling.Color_Index_16 := 1;
   Green   : constant Termicap.Downsampling.Color_Index_16 := 2;
   Yellow  : constant Termicap.Downsampling.Color_Index_16 := 3;
   Blue    : constant Termicap.Downsampling.Color_Index_16 := 4;
   Magenta : constant Termicap.Downsampling.Color_Index_16 := 5;
   Cyan    : constant Termicap.Downsampling.Color_Index_16 := 6;
   White   : constant Termicap.Downsampling.Color_Index_16 := 7;

   --  Bright variants (indices 8..15).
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
   --  Color_Profile Private Completion (FUNC-STYLE-070, 079; Round 4 layout)
   ---------------------------------------------------------------------------

   --  Three independent Boolean discriminants, one per slot.  The eight
   --  possible slot subsets are expressed as the cross product
   --  True_Color.Present × Color_256.Present × Color_16.Present; no
   --  enumeration over the power set is needed.
   --
   --  Round 4 layout note (2026-06-03): the original Round 2 tech-spec §3.3
   --  literal Ada source placed three top-level `case` blocks inside a single
   --  Color_Profile record.  Ada Reference Manual 3.8.1 only permits one
   --  variant_part per record.  This Phase-3 implementation therefore moves
   --  each discriminant down one level into a small slot-holder type
   --  (True_Color_Slot, Color_256_Slot, Color_16_Slot), each with its own
   --  Present : Boolean discriminant and a case-True/null variant.
   --  Color_Profile becomes a flat record aggregating the three slot holders.
   --
   --  The user-stated Round 2 intent — "three independent Boolean
   --  discriminants, each with its own case-True/null variant" — is
   --  preserved: there ARE three independent Boolean discriminants, each
   --  with its own case-True/null variant.  They simply live one level
   --  down (on the slot holder) rather than directly on Color_Profile.  No
   --  Has_*-field-on-Color_Profile pattern is introduced (the discriminants
   --  are real Ada discriminants, not Boolean fields).
   --
   --  16-color values are stored as Color_Index_256 in the 0..15 subrange
   --  per FUNC-STYLE-074(b); the 16-color slot field type is therefore
   --  Color_Index_256.

   type True_Color_Slot (Present : Boolean := False) is record
      case Present is
         when True =>
            Value : Termicap.Downsampling.RGB;

         when False =>
            null;
      end case;
   end record;

   type Color_256_Slot (Present : Boolean := False) is record
      case Present is
         when True =>
            Value : Termicap.Downsampling.Color_Index_256;

         when False =>
            null;
      end case;
   end record;

   type Color_16_Slot (Present : Boolean := False) is record
      case Present is
         when True =>
            Value : Termicap.Downsampling.Color_Index_256;  --  in 0..15

         when False =>
            null;
      end case;
   end record;

   type Color_Profile is record
      True_Color : True_Color_Slot := (Present => False);
      Color_256  : Color_256_Slot := (Present => False);
      Color_16   : Color_16_Slot := (Present => False);
   end record;

   Empty_Color_Profile : constant Color_Profile :=
     (True_Color => (Present => False), Color_256 => (Present => False), Color_16 => (Present => False));

   ---------------------------------------------------------------------------
   --  Adaptive_Color Private Completion (FUNC-STYLE-080)
   ---------------------------------------------------------------------------

   --  Pair of Color_Profile values.  Same shape regardless of construction
   --  path; FUNC-STYLE-081 stores Common into both slots, FUNC-STYLE-082
   --  stores Light and Dark respectively.  Non-tagged (see public-view
   --  doc for the dispatching-conflict rationale).
   type Adaptive_Color is record
      Light_Profile : Color_Profile := Empty_Color_Profile;
      Dark_Profile  : Color_Profile := Empty_Color_Profile;
   end record;

   Empty_Adaptive_Color : constant Adaptive_Color :=
     (Light_Profile => Empty_Color_Profile, Dark_Profile => Empty_Color_Profile);

   ---------------------------------------------------------------------------
   --  Color_Profile_Result Private Completion (FUNC-STYLE-073)
   ---------------------------------------------------------------------------

   --  Aclida.Results requires the full view of its actual types; Color_Profile
   --  is only private from the public part's perspective, so we instantiate
   --  here (after Color_Profile is complete) and wrap the Result in a record
   --  whose public view is the opaque Color_Profile_Result type.
   package Color_Profile_Results is new
     Aclida.Results (Success_Type => Color_Profile, Error_Type => Aclida.Errors.String_Error);

   type Color_Profile_Result is record
      Inner : Color_Profile_Results.Result;
   end record;

   --  Try_Hyperlink result (B2).  The output is held as a Stored_String, the
   --  definite storage type of the UTF-8 contract (ADR-0045 §3), because the
   --  generic formal Success_Type needs a definite type for the record below.
   package Hyperlink_Results is new
     Aclida.Results (Success_Type => Aclida.UTF_8_Storage.Stored_String, Error_Type => Hyperlink_Error_Record);

   type Hyperlink_Result is record
      Inner : Hyperlink_Results.Result;
   end record;

   ---------------------------------------------------------------------------
   --  Color_Channel Private Type (FUNC-STYLE-088, 089B)
   ---------------------------------------------------------------------------

   --  Discriminant variant carrying one channel's storage.  Used only in
   --  the private completion of Style_Type (not exposed in the public
   --  part).  Channel_Kind is public so test code can inspect the kind via
   --  pattern matching.  The precedence chain
   --  Channel_Adaptive > Channel_Profile > Channel_Literal > Channel_None
   --  is encoded structurally by the discriminant value, not by a parallel
   --  Has_* flag tier.
   type Color_Channel (Kind : Channel_Kind := Channel_None) is record
      case Kind is
         when Channel_None =>
            null;

         when Channel_Literal =>
            Literal_Color : Termicap.Downsampling.Downsampled_Color;

         when Channel_Profile =>
            Profile_Color : Color_Profile;

         when Channel_Adaptive =>
            Adaptive_Value : Adaptive_Color;
      end case;
   end record;

   ---------------------------------------------------------------------------
   --  Style_Type Private Completion (FUNC-STYLE-010, 088)
   ---------------------------------------------------------------------------

   --  Each channel is a Color_Channel variant; the default Channel_None
   --  alternative is the "unset" sentinel (no Has_Foreground / Has_Background
   --  booleans are needed).  Unknown_Background_Fallback is consulted by
   --  the adaptive resolver at render time when the cache holds
   --  Background_Mode = Unknown (FUNC-STYLE-087).  Default is Light
   --  (FUNC-STYLE-062, FUNC-STYLE-091).
   type Style_Type is tagged record
      Foreground                  : Color_Channel := (Kind => Channel_None);
      Background                  : Color_Channel := (Kind => Channel_None);
      Attributes                  : Attribute_Array := [others => False];
      Unknown_Background_Fallback : Background_Mode := Light;
   end record;

   Default_Style : constant Style_Type :=
     (Foreground                  => (Kind => Channel_None),
      Background                  => (Kind => Channel_None),
      Attributes                  => [others => False],
      Unknown_Background_Fallback => Light);

end Aclida.Style;
