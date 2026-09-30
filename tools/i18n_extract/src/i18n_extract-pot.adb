-------------------------------------------------------------------------------
--  I18n_Extract.Pot - Skeleton Collection and gettext Catalog Emission
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Containers.Doubly_Linked_Lists;
with Ada.Containers.Indefinite_Ordered_Maps;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;

package body I18n_Extract.Pot is

   ---------------------------------------------------------------------
   --  References: one #: occurrence is a file (relative to --base-dir)
   --  and a line.  The line is a number so the within-file sort stays
   --  numeric.
   ---------------------------------------------------------------------

   type Ref_Kind is record
      File : Unbounded_String;
      Line : Natural;
   end record;

   function "<" (Left, Right : Ref_Kind) return Boolean
   is (if To_String (Left.File) /= To_String (Right.File)
       then To_String (Left.File) < To_String (Right.File)
       else Left.Line < Right.Line);

   function Image (Ref : Ref_Kind) return String is
      Raw : constant String := Ref.Line'Image;
   begin
      return To_String (Ref.File) & ":" & Raw (Raw'First + 1 .. Raw'Last);
   end Image;
   --  "file:line" without the leading blank of Natural'Image.

   package Ref_Lists is new Ada.Containers.Doubly_Linked_Lists (Ref_Kind);

   procedure Sort_Refs (Refs : in out Ref_Lists.List) is
      use Ref_Lists;
      Result : Ref_Lists.List := Ref_Lists.Empty_List;
   begin
      while not Refs.Is_Empty loop
         declare
            Cursor   : Ref_Lists.Cursor := Refs.First;
            Smallest : Ref_Lists.Cursor := Refs.First;
         begin
            while Cursor /= Ref_Lists.No_Element loop
               if Refs (Cursor) < Refs (Smallest) then
                  Smallest := Cursor;
               end if;
               Cursor := Next (Cursor);
            end loop;
            Result.Append (Refs (Smallest));
            Refs.Delete (Smallest);
         end;
      end loop;
      Refs.Assign (Result);
   end Sort_Refs;

   ---------------------------------------------------------------------
   --  Entry model: entries are indexed by (msgctxt, msgid, msgid_plural);
   --  the map's iteration gives the render order, so the file is
   --  deterministic.
   ---------------------------------------------------------------------

   type Entry_Info is record
      Is_Plural : Boolean := False;
      Refs      : Ref_Lists.List;
   end record;

   Backslash : constant Character := Character'Val (16#5C#);

   function Key (Ctxt, Msgid, Msgid_Plural : String) return String is
   begin
      return Ctxt & Character'Val (16#1F#) & Msgid & Character'Val (16#1F#) & Msgid_Plural;
   end Key;

   package Entry_Maps is new Ada.Containers.Indefinite_Ordered_Maps (Key_Type => String, Element_Type => Entry_Info);

   Registry : Entry_Maps.Map;

   --  Application-catalogue sites, in discovery order (the trailer lists
   --  them as the walk met them).

   Sites : Ref_Lists.List;

   ---------------------------------------------------------------------
   --  Text escaping (po string form: backslash and double quote)
   ---------------------------------------------------------------------

   function Escape (S : String) return String is
      Result : Unbounded_String;
   begin
      for Ch of S loop
         if Ch = Backslash then
            Append (Result, String'(1 => Backslash));
            Append (Result, String'(1 => Backslash));
         elsif Ch = '"' then
            Append (Result, String'(1 => Backslash));
            Append (Result, """");
         else
            Append (Result, String'(1 => Ch));
         end if;
      end loop;
      return To_String (Result);
   end Escape;

   ---------------------------------------------------------------------
   --  Add: record one framework catalogue occurrence
   ---------------------------------------------------------------------

   procedure Add
     (Ctxt : String; Msgid : String; Msgid_Plural : String := ""; Ref_File : String := ""; Ref_Line : Natural := 0)
   is
      K      : constant String := Key (Ctxt, Msgid, Msgid_Plural);
      Cursor : Entry_Maps.Cursor;
      Wrote  : Boolean;
   begin
      Registry.Insert (K, Entry_Info'(Is_Plural => Msgid_Plural /= "", Refs => <>), Cursor, Wrote);

      if Ref_File /= "" then
         declare
            Row : Entry_Maps.Reference_Type := Registry.Reference (K);
         begin
            Row.Refs.Append ((File => To_Unbounded_String (Ref_File), Line => Ref_Line));
         end;
      end if;
   end Add;

   procedure Note_Application_Site (Ref_File : String; Ref_Line : Natural) is
   begin
      Sites.Append ((File => To_Unbounded_String (Ref_File), Line => Ref_Line));
   end Note_Application_Site;

   function Application_Site_Count return Natural
   is (Natural (Sites.Length));

   function Entry_Count return Natural
   is (Natural (Registry.Length));

   ---------------------------------------------------------------------
   --  Render
   ---------------------------------------------------------------------

   function Render return String is
      Result : Unbounded_String;

      Quote : constant String := String'(1 => '"');

      procedure Put (Text : String);
      --  Append one rendered line to the skeleton.
      --  @param Text The line without its terminator

      procedure Put (Text : String) is
      begin
         Append (Result, Text & Character'Val (16#0A#));
      end Put;

      procedure Put_Po_String (Key, Value : String);
      --  Emit one `key "…"` line with the value escaped.
      --  @param Key The gettext keyword (msgid, msgctxt, …)
      --  @param Value The raw string

      procedure Put_Po_String (Key, Value : String) is
      begin
         Put (Key & " " & Quote & Escape (Value) & Quote);
      end Put_Po_String;

      procedure Put_Po_Continuation (Value : String);
      --  Emit one continuation line of a multi-line msgid/msgstr: the
      --  value, escaped as a po string, quoted, with no leading keyword,
      --  terminated by the po newline escape ``\n`` (gettext renders the
      --  header block by concatenating these lines).
      --  @param Value The raw line content, without its terminator

      procedure Put_Po_Continuation (Value : String) is
      begin
         Put (Quote & Escape (Value) & Backslash & "n" & Quote);
      end Put_Po_Continuation;

   begin
      Put ("#  Aclida framework translation catalogue - DO NOT EDIT: generated by");
      Put ("#  tools/i18n_extract/scripts/regen_pot.sh from libs/cli/src (FUNC-I18N-006).");
      Put_Po_String ("msgid", "");
      Put_Po_String ("msgstr", "");
      Put_Po_Continuation ("Content-Type: text/plain; charset=UTF-8");
      Put ("");

      for I in Registry.Iterate loop
         declare
            Row    : Entry_Info := Entry_Maps.Element (I);
            K      : constant String := Entry_Maps.Key (I);
            Sep_1  : constant Natural := Ada.Strings.Fixed.Index (K, String'(1 => Character'Val (16#1F#)));
            Sep_2  : constant Natural :=
              Ada.Strings.Fixed.Index (K, String'(1 => Character'Val (16#1F#)), From => Sep_1 + 1);
            Ctxt   : constant String := K (K'First .. Sep_1 - 1);
            Msgid  : constant String := K (K'First + Sep_1 .. Sep_2 - 1);
            Plural : constant String := K (K'First + Sep_2 .. K'Last);

            References : Unbounded_String := Null_Unbounded_String;
         begin
            Sort_Refs (Row.Refs);
            for Ref_Entry of Row.Refs loop
               References :=
                 (if References = Null_Unbounded_String
                  then To_Unbounded_String (Image (Ref_Entry))
                  else References & " " & Image (Ref_Entry));
            end loop;

            if References /= Null_Unbounded_String then
               Put ("#: " & To_String (References));
            end if;
            if Ctxt /= "" then
               Put_Po_String ("msgctxt", Ctxt);
            end if;
            Put_Po_String ("msgid", Msgid);
            if Row.Is_Plural then
               Put_Po_String ("msgid_plural", Plural);
            end if;
            if not Row.Is_Plural then
               Put_Po_String ("msgstr", "");
               Put ("");
            else
               Put_Po_String ("msgstr[0]", "");
               Put_Po_String ("msgstr[1]", "");
               Put ("");
            end if;
         end;
      end loop;

      if not Sites.Is_Empty then
         Put ("#  Application-catalogue call sites (no msgid emitted: IR-carried");
         Put ("#  pass-through strings and Aclida.Defaults.Config-derived templates;");
         Put ("#  see docs/tech-specs/i18n.md section 4 addendum, FUNC-I18N-006):");
         for Site of Sites loop
            Put ("#  #: " & Image (Site));
         end loop;
      end if;

      return To_String (Result);
   end Render;

   procedure Write (File_Name : String) is
      File : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, File_Name);
      Ada.Text_IO.Put (File, Render);
      Ada.Text_IO.Close (File);
   end Write;

end I18n_Extract.Pot;
