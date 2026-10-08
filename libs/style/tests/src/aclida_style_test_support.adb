-------------------------------------------------------------------------------
--  Aclida_Style_Test_Support — Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.Unbounded;
with Termicap.DA1;
with Termicap.Dimensions;
with Termicap.Terminal_Id;
with Termicap.Unicode;

package body Aclida_Style_Test_Support is

   function Make_Caps
     (Color_Level   : Termicap.Color.Color_Level := Termicap.Color.True_Color;
      Hyperlink_Sup : Termicap.Hyperlinks.Hyperlinks_Support := Termicap.Hyperlinks.Supported;
      TTY_Stdout    : Boolean := True;
      TTY_Stderr    : Boolean := False)
      return Termicap.Capabilities.Terminal_Capabilities
   is
      --  Conservative Terminal_Identity: Unknown kind, no multiplexer,
      --  empty strings for all string fields.
      Identity : constant Termicap.Terminal_Id.Terminal_Identity :=
        (Kind            => Termicap.Terminal_Id.Unknown,
         Program_Name    => Ada.Strings.Unbounded.Null_Unbounded_String,
         Program_Version => Ada.Strings.Unbounded.Null_Unbounded_String,
         Term_Value      => Ada.Strings.Unbounded.Null_Unbounded_String,
         Is_Multiplexer  => False);

      --  Conservative DA1: not supported.
      DA1 : constant Termicap.DA1.DA1_Capabilities :=
        (Supported => False, Level => Termicap.DA1.Unknown, Flags => [others => False]);

      --  Standard 80x24, no pixel dimensions.
      Size : constant Termicap.Dimensions.Terminal_Size :=
        (Rows => 24, Columns => 80, Pixel_Width => 0, Pixel_Height => 0);

      --  Build Hyperlinks_Result from the requested support level.
      Hyperlinks : constant Termicap.Hyperlinks.Hyperlinks_Result :=
        (Support => Hyperlink_Sup, Provenance => Termicap.Hyperlinks.Default, Terminal_Version_Known => False);
   begin
      return
        Termicap.Capabilities.Assemble
          (TTY_Stdin  => False,
           TTY_Stdout => TTY_Stdout,
           TTY_Stderr => TTY_Stderr,
           Color      => Color_Level,
           Size       => Size,
           Unicode    => Termicap.Unicode.Basic,
           Identity   => Identity,
           DA1        => DA1,
           Hyperlinks => Hyperlinks);
   end Make_Caps;

end Aclida_Style_Test_Support;
