--------------------------------------------------------------------------------
--  Aclida.Style - Styled Output Companion Crate for Aclida (v2 body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package body: Aclida.Style
--
--  SPARK Status: Off.  v1 implementations preserved verbatim under the v2
--  variant-record layout; v2 constructor bodies are real implementations
--  (Color_Profile slot setters, Adaptive_Color constructors, With_Unknown_*).
--  Channel_Profile and Channel_Adaptive Render resolution paths are
--  stub-emitting (Level => None) until Phase 6 implements the FUNC-STYLE-075
--  / 076 / 086 / 087 logic and the protected detection cache (OQ-V2-3).

with Ada.Characters.Latin_1;
with Aclida.OS_Ingress;
with Aclida.OS_Ingress_Value;
with Aclida.Style.Environment_Key;
with Aclida.UTF_8.Substitution;
with Termicap.Color;      use Termicap.Color;
with Termicap.Color.Dark_Light;
with Termicap.Color.Dark_Light.Detect;
with Termicap.Hyperlinks; use Termicap.Hyperlinks;
with Termicap.XTVERSION.IO;

package body Aclida.Style is

   subtype Stored_String is Aclida.UTF_8_Storage.Stored_String;

   function To_Stored (Item : Aclida.UTF_8.UTF_8_String) return Stored_String renames Aclida.UTF_8_Storage.To_Stored;

   function "=" (Left, Right : Stored_String) return Boolean renames Aclida.UTF_8_Storage."=";

   ---------------------------------------------------------------------------
   --  Internal helpers
   ---------------------------------------------------------------------------

   ESC : constant Character := Ada.Characters.Latin_1.ESC;

   --  Append the decimal image of N to the Latin-1 accumulator Buf.
   procedure Append_Natural (Buf : in out String; Last : in out Natural; N : Natural) is
      Image : constant String := N'Image;
   begin
      --  'Image always has a leading space for non-negative; strip it.
      for I in Image'First + 1 .. Image'Last loop
         Last := Last + 1;
         Buf (Last) := Image (I);
      end loop;
   end Append_Natural;

   --  Append a single character to accumulator.
   procedure Append_Char (Buf : in out String; Last : in out Natural; C : Character) is
   begin
      Last := Last + 1;
      Buf (Last) := C;
   end Append_Char;

   ---------------------------------------------------------------------------
   --  SGR code mapping for Attribute values
   ---------------------------------------------------------------------------

   function SGR_Code (Attr : Attribute) return Natural is
   begin
      case Attr is
         when Bold          =>
            return 1;

         when Dim           =>
            return 2;

         when Italic        =>
            return 3;

         when Underline     =>
            return 4;

         when Blink         =>
            return 5;

         when Fast_Blink    =>
            return 6;

         when Reverse_Video =>
            return 7;

         when Hide          =>
            return 8;

         when Strikethrough =>
            return 9;
      end case;
   end SGR_Code;

   ---------------------------------------------------------------------------
   --  v2 — Module-level detection cache state
   --
   --  OQ-V2-3 calls for a protected object; this Phase 6 implementation uses
   --  package-level variables that the protected wrapper below serialises.
   --  The cache key (FUNC-STYLE-064) comprises (COLORFGBG_Env, TERM_Env) —
   --  the isatty(0) signal is omitted in this implementation because
   --  Detect_Theme handles non-TTY internally via Theme_Result.Success=False.
   ---------------------------------------------------------------------------

   --  The key of an environment value (O-U4-8, O-U4-9): Environment_Key.Key
   --  keeps the precondition of To_Well_Formed out of this body.
   function Env_Or_Empty (Name : String) return Stored_String is
      Outcome : Aclida.OS_Ingress.Environment_Results.Result;
   begin
      --  One read through the ingress seam (A-U3w-4). An absent variable is the empty snapshot; an OS
      --  failure of the read is read as absent too (A-U3w-10), so no branch is needed beyond that.
      Aclida.OS_Ingress.Read_Environment (Name, Outcome);
      if Aclida.OS_Ingress.Environment_Results.Is_Success (Outcome) then
         return
           To_Stored
             (Environment_Key.Key
                (Aclida.OS_Ingress_Value.Raw (Aclida.OS_Ingress.Environment_Results.Get_Value (Outcome)),
                 Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH));
      end if;
      return To_Stored ("");
   end Env_Or_Empty;

   protected Detection_Cache is
      procedure Snapshot
        (Out_Populated : out Boolean;
         Out_FG_BG     : out Stored_String;
         Out_TERM      : out Stored_String;
         Out_Mode      : out Background_Mode);

      procedure Install
        (Strategy  : Background_Detection_Strategy;
         Key_FG_BG : Stored_String;
         Key_TERM  : Stored_String;
         Detected  : Background_Mode);

      procedure Reset;

      procedure Set_Strategy (Strategy : Background_Detection_Strategy);
      function Get_Strategy return Background_Detection_Strategy;
   private
      Populated       : Boolean := False;
      Key_FGBG        : Stored_String := To_Stored ("");
      Key_TERM        : Stored_String := To_Stored ("");
      Mode            : Background_Mode := Unknown;
      Active_Strategy : Background_Detection_Strategy := Cached_With_Auto_Invalidation;
   end Detection_Cache;

   protected body Detection_Cache is
      procedure Snapshot
        (Out_Populated : out Boolean;
         Out_FG_BG     : out Stored_String;
         Out_TERM      : out Stored_String;
         Out_Mode      : out Background_Mode) is
      begin
         Out_Populated := Populated;
         Out_FG_BG := Key_FGBG;
         Out_TERM := Key_TERM;
         Out_Mode := Mode;
      end Snapshot;

      procedure Install
        (Strategy  : Background_Detection_Strategy;
         Key_FG_BG : Stored_String;
         Key_TERM  : Stored_String;
         Detected  : Background_Mode) is
      begin
         case Strategy is
            when Always_Check                  =>
               Populated := True;
               Detection_Cache.Key_FGBG := Key_FG_BG;
               Detection_Cache.Key_TERM := Key_TERM;
               Mode := Detected;

            when Cached_With_Auto_Invalidation =>
               if not Populated
                 or else Detection_Cache.Key_FGBG /= Key_FG_BG
                 or else Detection_Cache.Key_TERM /= Key_TERM
               then
                  Populated := True;
                  Detection_Cache.Key_FGBG := Key_FG_BG;
                  Detection_Cache.Key_TERM := Key_TERM;
                  Mode := Detected;
               end if;
         end case;
      end Install;

      procedure Reset is
      begin
         Populated := False;
         Mode := Unknown;
         Key_FGBG := To_Stored ("");
         Key_TERM := To_Stored ("");
      end Reset;

      procedure Set_Strategy (Strategy : Background_Detection_Strategy) is
      begin
         Active_Strategy := Strategy;
      end Set_Strategy;

      function Get_Strategy return Background_Detection_Strategy is
      begin
         return Active_Strategy;
      end Get_Strategy;
   end Detection_Cache;

   ---------------------------------------------------------------------------
   --  v2 — Get_Cached_Or_Detect (§4.4 detection flow)
   --  @relation(FUNC-STYLE-061)
   --  @relation(FUNC-STYLE-064)
   ---------------------------------------------------------------------------

   function Get_Cached_Or_Detect return Background_Mode is
      Strategy : constant Background_Detection_Strategy := Detection_Cache.Get_Strategy;
      Cur_FGBG : constant Stored_String := Env_Or_Empty ("COLORFGBG");
      Cur_TERM : constant Stored_String := Env_Or_Empty ("TERM");

      Populated   : Boolean;
      Cached_FGBG : Stored_String;
      Cached_TERM : Stored_String;
      Cached_Mode : Background_Mode;

      New_Mode : Background_Mode;
   begin
      Detection_Cache.Snapshot (Populated, Cached_FGBG, Cached_TERM, Cached_Mode);

      if Strategy = Cached_With_Auto_Invalidation
        and then Populated
        and then Cached_FGBG = Cur_FGBG
        and then Cached_TERM = Cur_TERM
      then
         return Cached_Mode;
      end if;

      --  Probe terminal (runs OUTSIDE the protected object — see tech-spec §4.4).
      declare
         R : constant Termicap.Color.Dark_Light.Detect.Theme_Result :=
           Termicap.Color.Dark_Light.Detect.Detect_Theme (Timeout_Ms => 1_000);
      begin
         if R.Success then
            case R.Theme is
               when Termicap.Color.Dark_Light.Dark  =>
                  New_Mode := Dark;

               when Termicap.Color.Dark_Light.Light =>
                  New_Mode := Light;
            end case;
         else
            New_Mode := Unknown;
         end if;
      end;

      Detection_Cache.Install (Strategy, Cur_FGBG, Cur_TERM, New_Mode);
      return New_Mode;
   end Get_Cached_Or_Detect;

   ---------------------------------------------------------------------------
   --  v2 — Resolve_Profile (FUNC-STYLE-075 no-upsampling, 076 downsampling)
   ---------------------------------------------------------------------------

   function Resolve_Profile
     (Profile : Color_Profile; Target : Termicap.Color.Color_Level) return Termicap.Downsampling.Downsampled_Color
   is

      --  Try emitting a slot at its native level if Target >= native level,
      --  else downsample to Target.  Returns Level=None if the slot is the
      --  only one and downsampling isn't beneficial.
      function Try_True_Color (Down_To : Termicap.Color.Color_Level) return Termicap.Downsampling.Downsampled_Color is
      begin
         if Target >= Termicap.Color.True_Color then
            return (Level => Termicap.Color.True_Color, RGB_Value => Profile.True_Color.Value);
         else
            return Termicap.Downsampling.Downsample (Profile.True_Color.Value, Down_To);
         end if;
      end Try_True_Color;

      function Try_256 (Down_To : Termicap.Color.Color_Level) return Termicap.Downsampling.Downsampled_Color is
      begin
         if Target >= Termicap.Color.Extended_256 then
            return (Level => Termicap.Color.Extended_256, Index_256 => Profile.Color_256.Value);
         else
            return Termicap.Downsampling.Downsample (Profile.Color_256.Value, Down_To);
         end if;
      end Try_256;

      function Try_16 return Termicap.Downsampling.Downsampled_Color is
      begin
         --  Color_16 slot stores a 0..15 index; emit as Basic_16 directly when
         --  Target permits, or None otherwise (no downsampling below Basic_16).
         if Target >= Termicap.Color.Basic_16 then
            return (Level => Termicap.Color.Basic_16, Index_16 => Profile.Color_16.Value);
         else
            return (Level => Termicap.Color.None);
         end if;
      end Try_16;
   begin
      --  Highest-defined-slot-that-fits-Target wins (FUNC-STYLE-075).
      --  If none fits, take the lowest defined slot and downsample
      --  (FUNC-STYLE-076).
      if Profile.True_Color.Present and then Target >= Termicap.Color.True_Color then
         return Try_True_Color (Target);
      elsif Profile.Color_256.Present and then Target >= Termicap.Color.Extended_256 then
         return Try_256 (Target);
      elsif Profile.Color_16.Present and then Target >= Termicap.Color.Basic_16 then
         return Try_16;
      end if;

      --  No slot fits at-or-below Target — downsample from the lowest defined.
      if Profile.Color_16.Present then
         return Try_16;
      elsif Profile.Color_256.Present then
         return Try_256 (Target);
      elsif Profile.True_Color.Present then
         return Try_True_Color (Target);
      else
         return (Level => Termicap.Color.None);
      end if;
   end Resolve_Profile;

   ---------------------------------------------------------------------------
   --  v2 — Resolve_Adaptive (FUNC-STYLE-086, 087)
   ---------------------------------------------------------------------------

   --  Pure: Mode is the background mode resolved by the caller (see
   --  Resolve_Background_Mode); no detection happens here.
   function Resolve_Adaptive
     (Value : Adaptive_Color; Fallback : Background_Mode; Mode : Background_Mode) return Color_Profile is
   begin
      case Mode is
         when Dark    =>
            return Value.Dark_Profile;

         when Light   =>
            return Value.Light_Profile;

         when Unknown =>
            --  Per FUNC-STYLE-091: Unknown fallback is treated as Light.
            case Fallback is
               when Dark            =>
                  return Value.Dark_Profile;

               when Light | Unknown =>
                  return Value.Light_Profile;
            end case;
      end case;
   end Resolve_Adaptive;

   ---------------------------------------------------------------------------
   --  v2 — Channel resolution helper used by Render
   ---------------------------------------------------------------------------

   function Resolve_Channel
     (Channel : Color_Channel; Level : Termicap.Color.Color_Level; Fallback : Background_Mode; Mode : Background_Mode)
      return Termicap.Downsampling.Downsampled_Color is
   begin
      case Channel.Kind is
         when Channel_None     =>
            return (Level => Termicap.Color.None);

         when Channel_Literal  =>
            if Channel.Literal_Color.Level = Termicap.Color.Basic_16 then
               return Channel.Literal_Color;
            elsif Channel.Literal_Color.Level = Termicap.Color.Extended_256 then
               return Termicap.Downsampling.Downsample (Channel.Literal_Color.Index_256, Level);
            elsif Channel.Literal_Color.Level = Termicap.Color.True_Color then
               return Termicap.Downsampling.Downsample (Channel.Literal_Color.RGB_Value, Level);
            else
               return (Level => Termicap.Color.None);
            end if;

         when Channel_Profile  =>
            return Resolve_Profile (Channel.Profile_Color, Level);

         when Channel_Adaptive =>
            return Resolve_Profile (Resolve_Adaptive (Channel.Adaptive_Value, Fallback, Mode), Level);
      end case;
   end Resolve_Channel;

   ---------------------------------------------------------------------------
   --  New_Style
   --  @relation(FUNC-STYLE-011)
   ---------------------------------------------------------------------------

   function New_Style return Style_Type is
   begin
      return Default_Style;
   end New_Style;

   ---------------------------------------------------------------------------
   --  v1 — With_Foreground (RGB)
   --  @relation(FUNC-STYLE-012)
   ---------------------------------------------------------------------------

   function With_Foreground (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.RGB) return Style_Type is
      Result : Style_Type := Style_Value;
   begin
      Result.Foreground :=
        (Kind => Channel_Literal, Literal_Color => (Level => Termicap.Color.True_Color, RGB_Value => Color_Value));
      return Result;
   end With_Foreground;

   ---------------------------------------------------------------------------
   --  v1 — With_Foreground (Color_Index_256)
   --  @relation(FUNC-STYLE-012)
   ---------------------------------------------------------------------------

   function With_Foreground
     (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.Color_Index_256) return Style_Type
   is
      Result : Style_Type := Style_Value;
   begin
      if Color_Value in Termicap.Downsampling.Color_Index_16 then
         Result.Foreground :=
           (Kind => Channel_Literal, Literal_Color => (Level => Termicap.Color.Basic_16, Index_16 => Color_Value));
      else
         Result.Foreground :=
           (Kind => Channel_Literal, Literal_Color => (Level => Termicap.Color.Extended_256, Index_256 => Color_Value));
      end if;
      return Result;
   end With_Foreground;

   ---------------------------------------------------------------------------
   --  v1 — With_Background (RGB)
   --  @relation(FUNC-STYLE-013)
   ---------------------------------------------------------------------------

   function With_Background (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.RGB) return Style_Type is
      Result : Style_Type := Style_Value;
   begin
      Result.Background :=
        (Kind => Channel_Literal, Literal_Color => (Level => Termicap.Color.True_Color, RGB_Value => Color_Value));
      return Result;
   end With_Background;

   ---------------------------------------------------------------------------
   --  v1 — With_Background (Color_Index_256)
   --  @relation(FUNC-STYLE-013)
   ---------------------------------------------------------------------------

   function With_Background
     (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.Color_Index_256) return Style_Type
   is
      Result : Style_Type := Style_Value;
   begin
      if Color_Value in Termicap.Downsampling.Color_Index_16 then
         Result.Background :=
           (Kind => Channel_Literal, Literal_Color => (Level => Termicap.Color.Basic_16, Index_16 => Color_Value));
      else
         Result.Background :=
           (Kind => Channel_Literal, Literal_Color => (Level => Termicap.Color.Extended_256, Index_256 => Color_Value));
      end if;
      return Result;
   end With_Background;

   ---------------------------------------------------------------------------
   --  v2 — Color_Profile slot setters
   --  @relation(FUNC-STYLE-072)
   --  @relation(FUNC-STYLE-073)
   --  @relation(FUNC-STYLE-074)
   ---------------------------------------------------------------------------

   function With_True_Color (Profile : Color_Profile; Color_Value : Termicap.Downsampling.RGB) return Color_Profile is
      Result : Color_Profile := Profile;
   begin
      Result.True_Color := (Present => True, Value => Color_Value);
      return Result;
   end With_True_Color;

   function With_True_Color
     (Profile : Color_Profile;
      R       : Termicap.Downsampling.Color_Component;
      G       : Termicap.Downsampling.Color_Component;
      B       : Termicap.Downsampling.Color_Component) return Color_Profile is
   begin
      return With_True_Color (Profile, Termicap.Downsampling.RGB'(Red => R, Green => G, Blue => B));
   end With_True_Color;

   function With_True_Color
     (Profile : Color_Profile; Hex_String : Aclida.UTF_8.UTF_8_String) return Color_Profile_Result
   is
      Parsed : constant Hex_Result := Hex (Hex_String);
   begin
      if Hex_Results.Is_Ok (Parsed) then
         return Profile_Ok (With_True_Color (Profile, Hex_Results.Get_Value (Parsed)));
      else
         return Profile_Err (Hex_Results.Get_Error (Parsed));
      end if;
   end With_True_Color;

   ---------------------------------------------------------------------------
   --  v2 — Color_Profile_Result wrappers
   --  @relation(FUNC-STYLE-073)
   ---------------------------------------------------------------------------

   function Profile_Ok (Profile : Color_Profile) return Color_Profile_Result is
   begin
      return (Inner => Color_Profile_Results.Ok (Profile));
   end Profile_Ok;

   function Profile_Err (Err : Aclida.Errors.String_Error) return Color_Profile_Result is
   begin
      return (Inner => Color_Profile_Results.Err (Err));
   end Profile_Err;

   function Is_Ok (Self : Color_Profile_Result) return Boolean is
   begin
      return Color_Profile_Results.Is_Ok (Self.Inner);
   end Is_Ok;

   function Get_Profile (Self : Color_Profile_Result) return Color_Profile is
   begin
      return Color_Profile_Results.Get_Value (Self.Inner);
   end Get_Profile;

   function Get_Error (Self : Color_Profile_Result) return Aclida.Errors.String_Error is
   begin
      return Color_Profile_Results.Get_Error (Self.Inner);
   end Get_Error;

   function With_Color_256
     (Profile : Color_Profile; Color_Value : Termicap.Downsampling.Color_Index_256) return Color_Profile
   is
      Result : Color_Profile := Profile;
   begin
      --  Per FUNC-STYLE-074(b): values in 0..15 land in the Color_16 slot;
      --  values in 16..255 land in the Color_256 slot.  Both are stored as
      --  Color_Index_256.
      if Color_Value in Termicap.Downsampling.Color_Index_16 then
         Result.Color_16 := (Present => True, Value => Color_Value);
      else
         Result.Color_256 := (Present => True, Value => Color_Value);
      end if;
      return Result;
   end With_Color_256;

   ---------------------------------------------------------------------------
   --  v2 — Style_Type Color_Profile overloads
   --  @relation(FUNC-STYLE-077)
   --  @relation(FUNC-STYLE-078)
   ---------------------------------------------------------------------------

   function With_Foreground (Style_Value : Style_Type; Color_Value : Color_Profile) return Style_Type is
      Result : Style_Type := Style_Value;
   begin
      Result.Foreground := (Kind => Channel_Profile, Profile_Color => Color_Value);
      return Result;
   end With_Foreground;

   function With_Background (Style_Value : Style_Type; Color_Value : Color_Profile) return Style_Type is
      Result : Style_Type := Style_Value;
   begin
      Result.Background := (Kind => Channel_Profile, Profile_Color => Color_Value);
      return Result;
   end With_Background;

   ---------------------------------------------------------------------------
   --  v2 — Adaptive_Color constructors
   --  @relation(FUNC-STYLE-081)
   --  @relation(FUNC-STYLE-082)
   ---------------------------------------------------------------------------

   function Adaptive_Color_For (Common : Color_Profile) return Adaptive_Color is
   begin
      return (Light_Profile => Common, Dark_Profile => Common);
   end Adaptive_Color_For;

   function Adaptive_Color_For (Light : Color_Profile; Dark : Color_Profile) return Adaptive_Color is
   begin
      return (Light_Profile => Light, Dark_Profile => Dark);
   end Adaptive_Color_For;

   ---------------------------------------------------------------------------
   --  v2 — Style_Type Adaptive_Color overloads
   --  @relation(FUNC-STYLE-084)
   --  @relation(FUNC-STYLE-085)
   ---------------------------------------------------------------------------

   function With_Foreground (Style_Value : Style_Type; Color_Value : Adaptive_Color) return Style_Type is
      Result : Style_Type := Style_Value;
   begin
      Result.Foreground := (Kind => Channel_Adaptive, Adaptive_Value => Color_Value);
      return Result;
   end With_Foreground;

   function With_Background (Style_Value : Style_Type; Color_Value : Adaptive_Color) return Style_Type is
      Result : Style_Type := Style_Value;
   begin
      Result.Background := (Kind => Channel_Adaptive, Adaptive_Value => Color_Value);
      return Result;
   end With_Background;

   ---------------------------------------------------------------------------
   --  v2 — With_Unknown_Background_Fallback
   --  @relation(FUNC-STYLE-091)
   ---------------------------------------------------------------------------

   function With_Unknown_Background_Fallback (Style_Value : Style_Type; Mode : Background_Mode) return Style_Type is
      Result : Style_Type := Style_Value;
   begin
      --  Per FUNC-STYLE-091: passing Unknown is accepted; resolver treats
      --  it as Light.  The field is stored as given (Unknown is a valid
      --  Background_Mode value).
      Result.Unknown_Background_Fallback := Mode;
      return Result;
   end With_Unknown_Background_Fallback;

   ---------------------------------------------------------------------------
   --  With_Attribute / With_Bold / With_Italic / With_Underline
   --  @relation(FUNC-STYLE-015)
   ---------------------------------------------------------------------------

   function With_Attribute (Style_Value : Style_Type; Attribute_Value : Attribute) return Style_Type is
      Result : Style_Type := Style_Value;
   begin
      Result.Attributes (Attribute_Value) := True;
      return Result;
   end With_Attribute;

   function With_Bold (Style_Value : Style_Type) return Style_Type is
   begin
      return With_Attribute (Style_Value, Bold);
   end With_Bold;

   function With_Italic (Style_Value : Style_Type) return Style_Type is
   begin
      return With_Attribute (Style_Value, Italic);
   end With_Italic;

   function With_Underline (Style_Value : Style_Type) return Style_Type is
   begin
      return With_Attribute (Style_Value, Underline);
   end With_Underline;

   ---------------------------------------------------------------------------
   --  Merge — v2 variant-aware
   --  @relation(FUNC-STYLE-016)
   ---------------------------------------------------------------------------

   function Merge (Parent_Style : Style_Type; Child_Style : Style_Type) return Style_Type is
      Result : Style_Type := Parent_Style;
   begin
      --  (a) Foreground: child overrides if it has any kind set
      if Child_Style.Foreground.Kind /= Channel_None then
         Result.Foreground := Child_Style.Foreground;
      end if;

      --  (b) Background: same rule
      if Child_Style.Background.Kind /= Channel_None then
         Result.Background := Child_Style.Background;
      end if;

      --  (c) Attributes: element-wise OR
      for Attr in Attribute loop
         Result.Attributes (Attr) := Parent_Style.Attributes (Attr) or else Child_Style.Attributes (Attr);
      end loop;

      --  (d) Unknown_Background_Fallback: child-wins (the field is total)
      Result.Unknown_Background_Fallback := Child_Style.Unknown_Background_Fallback;

      return Result;
   end Merge;

   ---------------------------------------------------------------------------
   --  Build_SGR_Open — Internal helper shared by Render / Prefix_For
   --
   --  Returns the combined SGR open sequence (e.g. "ESC [ 1 ; 31 m") as a
   --  pure-ASCII Aclida.UTF_8.UTF_8_String, or the empty string when no SGR bytes should be
   --  emitted for this style on this capability snapshot.
   --
   --  the empty string is returned when:
   --    * Capabilities.Color = Termicap.Color.None (FUNC-STYLE-026), OR
   --    * Style carries no attribute, no foreground, and no background, OR
   --    * Style had FG/BG that all resolved to Level=None AND no attributes.
   ---------------------------------------------------------------------------

   function Build_SGR_Open
     (Style_Value  : Style_Type;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities;
      Background   : Background_Mode) return Aclida.UTF_8.UTF_8_String
   is
      Color_Level  : constant Termicap.Color.Color_Level := Capabilities.Color;
      Has_FG       : constant Boolean := Style_Value.Foreground.Kind /= Channel_None;
      Has_BG       : constant Boolean := Style_Value.Background.Kind /= Channel_None;
      Has_Any_Attr : Boolean := False;
   begin
      if Color_Level = Termicap.Color.None then
         return "";
      end if;

      for Attr in Attribute loop
         if Style_Value.Attributes (Attr) then
            Has_Any_Attr := True;
         end if;
      end loop;

      if not Has_Any_Attr and then not Has_FG and then not Has_BG then
         return "";
      end if;

      declare
         Sgr_Buf  : String (1 .. 200);
         Sgr_Last : Natural := 2;
         First    : Boolean := True;
      begin
         Sgr_Buf (1) := ESC;
         Sgr_Buf (2) := '[';

         --  Attributes first, in ascending Attribute'Pos order
         for Attr in Attribute loop
            if Style_Value.Attributes (Attr) then
               if not First then
                  Append_Char (Sgr_Buf, Sgr_Last, ';');
               end if;
               Append_Natural (Sgr_Buf, Sgr_Last, SGR_Code (Attr));
               First := False;
            end if;
         end loop;

         --  Foreground color (channel resolved via Resolve_Channel helper)
         if Has_FG then
            declare
               DC : constant Termicap.Downsampling.Downsampled_Color :=
                 Resolve_Channel
                   (Style_Value.Foreground, Color_Level, Style_Value.Unknown_Background_Fallback, Background);
            begin
               case DC.Level is
                  when Termicap.Color.None         =>
                     null;

                  when Termicap.Color.Basic_16     =>
                     if not First then
                        Append_Char (Sgr_Buf, Sgr_Last, ';');
                     end if;
                     if DC.Index_16 < 8 then
                        Append_Natural (Sgr_Buf, Sgr_Last, 30 + Natural (DC.Index_16));
                     else
                        Append_Natural (Sgr_Buf, Sgr_Last, 90 + Natural (DC.Index_16) - 8);
                     end if;
                     First := False;

                  when Termicap.Color.Extended_256 =>
                     if not First then
                        Append_Char (Sgr_Buf, Sgr_Last, ';');
                     end if;
                     Append_Natural (Sgr_Buf, Sgr_Last, 38);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, 5);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.Index_256));
                     First := False;

                  when Termicap.Color.True_Color   =>
                     if not First then
                        Append_Char (Sgr_Buf, Sgr_Last, ';');
                     end if;
                     Append_Natural (Sgr_Buf, Sgr_Last, 38);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, 2);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.RGB_Value.Red));
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.RGB_Value.Green));
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.RGB_Value.Blue));
                     First := False;
               end case;
            end;
         end if;

         --  Background color (channel resolved via Resolve_Channel helper)
         if Has_BG then
            declare
               DC : constant Termicap.Downsampling.Downsampled_Color :=
                 Resolve_Channel
                   (Style_Value.Background, Color_Level, Style_Value.Unknown_Background_Fallback, Background);
            begin
               case DC.Level is
                  when Termicap.Color.None         =>
                     null;

                  when Termicap.Color.Basic_16     =>
                     if not First then
                        Append_Char (Sgr_Buf, Sgr_Last, ';');
                     end if;
                     if DC.Index_16 < 8 then
                        Append_Natural (Sgr_Buf, Sgr_Last, 40 + Natural (DC.Index_16));
                     else
                        Append_Natural (Sgr_Buf, Sgr_Last, 100 + Natural (DC.Index_16) - 8);
                     end if;
                     First := False;

                  when Termicap.Color.Extended_256 =>
                     if not First then
                        Append_Char (Sgr_Buf, Sgr_Last, ';');
                     end if;
                     Append_Natural (Sgr_Buf, Sgr_Last, 48);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, 5);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.Index_256));
                     First := False;

                  when Termicap.Color.True_Color   =>
                     if not First then
                        Append_Char (Sgr_Buf, Sgr_Last, ';');
                     end if;
                     Append_Natural (Sgr_Buf, Sgr_Last, 48);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, 2);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.RGB_Value.Red));
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.RGB_Value.Green));
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.RGB_Value.Blue));
                     First := False;
               end case;
            end;
         end if;

         Append_Char (Sgr_Buf, Sgr_Last, 'm');

         --  Nothing emitted (FG/BG all downsampled to None, no attrs) → empty.
         if Sgr_Last <= 3 then
            return "";
         end if;

         return Sgr_Buf (1 .. Sgr_Last);
      end;
   end Build_SGR_Open;

   ---------------------------------------------------------------------------
   --  Render — v2 variant-aware
   --  @relation(FUNC-STYLE-020)
   --  @relation(FUNC-STYLE-021)
   --  @relation(FUNC-STYLE-022)
   --  @relation(FUNC-STYLE-023)
   --  @relation(FUNC-STYLE-024)
   --  @relation(FUNC-STYLE-025)
   --  @relation(FUNC-STYLE-026)
   --  @relation(FUNC-STYLE-027)
   --  @relation(FUNC-STYLE-028)
   --  @relation(FUNC-STYLE-086)
   --  @relation(FUNC-STYLE-089)
   --  @relation(FUNC-STYLE-089B)
   ---------------------------------------------------------------------------

   function Render
     (Style_Value  : Style_Type;
      Text         : Aclida.UTF_8.UTF_8_String;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get)
      return Aclida.UTF_8.UTF_8_String is
   begin
      return Render (Style_Value, Text, Capabilities, Resolve_Background_Mode (Style_Value, Capabilities));
   end Render;

   ---------------------------------------------------------------------------
   --  Prefix_For / Suffix_For — capability-aware SGR accessors (ADR-0019)
   ---------------------------------------------------------------------------

   function Prefix_For
     (Style_Value : Style_Type; Capabilities : Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get)
      return Aclida.UTF_8.UTF_8_String is
   begin
      return Prefix_For (Style_Value, Capabilities, Resolve_Background_Mode (Style_Value, Capabilities));
   end Prefix_For;

   function Suffix_For
     (Style_Value : Style_Type; Capabilities : Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get)
      return Aclida.UTF_8.UTF_8_String is
   begin
      return Suffix_For (Style_Value, Capabilities, Resolve_Background_Mode (Style_Value, Capabilities));
   end Suffix_For;

   ---------------------------------------------------------------------------
   --  Pure render path (explicit Background_Mode)
   ---------------------------------------------------------------------------

   function Needs_Background_Mode
     (Style_Value : Style_Type; Capabilities : Termicap.Capabilities.Terminal_Capabilities) return Boolean is
   begin
      --  Build_SGR_Open stops before resolving any channel when Color = None.
      return
        Capabilities.Color /= Termicap.Color.None
        and then (Style_Value.Foreground.Kind = Channel_Adaptive
                  or else Style_Value.Background.Kind = Channel_Adaptive);
   end Needs_Background_Mode;

   function Resolve_Background_Mode
     (Style_Value : Style_Type; Capabilities : Termicap.Capabilities.Terminal_Capabilities) return Background_Mode is
   begin
      if Needs_Background_Mode (Style_Value, Capabilities) then
         return Get_Cached_Or_Detect;
      end if;
      return Unknown;
   end Resolve_Background_Mode;

   --  The same octets with a lower bound of 1.  A UTF_8_String argument may have any bounds, even
   --  Positive'Last .. Positive'Last; a result returned or concatenated as given would keep them (ADR-0045,
   --  "String bounds").
   function Rebased (Item : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
      Result : constant String (1 .. Item'Length) := Item;
   begin
      return Result;
   end Rebased;

   function Render
     (Style_Value  : Style_Type;
      Text         : Aclida.UTF_8.UTF_8_String;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities;
      Background   : Background_Mode) return Aclida.UTF_8.UTF_8_String
   is
      Open      : constant Aclida.UTF_8.UTF_8_String := Build_SGR_Open (Style_Value, Capabilities, Background);
      Sgr_Reset : constant String := [ESC, '[', '0', 'm'];
   begin
      if Open'Length = 0 then
         return Rebased (Text);
      end if;
      return Open & Text & Sgr_Reset;
   end Render;

   function Prefix_For
     (Style_Value  : Style_Type;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities;
      Background   : Background_Mode) return Aclida.UTF_8.UTF_8_String is
   begin
      return Build_SGR_Open (Style_Value, Capabilities, Background);
   end Prefix_For;

   function Suffix_For
     (Style_Value  : Style_Type;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities;
      Background   : Background_Mode) return Aclida.UTF_8.UTF_8_String
   is
      Sgr_Reset : constant String := [ESC, '[', '0', 'm'];
      Open      : constant Aclida.UTF_8.UTF_8_String := Build_SGR_Open (Style_Value, Capabilities, Background);
   begin
      if Open'Length > 0 then
         return Sgr_Reset;
      else
         return "";
      end if;
   end Suffix_For;

   ---------------------------------------------------------------------------
   --  Internal URL validation helper
   ---------------------------------------------------------------------------

   function Validate_URL
     (Url_Text : Aclida.UTF_8.UTF_8_String; Kind : out Hyperlink_Error_Kind; Bad_Index : out Natural) return Boolean
   is
      Raw : constant String (1 .. Url_Text'Length) := Url_Text;
   begin
      Kind := Url_Contains_Control_Char;
      Bad_Index := 0;

      --  Check for ESC \ (0x1B 0x5C) two-byte sequence
      for I in Raw'First .. Raw'Last - 1 loop
         if Raw (I) = ESC and then Raw (I + 1) = '\' then
            Kind := Url_Contains_ST_Sequence;
            Bad_Index := I - Raw'First + 1;
            return False;
         end if;
      end loop;

      --  Check for control characters U+0000..U+001F and U+007F
      for I in Raw'Range loop
         declare
            Code : constant Natural := Character'Pos (Raw (I));
         begin
            if Code <= 16#1F# or else Code = 16#7F# then
               Kind := Url_Contains_Control_Char;
               Bad_Index := I - Raw'First + 1;
               return False;
            end if;
         end;
      end loop;

      return True;
   end Validate_URL;

   ---------------------------------------------------------------------------
   --  Internal OSC 8 sequence builder
   ---------------------------------------------------------------------------

   function Build_OSC8
     (Url_Text : Aclida.UTF_8.UTF_8_String; Label_Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is
      BEL       : constant Character := Ada.Characters.Latin_1.BEL;
      ST        : constant String := [ESC, '\'];
      Osc_Open  : constant String := [ESC, ']'] & "8;;" & Url_Text & ST;
      Osc_Close : constant String := [ESC, ']'] & "8;;" & ST;
      pragma Unreferenced (BEL);
   begin
      return Osc_Open & Label_Text & Osc_Close;
   end Build_OSC8;

   ---------------------------------------------------------------------------
   --  Hyperlink emission gate
   ---------------------------------------------------------------------------

   --  The single decision used by Hyperlink and Try_Hyperlink.  OSC 8 is
   --  emitted only when the destination stream is a TTY and the terminal is
   --  positively known to support hyperlinks (Support = Supported).  A
   --  passive environment heuristic (Likely_Supported), the absence of
   --  evidence (Unknown), and a known absence of support (Unsupported) all
   --  render the plain fallback, so a captured or piped destination never
   --  receives OSC 8 whatever TERM says.  See llr_27_style_hyperlink.3 and
   --  CONOPS 5.1.
   --  @relation(FUNC-STYLE-032)
   function Has_Detected_Hyperlinks
     (Capabilities : Termicap.Capabilities.Terminal_Capabilities;
      Stream       : Termicap.TTY.Stream_Kind := Termicap.TTY.Stdout) return Boolean
   is
      Destination_TTY : Boolean;
   begin
      if Capabilities.Hyperlinks.Support /= Termicap.Hyperlinks.Supported then
         return False;
      end if;

      case Stream is
         when Termicap.TTY.Stdin  =>
            Destination_TTY := Capabilities.TTY_Stdin;

         when Termicap.TTY.Stdout =>
            Destination_TTY := Capabilities.TTY_Stdout;

         when Termicap.TTY.Stderr =>
            Destination_TTY := Capabilities.TTY_Stderr;
      end case;

      return Destination_TTY;
   end Has_Detected_Hyperlinks;

   ---------------------------------------------------------------------------
   --  Active hyperlink detection (FUNC-STYLE-032, llr_27_style_hyperlink.3)
   ---------------------------------------------------------------------------

   --  One bounded XTVERSION query per destination stream per run.
   XTVERSION_TIMEOUT_MS : constant Natural := 100;

   --  Return the destination stream's TTY flag from a capability snapshot.
   function Destination_Is_TTY
     (Capabilities : Termicap.Capabilities.Terminal_Capabilities; Stream : Termicap.TTY.Stream_Kind) return Boolean is
   begin
      case Stream is
         when Termicap.TTY.Stdin  =>
            return Capabilities.TTY_Stdin;

         when Termicap.TTY.Stdout =>
            return Capabilities.TTY_Stdout;

         when Termicap.TTY.Stderr =>
            return Capabilities.TTY_Stderr;
      end case;
   end Destination_Is_TTY;

   --  True iff the passive classification warrants active confirmation: the
   --  destination is a TTY and the passive Support is Likely_Supported, the
   --  only passive state a bounded XTVERSION query can improve.  Side-effect
   --  free.
   function Needs_Confirmation (Passive : Hyperlinks_Result; Is_TTY : Boolean) return Boolean is
   begin
      return Is_TTY and then Passive.Support = Termicap.Hyperlinks.Likely_Supported;
   end Needs_Confirmation;

   --  Reassemble a capability snapshot with a refined hyperlink result.
   function With_Hyperlinks
     (Capabilities : Termicap.Capabilities.Terminal_Capabilities; Hyperlinks : Hyperlinks_Result)
      return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return
        Termicap.Capabilities.Assemble
          (TTY_Stdin  => Capabilities.TTY_Stdin,
           TTY_Stdout => Capabilities.TTY_Stdout,
           TTY_Stderr => Capabilities.TTY_Stderr,
           Color      => Capabilities.Color,
           Size       => Capabilities.Size,
           Unicode    => Capabilities.Unicode,
           Identity   => Capabilities.Identity,
           DA1        => Capabilities.DA1,
           Hyperlinks => Hyperlinks);
   end With_Hyperlinks;

   --  Apply the destination-plus-detection decision to a passive snapshot.
   --  Side-effect free: no I/O and no cache access.  A non-TTY destination or
   --  an Unsupported/Unknown passive state is returned unchanged, whatever
   --  XTV says; only a likely TTY destination is refined.
   function Refine_For_Destination
     (Passive : Termicap.Capabilities.Terminal_Capabilities;
      Is_TTY  : Boolean;
      XTV     : Termicap.XTVERSION.XTVERSION_Result) return Termicap.Capabilities.Terminal_Capabilities is
   begin
      if not Needs_Confirmation (Passive.Hyperlinks, Is_TTY) then
         return Passive;
      end if;

      return With_Hyperlinks (Passive, Refine_With_XTVERSION (Passive.Hyperlinks, XTV));
   end Refine_For_Destination;

   ---------------------------------------------------------------------------
   --  Per-stream hyperlink-refinement cache (one query per stream per run)
   --
   --  Atomic Reserve/Wait/Publish protocol.  Reserve claims the slot or
   --  reports it ready/busy; the owner runs the passive snapshot and the
   --  bounded query OUTSIDE the protected object (no potentially blocking
   --  operation inside a protected action), then Publishes.  A concurrent
   --  first caller that finds the slot in progress blocks on the Wait entry
   --  until the owner publishes, so the query runs exactly once per stream.
   ---------------------------------------------------------------------------

   type Hyperlink_Slot_State is (Slot_Empty, Slot_In_Progress, Slot_Ready);

   type Hyperlink_Cache_Slot is record
      State : Hyperlink_Slot_State := Slot_Empty;
      Value : Termicap.Capabilities.Terminal_Capabilities;
   end record;

   type Hyperlink_Cache_Array is array (Termicap.TTY.Stream_Kind) of Hyperlink_Cache_Slot;

   protected type Protected_Hyperlink_Cache is
      procedure Reserve
        (Stream : Termicap.TTY.Stream_Kind;
         Owner  : out Boolean;
         Ready  : out Boolean;
         Caps   : out Termicap.Capabilities.Terminal_Capabilities);

      entry Wait (Termicap.TTY.Stream_Kind) (Caps : out Termicap.Capabilities.Terminal_Capabilities);

      procedure Publish (Stream : Termicap.TTY.Stream_Kind; Caps : Termicap.Capabilities.Terminal_Capabilities);
   private
      Slots : Hyperlink_Cache_Array;
   end Protected_Hyperlink_Cache;

   protected body Protected_Hyperlink_Cache is

      procedure Reserve
        (Stream : Termicap.TTY.Stream_Kind;
         Owner  : out Boolean;
         Ready  : out Boolean;
         Caps   : out Termicap.Capabilities.Terminal_Capabilities) is
      begin
         case Slots (Stream).State is
            when Slot_Ready       =>
               Owner := False;
               Ready := True;
               Caps := Slots (Stream).Value;

            when Slot_In_Progress =>
               Owner := False;
               Ready := False;

            when Slot_Empty       =>
               Slots (Stream).State := Slot_In_Progress;
               Owner := True;
               Ready := False;
         end case;
      end Reserve;

      entry Wait --  per-stream queue (the family index selects the slot barrier)
      (for Stream in Termicap.TTY.Stream_Kind)
        (Caps : out Termicap.Capabilities.Terminal_Capabilities)
        when Slots (Stream).State = Slot_Ready
      is
      begin
         Caps := Slots (Stream).Value;
      end Wait;

      procedure Publish (Stream : Termicap.TTY.Stream_Kind; Caps : Termicap.Capabilities.Terminal_Capabilities) is
      begin
         Slots (Stream) := (State => Slot_Ready, Value => Caps);
      end Publish;

   end Protected_Hyperlink_Cache;

   Hyperlink_Cache : Protected_Hyperlink_Cache;

   function Hyperlink_Capabilities
     (Stream : Termicap.TTY.Stream_Kind := Termicap.TTY.Stdout) return Termicap.Capabilities.Terminal_Capabilities
   is
      Owner : Boolean;
      Ready : Boolean;
      Caps  : Termicap.Capabilities.Terminal_Capabilities;
   begin
      Hyperlink_Cache.Reserve (Stream, Owner, Ready, Caps);

      if Ready then
         return Caps;
      end if;

      if not Owner then
         Hyperlink_Cache.Wait (Stream) (Caps);
         return Caps;
      end if;

      --  Owner path: the passive snapshot and the bounded query run outside
      --  the protected object, so no protected action blocks on I/O.
      declare
         Passive : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get (Stream);
         Is_TTY  : constant Boolean := Destination_Is_TTY (Passive, Stream);
         XTV     : Termicap.XTVERSION.XTVERSION_Result;
         Result  : Termicap.Capabilities.Terminal_Capabilities;
      begin
         if Needs_Confirmation (Passive.Hyperlinks, Is_TTY) then
            XTV := Termicap.XTVERSION.IO.Query_And_Identify (XTVERSION_TIMEOUT_MS);
         end if;

         Result := Refine_For_Destination (Passive, Is_TTY, XTV);
         Hyperlink_Cache.Publish (Stream, Result);
         return Result;
      end;
   end Hyperlink_Capabilities;

   ---------------------------------------------------------------------------
   --  Hyperlink — Total Form
   --  @relation(FUNC-STYLE-031..036)
   ---------------------------------------------------------------------------

   function Link_Reserve
     (Url_Text        : Aclida.UTF_8.UTF_8_String;
      Capabilities    : Termicap.Capabilities.Terminal_Capabilities;
      Stream          : Termicap.TTY.Stream_Kind := Termicap.TTY.Stdout;
      Fallback_Policy : Hyperlink_Fallback := Plain_Text) return Natural
   is
      Kind      : Hyperlink_Error_Kind;
      Bad_Index : Natural;
      Url_OK    : constant Boolean := Validate_URL (Url_Text, Kind, Bad_Index);
      pragma Unreferenced (Kind, Bad_Index);
   begin
      --  Same branch as Hyperlink: OSC 8 (14 octets) when emitted.
      if Has_Detected_Hyperlinks (Capabilities, Stream) and then Url_OK then
         return 14;
      end if;

      case Fallback_Policy is
         when Plain_Text    =>
            return 0;

         when Text_Then_URL =>
            return 3;
      end case;
   end Link_Reserve;

   function Hyperlink
     (Url_Text        : Aclida.UTF_8.UTF_8_String;
      Label_Text      : Aclida.UTF_8.UTF_8_String;
      Capabilities    : Termicap.Capabilities.Terminal_Capabilities;
      Fallback_Policy : Hyperlink_Fallback := Plain_Text;
      Stream          : Termicap.TTY.Stream_Kind := Termicap.TTY.Stdout) return Aclida.UTF_8.UTF_8_String
   is
      Emit_OSC8 : constant Boolean := Has_Detected_Hyperlinks (Capabilities, Stream);

      Kind      : Hyperlink_Error_Kind;
      Bad_Index : Natural;
      Url_OK    : constant Boolean := Validate_URL (Url_Text, Kind, Bad_Index);
      pragma Unreferenced (Kind, Bad_Index);
   begin
      if Emit_OSC8 and then Url_OK then
         return Build_OSC8 (Url_Text, Label_Text);
      end if;

      case Fallback_Policy is
         when Plain_Text    =>
            return Rebased (Label_Text);

         when Text_Then_URL =>
            return Rebased (Label_Text) & " (" & Url_Text & ")";
      end case;
   end Hyperlink;

   function Hyperlink_Ok (Value : Aclida.UTF_8.UTF_8_String) return Hyperlink_Result is
   begin
      return (Inner => Hyperlink_Results.Ok (Aclida.UTF_8_Storage.To_Stored (Value)));
   end Hyperlink_Ok;

   function Hyperlink_Err (Err : Hyperlink_Error_Record) return Hyperlink_Result is
   begin
      return (Inner => Hyperlink_Results.Err (Err));
   end Hyperlink_Err;

   function Is_Ok (R : Hyperlink_Result) return Boolean is
   begin
      return Hyperlink_Results.Is_Ok (R.Inner);
   end Is_Ok;

   function Get_Value (R : Hyperlink_Result) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Hyperlink_Results.Get_Value (R.Inner));
   end Get_Value;

   function Get_Error (R : Hyperlink_Result) return Hyperlink_Error_Record is
   begin
      return Hyperlink_Results.Get_Error (R.Inner);
   end Get_Error;

   ---------------------------------------------------------------------------
   --  Try_Hyperlink — Diagnostic Result Form
   --  @relation(FUNC-STYLE-037)
   ---------------------------------------------------------------------------

   function Try_Hyperlink
     (Url_Text        : Aclida.UTF_8.UTF_8_String;
      Label_Text      : Aclida.UTF_8.UTF_8_String;
      Capabilities    : Termicap.Capabilities.Terminal_Capabilities;
      Fallback_Policy : Hyperlink_Fallback := Plain_Text;
      Stream          : Termicap.TTY.Stream_Kind := Termicap.TTY.Stdout) return Hyperlink_Result
   is
      Emit_OSC8 : constant Boolean := Has_Detected_Hyperlinks (Capabilities, Stream);

      Kind      : Hyperlink_Error_Kind;
      Bad_Index : Natural;
      Url_OK    : constant Boolean := Validate_URL (Url_Text, Kind, Bad_Index);
   begin
      if not Url_OK then
         return Hyperlink_Err ((Kind => Kind, Offending_Index => Bad_Index));
      end if;

      if Emit_OSC8 then
         return Hyperlink_Ok (Build_OSC8 (Url_Text, Label_Text));
      end if;

      case Fallback_Policy is
         when Plain_Text    =>
            return Hyperlink_Ok (Rebased (Label_Text));

         when Text_Then_URL =>
            return Hyperlink_Ok (Rebased (Label_Text) & " (" & Url_Text & ")");
      end case;
   end Try_Hyperlink;

   ---------------------------------------------------------------------------
   --  Strip_Ansi
   --  @relation(FUNC-STYLE-040..046)
   ---------------------------------------------------------------------------

   function Strip_Ansi (Input_Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
      Raw    : constant String (1 .. Input_Text'Length) := Input_Text;
      Buf    : String (1 .. Raw'Length);
      B_Last : Natural := 0;
      I      : Positive := Raw'First;

      procedure Emit (C : Character) is
      begin
         B_Last := B_Last + 1;
         Buf (B_Last) := C;
      end Emit;
   begin
      while I <= Raw'Last loop
         if Raw (I) = ESC then
            if I = Raw'Last then
               I := I + 1;
            else
               declare
                  Next : constant Character := Raw (I + 1);
               begin
                  if Next = '[' then
                     I := I + 2;
                     while I <= Raw'Last
                       and then (Character'Pos (Raw (I)) < 16#40# or else Character'Pos (Raw (I)) > 16#7E#)
                     loop
                        I := I + 1;
                     end loop;
                     if I <= Raw'Last then
                        I := I + 1;
                     end if;

                  elsif Next = ']' then
                     I := I + 2;
                     loop
                        exit when I > Raw'Last;
                        if Raw (I) = Ada.Characters.Latin_1.BEL then
                           I := I + 1;
                           exit;
                        elsif Raw (I) = ESC and then I + 1 <= Raw'Last and then Raw (I + 1) = '\' then
                           I := I + 2;
                           exit;
                        else
                           I := I + 1;
                        end if;
                     end loop;

                  elsif Next = 'P' or else Next = 'X' or else Next = '^' or else Next = '_' then
                     I := I + 2;
                     loop
                        exit when I > Raw'Last;
                        if Raw (I) = ESC and then I + 1 <= Raw'Last and then Raw (I + 1) = '\' then
                           I := I + 2;
                           exit;
                        else
                           I := I + 1;
                        end if;
                     end loop;

                  elsif Character'Pos (Next) >= 16#40# and then Character'Pos (Next) <= 16#5F# then
                     I := I + 2;

                  else
                     I := I + 1;
                  end if;
               end;
            end if;
         else
            Emit (Raw (I));
            I := I + 1;
         end if;
      end loop;

      return Buf (1 .. B_Last);
   end Strip_Ansi;

   ---------------------------------------------------------------------------
   --  Visible_Width
   --  @relation(FUNC-STYLE-050..052)
   ---------------------------------------------------------------------------

   function Visible_Width
     (Input_Text : Aclida.UTF_8.UTF_8_String; Width_Config : Umwi.Configuration := Umwi.Default) return Natural
   is
      Stripped : constant Aclida.UTF_8.UTF_8_String := Strip_Ansi (Input_Text);
      Raw      : constant String := Stripped;
      Counts   : constant Umwi.Counts := Umwi.Count (Umwi.UTF8_String (Raw), Width_Config);
   begin
      return Counts.Width;
   end Visible_Width;

   ---------------------------------------------------------------------------
   --  Hex
   --  @relation(FUNC-STYLE-005)
   ---------------------------------------------------------------------------

   function Hex (Hex_String : Aclida.UTF_8.UTF_8_String) return Hex_Result is
      Raw : constant String := Hex_String;

      function Hex_Digit (C : Character; Pos : Positive) return Integer is
      begin
         if C in '0' .. '9' then
            return Character'Pos (C) - Character'Pos ('0');
         elsif C in 'a' .. 'f' then
            return Character'Pos (C) - Character'Pos ('a') + 10;
         elsif C in 'A' .. 'F' then
            return Character'Pos (C) - Character'Pos ('A') + 10;
         else
            pragma Unreferenced (Pos);
            return -1;
         end if;
      end Hex_Digit;

   begin
      if Raw'Length = 0 or else Raw (Raw'First) /= '#' then
         return Hex_Results.Err (Aclida.Errors.Make_Error ("missing # prefix"));
      end if;

      if Raw'Length /= 4 and then Raw'Length /= 7 then
         return Hex_Results.Err (Aclida.Errors.Make_Error ("length must be 4 or 7 characters"));
      end if;

      if Raw'Length = 4 then
         declare
            R_Nibble : constant Integer := Hex_Digit (Raw (Raw'First + 1), 2);
            G_Nibble : constant Integer := Hex_Digit (Raw (Raw'First + 2), 3);
            B_Nibble : constant Integer := Hex_Digit (Raw (Raw'First + 3), 4);
         begin
            if R_Nibble < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 2"));
            end if;
            if G_Nibble < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 3"));
            end if;
            if B_Nibble < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 4"));
            end if;
            return
              Hex_Results.Ok
                ((Red   => Termicap.Downsampling.Color_Component (R_Nibble * 16 + R_Nibble),
                  Green => Termicap.Downsampling.Color_Component (G_Nibble * 16 + G_Nibble),
                  Blue  => Termicap.Downsampling.Color_Component (B_Nibble * 16 + B_Nibble)));
         end;
      else
         declare
            R1 : constant Integer := Hex_Digit (Raw (Raw'First + 1), 2);
            R2 : constant Integer := Hex_Digit (Raw (Raw'First + 2), 3);
            G1 : constant Integer := Hex_Digit (Raw (Raw'First + 3), 4);
            G2 : constant Integer := Hex_Digit (Raw (Raw'First + 4), 5);
            B1 : constant Integer := Hex_Digit (Raw (Raw'First + 5), 6);
            B2 : constant Integer := Hex_Digit (Raw (Raw'First + 6), 7);
         begin
            if R1 < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 2"));
            end if;
            if R2 < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 3"));
            end if;
            if G1 < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 4"));
            end if;
            if G2 < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 5"));
            end if;
            if B1 < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 6"));
            end if;
            if B2 < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 7"));
            end if;
            return
              Hex_Results.Ok
                ((Red   => Termicap.Downsampling.Color_Component (R1 * 16 + R2),
                  Green => Termicap.Downsampling.Color_Component (G1 * 16 + G2),
                  Blue  => Termicap.Downsampling.Color_Component (B1 * 16 + B2)));
         end;
      end if;
   end Hex;

   ---------------------------------------------------------------------------
   --  v2 — Background-Mode Cache Accessors (Phase 3 stubs)
   --  @relation(FUNC-STYLE-061)
   --  @relation(FUNC-STYLE-063)
   ---------------------------------------------------------------------------

   function Current_Background_Mode return Background_Mode is
   begin
      return Get_Cached_Or_Detect;
   end Current_Background_Mode;

   procedure Refresh_Background_Cache is
   begin
      Detection_Cache.Reset;
   end Refresh_Background_Cache;

   procedure Set_Background_Detection_Strategy (Strategy : Background_Detection_Strategy) is
   begin
      Detection_Cache.Set_Strategy (Strategy);
   end Set_Background_Detection_Strategy;

   function Current_Background_Detection_Strategy return Background_Detection_Strategy is
   begin
      return Detection_Cache.Get_Strategy;
   end Current_Background_Detection_Strategy;

end Aclida.Style;
