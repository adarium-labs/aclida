-------------------------------------------------------------------------------
--  I18n_Extract.Pot - Skeleton Collection and gettext Catalog Emission
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: I18n_Extract.Pot
--
--  Purpose: Collects the framework catalogue entries discovered during a
--  run and renders them as a deterministic gettext catalog skeleton.
--
--  Responsibilities:
--    * Index each entry by (msgctxt, msgid, msgid_plural); later occurrences
--      only extend the `#:` reference list, so the catalogue merges the
--      occurrences of one message (FUNC-I18N-006).
--    * Render the skeleton: stable header comment, entries sorted by
--      msgctxt then msgid, `#:` `file:line` references per entry, and a
--      trailing comment listing the application-catalogue call sites
--      (no msgid is emitted for them).
--
--  Determinism: identical input source trees produce byte-identical files;
--  the drift check in the regen script relies on this.

package I18n_Extract.Pot is

   procedure Add
     (Ctxt : String; Msgid : String; Msgid_Plural : String := ""; Ref_File : String := ""; Ref_Line : Natural := 0);
   --  Record one framework catalogue entry into the skeleton; when the
   --  entry was recorded before, only the `#:` reference is extended.
   --  @param Ctxt The msgctxt of the row ("" for a plain msgid entry)
   --  @param Msgid The singular template (or plain message)
   --  @param Msgid_Plural The plural template ("" for a plain message)
   --  @param Ref_File The source file of the recorded occurrence
   --  @param Ref_Line The source line of the occurrence

   procedure Note_Application_Site (Ref_File : String; Ref_Line : Natural);
   --  Record one application-catalogue call site for the trailing comment.
   --  @param Ref_File The source file of the site
   --  @param Ref_Line The line carrying the call

   function Entry_Count return Natural;
   --  How many distinct framework entries the skeleton holds.
   --  @return The number of distinct (msgctxt, msgid, msgid_plural) rows

   function Application_Site_Count return Natural;
   --  How many application-catalogue sites were recorded.
   --  @return The number of application-catalogue call sites

   function Render return String;
   --  The skeleton as a UTF-8 text: header, sorted entries with `#:`
   --  references, application-catalogue trailer.
   --  @return The full catalog skeleton text

   procedure Write (File_Name : String);
   --  Write the skeleton to a file, overwriting what is there.
   --  @param File_Name The destination catalog skeleton path

end I18n_Extract.Pot;
