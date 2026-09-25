-------------------------------------------------------------------------------
--  aclida_docgen - Filename: page-name/filename derivation (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  THE one name builder shared by output filenames and .BR cross-
--  references (tech spec section 4.1): hierarchical token derivation with
--  space replacement (FUNC-MAN-011/021).

package body Aclida_Docgen.Filename
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Local helpers
   ---------------------------------------------------------------------------

   --  Decimal image without Integer'Image's leading blank.
   function Decimal_Image (N : Natural) return String is
      Reversed : String (1 .. 10) := [others => '0'];
      Tmp      : Natural          := N;
      Len      : Natural          := 0;
      Result   : String (1 .. 10);
   begin
      loop
         Len            := Len + 1;
         Reversed (Len) := Character'Val (Character'Pos ('0') + Tmp mod 10);
         Tmp            := Tmp / 10;
         exit when Tmp = 0;
      end loop;
      for J in 1 .. Len loop
         Result (J) := Reversed (Len - J + 1);
      end loop;
      return Result (1 .. Len);
   end Decimal_Image;

   --  Replaces any space in Name with Separator (FUNC-MAN-011's rule the
   --  comment names "space -> separator", cobra precedent).
   function Spaces_To_Separator
     (Name : Unbounded_String; Separator : String) return String
   is
      Text   : constant String := To_String (Name);
      Result : String (1 .. 4 * Text'Length + Separator'Length);
      Len    : Natural         := 0;
   begin
      for C of Text loop
         if C = ' ' then
            Result (Len + 1 .. Len + Separator'Length) := Separator;
            Len                                        := Len + Separator'Length;
         else
            Len           := Len + 1;
            Result (Len)  := C;
         end if;
      end loop;
      return Result (1 .. Len);
   end Spaces_To_Separator;

   ---------------------------------------------------------------------------
   --  Public builders
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-011)
   --  @relation(FUNC-MAN-021)
   function Page_Name
     (Names     : Name_List;
      Separator : String) return String
   is
      Result : Unbounded_String;
   begin
      for I in Names'Range loop
         if I > Names'First then
            Result := Result & Separator;
         end if;
         Result := Result & Spaces_To_Separator (Names (I), Separator);
      end loop;
      return To_String (Result);
   end Page_Name;

   --  @relation(FUNC-MAN-011)
   --  @relation(FUNC-MAN-021)
   --  @relation(FUNC-MAN-009)
   --  @relation(FUNC-MKDN-010)
   --  @relation(FUNC-MKDN-014)
   function Page_Filename_With_Extension
     (Names     : Name_List;
      Separator : String;
      Extension : String) return String
   is
   begin
      return Page_Name (Names, Separator) & "." & Extension;
   end Page_Filename_With_Extension;

   --  @relation(FUNC-MAN-011)
   --  @relation(FUNC-MAN-021)
   --  @relation(FUNC-MAN-009)
   function Page_Filename
     (Names     : Name_List;
      Separator : String;
      Section   : Aclida_Docgen.Options.Section_Number) return String
   is
   begin
      return
        Page_Filename_With_Extension
          (Names, Separator, Decimal_Image (Section));
   end Page_Filename;

end Aclida_Docgen.Filename;
